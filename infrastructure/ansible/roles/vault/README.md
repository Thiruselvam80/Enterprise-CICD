# Role: vault

Installs and configures HashiCorp Vault on Ubuntu.

## Responsibilities

- Adds the HashiCorp apt repository.
- Installs Vault.
- Creates Vault config, data, log, and TLS directories.
- Configures integrated raft storage.
- Configures listener, API address, cluster address, JSON logs, and UI.
- Enables and starts the Vault service.

## Production Notes

- Keep TLS enabled in production.
- Store TLS private keys outside Git.
- Initialize and unseal Vault through an approved operational runbook.
- Back up raft snapshots.
- Use Vault policies and short-lived credentials for Jenkins, Harbor, and Kubernetes.

