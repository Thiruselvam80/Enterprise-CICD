"""Offline checks: Python 3.12, PyYAML, jsonschema, promql-parser, kubectl, Helm 3."""
import json
import os
from pathlib import Path
import subprocess
import sys

from jsonschema import Draft7Validator
from promql_parser import parse
import yaml

ROOT = Path(__file__).resolve().parents[1]
os.chdir(ROOT)
HELM = os.getenv("HELM", "helm")


def run(*args, cwd=ROOT):
    return subprocess.check_output(args, cwd=cwd, text=True, encoding="utf-8")


# Helm CRDs use a bare "=" enum. PyYAML assigns it the legacy YAML value tag.
yaml.CSafeLoader.add_constructor("tag:yaml.org,2002:value", yaml.CSafeLoader.construct_scalar)


def load(text):
    return [d for d in yaml.load_all(text, Loader=yaml.CSafeLoader) if d]


def render(folder):
    return load(run("kubectl", "kustomize", folder))


lab = ROOT / "operations/local"
services = yaml.safe_load((lab / "compose.yaml").read_text())["services"]
for name, service in services.items():
    for binding in service.get("ports", []):
        assert binding.startswith("127.0.0.1:"), f"{name} must be loopback only"
    assert "docker.sock" not in str(service.get("volumes", [])), name
    assert service.get("healthcheck"), name
assert not services["db"].get("ports")
assert services["db"]["networks"] == ["database"]
harbor = yaml.safe_load((lab / "harbor.yaml").read_text())
assert harbor["expose"]["type"] == "clusterIP"
assert harbor["externalURL"] == "http://127.0.0.1:18081"
assert "harborAdminPassword" not in harbor
for app in ("frontend", "backend-api", "payment-service"):
    job = Path(f"ci/jenkins/jobs/{app}.Jenkinsfile").read_text()
    assert f"sonarProjectKey: 'enterprise-{app}'" in job
print("Local service isolation checks OK")

lab_stack = render("operations/local/monitoring")
for obj in lab_stack:
    if obj["kind"] in ("ClusterRole", "Role"):
        for rule in obj["rules"]:
            assert set(rule["verbs"]) <= {"get", "list", "watch"}
            assert set(rule["resources"]) <= {"nodes", "nodes/metrics", "namespaces"}
    if obj["kind"] == "Service":
        assert obj["spec"].get("type", "ClusterIP") == "ClusterIP"
    if obj["kind"] == "DaemonSet":
        agent = obj["spec"]["template"]["spec"]["containers"][0]
        assert {"name": "APP_NAMESPACE", "value": "enterprise-apps-lab"} in agent["env"]
project, application = load((lab / "gitops/application.yaml").read_text())
assert {(item["group"], item["kind"]) for item in project["spec"]["namespaceResourceWhitelist"]} == {
    ("", "ConfigMap"), ("", "Service"), ("", "ServiceAccount"), ("apps", "Deployment")
}
source = application["spec"]["source"]
assert source["repoURL"] in project["spec"]["sourceRepos"]
assert source["targetRevision"] == "lab-gitops" and source["path"] == "manifests"
assert application["spec"]["destination"]["namespace"] == "enterprise-apps-lab"
assert application["spec"]["syncPolicy"]["automated"]["selfHeal"]
assert not yaml.safe_load((lab / "gitops/values.yaml").read_text())["createClusterRoles"]
print("Lab monitoring and GitOps scope OK")


for path in Path("apps").glob("*/*/tests"):
    print(run(sys.executable, "-B", "-m", "pytest", "-q", "-p", "no:cacheprovider", "tests",
              cwd=path.parent).strip())

# Enforce a single Git source and ensure every referenced path exists locally.
prod = Path("cd/argocd/applications/prod")
projects = {d["metadata"]["name"]: d["spec"] for path in Path("cd/argocd/projects").glob("*.yaml")
            for d in load(path.read_text())}
for path in prod.glob("*.yaml"):
    spec = yaml.safe_load(path.read_text())["spec"]
    project = projects[spec["project"]]
    assert spec["destination"] in project["destinations"], path
    for source in spec.get("sources", [spec.get("source")]):
        assert source["repoURL"] in project["sourceRepos"], path
        if "path" in source:
            assert Path(source["path"]).is_dir(), path
        for filename in source.get("helm", {}).get("valueFiles", []):
            base = ROOT if filename.startswith("$values/") else Path(source["path"])
            assert (base / filename.removeprefix("$values/")).is_file(), filename
