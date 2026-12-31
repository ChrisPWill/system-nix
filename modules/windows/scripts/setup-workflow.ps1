function Read-SetupInput($Prompt) {
    Write-Host "$Prompt " -NoNewline
    $line = [Console]::ReadLine()
    if ($null -eq $line) { throw 'Setup needs an interactive terminal. Run sw --windows --setup in WSL.' }
    $line.Trim().ToLowerInvariant()
}

function Read-SetupChoice($Prompt, [string[]]$Choices) {
    do { $choice = Read-SetupInput $Prompt } until ($choice -in $Choices)
    $choice
}

function Wait-SetupStep($Prompt) {
    if ((Read-SetupChoice "$Prompt [Enter/q to quit]" @('', 'q')) -eq 'q') {
        throw 'Setup paused. Run sw --windows --setup to resume.'
    }
}

function Install-SetupPackage($Package) {
    $arguments = @('install', '--id', $Package.id, '--exact', '--source', $Package.source, '--no-upgrade')
    if ($Package.version) { $arguments += @('--version', $Package.version) }
    if ($Package.scope -ne 'machine') { $arguments += @('--scope', 'user') }
    else { $arguments += '--interactive' }
    $options = $Package.PSObject.Properties['setupInstallerOptions']
    if ($options -and $options.Value.Count) { $arguments += @('--custom', ($options.Value -join ' ')) }
    $command = 'winget ' + (($arguments | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }) -join ' ')

    while ($true) {
        $entry = Get-PackageStatus $Package
        switch ($entry.status) {
            installed {
                Write-Host "$($Package.id) $($entry.installedVersion) is installed."
                return
            }
            winget-unavailable {
                Write-Host 'In Windows, open Microsoft Store, find App Installer, then install or update it.'
                Write-Host 'If App Installer is already installed, enable the winget alias in Settings > Apps > Advanced app settings > App execution aliases.'
                Wait-SetupStep 'Press Enter once winget --version works in Windows PowerShell.'
            }
            detection-failed {
                Write-Warning "WinGet could not check $($Package.id) (exit code $($entry.code))."
                Write-Host "Run winget list --id $($Package.id) --exact --source $($Package.source) in Windows PowerShell and finish any source prompts."
                Wait-SetupStep 'Press Enter to recheck.'
            }
            version-mismatch {
                Write-Warning "$($Package.id) $($entry.installedVersion) is installed. This profile requires $($Package.version)."
                Write-Host "Use Windows Settings > Apps > Installed apps to change the installed version. The install command is $command."
                Wait-SetupStep 'Press Enter when the requested version is installed.'
            }
            missing {
                Write-Host "$($Package.id) is missing."
                if ($Package.manual) {
                    Write-Host "Install $($Package.id) for Windows. The WinGet command is $command."
                    Wait-SetupStep 'Press Enter when installation finishes.'
                    continue
                }
                if ($Package.scope -eq 'machine') {
                    Write-Host 'This installer can show a Windows administrator prompt. Review it, finish the installer, and leave launch and sign-in options off if offered.'
                }
                if ($Package.id -eq 'glzr-io.glazewm') {
                    Write-Host 'Leave Zebar unchecked if the installer offers it. The desktop uses YASB.'
                }
                Write-Host 'Running WinGet here accepts the source and package agreements for this install.'
                $choice = Read-SetupChoice 'Run the installer now? [y/manual/q to quit]' @('y', 'm', 'manual', 'q')
                if ($choice -eq 'q') { throw 'Setup paused. Run sw --windows --setup to resume.' }
                if ($choice -in @('m', 'manual')) {
                    Write-Host "Run in Windows PowerShell: $command"
                    Wait-SetupStep 'Press Enter when the installer finishes.'
                    continue
                }
                $result = Invoke-WinGet ($arguments + @('--accept-source-agreements', '--accept-package-agreements')) -ShowOutput
                if ($result.code -ne 0) {
                    Write-Warning "$($Package.id) installer reported exit code $($result.code). Review the output above before retrying."
                    Wait-SetupStep 'Press Enter to check whether the app installed.'
                }
            }
        }
    }
}

