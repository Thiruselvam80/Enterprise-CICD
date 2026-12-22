# Jenkins Credentials

The enterprise pipeline expects these Jenkins credentials and integrations.

| Credential ID | Type | Purpose |
| --- | --- | --- |
| `harbor-robot-account` | Username with password | Push scanned images to Harbor. |
| `sonarqube-token` | Secret text | Authenticate SonarQube scanner requests. |
| `gitops-ssh-key` | SSH private key | Clone, update, commit, and push the GitOps repository. |

| `argocd-read-token` | Secret text | Read application status from the configured ARGOCD_SERVER. |

Set ENTERPRISE_HARBOR_REGISTRY and ENTERPRISE_COSIGN_KEY_URI on the trusted agent. Use a KMS identity authorized to sign and verify without storing private keys. Set ARGOCD_SERVER and configure trusted SSH host keys.

## Required Jenkins Tools and Plugins

| Tool or Plugin | Purpose |
| --- | --- |
| Docker CLI | Build, tag, scan, and push images. |
| Cosign, crane | Resolve, sign and verify the published digest. |
| Helm 3, yq v4, jq, argocd | Update and check values and confirm the deployed digest. |
| Trivy CLI | Scan container images before pushing to Harbor. |
| SonarScanner CLI | Run SonarQube analysis. |
| SonarQube Scanner for Jenkins | Provides `withSonarQubeEnv`. |
| Credentials Binding | Injects Harbor and SonarQube credentials safely. |
| SSH Agent | Authenticates GitOps repository operations. |
| Slack Notification | Sends success and failure notifications. |
| JUnit | Publishes unit-test reports. |
| AnsiColor | Improves build log readability. |

