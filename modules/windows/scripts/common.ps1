Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'native-apps.ps1')

function Get-WindowsRoots {
    @{
        profile = [Environment]::GetFolderPath('UserProfile')
        appdata = [Environment]::GetFolderPath('ApplicationData')
        localappdata = [Environment]::GetFolderPath('LocalApplicationData')
        startup = [Environment]::GetFolderPath('Startup')
        programs = [Environment]::GetFolderPath('Programs')
    }
}

function Resolve-ManagedPath($Root, $Relative) {
    if (!$Root -or ![IO.Path]::IsPathRooted($Root)) { throw "Missing absolute root for $Relative" }
    foreach ($segment in $Relative.Split('/')) {
        if (!$segment -or $segment -match '[<>:"|?*\\\x00-\x1f]|[. ]$' -or
            $segment -match '^ *(con|prn|aux|nul|com[0-9\u00b9\u00b2\u00b3]|lpt[0-9\u00b9\u00b2\u00b3]|conin\$|conout\$) *(\.|$)') {
            throw "Unsafe relative path: $Relative"
        }
        $Root = Join-Path $Root $segment
        $item = Get-Item -LiteralPath $Root -Force -ErrorAction SilentlyContinue
        if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Refusing to traverse reparse point: $Root"
        }
    }
    [IO.Path]::GetFullPath($Root)
}

function Get-FileHashValue($Path) {
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
    }
    if (Test-Path -LiteralPath $Path) { throw "Expected a file: $Path" }
    return $null
}

function Write-ReplacedFile($Path, [scriptblock]$WriteStage, [scriptblock]$CheckDestination = {}, [switch]$CreateOnly) {
    $directory = [IO.Path]::GetDirectoryName($Path)
    $null = [IO.Directory]::CreateDirectory($directory)
    $stage = Join-Path $directory ('.system-nix-' + [guid]::NewGuid().ToString('N') + '.tmp')
    try {
        & $WriteStage $stage
        $retryDelays = @(0, 100, 250, 500)
        foreach ($delay in $retryDelays) {
            if ($delay) { Start-Sleep -Milliseconds $delay }
            & $CheckDestination
            try {
                if (!$CreateOnly -and [IO.File]::Exists($Path)) { [IO.File]::Replace($stage, $Path, [NullString]::Value) }
                else { [IO.File]::Move($stage, $Path) }
                return
            } catch {
                $failure = $_.Exception.GetBaseException()
                $fileInUse = [Environment]::OSVersion.Platform -eq 'Win32NT' -and
                    $failure -is [IO.IOException] -and ($failure.HResult -band 0xffff) -in @(32, 33, 1175)
                if ($fileInUse -and $delay -ne $retryDelays[-1]) { continue }
                $hint = if ($fileInUse) { ' Close the app or editor using this file and try again.' } else { '' }
                throw [IO.IOException]::new("Could not replace '${Path}': $($failure.Message)$hint", $failure)
            }
        }
    } finally {
        if ([IO.File]::Exists($stage)) { [IO.File]::Delete($stage) }
    }
}

function Copy-VerifiedFile($Source, $Destination, $Hash, [scriptblock]$CheckDestination = {}, [switch]$CreateOnly) {
    Write-ReplacedFile $Destination {
        param($stage)
        [IO.File]::Copy($Source, $stage)
        # Bundle files come from a read-only Nix store. The native copy must remain replaceable.
        [IO.FileInfo]::new($stage).IsReadOnly = $false
        if ((Get-FileHashValue $stage) -ne $Hash) { throw "Staged hash mismatch: $Destination" }
    } $CheckDestination -CreateOnly:$CreateOnly
    if ((Get-FileHashValue $Destination) -ne $Hash) { throw "Deployed hash mismatch: $Destination" }
}

function Read-JsonFile($Path) {
    Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
}

function Write-JsonFile($Path, $Value) {
    Write-ReplacedFile $Path {
        param($stage)
        [IO.File]::WriteAllText($stage, ($Value | ConvertTo-Json -Depth 20))
    }
}

