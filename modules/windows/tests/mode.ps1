param([Parameter(Mandatory)][string]$Bundle)

$ErrorActionPreference = 'Stop'
$testDir = Join-Path ([IO.Path]::GetTempPath()) ('system nix modes ' + [guid]::NewGuid())
$null = [IO.Directory]::CreateDirectory($testDir)
try {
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
function Start-Process($FilePath, $ArgumentList) { $null = $testProcesses.Add('kanata') }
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
