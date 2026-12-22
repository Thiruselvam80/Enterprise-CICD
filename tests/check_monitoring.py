"""Execute with the frontend container on the isolated smoke network."""
import os
import requests

auth = ("admin", os.environ["LOCAL_GRAFANA_PASSWORD"])
targets = requests.get("http://prometheus:9090/api/v1/targets", timeout=10).json()["data"]["activeTargets"]
assert len(targets) == 3 and all(t["health"] == "up" for t in targets)
boards = requests.get("http://grafana:3000/api/search?type=dash-db", auth=auth, timeout=10)
boards.raise_for_status()
assert len([b for b in boards.json() if b["uid"].startswith("enterprise-")]) == 5
result = requests.get("http://grafana:3000/api/datasources/proxy/uid/prometheus/api/v1/query",
                      params={"query": "sum(up)"}, auth=auth, timeout=10)
result.raise_for_status()
assert result.json()["data"]["result"][0]["value"][1] == "3"
print("PASS: 3 Prometheus targets up, 5 Grafana dashboards and data source working")
