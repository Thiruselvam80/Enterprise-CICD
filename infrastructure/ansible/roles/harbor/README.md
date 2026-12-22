# Role: harbor

Installs and configures Harbor container registry on Ubuntu.

## Responsibilities

- Installs Harbor prerequisites.
- Downloads the official Harbor online installer.
- Templates `harbor.yml`.
- Installs Harbor with optional Trivy scanner support.
- Starts Harbor through Docker Compose v2.
- Reconfigures Harbor when configuration changes.

## Production Notes

- Provide `harbor_admin_password` and `harbor_database_password` through Vault or Ansible Vault.
- Keep TLS enabled.
- Use real certificates from the enterprise PKI.
- Back up Harbor database and registry storage.
- Use robot accounts instead of human credentials for CI/CD.

