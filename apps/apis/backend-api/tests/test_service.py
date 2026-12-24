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
    assert b"backend_api_http_requests_total{" in metrics.content
    assert b"backend_api_http_request_duration_seconds_bucket{" in metrics.content


def test_order_and_payment_contract():
    payload = {"customer_id": "test", "amount": "15.25", "currency": "usd"}
    response = httpx.Response(201, json={"status": "authorized"})
    with patch("httpx.AsyncClient.post", new_callable=AsyncMock, return_value=response) as post:
        order = client.post("/api/v1/orders", json=payload)
    assert order.status_code == 201
    assert order.json()["payment_status"] == "authorized"
    assert post.await_args.kwargs["json"]["currency"] == "USD"


def test_invalid_order():
    assert client.post("/api/v1/orders", json={"customer_id": "test", "amount": -1}).status_code == 422


def test_payment_auth_failure(monkeypatch):
    monkeypatch.setattr("app.main.settings", Settings(payment_token="test-credential"))
    with patch("httpx.AsyncClient.post", new_callable=AsyncMock, return_value=httpx.Response(401)) as post:
        result = client.post("/api/v1/orders", json={"customer_id": "test", "amount": 25})
    assert post.await_args.kwargs["headers"]["X-Payment-Token"] == "test-credential"
    assert result.status_code == 503


def test_payment_unavailable(monkeypatch):
    monkeypatch.setattr("app.main.settings", Settings(payment_service_required=True))
    with patch("httpx.AsyncClient.post", side_effect=httpx.ConnectError("offline")):
        result = client.post("/api/v1/orders", json={"customer_id": "test", "amount": 25})
    assert result.status_code == 503
