<#
.SYNOPSIS
  Installs the DuckDNS updater for the current Windows user.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\install.ps1 -Domain myhome
  powershell -ExecutionPolicy Bypass -File .\install.ps1 -Domain myhome,myoffice -IntervalMinutes 10
#>
param(
    # DuckDNS subdomain(s) without ".duckdns.org", e.g. myhome or myhome,myoffice
    [Parameter(Mandatory = $true)][string[]]$Domain,
    # How often to update, in minutes (5 is fine for DuckDNS)
    [ValidateRange(1, 1440)][int]$IntervalMinutes = 5,
    # Where to put the scripts, the encrypted token and the log
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'DuckDnsUpdater'),
    [string]$TaskName = 'DuckDNS Updater'
)
$ErrorActionPreference = 'Stop'

# Accept "myhome", "myhome.duckdns.org" and comma-separated lists.
$domains = $Domain | ForEach-Object { $_ -split ',' } | ForEach-Object { ($_.Trim() -replace '\.duckdns\.org$', '') } | Where-Object { $_ }
if (-not $domains) { throw 'No domain given.' }

Write-Host "Domains: $($domains -join ', ')"
Write-Host "Folder:  $InstallDir"

# 1. Copy scripts
New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
Copy-Item (Join-Path $PSScriptRoot 'update.ps1') $InstallDir -Force
$updatePath = Join-Path $InstallDir 'update.ps1'
$vbsPath    = Join-Path $InstallDir 'run-hidden.vbs'
Set-Content -Path $vbsPath -Encoding ASCII -Value ('CreateObject("WScript.Shell").Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -File ""{0}""", 0, False' -f $updatePath)

# 2. Config
@{ Domains = @($domains) } | ConvertTo-Json | Set-Content -Path (Join-Path $InstallDir 'config.json') -Encoding UTF8

# 3. Token: typed hidden, stored encrypted with DPAPI (never in plain text)
$tokFile = Join-Path $InstallDir 'token.dpapi'
$keep = $false
if (Test-Path $tokFile) { $keep = (Read-Host 'A token is already saved. Keep it? (Y/n)') -notmatch '^[nN]' }
if (-not $keep) {
    $sec = Read-Host 'Paste your DuckDNS token (from https://www.duckdns.org, input is hidden)' -AsSecureString
    if ($sec.Length -lt 30) { throw 'That does not look like a DuckDNS token (expected 36 characters).' }
    $sec | ConvertFrom-SecureString | Set-Content -Path $tokFile
}
Remove-Item (Join-Path $InstallDir 'last_ip.txt') -ErrorAction SilentlyContinue

# 4. Scheduled task: every N minutes + 1 minute after logon, hidden window
$user      = "$env:USERDOMAIN\$env:USERNAME"
$action    = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument "`"$vbsPath`""
$tRepeat   = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes $IntervalMinutes)
$tLogon    = New-ScheduledTaskTrigger -AtLogOn -User $user
$tLogon.Delay = 'PT1M'
$settings  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -MultipleInstances IgnoreNew
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger @($tRepeat, $tLogon) -Settings $settings -Principal $principal `
    -Description "Sends this PC's public IP to $($domains -join ', ').duckdns.org every $IntervalMinutes min" -Force | Out-Null

# 5. First run right now, show the result
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $updatePath
$last = Join-Path $InstallDir 'last_ip.txt'
if (Test-Path $last) {
    Write-Host ""
    Write-Host "OK: $($domains -join ', ') -> $((Get-Content $last -Raw).Trim())" -ForegroundColor Green
    Write-Host "Task '$TaskName' will keep it updated every $IntervalMinutes min."
} else {
    Write-Host ""
    Write-Host 'First update failed. Log:' -ForegroundColor Red
    Get-Content (Join-Path $InstallDir 'duckdns.log') -Tail 5
}
