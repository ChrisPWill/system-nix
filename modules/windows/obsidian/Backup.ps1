param(
    [ValidateSet('Personal','Writing','Career','Journal','Family')]
    [string]$VaultName = 'Personal'
)
$ErrorActionPreference = 'Stop'
$vault = Join-Path $env:USERPROFILE "Documents\$VaultName"
$git = (Get-Command git.exe -CommandType Application -TotalCount 1).Source
$localOnly = $VaultName -eq 'Family'
. (Join-Path $PSScriptRoot 'Vaults.ps1')
$logName = if ($VaultName -eq 'Personal') { 'backup.log' } else { "$VaultName.log" }
$log = Join-Path $PSScriptRoot $logName
$env:GIT_TERMINAL_PROMPT = '0'
$env:GCM_INTERACTIVE = 'never'
$env:GH_PROMPT_DISABLED = '1'

function Write-VaultLog($message) {
    if ((Test-Path $log) -and (Get-Item $log).Length -ge 262144) {
        Move-Item $log "$log.1" -Force
    }
    Add-Content -LiteralPath $log -Encoding UTF8 -Value "$(Get-Date -Format o) $message"
}

function Invoke-VaultGit([string[]]$arguments) {
    $result = & $git @arguments 2>$null
    if ($LASTEXITCODE -ne 0) { throw "Git $($arguments[0]) failed ($LASTEXITCODE)" }
    $result
}

$lock = [Threading.Mutex]::new($false, "Local\${VaultName}ObsidianBackup")
try { $held = $lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $held = $true }
if (!$held) { $lock.Dispose(); exit 0 }
$exitCode = 0
try {
    Set-Location -LiteralPath $vault
    if (Invoke-VaultGit @('ls-files','-u')) { throw 'Resolve merge conflicts before backing up.' }
    if (Get-ChildItem -Recurse -File -Filter '*.sync-conflict-*') { throw 'Resolve sync conflicts before backing up.' }
    if (($VaultName -eq 'Personal' -and !(Test-Path .stfolder -PathType Container)) -or !(Test-Path .obsidian -PathType Container) -or
        !(Test-Path .git -PathType Container) -or !(Test-Path .gitignore -PathType Leaf)) {
        throw 'Vault or required metadata missing'
    }
    if ((Invoke-VaultGit @('branch','--show-current')) -ne 'main') {
        throw 'Unexpected branch'
    }
    if (!$localOnly) {
        $owner = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'owner.txt'))
        $repo = Get-VaultRepository $owner $VaultName
        $url = "https://github.com/$repo.git"
        $destinations = @(Invoke-VaultGit @('remote','get-url','--push','--all','origin'))
        if ($destinations.Count -ne 1 -or $destinations[0] -cne $url) {
            throw 'Unexpected push destination'
        }
    }
    if ($VaultName -in 'Career','Journal' -or (Test-Path -LiteralPath 'Local Only')) {
        Invoke-VaultGit @('check-ignore','-q','--','Local Only/exclusion-test.md') | Out-Null
    }
    if (Invoke-VaultGit @('ls-files','--',':(icase)Local Only/**')) {
        throw 'Local Only content already tracked. Review locally.'
    }
    Invoke-VaultGit @('add','-A','--','.') | Out-Null
    if (Invoke-VaultGit @('ls-files','--',':(icase)Local Only/**')) {
        throw 'Local Only content staged. Review locally.'
    }
    & $git diff --cached --quiet --exit-code
    $change = $LASTEXITCODE
    if ($change -gt 1) { throw 'Cannot compare staged changes' }
    if ($change -eq 1) {
        $secret = '-----BEGIN [A-Z ]*PRIVATE KEY|gh[pousr]_[a-zA-Z0-9]{30,}|github_pat_|AKIA[A-Z0-9]{16}|sk-[a-zA-Z0-9_-]{20,}|(password|api[_-]?key|access[_-]?token|secret)[[:space:]]*[:=][[:space:]]*[^[:space:]]{6,}'
        & $git grep --cached -I -i -E -q -e $secret -- '*.md' '*.json' '*.txt' '*.yaml' '*.yml' '*.canvas' '*.cook' '*.base'
        if ($LASTEXITCODE -eq 0) { throw 'Potential credential in staged content. Review locally.' }
        if ($LASTEXITCODE -ne 1) { throw 'Credential check failed' }
        Invoke-VaultGit @('commit','-m',"Vault backup $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')") | Out-Null
        Write-VaultLog "Committed $(Invoke-VaultGit @('rev-parse','--short','HEAD'))"
    }
    if ($localOnly) {
        Write-VaultLog "Local history OK $(Invoke-VaultGit @('rev-parse','--short','HEAD'))"
    } else {
        $gh = (Get-Command gh.exe -CommandType Application -TotalCount 1).Source
        Assert-PrivateVault $gh $repo
        Invoke-VaultGit @('push','--porcelain','origin','HEAD:refs/heads/main') | Out-Null
        Write-VaultLog "Push OK $(Invoke-VaultGit @('rev-parse','--short','HEAD'))"
    }
} catch {
    Write-VaultLog "ERROR $($_.Exception.Message)"
    $exitCode = 1
} finally {
    $lock.ReleaseMutex()
    $lock.Dispose()
}
exit $exitCode
