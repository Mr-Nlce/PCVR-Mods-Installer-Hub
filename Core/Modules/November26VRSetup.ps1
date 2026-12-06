. (Join-Path $PSScriptRoot 'PublisherArchiveSetup.ps1')
. (Join-Path $PSScriptRoot 'PublisherGameHandoff.ps1')

function Get-PCVRNovember26Required($Profile,[ValidateSet('Installed','Package')][string]$Stage='Installed',[string]$GameDir='') {
    if($Profile.Id -eq 'mgs2-pcvr'){
        return @(Get-PCVRFileContractGroups -Contract (Get-PCVRFileContract -Id 'mgs2-pcvr') -Stage $Stage -GameDir $GameDir)
    }
    return @($Profile.VrInstallEvidence | Where-Object { $_ -ne '.pcvrhub_version' -and $_ -notlike '*_ownership.csv' })
}

function Invoke-PCVRNovember26Native([string]$App,[string]$WorkingDirectory) {
    # Keep native stderr informational; the process exit code is authoritative.
    # Windows PowerShell's Start-Process expands WorkingDirectory as a glob.
    # ProcessStartInfo keeps both literal paths and the original ShellExecute
    # behavior used by GUI publisher tools, including their UAC manifests.
    $info=[Diagnostics.ProcessStartInfo]::new()
    $info.FileName=$App;$info.WorkingDirectory=$WorkingDirectory;$info.UseShellExecute=$true
    $process=[Diagnostics.Process]::new();$process.StartInfo=$info
    try{
        if(-not $process.Start()){throw 'The publisher program did not start.'}
        $process.WaitForExit();$exitCode=$process.ExitCode
    }finally{$process.Dispose()}
    if ($null -eq $exitCode -or $exitCode -ne 0) {
        throw "Publisher program exited with code $exitCode. Review its window and the installer log, then retry."
    }
}

function Get-PCVRNeuroLocVersion([string]$Root,[string]$Bundle,[string]$Exe,[long]$PreviousWriteTicks=-1) {
    $path=Join-Path $Root 'fearvr-installation.json'
    if (-not [IO.File]::Exists($path)) { return }
    try {
        $record=Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($record.exe -ine $Exe -or (Get-Item -LiteralPath $path).LastWriteTimeUtc.Ticks -eq $PreviousWriteTicks) { return }
        # The publisher's installed record has no version field or PE version.
        # Its freshly written per-game receipt ties this completion to the manifest
        # from the actual extracted bundle, including manually supplied archives.
        foreach ($file in Get-ChildItem -LiteralPath $Bundle -Filter manifest.json -Recurse -File) {
            $manifest=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($manifest.exe -ieq $Exe -and $record.game -ceq $manifest.id -and (Test-IsTrackableInstalledVersion ([string]$manifest.version))) { return [string]$manifest.version }
        }
    } catch { Write-Verbose $_.Exception.Message }
}

