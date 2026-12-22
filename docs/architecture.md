# Architecture

## Delivery and reconciliation

```mermaid
flowchart LR
  D[Developer] -->|Reviewed change| G[GitHub main]
  G -->|Service path change| J[Jenkins]
  J --> T[Python tests]
  T --> S[SonarQube gate]
  S --> B[Docker build]
  B --> V[Trivy scan]
  V --> H[Harbor]
  H --> C[Cosign sign and verify digest]
  C -->|Values-only commit| G
  G -->|Charts and GitOps values| A[Argo CD]
  A -->|Helm and Kustomize| K[Kubernetes]
  H -->|Pull by digest| K
  A -->|Sync and health| J
  J --> N[Slack]
```

Developers run local tests and submit reviewed changes. Jenkins operates on a trusted branch and must ignore GitOps-only commits to avoid loops. The deploy key writes the desired image digest, not Kubernetes objects. Argo CD reads Git, renders releases, prunes retired objects and repairs drift. A rollback reverts the desired state in Git.

## Runtime and operations

```mermaid
flowchart TB
  TF[Terraform: VPC, EKS, EC2, ALB, storage] --> K[EKS]
  AN[Ansible] --> Hosts[Ubuntu: Jenkins, Harbor, Vault and tools]
  Client --> I[TLS ingress]
  I -->|Root| F[Flask frontend]
  I -->|API| B[FastAPI backend]
  F -->|Health| B
  B -->|Private HTTP| P[Payment simulator]
  K --> M[Node exporter, kubelet and state metrics]
  M --> PR[Prometheus]
  I --> PR
  F --> PR
  B --> PR
  P --> PR
  PR --> AM[Alertmanager]
  AM --> Slack
  PR --> GR[Grafana]
  Logs[Application stdout] --> FB[Fluent Bit]
  FB --> L[Loki]
  L --> GR
  VA[Vault KV v2] --> ESO[External Secrets Operator]
  ESO --> Sec[Pull, Grafana and Slack secrets]
```

Terraform creates AWS resources, not application releases. Ansible manages explicitly inventoried hosts, not EKS-managed worker configuration. Ingress routing and ALB target registration must be connected by the operator for the chosen environment. Only frontend and backend routes are public. Network policies restrict application traffic, DNS and Prometheus scraping. Secrets are fetched at runtime using short-lived Vault identities. Kubernetes stores a synchronized copy, so enable encryption at rest and restrict Secret reads.
