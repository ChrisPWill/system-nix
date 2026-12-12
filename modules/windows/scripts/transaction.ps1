function Get-GenerationDirectory($StateDir, $Id) {
    if ($Id -notmatch '^[a-f0-9]{32}$') { throw "Invalid generation ID: $Id" }
    Resolve-ManagedPath $StateDir "generations/$Id"
}

function Read-DeploymentState($StatePath) {
    if ([IO.File]::Exists($StatePath)) { Read-JsonFile $StatePath }
    else { [pscustomobject]@{ history = @(); pending = $null; rollingBack = $false } }
}

function Assert-DeploymentReady($State) {
    if ($State.pending -or $State.rollingBack) {
        throw 'A deployment was interrupted or failed. Run sw --windows --rollback before trying again.'
    }
}

function Get-DeploymentPlan($Manifest, $Previous, $Roots, $StateDir, [switch]$Force) {
    $old = @{}
    foreach ($file in $Previous) {
        $old[(Get-ManagedDestination $Roots $file $StateDir)] = $file
    }
    foreach ($file in $Manifest.files) {
        $path = Get-ManagedDestination $Roots $file $StateDir
        $live = Get-FileHashValue $path
        $prior = $old[$path]
        $old.Remove($path)
        $expected = if ($prior) { $prior.sha256 } else { $null }
        if ($prior -and $live -ne $expected -and $live -eq $file.sha256) {
            Write-Warning "Managed file already changed to the desired contents: $path"
        }
        if ($live -ne $expected -and $live -ne $file.sha256) {
            if (!$Force) { throw "Existing or modified file: $path. Review it and use --force to replace it." }
            Write-Warning "Replacing existing or modified file: $path"
        }
        [pscustomobject]@{
            file = $file
            before = $live
            after = $file.sha256
            owned = if ($prior) { $prior.owned } else { $null -eq $live }
        }
    }
    foreach ($prior in $old.Values) {
        $path = Get-ManagedDestination $Roots $prior $StateDir
        $live = Get-FileHashValue $path
        if ($live -ne $prior.sha256) { Write-Warning "Leaving modified file from removed declaration: $path"; continue }
        if ($prior.owned) {
            [pscustomobject]@{ file = $prior; before = $live; after = $null; owned = $true }
        }
    }
}

function Undo-Generation($StateDir, $StatePath, $State, $Roots, [switch]$DryRun, [switch]$Force) {
    $pending = $null -ne $State.pending
    $id = if ($pending) { $State.pending } elseif ($State.history.Count) { $State.history[0] }
    if (!$id) { Write-Host 'No configuration generation to roll back.'; return }
    $directory = Get-GenerationDirectory $StateDir $id
    $generation = Read-JsonFile (Join-Path $directory 'generation.json')
    $restore = @()
    foreach ($change in $generation.changes) {
        $path = Get-ManagedDestination $Roots $change.file $StateDir
        if (!$change.started) { continue }
        $live = Get-FileHashValue $path
        if ($live -ne $change.before -and $live -ne $change.after) {
            if (!$Force) { throw "Modified since deployment: $path. Review it and use --force to restore the backup." }
            Write-Warning "Restoring over modified file: $path"
        }
        $backup = Resolve-ManagedPath $directory $change.backup
        if ($change.before -and (Get-FileHashValue $backup) -ne $change.before) { throw "Invalid backup: $backup" }
        if ($live -ne $change.before) { Write-Host "Restore $path" }
        $restore += @{ change = $change; path = $path; backup = $backup; live = $live }
    }
    if ($DryRun) { return }
    $State.rollingBack = $true
    Write-JsonFile $StatePath $State

    foreach ($item in $restore) {
        $change = $item.change
        $path = $item.path
        if ((Get-FileHashValue $path) -ne $item.live) { throw "File changed during rollback: $path" }
        if ($item.live -eq $change.before) { continue }
        if ($change.before) {
            Copy-VerifiedFile $item.backup $path $change.before {
                if ((Get-FileHashValue $path) -ne $item.live) { throw "File changed during rollback: $path" }
            }
        } else { [IO.File]::Delete($path) }
    }
    Invoke-Reload @($restore | Where-Object { $_.change.before } | ForEach-Object { $_.change.file.activation })
    if ($pending) { $State.pending = $null }
    else { $State.history = @($State.history | Select-Object -Skip 1) }
    $State.rollingBack = $false
    Write-JsonFile $StatePath $State
    Remove-Item -LiteralPath $directory -Recurse -Force
    Write-Host "Restored configuration before $id."
}