function Invoke-PCVRNovember26Install($Profile,[string]$Root,[string]$InstallerFolder,[string]$Work) {
    $required=Get-PCVRNovember26Required $Profile
    $isMgs=$Profile.Id -eq 'mgs2-pcvr'
    $contract=New-PCVRInstallerContract -Id $Profile.Id -GameName $Profile.Title -Acquisition GitHub -AntivirusNotice `
        -RequiredInstalledFileGroups @($required) -ReleasePageUrl $Profile.DownloadUrl
    $archive=Get-PCVRPublisherZip $Profile $Work
    $expanded=Expand-PublisherVRArchive $archive (Join-Path $Work 'mod')
    if ($isMgs) {
        $stage=Find-PublisherVRPayload $expanded 'dg_hook.asi'
        Write-Host '  Downloading MGSHDFix for the default Two Eye renderer. This can take a few minutes.' -ForegroundColor Cyan
        $fix=Get-PublisherVRArchive 'ShizCalev/MGSHDFix' @('(?i)^MGSHDFix[_-]v?[0-9][^/]*[.]zip$') 'MGSHDFix' $Work $null 'HDFix' -FunctionalProbe 'MGSHDFix.asi'
        $fixRoot=Find-PublisherVRPayload (Expand-PublisherVRArchive $fix (Join-Path $Work 'fix')) 'plugins\MGSHDFix.asi'
        # All runtime and license files; the dependency ZIP's example logs are not runtime inputs.
        foreach ($item in Get-ChildItem -LiteralPath $fixRoot -Force | Where-Object Name -ne 'logs') {
            Copy-Item -LiteralPath $item.FullName -Destination $stage -Force -Recurse
        }
        foreach ($file in @(Get-PCVRNovember26Required $Profile -Stage Package -GameDir $Root)) {
            if (-not [IO.File]::Exists((Join-Path $stage $file))) { throw "Required VR file missing in extracted package: $file" }
        }
        if (-not (Test-InstallerTargetWritable -TargetPath $Root)) { throw "Cannot write to $Root" }
        # HDFix's documented obsolete proxy conflicts with its current loader route.
        $obsolete=Join-Path $Root 'd3d11.dll'
        if ([IO.File]::Exists($obsolete)) {
            Write-Host '  MGSHDFix requires removing the old d3d11.dll proxy in this game folder.' -ForegroundColor Yellow
            Write-Host '  Close setup to keep it, or confirm below to remove it and install the current loaders.'
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to remove d3d11.dll and install the VR files...')
            Remove-Item -LiteralPath $obsolete -Force
        }
        $keep=@(Get-PCVRFileContractPreservedPaths -Contract (Get-PCVRFileContract -Id 'mgs2-pcvr'))
        $replacements=@(Get-ChildItem -LiteralPath $stage -Recurse -File | ForEach-Object {$_.FullName.Substring($stage.Length+1)})
        $copy={ [void](Install-OwnedModPayload -SourceRoot $stage -GameRoot $Root -Identity $Profile.Id -KeepExistingRelativePaths $keep -ReplaceChangedOwnedRelativePaths $replacements -ProgressLabel 'Installing MGS2 VR and MGSHDFix') }.GetNewClosure()
        & $copy
        $required+=('.pcvrhub_'+$Profile.Id+'_ownership.csv')
        Write-Host '  In the MGSHDFix Config Tool, choose Save and Exit to generate its settings. For 4K choose 3840 x 2160.'
        Write-Host '  In the Steam game launcher set Internal Resolution and Internal Upscaling to Default / Original.'
        Write-Host '  Close the configuration tool when done. Existing calibration and favourites are kept.'
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open the MGSHDFix Config Tool...')
        Invoke-PCVRNovember26Native -App (Join-Path $Root 'plugins\MGSHDFix Config Tool.exe') -WorkingDirectory (Join-Path $Root 'plugins')
        if(-not [IO.File]::Exists((Join-Path $Root 'plugins\MGSHDFix.settings'))){
            throw 'MGSHDFix settings were not saved. Choose Retry, open the Config Tool, then use Save and Exit. The settings are generated by that tool and are not expected in the downloaded ZIP.'
        }
        $version=$archive.Tag
        [IO.File]::WriteAllText((Join-Path $Root '.pcvrhub_mgshdfix_version'),[string]$fix.Tag)
    } else {
        $app=Join-Path $expanded ([string]([char]0x0423)+[char]0x0421+[char]0x0422+[char]0x0410+[char]0x041D+[char]0x041E+[char]0x0412+[char]0x0418+[char]0x0422+[char]0x042C+' VR-'+[char]0x041C+[char]0x041E+[char]0x0414+[char]0x042B+'.exe')
        if (-not (Test-PublisherVrPe $app)) { throw 'The 3-in-1 ZIP does not contain its usable publisher installer.' }
        Write-Host '  NeuroLoc setup manages installation, original-file recovery, updates and removal.'
        Write-Host '  Use a separate clean game copy if another FEAR VR mod is installed in the same folder.' -ForegroundColor Yellow
        Write-Host '  [1] Only this game    [2] All compatible games you select in NeuroLoc setup    [Q] Cancel'
        do { $scope=([string](Read-Host 'Install scope [1]')).Trim() } until ($scope -in @('','1','2','Q','q'))
        if ($scope -in @('Q','q')) { throw 'Installation cancelled before opening the publisher setup.' }
        if ($scope -eq '2') { Write-Host '  Keep this game checked and select any other installed games you want to modify.' }
        else { Write-Host ('  Leave ONLY '+$Profile.Title+' checked. Clear the other two game checkboxes.') }
        $collection=if ($Profile.OriginalGameSteamSubdir -and (Split-Path -Leaf $Root) -ieq $Profile.OriginalGameSteamSubdir) { Split-Path -Parent $Root } else { $Root }
        Write-Host '  Choose GOG or Steam, select the game/collection folder below, confirm it, then INSTALL SELECTED.'
        Write-Host ('  '+$collection) -ForegroundColor Cyan
        Write-Host '  Close the publisher installer after it reports completion. The Hub scans installed games after setup.'
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open NeuroLoc setup...')
        $recordPath=Join-Path $Root 'fearvr-installation.json'
        $previousWriteTicks=if([IO.File]::Exists($recordPath)){(Get-Item -LiteralPath $recordPath).LastWriteTimeUtc.Ticks}else{[long]-1}
        $siblings=@(foreach($id in $Profile.PostInstallRefreshIds) {
            $sibling=Get-PCVRPublisherArchiveProfile $id
            $target=if($sibling.OriginalGameSteamSubdir){Join-Path $collection $sibling.OriginalGameSteamSubdir}else{$collection}
            if(-not (Test-PublisherVRGame @{Base=$sibling.BaseGameProofFiles} $target)){continue}
            $previous=Get-Item -LiteralPath (Join-Path $target 'fearvr-installation.json') -ErrorAction SilentlyContinue
            @{Game=$sibling;Root=$target;Ticks=if($previous){$previous.LastWriteTimeUtc.Ticks}else{[long]-1}}
        })
        Invoke-PCVRNovember26Native -App $app -WorkingDirectory $expanded
        foreach($candidate in $siblings) {
            try {
                $sibling=$candidate.Game
                $target=$candidate.Root
                $siblingVersion=Get-PCVRNeuroLocVersion -Root $target -Bundle $expanded -Exe $sibling.GameExe -PreviousWriteTicks $candidate.Ticks
                if(-not $siblingVersion){continue}
                $siblingContract=New-PCVRInstallerContract -Id $sibling.Id -GameName $sibling.Title -Acquisition GitHub -AntivirusNotice `
                    -RequiredInstalledFileGroups @(Get-PCVRNovember26Required $sibling) -ReleasePageUrl $sibling.DownloadUrl
                $siblingFolder=Join-Path (Split-Path -Parent $InstallerFolder) $sibling.ReadmeDir
                $originStatus=$env:PCVR_HUB_INSTALL_STATUS_PATH
                try {
                    $env:PCVR_HUB_INSTALL_STATUS_PATH=''
                    [void](Complete-PCVRInstallTransaction -Contract $siblingContract -GameDir $target -Version $siblingVersion -InstalledPathReceiptPaths @((Join-Path $siblingFolder '.installed_path')))
                } finally { $env:PCVR_HUB_INSTALL_STATUS_PATH=$originStatus }
                [void](Save-HubRememberedGameFolder -GameId $sibling.Id -Title $sibling.Title -GameDir $target)
                Write-Host ('  [OK] '+$sibling.Title+' '+$siblingVersion+' installed.') -ForegroundColor Green
            } catch { Write-Verbose $_.Exception.Message }
        }
        $version=Get-PCVRNeuroLocVersion -Root $Root -Bundle $expanded -Exe $Profile.GameExe -PreviousWriteTicks $previousWriteTicks
        if (-not $version) { throw 'No installed NeuroLoc version was found in the selected game folder. Setup may have closed without installing; retry and check the selected folder.' }
        $copy={
            Write-Host '  Repeat the same selection in NeuroLoc setup, then close its window.'
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to reopen NeuroLoc setup...')
            Invoke-PCVRNovember26Native -App $app -WorkingDirectory $expanded
        }.GetNewClosure()
    }
    $paths=@($required | ForEach-Object { Join-Path $Root $_ })
    foreach ($phase in @('after-publisher')) {
        foreach ($path in $paths) { Write-PCVRFileCheckResult -Path $path -Present ([IO.File]::Exists($path)) -Phase $phase }
    }
    if (@($paths|Where-Object {-not [IO.File]::Exists($_)}).Count) { throw 'Required VR files are missing. Check the selected folder, publisher output and write permissions; retry is available.' }
    if (-not (Confirm-PlacedFilesSurvive -Paths $paths -GameDir $Root -Recopy $copy -NoClear)) { throw 'Required VR files remain missing.' }
    foreach ($path in $paths) { Write-PCVRFileCheckResult -Path $path -Present ([IO.File]::Exists($path)) -Phase 'after-survival' }
    [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $Root -Version $version -InstalledPathReceiptPaths @((Join-Path $InstallerFolder '.installed_path')))
    Write-Host ('  [OK] '+$Profile.Title+' '+$version+' installed.') -ForegroundColor Green
    Write-Host '  Start your OpenXR runtime, then choose Start in VR in the Hub.'
    if (-not $isMgs) { Write-Host '  Select VR in the dedicated launcher. The Hub scans installed games when this setup closes.' }
    Write-Host ''
    Write-Host ('  '+$Profile.Quip) -ForegroundColor Magenta
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
}

