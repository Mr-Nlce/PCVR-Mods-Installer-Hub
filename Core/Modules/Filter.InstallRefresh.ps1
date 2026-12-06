# Fast, disk-only version sources used by the visible post-install refresh.
# Network sources are deliberately excluded: this function runs on WPF's UI
# thread and must finish before the activity presentation is restored.
function global:Get-PostInstallLocalTrackedVersion {
    param($Game,[string]$GameDir)
    if (-not $Game) { return $null }
    if ($Game.ThunderstoreAuthor -and $Game.ThunderstorePackage -and $GameDir) {
        foreach ($key in @("$($Game.ThunderstoreAuthor)-$($Game.ThunderstorePackage)","$($Game.ThunderstorePackage)")) {
            try {
                $path=Join-Path $GameDir "BepInEx\.ts_versions\$key"
                if (Test-Path -LiteralPath $path -PathType Leaf) {
                    $value=([IO.File]::ReadAllText($path)).Trim()
                    if (Test-IsTrackableInstalledVersion -Version $value) { return $value }
                }
            } catch {}
        }
    }
    if ($Game.TrackedVersion -and (Test-IsTrackableInstalledVersion -Version $Game.TrackedVersion)) {
        return ([string]$Game.TrackedVersion).Trim()
    }
    $fromLabel=Get-ModVersionFromString -ModString $Game.Mod
    if (Test-IsTrackableInstalledVersion -Version $fromLabel) { return $fromLabel }
    return $null
}

# Post-install auto-refresh: when an installer cmd.exe exits,
# we want the Hub to silently re-render the detail page so the
# user sees the new INSTALLED pill and green VR Ready button
# immediately, without manually clicking Check Installed.
#
# IMPORTANT: scope-respecting behaviour. Installation changes one catalog
# entry, so this route always verifies and repaints only that process-bound
# game. It never forces a full library scan the user did not request.
# Called from the DispatcherTimer poll above (see the install button click
# handler in the detail view), which detects when the launched wrapper really
# terminates. A status file is success evidence only and never an end signal.
function global:Test-PostInstallRefreshScanActive {
    if (-not $global:ScanInProgress) { return $false }
    $alive = $false
    # A scan waiting inside its pump (e.g. behind a dialog the user opened
    # mid-scan) is alive however old its heartbeat is.
    try { $alive = (([int]$global:HubScanPumpDepth -gt 0) -or ($script:scanHeartbeat -and ((Get-Date) - $script:scanHeartbeat).TotalSeconds -lt 60)) } catch {}
    if ($alive) { return $true }

    # Use the same stale-heartbeat recovery as the scan entry point. A dead
    # scan must not swallow an installer completion forever merely because its
    # old global lock survived.
    $global:ScanInProgress = $false
    $global:ScanQueued = $false
    try { Unlock-ScanUi } catch {}
    try { if (Get-Command Stop-ScanSpinner -ErrorAction SilentlyContinue) { Stop-ScanSpinner } } catch {}
    return $false
}

function global:Resolve-PostInstallRefreshState {
    param($PreviousState, $CandidateState, [bool]$ConfirmedInstallerSuccess)
    if (-not $ConfirmedInstallerSuccess -and $PreviousState -and $PreviousState.State -eq 'update') {
        return $PreviousState
    }
    return $CandidateState
}

function global:Resolve-PostInstallRefreshTarget {
    param([string]$GameId = '', [string]$Title = '')
    if (-not $GameId) { $GameId = '' + $global:PendingInstallGameId }
    if (-not $Title) { $Title = '' + $global:PendingInstallTitle }
    $game = $null
    $games=@($ownGames + $ownGamesGP + $externalGames)
    foreach ($candidate in $games) {
        $candidateId = if (Get-Command Get-HubGameStateId -ErrorAction SilentlyContinue) { '' + (Get-HubGameStateId -Game $candidate) } else { '' + $candidate.Id }
        if ($GameId -and $candidateId -eq $GameId) { $game = $candidate; break }
    }
    if (-not $game -and $Title) {
        foreach ($candidate in $games) {
            if ($candidate.Title -eq $Title) { $game=$candidate; break }
        }
    }
    return [pscustomobject]@{ Game=$game; GameId=$GameId; Title=$(if ($game) { [string]$game.Title } else { $Title }) }
}

