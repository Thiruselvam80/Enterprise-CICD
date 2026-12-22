# Role: jenkins

Installs and configures a Jenkins controller on Ubuntu.

## Responsibilities

- Installs Java runtime and Jenkins packages.
- Adds the Jenkins LTS apt repository.
- Configures Jenkins HTTP port.
- Configures JVM options.
- Ensures Jenkins home permissions.
- Enables and starts the Jenkins service.

## Production Notes

- Put Jenkins behind TLS and SSO.
- Store credentials in Jenkins credentials or Vault.
- Use dedicated agents for builds instead of running heavy workloads on the controller.

