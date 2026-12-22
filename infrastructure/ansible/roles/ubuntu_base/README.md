# Role: ubuntu_base

Configures baseline Ubuntu server settings used by every platform host.

## Responsibilities

- Updates apt cache.
- Optionally upgrades packages.
- Installs common operational packages.
- Configures timezone.
- Enables time synchronization through chrony.
- Loads Kubernetes/container networking kernel modules.
- Applies sysctl settings.
- Enables unattended security updates.

