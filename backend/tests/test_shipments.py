from app.core.time import utcnow
from app.infrastructure.database.models.fleet_model import DriverModel, VehicleModel

SHIPMENTS = "/api/v1/shipments"
JOURNEYS = "/api/v1/journeys"
STOPS = {
    "pickup": {"name": "Warehouse", "address": "First Street", "lat": 34.15, "lng": 73.22},
    "delivery": {"name": "Port", "address": "Second Street", "lat": 33.99, "lng": 72.93},
}


def test_manifest_tracks_loading_and_delivery_without_changing_driver_api(client, db_factory, make_user, login_headers):
    coordinator, _ = make_user(["shipments:manage", "dashboard:view"])
    dispatcher, _ = make_user(["shipments:view", "journeys:manage"])
    driver, _ = make_user(["driver:access"])
    cargo, dispatch, mobile = (login_headers(user) for user in (coordinator, dispatcher, driver))
    now = utcnow()
    with db_factory() as db:
        db.add(DriverModel(id="d1", name="Driver", phone="1", email="driver@example.com", user_id=driver.id, updated_at=now))
        db.add(VehicleModel(id="v1", registration="TRUCK-1", type="truck", model="Truck", status="active", updated_at=now))
        db.commit()

    def action(path, command, headers=cargo, **fields):
        return client.post(f"{path}/status", headers=headers, json={"action": command, **fields})

    def create(reference, **fields):
        return client.post(SHIPMENTS, headers=cargo, json={
            "reference": reference, "cargo": "Parts", "packageCount": 4, **STOPS, **fields,
        })

    def assign(path, identifier):
        return client.put(f"{path}/journey", headers=cargo, json={"journeyId": identifier})

    def count():
        response = client.get("/api/v1/dashboard/summary", headers=cargo)
        assert response.status_code == 200, response.text
        return response.json()["journeys"]["shipmentsInTransit"]

    journey_data = {"driverId": "d1", "vehicleId": "v1", **STOPS}
    scheduled = client.post(JOURNEYS, headers=dispatch, json=journey_data)
    assert scheduled.status_code == 201, scheduled.text
    identifier = scheduled.json()["id"]
    journey = f"{JOURNEYS}/{identifier}"
    incompatible = client.post(JOURNEYS, headers=dispatch, json={
        **journey_data, "delivery": {**STOPS["delivery"], "lat": 32},
    }).json()["id"]
    created = create("shp-1")
    assert created.status_code == 201, created.text
    assert created.json()["reference"] == "SHP-1"
    assert create("SHP-1").status_code == 409
    assert create("invalid", packageCount=0).status_code == 422
    assert create("same-pin", delivery=STOPS["pickup"]).status_code == 422
    assert client.get(SHIPMENTS, headers=mobile).status_code == 403
    assert client.get(SHIPMENTS, headers=dispatch).status_code == 200
    first = f"{SHIPMENTS}/{created.json()['id']}"
    second = f"{SHIPMENTS}/{create('SHP-2').json()['id']}"
    third = f"{SHIPMENTS}/{create('SHP-3').json()['id']}"
    assert action(first, "ready", dispatch).status_code == 403
    assert assign(first, identifier).status_code == 409
    for path in (first, second, third):
        assert action(path, "ready").json()["status"] == "ready"
        assert action(path, "load").status_code == 409
        assert assign(path, incompatible).status_code == 409
        options = client.get(f"{path}/journey-options", headers=cargo).json()
        assert [option["id"] for option in options] == [identifier]
        assert assign(path, identifier).json()["journey"]["id"] == identifier

    assert client.put(f"{journey}/stops", headers=dispatch, json={
        **STOPS, "delivery": {**STOPS["delivery"], "lat": 33.5},
    }).status_code == 409
    load_path = f"{SHIPMENTS}/journeys/{identifier}/load"
    ids = [path.rsplit("/", 1)[1] for path in (first, second)]
    assert client.post(load_path, headers=cargo, json={"shipmentIds": [*ids, "not-assigned"]}).status_code == 409
    assert client.get(first, headers=cargo).json()["status"] == "ready"
    loaded = client.post(load_path, headers=cargo, json={"shipmentIds": ids})
    assert loaded.status_code == 200, loaded.text
    assert {shipment["reference"]: shipment["status"] for shipment in loaded.json()} == {
        "SHP-1": "loaded", "SHP-2": "loaded", "SHP-3": "ready",
    }
    assert count() == 0
    assert action(first, "deliver").status_code == 409
    mobile_journey = f"/api/v1/tracking/me/assignments/{identifier}"
    started = action(mobile_journey, "start", mobile)
    assert started.status_code == 200, started.text
    assert count() == 2
    assert client.get(third, headers=cargo).json()["journey"] is None
    assert {row["reference"] for row in client.get(SHIPMENTS, params={"journeyId": identifier}, headers=cargo).json()} == {"SHP-1", "SHP-2"}
    assert action(journey, "complete", dispatch).status_code == 200
    assert count() == 0
    assert client.get(first, headers=cargo).json()["status"] == "awaiting_delivery"
    delivered = action(first, "deliver", note="Received at Bay 4").json()
    assert delivered["status"] == "delivered"
    assert [event["action"] for event in delivered["events"]] == [
        "deliver", "journey_completed", "journey_started", "load", "assigned", "ready", "created",
    ]
    assert delivered["events"][0]["note"] == "Received at Bay 4"
    assert action(second, "exception", note="  ").status_code == 422
    assert action(second, "exception", note="Package refused").json()["status"] == "exception"
    assert action(second, "deliver").status_code == 409

    next_journey = client.post(JOURNEYS, headers=dispatch, json=journey_data).json()["id"]
    assert assign(third, next_journey).status_code == 200
    assert action(third, "load").json()["status"] == "loaded"
    assert action(f"{JOURNEYS}/{next_journey}", "cancel", dispatch).status_code == 200
    assert client.get(third, headers=cargo).json()["status"] == "exception"
