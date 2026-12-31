param([Parameter(Mandatory)][string]$Bundle)

. (Join-Path $Bundle 'common.ps1')
. (Join-Path $Bundle 'obsidian.ps1')
$source = Join-Path $Bundle 'bootstrap/obsidian'
. (Join-Path $source 'Vaults.ps1')
$hashes = (Read-JsonFile (Join-Path $Bundle 'manifest.json')).obsidian

function Assert-Failure([scriptblock]$Operation, $Pattern) {
    try { & $Operation }
    catch {
        if ($_ -match $Pattern) { return }
        throw
    }
    throw "Expected failure matching $Pattern."
}

function Invoke-TestGh {
    $script:LASTEXITCODE = 0
    '{"full_name":"example/obsidian-vault","private":false,"visibility":"public"}'
}
Assert-Failure { Assert-PrivateVault Invoke-TestGh 'example/obsidian-vault' } 'private GitHub'
Assert-Failure { Get-VaultRepository example Family } 'no remote'
if ((Get-VaultRepository example Personal) -ne 'example/obsidian-vault') { throw 'Wrong Personal repository.' }

$testDir = Join-Path ([IO.Path]::GetTempPath()) ('vault fixture ' + [guid]::NewGuid())
$null = [IO.Directory]::CreateDirectory($testDir)
try {
    $roots = @{ profile = $testDir; localappdata = $testDir }
    $invalid = $hashes.PSObject.Copy()
    $invalid.'Backup.ps1' = 'invalid'
    Assert-Failure { Invoke-ObsidianSetup $Bundle $invalid $roots } 'Invalid Obsidian payload'

    # Exercise the generated XML without starting a daemon or pairing a device.
    function New-TestIdentity {
        $script:LASTEXITCODE = 0
        $folder = $args[2]
        $null = [IO.Directory]::CreateDirectory($folder)
        [IO.File]::WriteAllText((Join-Path $folder 'config.xml'), @'
<configuration>
  <gui><address>127.0.0.1:8384</address></gui>
  <options><natEnabled>true</natEnabled><listenAddress>default</listenAddress></options>
  <defaults><folder id="" label="" path="" type="sendreceive"><device id="local"/><versioning/></folder></defaults>
</configuration>
'@)
    }

    $state = Join-Path $testDir 'state'
    $personal = Join-Path $testDir 'Personal'
    Initialize-PersonalSync New-TestIdentity $state $personal 'test-share'
    $path = Join-Path $state 'config.xml'
    $config = ([xml][IO.File]::ReadAllText($path)).configuration
    if ($config.folder.id -ne 'test-share' -or $config.folder.path -ne $personal -or
        $config.folder.type -ne 'sendreceive' -or $config.folder.versioning.type -ne 'staggered' -or
        $config.folder.versioning.param.val -ne '15552000' -or $config.gui.address -ne '127.0.0.1:58644' -or
        $config.options.natEnabled -ne 'false' -or $config.options.listenAddress.Count -ne 3) {
        throw 'Unexpected Syncthing configuration.'
    }
    $before = Get-FileHashValue $path
    Initialize-PersonalSync New-TestIdentity $state $personal 'test-share'
    Assert-Failure { Initialize-PersonalSync New-TestIdentity $state $personal 'different' } 'configuration differs'
    if ((Get-FileHashValue $path) -ne $before) { throw 'Existing Syncthing configuration changed.' }
    Write-Host 'Obsidian recovery fixture passed.'
} finally {
    [IO.Directory]::Delete($testDir, $true)
}
