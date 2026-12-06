. (Join-Path $PSScriptRoot 'LateNovemberVRSetup.ps1')
. (Join-Path $PSScriptRoot 'Helpers.ps1')
. (Join-Path $PSScriptRoot 'Filter.ScanSources.ps1')

function global:Get-PCVRDarkProjectProfiles {
    foreach($id in @('thief-gold-darkproject-vr','thief-2-darkproject-vr')) { Get-PCVRPublisherArchiveProfile $id }
}

function global:Get-PCVRDarkProjectRoots($Profile,[string]$SelectedRoot='') {
    $candidates=@($SelectedRoot)
    $candidates+=@(Get-PCVRRememberedGameFolder -GameId $Profile.Id -StateNames @('user_located','base_game_path','installed_path') -ProbeFiles $Profile.BaseGameProofFiles)
    if([IO.Path]::DirectorySeparatorChar -eq '\' -and $env:PCVR_HUB_TEST_MODE -ne '1') {
        try {
            $value=if($Profile.DarkProjectGame -eq 'Gold'){'Thief1Dir'}else{'Thief2Dir'}
            $key=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\ThiefGoldVR')
            if($key){try{$candidates+=[string]$key.GetValue($value)}finally{$key.Dispose()}}
        }catch{Write-Verbose $_.Exception.Message}
    }
    foreach($root in @($Profile.ArchiveGamePaths)) { $candidates+=[Environment]::ExpandEnvironmentVariables([string]$root) }
    try{$candidates+=Find-SteamGameFolder -AppId $Profile.SteamId -SteamFolderNames @($Profile.SteamFolder) -ProbeExe $Profile.GameExe -HubGameId $Profile.Id}catch{Write-Verbose $_.Exception.Message}
    foreach($candidate in @($candidates|Where-Object {$_}|Select-Object -Unique)) {
        if(Test-BaseGameInstallProof -Game $Profile -Root $candidate) { [IO.Path]::GetFullPath($candidate) }
    }
}

