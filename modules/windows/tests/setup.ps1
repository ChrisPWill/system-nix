param([Parameter(Mandatory)][string]$Bundle)

. (Join-Path $Bundle 'common.ps1')
. (Join-Path $Bundle 'transaction.ps1')
. (Join-Path $Bundle 'setup-workflow.ps1')

function Assert-Equal($Actual, $Expected) {
    if ($Actual -cne $Expected) { throw "Expected '$Expected', got '$Actual'." }
}
function Assert-Failure([scriptblock]$Operation, $Pattern) {
    try { & $Operation }
    catch {
        if ($_ -match $Pattern) { return }
        throw
    }
    throw "Expected failure matching $Pattern."
}

$testDir = Join-Path ([IO.Path]::GetTempPath()) ('system nix setup ' + [guid]::NewGuid())
$roots = @{
    profile = Join-Path $testDir ('d' + [char]0x00fc + 'sk')
    localappdata = Join-Path $testDir 'local appdata'
    appdata = Join-Path $testDir 'appdata'
    startup = Join-Path $testDir 'startup'
    programs = Join-Path $testDir 'programs'
}
$stateDir = Join-Path $roots.localappdata 'system-nix/deployment'
$liveKanata = Join-Path $roots.localappdata 'system-nix/desktop/kanata.exe'
$liveWezTerm = Join-Path $roots.profile '.wezterm.lua'
$installed = @{ 'wez.wezterm' = $true; 'Git.Git' = $true; 'GitHub.cli' = $true; 'Obsidian.Obsidian' = $true }
$argumentsById = @{}
$answers = [Collections.Generic.Queue[object]]::new()
$invokedModes = [Collections.Generic.List[string]]::new()
$oldArchitecture = $env:PROCESSOR_ARCHITECTURE
$oldArchitectureOverride = $env:PROCESSOR_ARCHITEW6432

function Get-WindowsRoots { $roots }
function Read-SetupInput($Prompt) {
    if (!$answers.Count) { throw "Unexpected setup prompt: $Prompt" }
    $answer = $answers.Dequeue()
    if ($answer -is [scriptblock]) { & $answer } else { $answer }
}
function Invoke-WinGet([string[]]$Arguments, [switch]$ShowOutput) {
    $id = $Arguments[2]
    if ($Arguments[0] -eq 'list') {
        if ($installed[$id]) { return @{ code = 0; output = @("App Name  $id  1.0.0") } }
        return @{ code = [int]0x8A150014; output = @() }
    }
    Assert-Equal $ShowOutput.IsPresent $true
    if ($installed[$id]) { throw "Setup tried to reinstall $id." }
    $argumentsById[$id] = $Arguments
    if ($id -eq 'glzr-io.glazewm') { return @{ code = 42; output = @() } }
    $installed[$id] = $true
    @{ code = 0; output = @() }
}
function Invoke-Reload($Actions) {}
function Update-SetupPath {}
function Invoke-ObsidianSetup($Bundle, $Hashes, $Roots) {
    Assert-Equal (Get-FileHashValue (Join-Path $Bundle 'bootstrap/obsidian/Backup.ps1')) $Hashes.'Backup.ps1'
    Assert-Equal $Roots.profile $roots.profile
    $invokedModes.Add('Obsidian')
}
function Invoke-SetupDesktop($Path, $Mode) {
    Assert-Equal ([IO.File]::Exists($Path)) $true
    $invokedModes.Add($Mode)
}

try {
    $env:PROCESSOR_ARCHITECTURE = 'AMD64'
    $env:PROCESSOR_ARCHITEW6432 = $null
    $answers.Enqueue('q')
    Assert-Failure { Invoke-WindowsSetup -Bundle $Bundle } 'Setup paused'
    Assert-Equal $argumentsById.Count 0
    Assert-Equal (Test-Path -LiteralPath $testDir) $false

    $null = [IO.Directory]::CreateDirectory($roots.profile)
    [IO.File]::WriteAllText($liveWezTerm, 'original')
    $answers.Enqueue('y') # Flow Launcher
    $answers.Enqueue('y') # GlazeWM installer fails
    $answers.Enqueue('') # Recheck GlazeWM
    $answers.Enqueue('m') # Choose manual installation
    $answers.Enqueue({ $installed['glzr-io.glazewm'] = $true; '' })
    $answers.Enqueue('y') # YASB
    $answers.Enqueue('q') # Quit at Kanata
    Assert-Failure { Invoke-WindowsSetup -Bundle $Bundle } 'Setup paused'
    Assert-Equal $answers.Count 0
    Assert-Equal $argumentsById.Count 3
    Assert-Equal ($argumentsById['Flow-Launcher.Flow-Launcher'] -contains '--scope') $true
    Assert-Equal ($argumentsById['Flow-Launcher.Flow-Launcher'] -contains 'user') $true
    Assert-Equal ($argumentsById['AmN.yasb'] -contains '--scope') $false
    Assert-Equal ($argumentsById['AmN.yasb'] -contains '--interactive') $true
    Assert-Equal ($argumentsById['glzr-io.glazewm'] -contains 'Custom_InstallZebar=0') $true
    Assert-Equal (Test-Path -LiteralPath $liveKanata) $false

    $answers.Enqueue('y') # Copy Kanata
    $answers.Enqueue('') # Sign-in entries
    $answers.Enqueue('q') # Decline replacing existing configuration
    Assert-Failure { Invoke-WindowsSetup -Bundle $Bundle } 'Configuration deployment cancelled'
    Assert-Equal ([IO.File]::ReadAllText($liveWezTerm)) 'original'
    Assert-Equal (Get-FileHashValue $liveKanata) (Get-FileHashValue (Join-Path $Bundle 'bootstrap/kanata.exe'))
    Assert-Equal (Test-Path -LiteralPath (Join-Path $stateDir 'current.json')) $false

    $answers.Enqueue('') # Sign-in entries
    $answers.Enqueue('y') # Deploy files
    $answers.Enqueue('y') # Start desktop
    $answers.Enqueue('y') # Flow Launcher settings
    $answers.Enqueue('') # Completed Flow Launcher settings
    Invoke-WindowsSetup -Bundle $Bundle
    Assert-Equal ($invokedModes -join ',') 'Obsidian,Startup,Launcher'
    Assert-Equal (Get-FileHashValue $liveWezTerm) (Get-FileHashValue (Join-Path $Bundle 'files/wezterm'))

    [IO.File]::WriteAllText($liveKanata, 'different user-supplied binary')
    [IO.File]::WriteAllText((Join-Path $roots.localappdata 'system-nix/desktop/gaming.json'), '[]')
    $before = Get-FileHashValue (Join-Path $stateDir 'current.json')
    Invoke-WindowsSetup -Bundle $Bundle
    Assert-Equal (Get-FileHashValue (Join-Path $stateDir 'current.json')) $before
    Assert-Equal ([IO.File]::ReadAllText($liveKanata)) 'different user-supplied binary'
    Assert-Equal ($invokedModes -join ',') 'Obsidian,Startup,Launcher,Obsidian'

    Invoke-Deployment -Bundle $Bundle -Rollback
    Assert-Equal ([IO.File]::ReadAllText($liveWezTerm)) 'original'
    Assert-Equal $answers.Count 0
    Write-Host 'Guided Windows setup fixture passed.'
} finally {
    $env:PROCESSOR_ARCHITECTURE = $oldArchitecture
    $env:PROCESSOR_ARCHITEW6432 = $oldArchitectureOverride
    if (Test-Path -LiteralPath $testDir) { Remove-Item -LiteralPath $testDir -Force -Recurse }
}
