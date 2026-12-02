. (Join-Path $PSScriptRoot '..\Modules\OwnedModFiles.ps1')

function Get-FNVProfiles([string]$GameRoot) { Join-Path $GameRoot '_vrmods\NewVegas' }

function Get-FNVActiveProfile([string]$GameRoot) {
    $mode = Join-Path (Get-FNVProfiles $GameRoot) 'active.txt'
    if ([IO.File]::Exists($mode)) { return [IO.File]::ReadAllText($mode).Trim() }
    if ([IO.File]::Exists((Join-Path $GameRoot '.pcvrhub_fnvvr_ownership.csv'))) { return 'Reborn' }
    return 'Flat'
}

function Get-FNVProfilePaths([string]$Profile) {
    if (-not [IO.Directory]::Exists($Profile)) { return }
    Get-ChildItem -LiteralPath $Profile -File -Recurse | ForEach-Object {
        $_.FullName.Substring($Profile.Length + 1)
    }
}

function Copy-FNVProfileFile([string]$Source,[string]$Destination) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Destination))
    [IO.File]::Copy($Source,$Destination,$true)
}

function Save-FNVRebornProfile([string]$GameRoot) {
    $receipt = Join-Path $GameRoot '.pcvrhub_fnvvr_ownership.csv'
    if (-not [IO.File]::Exists($receipt)) { return }
    $profiles = Get-FNVProfiles $GameRoot
    $reborn = Join-Path $profiles 'Reborn'
    $base = Join-Path $profiles 'Original'
    $rows = @(Import-Csv -LiteralPath $receipt)
    foreach ($row in $rows) {
        $path = Assert-PCVROwnedRelativePath $row.RelativePath
        $live = Join-OwnedRelativePath $GameRoot $path
        $original = Join-OwnedRelativePath (Join-Path $GameRoot '.pcvrhub_fnvvr_backup') $path
        if ([IO.File]::Exists($live)) { Copy-FNVProfileFile $live (Join-OwnedRelativePath $reborn $path) }
        if ([IO.File]::Exists($original)) { Copy-FNVProfileFile $original (Join-OwnedRelativePath $base $path) }
    }
    $settings = 'fnvvr\vr_options.ini'
    if ([IO.File]::Exists((Join-Path $GameRoot $settings))) {
        Copy-FNVProfileFile (Join-Path $GameRoot $settings) (Join-Path $reborn $settings)
    }
    $owned = @($rows | ForEach-Object RelativePath) + $settings
    foreach ($path in @(Get-FNVProfilePaths $reborn)) {
        if ($owned -notcontains $path) { [IO.File]::Delete((Join-OwnedRelativePath $reborn $path)) }
    }
}

function Restore-FNVProfileSwitch([string]$GameRoot,[string]$Pending) {
    $journal = Join-Path $Pending 'switch.json'
    if (-not [IO.File]::Exists($journal)) { return }
    $plan = [IO.File]::ReadAllText($journal) | ConvertFrom-Json
    foreach ($row in $plan.Files) {
        $live = Join-OwnedRelativePath $GameRoot $row.Path
        $previous = Join-OwnedRelativePath (Join-Path $Pending 'previous') $row.Path
        if ([IO.File]::Exists($previous)) {
            [IO.File]::Delete($live)
            [IO.File]::Move($previous,$live)
        } elseif (-not $row.Existed) {
            [IO.File]::Delete($live)
        }
    }
    [IO.File]::WriteAllText((Join-Path (Get-FNVProfiles $GameRoot) 'active.txt'),[string]$plan.Mode,[Text.Encoding]::ASCII)
    Remove-Item -LiteralPath $Pending -Recurse -Force
}

function Set-FNVActiveProfile {
    param([string]$GameRoot,[ValidateSet('Reborn','MCassador','Flat')][string]$Profile)
    $key = [IO.Path]::GetFullPath($GameRoot).TrimEnd([char[]]'\/').ToUpperInvariant()
    $sha = [Security.Cryptography.SHA256]::Create()
    try { $name = 'PCVR-FNV-' + [Convert]::ToBase64String($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($key))).Replace('/','-') }
    finally { $sha.Dispose() }
    $lock = [Threading.Mutex]::new($false,$name)
    $acquired = $false
    try {
        try { $acquired = $lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $acquired = $true }
        if (-not $acquired) { throw 'New Vegas is already changing profiles. Wait for it to finish.' }
        Set-FNVProfileFiles -GameRoot $GameRoot -Profile $Profile
    } finally {
        if ($acquired) { $lock.ReleaseMutex() }
        $lock.Dispose()
    }
}

