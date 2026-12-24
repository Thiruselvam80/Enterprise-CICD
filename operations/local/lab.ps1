#Requires -Version 7.2
[CmdletBinding()]
param(
    [ValidateSet('Start','Vault','Sonar','Registry','Forward','Configure','Status','Stop','Credential','Helpers')]
    [string]$Action = 'Status',
    [ValidateSet('jenkins','sonarqube','harbor','vault-root','vault-unseal','grafana')]
    [string]$Service,
    [string]$Helm = 'helm',
    [string]$Chart = 'harbor/harbor'
)
$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'Use PowerShell 7 on Windows. Secret storage uses Windows DPAPI.' }
$state = Join-Path $env:LOCALAPPDATA 'Enterprise-CICD\lab'
$context = 'docker-desktop'
$namespace = 'enterprise-registry'
$compose = @('compose','-p','enterprise-lab','-f',(Join-Path $PSScriptRoot 'compose.yaml'))
$registry = 'http://127.0.0.1:18081'
$sonar = 'http://127.0.0.1:19000'
$vault = 'http://127.0.0.1:18200'
$null = New-Item -Path $state -ItemType Directory -Force

function Save-LocalSecret($Name, [string]$Value) {
    $file = Join-Path $state "$Name.dpapi"
    if (-not $Value -or (Test-Path $file)) { throw "Refusing to overwrite $Name" }
    $secure = ConvertTo-SecureString $Value -AsPlainText -Force
    $secure | ConvertFrom-SecureString | Set-Content -LiteralPath $file -NoNewline
}

function Get-LocalSecret($Name, [int]$CreateLength = 0) {
    $file = Join-Path $state "$Name.dpapi"
    if (!(Test-Path $file) -and $CreateLength) {
        $raw = [System.Security.Cryptography.RandomNumberGenerator]::GetBytes($CreateLength)
        Save-LocalSecret $Name ([Convert]::ToHexString($raw).Substring(0,$CreateLength))
    }
    $secure = Get-Content -LiteralPath $file -Raw | ConvertTo-SecureString
    [System.Net.NetworkCredential]::new('', $secure).Password
}

function Assert-Native($Step) {
    if ($LASTEXITCODE -ne 0) { throw "$Step failed (exit $LASTEXITCODE)" }
}

function Admin-Header($Password) {
    $bytes = [Text.Encoding]::UTF8.GetBytes("admin:$Password")
    @{Authorization = 'Basic ' + [Convert]::ToBase64String($bytes)}
}

function Test-LocalUrl($Uri) {
    try {
        (Invoke-WebRequest $Uri -TimeoutSec 5 -NoProxy -SkipHttpErrorCheck).StatusCode
    } catch { 0 }
}

function Test-JsonStatus($Uri, $Expected) {
    try {
        $response = Invoke-RestMethod $Uri -NoProxy -TimeoutSec 5
        return $response.status -eq $Expected
    } catch { return $false }
}

function Start-RegistryForward {
    $log = Join-Path $state 'forward.log'
    if (Test-Path "$state/forward.pid") {
        $forward = Get-Process -Id ([int](Get-Content "$state/forward.pid")) -ErrorAction SilentlyContinue
        if ($forward.ProcessName -eq 'kubectl' -and $forward.CommandLine -like '*enterprise-registry port-forward*service/harbor 18081:80*') {
            if ((Test-LocalUrl "$registry/api/v2.0/ping") -eq 200) { return }
            throw 'The existing Harbor forward is not ready. Check the pods and retry.'
        }
    }
    if (Get-NetTCPConnection -State Listen -LocalPort 18081 -ErrorAction SilentlyContinue) {
        throw 'Port 18081 is in use. Check the existing listener before forwarding.'
    }
    $proc = Start-Process -FilePath (Get-Command kubectl.exe).Source -WindowStyle Hidden -PassThru -ArgumentList @(
        '--context',$context,'-n',$namespace,'port-forward','--address','127.0.0.1','service/harbor','18081:80'
    ) -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    $proc.Id | Set-Content -LiteralPath (Join-Path $state 'forward.pid')
    for ($i=0; $i -lt 30; $i++) {
        if ($proc.HasExited) { throw "Forward exited. See $log.err" }
        if ((Test-LocalUrl "$registry/api/v2.0/ping") -eq 200) { return }
        Start-Sleep 2
    }
    throw 'Harbor is not ready. Check the enterprise-registry pods.'
}

