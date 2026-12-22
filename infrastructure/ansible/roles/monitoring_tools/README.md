# Role: monitoring_tools

Installs host-level monitoring and logging tools.

## Responsibilities

- Installs Prometheus Node Exporter.
- Creates a hardened systemd unit for Node Exporter.
- Optionally installs Fluent Bit.
- Configures Fluent Bit to ship host logs to Loki.
- Enables monitoring services at boot.

## Production Notes

- Expose Node Exporter only to trusted Prometheus servers.
- Route logs to Loki or the enterprise SIEM.
- Avoid logging secrets or payment-sensitive data.

