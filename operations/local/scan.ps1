#Requires -Version 7.2
param([switch]$Publish,[string]$Crane='crane')
$ErrorActionPreference = 'Stop'
if ($Publish) {
    . "$PSScriptRoot/lab.ps1" Helpers
    Initialize-LabProject
    $null = Get-Command $Crane -ErrorAction Stop
}
$scanner = 'aquasec/trivy:0.77.0@sha256:6c905f47039ccead7e05e9c452b9a880e02d5a410d7eb6b70fa71fd9f7f54a36'
$flags = @('--context','desktop-linux','run','--rm','--cap-drop','ALL','--security-opt','no-new-privileges','-v','enterprise-lab-trivy:/root/.cache/trivy')
docker @flags $scanner image --download-db-only --no-progress
if ($LASTEXITCODE) { throw 'Cannot refresh the Trivy database.' }
$work = New-Item -Type Directory -Path (Join-Path $env:TEMP ("enterprise-scan-"+[guid]::NewGuid().ToString('N')))
$originalConfig = $env:DOCKER_CONFIG
$originalProxy = $env:NO_PROXY
$exports = @()
$failed = @()
try {
    foreach ($name in 'frontend','backend-api','payment-service') {
        $image = "enterprise-local/$($name):smoke"
        $path = Join-Path $work.FullName "$name.tar"
        $id = docker --context desktop-linux image inspect $image --format '{{.Id}}'
        if ($LASTEXITCODE) { throw "Missing image: $image" }
        docker --context desktop-linux image save -o $path $image
        if ($LASTEXITCODE) { throw "Unable to export $name" }
        $manifest = tar -xOf $path manifest.json | ConvertFrom-Json
        if ($LASTEXITCODE -or $manifest.Count -ne 1 -or $manifest[0].Config -notmatch '^blobs/sha256/[a-f0-9]{64}$') { throw "Unexpected export: $name" }
        $exports += @{path=$path; name=$name; tag="lab-$($id.Substring(7,16))"; digest=($manifest[0].Config -replace '^blobs/sha256/','sha256:')}
        $report = docker @flags --network none --mount "type=bind,source=$($work.FullName),target=/data,readonly" $scanner image --input "/data/$name.tar" --offline-scan --skip-db-update --scanners vuln,secret --severity HIGH,CRITICAL --format json --quiet | ConvertFrom-Json
        if ($LASTEXITCODE -or !$report.Results -or $report.Metadata.OS.EOSL) { throw "Scan failed or unsupported OS: $name" }
        $vulns = @($report.Results.Vulnerabilities | Where-Object VulnerabilityID)
        $secrets = @($report.Results.Secrets | Where-Object RuleID)
        Write-Host "$name ($id): $($vulns.Count) high/critical vulnerabilities, $($secrets.Count) secret findings"
        if ($vulns.Count -or $secrets.Count) {
            $vulns | Select-Object VulnerabilityID,Severity,PkgName,InstalledVersion,FixedVersion | Format-Table
            $failed += $name
        }
    }
    if ($failed) { throw "Trivy gate failed: $failed" }
    if ($Publish) {
        $env:DOCKER_CONFIG = $work.FullName
        $env:NO_PROXY = '127.0.0.1,localhost'
        $localRegistry = '127.0.0.1:18081'
        Get-LocalSecret 'harbor' | & $Crane auth login $localRegistry --insecure -u admin --password-stdin
        Assert-Native 'Local Harbor login'
        $references = [ordered]@{}
        foreach ($item in $exports) {
            $ref = "$localRegistry/enterprise-devops/$($item.name):$($item.tag)"
            & $Crane push $item.path $ref --insecure
            Assert-Native "Upload $ref"
            $remote = & $Crane manifest $ref --insecure | ConvertFrom-Json
            if ($LASTEXITCODE -or $remote.config.digest -ne $item.digest) { throw "Config digest mismatch: $ref" }
            & $Crane validate --remote $ref --insecure
            Assert-Native "Verify $ref"
            $digest = & $Crane digest $ref --insecure
            Assert-Native 'Read registry digest'
            $reference = "$localRegistry/enterprise-devops/$($item.name)@$digest"
            $pinned = & $Crane manifest $reference --insecure | ConvertFrom-Json
            if ($LASTEXITCODE -or $pinned.config.digest -ne $item.digest) { throw 'Tag changed during publication.' }
            & "$PSScriptRoot/sign.ps1" -Reference $reference
            $references[$item.name] = $reference
        }
        $references | ConvertTo-Json | Set-Content -LiteralPath "$state/verified-images.json" -Encoding utf8
    }
} finally {
    $env:DOCKER_CONFIG = $originalConfig
    $env:NO_PROXY = $originalProxy
    foreach ($file in 'config.json','signing.json','frontend.tar','backend-api.tar','payment-service.tar') {
        $path = Join-Path $work.FullName $file
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path }
    }
    if (!(Get-ChildItem -LiteralPath $work.FullName -Force)) { Remove-Item -LiteralPath $work.FullName }
}
