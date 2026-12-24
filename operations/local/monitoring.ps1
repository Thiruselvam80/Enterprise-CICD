#Requires -Version 7.2
param([switch]$TestOnly)
. "$PSScriptRoot/lab.ps1" Helpers
$ns = 'enterprise-observability'
$k = @('--context','docker-desktop','-n',$ns)
$base = 'http://127.0.0.1:13000'
$root = (Resolve-Path "$PSScriptRoot/../..").Path
function Apply($Object) {
    $Object | ConvertTo-Json -Compress -Depth 10 | kubectl @k apply --server-side -f -
    Assert-Native 'Configure local monitoring'
}
if (!$TestOnly) {
    $node = kubectl --context docker-desktop get node desktop-control-plane -o json | ConvertFrom-Json
    Assert-Native 'Docker Desktop node'
    $ipv4 = $node.status.addresses | Where-Object {
        $_.type -eq 'InternalIP' -and [Net.IPAddress]::Parse($_.address).AddressFamily -eq 'InterNetwork'
    } | Select-Object -First 1
    if (!$ipv4) { throw 'Docker Desktop metrics require an internal IPv4 address.' }
    $address = [Net.IPAddress]::Parse($ipv4.address).ToString()
    $chain = docker --context desktop-linux exec desktop-control-plane cat /var/lib/kubelet/pki/kubelet.crt
    Assert-Native 'Public kubelet certificate chain'
    $certs = [regex]::Matches(($chain -join "`n"),'(?s)-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----')
    if ($certs.Count -ne 2 -or !$address) { throw 'Expected Docker Desktop kind with its own kubelet CA.' }
    kubectl --context docker-desktop create namespace $ns --dry-run=client -o yaml | kubectl --context docker-desktop apply -f -
    Assert-Native 'Monitoring namespace'
    $ca = $certs[1].Value
    $null = [System.Security.Cryptography.X509Certificates.X509Certificate2]::CreateFromPem($ca)
    Apply @{apiVersion='v1';kind='ConfigMap';metadata=@{name='lab-node-ca'};data=@{'ca.crt'=$ca}}
    Apply @{apiVersion='v1';kind='Service';metadata=@{name='lab-node'};spec=@{ports=@(@{port=10250;name='https'})}}
    Apply @{apiVersion='discovery.k8s.io/v1';kind='EndpointSlice';metadata=@{name='lab-node';labels=@{'kubernetes.io/service-name'='lab-node'}};addressType='IPv4';ports=@(@{name='https';protocol='TCP';port=10250});endpoints=@(@{addresses=@($address)})}
    $password = Get-LocalSecret 'grafana' 36
    Apply @{apiVersion='v1';kind='Secret';metadata=@{name='grafana-admin'};data=@{password=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($password))}}
    kubectl @k create configmap lab-dashboards "--from-file=$root/observability/grafana/dashboards" --dry-run=client -o yaml | kubectl @k apply -f -
    Assert-Native 'Grafana dashboards'
    $data = @{}
    foreach ($file in 'dashboards.yaml','datasources.yaml') {
        $data[$file] = (Get-Content "$root/tests/monitoring/$file" -Raw).Replace('timeInterval: 5s','timeInterval: 15s')
    }
    Apply @{apiVersion='v1';kind='ConfigMap';metadata=@{name='lab-grafana'};data=$data}
    kubectl --context docker-desktop apply -f "$PSScriptRoot/monitoring/apps-rbac.yaml"
    Assert-Native 'Collector roles'
    kubectl @k apply -k "$PSScriptRoot/monitoring"
    Assert-Native 'Local monitoring stack'
    foreach ($workload in 'deployment/grafana','deployment/prometheus','deployment/collectors','statefulset/loki','daemonset/fluent-bit') {
        kubectl @k rollout status $workload --timeout=180s
        Assert-Native $workload
    }
}
$pidFile = "$state/grafana.pid"
$proc = if (Test-Path $pidFile) { Get-Process -Id ([int](Get-Content $pidFile)) -ErrorAction SilentlyContinue }
if ($proc.ProcessName -ne 'kubectl' -or $proc.CommandLine -notlike '*enterprise-observability port-forward*service/grafana 13000:3000*') {
    $flags = $k + @('port-forward','--address','127.0.0.1','service/grafana','13000:3000')
    $proc = Start-Process -FilePath (Get-Command kubectl.exe).Source -ArgumentList $flags -WindowStyle Hidden -PassThru -RedirectStandardOutput "$state/grafana.log" -RedirectStandardError "$state/grafana.err"
    $proc.Id | Set-Content $pidFile
    Start-Sleep 3
}
if ($proc.HasExited) { throw "Forward failed. Check $state/grafana.err" }
$headers = Admin-Header (Get-LocalSecret 'grafana')
function Query($Path) {
    for ($attempt=1; $attempt -le 3; $attempt++) {
        try { return Invoke-RestMethod "$base/api/$Path" -NoProxy -Headers $headers -TimeoutSec 20 }
        catch {
            if ($attempt -eq 3 -or $_.Exception.Response.StatusCode -in 401,403) { throw }
            Start-Sleep 5
        }
    }
}
$boards = Query 'search?type=dash-db'
if (@($boards | Where-Object uid -like 'enterprise-*').Count -ne 5) { throw 'Missing dashboards.' }
Write-Host "Five Grafana dashboards at $base"
& "$PSScriptRoot/apps.ps1" Test
$limit = (Get-Date).AddMinutes(2)
do {
    Start-Sleep 5
    $targets = (Query 'datasources/proxy/uid/prometheus/api/v1/targets').data.activeTargets
    $logs = (Query 'datasources/proxy/uid/loki/loki/api/v1/label/service/values').data
    $healthy = @($targets | Where-Object health -eq up).Count
    $missing = @('frontend','backend-api','payment-service' | Where-Object { $_ -notin $logs })
    if ((Get-Date) -gt $limit) {
        $targets | Select-Object scrapeUrl,health,lastError | Format-Table
        throw "Up targets: $healthy/7. Missing Loki services: $missing"
    }
} until ($healthy -eq 7 -and !$missing.Count)
Write-Host "Seven Prometheus targets up. Loki service labels: $logs"
