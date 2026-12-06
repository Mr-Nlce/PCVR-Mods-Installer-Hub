. (Join-Path $PSScriptRoot '..\Modules\OwnedModFiles.ps1')
. (Join-Path $PSScriptRoot '..\Modules\PublisherZipTransaction.ps1')
. (Join-Path $PSScriptRoot '..\Modules\PublisherGameHandoff.ps1')

function Get-DD2VRProfileRelativePath([string]$Mod) {
    "_vrmods\dd2\$Mod"
}

function Get-DD2VRRuntimeFiles([string]$Mod) {
    if ($Mod -eq 'dd2vr') { @('dinput8.dll','dxgi.dll','DD2VR\openxr_loader.dll') }
    else { @('dinput8.dll','openxr_loader.dll') }
}

function Test-DD2VRProfile([string]$Folder, [string]$Mod) {
    $files = Get-DD2VRRuntimeFiles $Mod
    -not @($files | Where-Object { -not (Test-PublisherVrPe (Join-OwnedRelativePath $Folder $_)) }).Count
}

function Test-DD2VRProxy([string]$Path) {
    if (-not (Test-PublisherVrPe $Path)) { return $false }
    if ([IO.FileInfo]::new($Path).Length -gt 16MB) { return $false }
    $bytes = [IO.File]::ReadAllBytes($Path)
    foreach ($encoding in [Text.Encoding]::ASCII,[Text.Encoding]::Unicode) {
        $text = $encoding.GetString($bytes)
        if ($text.Contains('dd2vr_config.txt') -and $text.Contains('dd2vr.log')) { return $true }
    }
    return $false
}

function New-DD2VRProfileStage([string]$Payload, [string]$Work, [string]$Mod) {
    $stage = Join-Path $Work 'profile'
    $store = Join-Path $stage (Get-DD2VRProfileRelativePath $Mod)
    [void][IO.Directory]::CreateDirectory($store)
    Get-ChildItem -LiteralPath $Payload -Force | Copy-Item -Destination $store -Recurse -Force
    $stage
}

