# Windows lab

Run PowerShell 7.2 or newer in the repository root. Use Docker Desktop in Linux container mode with Kubernetes enabled, the docker-desktop context, a default StorageClass, kubectl and Helm 3. This isolated lab is separate from the root bootstrap example and the tests/compose.yaml smoke stack. No cloud account is required.

## Windows release lab

Use the Docker Desktop kind backend (desktop-linux, docker-desktop, single node desktop-control-plane). Reserve the enterprise-* lab namespaces for this project. From PowerShell 7 at the project root:

~~~powershell
# Recover installed services, registry routing, GitOps, monitoring and the runner
.\operations\local\up.ps1
# Inspect, start a release or stop the runner
.\operations\local\runner.ps1 Status
.\operations\local\runner.ps1 Build
.\operations\local\runner.ps1 Stop
.\operations\local\runner.ps1 Start
~~~

The [release job](http://127.0.0.1:18080/job/lab-release/) checks GitHub main every five minutes after its initial build. No public webhook is opened. Jenkins checks out main and tests all three apps in a disposable Python environment on the worker. A Windows process watches the job's fixed input steps, runs the corresponding gates and reports success or abort. It accepts only a clean checkout on main matching the exact GitHub revision. For changes made elsewhere, review and fast-forward the local checkout first, then start a build. Do not edit files during builds. This runner is a trusted local development tool, not an untrusted PR executor. Never manually approve its gates. No Docker socket, Git write token or Vault root is installed in Jenkins.

1. **sonar.ps1** runs private quality gates with short-lived per-project tokens and revokes each token in a finally block. Check the admin token list after a forced termination.
2. **scan.ps1** checks exported builds for high/critical findings, publishes verified archives to loopback Harbor with temporary Crane credentials and calls **sign.ps1** to sign each digest and verify its public-key signature. No public transparency log or external timestamp is used. Signing is enforced by the release script, not a Kubernetes admission policy. Protect the encrypted key and its DPAPI passphrase. Temporary enterprise-scan-* directories may need cleanup after a forced shutdown.
3. **secrets.ps1** creates the payment credential and a 90-day pull-only Harbor robot once in Vault KV v2. It syncs the values to lab-payment and lab-pull on setup/recovery. This is a host-mediated sync, not continuous secret rotation. Renew the robot before expiry. After rotating a secret, resync and run a release. Only backend and payment receive PAYMENT_TOKEN. Unauthenticated authorizations must return 401. The isolated Compose smoke tests do not configure authentication.
4. **gitops.ps1** renders ConfigMaps, ServiceAccounts, Services and Deployments from the Helm charts, performs a server dry run and commits only the three manifests to the public lab-gitops branch. The cluster pulls immutable references using a node-specific containerd mapping for 127.0.0.1:18081 to the in-cluster Harbor service. HTTP is lab-only. Argo CD watches GitHub directly and uses namespace-scoped RBAC, self-healing and pruning. Do not upgrade or uninstall old Helm releases over Argo-managed workloads.
5. If sync, rollout, application or authentication checks fail after a promotion, the script reverts its own commit when the branch is unchanged and checks the previous release. Initial deployments have no previous release. A later monitoring failure stops the pipeline without reverting. Test rollback on an idle, healthy installation with **gitops.ps1 -RollbackTest**; it adds and then reverts a harmless public annotation commit.
6. **monitoring.ps1** checks seven Prometheus targets, five dashboards and three service labels in Loki. Grafana and Prometheus data are disposable; Loki has a local PVC. The node exporter sees Docker Desktop Linux filesystems, not Windows drives. Ingress is disabled. Use the Loki query {namespace="enterprise-apps-lab"}.

## First installation

Use a trusted checkout and Git credentials authorized to push lab-gitops. The development runner and manifest path target Thiruselvam80/Enterprise-CICD; change them before using a fork. Install Helm 3 and Crane on PATH or under %LOCALAPPDATA%\Enterprise-CICD\lab\tools. Put the official Cosign v3.1.7 Windows amd64 binary there as cosign.exe; sign.ps1 checks the pinned hash. Use the same Windows account on recovery. The GitOps branch contains environment-specific digests; do not share it between independent clusters.

~~~powershell
.\operations\local\lab.ps1 Start
docker exec enterprise-lab-jenkins-1 jenkins-plugin-cli --plugin-download-directory /var/jenkins_home/plugins --plugins workflow-aggregator git credentials-binding junit ws-cleanup timestamper ansicolor ssh-agent sonar
docker restart enterprise-lab-jenkins-1
.\operations\local\up.ps1 -Release
.\operations\local\runner.ps1 Build
~~~

After editing the trusted job definition, run runner.ps1 Install while idle. Stop and restart the runner after changing its own code. Its PID and logs live in %LOCALAPPDATA%\Enterprise-CICD\lab. The Jenkins test worker has a read-only mount of apps for the legacy lab-test-* jobs. The release job uses GitHub checkout instead. The single-user lab uses local admin credentials for setup and publication, not production IAM or managed keys. Cloud provisioning and Slack delivery are disabled.

## Individual services

```powershell
.\operations\local\lab.ps1 Start
.\operations\local\lab.ps1 Registry
.\operations\local\lab.ps1 Status
```

- Start brings up Jenkins, PostgreSQL, SonarQube and Vault. It initializes a new lab Vault once and unseals it on subsequent starts. To recover a single service, run the same script with Vault or Sonar. The Sonar action also starts its database.
- Registry installs the Harbor chart only if it is missing. It waits for the deployments, forwards port 18081 on loopback, then creates or checks the private enterprise-devops project. If Helm is not on PATH, pass -Helm with the full path to helm.exe. Pass -Chart with the path to the matching harbor-1.20.0.tgz for an offline chart. Container images must still be available. The optional Trivy adapter is off to conserve memory; pipeline scans require a separate Trivy CLI.
- After a reboot, run Start, then Forward to reconnect an existing registry. Configure verifies the API logins and project and unseals Vault if needed. Status reports web and API readiness, not proof that Jenkins jobs are configured.
- Stop stops the Compose services and the managed port forward. It does not delete volumes, uninstall Harbor or shut down Kubernetes. Keep the namespace and PVCs if you want to reuse your images.

## Access

The Sonar action creates or checks the private projects enterprise-frontend, enterprise-backend-api and enterprise-payment-service. These match the three Jenkins job definitions. This does not run a scan or issue a scanner token.

| Component | Local URL | Sign-in |
| --- | --- | --- |
| Jenkins | http://127.0.0.1:18080 | admin after ci.ps1 |
| Frontend | http://127.0.0.1:15000 | Test data only |
| Grafana | http://127.0.0.1:13000 | admin after monitoring.ps1 |
| SonarQube | http://127.0.0.1:19000 | admin and the generated local password after the first successful Sonar configuration |
| Harbor | http://127.0.0.1:18081 | admin and the generated local password |
| Vault | http://127.0.0.1:18200/ui/ | Use the lab token only for setup. Create limited credentials for applications. |

For the Jenkins admin password (initial unlock code before automated setup), run the following in a private terminal. Substitute grafana, sonarqube or harbor to retrieve the corresponding local password. The lab-only vault-root and vault-unseal entries are sensitive recovery material; do not use either in pipelines, logs or chat.

```powershell
.\operations\local\lab.ps1 Credential -Service jenkins
```

The script stores encrypted credential files under %LOCALAPPDATA%\Enterprise-CICD\lab using Windows DPAPI. Only use the originating Windows account on this machine. The service runtimes also use local Docker environment variables and Kubernetes Secrets. Do not publish unredacted manifests, Docker inspect output or terminal transcripts. This is a single-user development environment, not a production secret boundary. Use only disposable data; the unseal key and root token are stored under one Windows account. If you rotate a password directly in a service, update your recovery process before rerunning Configure.
