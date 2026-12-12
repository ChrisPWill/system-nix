[CmdletBinding()]
param()

[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)

. (Join-Path $PSScriptRoot 'common.ps1')
. (Join-Path $PSScriptRoot 'transaction.ps1')
. (Join-Path $PSScriptRoot 'setup-workflow.ps1')

try {
    Invoke-WindowsSetup -Bundle $PSScriptRoot
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}
exit 0