function Set-DD2VRActiveProfile {
    param([string]$Game, [ValidateSet('dd2vr','reframework','flat')][string]$Mod)
    if (Get-Process -Name DD2 -ErrorAction SilentlyContinue) { throw 'Close Dragon''s Dogma 2 before changing the VR mode.' }
    if (-not [IO.File]::Exists((Join-OwnedRelativePath $Game 'DD2.exe'))) { throw 'Locate the Dragon''s Dogma 2 game folder first.' }
    $store = Join-OwnedRelativePath $Game (Get-DD2VRProfileRelativePath $Mod)
    $flatMode = $Mod -eq 'flat'
    $stored = -not $flatMode -and (Test-DD2VRProfile $store $Mod)
    $dxgi = Join-OwnedRelativePath $Game 'dxgi.dll'
    $dd2Proxy = Test-DD2VRProxy $dxgi
    $dd2Parked = Test-DD2VRProxy ($dxgi + '.pcvrhub_off')
    $available = switch ($Mod) {
        'dd2vr' { ($dd2Proxy -or $dd2Parked) -and (Test-PublisherVrPe (Join-OwnedRelativePath $Game 'DD2VR\openxr_loader.dll')) }
        'reframework' {
            (Test-PublisherVrPe (Join-OwnedRelativePath $Game 'openxr_loader.dll')) -or
            (Test-PublisherVrPe (Join-OwnedRelativePath $Game 'openxr_loader.dll.pcvrhub_off')) -or
            (Test-PublisherVrPe (Join-OwnedRelativePath $Game 'openvr_api.dll')) -or
            (Test-PublisherVrPe (Join-OwnedRelativePath $Game 'openvr_api.dll.pcvrhub_off'))
        }
        'flat' { $true }
    }
    if (-not $stored -and (-not $available -or (-not $flatMode -and
        -not (Test-PublisherVrPe (Join-OwnedRelativePath $Game 'dinput8.dll'))))) {
        throw 'The selected VR profile is incomplete. Use its installer to repair it.'
    }
    if ($Mod -eq 'dd2vr' -and [IO.File]::Exists($dxgi) -and -not $dd2Proxy) {
        throw 'A different dxgi.dll is active. Move the other injector out of this game folder before starting DD2VR.'
    }

    $work = Join-Path ([IO.Path]::GetTempPath()) ('pcvr-dd2-switch-' + [guid]::NewGuid().ToString('N'))
    $stage = Join-Path $work 'stage'
    [void][IO.Directory]::CreateDirectory($stage)
    $snapshot = $null
    $rollbackFailed = $false
    try {
        $keep = @('DD2VR\dd2vr_config.txt')
        $hooks = @('dxgi.dll','openxr_loader.dll','openvr_api.dll')
        $paths = $hooks + @($hooks | ForEach-Object { $_ + '.pcvrhub_off' })
        foreach ($name in $paths) {
            $candidate = Join-OwnedRelativePath $Game $name
            if ([IO.File]::Exists($candidate) -and ([IO.File]::GetAttributes($candidate) -band [IO.FileAttributes]::ReparsePoint)) {
                throw "The VR switch cannot move a linked runtime file: $name."
            }
        }
        if ($stored) {
            Get-ChildItem -LiteralPath $store -Force |
                Where-Object { $_.Name -notlike '.pcvrhub*' } |
                Copy-Item -Destination $stage -Recurse -Force
        }
        $snapshot = Save-PCVRPublisherZipSnapshot -GameRoot $Game -Stage $stage -Identity dd2active -SnapshotRoot (Join-Path $work 'rollback') -KeepExistingRelativePaths $keep -ExtraPaths $paths
        if ([IO.File]::Exists((Join-OwnedRelativePath $Game '.pcvrhub_dd2active_ownership.csv'))) {
            [void](Uninstall-OwnedModPayload -GameRoot $Game -Identity dd2active)
        }
        # Loose pre-Hub installations remain available using the existing
        # Flat/VR suffix. Only the selected route loads its VR hooks.
        foreach ($name in $hooks) {
            $live = Join-OwnedRelativePath $Game $name
            $parked = $live + '.pcvrhub_off'
            $belongsToDD2VR = $name -eq 'dxgi.dll'
            if ($belongsToDD2VR -and -not ((Test-DD2VRProxy $live) -or (Test-DD2VRProxy $parked))) { continue }
            $enable = -not $stored -and -not $flatMode -and ($belongsToDD2VR -eq ($Mod -eq 'dd2vr'))
            if ($enable -and -not [IO.File]::Exists($live) -and [IO.File]::Exists($parked)) {
                [IO.File]::Move($parked,$live)
            } elseif (-not $enable -and [IO.File]::Exists($live)) {
                if ([IO.File]::Exists($parked)) { throw "A backup already exists for $name. Keep both files and resolve the conflict before switching." }
                [IO.File]::Move($live,$parked)
            }
        }
        if ($stored) {
            [void](Install-OwnedModPayload -GameRoot $Game -SourceRoot $stage -Identity dd2active -KeepExistingRelativePaths $keep)
        }
    } catch {
        if ($snapshot) {
            try { Restore-PCVRPublisherZipSnapshot -GameRoot $Game -Snapshot $snapshot }
            catch { $rollbackFailed = $true; throw "Could not restore the previous VR files. Recovery files are in $work." }
        }
        throw
    } finally {
        if (-not $rollbackFailed -and [IO.Directory]::Exists($work)) {
            Remove-Item -LiteralPath $work -Recurse -Force
        }
    }
}

function Start-DD2VRHubRoute([string]$Game, [ValidateSet('dd2vr','reframework')][string]$Mod) {
    $modeFile = Join-OwnedRelativePath $Game '_vrmods\dd2\mode.ini'
    $flat = [IO.File]::Exists($modeFile) -and [IO.File]::ReadAllText($modeFile) -match '(?im)^\s*Mode\s*=\s*Flat\s*$'
    Set-DD2VRActiveProfile -Game $Game -Mod $(if ($flat) { 'flat' } else { $Mod })
    $file = if ($Game -match '(?i)[\\/]steamapps[\\/]common[\\/]') {
        'steam://rungameid/2054970'
    } else {
        Join-OwnedRelativePath $Game 'DD2.exe'
    }
    Start-Process -FilePath $file -WorkingDirectory $Game -ErrorAction Stop
}
