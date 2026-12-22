# Role: docker

Installs Docker Engine and production daemon settings.

## Responsibilities

- Adds the official Docker apt repository.
- Installs Docker Engine, Buildx, Compose plugin, and containerd.
- Configures Docker logging limits.
- Enables `overlay2` storage driver.
- Enables `live-restore`.
- Uses the systemd cgroup driver for Kubernetes compatibility.
- Adds approved users to the `docker` group.