function global:Get-PCVRDarkProjectSourceMap([string]$Stage,$Profile) {
    # The actual publisher Play action was observed with both games. Original
    # THIEF/THIEF2 executables and user settings are never publisher payload.
    $engine=if($Profile.DarkProjectGame -eq 'Gold'){'ThiefVR.exe'}else{'Thief2VR.exe'}
    foreach($file in Get-ChildItem -LiteralPath (ConvertTo-PCVRLateFileSystemPath $Stage) -Recurse -File) {
        $relative=$file.FullName.Substring((ConvertTo-PCVRLateFileSystemPath $Stage).TrimEnd('\').Length+1)
        if($relative -match '^(?i)(newdark[\\/]|DarkProjectVR[.](exe|zip)$|d3d9[.]zip$|version[.]txt$)'){continue}
        if($relative -ieq 'Thief2_hwtl.exe'){$relative=$engine}
        if($Profile.DarkProjectGame -ne 'Gold' -and $relative -match '^(?i)MODS[\\/]vrgarrett[\\/]'){continue}
        [pscustomobject]@{Relative=$relative;Source=$file.FullName}
    }
}

function global:Get-PCVRDarkProjectBefore([string]$Root,[string]$Stage,$Profile) {
    $before=@{}
    foreach($file in @(Get-PCVRDarkProjectSourceMap $Stage $Profile)) {
        $before[$file.Relative]=[IO.File]::Exists((Join-Path $Root $file.Relative))
    }
    return $before
}

function global:Get-PCVRDarkProjectInstalledBuild([string]$Root,[string]$Stage) {
    # fits.txt is independently updated item data, NOT the runtime version.
    # A matching just-downloaded runtime positively attributes this installed
    # copy to that package. No historical hash/size gates accept a download.
    $runtime=Join-Path $Root 'd3d9.dll';$source=Join-Path $Stage 'd3d9.dll'
    $version=Join-Path $Stage 'version.txt'
    if(-not [IO.File]::Exists($runtime) -or -not [IO.File]::Exists($source) -or -not [IO.File]::Exists($version)){return}
    if((Get-PCVRLateFileHash $runtime) -ne (Get-PCVRLateFileHash $source)){return}
    $match=[regex]::Match([IO.File]::ReadAllText($version),'(?m)^\s*(\d+)\s+[0-9a-f]+\s*$')
    if($match.Success){return ('b'+$match.Groups[1].Value)}
}

function global:Sync-PCVRDarkProjectPublisherStage([string]$Stage,[string]$PublisherRoot) {
    # The publisher can update itself while its window is open. Its runtime
    # embeds the commit in version.txt; fits.txt is an independent data feed.
    # Adopt that positively identified runtime instead of rejecting a valid
    # newer installation or copying an older prepared bundle over the sibling.
    $file=Join-Path $PublisherRoot 'version.txt'
    $runtime=Join-Path $PublisherRoot 'd3d9.dll'
    if(-not [IO.File]::Exists($file) -or -not [IO.File]::Exists($runtime)){return}
    $version=[IO.File]::ReadAllText($file).Trim()
    $match=[regex]::Match($version,'^(\d+)\s+([0-9a-f]{7,40})$')
    if(-not $match.Success -or $version -eq [IO.File]::ReadAllText((Join-Path $Stage 'version.txt')).Trim()){return}
    $body=[Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($runtime))
    if(-not $body.Contains($match.Groups[2].Value)){return}
    $keep=@('thiefgoldvr.ini','cam.cfg','cam_ext.cfg','cam_mod.ini','install.cfg','lg.ini','DARK.CFG','alsoft.ini','imgui.ini')
    $stageRoot=ConvertTo-PCVRLateFileSystemPath $Stage
    foreach($source in @(Get-ChildItem -LiteralPath $stageRoot -Recurse -File)){
        $relative=Assert-PCVROwnedRelativePath ($source.FullName.Substring($stageRoot.TrimEnd('\').Length+1))
        if($keep -contains $relative){continue}
        $updated=Join-Path $PublisherRoot $relative
        if([IO.File]::Exists($updated)){[IO.File]::Copy($updated,$source.FullName,$true)}
    }
    Write-Host ('  The publisher updated its runtime to b'+$match.Groups[1].Value+'. Verifying the files it actually installed.') -ForegroundColor Cyan
}

function global:Test-PCVRDarkProjectGameFiles($Profile,[string]$Root) {
    # An unprepared sibling may have been set up through Play in the shared
    # launcher. Its own game executable proves that route in its own folder.
    $probe=@{VrInstallEvidence=@($Profile.ModFile,'d3d9.dll','openxr_loader.dll')}
    return (Test-VrInstallEvidenceContract -Game $probe -Root $Root -Strict -Uncached)
}

function global:Write-PCVRDarkProjectChecks($Profile,[string]$Root,[string]$Phase) {
    foreach($group in @($Profile.VrInstallEvidence)) {
        $paths=@($group -split '\|' | ForEach-Object { Join-Path $Root $_ })
        $found=$paths | Where-Object { [IO.File]::Exists($_) } | Select-Object -First 1
        $path=if($found){$found}else{$paths[0]}
        Write-PCVRFileCheckResult -Path $path -Present ([bool]$found) -Phase $Phase
    }
}

function global:Install-PCVRDarkProjectBundle($Profile,[string]$Stage,[string]$Root) {
    $manifest=Join-Path $Root ('.pcvrhub_'+$Profile.Id+'_ownership.csv')
    $rows=@{}
    if([IO.File]::Exists($manifest)){foreach($row in ([IO.File]::ReadAllText($manifest)|ConvertFrom-Csv)){$rows[$row.RelativePath]=$row}}
    $keep=@('thiefgoldvr.ini','cam.cfg','cam_ext.cfg','cam_mod.ini','install.cfg','lg.ini','DARK.CFG','alsoft.ini','imgui.ini')
    $sourceRoot=ConvertTo-PCVRLateFileSystemPath $Stage
    $files=@(Get-ChildItem -LiteralPath $sourceRoot -Recurse -File -Force)
    $n=0
    try{foreach($file in $files){
        $relative=Assert-PCVROwnedRelativePath ($file.FullName.Substring($sourceRoot.TrimEnd('\').Length+1))
        if($file.Name -ieq 'AGENTS.md' -or $relative -match '(^|[\\/])\.git[^\\/]*([\\/]|$)'){continue}
        $target=ConvertTo-PCVRLateFileSystemPath (Join-Path $Root $relative)
        $exists=[IO.File]::Exists($target)
        if($exists -and $keep -contains $relative){continue}
        $preserve=if($rows.ContainsKey($relative)){$rows[$relative].PSObject.Properties['PreserveOnUninstall'] -and [string]$rows[$relative].PreserveOnUninstall -eq 'True'}else{$exists}
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
        [IO.File]::Copy($file.FullName,$target,$true)
        $rows[$relative]=[pscustomobject]@{RelativePath=$relative;HadOriginal=$false;InstalledSha256=(Get-PCVRLateFileHash $target);PreserveOnUninstall=$preserve}
        $n++;Write-Progress -Activity 'Preparing Dark Project VR' -Status ($n.ToString()+' / '+$files.Count) -PercentComplete ([int](100*$n/[Math]::Max(1,$files.Count)))
    }}finally{Write-Progress -Activity 'Preparing Dark Project VR' -Completed}
    [IO.File]::WriteAllLines($manifest,([string[]]@($rows.Values|Sort-Object RelativePath|Select-Object RelativePath,HadOriginal,InstalledSha256,PreserveOnUninstall|ConvertTo-Csv -NoTypeInformation)),[Text.UTF8Encoding]::new($true))
    Write-PCVRDarkProjectChecks $Profile $Root 'after-bundle-before-publisher'
}

function global:Save-PCVRDarkProjectOwnership([string]$Root,[string]$Stage,$Profile,$Before) {
    $manifest=Join-Path $Root ('.pcvrhub_'+$Profile.Id+'_ownership.csv')
    $rows=@{}
    if([IO.File]::Exists($manifest)) {
        foreach($row in ([IO.File]::ReadAllText($manifest)|ConvertFrom-Csv)){$rows[$row.RelativePath]=$row}
    }
    foreach($file in @(Get-PCVRDarkProjectSourceMap $Stage $Profile)) {
        $target=Join-Path $Root $file.Relative
        if(-not [IO.File]::Exists($target)){continue}
        # Compare only the just-opened publisher package to document ownership;
        # historical bytes never accept or reject a new download or replacement.
        $hash=Get-PCVRLateFileHash $target
        if($hash -ne (Get-PCVRLateFileHash $file.Source)){continue}
        if(-not $rows.ContainsKey($file.Relative)) {
            $preserve=($null -eq $Before -or [bool]$Before[$file.Relative])
            $rows[$file.Relative]=[pscustomobject]@{RelativePath=$file.Relative;HadOriginal=$false;InstalledSha256=$hash;PreserveOnUninstall=$preserve}
        }else{
            $rows[$file.Relative].InstalledSha256=$hash
        }
    }
    [IO.File]::WriteAllLines($manifest,([string[]]@($rows.Values|Sort-Object RelativePath|Select-Object RelativePath,HadOriginal,InstalledSha256,PreserveOnUninstall|ConvertTo-Csv -NoTypeInformation)),[Text.UTF8Encoding]::new($true))
}

function global:Remove-PCVRDarkProject([string]$Root,$Profile) {
    $manifest=Join-Path $Root ('.pcvrhub_'+$Profile.Id+'_ownership.csv')
    $dedicated=@($Profile.ModFile,$Profile.LaunchExe)
    if([IO.File]::Exists($manifest)) {
        foreach($row in ([IO.File]::ReadAllText($manifest)|ConvertFrom-Csv)) {
            $relative=Assert-PCVROwnedRelativePath $row.RelativePath
            if($relative -match '(?i)^(THIEF[.]EXE|THIEF2[.]EXE|thiefgoldvr[.]ini|cam[.]cfg|cam_ext[.]cfg|cam_mod[.]ini|install[.]cfg|lg[.]ini)$'){continue}
            if($relative -in $dedicated -or ($row.PSObject.Properties['PreserveOnUninstall'] -and $row.PreserveOnUninstall -eq 'True')){continue}
            $file=Join-Path $Root $relative
            if([IO.File]::Exists($file) -and $row.InstalledSha256 -eq (Get-PCVRLateFileHash $file)){[IO.File]::Delete($file)}
        }
        [IO.File]::Delete($manifest)
    }
    # Play can create this game's dedicated executable after Hub setup.
    foreach($relative in $dedicated){[IO.File]::Delete((Join-Path $Root $relative))}
}

function global:Invoke-PCVRDarkProjectSetup {
    param([string]$Id,[string]$InstallerFolder,[string]$GameDir,[switch]$Uninstall,[switch]$HubConfirmed)
    $ErrorActionPreference='Stop'
    $profile=Get-PCVRPublisherArchiveProfile $Id
    while($true) {
        $work=$null;$report=$null;$root=$null
        try {
            if (-not $Uninstall) { Show-PCVRInstallerHeading -Title $profile.Title }
            Write-Host '  Dark Project VR by Rubim' -ForegroundColor Gray
            Write-Host '  A clean original game is required. The publisher launcher supports both Thief games.'
            Show-AntivirusNotice -Compact
            if ($profile.UntestedInstaller) {
                $report=Start-PCVRInstallerTestReport -InstallerId $Id -GameTitle $profile.Title -ModName $profile.Mod -InstallerFolder $InstallerFolder
            }
            $root=if($GameDir){Resolve-PCVRGameInstallRoot -GameId $Id -Path $GameDir}else{Get-PCVRArchiveGameFolder $profile}
            if(-not $root -or -not (Test-BaseGameInstallProof -Game $profile -Root $root)){throw ('Choose the original '+$profile.Title+' folder or '+$profile.GameExe+'. The other Thief game is a separate entry.')}
            if ($report) {
                Add-PCVRInstallerTestReportTarget -Session $report -Path $root -GameDir $root -Route 'Default'
            }
            [void](Save-HubRememberedGameFolder -GameId $Id -Title $profile.Title -GameDir $root -ProbeFiles $profile.BaseGameProofFiles -UserSelected)
            if(Get-Process -Name @('DarkProjectVR','ThiefVR','Thief2VR') -ErrorAction SilentlyContinue){throw 'Close Dark Project VR and both Thief games before installing or removing VR files.'}
            if($Uninstall) {
                Write-Host '  Only this game is removed. Original game EXEs, saves, settings, missions and optional textures are kept.'
                [void](Wait-PCVRExplicitEnter -Message 'Press Enter to remove this VR integration...')
                Remove-PCVRDarkProject -Root $root -Profile $profile
                foreach($file in @((Join-Path $InstallerFolder '.installed_path'),(Join-Path $InstallerFolder '.installed_version'),(Join-Path $root '.pcvrhub_version'))){if([IO.File]::Exists($file)){[IO.File]::Delete($file)}}
                foreach($name in @('installed_path','installed_version')){Reset-PersistentGameStateValue -Game $profile -Name $name}
                Write-Host '  [OK] This VR integration was removed. The other Thief game was kept.' -ForegroundColor Green
                $version=''
            }else{
                Write-Host ('  Installation folder: '+$root) -ForegroundColor Cyan
                Write-Host '  [1] Prepare only this game (default)  [2] Prepare both installed Thief games'
                Write-Host '  You can close the launcher and play later. Play applies the first-run game settings.'
                do{$scope=([string](Read-Host 'Installation scope [1]')).Trim()}until($scope -in @('','1','2'))
                $profiles=@(Get-PCVRDarkProjectProfiles)
                $roots=@{};$before=@{};$prepared=@{}
                foreach($p in $profiles){$roots[$p.Id]=@(Get-PCVRDarkProjectRoots $p $(if($p.Id -eq $Id){$root}else{''}))}
                $work=New-PCVRInstallerTempSession -BasePath ([IO.Path]::GetTempPath())
                Write-Host '  Downloading and preparing the complete publisher bundle can take a few minutes.'
                [void](Wait-PCVRExplicitEnter -Message 'Press Enter to download or use the current official Latest package...')
                $archive=Get-PCVRLatePackage $profile $work
                $expanded=Expand-PublisherVRArchive $archive (Join-Path $work 'package')
                $stage=Find-PCVRLatePayload $expanded 'DarkProjectVR.exe'
                foreach($file in @('DarkProjectVR.exe','Thief2_hwtl.exe','d3d9.dll','openxr_loader.dll')){if(-not [IO.File]::Exists((Join-Path $stage $file))){throw ('Publisher package is missing '+$file)}}
                $bundleBuild=Get-PCVRDarkProjectInstalledBuild -Root $stage -Stage $stage
                $bundleRuntime=Get-PCVRLateFileHash (Join-Path $stage 'd3d9.dll')
                foreach($p in $profiles) {
                    foreach($target in $roots[$p.Id]) {
                        $before[$target]=Get-PCVRDarkProjectBefore $target $stage $p
                        if($p.Id -eq $Id -or $scope -eq '2') {
                            Install-PCVRDarkProjectBundle $p $stage $target
                            $prepared[$target]=$true
                        }
                    }
                }
                Write-Host ('  When you want to play, select '+$(if($profile.DarkProjectGame -eq 'Gold'){'Thief Gold'}else{'Thief 2'})+' in Main, check its folder and press Play.')
                Write-Host '  Close the publisher launcher to finish Hub setup. You can start either prepared game later.'
                Write-Host '  Optional textures are in Mods > Download > VRTextures for the selected game. Drag its downloaded ZIP onto the launcher.'
                Write-Host '  VRTextures is optional (~0.8 GB Gold / ~1.0 GB Thief 2). Item fits update automatically; no separate fits setup is required.'
                [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open Dark Project VR...')
                Invoke-PCVRLateProgram -App (Join-Path $root 'DarkProjectVR.exe') -WorkingDirectory $root -LogDirectory $work
                Sync-PCVRDarkProjectPublisherStage -Stage $stage -PublisherRoot $root
                $selectedInstalled=$false;$version=''
                foreach($p in $profiles) {
                    $candidates=@($roots[$p.Id])+@(Get-PCVRDarkProjectRoots $p)
                    foreach($target in @($candidates|Select-Object -Unique)) {
                        if(-not (Test-BaseGameInstallProof -Game $p -Root $target)){continue}
                        if($prepared[$target]){
                            Write-PCVRDarkProjectChecks $p $target 'after-publisher'
                            if(-not (Test-VrInstallEvidenceContract -Game $p -Root $target -Strict -Uncached)){continue}
                        }elseif(-not (Test-PCVRDarkProjectGameFiles $p $target)){continue}
                        $installed=Get-PCVRDarkProjectInstalledBuild -Root $target -Stage $stage
                        if(-not $installed -and $bundleBuild -and (Get-PCVRLateFileHash (Join-Path $target 'd3d9.dll')) -eq $bundleRuntime){
                            $installed=$bundleBuild
                        }
                        if(-not $installed){Write-Host ('  '+$p.Title+': VR files found, but no publisher build could be read. No version was guessed.') -ForegroundColor Yellow;continue}
                        if(-not $prepared[$target]){Install-PCVRDarkProjectBundle $p $stage $target}
                        Save-PCVRDarkProjectOwnership $target $stage $p $before[$target]
                        $paths=Get-PCVRLateRequired $p $target
                        foreach($file in $paths){Write-PCVRFileCheckResult -Path $file -Present $true -Phase 'after-publisher'}
                        Confirm-PCVRPublisherSetupFiles -Paths $paths -Folder $target -Retry {throw 'Use Retry to restore the missing Dark Project VR files.'}
                        $contract=New-PCVRInstallerContract -Id $p.Id -GameName $p.Title -Acquisition GitHub -RequiredInstalledFileGroups @($p.VrInstallEvidence) -ReleasePageUrl $p.DownloadUrl -AntivirusNotice
                        $folder=Join-Path (Split-Path $InstallerFolder -Parent) $p.ReadmeDir
                        if(-not(Test-VrInstallEvidenceContract -Game $p -Root $target -Strict -Uncached)){throw ('The '+$p.Title+' launcher or runtime files changed before completion.')}
                        Write-PCVRDarkProjectChecks $p $target 'before-commit'
                        $selectedStatus=$env:PCVR_HUB_INSTALL_STATUS_PATH
                        try {
                            if($p.Id -ne $Id){$env:PCVR_HUB_INSTALL_STATUS_PATH=Get-UpdateOkMarkerPath -Game $p}
                            [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $target -Version $installed -Route Default -InstalledPathReceiptPaths @((Join-Path $folder '.installed_path')) -InstalledVersionReceiptPaths @((Join-Path $folder '.installed_version')))
                            Write-PersistentGameStateValue -Game $p -Name 'installed_path' -Value $target
                            Write-InstalledVersion -Game $p -Version $installed -GameDir $target
                        }finally{$env:PCVR_HUB_INSTALL_STATUS_PATH=$selectedStatus}
                        Write-Host ('  [OK] '+$p.Title+' '+$installed+' verified in '+$target) -ForegroundColor Green
                        if($p.Id -eq $Id){$selectedInstalled=$true;$version=$installed}
                        break
                    }
                }
                if(-not $selectedInstalled){throw ('Could not verify the installed Dark Project VR launcher and runtime build for '+$profile.Title+'. See the file checks above.')}
            }
            if ($report) {
                $reportPath=Complete-PCVRInstallerTestReport -Session $report -Outcome Success -ModVersion $version
                Show-PCVRInstallerTestReportResult -ReportPath $reportPath
            }
            Write-Host ''
            Write-Host ('  '+$profile.Quip) -ForegroundColor Magenta
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
            return
        }catch{
            if($report -and -not $report.Completed){try{$path=Complete-PCVRInstallerTestReport -Session $report -Outcome Failed -FailureMessage $_.Exception.Message;Show-PCVRInstallerTestReportResult -ReportPath $path}catch{Write-Host $_.Exception.Message}}
            if($env:PCVR_HUB_TEST_MODE -eq '1'){throw}
            [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId $Id -InstallerFolder $InstallerFolder -RecoveryPageUrl $profile.DownloadUrl)
            $GameDir=''
        }finally{if($work){Remove-PCVRInstallerTempSession -Path $work}}
    }
}
