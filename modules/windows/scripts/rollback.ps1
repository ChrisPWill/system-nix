[CmdletBinding()]
param([switch]$DryRun, [switch]$Force)

& (Join-Path $PSScriptRoot 'deploy.ps1') -Rollback -DryRun:$DryRun -Force:$Force
exit $LASTEXITCODE
