<#
.SYNOPSIS
  Removes the DuckDNS updater: the scheduled task and its folder (with the saved token).
#>
param(
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'DuckDnsUpdater'),
    [string]$TaskName = 'DuckDNS Updater'
)
Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
Remove-Item $InstallDir -Recurse -Force -ErrorAction SilentlyContinue
Write-Host 'DuckDNS updater removed.'
