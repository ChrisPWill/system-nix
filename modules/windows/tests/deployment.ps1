param([Parameter(Mandatory)][string]$Bundle)

. (Join-Path $Bundle 'common.ps1')
. (Join-Path $Bundle 'transaction.ps1')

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

$testDir = Join-Path ([IO.Path]::GetTempPath()) ('system nix ' + [guid]::NewGuid())
$roots = @{
    profile = Join-Path $testDir ('d' + [char]0x00fc + 'sk')
    localappdata = Join-Path $testDir 'local appdata'
    appdata = Join-Path $testDir 'appdata'
    startup = Join-Path $testDir 'startup'
}
function Get-WindowsRoots { $roots }
function Invoke-WinGet([string[]]$Arguments) {
    if ($Arguments[0] -eq 'install') { return @{ code = 42; output = @() } }
    @{ code = [int]0x8A150014; output = @() }
}
function Invoke-Reload($Actions) {
    if ($Actions -contains 'glazewm') {
        $script:reloadCount++
        if ($script:failReload) { throw 'simulated reload failure' }
    }
}

$fixture = Join-Path $testDir 'fixture with spaces'
$source = Join-Path $fixture 'files/settings'
$path = Join-Path $roots.profile ('native config/r' + [char]0x00e9 + 'glages.txt')
$stateDir = Join-Path $roots.localappdata 'system-nix/deployment'
$statePath = Join-Path $stateDir 'current.json'
$script:reloadCount = 0
$script:failReload = $false
$manifest = @{
    schemaVersion = 1; retainGenerations = 3; profile = 'test'
    packages = @{}
    files = @(@{
        name = 'settings'; owner = 'test'; root = 'profile'; path = 'native config/r' + [char]0x00e9 + 'glages.txt'
        payload = 'files/settings'; activation = 'glazewm'; sha256 = $null
    })
}
function Set-Fixture($Value) {
    [IO.File]::WriteAllText($source, $Value)
    $manifest.identity = $manifest.files[0].sha256 = Get-FileHashValue $source
    Write-JsonFile (Join-Path $fixture 'manifest.json') $manifest
}
function Deploy { Invoke-Deployment -Bundle $fixture }

try {
    foreach ($script in Get-ChildItem -LiteralPath $Bundle -Filter '*.ps1') {
        $tokens = $null
        $errors = $null
        $null = [System.Management.Automation.Language.Parser]::ParseFile($script.FullName, [ref]$tokens, [ref]$errors)
        Assert-Equal $errors.Count 0
    }
    $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $source))
    Set-Fixture 'initial'
    Invoke-Deployment -Bundle $fixture -DryRun
    Assert-Equal (Test-Path -LiteralPath $roots.localappdata) $false
    Assert-Equal (Test-Path -LiteralPath $path) $false
    Deploy
    Assert-Equal ([IO.File]::ReadAllText($path)) 'initial'
    $initial = (Read-JsonFile $statePath).history[0]
    Deploy
    Assert-Equal (Read-JsonFile $statePath).history[0] $initial
    Assert-Equal $script:reloadCount 1

    Set-Fixture 'second'
    Deploy
    [IO.File]::WriteAllText($path, 'user edit')
    Assert-Failure { Deploy } 'modified file'
    Assert-Failure { Invoke-Deployment -Bundle $fixture -Rollback } 'Modified since deployment'
    Invoke-Deployment -Bundle $fixture -Rollback -Force
    Assert-Equal ([IO.File]::ReadAllText($path)) 'initial'
    Invoke-Deployment -Bundle $fixture -Rollback
    Assert-Equal (Test-Path -LiteralPath $path) $false

    [IO.File]::WriteAllText($path, 'unmanaged')
    Assert-Failure { Deploy } 'Existing or modified file'
    Invoke-Deployment -Bundle $fixture -Force
    Invoke-Deployment -Bundle $fixture -Rollback
    Assert-Equal ([IO.File]::ReadAllText($path)) 'unmanaged'

    Remove-Item -LiteralPath $path
    $manifest.packages.demo = @{ id = 'Demo.Application'; source = 'winget'; scope = 'user'; version = $null; manual = $false }
    Set-Fixture 'third'
    Assert-Failure { Invoke-Deployment -Bundle $fixture -Install } 'Provisioning incomplete'
    $pendingDir = Get-GenerationDirectory $stateDir (Read-JsonFile $statePath).pending
    Assert-Equal (Read-JsonFile (Join-Path $pendingDir 'generation.json')).packages[0].status 'install-failed'
    Assert-Equal (Test-Path -LiteralPath $path) $false
    Invoke-Deployment -Bundle $fixture -Rollback
    Deploy
    Assert-Equal ([IO.File]::ReadAllText($path)) 'third'

    $script:failReload = $true
    Set-Fixture 'fourth'
    Assert-Failure { Deploy } 'simulated reload failure'
    Assert-Equal ([IO.File]::ReadAllText($path)) 'fourth'
    Assert-Failure { Deploy } 'interrupted or failed'
    Assert-Failure { Invoke-Deployment -Bundle $fixture -Rollback } 'simulated reload failure'
    Assert-Equal ([IO.File]::ReadAllText($path)) 'third'
    $script:failReload = $false
    Invoke-Deployment -Bundle $fixture -Rollback

    $valid = $manifest.files[0].path
    foreach ($invalid in @('../escape', '/absolute', 'C:/absolute', 'a/CON.txt', 'a/hidden:stream', 'a/b.')) {
        $manifest.files[0].path = $invalid
        Set-Fixture 'invalid'
        Assert-Failure { Invoke-Deployment -Bundle $fixture -DryRun } 'Unsafe relative path'
    }
    $manifest.files[0].path = $valid
    $manifest.files += $manifest.files[0].Clone()
    Set-Fixture 'duplicate'
    Assert-Failure { Invoke-Deployment -Bundle $fixture -DryRun } 'Duplicate file'
    Write-Host 'Deployment tests passed.'
} finally {
    Remove-Item -LiteralPath $testDir -Recurse -Force
}