function Invoke-PCVRNovember26Setup([string]$Id,[string]$InstallerFolder,[string]$GameDir,[switch]$Uninstall,[switch]$HubConfirmed) {
    $profile=Get-PCVRPublisherArchiveProfile $Id
    while ($true) {
        $work=$null
        try {
            if (-not $Uninstall) { Show-PCVRInstallerHeading -Title $profile.Title }
            if ($profile.Description) { Write-Host ('  '+$profile.Description) }
            Show-AntivirusNotice -Compact
            Write-Host ('  '+$profile.Notice)
            if ($Id -ne 'mgs2-pcvr' -and -not $GameDir -and [IO.Path]::DirectorySeparatorChar -eq '\') {
                # GOG Galaxy can put the whole collection on any drive. Reuse
                # the registered collection root rather than guessing its name.
                foreach ($hive in @('HKLM:\SOFTWARE\WOW6432Node\GOG.com\Games','HKLM:\SOFTWARE\GOG.com\Games')) {
                    foreach ($key in @(Get-ChildItem -LiteralPath $hive -ErrorAction SilentlyContinue)) {
                        $registered=(Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction SilentlyContinue).path
                        if ($registered -and [IO.File]::Exists((Join-Path $registered 'FEAR.exe'))) {
                            $candidate=if($profile.OriginalGameSteamSubdir){Join-Path $registered $profile.OriginalGameSteamSubdir}else{$registered}
                            $profile.ArchiveGamePaths=@($profile.ArchiveGamePaths)+@($candidate)
                        }
                    }
                }
            }
            if (-not $GameDir) { $GameDir=Get-PCVRArchiveGameFolder $profile }
            if (-not $GameDir -or $GameDir -eq 'skip') { throw 'Game selection cancelled.' }
            $proof=@{Base=$profile.BaseGameProofFiles}
            if (-not (Test-PublisherVRGame $proof $GameDir)) { throw 'The selected folder is missing the required original game files.' }
            foreach ($name in @($profile.GameExe,$profile.LaunchExe)) {
                if (Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($name)) -ErrorAction SilentlyContinue) { throw 'Close the game and its VR launcher before continuing.' }
            }
            Write-Host ('  [OK] Game folder: '+$GameDir) -ForegroundColor Green
            if ($Uninstall) {
                if (-not $HubConfirmed) { [void](Wait-PCVRExplicitEnter -Message 'Press Enter to remove this VR mod...') }
                if ($Id -eq 'mgs2-pcvr') { [void](Uninstall-OwnedModPayload -GameRoot $GameDir -Identity $Id) }
                else {
                    $app=Join-Path $GameDir ('УДАЛИТЬ VR-МОД.exe')
                    if (-not (Test-PublisherVrPe $app)) { throw 'The publisher uninstaller is missing. Reinstall or repair NeuroLoc setup before removal.' }
                    Write-Host '  Confirm removal in NeuroLoc uninstaller. Saves and third-party plugins are preserved by its removal plan.'
                    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open the publisher uninstaller...')
                    Invoke-PCVRNovember26Native -App $app -WorkingDirectory $GameDir
                    if ([IO.File]::Exists((Join-Path $GameDir $profile.ModFile))) { throw 'The VR launcher is still installed; removal was not confirmed.' }
                }
                foreach ($file in @('.pcvrhub_version','.pcvrhub_mgshdfix_version')) { $p=Join-Path $GameDir $file; if ([IO.File]::Exists($p)) { Remove-Item -LiteralPath $p -Force } }
                $p=Join-Path $InstallerFolder '.installed_path';if([IO.File]::Exists($p)){Remove-Item -LiteralPath $p -Force}
                Write-Host '  [OK] VR mod removed.' -ForegroundColor Green
                Write-Host ('  '+$profile.Quip) -ForegroundColor Magenta
                [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
                return
            }
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to prepare the VR package and its required components...')
            $work=New-PCVRInstallerTempSession -BasePath ([IO.Path]::GetTempPath())
            Invoke-PCVRNovember26Install $profile $GameDir $InstallerFolder $work
            return
        } catch {
            if ($env:PCVR_HUB_TEST_MODE -eq '1') { throw }
            [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId $Id -InstallerFolder $InstallerFolder -RecoveryPageUrl $profile.DownloadUrl)
            $GameDir=''
        } finally {
            if ($work -and [IO.Directory]::Exists($work)) {
                $prefix=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar
                if ([IO.Path]::GetFullPath($work).StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
            }
        }
    }
}
