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
$null = [IO.Directory]::CreateDirectory($testDir)
$roots = @{
    profile = Join-Path $testDir ('d' + [char]0x00fc + 'sk')
    localappdata = Join-Path $testDir 'local appdata'
    appdata = Join-Path $testDir 'appdata'
    startup = Join-Path $testDir 'startup'
    programs = Join-Path $testDir 'programs'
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
    if (Test-Path -LiteralPath (Join-Path $Bundle 'manifest.json')) {
        $built = Read-Bundle $Bundle $roots $stateDir
        if ([Environment]::OSVersion.Platform -eq 'Win32NT') {
            $managedLink = $built.files | Where-Object name -eq 'gaming-shortcut'
            $linkPath = Join-Path $testDir $managedLink.path
            [IO.File]::Copy((Join-Path $Bundle $managedLink.payload), $linkPath)
            $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($linkPath)
            $hotkey = ($shortcut.Hotkey.Split('+') | Sort-Object) -join '+'
            Assert-Equal $hotkey 'Alt+Ctrl+G+Shift'
            $target = [Environment]::ExpandEnvironmentVariables($shortcut.TargetPath)
            Assert-Equal $target (Join-Path $env:LOCALAPPDATA 'system-nix\desktop\windows-toggle-mode.cmd')
        }
        foreach ($file in $built.files | Where-Object { $_.path -like '*.ps1' }) {
            $tokens = $null
            $errors = $null
            $null = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $Bundle $file.payload), [ref]$tokens, [ref]$errors)
            Assert-Equal $errors.Count 0
        }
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

    if ([Environment]::OSVersion.Platform -eq 'Win32NT') {
        $startupPath = Join-Path $roots.startup 'system-nix-desktop.cmd'
        $startupSource = Join-Path $fixture 'files/startup'
        [IO.File]::WriteAllText($startupSource, '@echo off')
        $startup = @{
            name = 'startup'; owner = 'test'; root = 'startup'; path = 'system-nix-desktop.cmd'
            payload = 'files/startup'; activation = $null; sha256 = Get-FileHashValue $startupSource
        }
        $manifest.files += $startup
        Set-Fixture 'locked update'
        $testLockedHandle = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite')
        try {
            $message = 'Could not replace .*' + [regex]::Escape([IO.Path]::GetFileName($path)) + '.*Close the app'
            Assert-Failure { Deploy } $message
            Assert-Equal ([IO.File]::ReadAllText($path)) 'third'
            Assert-Equal (Test-Path -LiteralPath $startupPath) $false
            Invoke-Deployment -Bundle $fixture -Rollback

            # Release the NTFS handle when deployment reaches its first retry.
            $script:retryCount = 0
            function Start-Sleep($Milliseconds) {
                $script:retryCount++
                $testLockedHandle.Dispose()
            }
            Deploy
            Assert-Equal $script:retryCount 1
            Assert-Equal ([IO.File]::ReadAllText($path)) 'locked update'
            Assert-Equal (Test-Path -LiteralPath $startupPath) $true
            Invoke-Deployment -Bundle $fixture -Rollback
            Assert-Equal (Test-Path -LiteralPath $startupPath) $false
        } finally {
            $testLockedHandle.Dispose()
            Remove-Item -LiteralPath Function:Start-Sleep -ErrorAction SilentlyContinue
        }
        $manifest.files = @($manifest.files[0])
    }

    $otherSource = Join-Path $fixture 'files/untouched'
    [IO.File]::WriteAllText($otherSource, 'untouched')
    $untouched = $manifest.files[0].Clone()
    $untouched.name = 'untouched'
    $untouched.path = 'untouched.txt'
    $untouched.payload = 'files/untouched'
    $untouched.sha256 = Get-FileHashValue $otherSource
    $manifest.files += $untouched
    Set-Fixture 'fifth'
    $copy = (Get-Command Copy-VerifiedFile).ScriptBlock
    function Copy-VerifiedFile($Source, $Destination, $Hash, [scriptblock]$CheckDestination = {}) {
        if ($Destination.EndsWith('untouched.txt')) {
            # Model another writer racing with recovery. The planned file was never copied.
            [IO.File]::WriteAllText($Destination, 'other writer')
            throw 'simulated interruption during copy'
        }
        & $copy $Source $Destination $Hash $CheckDestination
    }
    Assert-Failure { Deploy } 'interruption during copy'
    $pendingDir = Get-GenerationDirectory $stateDir (Read-JsonFile $statePath).pending
    $pendingPath = Join-Path $pendingDir 'generation.json'
    $pending = Read-JsonFile $pendingPath
    # The second write was prepared but the content never matched either saved hash.
    # Discard the simulated concurrent edit, then recover the first file.
    Remove-Item -LiteralPath (Join-Path $roots.profile 'untouched.txt')
    Assert-Equal $pending.changes[0].started $true
    Assert-Equal ([IO.File]::ReadAllText($path)) 'fifth'
    Invoke-Deployment -Bundle $fixture -Rollback
    Assert-Equal ([IO.File]::ReadAllText($path)) 'third'
    $manifest.files = @($manifest.files[0])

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
