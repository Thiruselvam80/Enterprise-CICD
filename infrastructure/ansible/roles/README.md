# Ansible Roles

This directory contains reusable Ansible roles for configuring Ubuntu-based DevOps platform servers.

## Role Explanation

| Role | Runs On | Purpose |
| --- | --- | --- |
| `ubuntu_base` | All Ubuntu servers | Baseline package setup, timezone, chrony, kernel modules, sysctl, and unattended security updates. |
| `docker` | Jenkins, Harbor, Kubernetes nodes | Installs Docker Engine, Buildx, Compose plugin, containerd, daemon logging limits, and systemd cgroup settings. |
| `kubernetes_dependencies` | Kubernetes nodes | Prepares nodes with swap disabled, Kubernetes apt repository, kubelet, kubeadm, CNI, containerd cgroups, and package holds. |
| `kubectl` | Jenkins and Kubernetes admin/control plane hosts | Installs the Kubernetes CLI without installing kubelet/kubeadm on non-node hosts. |
| `helm` | Jenkins and Kubernetes admin/control plane hosts | Installs Helm for chart validation, packaging, and operational administration. |
| `jenkins` | CI servers | Installs Jenkins LTS, Java runtime, HTTP port config, JVM options, home permissions, and service management. |
| `monitoring_tools` | All Ubuntu servers | Installs Node Exporter and optional Fluent Bit log forwarding to Loki. |
| `vault` | Vault servers | Installs Vault, configures raft storage, listener, TLS settings, JSON logs, directories, and service management. |
| `harbor` | Registry servers | Installs Harbor using the official installer, configures `harbor.yml`, enables Trivy, and manages Docker Compose services. |

## Role Layout

Each role follows this structure:

```text
role-name/
+---defaults/main.yml
+---tasks/main.yml
+---handlers/main.yml
+---templates/
+---meta/main.yml
\---README.md
```

Some roles omit handlers or templates when they are not needed.

