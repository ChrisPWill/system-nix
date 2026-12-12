[CmdletBinding()]
param(
    [ValidateSet('Startup', 'Desktop', 'Gaming', 'Toggle', 'Launcher')]
    [string]$Mode = 'Startup'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'native-apps.ps1')

$settings = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'desktop.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$modePath = Join-Path $PSScriptRoot 'gaming.json'
$kanata = Join-Path $PSScriptRoot 'kanata.exe'
$components = @($settings.components)

function Get-ComponentProcess($Name) {
    if ($Name -eq 'kanata') {
        Get-DesktopProcess kanata | Where-Object Path -eq $kanata
    } else {
        Get-DesktopProcess $Name
    }
}

function Start-Component($Name) {
    if (Get-ComponentProcess $Name) { return }
    switch ($Name) {
        glazewm { Invoke-DesktopCommand 'glazewm.exe' @('start') }
        yasb { Invoke-DesktopCommand 'yasbc.exe' @('start') }
        kanata {
            if (![IO.File]::Exists($kanata)) { throw "Install the Kanata WinIOv2 GUI binary at $kanata." }
            try { Invoke-ConsolelessScript (Join-Path $PSScriptRoot 'kanata-start.ps1') }
            catch { throw "Kanata could not start. Check kanata_log.txt in $PSScriptRoot. $_" }
        }
    }
}

function Stop-Component($Name) {
    $running = @(Get-ComponentProcess $Name)
    if (!$running.Count) { return }
    switch ($Name) {
        glazewm { Invoke-DesktopCommand 'glazewm.exe' @('command', 'wm-exit') }
        yasb { Invoke-DesktopCommand 'yasbc.exe' @('stop') }
        kanata { Stop-Process -InputObject $running }
    }
    foreach ($process in $running) {
        if (!$process.WaitForExit(8000)) { throw "$Name did not stop. Exit it from the system tray and retry." }
    }
}

function Open-FlowLauncher {
    $base = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'FlowLauncher'
    $candidates = @(
        (Get-Command 'Flow.Launcher.exe' -CommandType Application -ErrorAction SilentlyContinue | ForEach-Object Source)
        (Join-Path $base 'Flow.Launcher.exe')
        (Get-ChildItem -LiteralPath $base -Filter 'app-*' -Directory -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | ForEach-Object { Join-Path $_.FullName 'Flow.Launcher.exe' })
    )
    foreach ($candidate in $candidates) {
        if ([IO.File]::Exists($candidate)) {
            Start-Process -FilePath $candidate
            return
        }
    }
    throw 'Flow Launcher is missing. Install it for this user or put Flow.Launcher.exe on PATH.'
}

$lock = $null
try {
    $lockPath = Join-Path $PSScriptRoot 'mode.lock'
    try { $lock = [IO.File]::Open($lockPath, 'OpenOrCreate', 'ReadWrite', 'None') }
    catch [IO.IOException] { throw "Cannot lock desktop mode at ${lockPath}: $_" }

    $gaming = [IO.File]::Exists($modePath)
    if ($Mode -eq 'Toggle') { $Mode = if ($gaming) { 'Desktop' } else { 'Gaming' } }
    if ($Mode -eq 'Launcher') {
        if (!$gaming -and $settings.flowLauncher) { Open-FlowLauncher }
        return
    }
    if ($Mode -eq 'Startup' -and $gaming) { return }
    if ($Mode -eq 'Gaming' -and !$settings.gaming) { throw 'Gaming mode is disabled in this configuration.' }

    if ($Mode -eq 'Gaming' -and !$gaming) {
        $running = @($components | Where-Object { Get-ComponentProcess $_ })
        $stage = Join-Path $PSScriptRoot ('gaming-' + [guid]::NewGuid().ToString('N') + '.tmp')
        try {
            [IO.File]::WriteAllText($stage, (ConvertTo-Json -InputObject $running -Compress))
            [IO.File]::Move($stage, $modePath)
        } finally {
            [IO.File]::Delete($stage)
        }
    }

    $errors = @()
    if ($Mode -eq 'Gaming') {
        foreach ($name in @('kanata', 'yasb', 'glazewm')) {
            if ($name -notin $components) { continue }
            try { Stop-Component $name } catch { $errors += $_.Exception.Message }
        }
    } else {
        $restore = if ($gaming) { Get-Content -LiteralPath $modePath -Raw -Encoding UTF8 | ConvertFrom-Json } else { $components }
        foreach ($name in $components) {
            if ($name -notin $restore) { continue }
            try { Start-Component $name } catch { $errors += $_.Exception.Message }
        }
        if ($gaming -and !$errors.Count) { [IO.File]::Delete($modePath) }
    }
    if ($errors.Count) { throw ($errors -join [Environment]::NewLine) }
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
} finally {
    if ($lock) { $lock.Dispose() }
}
