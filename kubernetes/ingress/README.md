# Ingress

This folder stores Kubernetes ingress setup.

Use it for ingress controller configuration, ingress classes, TLS routing, public/private entry points, and service exposure rules.

Production expectations:

- TLS enabled for all external traffic.
- Separate internal and external ingress classes.
- Centralized certificate management.
- Explicit routing per platform service and application.

