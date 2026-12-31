function Initialize-PersonalSync($Executable, $State, $Personal, $FolderId) {
    $configPath = Join-Path $State 'config.xml'
    if ([IO.File]::Exists($configPath)) {
        $config = [xml][IO.File]::ReadAllText($configPath)
        $folder = $config.configuration.folder | Where-Object { $_.id -eq $FolderId -and $_.path -eq $Personal }
        if (!$folder) { throw 'Existing Syncthing configuration differs. Review it before continuing.' }
        return
    }

    # Generate a new identity locally and publish the complete configuration in one move.
    $stage = "$State-$([guid]::NewGuid())"
    & $Executable generate --home $stage --no-port-probing | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Syncthing could not generate a local identity.' }
    $file = Join-Path $stage 'config.xml'
    $config = [xml][IO.File]::ReadAllText($file)
    $settings = $config.configuration
    if ($settings.SelectSingleNode('folder')) { throw 'Unexpected default Syncthing folder.' }
    $settings.gui.address = '127.0.0.1:58644'
    $settings.options.natEnabled = 'false'
    $listen = $settings.options.SelectSingleNode('listenAddress')
    $listen.InnerText = 'tcp://0.0.0.0:22001'
    foreach ($address in @('quic://0.0.0.0:22001', 'dynamic+https://relays.syncthing.net/endpoint')) {
        $listen = $settings.options.InsertAfter($listen.CloneNode($true), $listen)
        $listen.InnerText = $address
    }
    $folder = $settings.defaults.folder.CloneNode($true)
    $folder.id = $FolderId
    $folder.label = 'Personal Obsidian'
    $folder.path = $Personal
    $versioning = $folder.SelectSingleNode('versioning')
    $versioning.SetAttribute('type', 'staggered')
    $age = $config.CreateElement('param')
    $age.SetAttribute('key', 'maxAge')
    $age.SetAttribute('val', '15552000')
    $null = $versioning.PrependChild($age)
    $null = $settings.PrependChild($folder)
    $config.Save($file)
    [IO.Directory]::Move($stage, $State)
}

function Register-VaultTask($Name, $Executable, $Arguments, [switch]$Hourly) {
    if (Get-ScheduledTask -TaskPath '\' | Where-Object TaskName -eq $Name) {
        Write-Host "Keeping existing task $Name."
        return
    }
    $user = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $action = New-ScheduledTaskAction -Execute $Executable -Argument $Arguments
    $triggers = @(New-ScheduledTaskTrigger -AtLogOn -User $user)
    $limit = [TimeSpan]::Zero
    if ($Hourly) {
        $triggers += New-ScheduledTaskTrigger -Once -At (Get-Date).AddHours(1) -RepetitionInterval (New-TimeSpan -Hours 1)
        $limit = New-TimeSpan -Minutes 20
    }
    $settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -StartWhenAvailable -ExecutionTimeLimit $limit
    $principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
    Register-ScheduledTask -TaskName $Name -Action $action -Trigger $triggers -Settings $settings -Principal $principal | Out-Null
    Write-Host "Registered $Name."
}

function Restore-Vault($Git, $Gh, $Owner, $Name, $Path) {
    if (![IO.Directory]::Exists($Path)) {
        if ($Name -eq 'Family') {
            Write-Host 'Restore Family from a local copy and rerun setup for its local history.'
            return
        }
        $repo = Get-VaultRepository $Owner $Name
        if ((Read-SetupChoice "Clone private $repo into $Path? [y/n]" @('y','n')) -eq 'n') { return }
        Assert-PrivateVault $Gh $repo
        $stage = "$Path-$([guid]::NewGuid())"
        & $Git clone --branch main --single-branch "https://github.com/$repo.git" $stage
        if ($LASTEXITCODE -ne 0) { throw "Could not restore $Name. Check native Git authentication." }
        [IO.Directory]::Move($stage, $Path)
    }
    foreach ($item in @('.git', '.obsidian', '.gitignore')) {
        if (!(Test-Path -LiteralPath (Join-Path $Path $item))) { throw "Missing $item in $Path. Review the vault first." }
    }
    if ((& $Git -C $Path branch --show-current) -ne 'main') { throw "Expected main in $Path." }
    if ($Name -ne 'Family') {
        $repo = Get-VaultRepository $Owner $Name
        $targets = @(& $Git -C $Path remote get-url --push --all origin)
        if ($targets.Count -ne 1 -or $targets[0] -cne "https://github.com/$repo.git") {
            throw "Unexpected push destination for $Name."
        }
    }
    if ($Name -in 'Career','Journal') {
        & $Git -C $Path check-ignore -q -- 'Local Only/exclusion-test.md'
        if ($LASTEXITCODE -ne 0) { throw "Local Only must be ignored in $Name." }
    }
    if (& $Git -C $Path ls-files -- ':(icase)Local Only/**') { throw "Local Only is tracked in $Name." }
    if ($LASTEXITCODE -ne 0) { throw "Could not verify exclusions for $Name." }
    $Path
}

