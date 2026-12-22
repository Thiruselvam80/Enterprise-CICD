# Enterprise Jenkins Pipelines

This directory contains reusable Jenkins pipeline assets for the platform microservices.

## Structure

```text
ci/jenkins/
+---jobs
|   +---frontend.Jenkinsfile
|   +---backend-api.Jenkinsfile
|   \---payment-service.Jenkinsfile
+---pipeline-templates
|   \---Jenkinsfile.microservice
+---shared-libraries
|   \---vars
|       \---enterpriseMicroservicePipeline.groovy
\---credentials
    \---README.md
```

## Pipelines

| Pipeline | Service | Source Path |
| --- | --- | --- |
| `jobs/frontend.Jenkinsfile` | Frontend Flask service | `apps/web/frontend` |
| `jobs/backend-api.Jenkinsfile` | Backend FastAPI service | `apps/apis/backend-api` |
| `jobs/payment-service.Jenkinsfile` | Payment FastAPI service | `apps/services/payment-service` |

## Jenkins Shared Library Setup

Configure a Jenkins Global Trusted Pipeline Library named `enterprise-devops-shared` from the contents of `ci/jenkins/shared-libraries`.

In a large enterprise setup, this shared library is usually stored in a dedicated repository so multiple application repositories can consume the same pipeline contract.

## Stage Explanation

| Stage | What It Does | Why It Matters |
| --- | --- | --- |
| `Checkout` | Pulls the application repository, detects branch and commit, and creates an immutable image tag. | Makes every build traceable to source code. |
| `Install Dependencies` | Creates a Python virtual environment and installs service dependencies. | Gives tests and analysis a clean, repeatable runtime. |
| `Unit Tests` | Runs the required pytest suite and publishes JUnit reports. | Blocks broken code before image creation. |
| `SonarQube Scan` | Runs SonarScanner and waits for the quality gate. | Enforces quality, maintainability, and security standards. |
| `Docker Build` | Builds the service image from its optimized Dockerfile with traceability labels. | Produces a deployable artifact tied to the source revision. |
| `Docker Tag` | Tags the image with an immutable version. | Supports both precise rollbacks and operational visibility. |
| `Trivy Scan` | Scans the built image for vulnerabilities and archives a JSON report. | Prevents vulnerable images from entering Harbor. |
| `Push Harbor` | Logs in with a Harbor robot account and pushes an immutable tag, signs and verifies its digest. | Publishes only validated artifacts to the enterprise registry. |
| `Update Helm Chart` | Clones the GitOps repository and updates the Helm values repository, tag and digest, then lints the rendered chart. | Converts a successful build into a declarative deployment request. |
| `Commit GitOps Repository` | Commits and pushes the Helm values change. | Lets ArgoCD deploy through GitOps instead of direct cluster mutation. |
| `Check GitOps Sync` | Waits for Argo CD sync and health, then compares the live image with the signed digest. | Detects failed promotion. |
| `Slack Notification` | Sends success details including service, tag, environment, and image. | Keeps engineering and operations teams informed. |
| `Rollback on Failure` | Reverts the GitOps commit if a later failure occurs after the GitOps update. | Restores the previous desired state safely through Git. |

## Operating Model

- Jenkins performs CI, image security checks, and GitOps repository updates.
- Jenkins does not deploy directly to Kubernetes.
- Harbor stores immutable, scanned images.
- ArgoCD watches the GitOps repository and reconciles Kubernetes separately.
- Rollback is Git-based: the pipeline reverts its own GitOps commit when needed.
