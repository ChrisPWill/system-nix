function Find-DesktopCommand($Name) {
    $exe = Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue
    if ($exe) { return $exe.Source }
    if ($Name -eq 'glazewm.exe' -and $env:ProgramFiles) {
        $path = Join-Path $env:ProgramFiles 'glzr.io/GlazeWM/cli/glazewm.exe'
        if ([IO.File]::Exists($path)) { return $path }
    }
    throw "Cannot find $Name. Check the native installation and sign in again after changing PATH."
}

function Get-DesktopProcess($Name) {
    $session = (Get-Process -Id $PID).SessionId
    Get-Process -Name $Name -ErrorAction SilentlyContinue | Where-Object SessionId -eq $session
}

function Invoke-DesktopCommand($Name, [string[]]$Arguments) {
    $exe = Find-DesktopCommand $Name
    & $exe @Arguments | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "$Name failed ($LASTEXITCODE): $Arguments" }
}

function Invoke-ConsolelessScript($Path) {
    # Kanata's GUI attaches to its parent's console when one is available.
    $options = [Diagnostics.ProcessStartInfo]::new()
    $options.FileName = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell/v1.0/powershell.exe'
    $options.Arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $Path + '"'
    $options.WorkingDirectory = [IO.Path]::GetDirectoryName($Path)
    $options.UseShellExecute = $false
    $options.CreateNoWindow = $true
    $launcher = [Diagnostics.Process]::Start($options)
    try {
        if (!$launcher.WaitForExit(10000)) { throw "Timed out running $Path." }
        if ($launcher.ExitCode -ne 0) { throw "$Path exited with code $($launcher.ExitCode)." }
    } finally {
        $launcher.Dispose()
    }
}
