from datetime import datetime, timedelta

from app.core.time import utcnow
from app.infrastructure.database.models.fleet_model import DriverModel, JourneyModel, VehicleModel

TRACKING = "/api/v1/tracking/drivers"
UPLOAD = "/api/v1/gnss/raw/batches"
CURRENT = "/api/v1/tracking/me/journey"
PHONE_FIX = "/api/v1/tracking/me/locations"


def test_tracking_access_and_empty_shape(client, make_user, login_headers):
    assert client.get(TRACKING).status_code == 401
    for permissions in (["driver:access"], ["drivers:view", "vehicles:view"]):
        user, _ = make_user(permissions)
        assert client.get(TRACKING, headers=login_headers(user)).status_code == 403
    dispatcher, _ = make_user(["tracking:view"])
    response = client.get(TRACKING, headers=login_headers(dispatcher))
    assert response.status_code == 200, response.text
    assert response.headers["Cache-Control"] == "no-store"
    assert response.json()["drivers"] == []
    assert datetime.fromisoformat(response.json()["generatedAt"]).utcoffset() is not None


def test_tracking_projects_only_current_journey_fixes(client, db_factory, make_user, login_headers):
    driver, _ = make_user(["driver:access"])
    dispatcher, _ = make_user(["tracking:view"])
    uploader = login_headers(driver)
    viewer = login_headers(dispatcher)
    start = (utcnow() - timedelta(minutes=15)).replace(microsecond=0)
    with db_factory() as db:
        for identifier, user_id in (("d1", driver.id), ("d2", None)):
            db.add(DriverModel(id=identifier, user_id=user_id, name=f"Driver {identifier}",
                               email=f"{identifier}@example.com", phone=identifier, updated_at=start))
        db.flush()
        db.add(VehicleModel(id="v1", registration="A-123", type="truck", model="Truck",
                            status="active", updated_at=start))
        db.flush()
        db.add(JourneyModel(id="j1", driver_id="d1", vehicle_id="v1", route="Port", status="delayed",
                            planned_at=start, started_at=start, updated_at=start))
        db.commit()

    def rows():
        response = client.get(TRACKING, headers=viewer)
        assert response.status_code == 200, response.text
        return {row["driverId"]: row for row in response.json()["drivers"]}

    def batch(session_id, journey_id, epoch_id, offset, *, session_offset=0, latitude=7.0):
        fix = start + timedelta(seconds=offset)
        payload = {
            "sessionId": session_id, "sessionStartTime": (start + timedelta(seconds=session_offset)).isoformat(),
            "epochs": [{
                "clientEpochId": epoch_id,
                "timestamp": (fix + timedelta(seconds=1)).isoformat(),
                "locationTimestampMs": int(fix.timestamp() * 1000),
                "locationLatitude": latitude, "locationLongitude": 80,
                "locationHorizontalAccuracyM": 0, "locationSpeedMps": -1,
                "measurements": [{
                    "svid": 1, "constellationType": 1, "timeOffsetNanos": 0,
                    "state": 0, "cn0DbHz": 20, "pseudorangeRateMps": 0,
                    "pseudorangeRateUncertaintyMps": 0, "accumulatedDeltaRangeState": 0,
                    "accumulatedDeltaRangeM": 0, "accumulatedDeltaRangeUncertaintyM": 0,
                    "receivedSvTimeNanos": 0, "receivedSvTimeUncertaintyNanos": 0,
                    "multipathIndicator": 0,
                }],
            }],
        }
        if journey_id is not None:
            payload["journeyId"] = journey_id
        return client.post(UPLOAD, headers=uploader, json=payload)

    states = rows()
    assert states["d1"] == {
        "driverId": "d1", "driverName": "Driver d1", "vehicleId": "v1", "vehicleRegistration": "A-123",
        "currentJourney": {"id": "j1", "route": "Port", "status": "delayed",
                           "startedAt": start.isoformat().replace("+00:00", "Z")},
        "lastLocation": None,
    }
    assert states["d2"]["currentJourney"] is None
    assert states["d2"]["lastLocation"] is None
    unbound = batch("unbound", None, 1, 100)
    assert unbound.status_code == 200, unbound.text
    assert batch("unbound", "j1", 2, 100).status_code == 409
    assert batch("wrong", "missing", 1, 100).status_code == 404
    assert batch("too-early", "j1", 1, 100, session_offset=-1).status_code == 409
    assert rows()["d1"]["lastLocation"] is None

    assert batch("bound", "j1", 1, -1).status_code == 200
    assert batch("bound", "j1", 2, 1800).status_code == 200
    assert batch("bound", "j1", 3, 100, latitude=None).status_code == 200
    assert rows()["d1"]["lastLocation"] is None
    accepted = batch("bound", "j1", 4, 100)
    assert accepted.status_code == 200, accepted.text
    assert accepted.json()["insertedEpochs"] == 1
    location = rows()["d1"]["lastLocation"]
    assert location["journeyId"] == "j1"
    assert location["lat"] == 7.0 and location["lng"] == 80
    assert location["accuracyMeters"] == 0
    assert location["speedMps"] is None and location["headingDegrees"] is None
    assert datetime.fromisoformat(location["recordedAt"]) == start + timedelta(seconds=100)
    assert datetime.fromisoformat(location["receivedAt"]) > datetime.fromisoformat(location["recordedAt"])
    assert batch("bound", "j1", 4, 150, latitude=8).json()["duplicateEpochs"] == 1
    assert batch("other", "j1", 1, 50, latitude=8).status_code == 200
    assert rows()["d1"]["lastLocation"] == location
    assert batch("other", "j1", 2, 150, latitude=8).status_code == 200
    assert rows()["d1"]["lastLocation"]["lat"] == 8

    stranger, _ = make_user(["driver:access"])
    with db_factory() as db:
        db.get(DriverModel, "d2").user_id = stranger.id
        db.commit()
    assigned_uploader = uploader
    uploader = login_headers(stranger)
    assert batch("stranger", "j1", 1, 160).status_code == 404
    uploader = assigned_uploader

    with db_factory() as db:
        first = db.get(JourneyModel, "j1")
        first.status = "completed"
        first.ended_at = start + timedelta(seconds=200)
        db.flush()
        db.add(JourneyModel(id="j2", driver_id="d1", vehicle_id="v1", route="Return", status="active",
                            planned_at=start, started_at=first.ended_at, updated_at=start))
        db.commit()
    assert batch("bound", "j1", 5, 250).status_code == 200  # raw only; cannot appear under j2
    assert batch("new-ended", "j1", 1, 250).status_code == 409
    assert batch("bound", "j2", 6, 250).status_code == 409
    assert rows()["d1"]["currentJourney"]["id"] == "j2"
    assert rows()["d1"]["lastLocation"] is None


