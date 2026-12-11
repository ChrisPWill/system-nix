[CmdletBinding()]
param(
    [switch]$DryRun,
    [switch]$Install,
    [switch]$Force,
    [switch]$Rollback
)

[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)

. (Join-Path $PSScriptRoot 'common.ps1')
. (Join-Path $PSScriptRoot 'transaction.ps1')

try {
    Invoke-Deployment -Bundle $PSScriptRoot -DryRun:$DryRun -Install:$Install -Force:$Force -Rollback:$Rollback
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}
exit 0