function Initialize-LabVault {
    $seal = Invoke-RestMethod "$vault/v1/sys/seal-status" -NoProxy
    if (!$seal.initialized) {
        if ((Test-Path "$state/vault-root.dpapi") -or (Test-Path "$state/vault-unseal.dpapi")) {
            throw 'Vault is empty but recovery material exists. Check the volume before proceeding.'
        }
        # Single-share initialization is for this isolated, disposable lab only.
        $init = Invoke-RestMethod "$vault/v1/sys/init" -Method Put -NoProxy -ContentType application/json -Body '{"secret_shares":1,"secret_threshold":1}'
        Save-LocalSecret 'vault-unseal' $init.keys_base64[0]
        Save-LocalSecret 'vault-root' $init.root_token
    }
    if ($seal.sealed) {
        $body = @{key=Get-LocalSecret 'vault-unseal'} | ConvertTo-Json
        $seal = Invoke-RestMethod "$vault/v1/sys/unseal" -Method Put -NoProxy -ContentType application/json -Body $body
        if ($seal.sealed) { throw 'Vault remains sealed.' }
    }
    $headers = @{'X-Vault-Token'=Get-LocalSecret 'vault-root'}
    $mounts = Invoke-RestMethod "$vault/v1/sys/mounts" -NoProxy -Headers $headers
    if (!$mounts.'kv/') {
        $null = Invoke-RestMethod "$vault/v1/sys/mounts/kv" -NoProxy -Method Post -Headers $headers -ContentType application/json -Body '{"type":"kv","options":{"version":"2"}}'
    }
    Write-Host 'Vault is unsealed with KV v2 at kv/.'
}

function Initialize-LabSonar {
    $status = Invoke-RestMethod "$sonar/api/system/status" -NoProxy
    if ($status.status -ne 'UP') { throw "SonarQube status: $($status.status)" }
    $password = Get-LocalSecret 'sonarqube'
    $headers = Admin-Header $password
    $auth = Invoke-RestMethod "$sonar/api/authentication/validate" -NoProxy -Headers $headers -SkipHttpErrorCheck
    if (!$auth.valid) {
        $null = Invoke-RestMethod "$sonar/api/users/change_password" -NoProxy -Method Post -Headers (Admin-Header 'admin') -Body @{
            login='admin'; previousPassword='admin'; password=$password
        }
    }
    if (!(Invoke-RestMethod "$sonar/api/authentication/validate" -NoProxy -Headers $headers).valid) {
        throw 'SonarQube login could not be confirmed.'
    }
    Write-Host 'SonarQube is up. Local admin login verified.'
    foreach ($name in 'frontend','backend-api','payment-service') {
        $key = "enterprise-$name"
        $search = "$sonar/api/projects/search?projects=$key"
        $found = Invoke-RestMethod $search -NoProxy -Headers $headers
        if (!$found.components.Count) {
            $null = Invoke-RestMethod "$sonar/api/projects/create" -NoProxy -Headers $headers -Method Post -Body @{
                project=$key; name=$name; visibility='private'; mainBranch='main'
            }
            $found = Invoke-RestMethod $search -NoProxy -Headers $headers
        }
        if ($found.components.Count -ne 1 -or $found.components[0].key -ne $key -or $found.components[0].visibility -ne 'private') {
            throw "Expected a private SonarQube project for $key. Check its settings."
        }
        Write-Host "Verified private project $key."
    }
}

function Initialize-LabProject {
    $headers = Admin-Header (Get-LocalSecret 'harbor')
    $user = Invoke-RestMethod "$registry/api/v2.0/users/current" -NoProxy -Headers $headers
    if ($user.username -ne 'admin') { throw 'Harbor admin login failed.' }
    $url = "$registry/api/v2.0/projects"
    $project = Invoke-RestMethod "$url/enterprise-devops" -NoProxy -Headers $headers -SkipHttpErrorCheck -StatusCodeVariable code
    if ($code -eq 404) {
        $null = Invoke-RestMethod $url -Method Post -NoProxy -Headers $headers -ContentType application/json -Body '{"project_name":"enterprise-devops","metadata":{"public":"false"}}'
        $project = Invoke-RestMethod "$url/enterprise-devops" -NoProxy -Headers $headers
    }
    if ($project.metadata.public -ne 'false') { throw 'Private Harbor project not confirmed.' }
    Write-Host 'Harbor private project enterprise-devops verified.'
}