function Set-FNVProfileFiles {
    param([string]$GameRoot,[ValidateSet('Reborn','MCassador','Flat')][string]$Profile)
    if (Get-Process -Name 'FalloutNV' -ErrorAction SilentlyContinue) { throw 'Close New Vegas before changing VR mods.' }
    $profiles = Get-FNVProfiles $GameRoot
    $pending = Join-Path $profiles '.switch'
    $completed = Join-Path $profiles '.done'
    if ([IO.Directory]::Exists($completed)) { [IO.Directory]::Delete($completed,$true) }
    Restore-FNVProfileSwitch -GameRoot $GameRoot -Pending $pending
    $current = Get-FNVActiveProfile $GameRoot
    if ($current -notin @('Reborn','MCassador','Flat')) { throw 'The current New Vegas VR profile is unknown.' }
    if ($current -eq 'Reborn' -and $Profile -eq 'Reborn') {
        $complete = $true
        foreach ($file in @('d3d9.dll','openvr_api.dll','dxvk.conf','fnvvr\actions.json')) {
            if (-not [IO.File]::Exists((Join-Path $GameRoot $file))) { $complete = $false; break }
        }
        if ($complete -and -not [IO.File]::Exists((Join-Path $GameRoot 'fnvvr\versao.txt'))) { return }
    }
    $incoming = Join-Path $profiles $Profile
    $outgoing = Join-Path $profiles $current
    $base = Join-Path $profiles 'Original'
    if ($current -eq 'Reborn' -and ($Profile -ne 'Reborn' -or -not [IO.Directory]::Exists($incoming))) { Save-FNVRebornProfile $GameRoot }
    $newPaths = @(Get-FNVProfilePaths $incoming)
    $oldPaths = @(Get-FNVProfilePaths $outgoing)
    if ($Profile -ne 'Flat' -and -not $newPaths.Count) { throw 'The selected VR mod has no files to activate. Repair it in the installer.' }
    if ($current -eq $Profile -and -not @($newPaths | Where-Object { -not [IO.File]::Exists((Join-OwnedRelativePath $GameRoot $_)) }).Count) {
        if ($Profile -eq 'Flat' -or
            (Get-FileHash -LiteralPath (Join-Path $GameRoot 'd3d9.dll')).Hash -eq (Get-FileHash -LiteralPath (Join-Path $incoming 'd3d9.dll')).Hash) { return }
    }

    # The existing originals and inactive profiles are required to keep all
    # three modes reversible. Switch only paths actually owned by the mods.
    [void][IO.Directory]::CreateDirectory($profiles)
    [void][IO.Directory]::CreateDirectory($pending)
    $paths = @($oldPaths + $newPaths | Select-Object -Unique)
    $plan = @{Mode=$current; Files=@(foreach ($path in $paths) {
        @{Path=$path; Existed=[IO.File]::Exists((Join-OwnedRelativePath $GameRoot $path))}
    })}
    [IO.File]::WriteAllText((Join-Path $pending 'switch.json'),($plan | ConvertTo-Json -Depth 4 -Compress))
    try {
        foreach ($path in $paths) {
            $live = Join-OwnedRelativePath $GameRoot $path
            $stock = Join-OwnedRelativePath $base $path
            $staging = Join-OwnedRelativePath (Join-Path $pending 'previous') $path
            if ([IO.File]::Exists($live)) {
                if ($oldPaths -contains $path) {
                    # Preserve configuration and bindings written by this mod.
                    if ($path -match '(?i)(\.ini|dxvk\.conf|(?:grip|hold)_adjust\.txt)$') {
                        Copy-FNVProfileFile $live (Join-OwnedRelativePath $outgoing $path)
                    }
                } elseif (-not [IO.File]::Exists($stock)) {
                    Copy-FNVProfileFile $live $stock
                }
                [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($staging))
                [IO.File]::Move($live,$staging)
            }
            $source = if ($newPaths -contains $path) { Join-OwnedRelativePath $incoming $path } else { $stock }
            if ([IO.File]::Exists($source)) {
                Copy-FNVProfileFile $source $live
            }
        }
        $mode = Join-Path $profiles 'active.txt'
        [IO.File]::WriteAllText($mode,$Profile,[Text.Encoding]::ASCII)
    } catch {
        Restore-FNVProfileSwitch -GameRoot $GameRoot -Pending $pending
        throw
    }
    [IO.Directory]::Move($pending,$completed)
    [IO.Directory]::Delete($completed,$true)
}