print("Argo CD source paths and destinations valid")

for chart in Path("helm/charts/applications").glob("*/Chart.yaml"):
    app = chart.parent.name
    local_args = [str(chart.parent), "-f", str(lab / "apps.yaml"), "--set-string",
                  f"image.repository=enterprise-local/{app},image.tag=lab-test"]
    local = {d["kind"]: d for d in load(run(HELM, "template", app, *local_args))}
    assert not {"Ingress", "HorizontalPodAutoscaler"}.intersection(local)
    assert local["Deployment"]["spec"]["replicas"] == 1
    assert local["Service"]["spec"]["type"] == "ClusterIP"
    assert not local["Deployment"]["spec"]["template"]["spec"].get("imagePullSecrets")
    values = f"gitops/environments/prod/applications/{app}/values.yaml"
    digest = "sha256:" + "a" * 64
    args = [str(chart.parent), "-f", values, "--set-string", "image.digest=" + digest]
    run(HELM, "lint", *args, "--strict")
    manifests = {d["kind"]: d for d in load(run(HELM, "template", app, *args))}
    container = manifests["Deployment"]["spec"]["template"]["spec"]["containers"][0]
    assert container["image"].endswith("@" + digest)
    assert container["securityContext"]["readOnlyRootFilesystem"]
    assert manifests["Service"]["spec"]["ports"][0]["name"] == "http"
    assert ("Ingress" in manifests) == (app != "payment-service")
    print("Helm:", app, "OK")

foundation = render("kubernetes/production")
secrets = render("kubernetes/secrets")
monitoring = render("observability")
logging = render("observability/logging")
assert sum(d["kind"] == "NetworkPolicy" for d in foundation) >= 5
assert sum(d["kind"] == "ExternalSecret" for d in secrets) == 3
assert any(d["kind"] == "StatefulSet" for d in logging)
assert any(d["kind"] == "DaemonSet" for d in logging)
dashboards = set()
queries = 0
alerts = 0
for d in monitoring:
    if d["kind"] == "PrometheusRule":
        for group in d["spec"]["groups"]:
            for rule in group["rules"]:
                parse(rule["expr"])
                alerts += 1
    if d["kind"] == "ConfigMap":
        assert d["metadata"]["labels"]["grafana_dashboard"] == "1"
        dashboard = json.loads(next(iter(d["data"].values())))
        dashboards.add(dashboard["uid"])
        for panel in dashboard["panels"]:
            for target in panel["targets"]:
                parse(target["expr"].replace("$__rate_interval", "5m"))
                queries += 1
assert len(dashboards) == 5 and alerts >= 14
print(f"{len(dashboards)} dashboards, {queries} queries, {alerts} alerts parsed")

# Pin upstream schemas to the exact releases in the GitOps applications.
for name, resources in [("observability", monitoring), ("external-secrets", secrets)]:
    spec = yaml.safe_load((prod / f"{name}.yaml").read_text())["spec"]
    src = spec["sources"][0] if "sources" in spec else spec["source"]
    chart, version = src["chart"], src["targetRevision"]
    args = [HELM, "template", src.get("helm", {}).get("releaseName", name)]
    if os.environ.get("CHART_CACHE"):
        args += [str(Path(os.environ["CHART_CACHE"]) / f"{chart}-{version}.tgz")]
    else:
        args += [chart, "--repo", src["repoURL"], "--version", str(version)]
    args += ["--namespace", spec["destination"]["namespace"], "--include-crds"]
    if name == "observability":
        args += ["-f", "gitops/environments/prod/platform/observability/kube-prometheus-stack-values.yaml"]
    else:
        for key, value in src["helm"]["valuesObject"].items():
            args += ["--set", f"{key}={str(value).lower()}"]
    rendered = load(run(*args))
    schemas = {}
    for obj in rendered:
        if obj["kind"] == "CustomResourceDefinition":
            for v in obj["spec"]["versions"]:
                schemas[obj["spec"]["names"]["kind"], v["name"]] = v["schema"]["openAPIV3Schema"]
        assert obj["metadata"].get("namespace") != "kube-system"
    for obj in resources:
        if "/" in obj["apiVersion"]:
            schema = schemas[obj["kind"], obj["apiVersion"].split("/")[1]]
            errors = list(Draft7Validator(schema).iter_errors(obj))
            assert not errors, (obj["kind"], errors[0].message)
    print(chart, version, "render and custom resource validation OK")
