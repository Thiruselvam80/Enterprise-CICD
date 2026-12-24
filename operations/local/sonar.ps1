#Requires -Version 7.2
param([string]$SourceRoot="$PSScriptRoot/../../apps")
. "$PSScriptRoot/lab.ps1" Helpers
$version = '8.5.0.16571'
$file = "sonar-scanner-cli-$version.zip"
$zip = Join-Path $env:TEMP $file
if (!(Test-Path $zip)) {
    Invoke-WebRequest "https://binaries.sonarsource.com/Distribution/sonar-scanner-cli/$file" -OutFile $zip -TimeoutSec 180
}
if ((Get-FileHash $zip).Hash -ne '4d0e8b2631974c90427a4085dd6ca8be7e3587de2055a69a96d020941e3a629e') {
    throw 'Unexpected SonarScanner checksum.'
}
$work = Join-Path $state "scanner-$version"
Expand-Archive -LiteralPath $zip -DestinationPath $work -Force
$jar = "$work/sonar-scanner-$version/lib/sonar-scanner-cli-$version.jar"
$headers = Admin-Header (Get-LocalSecret 'sonarqube')
$failed = @()
foreach ($path in 'web/frontend','apis/backend-api','services/payment-service') {
    $src = (Resolve-Path "$SourceRoot/$path").Path
    $key = 'enterprise-' + (Split-Path $src -Leaf)
    $name = "$key-lab-" + [guid]::NewGuid().ToString('N')
    $params = @{name=$name; type='PROJECT_ANALYSIS_TOKEN'; projectKey=$key; expirationDate=(Get-Date).AddDays(1).ToString('yyyy-MM-dd')}
    $token = Invoke-RestMethod "$sonar/api/user_tokens/generate" -Headers $headers -NoProxy -Method Post -Body $params
    try {
        if (!$token.token) { throw 'Token not issued.' }
        # A disposable container handles each analysis. No admin credentials enter Docker.
        $output = $token.token | docker --context desktop-linux run --rm -i --network enterprise-lab_ci --cap-drop ALL --security-opt no-new-privileges --memory 1408m --mount "type=bind,source=$src,target=/src,readonly" --mount "type=bind,source=$jar,target=/scanner.jar,readonly" --workdir /src -e SONAR_HOST_URL=http://sonarqube:9000 -e "PROJECT_KEY=$key" --entrypoint sh enterprise-local/test-agent:lab -ec 'SONAR_TOKEN=$(tr -d "\r\n"); export SONAR_TOKEN; exec timeout 300 java -Xmx256m -jar /scanner.jar -Dsonar.projectKey=$PROJECT_KEY -Dsonar.sources=app -Dsonar.tests=tests -Dsonar.python.version=3.12 -Dsonar.working.directory=/tmp/analysis -Dsonar.scm.disabled=true -Dsonar.qualitygate.wait=true -Dsonar.scanner.skipJreProvisioning=true' 2>&1
        $code = $LASTEXITCODE
        Write-Host "$key analysis exit: $code"
        foreach ($entry in $output) {
            $message = $entry.ToString().Replace($token.token,'[redacted]')
            if ($message -match 'QUALITY GATE STATUS|EXECUTION (SUCCESS|FAILURE)') { Write-Host $message }
        }
        if ($code) { $failed += $key }
    } finally {
        $null = Invoke-RestMethod "$sonar/api/user_tokens/revoke" -Headers $headers -NoProxy -Method Post -Body @{name=$name}
    }
}
if ($failed) { throw "SonarQube checks failed: $failed" }