function Invoke-Deployment {
    param($Bundle, [switch]$DryRun, [switch]$Install, [switch]$Force, [switch]$Rollback, [scriptblock]$ConfirmPlan)

    if ($Install -and ($Rollback -or $DryRun)) { throw 'Choose installation, dry-run or rollback separately.' }
    $roots = Get-WindowsRoots
    $stateDir = Resolve-ManagedPath $roots.localappdata 'system-nix/deployment'
    $statePath = Resolve-ManagedPath $stateDir 'current.json'
    $lock = $null
    try {
        if (!$DryRun) {
            $null = [IO.Directory]::CreateDirectory($stateDir)
            $lockPath = Resolve-ManagedPath $stateDir 'deployment.lock'
            $lock = [IO.File]::Open($lockPath, 'OpenOrCreate', 'ReadWrite', 'None')
        }
        $state = Read-DeploymentState $statePath
        if ($Rollback) {
            Undo-Generation $stateDir $statePath $state $roots -DryRun:$DryRun -Force:$Force
            return
        }
        Assert-DeploymentReady $state

        $manifest = Read-Bundle $Bundle $roots $stateDir
        $previous = @()
        $previousIdentity = $null
        if ($state.history.Count) {
            $priorDir = Get-GenerationDirectory $stateDir $state.history[0]
            $priorGeneration = Read-JsonFile (Join-Path $priorDir 'generation.json')
            $previous = $priorGeneration.files
            $previousIdentity = $priorGeneration.identity
        }
        $plan = @(Get-DeploymentPlan $manifest $previous $roots $stateDir -Force:($Force -or $ConfirmPlan))
        # Resolve replacements before creating files. Register entry points after the app files are present.
        $changes = @($plan | Where-Object { $_.before -ne $_.after } | Sort-Object {
            if ($_.file.root -in @('startup', 'programs')) {
                if ($_.after) { 3 } else { 0 }
            } elseif ($_.before) { 1 }
            else { 2 }
        }, { $_.file.name })
        $packages = @(Get-PackagePlan $manifest.packages)
        foreach ($entry in $packages) {
            $manual = if ($entry.package.manual -or $entry.package.scope -eq 'machine') { ' (manual provisioning)' } else { '' }
            Write-Host "$($entry.package.id): $($entry.status)$manual"
        }
        if (!$ConfirmPlan -and ($packages | Where-Object {
            $_.status -ne 'installed' -and ($_.package.manual -or $_.package.scope -eq 'machine')
        })) {
            Write-Host 'Run sw --windows --setup for guided installation of the native desktop apps.'
        }
        foreach ($change in $changes) {
            $verb = if (!$change.after) { 'Remove' } elseif ($change.before) { 'Replace' } else { 'Create' }
            Write-Host "$verb $(Get-ManagedDestination $roots $change.file $stateDir)"
        }
        if ($DryRun) { return }
        if ($ConfirmPlan -and $changes.Count -and !(& $ConfirmPlan)) {
            throw 'Configuration deployment cancelled. Run sw --windows --setup to resume.'
        }

        $id = [guid]::NewGuid().ToString('N')
        $directory = Get-GenerationDirectory $stateDir $id
        $generationPath = Join-Path $directory 'generation.json'
        $generation = [ordered]@{
            identity = $manifest.identity
            profile = $manifest.profile
            outcome = 'pending'
            packages = $packages
            files = @($plan | Where-Object after | ForEach-Object {
                $_.file | Add-Member -NotePropertyName owned -NotePropertyValue $_.owned -Force -PassThru
            })
            changes = @()
        }

        # Save all backups before recording the pending generation or replacing any file.
        for ($i = 0; $i -lt $changes.Count; $i++) {
            $change = $changes[$i]
            $path = Get-ManagedDestination $roots $change.file $stateDir
            $backup = "backups/$i"
            if ($change.before) { Copy-VerifiedFile $path (Join-Path $directory $backup) $change.before }
            $generation.changes += @{
                file = $change.file; before = $change.before; after = $change.after
                backup = $backup; started = $false
            }
        }
        $provision = $Install -and @($packages | Where-Object {
            !$_.package.manual -and $_.package.scope -ne 'machine' -and $_.status -ne 'installed'
        }).Count -gt 0
        $record = $changes.Count -or $provision -or $previousIdentity -ne $manifest.identity
        if (!$record) { Write-Host 'Configuration files are unchanged.'; return }
        Write-JsonFile $generationPath $generation
        $state.pending = $id
        Write-JsonFile $statePath $state

        try {
            if ($Install) {
                foreach ($entry in $packages) {
                    if ($entry.status -ne 'missing' -or $entry.package.manual -or $entry.package.scope -eq 'machine') { continue }
                    Invoke-PackageInstall $entry
                    Write-Host "$($entry.package.id): $($entry.status) ($($entry.code))"
                    Write-JsonFile $generationPath $generation
                }
                $failed = @($packages | Where-Object {
                    !$_.package.manual -and $_.package.scope -ne 'machine' -and $_.status -notin @('installed', 'installed-now')
                })
                if ($failed.Count) { throw "Provisioning incomplete: $($failed.package.id -join ', ')." }
            }
            foreach ($change in $generation.changes) {
                $path = Get-ManagedDestination $roots $change.file $stateDir
                if ((Get-FileHashValue $path) -ne $change.before) { throw "File changed during deployment: $path" }
                $change.started = $true
                Write-JsonFile $generationPath $generation
                if ($change.after) {
                    Copy-VerifiedFile (Resolve-ManagedPath $Bundle $change.file.payload) $path $change.after {
                        if ((Get-FileHashValue $path) -ne $change.before) { throw "File changed during deployment: $path" }
                    }
                } else { [IO.File]::Delete($path) }
            }
            Invoke-Reload @($changes | Where-Object after | ForEach-Object { $_.file.activation })
            $generation.outcome = 'complete'
            Write-JsonFile $generationPath $generation
        } catch {
            $failure = $_
            $generation.outcome = 'failed'
            try { Write-JsonFile $generationPath $generation }
            catch { Write-Warning "Could not record the failure in the deployment journal: $_" }
            throw "Generation $id failed: $failure Use --rollback to recover configuration files. Package changes remain installed."
        }

        $history = @($id) + @($state.history)
        $state.history = @($history | Select-Object -First $manifest.retainGenerations)
        $state.pending = $null
        Write-JsonFile $statePath $state
        foreach ($oldId in ($history | Select-Object -Skip $manifest.retainGenerations)) {
            Remove-Item -LiteralPath (Get-GenerationDirectory $stateDir $oldId) -Recurse -Force
        }
        Write-Host "Deployed generation $id."
    } finally {
        if ($lock) { $lock.Dispose() }
    }
}
