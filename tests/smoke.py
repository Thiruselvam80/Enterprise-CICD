"""Run inside the frontend test container, exercising real HTTP between services."""
import requests

for name, port in [("frontend", 5000), ("backend-api", 8000), ("payment-service", 8001)]:
    address = f"http://{name}:{port}"
    assert requests.get(address + "/health", timeout=5).json()["status"] == "healthy"
    assert name.replace("-", "_") + "_http_requests_total{" in requests.get(
        address + "/metrics", timeout=5
    ).text

assert "healthy" in requests.get("http://frontend:5000/", timeout=5).text
assert requests.get("http://backend-api:8000/ready", timeout=5).json()["payment_service"] == "healthy"
for amount, expected in [(25, "authorized"), (15000, "declined")]:
    result = requests.post(
        "http://backend-api:8000/api/v1/orders",
        json={"customer_id": "smoke", "amount": amount}, timeout=10,
    )
    assert result.status_code == 201 and result.json()["payment_status"] == expected
print("PASS: three healthy services, metrics, frontend, readiness, authorization and decline")
