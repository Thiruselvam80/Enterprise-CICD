# Windows lab

Run PowerShell 7.2 or newer in the repository root. Use Docker Desktop in Linux container mode with Kubernetes enabled, the docker-desktop context, a default StorageClass, kubectl and Helm 3. This isolated lab is separate from the root bootstrap example and the tests/compose.yaml smoke stack. No cloud account is required.

## Full lab

Use the Docker Desktop **kind** backend with one node named desktop-control-plane. The application namespace is enterprise-apps-lab. Run from a trusted checkout; the setup uses local Jenkins administrator access. Reserve the enterprise-* lab namespaces for this project. No cloud resources, public ingress or production GitOps bootstrap are used.

```powershell
# Existing installation: restart, reconnect and verify.
.\operations\local\up.ps1

# First installation or a new release: requires Helm 3 and Crane on PATH.
.\operations\local\up.ps1 -Release
```

For local tool paths pass -Helm and -Crane. To use downloaded charts pass -HarborChart and -ArgoChart with harbor-1.20.0.tgz and argo-cd-10.20.13.tgz. Package downloads, SonarScanner and the Trivy database require network access. Recovery does not require Helm or Crane. Use the same Windows account. Do not run releases concurrently or edit the source during a release.

1. **ci.ps1** finishes only an empty Jenkins wizard, disables controller builds and creates three lab-test-* jobs. One disposable non-root worker mounts apps read-only and runs pytest. This is a local test harness, not a multibranch production pipeline. Jenkins plugins are not required for these jobs.
2. **sonar.ps1** checks the scanner checksum and runs one private project analysis per service. A project token is revoked in a finally block. The release stops on failed quality gates. If interrupted, revoke any remaining enterprise-*-lab-* tokens in SonarQube.
3. **scan.ps1** checks the three exported images using Trivy. With -Publish it sends the same archives to private, loopback-only Harbor after all checks pass and validates remote configs and layers. Crane uses a temporary Docker config removed on exit. The lab uses the Harbor admin, not production robot credentials. A forced termination may leave a temporary enterprise-scan-* directory; protect and remove it before retrying.
4. **apps.ps1** installs the images through Helm from Docker Desktop's local cache. The frontend smoke test exercises both simulated payment outcomes. A failed deployment may leave a partial rollout; inspect Helm history before retrying.
5. **gitops.ps1** installs a controller without a public UI and a read-only Git service inside enterprise-argocd. It publishes the three deployed image references as a Git commit. Argo CD reconciles only a lab-release ConfigMap in enterprise-apps-lab, not the Helm workloads. The Git mirror is ephemeral and regenerated from the deployed tags during recovery. Inspect with `kubectl --context docker-desktop -n enterprise-argocd get applications`. This does not require GitHub credentials.
6. **monitoring.ps1** provisions Grafana, Prometheus, kube-state-metrics, node exporter, Loki and Fluent Bit. It checks seven targets, five dashboards and application log labels. Run with -TestOnly to recheck. Grafana and Prometheus are disposable; Loki uses a local PVC. The node exporter sees the Docker Desktop Linux VM/container filesystems, not Windows drives. Ingress panels have no traffic in the local lab. Query Loki with `{namespace="enterprise-apps-lab"}`.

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

## Kubernetes application lab

These commands use the docker-desktop cluster and desktop-linux engine. Deploy builds no images itself. From the repository root:

```powershell
docker compose -p enterprise-cicd-smoke -f tests/compose.yaml build
.\operations\local\apps.ps1 Deploy
.\operations\local\apps.ps1 Status
.\operations\local\apps.ps1 Test
```

Pass -Helm with the full path to helm.exe if Helm 3 is not on PATH. The script tags each locally built image by ID and uses the Docker Desktop image mirror. It installs one replica per service under enterprise-apps-lab with no public ingress, no HPA and no production image credentials. Only the frontend is forwarded to http://127.0.0.1:15000 on Windows. The test checks internal HTTP, metrics and simulated payment outcomes. Do not submit real payment data.

After restarting Docker Desktop, wait for the pods to become ready, run `.\operations\local\apps.ps1 Forward` and then Test. Disconnect stops the frontend port forward without deleting the Kubernetes workloads. The separate lab.ps1 Stop command affects only the supporting Compose services and Harbor port forward.

The host-only Harbor port is not the Docker Linux VM's localhost. Use a host-native registry client such as Crane for loopback tests. The local Helm releases use the image cache, not CI/CD promotion or automatic deployment from Harbor. Never configure insecure remote registry access to work around the loopback distinction.

## Checks and next steps

Check image pull problems with `kubectl --context docker-desktop -n enterprise-registry get events --sort-by=.lastTimestamp`. After transient download failures, retry Registry with the same credentials. Do not reset Docker Desktop, remove the persistent volumes or uninstall a release to fix a download timeout. If the port forward exits, rerun Forward.

The controller can reach SonarQube at http://sonarqube:9000 on the private Compose network. Its loopback address is not the Windows host. The registry URL is for the host, not the address to use from a remote agent or production Kubernetes. Do not use the production overlay or grant the Jenkins controller Docker socket access. For a real pipeline, configure a dedicated build agent, scoped tokens and a registry endpoint reachable by that agent and the target cluster. See [Jenkins prerequisites](../../ci/jenkins/credentials/README.md) and the [release checklist](../RUNBOOK.md).
