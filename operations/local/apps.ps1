#Requires -Version 7.2
[CmdletBinding()]
param(
    [ValidateSet('Deploy','Forward','Test','Status','Disconnect')]
    [string]$Action = 'Status',
    [string]$Helm = 'helm'
)
$ErrorActionPreference = 'Stop'
$namespace = 'enterprise-apps-lab'
$context = 'docker-desktop'
$k = @('--context',$context,'--namespace',$namespace)
$root = (Resolve-Path "$PSScriptRoot/../..").Path
$base = 'http://127.0.0.1:15000'
$state = Join-Path $env:LOCALAPPDATA 'Enterprise-CICD\lab'

if ($Action -eq 'Deploy') {
    $managed = kubectl --context docker-desktop -n enterprise-argocd get applications.argoproj.io lab-release --ignore-not-found -o jsonpath='{.spec.source.targetRevision}'
    if ($managed -eq 'lab-gitops') { throw 'Argo CD owns these deployments. Use the lab-release Jenkins job.' }
    if ((docker context show) -ne 'desktop-linux') { throw 'Select the local Docker Desktop Linux context first.' }
    $apps = 'payment-service','backend-api','frontend'
    foreach ($app in $apps) {
        $image = "enterprise-local/$($app):smoke"
        $id = docker image inspect $image --format '{{.Id}}'
        if ($LASTEXITCODE -ne 0) { throw 'Build the smoke images first (see local README).' }
        # Docker Desktop kind uses its image mirror. Give each build a unique cache key.
        $tag = 'lab-' + $id.Substring(7,16)
        $repository = "enterprise-local/$app"
        docker image tag $image "$($repository):$tag"
        if ($LASTEXITCODE) { throw "Could not tag $app" }
        $argsHelm = @('upgrade','--install',$app,"$root/helm/charts/applications/$app",
            '--kube-context',$context,'--namespace',$namespace,'--create-namespace',
            '-f',"$PSScriptRoot/apps.yaml",'--set-string',"image.repository=$repository,image.tag=$tag")
        if ($app -eq 'frontend') { $argsHelm += @('--set-string','config.BACKEND_API_URL=http://backend-api') }
        & $Helm @argsHelm
        if ($LASTEXITCODE) { throw "Helm release failed: $app" }
    }
    foreach ($app in $apps) {
        kubectl @k rollout status "deployment/$app" --timeout=180s
        if ($LASTEXITCODE) { throw "Deployment unavailable: $app" }
    }
}

if ($Action -in 'Deploy','Forward','Disconnect') {
    $null = New-Item -Type Directory -Force -Path $state
    $pidFile = Join-Path $state 'frontend.pid'
    $forward = if (Test-Path $pidFile) { Get-Process -Id ([int](Get-Content $pidFile)) -ErrorAction SilentlyContinue }
    $ownsForward = $forward.ProcessName -eq 'kubectl' -and $forward.CommandLine -like '*enterprise-apps-lab port-forward*service/frontend 15000:80*'
    if ($Action -eq 'Disconnect') {
        if ($ownsForward) { Stop-Process -Id $forward.Id }
        return
    }
    if (!$ownsForward) {
        $flags = $k + @('port-forward','--address','127.0.0.1','service/frontend','15000:80')
        $forward = Start-Process -FilePath (Get-Command kubectl.exe).Source -ArgumentList $flags -WindowStyle Hidden -PassThru -RedirectStandardOutput "$state/frontend.log" -RedirectStandardError "$state/frontend.err"
        $forward.Id | Set-Content $pidFile
        Start-Sleep 3
        if ($forward.HasExited) { throw "Forward failed. See $state/frontend.err" }
    }
}
if ($Action -eq 'Status') {
    kubectl @k get pods,svc
    if ($LASTEXITCODE) {throw 'Cannot read lab namespace'}
} else {
    $health = Invoke-RestMethod "$base/health" -NoProxy -TimeoutSec 10
    if ($health.status -ne 'healthy' -or $health.service -ne 'frontend') { throw 'Unexpected frontend response' }
    Write-Host "Frontend is available at $base"
}
if ($Action -in 'Deploy','Test') {
    # Exercise the actual ClusterIP routes from the running frontend.
    Get-Content -Raw "$root/tests/smoke.py" | kubectl @k exec -i deployment/frontend -- python -
    if ($LASTEXITCODE) {throw 'Kubernetes smoke test failed'}
}
