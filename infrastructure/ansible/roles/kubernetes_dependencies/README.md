# Role: kubernetes_dependencies

Prepares Ubuntu servers to run Kubernetes control plane or worker components.

## Responsibilities

- Disables swap.
- Adds the Kubernetes package repository.
- Installs `kubelet`, `kubeadm`, and CNI packages.
- Configures containerd to use systemd cgroups.
- Holds Kubernetes packages to avoid uncontrolled upgrades.
- Enables kubelet.

