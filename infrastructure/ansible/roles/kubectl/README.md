# Role: kubectl

Installs the Kubernetes command-line client.

## Responsibilities

- Installs a pinned `kubectl` version when available.
- Falls back to the repository default if the pinned package is unavailable.
- Holds the package to avoid surprise upgrades.

