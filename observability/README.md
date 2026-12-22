# Metrics, dashboards and logs

Argo CD combines the pinned kube-prometheus-stack chart with [production values](../gitops/environments/prod/platform/observability/kube-prometheus-stack-values.yaml) and [Kustomize resources](kustomization.yaml). The chart owns the Prometheus data source (UID prometheus) and provisions Loki (UID loki). Do not separately apply the old standalone datasource example. Grafana loads five labeled ConfigMaps from observability-system.

| Dashboard | What to inspect |
| --- | --- |
| [Node health](grafana/dashboards/nodes.json) | CPU busy time, memory, load and disk by node-exporter instance. Cluster-wide readiness and pressure identify impaired nodes. |
| [Pods and containers](grafana/dashboards/containers.json) | Filter by namespace and pod. Compare phase, restarts, working-set bytes, CPU cores, throttling and container readiness. |
| [Deployments and namespaces](grafana/dashboards/rollouts.json) | Compare desired and available replicas, unavailable replicas, unobserved deployment generations and namespace phase. |
| [Ingress and API latency](grafana/dashboards/latency.json) | Ingress throughput, HTTP status and p95, plus application p95/p99 and response counts. Excludes probe paths for app latency. A p95 of 0.75s means 95% of sampled requests took about 750ms or less. |
| [Capacity and persistent storage](grafana/dashboards/capacity.json) | Compare namespace resource requests to cluster allocatable CPU and memory. Check PVC usage and device throughput before expanding capacity. |

The Docker smoke profile includes application metrics only. Node, deployment, pod, volume and ingress panels need the Kubernetes exporters, volume driver statistics, ingress metrics and traffic. Use one Python worker per pod for in-process counters. Generate traffic and wait for two scrapes before interpreting rates. No series is not equivalent to zero.

## Operations

- Check both ServiceMonitors and the 14 custom alerts in [rules](prometheus/rules/platform-alert-rules.yaml). The ingress monitor expects an existing compatible controller in ingress-system with label app.kubernetes.io/name=ingress-nginx and port metrics. Adapt metric names and routing to your supported ingress controller.
- Prometheus is internal. Check targets and loaded rules via a local port-forward. Two replicas keep independent 15-day stores. Alertmanager needs the Slack webhook Secret mounted by the operator.
- Grafana uses one SQLite writer and a retained RWO volume. Use a shared PostgreSQL database before scaling Grafana. For access, forward the kube-prometheus-stack-grafana Service on local port 3000 to service port 80.
- [Logging](logging/kustomization.yaml) runs a Fluent Bit DaemonSet on Linux nodes. It reads CRI files for apps-prod, filters application JSON, keeps bounded fields and buffers up to 1 GiB on the node. Only the agent and Grafana may reach Loki through the policy. In Grafana Explore choose Loki and query `{namespace="apps-prod",service="backend-api"} | json`. Do not log secrets or personal data in message fields.
- Loki uses one persistent writer, 50 GiB and seven-day retention. This is not highly available. For high-volume production, size storage from ingestion measurements, use replicated object storage, authenticated TLS transport and test a restore. The Docker logging profile starts Loki only; the DaemonSet requires real node logs.
