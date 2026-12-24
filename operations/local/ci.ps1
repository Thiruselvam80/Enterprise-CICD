#Requires -Version 7.2
param([switch]$SkipBuild,[switch]$ConnectionOnly)
. "$PSScriptRoot/lab.ps1" Helpers
$base = 'http://127.0.0.1:18080'
if ((docker context show) -ne 'desktop-linux') { throw 'Select Docker Desktop Linux first.' }

function Connect-Jenkins($Password) {
    $script:headers = Admin-Header $Password
    $crumb = Invoke-RestMethod "$base/crumbIssuer/api/json" -Headers $headers -SessionVariable session -NoProxy
    $script:webSession = $session
    $headers[$crumb.crumbRequestField] = $crumb.crumb
}

function Jenkins($Path, $Body=$null) {
    $req = @{Uri="$base/$Path"; Headers=$headers; WebSession=$webSession; NoProxy=$true; TimeoutSec=30}
    if ($null -ne $Body) { $req.Method='POST'; $req.Body=$Body }
    Invoke-RestMethod @req
}

$admin = Get-LocalSecret 'jenkins' 40
if ($ConnectionOnly) {
    Connect-Jenkins $admin
    return
}
try {
    Connect-Jenkins $admin
} catch {
    # Only a fresh installation with its original, valid unlock credential is eligible.
    $initial = docker exec enterprise-lab-jenkins-1 cat /var/jenkins_home/secrets/initialAdminPassword
    Assert-Native 'Jenkins initial setup'
    Connect-Jenkins $initial
    if ((Jenkins 'api/json').jobs.Count -or (Jenkins '') -notmatch 'setupWizard') {
        throw 'Not an empty Jenkins setup wizard.'
    }
    $created = Jenkins 'setupWizard/createAdminUser' @{
        username='admin'; password1=$admin; password2=$admin; fullname='Local Administrator'; email='admin@localhost.local'
    }
    if ($created.status -ne 'ok') { throw 'Jenkins rejected the new account.' }
    Connect-Jenkins $admin
}
if ((Jenkins '') -match 'setupWizard') {
    $null = Jenkins 'setupWizard/configureInstance' @{rootUrl="$base/"}
    $completed = Jenkins 'setupWizard/completeInstall' @{}
    if ($completed.status -ne 'ok') { throw 'Jenkins setup did not finish.' }
}
Write-Host 'Jenkins administrator verified.'
$result = Jenkins 'scriptText' @{script=Get-Content "$PSScriptRoot/ci/jobs.groovy" -Raw}
if ($result.Trim() -ne 'Lab jobs ready') { throw ($result -split "\n" | Select-Object -First 5 | Out-String) }
Write-Host $result

$src = (Resolve-Path "$PSScriptRoot/../../apps").Path
$worker = 'enterprise-lab-agent'
if (!$SkipBuild) {
    docker build -f "$PSScriptRoot/ci/Dockerfile" -t enterprise-local/test-agent:lab $src
    Assert-Native 'Worker build'
}
if ((docker ps -a --filter "name=^/$worker$" --format '{{.Names}}') -eq $worker) {
    if ((docker inspect --format '{{index .Config.Labels "enterprise.local"}}' $worker) -ne 'test-agent') {
        throw 'Worker name is already in use.'
    }
    if ((Jenkins 'computer/enterprise-lab/api/json').idle -eq $false) { throw 'Worker is busy.' }
    docker stop $worker
    Assert-Native 'Stop previous test worker'
    docker rm $worker
    Assert-Native 'Remove previous disposable test worker'
}
[xml]$jnlp = Jenkins 'computer/enterprise-lab/jenkins-agent.jnlp'
$key = $jnlp.jnlp.'application-desc'.argument[0]
if ($key -notmatch '^[0-9a-f]{64}$') { throw 'Missing worker credential.' }
# Stage the credential on stdin, never in the image, environment, logs or command line.
$init = @'
import os,sys,urllib.request
os.umask(0o077)
with open('secret','w') as f:
    f.write(sys.stdin.readline().strip())
urllib.request.urlretrieve('http://jenkins:8080/jnlpJars/agent.jar','agent.jar')
'@
docker run -d --name $worker --label enterprise.local=test-agent --network enterprise-lab_ci --memory 512m --cap-drop ALL --security-opt no-new-privileges --mount "type=bind,source=$src,target=/src,readonly" enterprise-local/test-agent:lab
Assert-Native 'Start worker'
$key | docker exec -i $worker python -c "$init
open('agent.jar.ready','w').write('ok')"
Assert-Native 'Initialize worker'
docker update --restart unless-stopped $worker
Assert-Native 'Worker restart policy'
$deadline = (Get-Date).AddMinutes(2)
while ((Jenkins 'computer/enterprise-lab/api/json').offline) {
    if ((Get-Date) -gt $deadline) { throw 'Worker connection timeout.' }
    Start-Sleep 2
}
foreach ($name in 'frontend','backend-api','payment-service') {
    $path = "job/lab-test-$name"
    $number = (Jenkins "$path/api/json").nextBuildNumber
    $null = Jenkins "$path/build" @{}
    $deadline = (Get-Date).AddMinutes(3)
    do {
        Start-Sleep 3
        if ((Get-Date) -gt $deadline) { throw "$name build timeout." }
        $build = (Jenkins "$path/api/json").lastCompletedBuild
    } until ($build -and $build.number -ge $number)
    $status = (Jenkins "$path/$number/api/json").result
    Write-Host "$name #$number $status"
    if ($status -ne 'SUCCESS') { throw "Check $base/$path/$number/console" }
}
