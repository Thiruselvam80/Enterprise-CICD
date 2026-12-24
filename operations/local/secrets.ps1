#Requires -Version 7.2
param()
. "$PSScriptRoot/lab.ps1" Helpers
$k = @('--context','docker-desktop','-n','enterprise-apps-lab')
$labHeaders = @{'X-Vault-Token'=Get-LocalSecret 'vault-root'}
$kv = "$vault/v1/kv/data/enterprise-lab"
function Write-NewValue($Name,$Data) {
    $body = @{options=@{cas=0};data=$Data} | ConvertTo-Json -Depth 6 -Compress
    $null = Invoke-RestMethod "$kv/$Name" -Method Post -NoProxy -Headers $labHeaders -ContentType application/json -Body $body
}
function Read-Value($Name) {
    $value = Invoke-RestMethod "$kv/$Name" -NoProxy -Headers $labHeaders -SkipHttpErrorCheck -StatusCodeVariable code
    if ($code -eq 404) { return $null }
    if ($code -ne 200 -or !$value.data.data) { throw "Cannot read Vault entry: $Name" }
    return $value.data
}
function Write-KubeSecret($Name,$Type,$Data) {
    $doc = @{apiVersion='v1';kind='Secret';metadata=@{name=$Name};type=$Type;data=@{}}
    foreach ($field in $Data.Keys) {
        $doc.data[$field] = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($Data[$field]))
    }
    $doc | ConvertTo-Json -Depth 6 -Compress | kubectl @k apply --server-side -f -
    Assert-Native "Sync $Name"
}
Initialize-LabProject
if (!(Read-Value 'payment')) {
    Write-NewValue 'payment' @{token=[Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32))}
}
$payment = Read-Value 'payment'
if ($payment.data.token -notmatch '^[A-F0-9]{64}$') { throw 'Invalid lab token.' }
Write-KubeSecret 'lab-payment' 'Opaque' @{PAYMENT_TOKEN=$payment.data.token}
if (!(Read-Value 'registry')) {
    $headers = Admin-Header (Get-LocalSecret 'harbor')
    $robot = @{
        name='lab-kubelet'; description='Pull-only Docker Desktop lab'; level='project'; duration=90
        permissions=@(@{kind='project';namespace='enterprise-devops';access=@(@{resource='repository';action='pull'})})
    } | ConvertTo-Json -Depth 8
    $created = Invoke-RestMethod "$registry/api/v2.0/robots" -Method Post -Headers $headers -NoProxy -Body $robot -ContentType application/json
    if (!$created.secret -or !$created.name) { throw 'Unable to issue Harbor pull robot.' }
    Write-NewValue 'registry' @{username=$created.name;password=$created.secret}
}
$robot = (Read-Value 'registry').data
if (!$robot.username -or !$robot.password) { throw 'Missing pull credentials.' }
$auth = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("$($robot.username):$($robot.password)"))
$config = @{auths=@{'127.0.0.1:18081'=@{auth=$auth}}} | ConvertTo-Json -Depth 5 -Compress
Write-KubeSecret 'lab-pull' 'kubernetes.io/dockerconfigjson' @{'.dockerconfigjson'=$config}

# Route only this lab's registry name on the kind node; no default mirror edits.
$ip = kubectl --context docker-desktop -n enterprise-registry get service harbor -o jsonpath='{.spec.clusterIP}'
if ($LASTEXITCODE -or $ip -notmatch '^10\.\d+\.\d+\.\d+$') { throw 'Expected a private Docker Desktop Harbor ClusterIP.' }
$configure = @'
set -eu
dir=/etc/containerd/certs.d/127.0.0.1:18081
if [ -e "$dir" ]; then
    grep -qx '# enterprise-lab' "$dir/hosts.toml" || exit 1
else
    mkdir "$dir"
fi
printf '# enterprise-lab\nserver = "http://%s"\n' "$1" > "$dir/hosts.toml"
'@
docker --context desktop-linux exec desktop-control-plane sh -ec ($configure.Replace("`r",'')) sh $ip
Assert-Native 'Node-local Harbor routing'
Write-Host "Vault payment version $($payment.metadata.version) synced. Harbor pull-only robot ready."
