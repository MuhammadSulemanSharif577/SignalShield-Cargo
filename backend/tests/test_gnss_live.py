
from datetime import datetime, timedelta, timezone

from app.application.gnss.live_schemas import GnssLiveRecord
from app.application.gnss.use_cases.analyze_live import AnalyzeGnssLive


def make_record(timestamp, session_id="live-test"):
    return GnssLiveRecord(
        session_id=session_id,
        timestamp=timestamp,
        fix_type=3,
        satellite_count=25,
        horizontal_accuracy_m=3.0,
        speed_accuracy_mps=0.2,

        latitude=33.6844,
        longitude=73.0479,
    )


def test_live_inference_returns_valid_model_result():
    analyzer = AnalyzeGnssLive()

    result = analyzer.execute(
        make_record(datetime.now(timezone.utc))
    )

    assert result.classification in ("normal", "anomaly")
    assert isinstance(result.decision_score, float)
    assert result.model_version
    assert result.persistent_alert is False
    assert result.consecutive_anomalies >= 0


def test_live_tracker_resets_after_session_reset():
    analyzer = AnalyzeGnssLive()
    session_id = "reset-test"

    analyzer.execute(
        make_record(datetime.now(timezone.utc), session_id)
    )

    analyzer.reset_session(session_id)

    assert session_id not in analyzer._trackers


def test_live_tracker_rejects_duplicate_timestamp():
    analyzer = AnalyzeGnssLive()
    timestamp = datetime.now(timezone.utc)

    analyzer.execute(make_record(timestamp, "duplicate-test"))

    try:
        analyzer.execute(
            make_record(timestamp, "duplicate-test")
        )
    except ValueError:
        pass
    else:
        raise AssertionError("Duplicate timestamp should be rejected.")





from tests.conftest import *  # noqa: F401,F403


LIVE_ENDPOINT = "/api/v1/gnss/analyze/live"


def test_live_endpoint_accepts_authorized_driver(
        client, make_user, login_headers
):
    user, _ = make_user(permissions=["driver:access"])
    headers = login_headers(user)

    payload = {
        "session_id": "http-live-test",
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "fix_type": 3,
        "satellite_count": 25,
        "horizontal_accuracy_m": 3.0,
        "speed_accuracy_mps": 0.2,

        "latitude": 33.6844,
        "longitude": 73.0479,
    }

    response = client.post(
        LIVE_ENDPOINT,
        json=payload,
        headers=headers,
    )

    assert response.status_code == 200, response.text
    result = response.json()

    print("LIVE API RESPONSE:", result)

    assert result["classification"] in ("normal", "anomaly")
    assert isinstance(result["decisionScore"], (int, float))
    assert result["sessionId"] == "http-live-test"
    assert isinstance(result["persistentAlert"], bool)
    assert result["persistenceThreshold"] == 5
    assert result["modelVersion"] == "SignalShield Prototype V2 Candidate"


def test_live_endpoint_rejects_unauthorized_user(client):
    response = client.post(
        LIVE_ENDPOINT,
        json={
            "session_id": "unauthorized-test",
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "fix_type": 3,
            "satellite_count": 25,
            "horizontal_accuracy_m": 3.0,
            "speed_accuracy_mps": 0.2,
            "velocity_down_mps": 0.1,
            "latitude": 33.6844,
            "longitude": 73.0479,
        },
    )

    assert response.status_code in (401, 403)
