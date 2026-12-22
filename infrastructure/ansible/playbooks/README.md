# Ansible Playbooks

These playbooks compose the platform roles into repeatable server configurations.

## Files

| Playbook | Purpose |
| --- | --- |
| `site.yml` | Runs the full Ansible configuration in the recommended order. |
| `ubuntu-servers.yml` | Applies baseline Ubuntu configuration to every server. |
| `docker.yml` | Installs Docker on Jenkins, Harbor, and Kubernetes hosts. |
| `kubernetes-dependencies.yml` | Prepares Kubernetes nodes and installs admin tools on control plane hosts. |
| `jenkins.yml` | Configures Jenkins CI servers with Docker, kubectl, Helm, and Jenkins. |
| `vault.yml` | Configures Vault servers. |
| `harbor.yml` | Configures Harbor registry servers. |
| `monitoring-tools.yml` | Installs host monitoring and log forwarding tools. |

## Usage

Run from `infrastructure/ansible`:

```bash
ansible-playbook playbooks/site.yml
```

Run a single layer:

```bash
ansible-playbook playbooks/jenkins.yml
```

