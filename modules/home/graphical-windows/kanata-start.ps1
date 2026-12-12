$ErrorActionPreference = 'Stop'

Add-Type -TypeDefinition @"
using System.Runtime.InteropServices;

public static class KanataConsole {
    [DllImport("kernel32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool FreeConsole();
}
"@
# The GUI tries to attach to its parent's console even when the window is hidden.
if (![KanataConsole]::FreeConsole()) { throw 'Could not detach the Kanata launcher from its console.' }

$kanata = Join-Path $PSScriptRoot 'kanata.exe'
$config = Join-Path $PSScriptRoot 'kanata.kbd'
$arguments = '--cfg "' + $config + '"'
$process = Start-Process -FilePath $kanata -ArgumentList $arguments -WorkingDirectory $PSScriptRoot -PassThru
try {
    # Kanata waits two seconds for keys to be released before enabling the hook.
    if ($process.WaitForExit(3000)) { exit 1 }
} finally {
    $process.Dispose()
}
