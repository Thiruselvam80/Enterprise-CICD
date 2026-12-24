from unittest.mock import AsyncMock, patch

import httpx
from fastapi.testclient import TestClient

from app.main import app, Settings

client = TestClient(app)


def test_health_and_metrics():
    health = client.get("/health")
    assert health.status_code == 200
    assert health.json()["status"] == "healthy"
    metrics = client.get("/metrics")
    assert metrics.status_code == 200
    assert b"payment_service_http_requests_total{" in metrics.content
    assert b"payment_service_http_request_duration_seconds_bucket{" in metrics.content


def test_authorize_and_decline(monkeypatch):
    monkeypatch.setattr("app.main.settings", Settings(max_authorization_amount=10))
    for amount, status in [(10, "authorized"), (11, "declined")]:
        result = client.post("/api/v1/payments/authorize", json={"customer_id": "test", "amount": amount})
        assert result.status_code == 201
        assert result.json()["status"] == status
    assert client.get("/ready").status_code == 200


def test_service_token(monkeypatch):
    monkeypatch.setattr("app.main.settings", Settings(payment_token="test-credential"))
    payload = {"customer_id": "example", "amount": 5}
    path = "/api/v1/payments/authorize"
    assert client.post(path, json=payload).status_code == 401
    assert client.post(path, json=payload, headers={"X-Payment-Token": "incorrect"}).status_code == 401
    assert client.post(path, json=payload, headers={"X-Payment-Token": "test-credential"}).status_code == 201
