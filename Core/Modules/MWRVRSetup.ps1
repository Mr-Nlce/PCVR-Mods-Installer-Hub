. (Join-Path $PSScriptRoot 'LateNovemberVRSetup.ps1')

function Invoke-PCVRMWRSetup([string]$InstallerFolder,[string]$GameDir,[switch]$Uninstall,[switch]$HubConfirmed) {
    $ErrorActionPreference='Stop'
    $id='modern-warfare-remastered-vr'
    $profile=Get-PCVRPublisherArchiveProfile $id
    while($true) {
        $work=$null;$report=$null
        try {
            Write-Host '  Modern Warfare Remastered VR - lesan0622 / Sian' -ForegroundColor Cyan
            Write-Host '  Campaign only; Steam is the publisher-tested edition. This is an early beta.'
            Show-AntivirusNotice -Compact
            $report=Start-PCVRInstallerTestReport -InstallerId $id -GameTitle $profile.Title -ModName $profile.Mod -InstallerFolder $InstallerFolder
            if($GameDir){$root=Resolve-PCVRGameInstallRoot -GameId $id -Path $GameDir}
            else{$root=Get-PCVRArchiveGameFolder $profile}
            if(-not(Test-PublisherVRGame @{Base=$profile.BaseGameProofFiles} $root)) {throw 'Choose the Modern Warfare Remastered folder containing h1_sp64_ship.exe, or drop that EXE. This is not the original Call of Duty 4 or MW2 Remastered.'}
            if(Get-Process -Name @('overlord','h1_sp64_ship') -ErrorAction SilentlyContinue){throw 'Close Modern Warfare Remastered and its VR launcher before continuing.'}
            [void](Save-HubRememberedGameFolder -GameId $id -Title $profile.Title -GameDir $root -ProbeFiles $profile.BaseGameProofFiles -UserSelected)
            Add-PCVRInstallerTestReportTarget -Session $report -Path $root -GameDir $root -Route 'Default'
            Write-Host ('  Game folder: '+$root)
            $receipt=Join-Path $InstallerFolder '.installed_path'
            $version=''
            if($Uninstall){
                if(-not $HubConfirmed){[void](Wait-PCVRExplicitEnter -Message 'Press Enter to remove Hub-installed MWR VR files; saves and personal settings are kept...')}
                Remove-PCVRLatePayload -Root $root -Id $id
                foreach($path in @($receipt,(Join-Path $InstallerFolder '.installed_version'),(Join-Path $root '.pcvrhub_version'))){if([IO.File]::Exists($path)){Remove-Item -LiteralPath $path -Force}}
                foreach($name in @('installed_path','installed_version')){Reset-PersistentGameStateValue -Game $profile -Name $name}
                Write-Host '  [OK] MWR VR removed. Original game, saves and personal settings are kept.' -ForegroundColor Green
            }else{
                Write-Host '  The complete official ZIP is installed beside the original game. No original game files are downloaded.'
                Write-Host '  Start in VR opens the MWR launcher. Start SteamVR first, connect controllers, then choose Singleplayer.'
                Write-Host '  The launcher needs Microsoft Edge WebView2 Runtime. If it cannot open, the game page links the official runtime download.'
                [void](Wait-PCVRExplicitEnter -Message 'Press Enter to download and install the current MWR VR package...')
                $work=New-PCVRInstallerTempSession -BasePath ([IO.Path]::GetTempPath())
                $archive=Get-PCVRLatePackage $profile $work
                $expanded=Expand-PublisherVRArchive $archive (Join-Path $work 'package')
                $stage=Find-PCVRLatePayload $expanded 'overlord.exe'
                $required=@($profile.VrInstallEvidence)
                foreach($file in $required){if(-not [IO.File]::Exists((Join-Path $stage $file))){throw ('Publisher archive is missing required MWR VR file: '+$file)}}
                # Generic publisher documentation may share a name with a game's
                # own files. Preserve such pre-existing unowned documents.
                $ownership=Join-Path $root ('.pcvrhub_'+$id+'_ownership.csv')
                $owned=@();if([IO.File]::Exists($ownership)){$owned=@([IO.File]::ReadAllText($ownership)|ConvertFrom-Csv|ForEach-Object RelativePath)}
                foreach($name in @('LICENSE','THIRD_PARTY_NOTICES.md','Release-Notes.md')){
                    $source=Join-Path $stage $name
                    if([IO.File]::Exists((Join-Path $root $name)) -and $owned -notcontains $name -and [IO.File]::Exists($source)){
                        $notices=Join-Path $stage 'overlord-mwr\notices';[void][IO.Directory]::CreateDirectory($notices)
                        Copy-Item -LiteralPath $source -Destination (Join-Path $notices $name)
                        Remove-Item -LiteralPath $source -Force
                    }
                }
                $place={Install-PCVRLatePayload $profile $stage $root}.GetNewClosure()
                & $place
                $paths=@($required|ForEach-Object{Join-Path $root $_})
                foreach($path in $paths){Write-PCVRFileCheckResult -Path $path -Present ([IO.File]::Exists($path)) -Phase 'after-copy'}
                Confirm-PCVRPublisherSetupFiles -Paths $paths -Folder $root -Retry $place
                $contract=New-PCVRInstallerContract -Id $id -GameName $profile.Title -Acquisition GitHub -RequiredInstalledFileGroups $required -ReleasePageUrl $profile.DownloadUrl -AntivirusNotice
                $version=[string]$archive.Tag
                [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $root -Version $version -Route 'Default' -InstalledPathReceiptPaths @($receipt) -InstalledVersionReceiptPaths @((Join-Path $InstallerFolder '.installed_version')))
                Write-Host ('  [OK] MWR VR '+$version+' installed. Use Start in VR, then Singleplayer in the launcher.') -ForegroundColor Green
                Write-Host '  For problems: focus the game and press Ctrl+Shift+F8 to create the publisher diagnostic ZIP. The game page links current known issues.'
            }
            $reportPath=Complete-PCVRInstallerTestReport -Session $report -Outcome Success -ModVersion $version
            Show-PCVRInstallerTestReportResult -ReportPath $reportPath
            Write-Host '  All ghillied up. Mind the holster.' -ForegroundColor Magenta
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
            return
        }catch{
            if($report -and -not $report.Completed){try{$reportPath=Complete-PCVRInstallerTestReport -Session $report -Outcome Failed -FailureMessage $_.Exception.Message;Show-PCVRInstallerTestReportResult -ReportPath $reportPath}catch{Write-Host ('  Test report: '+$_.Exception.Message)}}
            if($env:PCVR_HUB_TEST_MODE -eq '1'){throw}
            [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId $id -InstallerFolder $InstallerFolder -RecoveryPageUrl $profile.DownloadUrl)
            $GameDir=''
        }finally{if($work){Remove-PCVRInstallerTempSession -Path $work}}
    }
}
