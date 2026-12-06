. (Join-Path $PSScriptRoot 'PublisherInteractiveVRSetup.ps1')
. (Join-Path $PSScriptRoot 'PublisherGameHandoff.ps1')
. (Join-Path $PSScriptRoot 'HubState.ps1')
. (Join-Path $PSScriptRoot 'InstallerTestReport.ps1')

function Get-PCVRTwfcSetup([string]$Work, [bool]$Steam) {
    $manual=Get-PCVRRecoveryInput -PathType Leaf
    $setup=Join-Path $Work 'TWFC-Setup.exe'
    $tag=''
    if ($manual) {
        [void](Set-PCVRRecoveryInput '')
        Copy-Item -LiteralPath $manual -Destination $setup -Force
    } else {
        $pattern=if($Steam){'(?i)^TWFC-VR-Setup-Steam[.]exe$'}else{'(?i)^TWFC-VR-Setup[.]exe$'}
        Write-Host '  Checking GitHub for the current TWFC VR setup...' -ForegroundColor Cyan
        $release=Resolve-GitHubReleaseAsset -Repo 'liper76/TWFC-VR' -AssetPatterns @($pattern) -SkipReleasesWithoutMatchingAsset
        if (-not $release.Resolved) { throw 'The publisher setup could not be resolved. Retry or supply the official setup EXE.' }
        $result=Invoke-SafeDownload -Urls @($release.Url) -Destination $setup -Label 'TWFC VR Setup' -ManualUrl 'https://github.com/liper76/TWFC-VR/releases' -AllowSkip:$false -FunctionalPayloadOnly -DisableGitHubAssetReresolution
        if ([string]$result -notin @('True','ok','retry')) { throw 'The TWFC VR setup download did not complete.' }
        if ([string]$result -ne 'retry') { $tag=[string]$release.Tag }
    }
    if (-not (Test-PublisherVrPe $setup)) { throw 'Choose a usable Windows publisher setup EXE, not a web page or source archive.' }
    if (-not $tag) {
        $version=[Diagnostics.FileVersionInfo]::GetVersionInfo($setup).FileVersion
        $match=[regex]::Match([string]$version,'\d+\.\d+\.\d+(?:\.\d+)?')
        if ($match.Success) {
            $parsed=[version]$match.Value
            $tag=if($parsed.Revision -le 0){'v'+(@($parsed.Major,$parsed.Minor,$parsed.Build)-join '.')}else{'v'+$match.Value}
        }
        if (-not (Test-IsTrackableInstalledVersion $tag)) { $tag=Read-PCVRPublisherVersion }
    }
    return @{Path=$setup;Tag=$tag}
}

function global:Invoke-PCVRTwfcPublisher([string]$Setup,[string]$Game,[string]$Log,[switch]$Uninstall,[switch]$Elevated) {
    $action=if($Uninstall){'/uninstall'}else{'/install'}
    $arguments=$action+' "'+$Game+'" "/log:'+$Log+'"'
    if ($Elevated) {
        $p=Start-Process -FilePath $Setup -ArgumentList $arguments -WorkingDirectory ([IO.Path]::GetDirectoryName($Setup)) -Verb RunAs -PassThru -Wait
        $code=$p.ExitCode;$p.Dispose()
    } else {
        $si=[Diagnostics.ProcessStartInfo]::new();$si.FileName=$Setup;$si.Arguments=$arguments
        $si.WorkingDirectory=[IO.Path]::GetDirectoryName($Setup);$si.UseShellExecute=$false;$si.CreateNoWindow=$true
        $si.RedirectStandardOutput=$true;$si.RedirectStandardError=$true
        $p=[Diagnostics.Process]::new();$p.StartInfo=$si
        try {
            [void]$p.Start();$stdout=$p.StandardOutput.ReadToEndAsync();$stderr=$p.StandardError.ReadToEndAsync()
            $p.WaitForExit();$code=$p.ExitCode
            foreach($line in @(($stdout.GetAwaiter().GetResult()+$stderr.GetAwaiter().GetResult()) -split '\r?\n')) { if($line){Write-Host $line} }
        } finally { $p.Dispose() }
    }
    if ([IO.File]::Exists($Log)) { foreach($line in [IO.File]::ReadAllLines($Log)){Write-Host ('  '+$line)} }
    if ($code -ne 0) { throw "TWFC publisher setup exited with code $code. Check the publisher output above and the selected game folder." }
}