function Invoke-ObsidianSetup($Bundle, $Hashes, $Roots) {
    $source = Resolve-ManagedPath $Bundle 'bootstrap/obsidian'
    $install = Resolve-ManagedPath $Roots.localappdata 'ObsidianVault'
    $files = @('Vaults.ps1','Backup.ps1','BackupLauncher.cs','stignore','syncthing.exe')
    foreach ($file in $files) {
        $hash = $Hashes.$file
        if ($hash -notmatch '^[a-f0-9]{64}$' -or (Get-FileHashValue (Join-Path $source $file)) -ne $hash) {
            throw "Invalid Obsidian payload: $file"
        }
    }
    . (Join-Path $source 'Vaults.ps1')
    if (!(Get-Command git.exe -ErrorAction SilentlyContinue) -or !(Get-Command gh.exe -ErrorAction SilentlyContinue)) {
        throw 'Install native Git and GitHub CLI, sign in with gh auth login and rerun sw --windows --obsidian.'
    }
    $git = (Get-Command git.exe -CommandType Application -TotalCount 1).Source
    $gh = (Get-Command gh.exe -CommandType Application -TotalCount 1).Source
    $owner = & $gh api user --jq .login
    if ($LASTEXITCODE -ne 0) { throw 'Sign in with native gh auth login and run gh auth setup-git.' }
    if ($owner -notmatch '^[a-zA-Z0-9][a-zA-Z0-9-]{0,38}$') { throw 'Expected a single GitHub account.' }
    $ownerFile = Join-Path $install 'owner.txt'
    if ([IO.File]::Exists($ownerFile) -and [IO.File]::ReadAllText($ownerFile) -cne $owner) {
        throw 'The signed-in GitHub account differs from the installed backup account.'
    }
    $backup = Join-Path $install 'Backup.ps1'
    if ([IO.File]::Exists($backup) -and (Get-FileHashValue $backup) -ne $Hashes.'Backup.ps1') {
        Write-Host "Keeping the existing installation at $install. See the recovery guide for migration."
        return
    }
    $architecture = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
    if ($architecture -ne 'AMD64') {
        throw 'The bundled Syncthing executable requires x64 Windows.'
    }
    Write-Host "Windows Obsidian setup for $owner. Personal syncs with paired devices. Four vaults use private GitHub backups. Family stays local."
    Write-Host 'Pause other devices and reconcile newer changes before enabling Personal sync.'
    if ((Read-SetupChoice 'Restore missing vaults and schedule backups for available vaults? [y/n]' @('y','n')) -eq 'n') { return }

    $tasks = [ordered]@{
        Personal = 'Obsidian Vault Backup'
        Writing = 'Obsidian Writing Backup'
        Career = 'Obsidian Career Backup'
        Journal = 'Obsidian Journal Backup'
        Family = 'Obsidian Family Local History'
    }
    $vaults = @{}
    foreach ($name in $tasks.Keys) {
        $path = Resolve-ManagedPath $Roots.profile "Documents/$name"
        $vaults[$name] = Restore-Vault $git $gh $owner $name $path
    }
    if (@($vaults.Values | Where-Object { $_ }).Count -eq 0) { return }
    foreach ($file in @('Vaults.ps1','BackupLauncher.cs','Backup.ps1')) {
        $destination = Join-Path $install $file
        if (![IO.File]::Exists($destination)) {
            Copy-VerifiedFile (Join-Path $source $file) $destination $Hashes.$file -CreateOnly
        } elseif ((Get-FileHashValue $destination) -ne $Hashes.$file) { throw "Review existing $destination." }
    }
    if (![IO.File]::Exists($ownerFile)) { [IO.File]::WriteAllText($ownerFile, $owner) }
    $launcher = Join-Path $install 'BackupLauncher.exe'
    if (![IO.File]::Exists($launcher)) {
        $compiler = Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
        & $compiler /nologo /target:winexe "/out:$launcher" (Join-Path $install 'BackupLauncher.cs')
        if ($LASTEXITCODE -ne 0) { throw 'Could not compile the hidden backup launcher.' }
    }

    if ($vaults.Personal) {
        $ignore = Join-Path $vaults.Personal '.stignore'
        if (![IO.File]::Exists($ignore)) {
            Copy-VerifiedFile (Join-Path $source 'stignore') $ignore $Hashes.stignore -CreateOnly
        } else {
            $rules = Get-Content -LiteralPath $ignore
            foreach ($rule in Get-Content -LiteralPath (Join-Path $source 'stignore')) {
                if ($rule -and $rule -notin $rules) { throw 'Review Personal .stignore before enabling sync.' }
            }
        }
        $state = Join-Path $install 'Syncthing'
        $exe = Join-Path $install 'syncthing.exe'
        if (![IO.File]::Exists($exe)) {
            Copy-VerifiedFile (Join-Path $source 'syncthing.exe') $exe $Hashes.'syncthing.exe' -CreateOnly
        } elseif ((Get-FileHashValue $exe) -ne $Hashes.'syncthing.exe') {
            throw 'Review the existing Syncthing executable before continuing.'
        }
        $config = Join-Path $state 'config.xml'
        if ([IO.File]::Exists($config)) {
            $folderId = ([xml][IO.File]::ReadAllText($config)).configuration.folder.id
            if ($folderId -isnot [string]) { throw 'Review existing Syncthing folders before continuing.' }
        } else {
            $folderId = Read-SetupInput 'Enter the Personal folder ID shown on your other device, or press Enter for a new share'
            if (!$folderId) { $folderId = [guid]::NewGuid().ToString('N') }
        }
        if ($folderId -notmatch '^[a-z0-9_-]+$') { throw 'Invalid Syncthing folder ID.' }
        Initialize-PersonalSync $exe $state $vaults.Personal $folderId
        Register-VaultTask 'Obsidian Syncthing' $exe ('serve --home "{0}" --no-console --no-browser' -f $state)
        Write-Host 'Start Obsidian Syncthing in Task Scheduler and open http://127.0.0.1:58644/ to pair devices.'
    }
    foreach ($name in $tasks.Keys) {
        if ($vaults[$name]) { Register-VaultTask $tasks[$name] $launcher $name -Hourly }
    }
    Write-Host 'Open the restored folders as vaults in Obsidian. Check the logs under the ObsidianVault directory after the first run.'
}
