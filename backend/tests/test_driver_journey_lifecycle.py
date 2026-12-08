from app.core.time import utcnow
from app.infrastructure.database.models.fleet_model import DriverModel, VehicleModel

ASSIGNMENTS = "/api/v1/tracking/me/assignments"


def test_driver_can_start_and_complete_only_their_own_assignment(client, db_factory, make_user, login_headers):
    driver, _ = make_user(["driver:access"])
    other, _ = make_user(["driver:access"])
    staff, _ = make_user(["journeys:manage", "tracking:view"])
    mobile, stranger, dispatch = (login_headers(user) for user in (driver, other, staff))
    now = utcnow()
    with db_factory() as db:
        db.add_all([
            DriverModel(id="d1", user_id=driver.id, name="Driver One", email="d1@example.com", phone="1", updated_at=now),
            DriverModel(id="d2", user_id=other.id, name="Driver Two", email="d2@example.com", phone="2", updated_at=now),
            VehicleModel(id="v1", registration="TEST-1", type="truck", model="Truck", status="active", updated_at=now),
        ])
        db.commit()

    response = client.post("/api/v1/journeys", headers=dispatch, json={
        "driverId": "d1", "vehicleId": "v1",
        "pickup": {"name": "Warehouse", "address": "Loading Road", "lat": 34.15, "lng": 73.22},
        "delivery": {"name": "Depot", "address": "Receiving Road", "lat": 33.99, "lng": 72.93},
    })
    assert response.status_code == 201, response.text
    journey = response.json()
    url = f"{ASSIGNMENTS}/{journey['id']}/status"
    assert client.get(ASSIGNMENTS, headers=dispatch).status_code == 403
    assert client.get(ASSIGNMENTS, headers=stranger).json() == []
    assert client.get(ASSIGNMENTS, headers=mobile).json() == [journey]
    assert journey["pickup"]["lng"] == 73.22 and journey["delivery"]["address"] == "Receiving Road"
    for action in ("start", "complete"):
        assert client.post(url, headers=stranger, json={"action": action}).status_code == 404
    assert client.post(url, headers=mobile, json={"action": "cancel"}).status_code == 422
    assert client.post(url, headers=mobile, json={"action": "complete"}).status_code == 409

    start = client.post(url, headers=mobile, json={"action": "start"})
    assert start.status_code == 200, start.text
    assert start.json()["status"] == "active"
    assert client.post(url, headers=mobile, json={"action": "start"}).json() == start.json()
    location = {"journeyId": journey["id"], "lat": 5, "lng": 7, "recordedAt": utcnow().isoformat()}
    assert client.post("/api/v1/tracking/me/locations", headers=mobile, json=location).json() == {"updated": True}

    end = client.post(url, headers=mobile, json={"action": "complete"})
    assert end.status_code == 200, end.text
    assert end.json()["status"] == "completed"
    assert client.post(url, headers=mobile, json={"action": "complete"}).json() == end.json()
    assert client.post(url, headers=mobile, json={"action": "start"}).status_code == 409
    assert client.get(ASSIGNMENTS, headers=mobile).json() == []
    assert client.post("/api/v1/tracking/me/locations", headers=mobile, json=location).status_code == 409
