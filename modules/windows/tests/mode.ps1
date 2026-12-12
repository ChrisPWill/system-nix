param([Parameter(Mandatory)][string]$Bundle)

$ErrorActionPreference = 'Stop'
$testDir = Join-Path ([IO.Path]::GetTempPath()) ('system nix modes ' + [guid]::NewGuid())
$null = [IO.Directory]::CreateDirectory($testDir)
try {
    if ([Environment]::OSVersion.Platform -eq 'Win32NT') {
        $nativeApps = Join-Path $testDir 'native-apps.ps1'
        [IO.File]::Copy((Join-Path $Bundle 'files/desktop-apps'), $nativeApps)
        . $nativeApps
        $worker = Join-Path $testDir 'kanata-start.ps1'
        [IO.File]::Copy((Join-Path $Bundle 'files/kanata-start'), $worker)
        $probe = Join-Path $testDir 'check console.ps1'
        [IO.File]::WriteAllText($probe, @'
$ErrorActionPreference = 'Stop'
try {
    Add-Type -TypeDefinition @"
using System.Runtime.InteropServices;
public static class ConsoleProbe {
    [DllImport("kernel32.dll")]
    public static extern uint GetConsoleProcessList(uint[] processes, uint count);
}
"@
    function Start-Process($FilePath, $ArgumentList, $WorkingDirectory, [switch]$PassThru) {
        if ([ConsoleProbe]::GetConsoleProcessList([uint32[]]@(0), 1) -ne 0) {
            throw 'The Kanata worker still had a console at process start.'
        }
        [IO.File]::WriteAllText((Join-Path $PSScriptRoot 'console-check'), 'no console')
        $process = [pscustomobject]@{ Name = 'stub' }
        $process | Add-Member -MemberType ScriptMethod -Name WaitForExit -Value { param($Timeout) $false }
        $process | Add-Member -MemberType ScriptMethod -Name Dispose -Value {}
        $process
    }
    & (Join-Path $PSScriptRoot 'kanata-start.ps1')
} catch {
    [IO.File]::WriteAllText((Join-Path $PSScriptRoot 'console-error'), ($_ | Out-String))
    exit 1
}
'@)
        try { Invoke-ConsolelessScript $probe }
        catch {
            $details = Join-Path $testDir 'console-error'
            if ([IO.File]::Exists($details)) { throw [IO.File]::ReadAllText($details) }
            throw
        }
        if (![IO.File]::Exists((Join-Path $testDir 'console-check'))) { throw 'The console check did not run.' }
    }
    $desktop = Join-Path $testDir 'desktop.ps1'
    [IO.File]::Copy((Join-Path $Bundle 'files/desktop-script'), $desktop)
    [IO.File]::Copy((Join-Path $Bundle 'files/desktop-settings'), (Join-Path $testDir 'desktop.json'))
    [IO.File]::WriteAllText((Join-Path $testDir 'kanata.exe'), '')
    [IO.File]::WriteAllText((Join-Path $testDir 'native-apps.ps1'), @'
function Get-DesktopProcess($Name) {
    if ($testProcesses -notcontains $Name) { return }
    $process = [pscustomobject]@{ Path = (Join-Path $PSScriptRoot 'kanata.exe'); Name = $Name }
    $process | Add-Member -PassThru -MemberType ScriptMethod -Name WaitForExit -Value {
        param($Timeout)
        return !$testProcesses.Contains($this.Name)
    }
}
function Invoke-DesktopCommand($Name, $Arguments) {
    $component = if ($Name -eq 'glazewm.exe') { 'glazewm' } else { 'yasb' }
    if ($Arguments[0] -eq 'start') { $null = $testProcesses.Add($component) }
    else { $null = $testProcesses.Remove($component) }
}
function Stop-Process($InputObject) {
    foreach ($process in $InputObject) { $null = $testProcesses.Remove($process.Name) }
}
function Invoke-ConsolelessScript($Path) {
    if ((Split-Path -Leaf $Path) -ne 'kanata-start.ps1') { throw 'Unexpected Kanata launcher.' }
    $null = $testProcesses.Add('kanata')
}
'@)
    $LASTEXITCODE = 0
    $testProcesses = [Collections.Generic.List[string]]::new()
    $testProcesses.Add('glazewm')
    $testProcesses.Add('kanata')
    & $desktop -Mode Gaming
    if ($LASTEXITCODE -or $testProcesses.Count) { throw 'Gaming did not stop the desktop processes.' }
    & $desktop -Mode Startup
    if ($LASTEXITCODE -or $testProcesses.Count) { throw 'Sign-in started the desktop during gaming mode.' }
    & $desktop -Mode Toggle
    if ($LASTEXITCODE -or ($testProcesses -join ',') -ne 'glazewm,kanata') { throw 'Desktop did not restore the previous process selection.' }
    & $desktop -Mode Startup
    if ($LASTEXITCODE -or ($testProcesses -join ',') -ne 'glazewm,kanata,yasb') { throw 'Sign-in did not start the missing component.' }
    Write-Host 'Desktop mode tests passed.'
} finally {
    Remove-Item -LiteralPath $testDir -Recurse -Force
}
