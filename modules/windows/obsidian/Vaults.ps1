function Get-VaultRepository($Owner, $Name) {
    if ($Owner -notmatch '^[a-zA-Z0-9][a-zA-Z0-9-]{0,38}$') { throw 'Invalid GitHub account.' }
    $suffix = switch ($Name) {
        Personal { 'vault' }
        Writing { 'writing' }
        Career { 'career' }
        Journal { 'journal' }
        default { throw 'This vault has no remote.' }
    }
    "$Owner/obsidian-$suffix"
}

function Assert-PrivateVault($Gh, $Repository) {
    $response = & $Gh api "repos/$Repository" 2>$null
    if ($LASTEXITCODE -ne 0) { throw 'GitHub unavailable. Check gh auth status and retry.' }
    $remote = $response | ConvertFrom-Json
    if ($remote.full_name -cne $Repository -or !$remote.private -or $remote.visibility -ne 'private') {
        throw 'Expected a private GitHub repository.'
    }
}
