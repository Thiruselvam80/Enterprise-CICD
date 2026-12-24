#Requires -Version 7.2
param([ValidateSet('Install','Start','Stop','Run','Status','Build')][string]$Mode='Status')
$ErrorActionPreference = 'Stop'
$state = Join-Path $env:LOCALAPPDATA 'Enterprise-CICD/lab'
$root = (Resolve-Path "$PSScriptRoot/../..").Path
$pidFile = "$state/release-runner.pid"
$process = if (Test-Path $pidFile) { Get-Process -Id ([int](Get-Content $pidFile)) -ErrorAction SilentlyContinue }
$running = $process.ProcessName -eq 'pwsh' -and $process.CommandLine.Contains($PSCommandPath) -and $process.CommandLine.EndsWith('-Mode Run')
if ($Mode -eq 'Stop') {
    if ($running) { Stop-Process -Id $process.Id }
    return
}
if ($Mode -eq 'Start') {
    if (!$running) {
        $options = @('-NoProfile','-NonInteractive','-File',('"{0}"' -f $PSCommandPath),'-Mode','Run')
        $process = Start-Process -FilePath (Get-Command pwsh.exe).Source -ArgumentList $options -WindowStyle Hidden -WorkingDirectory $root -PassThru -RedirectStandardOutput "$state/release-runner.log" -RedirectStandardError "$state/release-runner.err"
        $process.Id | Set-Content $pidFile
        Start-Sleep 3
        if ($process.HasExited) { throw 'Runner startup failed. See release-runner.err.' }
    }
    Write-Host "Local runner active: $($process.Id)"
    return
}
. "$PSScriptRoot/ci.ps1" -ConnectionOnly
$path = 'job/lab-release'
if ($Mode -eq 'Install') {
    $groovy = Get-Content "$PSScriptRoot/ci/release.groovy" -Raw
    $source = [Convert]::ToBase64String([IO.File]::ReadAllBytes("$PSScriptRoot/ci/Jenkinsfile"))
    $result = Jenkins 'scriptText' @{script=$groovy.Replace('PIPELINE_SOURCE',$source)}
    if ($result.Trim() -ne 'Release job ready') { throw ($result -split '\n' | Select-Object -First 4 | Out-String) }
    Write-Host $result
    return
}
if ($Mode -eq 'Build') {
    if (!$running) { throw 'Start the local runner first.' }
    $null = Jenkins "$path/build" @{}
    return
}
if ($Mode -eq 'Status') {
    Write-Host "Runner active: $running"
    if (!(Jenkins "$path/api/json").lastBuild) { Write-Host 'No releases yet.'; return }
    Jenkins "$path/lastBuild/api/json" | Select-Object number,building,result,description
    return
}
$helmExe = "$state/tools/helm.exe"
$craneExe = "$state/tools/crane.exe"
if (!(Test-Path $helmExe)) { $helmExe = (Get-Command helm.exe).Source }
if (!(Test-Path $craneExe)) { $craneExe = (Get-Command crane.exe).Source }
function Check-Revision($Revision) {
    if ((git -C $root branch --show-current) -ne 'main' -or (git -C $root rev-parse HEAD) -ne $Revision) {
        throw 'Checkout must match the requested main revision.'
    }
    $dirty = git -C $root status --porcelain --untracked-files=all
    if ($LASTEXITCODE -or $dirty) { throw 'Local checkout is not clean.' }
    $tip = git -C $root ls-remote https://github.com/Thiruselvam80/Enterprise-CICD.git refs/heads/main
    if ($LASTEXITCODE -or ($tip -split '\s')[0] -ne $Revision) { throw 'Remote main changed.' }
    if ((docker context show) -ne 'desktop-linux') { throw 'Unexpected Docker context.' }
}
function Run-Stage($Stage) {
    switch ($Stage) {
        'Sonar' { & "$PSScriptRoot/sonar.ps1" }
        'Build' {
            docker compose -p enterprise-cicd-smoke -f "$root/tests/compose.yaml" build
            Assert-Native 'Docker build'
        }
        'ScanSignPublish' { & "$PSScriptRoot/scan.ps1" -Publish -Crane $craneExe }
        'GitOps' {
            & "$PSScriptRoot/gitops.ps1" -Promote -Helm $helmExe
        }
        'Monitoring' { & "$PSScriptRoot/monitoring.ps1" -TestOnly }
        default { throw 'Unknown operation.' }
    }
}
$completed = @{}
while ($true) {
    Start-Sleep 8
    try {
        $job = Jenkins "$path/api/json"
        if (!$job.lastBuild) { continue }
        $build = Jenkins "$path/lastBuild/api/json"
        if (!$build.building -or $build.description -notmatch '^Waiting:(Sonar|Build|ScanSignPublish|GitOps|Monitoring):([0-9a-f]{40})$') { continue }
        $stage = $Matches[1]
        $revision = $Matches[2]
        $number = [int]$build.number
        $key = "$number/$stage"
        $endpoint = "$path/$number/input/$stage"
        if (!$completed[$key]) {
            Write-Host "Starting $key for $revision"
            try {
                Check-Revision $revision
                Run-Stage $stage
                $completed[$key] = 'proceedEmpty'
            } catch {
                Write-Host "Failed $key : $($_.Exception.Message)"
                $completed[$key] = 'abort'
            }
        }
        Connect-Jenkins $admin
        $null = Jenkins "$endpoint/$($completed[$key])" @{}
        Write-Host "$key : $($completed[$key])"
    } catch {
        Write-Host 'Waiting for Jenkins and the next input step.'
        try { Connect-Jenkins $admin } catch { Start-Sleep 15 }
    }
}