# Disk and state probing is deliberately isolated from WPF. This function may
# run synchronously for tests/fallbacks or inside the private post-install
# runspace. It never touches a card, tile or other Dispatcher-owned object.
function global:Get-PostInstallDetectionSnapshot {
    param($Game,[string]$Title,$PreviousState=$null,[object[]]$RelatedGames=@(),[bool]$SharedInstallerSuccess=$false,[bool]$RecheckOnly=$false,[bool]$IgnorePreviousPath=$false)
    $result=[ordered]@{
        Action=$(if ($PreviousState) { 'Remove' } else { 'None' }); Title=$Title; Game=$Game; StateEntry=$null; RecordedPath=''
        ConfirmedInstallerSuccess=$false
    }
    if (-not $Game) { return [pscustomobject]$result }
    $confirmedInstallerSuccess=$SharedInstallerSuccess

    # Consume the process-bound transaction and perform all receipt migration
    # on this worker too. Those calls can touch several recovery files and were
    # the largest remaining source of UI-thread stalls.
    $okMk=Get-UpdateOkMarkerPath -Game $Game
    if (-not $RecheckOnly -and $okMk -and (Test-Path -LiteralPath $okMk -PathType Leaf)) {
        $status=$null
        try { $status=Get-Content -LiteralPath $okMk -Raw -ErrorAction Stop | ConvertFrom-Json } catch {}
        $confirmedSuccess=Test-PCVRFreshInstallerCompletion -Status $status
        if ($confirmedSuccess) { $confirmedInstallerSuccess=$true }
        $primaryWritten=[bool]($confirmedSuccess -and $status.versionWritten)
        $secondaryWritten=[bool]($confirmedSuccess -and $status.versionBWritten)
        $thirdWritten=[bool]($confirmedSuccess -and $status.versionCWritten)
        # This title keeps the pinned 9.2 game and the Current Steam game in
        # separate roots. A Depot completion must not replace Current receipts.
        $hunterDepotReceipt=[bool]($Game.DepotPinnedReceipt -and ([string]$status.route -eq 'Depot'))
        if ($confirmedSuccess -and $status.installedPath -and (Test-Path -LiteralPath ([string]$status.installedPath) -PathType Container)) {
            $pathKey=if ($hunterDepotReceipt) { 'installed_path_depot' } else { 'installed_path' }
            Write-PersistentGameStateValue -Game $Game -Name $pathKey -Value ([string]$status.installedPath)
        }
        $pendDir=$null
        if ($hunterDepotReceipt) { $pendDir=[string]$status.installedPath }
        else { try { $pendDir=Read-InstalledPath -Game $Game } catch {} }
        try { [void](Read-LaunchOverride -Game $Game) } catch {}
        if (-not $pendDir -and $PreviousState -and $PreviousState.GameDir) { $pendDir=[string]$PreviousState.GameDir }
        if ($confirmedSuccess -and ($primaryWritten -or $secondaryWritten -or $thirdWritten)) {
            # Use the same all-slot, route-aware import as a restarted scan.
            # It retains the receipt when any promised exact value is missing
            # or canonical persistence has not completed yet.
            [void](Import-PendingInstallerVersion -Game $Game -GameDir $pendDir)
        } elseif ($confirmedSuccess -and -not ($Game.NoVersionSeed -and $Game.TwoMods)) {
            Invalidate-SupersededInstalledVersion -Game $Game -GameDir $pendDir
        }
        if (-not ($confirmedSuccess -and ($primaryWritten -or $secondaryWritten -or $thirdWritten))) {
            Remove-Item -LiteralPath $okMk -Force -ErrorAction SilentlyContinue
        }
    }

    $recordedPath=Read-InstalledPath -Game $Game
    if ($RecheckOnly -and -not $IgnorePreviousPath -and -not $recordedPath -and $PreviousState.GameDir) { $recordedPath=[string]$PreviousState.GameDir }
    # A Wabbajack launcher is not an installer receipt. Reuse the base-game
    # folder proven by the preceding scan for this one game's repaint.
    if ($Game.ExternalVrStartApp -and -not $recordedPath -and $PreviousState -and $PreviousState.GameDir) {
        $recordedPath=[string]$PreviousState.GameDir
    }
    $modPresent=$true
    $postTwoProbe=$null
    if ($Game.TwoMods) {
        $previousOriginal=if($PreviousState -and $PreviousState.GameDir){[string]$PreviousState.GameDir}else{''}
        $postTwoProbe=Get-TwoModsPresence -Game $Game -FallbackRoot $recordedPath -BaseGamePath $previousOriginal
        $postDefs=@(Get-AlternativeModDefinitions -Game $Game)
        $postPresent=@($postDefs | Where-Object { [bool](Get-AlternativeModValue $postTwoProbe ("$($_.Mode)Present")) })
        $modPresent=if ($Game.TwoModsRequireBoth) { $postDefs.Count -gt 0 -and $postPresent.Count -eq $postDefs.Count } else { $postPresent.Count -gt 0 }
    } elseif ($recordedPath -and $Game.ModFile) {
        $modPresent=Test-RelativePathMarker -Root $recordedPath -Values @($Game.ModFile,$Game.ModFileAlt,$Game.ModFileAlt2)
        if (-not $modPresent -and $Game.DoorstopTargetModFile) {
            $modPresent=Test-DoorstopTargetModMarker -GameRoot $recordedPath -TargetMarker $Game.DoorstopTargetModFile -LoaderFile $Game.DoorstopLoaderFile
        }
        if (-not $modPresent -and $Game.VrInstallRoot) {
            $vr=if(Get-Command Resolve-VrInstallRoot -ErrorAction SilentlyContinue){Resolve-VrInstallRoot ([string]$Game.VrInstallRoot)}else{[string]$Game.VrInstallRoot}
            $modPresent=if($vr -and $vr -notmatch '^(?i:LOCALAPPDATA|APPDATA|PROGRAMDATA|USERPROFILE):'){Test-RelativePathMarker -Root $vr -Values @($Game.ModFile,$Game.ModFileAlt,$Game.ModFileAlt2)}else{$false}
            if ($modPresent) { $recordedPath=$vr }
        }
    }

    $postDualProbe=$null
    if ($Game.DualMode) {
        $postDualProbe=Get-DualModePresence -Game $Game
        if ($postDualProbe.AnyPresent) {
            $modPresent=$true
            $postDualRoot=Get-DualModePreferredRoot -Presence $postDualProbe
            if ($postDualRoot) { $recordedPath=$postDualRoot }
        }
    }
    # Max Payne 2's two publisher loaders share filenames. The inactive
    # betotron files are intentionally parked; its old generic evidence list
    # cannot veto a complete evilSheep slot after installation. The shared
    # two-mod probe above validates the active and parked files by receipt/hash.
    if ($modPresent -and $recordedPath -and -not $Game.ExternalVrStartApp -and -not $Game.MaxPayne2DualLaunch -and
        -not (Test-VrInstallEvidenceContract -Game $Game -Root $recordedPath)) { $modPresent=$false }
    if(-not $modPresent -and $recordedPath -and (Get-Command Test-LocatedVrRuntime -ErrorAction SilentlyContinue)){$modPresent=Test-LocatedVrRuntime -Game $Game -Root $recordedPath}
    $pzPendingUpdate=$null
    if (-not $modPresent -and $Game.Id -eq 'project-zomboid-vr' -and $recordedPath) {
        $evidencePath=if($script:scriptDir){Join-Path $script:scriptDir 'ProjectZomboidVR\PZEvidence.ps1'}else{Join-Path $PSScriptRoot '..\ProjectZomboidVR\PZEvidence.ps1'}
        . $evidencePath
        $pzPendingUpdate=Get-PZVRPendingWorkshopUpdate -GameRoot $recordedPath
        if ($pzPendingUpdate) { $modPresent=$true }
    }
    $baseGamePresent=$true
    # Get-DualModePresence already validated the base-game proof belonging to
    # the exact selected route. Reapplying the primary route's GameExe here
    # would reject a valid legacy standalone executable (Gen1Recomp) merely
    # because the successor uses a different filename (DramaticShapeVR.exe).
    if ($postDualProbe -and $postDualProbe.AnyPresent) { $baseGamePresent=$true }
    elseif ($recordedPath) { $baseGamePresent=Test-BaseGameInstallProof -Game $Game -Root $recordedPath }
    if ($Game.ExternalVrStartApp) {
        $modPresent=Test-ExternalVrReady -Game $Game -BaseInstalled ([bool]($recordedPath -and $baseGamePresent))
    }
    if (-not $baseGamePresent -and $Game.Id -eq 'grand-theft-auto-v-vr' -and $postTwoProbe.APresent -and $postTwoProbe.ARoot) {
        $recordedPath = $postTwoProbe.ARoot
        $baseGamePresent = $true
    }
    if ((-not $baseGamePresent -or -not $recordedPath) -and $Game.TrilexSlot -eq 'B' -and $postTwoProbe.BPresent -and $postTwoProbe.BRoot) {
        $recordedPath = $postTwoProbe.BRoot
        $baseGamePresent = $true
    }
    if ($Game.TwoModsSeparateBaseGame) {
        # A publisher launcher is in its own folder. It never proves that the
        # licensed retail executable still exists, including immediately
        # after a successful Hub installer transaction.
        $separateBase = Get-RememberedStagedBaseGameRoot -Game $Game
        if (-not $separateBase -and $PreviousState -and $PreviousState.GameDir -and
            (Test-BaseGameInstallProof -Game $Game -Root ([string]$PreviousState.GameDir))) {
            $separateBase=[string]$PreviousState.GameDir
            Write-PersistentGameStateValue -Game $Game -Name 'base_game_path' -Value $separateBase
        }
        $baseGamePresent = [bool]($baseGamePresent -or ($separateBase -and
            (Test-BaseGameInstallProof -Game $Game -Root ([string]$separateBase))))
    } elseif (-not $baseGamePresent -and ($Game.VrInstallRoot -or $Game.SeparateLauncherBaseGame -or $Game.RequiresRom)) {
        $rememberedBaseRoot=Get-RememberedStagedBaseGameRoot -Game $Game -RuntimeRoot $recordedPath
        $previousBaseRoot=if ($PreviousState -and $PreviousState.GameDir) { [string]$PreviousState.GameDir } else { '' }
        if ($rememberedBaseRoot) { $baseGamePresent=$true }
        elseif ($previousBaseRoot -and (Test-BaseGameInstallProof -Game $Game -Root $previousBaseRoot)) { $baseGamePresent=$true }
        # A successful runtime transaction proves its application files only.
        # Imported/licensed original data still requires its own file proof,
        # including legacy standalone entries without the newer split flag.
    }

    if ($recordedPath -and (Test-Path -LiteralPath $recordedPath -PathType Container) -and $baseGamePresent -and $modPresent) {
        # RazeXR's one portable engine can update seven independent launchers.
        # A related game receives the shared version only after its own data,
        # launcher and complete runtime evidence have passed above.
        if ($SharedInstallerSuccess -and $Game.GithubRepo -eq 'GameOrDie007/RazeXR-PCVR') {
            $sharedVersion=Read-VersionStampFile -Path (Get-GameStampPath -GameDir $recordedPath)
            if (Test-IsTrackableInstalledVersion -Version $sharedVersion) {
                Write-InstalledVersion -Game $Game -Version $sharedVersion -GameDir $recordedPath
            }
        }
        $stateEntry=@{ Tag='vrinstalled'; Accent=$(if ($Game.Accent) { $Game.Accent } else { '#666677' }); State='ready'; BtnText=$(if ($Game.ExternalVrStartApp) { 'Start in VR' } else { 'VR Ready' }); GameDir=$(if ($Game.TwoModsSeparateBaseGame) { $separateBase } else { $recordedPath }) }
        if ($Game.DualMode) {
            $dm=if ($postDualProbe) { $postDualProbe } else { Get-DualModePresence -Game $Game }
            $stateEntry.CurrentPresent=[bool]$dm.CurrentPresent; $stateEntry.DepotPresent=[bool]$dm.DepotPresent
            $stateEntry.LegacyPresent=[bool]$dm.LegacyPresent; $stateEntry.RouteSplit=[bool]$dm.MultiplePresent
            $stateEntry.CurrentDir=$dm.CurrentDir; $stateEntry.DepotDir=$dm.DepotDir; $stateEntry.LegacyDir=$dm.LegacyDir
            if ($dm.BothPresent) { $stateEntry.DualMode=$true }
        }
        if ($Game.TwoMods) {
            $pi=if ($postTwoProbe) { $postTwoProbe } else { Get-TwoModsPresence -Game $Game -FallbackRoot $recordedPath }
            $piDefs=@(Get-AlternativeModDefinitions -Game $Game)
            $piPresent=@($piDefs | Where-Object { [bool](Get-AlternativeModValue $pi ("$($_.Mode)Present")) })
            $stateEntry.TwoMods=if ($Game.TwoModsRequireBoth) { $piDefs.Count -gt 0 -and $piPresent.Count -eq $piDefs.Count } else { $piPresent.Count -gt 0 }
            Set-AlternativeModStateFields -State $stateEntry -Game $Game -Presence $pi
            $remainingTargets=@(Get-AlternativeModsNeedingManualUpdate -Game $Game -Presence $pi)
            if ($remainingTargets.Count -gt 0) {
                $uniqueSlots=@($remainingTargets | ForEach-Object { [string]$_.Slot } | Where-Object { $_ } | Sort-Object -Unique)
                $uniqueRoutes=@($remainingTargets | ForEach-Object { [string]$_.Route } | Where-Object { $_ } | Sort-Object -Unique)
                $stateEntry.Tag='vrupdate'; $stateEntry.State='update'; $stateEntry.UpdateTargetCount=$remainingTargets.Count
                $stateEntry.UpdateTargetSlot=if ($uniqueSlots.Count -eq 1) { [string]$uniqueSlots[0] } else { $null }
                $stateEntry.UpdateTargetRoute=if ($uniqueRoutes.Count -eq 1) { [string]$uniqueRoutes[0] } else { $null }
                $names=@($remainingTargets | ForEach-Object { $label=if ($_.Name) { [string]$_.Name } else { "Mod $($_.Slot)" }; if ($_.Route) { "$label ($($_.Route))" } else { $label } })
                $stateEntry.UpdateEvidence=(($names -join ', ') + ' is missing its required current-release proof file')
                $stateEntry.BtnText=Get-UpdateActionLabel -Game $Game -State $stateEntry -Fallback 'Update Mod'
            }
        }
        if ($pzPendingUpdate) {
            $stateEntry.Tag='vrupdate'; $stateEntry.State='update'
            $stateEntry.BtnText='Update Mod'
            $stateEntry.UpdateEvidence=[string]$pzPendingUpdate.Evidence
        }
        $sameSingleRoute=[bool](-not $Game.TwoMods -and -not $Game.DualMode -and $PreviousState.GameDir -and [string]$PreviousState.GameDir -ieq [string]$recordedPath)
        if (-not $RecheckOnly -or $sameSingleRoute) { $stateEntry=Resolve-PostInstallRefreshState -PreviousState $PreviousState -CandidateState $stateEntry -ConfirmedInstallerSuccess $confirmedInstallerSuccess }
        $preferredHunterDepot=[bool]($Game.DepotPinnedReceipt -and $postDualProbe -and
            $postDualProbe.DepotPresent -and -not $postDualProbe.CurrentPresent)
        if (-not $preferredHunterDepot) {
            $postVer=Read-InstalledVersion -Game $Game -GameDir $recordedPath
            if (-not $postVer -and -not $Game.NoVersionSeed -and (-not $RecheckOnly -or $confirmedInstallerSuccess)) {
                $postVer=Get-PostInstallLocalTrackedVersion -Game $Game -GameDir $recordedPath
                if ($postVer) { Write-InstalledVersion -Game $Game -Version $postVer -GameDir $recordedPath }
            }
        }
        $result.Action='Set'; $result.StateEntry=$stateEntry
    } elseif ($recordedPath -and (Test-Path -LiteralPath $recordedPath -PathType Container) -and $baseGamePresent) {
        $label=if ($Game.Bat) { 'Install' } elseif ($Game.Type -eq 'steam') { 'Open in Steam' } elseif ($Game.Type -eq 'itch') { 'Open on itch.io' } else { 'Get Installer' }
        $result.Action='Set'
        $result.StateEntry=@{ Tag='installed'; State='installed'; Border='#2a5c38'; BtnText=$label; BtnColor='#66dd88'; GameDir=$recordedPath }
    } elseif ($recordedPath -and (Test-Path -LiteralPath $recordedPath -PathType Container) -and -not $baseGamePresent) {
        $importAction=Get-OriginalGameImportAction -Game $Game -Roots @($recordedPath)
        if($importAction){$result.Action='Set';$result.StateEntry=New-OriginalGameImportState -Action $importAction}
        else{$result.Action='Remove'}
    }
    $result.RecordedPath='' + $recordedPath
    $result.ConfirmedInstallerSuccess=$confirmedInstallerSuccess
    if (($confirmedInstallerSuccess -and $Game.GithubRepo -eq 'GameOrDie007/RazeXR-PCVR' -or $Game.PostInstallRefreshIds -or $Game.Id -in @('call-of-duty-2003-vr','call-of-duty-united-offensive-vr')) -and @($RelatedGames).Count -gt 0) {
        $result.RelatedSnapshots=@(foreach ($related in $RelatedGames) {
            Get-PostInstallDetectionSnapshot -Game $related.Game -Title ([string]$related.Title) `
                -PreviousState $related.PreviousState -SharedInstallerSuccess $(if($Game.DarkProjectGame){$false}else{$confirmedInstallerSuccess}) -RecheckOnly $RecheckOnly -IgnorePreviousPath $IgnorePreviousPath
        })
    }
    return [pscustomobject]$result
}

function global:Apply-PostInstallDetectionSnapshot {
    param($Snapshot)
    if (-not $Snapshot) { return }
    $changed=$false
    $changedTitles=[Collections.Generic.List[string]]::new()
    foreach ($entry in @($Snapshot) + @($Snapshot.RelatedSnapshots)) {
        if (-not $entry) { continue }
        $title=[string]$entry.Title
        if ($entry.Action -in @('Set','Remove')) { $changedTitles.Add($title) }
        if ($entry.Action -eq 'Set') { $global:gameStateMap[$title]=$entry.StateEntry; $changed=$true }
        elseif ($entry.Action -eq 'Remove' -and $global:gameStateMap.ContainsKey($title)) { $global:gameStateMap.Remove($title) | Out-Null; $changed=$true }
    }
    if ($changed) {
        try { Rebuild-Lookups -Titles @($changedTitles) } catch {}
        try { if (Get-Command Refresh-DiscoverStatuses -ErrorAction SilentlyContinue) { Refresh-DiscoverStatuses -Titles @($changedTitles) } } catch {}
    }
    try {
        if ($global:window -and $global:window.Dispatcher) {
            $global:window.Dispatcher.Invoke([System.Windows.Threading.DispatcherPriority]::Render,[action]{})
        }
    } catch {}
    try {
        if ($global:currentDetailGame -and $global:currentDetailGame.Title -in $changedTitles -and $global:discoverDetail.Visibility -eq [System.Windows.Visibility]::Visible) { Show-DiscoverDetail -Game $global:currentDetailGame }
    } catch {}
    if ($Snapshot.ConfirmedInstallerSuccess -and ($Snapshot.Game.DoomVrLaunchers -or $Snapshot.Game.PostInstallRefreshIds) -and $global:window -and $global:window.Dispatcher) {
        Start-InstalledGamesScan -AfterInstaller
    }
}

function global:Invoke-PostInstallRefresh {
    param([string]$GameId = '', [string]$Title = '')
    $target=Resolve-PostInstallRefreshTarget -GameId $GameId -Title $Title
    if (Test-PostInstallRefreshScanActive) {
        $global:PostInstallRefreshPending=$true
        if ($target.GameId) { $global:PendingInstallGameId=$target.GameId }
        if ($target.Title) { $global:PendingInstallTitle=$target.Title }
        return
    }
    if (-not $target.Game) { return }
    $previousState=$null
    try { $previousState=$global:gameStateMap[$target.Title] } catch {}
    $related=Get-RelatedRazePostInstallGames -Game $target.Game
    $snapshot=Get-PostInstallDetectionSnapshot -Game $target.Game -Title $target.Title -PreviousState $previousState -RelatedGames $related
    Apply-PostInstallDetectionSnapshot -Snapshot $snapshot
}

function global:Get-RelatedRazePostInstallGames {
    param($Game)
    if ($Game.PostInstallRefreshIds) {
        return @(foreach($candidate in @($ownGames+$ownGamesGP)){
            if($candidate.Id -eq $Game.Id -or $candidate.Id -notin @($Game.PostInstallRefreshIds)){continue}
            $prior=$null;try{$prior=$global:gameStateMap[$candidate.Title]}catch{}
            [pscustomobject]@{Game=$candidate;Title=[string]$candidate.Title;PreviousState=$prior}
        })
    }
    # Original CoD and UO can intentionally share one retail runtime. Reuse
    # the existing related-snapshot contract; independent roots never join it.
    if ($Game.Id -in @('call-of-duty-2003-vr','call-of-duty-united-offensive-vr')) {
        $root=$null
        try{$root=$global:gameStateMap[$Game.Title].GameDir}catch{}
        if(-not $root){try{$root=Read-InstalledPath -Game $Game}catch{}}
        if(-not $root){return @()}
        $normalized=[IO.Path]::GetFullPath([string]$root).TrimEnd([char[]]'\/')
        return @(foreach($candidate in @($ownGames+$ownGamesGP)){
            if($candidate.Id -notin @('call-of-duty-2003-vr','call-of-duty-united-offensive-vr') -or $candidate.Id -eq $Game.Id){continue}
            $prior=$null;$other=$null
            try{$prior=$global:gameStateMap[$candidate.Title];$other=$prior.GameDir}catch{}
            if(-not $other){try{$other=Read-InstalledPath -Game $candidate}catch{}}
            if($other -and [IO.Path]::GetFullPath([string]$other).TrimEnd([char[]]'\/').Equals($normalized,[StringComparison]::OrdinalIgnoreCase)){
                [pscustomobject]@{Game=$candidate;Title=[string]$candidate.Title;PreviousState=$prior}
            }
        })
    }
    if (-not $Game -or $Game.GithubRepo -ne 'GameOrDie007/RazeXR-PCVR') { return @() }
    return @(foreach ($candidate in @($ownGames + $ownGamesGP)) {
        if ($candidate.GithubRepo -ne 'GameOrDie007/RazeXR-PCVR' -or $candidate.Id -eq $Game.Id) { continue }
        $prior=$null
        try { $prior=$global:gameStateMap[[string]$candidate.Title] } catch {}
        [pscustomobject]@{ Game=$candidate; Title=[string]$candidate.Title; PreviousState=$prior }
    })
}

# Timer callbacks used to swallow every post-install refresh exception. That
# produced the worst possible symptom: the installer window closed, the tile
# stayed on Update, and no log explained why. Every install surface now calls
# this one guarded entry point, which keeps the Hub alive while making the
# failure visible and durable.
function global:Start-PostInstallScanActivity {
    # Preserve the exact completed-scan presentation. The focused refresh must
    # temporarily use the same visible working state as a manual full scan, but
    # must not replace its already-audited totals after the one-game check.
    $state = [pscustomobject]@{
        Count=$null; CountVisibility=$null
        Text=$null; TextVisibility=$null; TextValue=$null; TextForeground=$null; TextFontSize=$null
        Mag=$null; MagVisibility=$null
        Shimmer=$null; ShimmerVisibility=$null
        OwnsSpinner=$false
    }
    try {
        if (-not $global:window) { return $state }
        $state.Count = $global:window.FindName('CheckInstalledCount')
        $state.Text = $global:window.FindName('CheckInstalledText')
        $state.Mag = $global:window.FindName('CheckInstalledMagRight')
        $state.Shimmer = $global:window.FindName('CheckInstalledShimmer')

        if ($state.Count) {
            $state.CountVisibility = $state.Count.Visibility
            $state.Count.Visibility = [System.Windows.Visibility]::Collapsed
        }
        if ($state.Text) {
            $state.TextVisibility = $state.Text.Visibility
            $state.TextValue = [string]$state.Text.Text
            $state.TextForeground = $state.Text.Foreground
            $state.TextFontSize = [double]$state.Text.FontSize
            $state.Text.Visibility = [System.Windows.Visibility]::Visible
            $state.Text.Text = 'Scanning...'
            $state.Text.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#ffcc44')
            $state.Text.FontSize = 14
        }
        if ($state.Mag) {
            $state.MagVisibility = $state.Mag.Visibility
            $state.Mag.Visibility = [System.Windows.Visibility]::Visible
        }
        if ($state.Shimmer) {
            $state.ShimmerVisibility = $state.Shimmer.Visibility
            $state.Shimmer.Visibility = [System.Windows.Visibility]::Collapsed
        }

        $spinnerWasActive = [bool]$global:ScanSpinnerActive
        if (Get-Command Start-ScanSpinner -ErrorAction SilentlyContinue) { Start-ScanSpinner }
        $state.OwnsSpinner = [bool](-not $spinnerWasActive -and $global:ScanSpinnerActive)

        # This is the part the former implementation missed. Starting a visual
        # and immediately doing synchronous detection in the same timer tick
        # does not guarantee that WPF has presented it. The manual scan drains
        # the render queue before detection; use that exact barrier here too.
        try { $global:window.UpdateLayout() } catch {}
        if ($global:window.Dispatcher) {
            $flushFrame = New-Object System.Windows.Threading.DispatcherFrame
            $stopFlush = { $flushFrame.Continue = $false }.GetNewClosure()
            [void]$global:window.Dispatcher.BeginInvoke(
                [System.Windows.Threading.DispatcherPriority]::Background,
                [action]$stopFlush)
            [System.Windows.Threading.Dispatcher]::PushFrame($flushFrame)
        }
    } catch {}
    return $state
}

function global:Stop-PostInstallScanActivity {
    param($State)
    if (-not $State) { return }
    if ($State.OwnsSpinner) {
        try { if (Get-Command Stop-ScanSpinner -ErrorAction SilentlyContinue) { Stop-ScanSpinner } } catch {}
    }
    try { if ($State.Count) { $State.Count.Visibility = $State.CountVisibility } } catch {}
    try {
        if ($State.Text) {
            $State.Text.Visibility = $State.TextVisibility
            $State.Text.Text = $State.TextValue
            $State.Text.Foreground = $State.TextForeground
            $State.Text.FontSize = $State.TextFontSize
        }
    } catch {}
    try { if ($State.Mag) { $State.Mag.Visibility = $State.MagVisibility } } catch {}
    try { if ($State.Shimmer) { $State.Shimmer.Visibility = $State.ShimmerVisibility } } catch {}
}

function global:Complete-PostInstallRefreshSafely {
    param(
        [string]$GameId = '',
        [string]$Title = '',
        $ActivityState = $null,
        [bool]$PreviousPostInstallRefresh = $false
    )
    try {
        Invoke-PostInstallRefresh -GameId $GameId -Title $Title
    } catch {
        if (Get-Command Write-HubActionFailure -ErrorAction SilentlyContinue) {
            Write-HubActionFailure -Action 'Refresh installed mod status' -ErrorRecord $_
        } else {
            try { Write-Host ("[HubError] Refresh installed mod status: " + $_.Exception.Message) -ForegroundColor Red } catch {}
        }
    } finally {
        if ($ActivityState) { Stop-PostInstallScanActivity -State $ActivityState }
        $global:PostInstallRefreshInProgress = $PreviousPostInstallRefresh
    }
}

# Start the complete disk/state probe in a private runspace. Only the compact
# snapshot crosses back to WPF, where state assignment and repaint remain
# serialized on the Dispatcher thread.
function global:Start-PostInstallDetectionAsync {
    param(
        [string]$GameId = '',
        [string]$Title = '',
        $ActivityState = $null,
        [bool]$PreviousPostInstallRefresh = $false,
        [scriptblock]$DetectionScript = $null,
        [int]$PollMilliseconds = 40,
        [bool]$RecheckOnly=$false,[bool]$IgnorePreviousPath=$false,
        [string]$IndicatorToken="",$IndicatorTarget=$null,[scriptblock]$OnCompleted=$null
    )
    if (-not $global:window -or -not $global:window.Dispatcher) { return $false }
    if (Test-PostInstallRefreshScanActive) { return $false }
    $target=Resolve-PostInstallRefreshTarget -GameId $GameId -Title $Title
    if (-not $target.Game) { return $false }
    $previousState=$null
    try { $previousState=$global:gameStateMap[$target.Title] } catch {}
    $runspace=$null; $powerShell=$null
    try {
        $iss=[Management.Automation.Runspaces.InitialSessionState]::CreateDefault()
        $workerCommand='Get-PostInstallDetectionSnapshot'
        if ($DetectionScript) {
            $workerCommand='__PCVRPostInstallDetectionFixture'
            $iss.Commands.Add((New-Object Management.Automation.Runspaces.SessionStateFunctionEntry($workerCommand,$DetectionScript.ToString())))
        } else {
            # Copy function *definitions*, never live ScriptBlock objects. A
            # live block remains bound to the WPF runspace; invoking and later
            # disposing it from another runspace can corrupt the Hub session.
            $allowedLeaves=@('HubState.ps1','VRModHub.ps1','InstalledState.ps1','Helpers.ps1','SomaLauncherProof.ps1','FfxivPluginProof.ps1','TeardownProof.ps1','Filter.ps1','Filter.Banners.ps1','Filter.ScanSources.ps1','Filter.InstallRefresh.ps1')
            $explicitNames=@(
                'Get-PostInstallDetectionSnapshot','Resolve-PostInstallRefreshState','Get-PostInstallLocalTrackedVersion',
                'Test-IsTrackableInstalledVersion','Test-PCVRFreshInstallerCompletion','Test-PCVRLibertyRuntime','Get-InstalledVersionPath','Get-InstalledPathFile','Read-InstalledPath',
                'Get-LaunchOverrideFile','Read-LaunchOverride','Get-GameStampPath','Read-VersionStampFile',
                'Import-PendingInstallerVersion','Read-InstalledVersionProof','Read-InstalledVersion','Write-InstalledVersion',
                'Get-InstalledVersionPathB','Read-InstalledVersionB','Write-InstalledVersionB','Invalidate-SupersededInstalledVersion',
                'Get-UpdateOkMarkerPath','Test-RelativePathMarker','Test-BaseGameInstallProof','Test-VrInstallEvidenceContract','Test-PCVRPublisherBinary','Get-PCVRVrgRuntimePak','Get-PainkillerOverdoseVrExecutable','Get-LocatedExternalVrContract','Test-LocatedVrRuntime',
                'Join-HubPathLexical','Test-HubWindowsStylePathLexical'
            )
            $added=@{}
            foreach ($command in @(Get-Command -CommandType Function)) {
                $sourceLeaf=''
                # Dynamic/host functions have no ScriptBlock.File. Calling
                # Split-Path with that empty value creates a terminating error
                # for every such function under the Hub's Stop preference.
                # A transcript records even caught errors, so one refresh used
                # to spend minutes writing thousands of errors before the
                # actual detection worker could start.
                $sourceFile=''
                try { $sourceFile='' + $command.ScriptBlock.File } catch {}
                if ($sourceFile) {
                    try { $sourceLeaf=[IO.Path]::GetFileName($sourceFile) } catch {}
                }
                if (($allowedLeaves -notcontains $sourceLeaf) -and ($explicitNames -notcontains $command.Name)) { continue }
                if ($added.ContainsKey($command.Name)) { continue }
                $definition=''+$command.Definition
                if (-not $definition) { continue }
                $iss.Commands.Add((New-Object Management.Automation.Runspaces.SessionStateFunctionEntry($command.Name,$definition)))
                $added[$command.Name]=$true
            }
            if (-not $added.ContainsKey('Get-PostInstallDetectionSnapshot')) { throw 'Post-install detection function was not copied into the worker.' }
            foreach ($variable in @(
                @{Name='scriptDir';Value=$script:scriptDir},
                @{Name='HubStateRootOverride';Value=$global:HubStateRootOverride},
                @{Name='HubPortableStateRootOverride';Value=$global:HubPortableStateRootOverride},
                @{Name='HubLegacyPortableStateRootOverride';Value=$global:HubLegacyPortableStateRootOverride},
                @{Name='HubRuntimeRootOverride';Value=$global:HubRuntimeRootOverride}
            )) {
                $iss.Variables.Add((New-Object Management.Automation.Runspaces.SessionStateVariableEntry($variable.Name,$variable.Value,'')))
            }
            # Unlike the other override readers, Get-HubLocalApplicationDataRoot
            # distinguishes an undefined variable from a defined-but-empty one.
            # Do not inject a null override into production: that would hide the
            # real Windows LocalAppData folder from the worker. Tests that use a
            # deliberate isolated LocalAppData root still receive it explicitly.
            if ($global:HubLocalAppDataRootOverride) {
                $iss.Variables.Add((New-Object Management.Automation.Runspaces.SessionStateVariableEntry(
                    'HubLocalAppDataRootOverride',$global:HubLocalAppDataRootOverride,'')))
            }
        }
        $runspace=[Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace($iss)
        try { $runspace.ApartmentState='MTA' } catch {}
        $runspace.Open()
        $powerShell=[PowerShell]::Create(); $powerShell.Runspace=$runspace
        [void]$powerShell.AddCommand($workerCommand).AddParameter('Game',$target.Game).AddParameter('Title',$target.Title).AddParameter('PreviousState',$previousState)
        if (-not $DetectionScript) {
            [void]$powerShell.AddParameter('RecheckOnly',$RecheckOnly).AddParameter('IgnorePreviousPath',$IgnorePreviousPath)
            [void]$powerShell.AddParameter('RelatedGames',(Get-RelatedRazePostInstallGames -Game $target.Game))
        }
        $async=$powerShell.BeginInvoke()
        if (-not $script:PostInstallDetectionWorkers) { $script:PostInstallDetectionWorkers=@{} }
        $workerRegistry=$script:PostInstallDetectionWorkers
        $key=[Guid]::NewGuid().ToString('N')
        $timer=New-Object System.Windows.Threading.DispatcherTimer
        $timer.Interval=[TimeSpan]::FromMilliseconds([Math]::Max(10,$PollMilliseconds))
        $workerPowerShell=$powerShell; $workerRunspace=$runspace; $workerAsync=$async; $workerKey=$key
        $workerActivity=$ActivityState; $workerPreviousFlag=$PreviousPostInstallRefresh
        $workerIndicator=$IndicatorToken;$workerTarget=$IndicatorTarget;$workerCompleted=$OnCompleted
        $timer.Add_Tick({
            param($sender,$eventArgs)
            if (-not $workerAsync.IsCompleted) { return }
            $sender.Stop()
            try {
                $allResults=@($workerPowerShell.EndInvoke($workerAsync))
                $snapshot=@($allResults | Where-Object { $_ -and $_.PSObject.Properties['Action'] }) | Select-Object -Last 1
                if (-not $snapshot) { throw 'The post-install worker returned no detection snapshot.' }
                Apply-PostInstallDetectionSnapshot -Snapshot $snapshot
                if ($workerCompleted) { & $workerCompleted }
            } catch {
                if (Get-Command Write-HubActionFailure -ErrorAction SilentlyContinue) { Write-HubActionFailure -Action 'Refresh installed mod status' -ErrorRecord $_ }
                else { try { Write-Host ("[HubError] Refresh installed mod status: " + $_.Exception.Message) -ForegroundColor Red } catch {} }
            } finally {
                try { $workerPowerShell.Dispose() } catch {}
                try { $workerRunspace.Dispose() } catch {}
                try { if ($workerRegistry) { $workerRegistry.Remove($workerKey) } } catch {}
                if ($workerActivity) { Stop-PostInstallScanActivity -State $workerActivity }
                if ($workerIndicator) { Stop-HubActionIndicator -Token $workerIndicator }
                if ($workerTarget) { $workerTarget.IsEnabled=$true }
                $global:PostInstallRefreshInProgress=$workerPreviousFlag
            }
        }.GetNewClosure())
        $workerRegistry[$key]=[pscustomobject]@{ Timer=$timer; PowerShell=$powerShell; Runspace=$runspace; Async=$async }
        $timer.Start()
        return $true
    } catch {
        try { if ($powerShell) { $powerShell.Dispose() } } catch {}
        try { if ($runspace) { $runspace.Dispose() } } catch {}
        return $false
    }
}

function global:Invoke-PostInstallRefreshSafely {
    param([string]$GameId = '', [string]$Title = '', [switch]$ShowScanActivity,
        [switch]$RecheckOnly,[switch]$IgnorePreviousPath,$IndicatorTarget=$null,[string]$IndicatorToken='', [scriptblock]$OnCompleted=$null)
    if ($RecheckOnly -and $global:window -and $global:window.Dispatcher) {
        Start-HubMaintenanceRefresh -GameId $GameId -Title $Title -IgnorePreviousPath ([bool]$IgnorePreviousPath) -IndicatorTarget $IndicatorTarget -IndicatorToken $IndicatorToken -OnCompleted $OnCompleted
        return
    }
    if ($RecheckOnly) {
        try {
            $target=Resolve-PostInstallRefreshTarget -GameId $GameId -Title $Title
            $prior=$global:gameStateMap[$target.Title]
            $snapshot=Get-PostInstallDetectionSnapshot -Game $target.Game -Title $target.Title -PreviousState $prior -RelatedGames @(Get-RelatedRazePostInstallGames -Game $target.Game) -RecheckOnly $true -IgnorePreviousPath ([bool]$IgnorePreviousPath)
            Apply-PostInstallDetectionSnapshot -Snapshot $snapshot
            if ($OnCompleted) { & $OnCompleted }
        } finally { if ($IndicatorToken) { Stop-HubActionIndicator -Token $IndicatorToken }; if ($IndicatorTarget) { $IndicatorTarget.IsEnabled=$true } }
        return
    }
    $activityState = $null
    $previousPostInstallRefresh = [bool]$global:PostInstallRefreshInProgress
    $global:PostInstallRefreshInProgress = $true
    # A post-installer repaint touches both card renderers and can hold the UI
    # thread for several seconds on a populated, already-scanned library. Give
    # it the complete visible manual-scan prelude, not merely a spinner object
    # that has not yet reached the screen. Never borrow or stop activity owned
    # by an actual queued/running scan.
    if ($ShowScanActivity -and -not $global:ScanInProgress -and -not $global:ScanQueued) {
        $activityState = Start-PostInstallScanActivity
    }

    # Installer timers run on the WPF dispatcher. Queue the worker launch after
    # the visible prelude, then keep every disk/state probe in its own runspace.
    # The Dispatcher sees only the final state assignment and card repaint.
    if ($activityState -and $global:window -and $global:window.Dispatcher) {
        try {
            $queuedGameId = $GameId
            $queuedTitle = $Title
            $queuedActivity = $activityState
            $queuedPrevious = $previousPostInstallRefresh
            $queuedWork = {
                $started=Start-PostInstallDetectionAsync -GameId $queuedGameId -Title $queuedTitle `
                    -ActivityState $queuedActivity -PreviousPostInstallRefresh $queuedPrevious
                if (-not $started) {
                    Complete-PostInstallRefreshSafely -GameId $queuedGameId -Title $queuedTitle `
                        -ActivityState $queuedActivity -PreviousPostInstallRefresh $queuedPrevious
                }
            }.GetNewClosure()
            [void]$global:window.Dispatcher.BeginInvoke(
                [System.Windows.Threading.DispatcherPriority]::Input,
                [action]$queuedWork)
            return
        } catch {
            # A dispatcher teardown must not lose the completed install. Fall
            # through to the same guarded synchronous cleanup path.
        }
    }
    Complete-PostInstallRefreshSafely -GameId $GameId -Title $Title `
        -ActivityState $activityState -PreviousPostInstallRefresh $previousPostInstallRefresh
}

# Consume an installer refresh that completed while a live installed-games
# scan owned the collections. Keeping this transition in one helper makes the
# scan epilogue explicit and prevents the saved game identity from expiring
# unused after the global scan flag is released.
function global:Invoke-DeferredPostInstallRefresh {
    if (-not $global:PostInstallRefreshPending) { return }
    $deferredGameId = '' + $global:PendingInstallGameId
    $deferredTitle = '' + $global:PendingInstallTitle
    $global:PostInstallRefreshPending = $false
    $global:PendingInstallGameId = $null
    $global:PendingInstallTitle = $null
    Invoke-PostInstallRefreshSafely -GameId $deferredGameId -Title $deferredTitle -ShowScanActivity
}

# Fallback for launches where we get no process handle back (a UAC
# elevation that hands us no object, or Start-Process throwing). Without
# a handle we can't poll for exit, so the install would finish with the
# Hub none the wiser and the user would have to reach for Scan games -
# which for someone who never opted into scanning means an unrequested
# sweep of their whole PC. Instead we watch this ONE game's
# .installed_path marker: when it appears or its timestamp moves, the
# installer got far enough to record success, and we run the normal
# post-install refresh (which itself decides single-game vs full scan).
# Gives up quietly after 15 minutes so no timer lingers.
function global:Watch-InstallMarkerForRefresh {
    param($Game)
    if (-not $Game) { return }
    $marker = $null
    try { $marker = Get-InstalledPathFile -Game $Game } catch {}
    if (-not $marker) { return }
    $stamp = $null
    try { if (Test-Path -LiteralPath $marker) { $stamp = (Get-Item -LiteralPath $marker -Force).LastWriteTimeUtc } } catch {}
    $global:PendingInstallTitle = $Game.Title
    try {
        $timer = New-Object System.Windows.Threading.DispatcherTimer
        $timer.Interval = [TimeSpan]::FromSeconds(2)
        $watchId = if (Get-Command Get-HubGameStateId -ErrorAction SilentlyContinue) { '' + (Get-HubGameStateId -Game $Game) } else { '' + $Game.Id }
        $timer.Tag = @{ Marker = $marker; Stamp = $stamp; Deadline = (Get-Date).AddMinutes(15); GameId = $watchId; Title = [string]$Game.Title }
        $timer.Add_Tick({
            param($s, $e)
            $st = $s.Tag
            if (-not $st) { try { $s.Stop() } catch {}; return }
            $done = $false
            try {
                if (Test-Path -LiteralPath $st.Marker) {
                    $now = (Get-Item -LiteralPath $st.Marker -Force).LastWriteTimeUtc
                    if (-not $st.Stamp -or $now -gt $st.Stamp) { $done = $true }
                }
            } catch {}
            if ($done) {
                try { $s.Stop() } catch {}
                Invoke-PostInstallRefreshSafely -GameId ([string]$st.GameId) -Title ([string]$st.Title) -ShowScanActivity
                return
            }
            if ((Get-Date) -gt $st.Deadline) { try { $s.Stop() } catch {} }
        })
        $timer.Start()
    } catch {
        if (Get-Command Write-HubActionFailure -ErrorAction SilentlyContinue) {
            Write-HubActionFailure -Action 'Watch installer completion' -ErrorRecord $_
        }
    }
}

# A maintenance click owns only its button glow. Wait for live scans and other
# refreshes without blocking WPF or overwriting another game's pending identity.
function global:Start-HubMaintenanceRefresh {
    param([string]$GameId,[string]$Title,[bool]$IgnorePreviousPath=$false,$IndicatorTarget=$null,[string]$IndicatorToken='', [scriptblock]$OnCompleted=$null)
    if ($IndicatorTarget) { $IndicatorTarget.IsEnabled=$false }
    if (-not $IndicatorToken -and $IndicatorTarget) { $IndicatorToken=Start-HubActionIndicator -Target $IndicatorTarget -DelayMilliseconds 0 -FitTargetEdges }
    $timer=[System.Windows.Threading.DispatcherTimer]::new()
    $timer.Interval=[TimeSpan]::FromMilliseconds(40)
    $state=@{Id=$GameId;Title=$Title;Ignore=$IgnorePreviousPath;Target=$IndicatorTarget;Token=$IndicatorToken;Completed=$OnCompleted}
    $timer.Add_Tick({
        param($sender,$eventArgs)
        if ((Test-PostInstallRefreshScanActive) -or $global:PostInstallRefreshInProgress) { return }
        $sender.Stop()
        $global:PostInstallRefreshInProgress=$true
        $started=Start-PostInstallDetectionAsync -GameId $state.Id -Title $state.Title -RecheckOnly $true -IgnorePreviousPath $state.Ignore -IndicatorTarget $state.Target -IndicatorToken $state.Token -OnCompleted $state.Completed
        if (-not $started) {
            $global:PostInstallRefreshInProgress=$false
            if ($state.Token) { Stop-HubActionIndicator -Token $state.Token }
            if ($state.Target) { $state.Target.IsEnabled=$true }
            Write-HubActionFailure -Action ('Refresh '+$state.Title) -ErrorRecord ([InvalidOperationException]::new('The background status check could not start. Retry the action.'))
        }
    }.GetNewClosure())
    $timer.Start()
}
