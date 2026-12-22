# ConfigMaps

This folder stores non-sensitive Kubernetes configuration.

Use ConfigMaps for application settings, platform configuration, dashboards, logging parsers, feature flags, and environment-specific non-secret values.

Production expectations:

- Keep sensitive values out of ConfigMaps.
- Version configuration changes through Git.
- Separate shared defaults from production overrides.
- Restart or reload workloads intentionally when configuration changes.

