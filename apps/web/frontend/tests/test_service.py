from unittest.mock import patch

from app.main import create_app

client = create_app().test_client()


def test_health_and_metrics():
    health = client.get("/health")
    assert health.status_code == 200
    assert health.json["status"] == "healthy"
    metrics = client.get("/metrics")
    assert metrics.status_code == 200
    assert b"frontend_http_requests_total{" in metrics.data
    assert b"frontend_http_request_duration_seconds_bucket{" in metrics.data


def test_index_survives_backend_failure():
    from requests import ConnectionError

    with patch("app.main.requests.get", side_effect=ConnectionError):
        response = client.get("/")
    assert response.status_code == 200
    assert b"unreachable" in response.data
