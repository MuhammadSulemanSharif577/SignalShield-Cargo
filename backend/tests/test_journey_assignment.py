from app.core.time import utcnow
from app.infrastructure.database.models.fleet_model import DriverModel, JourneyModel, VehicleModel

JOURNEYS = "/api/v1/journeys"
CURRENT = "/api/v1/tracking/me/journey"
TRACKING = "/api/v1/tracking/drivers"
STOPS = {
    "pickup": {"name": " Warehouse ", "address": "First Street", "lat": 34.15, "lng": 73.22, "instructions": "Gate 2"},
    "delivery": {"name": "Port", "address": "Second Street", "lat": 33.99, "lng": 72.93, "instructions": "Bay 4"},
}
ASSIGNMENT = {"driverId": "d1", "vehicleId": "v1", **STOPS}


def test_dispatch_assignment_starts_driver_tracking_and_completion_removes_it(client, db_factory, make_user, login_headers):
    driver, _ = make_user(["driver:access"])
    dispatcher, _ = make_user(["journeys:manage", "tracking:view"])
    reader, _ = make_user(["journeys:view"])
    mobile, staff, read = (login_headers(account) for account in (driver, dispatcher, reader))
    now = utcnow()
    with db_factory() as db:
        db.add(DriverModel(id="d1", name="Driver 1", phone="1", email="d1@example.com",
                           user_id=driver.id, updated_at=now))
        db.add(VehicleModel(id="v1", registration="ABC-1", type="truck", model="Truck", status="active", updated_at=now))
        db.commit()

    assert client.get(JOURNEYS, headers=mobile).status_code == 403
    assert client.get(JOURNEYS, headers=read).json() == []
    assert client.post(JOURNEYS, headers=read, json=ASSIGNMENT).status_code == 403
    assert client.get(f"{JOURNEYS}/options", headers=read).status_code == 403
    options = client.get(f"{JOURNEYS}/options", headers=staff)
    assert options.json()["drivers"] == [{"id": "d1", "name": "Driver 1"}]
    assert options.json()["vehicles"][0]["driverId"] is None
    assert client.post(JOURNEYS, headers=staff, json={"driverId": "d1", "vehicleId": "v1", "route": "Just a label"}).status_code == 422
    assert client.post(JOURNEYS, headers=staff, json={**ASSIGNMENT, "delivery": STOPS["pickup"]}).status_code == 422
    assert client.post(JOURNEYS, headers=staff, json={**ASSIGNMENT, "pickup": {**STOPS["pickup"], "lat": 91}}).status_code == 422
    assert client.post(JOURNEYS, headers=staff, json={**ASSIGNMENT, "plannedAt": "2026-12-10T09:00:00"}).status_code == 422

    result = client.post(JOURNEYS, headers=staff, json=ASSIGNMENT)
    assert result.status_code == 201, result.text
    journey = result.json()
    assert journey["status"] == "scheduled" and journey["startedAt"] is None
    assert journey["route"] == "Warehouse to Port"
    assert journey["pickup"]["instructions"] == "Gate 2"
    assert journey["delivery"]["lat"] == 33.99
    assert client.get(f"{JOURNEYS}/{journey['id']}", headers=read).json() == journey
    assert client.get(CURRENT, headers=mobile).json() == {"currentJourney": None}

    def action(identifier, command, headers=staff):
        return client.post(f"{JOURNEYS}/{identifier}/status", headers=headers, json={"action": command})

    assert action(journey["id"], "start", read).status_code == 403
    started = action(journey["id"], "start")
    assert started.status_code == 200, started.text
    assert started.json()["startedAt"] is not None
    assert client.put(f"{JOURNEYS}/{journey['id']}/stops", headers=staff, json=STOPS).status_code == 409
    assert client.get(CURRENT, headers=mobile).json()["currentJourney"]["id"] == journey["id"]
    second = client.post(JOURNEYS, headers=staff, json=ASSIGNMENT).json()
    assert action(second["id"], "start").status_code == 409
    assert action(second["id"], "cancel").json()["status"] == "cancelled"

    point = {"journeyId": journey["id"], "lat": 6.2, "lng": 78.5, "recordedAt": utcnow().isoformat()}
    assert client.post("/api/v1/tracking/me/locations", headers=mobile, json=point).json() == {"updated": True}
    assert client.get(TRACKING, headers=staff).json()["drivers"][0]["lastLocation"]["lat"] == 6.2
    completed = action(journey["id"], "complete")
    assert completed.json()["status"] == "completed" and completed.json()["endedAt"] is not None
    assert client.get(CURRENT, headers=mobile).json() == {"currentJourney": None}
    assert client.get(TRACKING, headers=staff).json()["drivers"][0]["lastLocation"] is None
    assert action(journey["id"], "start").status_code == 409
    with db_factory() as db:
        assert db.get(VehicleModel, "v1").driver_id is None


def test_assignment_rejects_inactive_and_incompatible_fleet_members(client, db_factory, make_user, login_headers):
    dispatcher, _ = make_user(["journeys:manage"])
    staff = login_headers(dispatcher)
    now = utcnow()
    with db_factory() as db:
        for id in ("d1", "d2"):
            db.add(DriverModel(id=id, name=id, phone=id, email=f"{id}@example.com", updated_at=now))
        db.flush()
        db.add(VehicleModel(id="v1", registration="ABC-1", type="truck", model="Truck",
                            status="active", driver_id="d2", updated_at=now))
        db.commit()
    assert client.post(JOURNEYS, headers=staff, json=ASSIGNMENT).status_code == 409
    scheduled = client.post(JOURNEYS, headers=staff, json={**ASSIGNMENT, "driverId": "d2"})
    assert scheduled.status_code == 201, scheduled.text
    with db_factory() as db:
        db.get(VehicleModel, "v1").status = "maintenance"
        db.commit()
    assert client.post(JOURNEYS, headers=staff, json={**ASSIGNMENT, "driverId": "d2"}).status_code == 409
    assert client.post(f"{JOURNEYS}/{scheduled.json()['id']}/status", headers=staff, json={"action": "start"}).status_code == 409


def test_legacy_scheduled_journey_requires_stops_and_dispatch_can_fill_them(client, db_factory, make_user, login_headers):
    viewer, _ = make_user(["journeys:view"])
    manager, _ = make_user(["journeys:manage"])
    staff, read = login_headers(manager), login_headers(viewer)
    now = utcnow()
    with db_factory() as db:
        db.add(DriverModel(id="d1", name="Driver", phone="1", email="d1@example.com", updated_at=now))
        db.add(VehicleModel(id="v1", registration="ABC-1", type="truck", model="Truck", status="active", updated_at=now))
        db.flush()
        db.add(JourneyModel(id="legacy", driver_id="d1", vehicle_id="v1", route="Label only",
                            status="scheduled", planned_at=now, updated_at=now))
        db.commit()
    assert client.get(f"{JOURNEYS}/legacy", headers=read).json()["pickup"] is None
    assert client.post(f"{JOURNEYS}/legacy/status", headers=staff, json={"action": "start"}).status_code == 409
    assert client.put(f"{JOURNEYS}/legacy/stops", headers=read, json=STOPS).status_code == 403
    updated = client.put(f"{JOURNEYS}/legacy/stops", headers=staff, json=STOPS)
    assert updated.status_code == 200, updated.text
    assert updated.json()["route"] == "Warehouse to Port"
    assert client.post(f"{JOURNEYS}/legacy/status", headers=staff, json={"action": "start"}).status_code == 200
