# DuckDNS Updater for Windows - update script.
# Runs from Task Scheduler. Reads config.json and token.dpapi from its own folder,
# sends the current public IP to DuckDNS, and logs only changes and errors.
$ErrorActionPreference = 'Stop'
$dir      = $PSScriptRoot
$log      = Join-Path $dir 'duckdns.log'
$cfgFile  = Join-Path $dir 'config.json'
$tokFile  = Join-Path $dir 'token.dpapi'
$lastFile = Join-Path $dir 'last_ip.txt'

function Log($m) {
    Add-Content -Path $log -Value ("{0}  {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m) -Encoding UTF8
}

try {
    if ((Test-Path $log) -and (Get-Item $log).Length -gt 1MB) { Move-Item $log "$log.old" -Force }
    if (-not (Test-Path $cfgFile)) { Log 'config.json missing - run install.ps1 again'; exit 1 }
    if (-not (Test-Path $tokFile)) { Log 'token.dpapi missing - run install.ps1 again'; exit 1 }

    $cfg     = Get-Content $cfgFile -Raw | ConvertFrom-Json
    $domains = ($cfg.Domains -join ',')

    # Token is encrypted with Windows DPAPI: only this Windows user on this PC can decrypt it.
    $sec  = Get-Content $tokFile | ConvertTo-SecureString
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
    try   { $tok = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }

    # No ip= parameter: DuckDNS takes the IP the request comes from (works behind NAT and VPN).
    $url = "https://www.duckdns.org/update?domains=$domains&token=$tok&verbose=true"
    $raw = (Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 20).Content
    $r   = if ($raw -is [byte[]]) { [Text.Encoding]::ASCII.GetString($raw) } else { [string]$raw }
    $lines = $r -split "`n"

    if ($lines[0].Trim() -ne 'OK') {
        Log "DuckDNS answered '$($lines[0].Trim())' - check the domain names and the token"
        exit 1
    }
    $ip   = $lines[1].Trim()
    $last = if (Test-Path $lastFile) { (Get-Content $lastFile -Raw).Trim() } else { '' }
    if ($ip -ne $last) {
        Log "$domains -> $ip (was: $(if ($last) { $last } else { 'none' }))"
        Set-Content -Path $lastFile -Value $ip
    }
} catch {
    Log "update failed: $($_.Exception.Message)"
    exit 1
}