def test_phone_fixes_feed_dispatcher_map_without_raw_measurements(client, db_factory, make_user, login_headers):
    driver, _ = make_user(["driver:access"])
    unlinked, _ = make_user(["driver:access"])
    dispatcher, _ = make_user(["tracking:view", "dashboard:view", "journeys:view"])
    mobile = login_headers(driver)
    staff = login_headers(dispatcher)
    assert client.get(CURRENT, headers=login_headers(unlinked)).status_code == 403
    assert client.get(CURRENT, headers=staff).status_code == 403
    now = utcnow()
    start = now - timedelta(minutes=2)
    with db_factory() as db:
        db.add(DriverModel(id="phone-driver", user_id=driver.id, name="Phone Driver",
                           email="phone@example.com", phone="999", updated_at=start))
        db.add(VehicleModel(id="phone-vehicle", registration="PHONE-1", type="truck", model="Truck",
                            status="active", updated_at=start,
                            last_location={"lat": 1, "lng": 2, "at": now.isoformat()}))
        db.commit()
        assert client.get(CURRENT, headers=mobile).json() == {"currentJourney": None}
        db.add(JourneyModel(id="phone-journey", driver_id="phone-driver", vehicle_id="phone-vehicle",
                            route="Warehouse", status="active", planned_at=start, started_at=start,
                            updated_at=start))
        db.commit()
    assert client.get(CURRENT, headers=mobile).json()["currentJourney"]["id"] == "phone-journey"
    dashboard_path = "/api/v1/dashboard/summary"
    before = client.get(dashboard_path, headers=staff).json()
    assert before["activeJourneys"][0]["lastLocationAt"] is None  # Ignore the legacy vehicle position.
    point = {"journeyId": "phone-journey", "lat": 6.2, "lng": 79.5, "recordedAt": now.isoformat()}
    assert client.post(PHONE_FIX, headers=staff, json=point).status_code == 403
    assert client.post(PHONE_FIX, headers=mobile, json={**point, "journeyId": "missing"}).status_code == 404
    for stamp in (start - timedelta(seconds=1), now + timedelta(hours=1)):
        assert client.post(PHONE_FIX, headers=mobile, json={**point, "recordedAt": stamp.isoformat()}).status_code == 422
    response = client.post(PHONE_FIX, headers=mobile, json=point)
    assert response.status_code == 200, response.text
    assert response.json() == {"updated": True}
    assert client.post(PHONE_FIX, headers=mobile, json={**point, "lat": 8}).json() == {"updated": False}
    tracked = client.get(TRACKING, headers=staff).json()["drivers"][0]["lastLocation"]
    assert tracked["lat"] == 6.2
    summary = client.get(dashboard_path, headers=staff).json()
    assert summary["activeJourneys"][0]["lastLocationAt"] == tracked["recordedAt"]
    assert summary["journeys"]["updatedAt"] == before["journeys"]["updatedAt"]
    with db_factory() as db:
        journey = db.get(JourneyModel, "phone-journey")
        journey.status = "completed"
        journey.ended_at = utcnow()
        db.commit()
    assert client.get(CURRENT, headers=mobile).json() == {"currentJourney": None}
    assert client.post(PHONE_FIX, headers=mobile, json=point).status_code == 409
    assert client.get(TRACKING, headers=staff).json()["drivers"][0]["lastLocation"] is None
    assert client.get(dashboard_path, headers=staff).json()["activeJourneys"] == []
