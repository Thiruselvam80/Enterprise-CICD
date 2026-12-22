# Ansible Configuration Layer

This directory contains role-based Ansible automation for configuring Ubuntu servers that support the enterprise DevOps platform.

## Structure

```text
infrastructure/ansible/
+---ansible.cfg
+---collections
+---group_vars
+---host_vars
+---inventories
+---playbooks
\---roles
```

## Folder Explanation

| Folder | Purpose |
| --- | --- |
| `collections/` | Required Ansible collections such as `ansible.posix`, `community.general`, and `community.docker`. |
| `group_vars/` | Shared environment and service variables. |
| `host_vars/` | Host-specific variables, with a README warning against plaintext secrets. |
| `inventories/` | Dev, staging, and production inventory definitions. |
| `playbooks/` | Playbooks that compose roles into server configurations. |
| `roles/` | Reusable roles for Ubuntu, Docker, Kubernetes tooling, Jenkins, monitoring, Vault, and Harbor. |

## Role Summary

| Role | What It Configures |
| --- | --- |
| `ubuntu_base` | Common Ubuntu baseline and OS hardening prerequisites. |
| `docker` | Docker Engine and container runtime settings. |
| `kubernetes_dependencies` | kubelet, kubeadm, CNI, swap, sysctl, and containerd node settings. |
| `kubectl` | Kubernetes CLI for Jenkins/admin hosts. |
| `helm` | Helm CLI for chart operations. |
| `jenkins` | Jenkins controller service. |
| `monitoring_tools` | Node Exporter and Fluent Bit. |
| `vault` | HashiCorp Vault server. |
| `harbor` | Harbor registry with Trivy support. |

## Setup

Install required collections from `infrastructure/ansible`:

```bash
ansible-galaxy collection install -r collections/requirements.yml -p collections
```

Run the full configuration:

```bash
ansible-playbook playbooks/site.yml
```

Run a single layer:

```bash
ansible-playbook playbooks/harbor.yml
```

## Enterprise Best Practices

- Store secrets in HashiCorp Vault, Ansible Vault, or CI/CD secret stores.
- Do not commit real passwords, tokens, private keys, or certificates.
- Run playbooks from controlled CI/CD runners.
- Use separate inventories for dev, staging, and production.
- Keep package versions pinned for production.
- Test role changes in dev and staging before production.
- Use least privilege SSH and sudo access.
- Keep Jenkins, Vault, Harbor, and monitoring services behind TLS.

