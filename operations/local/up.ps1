#Requires -Version 7.2
[CmdletBinding()]
param(
    [switch]$Release,
    [string]$Helm='helm',
    [string]$Crane='crane',
    [string]$HarborChart='harbor/harbor',
    [string]$ArgoChart='argo/argo-cd'
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/../..").Path
if ((docker context show) -ne 'desktop-linux') { throw 'Select Docker Desktop Linux first.' }
docker desktop start --timeout 150
if ($LASTEXITCODE) { throw 'Start Docker Desktop.' }
$deadline = (Get-Date).AddMinutes(4)
do {
    $ready = kubectl --context docker-desktop get node desktop-control-plane -o 'jsonpath={.status.conditions[?(@.type=="Ready")].status}' 2>$null
    if ((Get-Date) -gt $deadline) { throw 'Docker Desktop kind node did not become ready.' }
    if ($ready -ne 'True') { Start-Sleep 4 }
} until ($ready -eq 'True')
& "$PSScriptRoot/lab.ps1" Start

if ($Release) {
    $null = Get-Command $Helm,$Crane -ErrorAction Stop
    & "$PSScriptRoot/lab.ps1" Registry -Helm $Helm -Chart $HarborChart
    & "$PSScriptRoot/ci.ps1"
    & "$PSScriptRoot/sonar.ps1"
    docker compose -p enterprise-cicd-smoke -f "$root/tests/compose.yaml" build
    if ($LASTEXITCODE) { throw 'Application build failed.' }
    & "$PSScriptRoot/scan.ps1" -Publish -Crane $Crane
    & "$PSScriptRoot/apps.ps1" Disconnect
    & "$PSScriptRoot/apps.ps1" Deploy -Helm $Helm
    & "$PSScriptRoot/gitops.ps1" -Install -Helm $Helm -Chart $ArgoChart
} else {
    # Recovery uses existing storage and images. The release path is separate.
    $worker = docker ps -a --filter "name=^/enterprise-lab-agent$" --filter 'label=enterprise.local=test-agent' --format '{{.Names}}'
    if ($worker -eq 'enterprise-lab-agent') {
        docker start $worker
        if ($LASTEXITCODE) { throw 'Worker restart failed.' }
    }
    foreach ($ns in 'enterprise-registry','enterprise-apps-lab') {
        kubectl --context docker-desktop -n $ns wait --for=condition=Available deployment --all --timeout=240s
        if ($LASTEXITCODE) { throw "Check deployments in $ns." }
    }
    & "$PSScriptRoot/lab.ps1" Forward
    & "$PSScriptRoot/apps.ps1" Forward
    & "$PSScriptRoot/gitops.ps1"
}
& "$PSScriptRoot/monitoring.ps1"
& "$PSScriptRoot/lab.ps1" Status
