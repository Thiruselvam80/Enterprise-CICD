# Enterprise CI/CD

A GitOps reference platform for a Flask frontend and two FastAPI services. Application code, charts and deployment state share this private repository. Jenkins publishes images to Harbor; Argo CD reconciles Kubernetes from Git. The payment service simulates authorizations; it is not a payment processor.

**Deployment boundary:** the local test stack uses disposable data and no cloud accounts. The production overlay is a deployment template, not a running environment. Do not bootstrap production until the [release checklist](operations/RUNBOOK.md) is complete.

## Test locally

On Windows, run `./operations/local/up.ps1` in PowerShell 7 to recover an installed lab. See the [local lab guide](operations/local/README.md) for first installation, gated releases, Jenkins jobs, Harbor, Vault, metrics, logs and the Argo CD release-record test. The commands below run separate application smoke tests.

Use Docker Desktop or Docker Engine with Compose v2. From the repository root:

```sh
docker compose -p enterprise-cicd-smoke -f tests/compose.yaml up -d --build --wait
docker compose -p enterprise-cicd-smoke -f tests/compose.yaml exec -T frontend python /tests/smoke.py
```

For metrics and logging, set a random, temporary `LOCAL_GRAFANA_PASSWORD` in the current shell. Keep the same value throughout this test. No ports are published.

```sh
docker compose -p enterprise-cicd-smoke -f tests/compose.yaml --profile monitoring --profile logging up -d --wait
# Allow time for provisioning and two scrapes before checking.
docker compose -p enterprise-cicd-smoke -f tests/compose.yaml exec -T -e LOCAL_GRAFANA_PASSWORD frontend python /tests/check_monitoring.py
docker compose -p enterprise-cicd-smoke -f tests/compose.yaml --profile monitoring --profile logging down
```

For local validation use Python 3.12 in a clean virtual environment, Helm 3 and kubectl with Kustomize:

```sh
python -m pip install -r tests/requirements.txt -r apps/web/frontend/requirements.txt -r apps/apis/backend-api/requirements.txt -r apps/services/payment-service/requirements.txt
python tests/validate.py
docker compose config --no-interpolate --quiet
terraform -chdir=infrastructure/terraform/environments/prod init -backend=false
terraform -chdir=infrastructure/terraform/environments/prod validate
```

The validator renders the pinned upstream charts (or loads matching .tgz archives from `CHART_CACHE`), checks destinations and custom resources, parses PromQL and runs the unit tests. Run Ansible syntax checks from Linux in `infrastructure/ansible` with the required collections installed.

## Repository guide

| Area | Responsibility |
| --- | --- |
| [Architecture](docs/architecture.md) | Data flow, security boundaries and release path |
| [Services](apps/README.md) | Frontend, orders API, mock payment API and their Dockerfiles |
| [Infrastructure](infrastructure/terraform/README.md) | AWS networks, EKS, compute, ALB, storage and remote state |
| [Host provisioning](infrastructure/ansible/README.md) | Ubuntu and platform host roles |
| [CI](ci/jenkins/README.md) | Tests, SonarQube gate, Docker build, Trivy, Harbor, signing and release |
| [Registry](containers/harbor/README.md) | Harbor administrative policies and robot account definitions |
| [Cluster](kubernetes/README.md) | Foundation, restricted workload namespace, budgets and network boundaries |
| [Charts](helm/charts/applications/README.md) | Per-service deployments, probes, autoscaling, services and ingress |
| [CD](cd/argocd/README.md) | Projects, automated sync, rollback and GitOps values |
| [Vault](security/vault/README.md) | Identity bindings and secret contracts |
| [Monitoring](observability/README.md) | Dashboards, alerts, log collection and storage |
| [Operations](operations/RUNBOOK.md) | Bootstrap, environment gates, validation, recovery and cleanup |

The root Compose file is a separate bootstrap example for Jenkins, SonarQube, Vault and Harbor. It requires generated Harbor configuration under `containers/harbor/common` plus environment variables `SONARQUBE_DB_PASSWORD`, `HARBOR_DB_PASSWORD`, `HARBOR_CORE_SECRET`, `HARBOR_JOBSERVICE_SECRET`. Never use its local HTTP Vault listener for production. Prefer the official Harbor installer via Ansible on a dedicated host.