function Initialize-SetupKanata($Bundle, $Manifest, $Roots) {
    if (!($Manifest.files | Where-Object name -eq 'kanata')) { return }
    $destination = Resolve-ManagedPath $Roots.localappdata 'system-nix/desktop/kanata.exe'
    if (Get-FileHashValue $destination) { Write-Host "Kanata is already present at $destination."; return }

    $architecture = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
    $hash = $Manifest.PSObject.Properties['kanataX64Sha256']
    if ($architecture -eq 'AMD64' -and $hash) {
        $source = Resolve-ManagedPath $Bundle 'bootstrap/kanata.exe'
        if ($hash.Value -notmatch '^[a-f0-9]{64}$' -or (Get-FileHashValue $source) -ne $hash.Value) {
            throw 'The bundled Kanata executable failed verification. Rebuild the bundle and try again.'
        }
        $choice = Read-SetupChoice 'Copy the bundled Kanata GUI with WinIOv2 for this user? [y/manual/q to quit]' @('y', 'm', 'manual', 'q')
        if ($choice -eq 'q') { throw 'Setup paused. Run sw --windows --setup to resume.' }
        if ($choice -eq 'y') {
            $destination = Resolve-ManagedPath $Roots.localappdata 'system-nix/desktop/kanata.exe'
            Copy-VerifiedFile $source $destination $hash.Value -CreateOnly
            Write-Host "Kanata is installed at $destination."
            return
        }
    }

    Write-Host 'Open https://github.com/jtroo/kanata/releases in your browser and download the Windows archive for your CPU.'
    Write-Host "Extract the GUI WinIOv2 executable without cmd_allowed in its name. Create the parent directory if needed, then save the executable at $destination."
    Write-Host 'Use the WinIOv2 variant so setup requires no keyboard driver.'
    do {
        Wait-SetupStep 'Press Enter after copying kanata.exe.'
        $destination = Resolve-ManagedPath $Roots.localappdata 'system-nix/desktop/kanata.exe'
        if (!(Get-FileHashValue $destination)) { Write-Warning "Still missing $destination." }
    } until ([IO.File]::Exists($destination))
}

function Invoke-SetupDesktop($Path, $Mode) {
    # Installers can add PATH entries after this PowerShell process was created.
    $env:Path = @($env:Path, [Environment]::GetEnvironmentVariable('Path', 'Machine'),
        [Environment]::GetEnvironmentVariable('Path', 'User')) -join ';'
    $powershell = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell/v1.0/powershell.exe'
    & $powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $Path -Mode $Mode
    if ($LASTEXITCODE -ne 0) { throw "Could not run desktop $Mode. Review the error above and rerun setup or sign in again to refresh PATH." }
}

. (Join-Path $PSScriptRoot 'obsidian.ps1')

function Invoke-WindowsSetup {
    param($Bundle, [switch]$Obsidian)

    $roots = Get-WindowsRoots
    $stateDir = Resolve-ManagedPath $roots.localappdata 'system-nix/deployment'
    $state = Read-DeploymentState (Resolve-ManagedPath $stateDir 'current.json')
    Assert-DeploymentReady $state
    $manifest = Read-Bundle $Bundle $roots $stateDir
    if ($Obsidian) {
        if (!$manifest.PSObject.Properties['obsidian']) { throw 'Obsidian recovery is disabled for this profile.' }
        Invoke-ObsidianSetup $Bundle $manifest.obsidian $roots
        return
    }
    $files = @($manifest.files | ForEach-Object name)
    Write-Host "Windows desktop setup for $($manifest.profile). You can quit and resume from this command."
    foreach ($package in $manifest.packages.PSObject.Properties) { Install-SetupPackage $package.Value }
    Initialize-SetupKanata $Bundle $manifest $roots

    if (!$state.history.Count -and 'desktop-startup' -in $files) {
        Write-Host 'In Windows Settings > Apps > Startup, turn off any separate GlazeWM, YASB or Zebar entries so system-nix can start the desktop once.'
        Wait-SetupStep 'Press Enter when startup entries are ready.'
    }

    Invoke-Deployment -Bundle $Bundle -ConfirmPlan {
        (Read-SetupChoice 'Apply the file changes above? Replaced files are backed up. [y/q]' @('y', 'q')) -eq 'y'
    }

    if ($manifest.PSObject.Properties['obsidian'] -and
        (Read-SetupChoice 'Set up Obsidian sync and vault backups? [y/n]' @('y', 'n')) -eq 'y') {
        Invoke-ObsidianSetup $Bundle $manifest.obsidian $roots
    }
    if ('desktop-script' -notin $files) { return }
    if ([IO.File]::Exists((Resolve-ManagedPath $roots.localappdata 'system-nix/desktop/gaming.json'))) {
        Write-Host 'Setup is complete. Gaming mode is still active. Run Toggle Gaming Mode from Windows Start when ready to use the desktop.'
        return
    }
    $desktop = Resolve-ManagedPath $roots.localappdata 'system-nix/desktop/desktop.ps1'
    if ((Read-SetupChoice 'Start the configured desktop now? Finish any game first. [y/n]' @('y', 'n')) -eq 'y') {
        Invoke-SetupDesktop $desktop Startup
        Write-Host 'The desktop has started.'
    }
    if ($manifest.packages.PSObject.Properties['flow-launcher'] -and
        (Read-SetupChoice 'Open Flow Launcher for first-time settings? [y/n]' @('y', 'n')) -eq 'y') {
        Invoke-SetupDesktop $desktop Launcher
        Write-Host 'In Flow Launcher Settings, turn off Start Flow Launcher on system startup and choose a dark theme.'
        Write-Host 'Under Hotkey, clear or move Alt+Space if it conflicts. Hold Caps Lock and press Ctrl+R to open Flow Launcher from GlazeWM.'
        Wait-SetupStep 'Press Enter when you finish the settings.'
    }
    Write-Host 'Windows desktop setup complete.'
}