function Get-ManagedDestination($Roots, $File, $StateDir) {
    if (!$Roots.ContainsKey($File.root)) { throw "Unknown root: $($File.root)" }
    $path = Resolve-ManagedPath $Roots[$File.root] $File.path
    if ($path -eq $StateDir -or $path.StartsWith($StateDir + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Managed destination overlaps deployment state: $path"
    }
    # Only the generated sign-in entry belongs in the Startup known folder.
    $startup = $Roots.startup
    $underStartup = $startup -and ($path -eq $startup -or
        $path.StartsWith($startup + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase))
    if (($underStartup -or $File.root -eq 'startup') -and
        ($File.root -ne 'startup' -or $File.path -ne 'system-nix-desktop.cmd')) {
        throw "Unsupported startup destination: $path"
    }
    if ($File.root -eq 'programs' -and $File.path -ne 'Toggle Gaming Mode.lnk') {
        throw "Unsupported Start menu destination: $path"
    }
    $path
}

function Read-Bundle($Bundle, $Roots, $StateDir) {
    $manifest = Read-JsonFile (Join-Path $Bundle 'manifest.json')
    if ($manifest.schemaVersion -isnot [int] -and $manifest.schemaVersion -isnot [long]) {
        throw 'Invalid manifest schema version.'
    }
    if ($manifest.schemaVersion -ne 1 -or $manifest.retainGenerations -notin (1..25) -or
        $manifest.identity -notmatch '^[a-f0-9]{64}$' -or !$manifest.profile -or
        $manifest.files -isnot [array] -or $manifest.packages -isnot [pscustomobject]) {
        throw 'Invalid manifest header.'
    }
    $destinations = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $payloads = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($file in $manifest.files) {
        if ($file.payload -notmatch '^files/[a-z0-9][a-z0-9._-]*$' -or $file.sha256 -notmatch '^[a-f0-9]{64}$' -or
            $file.activation -notin @($null, 'glazewm', 'yasb')) {
            throw "Invalid managed file: $($file.name)"
        }
        $path = Get-ManagedDestination $Roots $file $StateDir
        if (!$destinations.Add($path) -or !$payloads.Add($file.payload)) { throw "Duplicate file: $path" }
        $source = Resolve-ManagedPath $Bundle $file.payload
        if ((Get-FileHashValue $source) -ne $file.sha256) { throw "Invalid bundle payload: $($file.payload)" }
    }
    foreach ($path in $destinations) {
        $parent = [IO.Path]::GetDirectoryName($path)
        while ($parent) {
            if ($destinations.Contains($parent)) { throw "Managed file is also a destination directory: $parent" }
            $parent = [IO.Path]::GetDirectoryName($parent)
        }
    }
    foreach ($entry in $manifest.packages.PSObject.Properties) {
        $package = $entry.Value
        if ($package.id -notmatch '^[a-z0-9][a-z0-9._+-]*$' -or $package.source -notmatch '^[a-z0-9][a-z0-9._-]*$' -or
            ($null -ne $package.version -and $package.version -notmatch '^[a-z0-9][a-z0-9._+~-]*$') -or
            $package.scope -notin @($null, 'user', 'machine') -or $package.manual -isnot [bool]) {
            throw "Invalid package: $($entry.Name)"
        }
        $options = $package.PSObject.Properties['setupInstallerOptions']
        if ($options -and ($options.Value -isnot [array] -or
            @($options.Value | Where-Object { $_ -notmatch '^[a-z][a-z0-9_]*=[a-z0-9._-]+$' }).Count)) {
            throw "Invalid setup installer options: $($entry.Name)"
        }
    }
    $manifest
}

function Invoke-WinGet([string[]]$Arguments, [switch]$ShowOutput) {
    $winget = Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue
    if (!$winget) { return @{ code = $null; output = @() } }
    $output = @(& $winget.Source @Arguments | ForEach-Object {
        if ($ShowOutput) { Write-Host $_ } else { $_ }
    })
    @{ code = $LASTEXITCODE; output = $output }
}

function Get-PackageStatus($Package) {
    $result = Invoke-WinGet @('list', '--id', $Package.id, '--exact', '--source', $Package.source, '--disable-interactivity')
    $available = $null -ne $result.code
    $version = $null
    if ($available -and $result.code -eq 0) {
        $idPattern = [regex]::Escape($Package.id)
        foreach ($line in $result.output) {
            if ("$line" -match "\s$idPattern\s+(\S+)") { $version = $Matches[1]; break }
        }
    }
    $status = if ($version) {
        if ($Package.version -and $version -ne $Package.version) { 'version-mismatch' } else { 'installed' }
    } elseif (!$available) { 'winget-unavailable' }
    elseif ($result.code -eq [int]0x8A150014) { 'missing' }
    else { 'detection-failed' }
    [pscustomobject]@{ package = $Package; status = $status; installedVersion = $version; code = $result.code }
}

function Get-PackagePlan($Packages) {
    foreach ($entry in $Packages.PSObject.Properties) { Get-PackageStatus $entry.Value }
}

function Invoke-PackageInstall($Entry) {
    $pkg = $Entry.package
    $arguments = @('install', '--id', $pkg.id, '--exact', '--source', $pkg.source,
        '--no-upgrade', '--silent', '--disable-interactivity', '--accept-package-agreements', '--accept-source-agreements')
    if ($pkg.version) { $arguments += @('--version', $pkg.version) }
    $arguments += @('--scope', 'user')
    $result = Invoke-WinGet $arguments
    $Entry.code = $result.code
    $Entry.status = if ($null -ne $result.code -and $result.code -eq 0) { 'installed-now' } else { 'install-failed' }
    if ($result.code -eq [int]0x8A150010) {
        Write-Warning "$($pkg.id): WinGet found no applicable user-scope installer (0x8A150010)."
    }
}

function Invoke-Reload($Actions) {
    foreach ($action in ($Actions | Where-Object { $_ } | Sort-Object -Unique)) {
        switch ($action) {
            glazewm { $process = 'glazewm'; $command = 'glazewm.exe'; $arguments = @('command', 'wm-reload-config') }
            yasb { $process = 'yasb'; $command = 'yasbc.exe'; $arguments = @('reload') }
            default { throw "Unknown activation action: $action" }
        }
        if (Get-DesktopProcess $process) { Invoke-DesktopCommand $command $arguments }
    }
}
