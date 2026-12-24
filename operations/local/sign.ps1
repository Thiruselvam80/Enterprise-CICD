#Requires -Version 7.2
param([Parameter(Mandatory)][string]$Reference, [switch]$VerifyOnly)
. "$PSScriptRoot/lab.ps1" Helpers
if ($Reference -notmatch '^127\.0\.0\.1:18081/enterprise-devops/(frontend|backend-api|payment-service)@sha256:[a-f0-9]{64}$') {
    throw 'Only local Harbor application digests are permitted.'
}
$cosign = "$state/tools/cosign.exe"
if ((Get-FileHash $cosign).Hash -ne 'be12bfd0f59136ea1c044edbca976a15b448a931239c58e020edc90dd6721695') {
    throw 'Expected the verified Cosign v3.1.7 Windows amd64 binary.'
}
$prefix = "$state/lab-signing"
if (!$VerifyOnly) {
    $env:COSIGN_PASSWORD = Get-LocalSecret 'signing-passphrase' 48
    try {
        if (!(Test-Path "$prefix.key") -and !(Test-Path "$prefix.pub")) {
            & $cosign generate-key-pair --output-key-prefix $prefix
            Assert-Native 'Generate local signing key'
        }
        if (!(Test-Path "$prefix.key") -or !(Test-Path "$prefix.pub")) { throw 'Incomplete signing key pair.' }
        $config = Join-Path $env:DOCKER_CONFIG 'signing.json'
        & $cosign signing-config create --out $config
        Assert-Native 'Create offline signing configuration'
        & $cosign sign --yes --key "$prefix.key" --allow-http-registry --signing-config $config $Reference
        Assert-Native 'Sign private image'
    } finally { Remove-Item Env:COSIGN_PASSWORD -ErrorAction SilentlyContinue }
}
# Pinned public key only; no public log submission for private lab artifacts.
$null = & $cosign verify --key "$prefix.pub" --allow-http-registry --rekor-threshold=0 --timestamp-threshold=0 $Reference
Assert-Native 'Check image signature'
Write-Host "Signature verified: $Reference"