switch ($Action) {
    'Credential' {
        if (!$Service) { throw 'Specify -Service.' }
        if ($Service -eq 'jenkins' -and !(Test-Path "$state/jenkins.dpapi")) {
            docker exec enterprise-lab-jenkins-1 cat /var/jenkins_home/secrets/initialAdminPassword
            Assert-Native 'Jenkins initial unlock (only available before setup)'
        } else {
            Get-LocalSecret $Service
        }
    }
    { $_ -in 'Start','Vault','Sonar' } {
        [string[]]$targets = switch ($Action) {
            'Vault' { 'vault' }
            'Sonar' { 'sonarqube' }
            default { 'jenkins','vault','sonarqube' }
        }
        $env:LOCAL_SONAR_DB = Get-LocalSecret 'sonar-db' 40
        if (!(Test-Path "$state/sonarqube.dpapi")) {
            Save-LocalSecret 'sonarqube' ('Sq9!' + [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(16)))
        }
        try {
            docker @compose up -d --wait --wait-timeout 300 @targets
            Assert-Native 'Compose start'
        } finally {
            Remove-Item Env:LOCAL_SONAR_DB -ErrorAction SilentlyContinue
        }
        if ($Action -ne 'Sonar') { Initialize-LabVault }
        if ($Action -ne 'Vault') { Initialize-LabSonar }
    }
    'Registry' {
        # Avoid rotating generated keys or taking over another installation.
        $releases = & $Helm list --kube-context $context -n $namespace --all -o json | ConvertFrom-Json
        Assert-Native 'Helm list'
        if ($releases.name -notcontains 'harbor') {
            if ($Chart -eq 'harbor/harbor') {
                & $Helm repo add harbor https://helm.goharbor.io
                Assert-Native 'Harbor chart repository'
            }
            if (!(Test-Path "$state/harbor.dpapi")) {
                Save-LocalSecret 'harbor' ('Hb8!' + [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(12)))
            }
            $values = @{
                harborAdminPassword = Get-LocalSecret 'harbor'
                secretKey = Get-LocalSecret 'harbor-key' 16
                database = @{internal=@{password=Get-LocalSecret 'harbor-db' 28}}
                registry = @{credentials=@{password=Get-LocalSecret 'harbor-registry' 28}}
            }
            $values | ConvertTo-Json -Depth 5 -Compress | & $Helm install harbor $Chart --version 1.20.0 --kube-context $context -n $namespace --create-namespace -f "$PSScriptRoot/harbor.yaml" -f - --hide-notes
            Assert-Native 'Harbor install'
        } elseif (!(Test-Path "$state/harbor.dpapi")) { throw 'Unrecognized Harbor release; stopping.' }
        kubectl --context $context -n $namespace wait --for=condition=Available deployment --all --timeout=12m
        Assert-Native 'Harbor readiness'
        Start-RegistryForward
        Initialize-LabProject
    }
    'Forward' { Start-RegistryForward }
    'Configure' {
        Start-RegistryForward
        Initialize-LabVault
        Initialize-LabSonar
        Initialize-LabProject
    }
    'Status' {
        [pscustomobject]@{
            JenkinsLogin = (Test-LocalUrl 'http://127.0.0.1:18080/login') -eq 200
            SonarQubeUp = Test-JsonStatus "$sonar/api/system/status" 'UP'
            VaultUnsealed = (Test-LocalUrl "$vault/v1/sys/health") -eq 200
            HarborHealthy = Test-JsonStatus "$registry/api/v2.0/health" 'healthy'
        } | Format-List
        kubectl --context $context -n $namespace get pods
    }
    'Stop' {
        & "$PSScriptRoot/runner.ps1" -Mode Stop
        $env:LOCAL_SONAR_DB = Get-LocalSecret 'sonar-db'
        try {
            $worker = docker ps --filter "name=^/enterprise-lab-agent$" --filter 'label=enterprise.local=test-agent' --format '{{.Names}}'
            if ($worker -eq 'enterprise-lab-agent') { docker stop enterprise-lab-agent }
            docker @compose stop
            Assert-Native 'Compose stop'
        } finally { Remove-Item Env:LOCAL_SONAR_DB -ErrorAction SilentlyContinue }
        if (Test-Path "$state/forward.pid") {
            $id = [int](Get-Content "$state/forward.pid")
            $forward = Get-Process -Id $id -ErrorAction SilentlyContinue
            if ($forward.ProcessName -eq 'kubectl' -and $forward.CommandLine -like '*enterprise-registry port-forward*service/harbor 18081:80*') {
                Stop-Process -Id $id
            }
        }
        Write-Host 'Compose stopped. Harbor remains installed inside Kubernetes.'
    }
}
