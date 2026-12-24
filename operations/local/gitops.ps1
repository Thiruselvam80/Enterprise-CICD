#Requires -Version 7.2
param([string]$Helm='helm',[string]$Chart='argo/argo-cd',[switch]$Install,
      [switch]$Promote,[switch]$RollbackTest,[switch]$Preview)
. "$PSScriptRoot/lab.ps1" Helpers -Helm $Helm -Chart $Chart
$flags = @('--context','docker-desktop','-n','enterprise-argocd')
$apps = @('--context','docker-desktop','-n','enterprise-apps-lab')
$folder = "$PSScriptRoot/gitops"
$root = (Resolve-Path "$PSScriptRoot/../..").Path
$repo = 'https://github.com/Thiruselvam80/Enterprise-CICD.git'
$branch = 'lab-gitops'
$dir = "$state/release-repo"
$names = 'payment-service','backend-api','frontend'
if ($Install) {
    if ($Chart -eq 'argo/argo-cd') {
        & $Helm repo add argo https://argoproj.github.io/argo-helm
        Assert-Native 'Argo Helm repository'
    }
    & $Helm upgrade --install argocd $Chart --version 10.20.13 --kube-context docker-desktop -n enterprise-argocd --create-namespace -f "$folder/values.yaml" --hide-notes --wait --timeout 4m
    Assert-Native 'Argo CD installation'
    kubectl --context docker-desktop apply -f "$folder/access.yaml"
    Assert-Native 'Argo CD namespace access'
}
function BranchGit {
    $result = git -C $dir @args
    Assert-Native 'Release Git operation'
    $result
}
function Wait-Release($Revision) {
    kubectl @flags annotate application lab-release argocd.argoproj.io/refresh=hard --overwrite
    Assert-Native 'Refresh desired state'
    $deadline = (Get-Date).AddMinutes(4)
    do {
        Start-Sleep 5
        $app = kubectl @flags get application lab-release -o json | ConvertFrom-Json
        Assert-Native 'Argo status'
        if ((Get-Date) -gt $deadline) { throw "Sync timeout: $($app.status.conditions.message) $($app.status.operationState.message)" }
    } until ($app.status.sync.status -eq 'Synced' -and $app.status.health.status -eq 'Healthy' -and $app.status.sync.revision -eq $Revision)
    foreach ($name in $names) {
        kubectl @apps rollout status "deployment/$name" --timeout=120s
        Assert-Native "$name rollout"
    }
    & "$PSScriptRoot/apps.ps1" Disconnect
    & "$PSScriptRoot/apps.ps1" Forward
    & "$PSScriptRoot/apps.ps1" Test
    $probe = @'
import requests
r = requests.post("http://payment-service:8001/api/v1/payments/authorize", json={"customer_id":"probe","amount":5}, timeout=8)
assert r.status_code == 401, r.status_code
print("PASS: payment service rejects unauthenticated requests")
'@
    $probe | kubectl @apps exec -i deployment/frontend -- python -
    Assert-Native 'Payment authentication'
    Write-Host "Healthy GitOps revision: $Revision"
}
function Render-Release {
    $images = Get-Content "$state/verified-images.json" -Raw | ConvertFrom-Json
    $version = kubectl @apps get secret lab-payment -o jsonpath='{.metadata.resourceVersion}'
    if ($LASTEXITCODE -or $version -notmatch '^[0-9]+$') { throw 'Missing Vault-synced application credential.' }
    $dest = "$dir/manifests"
    $null = New-Item -ItemType Directory -Force -Path $dest
    foreach ($name in $names) {
        $image = $images.$name
        if ($image -notmatch "^127\.0\.0\.1:18081/enterprise-devops/$name@sha256:[0-9a-f]{64}$") { throw "Invalid reference: $name" }
        $repository,$digest = $image.Split('@')
        $values = @{
            image=@{repository=$repository;digest=$digest;pullPolicy='Always'}
            imagePullSecrets=@(@{name='lab-pull'})
        }
        if ($name -eq 'frontend') {
            $values.config = @{BACKEND_API_URL='http://backend-api'}
        } else {
            $values.extraEnv = @(@{name='PAYMENT_TOKEN';valueFrom=@{secretKeyRef=@{name='lab-payment';key='PAYMENT_TOKEN'}}})
            $values.podAnnotations = @{'enterprise.local/secret-version'="$version"}
        }
        $rendered = $values | ConvertTo-Json -Depth 10 | & $Helm template $name "$root/helm/charts/applications/$name" -n enterprise-apps-lab -f "$PSScriptRoot/apps.yaml" -f -
        Assert-Native "Render $name"
        $kinds = @($rendered | Where-Object { $_ -match '^kind:' } | Sort-Object)
        if (($kinds -join ',') -ne 'kind: ConfigMap,kind: Deployment,kind: Service,kind: ServiceAccount' -or
            ($rendered -match '^\s*(stringData|password|token|clientSecret):') -or
            !($rendered -match [regex]::Escape($image))) { throw "Unexpected manifests for $name" }
        $rendered | Set-Content "$dest/$name.yaml" -Encoding utf8
    }
    kubectl @apps apply --dry-run=server -f $dest
    Assert-Native 'Server dry run'
}
if (!$Promote -and !$RollbackTest -and !$Preview) {
    $rev = (git ls-remote $repo "refs/heads/$branch" | ForEach-Object { ($_ -split '\s')[0] })
    if ($LASTEXITCODE -or $rev -notmatch '^[a-f0-9]{40}$') { throw 'No GitOps release found.' }
    Wait-Release $rev
    return
}
if (!(Test-Path "$dir/.git")) {
    git init --quiet --initial-branch=$branch $dir
    Assert-Native 'Initialize isolated GitOps repository'
    BranchGit remote add origin $repo
}
if ((BranchGit remote get-url --push origin) -ne $repo -or (BranchGit branch --show-current) -ne $branch) { throw 'Unexpected GitOps repository.' }
$remote = BranchGit ls-remote origin "refs/heads/$branch"
$previous = $null
if ($remote) {
    $previous = ($remote -split '\s')[0]
    BranchGit fetch origin $branch
    BranchGit merge --ff-only FETCH_HEAD
    if ((BranchGit rev-parse HEAD) -ne $previous) { throw 'Local release history diverged.' }
}
if ($RollbackTest) {
    if (!$previous) { throw 'Rollback test requires a previously healthy deployment.' }
    # Only change an annotation. Never inject a bad image or interrupt real requests.
    $file = "$dir/manifests/frontend.yaml"
    $text = Get-Content $file -Raw
    $text = $text.Replace("kind: Deployment"+[Environment]::NewLine+"metadata:", "kind: Deployment"+[Environment]::NewLine+"metadata:"+[Environment]::NewLine+"  annotations: {enterprise.local/rollback-test: 'true'}")
    Set-Content $file $text -NoNewline -Encoding utf8
} else {
    Render-Release
}
BranchGit add -- manifests/frontend.yaml manifests/backend-api.yaml manifests/payment-service.yaml
$changed = @(BranchGit diff --cached --name-only)
if ($changed | Where-Object { $_ -notmatch '^manifests/(frontend|backend-api|payment-service)\.yaml$' }) { throw 'Unexpected staged release file.' }
if ($Preview) {
    BranchGit diff --cached --stat
    return
}
if ($changed.Count) {
    $message = if ($RollbackTest) { 'Exercise rollback of a lab annotation' } else { 'Promote verified local application digests' }
    BranchGit commit -m $message
    BranchGit push origin "HEAD:refs/heads/$branch"
}
$rev = BranchGit rev-parse HEAD
try {
    kubectl @flags apply -f "$folder/application.yaml"
    Assert-Native 'GitHub application'
    Wait-Release $rev
    if ($RollbackTest) { throw 'Simulated post-deploy failure' }
} catch {
    $reason = $_.Exception.Message
    if (!$previous -or $rev -eq $previous) { throw }
    $current = BranchGit ls-remote origin "refs/heads/$branch"
    if (($current -split '\s')[0] -ne $rev) { throw 'Newer release exists; refusing to revert it.' }
    BranchGit revert --no-edit $rev
    BranchGit push origin "HEAD:refs/heads/$branch"
    Wait-Release (BranchGit rev-parse HEAD)
    if ($RollbackTest -and $reason -eq 'Simulated post-deploy failure') {
        Write-Host 'PASS: automatic rollback restored the previous release.'
    } else { throw "Rolled back release: $reason" }
}
