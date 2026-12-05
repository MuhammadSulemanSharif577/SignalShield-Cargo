from datetime import datetime, timezone

ENDPOINT = "/api/v1/gnss/analyze/replay"
DEMO_ENDPOINT = "/api/v1/gnss/demo/replay"

PAYLOAD = {
    "records": [
        {
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "fixType": 3,
            "latitude": 69.2752647,
            "longitude": 15.967364,
            "satelliteCount": 25,
            "horizontalAccuracyM": 1.2,
            "speedAccuracyMps": 0.2,
            "velocityDownMps": 0.01,
        }
    ]
}


def test_gnss_replay_requires_authentication(client):
    response = client.post(ENDPOINT, json=PAYLOAD)

    assert response.status_code == 401


def test_gnss_replay_requires_analysis_permission(
    client, make_user, login_headers
):
    user, _ = make_user(permissions=["driver:access"])
    headers = login_headers(user)

    response = client.post(ENDPOINT, json=PAYLOAD, headers=headers)

    assert response.status_code == 403


def test_gnss_replay_accepts_authorized_analysis_user(
    client, make_user, login_headers
):
    user, _ = make_user(permissions=["analysis:view"])
    headers = login_headers(user)

    response = client.post(ENDPOINT, json=PAYLOAD, headers=headers)

    assert response.status_code == 200, response.text

    result = response.json()

    assert result["totalRecords"] == 1
    assert result["algorithm"] == "IsolationForest"
    assert result["modelVersion"] == "SignalShield Prototype V2 Candidate"
    assert len(result["predictions"]) == 1
    assert result["predictions"][0]["latitude"] == 69.2752647
    assert result["predictions"][0]["longitude"] == 15.967364
    assert result["interpretation"]


def test_gnss_demo_replay_requires_authentication(client):
    response = client.get(DEMO_ENDPOINT)

    assert response.status_code == 401


def test_gnss_demo_replay_accepts_driver_permission(
    client, make_user, login_headers
):
    user, _ = make_user(permissions=["driver:access"])
    headers = login_headers(user)

    response = client.get(DEMO_ENDPOINT, headers=headers)

    assert response.status_code == 200, response.text

    result = response.json()

    assert result["modelVersion"] == "SignalShield Prototype V2 Candidate"
    assert result["algorithm"] == "IsolationForest"
    assert result["totalRecords"] == 886
    assert result["anomalousRecords"] == 429
    assert result["persistentAlertRecords"] == 373
    assert result["alertEpisodeCount"] == 21
    assert len(result["predictions"]) == 886
    assert result["interpretation"]


def test_gnss_demo_replay_does_not_grant_analysis_permission(
    client, make_user, login_headers
):
    user, _ = make_user(permissions=["driver:access"])
    headers = login_headers(user)

    response = client.post(ENDPOINT, json=PAYLOAD, headers=headers)

    assert response.status_code == 403
