function Start-Portal2VRRoute {
    param($Game, [string]$Root, [ValidateSet('A','B')][string]$Slot)

    $groups = @($Game.BaseGameProofFiles)
    if ($Slot -eq 'A') { $groups += @($Game.ModAProbeFile) + @($Game.ModARequiredFileGroups) }
    else { $groups += @($Game.ModBProbeFile) + @($Game.ModBRequiredFileGroups) }
    foreach ($group in $groups) {
        if (-not @($group -split '\|' | Where-Object { Test-Path -LiteralPath (Join-Path $Root $_) -PathType Leaf }).Count) {
            throw "The selected Portal 2 route is missing $group."
        }
    }

    $launcher = Join-Path $Root $Game.ModAProbeFile
    $launcherDir = Split-Path -Parent $launcher
    if ($Slot -eq 'A') {
        Start-GameProcess -FilePath $launcher -WorkingDirectory $launcherDir -Game $Game
        return
    }

    # The Enriched launcher owns its game overlay and its original-file restore.
    $statePath = Join-Path $launcherDir 'tools\.launcher-state.json'
    if ([IO.File]::Exists($statePath)) {
        $state = Get-Content -LiteralPath $statePath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($state.managed_files -and @($state.managed_files.PSObject.Properties).Count) {
            throw 'Enriched files are active. Open Enriched, select Portal 2 and click Restore original files. Then start Roomscale again.'
        }
    }
    $openVr = Join-Path $Root 'bin\openvr_api.dll'
    if (-not [IO.File]::Exists($openVr)) { [IO.File]::Move($openVr + '-', $openVr) }
    Start-GameProcess -FilePath 'steam://rungameid/620' -WorkingDirectory $Root -Game $Game
}