function Invoke-PCVRTransformersWFCSetup([string]$InstallerFolder,[string]$GameDir,[switch]$Uninstall,[switch]$HubConfirmed) {
    $ErrorActionPreference='Stop'
    $id='transformers-war-for-cybertron-vr'
    $profile=Get-PCVRPublisherArchiveProfile $id
    while ($true) {
        $work=$null;$report=$null
        try {
            Show-PCVRInstallerHeading -Title $profile.Title
            Write-Host '  VR mod by liper76' -ForegroundColor Gray
            Write-Host '  Use your own Windows Steam or retail game. The publisher creates a separate BinariesVR copy.'
            Write-Host '  Original Binaries, game data and saves are kept. Existing VR settings are kept.'
            Show-AntivirusNotice -Compact
            if (-not $GameDir) { $GameDir=Get-PCVRArchiveGameFolder $profile }
            else {
                $resolved=Resolve-PCVRGameInstallRoot -GameId $id -Path $GameDir
                if ($resolved) { $GameDir=$resolved }
            }
            if (-not (Test-PublisherVRGame @{Base=$profile.BaseGameProofFiles} $GameDir)) { throw 'Choose the installed game root containing Binaries\TWFC.exe, or drop that EXE.' }
            if (Get-Process -Name 'TWFC' -ErrorAction SilentlyContinue) { throw 'Close the original game and its VR copy before continuing.' }
            Write-Host ('  [OK] Game folder: '+$GameDir) -ForegroundColor Green
            [void](Save-HubRememberedGameFolder -GameId $id -Title $profile.Title -GameDir $GameDir -ProbeFiles $profile.BaseGameProofFiles -UserSelected)
            if(-not $Uninstall){
                Write-Host ('  VR installation folder: '+(Join-Path $GameDir 'BinariesVR')) -ForegroundColor Cyan
                if ($profile.UntestedInstaller) {
                    $report=Start-PCVRInstallerTestReport -InstallerId $id -GameTitle $profile.Title -ModName 'TWFC-VR' -InstallerFolder $InstallerFolder
                    Add-PCVRInstallerTestReportTarget -Session $report -Path (Join-Path $GameDir 'BinariesVR') -GameDir $GameDir -Route 'Default'
                }
            }
            $cache=Join-Path $GameDir 'PCVR-TWFCVR\PublisherSetup.exe'
            $receipt=Join-Path $InstallerFolder '.installed_path'
            $steam=($GameDir -match '(?i)[\\/]steamapps[\\/]common[\\/]') -or
                [IO.File]::Exists((Join-Path $GameDir 'Binaries\steam_api.dll')) -or [IO.File]::Exists((Join-Path $GameDir 'Binaries\Steam.dll'))
            $work=New-PCVRInstallerTempSession -BasePath ([IO.Path]::GetTempPath())
            Write-Host '  Setup may ask for Windows administrator permission if the selected folder is protected.'
            $question=if($Uninstall){'Press Enter to remove the publisher VR files (your VR settings are kept)...'}else{'Press Enter to download and install the current publisher VR setup...'}
            [void](Wait-PCVRExplicitEnter -Message $question)
            $archive=if($Uninstall -and (Test-PublisherVrPe $cache)){@{Path=$cache;Tag=''}}else{Get-PCVRTwfcSetup $work $steam}
            $publisherLog=Join-Path $work 'publisher.log'
            $run={ Invoke-PCVRTwfcPublisher -Setup $archive.Path -Game $GameDir -Log $publisherLog -Uninstall:$Uninstall -Elevated:(-not (Test-InstallerTargetWritable -TargetPath $GameDir)) }.GetNewClosure()
            if ($Uninstall) {
                $ini=Join-Path $GameDir 'BinariesVR\twfcvr.ini'
                $settings=if([IO.File]::Exists($ini)){[IO.File]::ReadAllBytes($ini)}else{$null}
                try { & $run } finally {
                    if ($null -ne $settings) { [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($ini));[IO.File]::WriteAllBytes($ini,$settings) }
                }
                if ([IO.File]::Exists((Join-Path $GameDir 'BinariesVR\xinput1_3.dll'))) { throw 'The publisher has not removed the VR mod. Retry the uninstaller.' }
                foreach($path in @($receipt,(Join-Path $GameDir '.pcvrhub_version'),$cache)) { if([IO.File]::Exists($path)){Remove-Item -LiteralPath $path -Force} }
                foreach($name in @('installed_path','installed_version')) { Reset-PersistentGameStateValue -Game $profile -Name $name }
                Write-Host '  [OK] VR mod removed. Original game and VR settings are kept.' -ForegroundColor Green
            } else {
                & $run
                $required=@($profile.VrInstallEvidence|Where-Object{$_ -ne '.pcvrhub_version'})
                if($steam){$required+=('BinariesVR\steam_appid.txt')}
                $paths=@($required|ForEach-Object{Join-Path $GameDir $_})
                foreach($path in $paths) { Write-PCVRFileCheckResult -Path $path -Present ([IO.File]::Exists($path)) -Phase 'after-copy' }
                Confirm-PCVRPublisherSetupFiles -Paths $paths -Folder $GameDir -Retry $run
                [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($cache))
                Copy-Item -LiteralPath $archive.Path -Destination $cache -Force
                $contract=New-PCVRInstallerContract -Id $id -GameName $profile.Title -Acquisition GitHub -RequiredInstalledFileGroups $required -ReleasePageUrl $profile.DownloadUrl -AntivirusNotice
                [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $GameDir -Version $archive.Tag -InstalledPathReceiptPaths @($receipt) -Route 'Default')
                Write-Host ('  [OK] TWFC VR '+$archive.Tag+' installed. Start your OpenXR runtime, then choose Start in VR.') -ForegroundColor Green
                if($steam){Write-Host '  Keep Steam open and logged in while playing the VR copy.'}
                if ($report) {
                    $reportPath=Complete-PCVRInstallerTestReport -Session $report -Outcome Success -ModVersion $archive.Tag
                    Show-PCVRInstallerTestReportResult -ReportPath $reportPath
                }
            }
            Write-Host ''
            Write-Host '  Autobots, transform and roll out!' -ForegroundColor Magenta
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
            return
        } catch {
            if($report -and -not $report.Completed){try{$reportPath=Complete-PCVRInstallerTestReport -Session $report -Outcome Failed -FailureMessage $_.Exception.Message;Show-PCVRInstallerTestReportResult -ReportPath $reportPath}catch{Write-Host ('  Test report: '+$_.Exception.Message) -ForegroundColor Yellow}}
            if($env:PCVR_HUB_TEST_MODE -eq '1'){throw}
            [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId $id -InstallerFolder $InstallerFolder -RecoveryPageUrl $profile.DownloadUrl)
            $GameDir=''
        } finally { if($work){Remove-PCVRInstallerTempSession -Path $work} }
    }
}
