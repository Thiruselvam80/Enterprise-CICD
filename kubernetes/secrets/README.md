# Secrets

This folder stores secret integration manifests and secret references.

Do not commit plaintext Kubernetes Secret values. Use Vault-backed delivery through External Secrets, CSI drivers, or a similar enterprise secret-management pattern.

Production expectations:

- Vault is the source of truth.
- Secrets are rotated regularly.
- Access is scoped by namespace and service account.
- Secret manifests contain references, not raw credentials.

