# Vault and Kubernetes

Use a TLS-protected Vault with KV v2 at kv. Configure the Kubernetes auth mount at auth/kubernetes for the intended cluster and a token-review identity. Replace the Vault URL in both [namespaced stores](../../kubernetes/secrets) and configure trust for the issuing CA. Never disable certificate verification.

1. Have a Vault administrator review and run `sh security/vault/configure-roles.sh` with an authenticated Vault CLI. This writes two policies and roles. Each role binds only the vault-reader service account in its own namespace and requires the vault audience.
2. Populate these KV records via a secure operator session, not Git, shell history, logs or a chat.

| KV path | Fields | Consumer |
| --- | --- | --- |
| kv/enterprise/prod/harbor-registry-pull | dockerconfigjson (raw Docker config JSON, pull-only identity) | apps-prod image pulls |
| kv/enterprise/prod/grafana-admin-credentials | admin-user, admin-password | Grafana initial administrator |
| kv/enterprise/prod/slack-webhook | url | Alertmanager Slack integration |

3. Sync External Secrets before the stores. Confirm `kubectl get secretstore,externalsecret -A` reports Ready; do not print Secret contents. Stores refresh hourly. Restrict access to ESO, token creation and workload creation in both namespaces.
4. Rotate upstream credentials, wait for refresh, verify consumers and revoke old credentials. Rotate existing Grafana admin accounts in Grafana as well. A Vault outage does not remove the last synchronized values. Treat those copies and backups as sensitive.

See the [External Secrets Vault provider](https://external-secrets.io/latest/provider/hashicorp-vault/) for auth backend and certificate options.
