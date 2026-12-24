#Requires -Version 7.2
param([string]$Helm='helm',[string]$Chart='argo/argo-cd',[switch]$Install)
. "$PSScriptRoot/lab.ps1" Helpers -Helm $Helm -Chart $Chart
$flags = @('--context','docker-desktop','-n','enterprise-argocd')
$folder = "$PSScriptRoot/gitops"
if ($Install) {
    if ($Chart -eq 'argo/argo-cd') {
        & $Helm repo add argo https://argoproj.github.io/argo-helm
        Assert-Native 'Argo Helm repository'
    }
    & $Helm upgrade --install argocd $Chart --version 10.20.13 --kube-context docker-desktop -n enterprise-argocd --create-namespace -f "$folder/values.yaml" --hide-notes --wait --timeout 4m
    Assert-Native 'Argo CD installation'
    kubectl --context docker-desktop apply -f "$folder/access.yaml"
    Assert-Native 'Argo CD namespace access'
    kubectl @flags apply -f "$folder/mirror.yaml"
    Assert-Native 'Lab Git service'
}
kubectl @flags rollout status deployment/lab-git --timeout=120s
Assert-Native 'Lab Git readiness'
$images = [ordered]@{}
foreach ($name in 'frontend','backend-api','payment-service') {
    $image = kubectl --context docker-desktop -n enterprise-apps-lab get deployment $name -o jsonpath='{.spec.template.spec.containers[0].image}'
    if ($LASTEXITCODE -or $image -notmatch "^enterprise-local/$($name):lab-[a-f0-9]{16}$") { throw "Unexpected lab release: $name" }
    $images[$name] = $image
}
$record = [ordered]@{apiVersion='v1';kind='ConfigMap';metadata=@{name='lab-release'};data=$images}
# This mirror receives only the record, not a clone of the developer's repository.
$commit = @'
cd /repos
if [ ! -d releases.git ]; then git init -q --initial-branch=main releases.git; fi
cd releases.git
tee release.json >/dev/null
git add release.json
if ! git diff --cached --quiet; then
  git -c user.name=lab -c user.email=lab@localhost commit -qm "Record local Helm releases"
fi
git rev-parse HEAD
'@
$rev = $record | ConvertTo-Json -Depth 5 -Compress | kubectl @flags exec -i deployment/lab-git -- sh -ec ($commit.Replace("`r",''))
if ($LASTEXITCODE -or $rev -notmatch '^[0-9a-f]{40}$') { throw 'Failed to record the lab release.' }
kubectl @flags apply -f "$folder/application.yaml"
Assert-Native 'Lab Argo CD application'
kubectl @flags annotate application lab-release argocd.argoproj.io/refresh=hard --overwrite
Assert-Native 'Refresh Git revision'
$deadline = (Get-Date).AddMinutes(3)
do {
    Start-Sleep 5
    $app = kubectl @flags get application lab-release -o json | ConvertFrom-Json
    Assert-Native 'Argo CD status'
    if ((Get-Date) -gt $deadline) { throw "Argo CD did not sync. $($app.status.conditions.message)" }
} until ($app.status.sync.status -eq 'Synced' -and $app.status.health.status -eq 'Healthy' -and $app.status.sync.revision -eq $rev)
$live = kubectl --context docker-desktop -n enterprise-apps-lab get configmap lab-release -o json | ConvertFrom-Json
Assert-Native 'Release record'
foreach ($key in $images.Keys) {
    if ($live.data.$key -ne $images[$key]) { throw "Argo CD record mismatch: $key" }
}
Write-Host "Argo CD synced and verified release $rev"
