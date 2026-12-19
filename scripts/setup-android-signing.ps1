param([string]$Repository = 'Nemat-commits/FYP')
$ErrorActionPreference = 'Stop'
if ($Repository -notmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$') { throw 'Invalid repository name.' }
# Run on the organiser's own Windows computer. Never send this key/password in chat.
$gh = (Get-Command gh -ErrorAction Stop).Source
function Set-ActionSecret([string]$Name, [string]$Value) {
    $start = New-Object System.Diagnostics.ProcessStartInfo
    $start.FileName = $gh
    $start.Arguments = "secret set $Name --repo $Repository"
    $start.UseShellExecute = $false
    $start.RedirectStandardInput = $true
    $process = [System.Diagnostics.Process]::Start($start)
    # Write, not WriteLine/PowerShell's pipeline: passwords must not gain CRLF.
    $process.StandardInput.Write($Value)
    $process.StandardInput.Close()
    $process.WaitForExit()
    if ($process.ExitCode -ne 0) { throw "Could not set $Name. Repository administration permission is required." }
    $process.Dispose()
}
$keytool = if ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME 'bin\keytool.exe'))) {
    Join-Path $env:JAVA_HOME 'bin\keytool.exe'
} else { (Get-Command keytool -ErrorAction Stop).Source }
& $gh auth status
if ($LASTEXITCODE -ne 0) { throw 'Sign in locally with gh auth login first.' }
$directory = Join-Path $HOME 'Terrastep Signing Backup'
New-Item -ItemType Directory -Force -Path $directory | Out-Null
$keystore = Join-Path $directory 'terrastep-pilot.jks'
if (-not (Test-Path $keystore)) {
    Write-Host 'Choose a strong keystore password. At the key-password prompt press Enter to reuse it.'
    & $keytool -genkeypair -keystore $keystore -storetype JKS -alias terrastep-pilot -keyalg RSA -keysize 3072 -validity 10000 -dname 'CN=Terrastep Pilot, OU=Android, O=Terrastep, C=PK'
    if ($LASTEXITCODE -ne 0) { throw 'Key generation failed. No signing secrets were uploaded.' }
} else {
    Write-Host 'Reusing your existing signing backup. Never regenerate this key for later updates.'
}
$secure = Read-Host 'Enter that same keystore password for the encrypted GitHub Actions secret' -AsSecureString
$password = [System.Net.NetworkCredential]::new('', $secure).Password
try {
    # Verify locally before uploading. The password is not embedded in this script.
    $env:TERRASTEP_SIGNING_CHECK_PASSWORD = $password
    & $keytool -list -keystore $keystore -storepass:env TERRASTEP_SIGNING_CHECK_PASSWORD -alias terrastep-pilot | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Keystore password or alias did not match.' }
    Set-ActionSecret 'TERRASTEP_ANDROID_KEYSTORE_BASE64' ([Convert]::ToBase64String([IO.File]::ReadAllBytes($keystore)))
    Set-ActionSecret 'TERRASTEP_ANDROID_KEYSTORE_PASSWORD' $password
    Set-ActionSecret 'TERRASTEP_ANDROID_KEY_ALIAS' 'terrastep-pilot'
} finally { Remove-Item Env:TERRASTEP_SIGNING_CHECK_PASSWORD -ErrorAction SilentlyContinue; $password = $null; $secure = $null }
Write-Host "Signing configured. Keep an additional encrypted/offline backup of: $keystore"
Write-Host 'Keep the password in your password manager. Never commit the key or share it in chat.'
Write-Host 'Next: rebuild from the latest source in GitHub Actions. Older debug-key installations cannot be updated with a different key.'
