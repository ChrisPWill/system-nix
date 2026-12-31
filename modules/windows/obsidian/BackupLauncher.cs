using System;
using System.Diagnostics;
using System.IO;

internal static class BackupLauncher
{
    private static int Main(string[] args)
    {
        if (args.Length != 1) return 2;
        switch (args[0])
        {
            case "Personal":
            case "Writing":
            case "Journal":
            case "Career":
            case "Family":
                break;
            default:
                return 2;
        }

        string folder = AppDomain.CurrentDomain.BaseDirectory;
        var start = new ProcessStartInfo
        {
            FileName = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"),
            WorkingDirectory = folder,
            Arguments = "-NoLogo -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy RemoteSigned -File \"" +
                       Path.Combine(folder, "Backup.ps1") + "\" -VaultName " + args[0],
            UseShellExecute = false,
            CreateNoWindow = true
        };
        try
        {
            using (var process = Process.Start(start))
            {
                process.WaitForExit();
                return process.ExitCode;
            }
        }
        catch (Exception error)
        {
            File.AppendAllText(Path.Combine(folder, "BackupLauncher.log"),
                DateTimeOffset.Now.ToString("o") + " " + args[0] + " " + error.Message + Environment.NewLine);
            return 1;
        }
    }
}
