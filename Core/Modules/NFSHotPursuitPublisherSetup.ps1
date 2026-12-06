. (Join-Path $PSScriptRoot 'PublisherInteractiveVRSetup.ps1')
. (Join-Path $PSScriptRoot 'PublisherGameHandoff.ps1')

function Invoke-NFSHotPursuitPublisherSetup([string]$InstallerFolder, [string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed) {
    $profile = Get-PCVRPublisherArchiveProfile 'nfs-hot-pursuit-remastered-vr'
    if (-not $Uninstall) { Show-PCVRInstallerHeading -Title $profile.Title }
    $folder = if ($GameDir) { [IO.Path]::GetFullPath($GameDir) } else { Get-PCVRArchiveGameFolder $profile }
    if (-not (Test-PublisherVRGame @{Base=$profile.BaseGameProofFiles} $folder)) {
        throw 'Choose the Steam Hot Pursuit Remastered folder containing NFS11Remastered.exe.'
    }
    if (Get-Process -Name 'NFS11Remastered','NFSHP_Remastered_VR_Launcher' -ErrorAction SilentlyContinue) {
        throw 'Close Hot Pursuit Remastered and its VR launcher before continuing.'
    }
    $manifest = Join-Path $folder 'NFSHPR_OpenXR_install.json'
    $launcher = Join-Path $folder $profile.LaunchExe
    $receipt = Join-Path $InstallerFolder '.installed_path'
    $stamp = Join-Path $folder '.pcvrhub_version'
    if ($Uninstall -and -not [IO.File]::Exists($manifest)) { throw 'The publisher installation record is missing.' }
    Write-Host "  Steam Hot Pursuit Remastered folder: $folder"
    Write-Host '  The publisher checks game compatibility.'
    Show-AntivirusNotice
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to get the Hot Pursuit Remastered VR setup from GitHub...')
    $work = New-PCVRInstallerTempSession -BasePath ([IO.Path]::GetTempPath())
    try {
        $setup = Join-Path $work 'NFSHotPursuitRemasteredVRSetup.exe'
        $manual = Get-PCVRRecoveryInput -PathType Leaf
        if ($manual) {
            [void](Set-PCVRRecoveryInput '')
            Copy-Item -LiteralPath $manual -Destination $setup
            if (-not $Uninstall) { $tag = Read-PCVRPublisherVersion }
        } else {
            $release = Resolve-GitHubReleaseAsset -Repo $profile.GithubRepo -AssetPatterns $profile.GithubReleaseAssetPatterns -IncludePrerelease:([bool]$profile.GithubPrerelease) -SkipReleasesWithoutMatchingAsset
            if (-not $release.Resolved) { throw 'The publisher setup was not found. Retry or supply the official Windows EXE.' }
            $download = Invoke-SafeDownload -Urls @($release.Url) -Destination $setup -Label $profile.Mod -ManualUrl $profile.DownloadUrl `
                -AllowSkip:$false -FunctionalPayloadOnly -DisableGitHubAssetReresolution
            if ([string]$download -notin @('True','ok','retry')) { throw 'The publisher setup could not be downloaded.' }
            if (-not $Uninstall) { $tag = if ([string]$download -eq 'retry') { Read-PCVRPublisherVersion } else { $release.Tag } }
        }
        if (-not (Test-PublisherVrPe $setup)) { throw 'Select a usable Windows setup executable.' }
        $action = if ($Uninstall) { 'Uninstall VR mod' } else { 'Install / Update' }
        $before = if ([IO.File]::Exists($manifest)) { [IO.File]::GetLastWriteTimeUtc($manifest) }
        $run = {
            Write-Host ''
            Write-Host "  In the publisher window, choose this game folder: $folder" -ForegroundColor Cyan
            Write-Host "  Click $action. Close the window after the publisher finishes."
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open the publisher setup. Windows may request administrator rights.')
            $process = Start-Process -FilePath $setup -WorkingDirectory $work -PassThru -Wait -ErrorAction Stop
            if ($null -eq $process.ExitCode -or $process.ExitCode -ne 0) {
                throw "Publisher setup exited with code $($process.ExitCode)."
            }
        }
        & $run
        if ($Uninstall) {
            if ([IO.File]::Exists($manifest) -or [IO.File]::Exists($launcher)) { throw 'The publisher has not removed the VR mod from this folder.' }
            foreach ($file in @($stamp,$receipt)) {
                if ([IO.File]::Exists($file)) { Remove-Item -LiteralPath $file }
            }
            Write-Host '  [OK] The publisher removed Hot Pursuit Remastered VR.'
            return
        }
        $files = @($profile.VrInstallEvidence | Where-Object { $_ -ne '.pcvrhub_version' })
        Confirm-PCVRPublisherSetupFiles @($files | ForEach-Object { Join-Path $folder $_ }) $folder $run
        if ($before -and [IO.File]::GetLastWriteTimeUtc($manifest) -le $before) {
            throw 'The publisher did not confirm an installation in the selected folder. Choose Install / Update in its window.'
        }
        $contract = New-PCVRInstallerContract -Id $profile.Id -GameName $profile.Title -Acquisition GitHub -RequiredInstalledFileGroups $files -ReleasePageUrl $profile.DownloadUrl -AntivirusNotice
        [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $folder -Version $tag -InstalledPathReceiptPaths @($receipt))
        Write-Host '  Start in VR opens the publisher launcher. Choose OPEN MOD, then Save and launch.'
        if ($profile.Quip) {
            Write-Host ''
            Write-Host ('  '+$profile.Quip) -ForegroundColor Magenta
        }
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
    } finally {
        Remove-PCVRInstallerTempSession -Path $work
    }
}
