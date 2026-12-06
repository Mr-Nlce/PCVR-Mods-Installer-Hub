. (Join-Path $PSScriptRoot 'PublisherArchiveSetup.ps1')
. (Join-Path $PSScriptRoot 'RomStorage.ps1')

function Get-PCVRPublisherRequiredFiles($Profile, [string]$Folder) {
    return @($Profile.VrInstallEvidence | Where-Object { $_ -notlike '.pcvrhub_*' } |
        ForEach-Object { Join-Path $Folder $_ })
}

function Confirm-PCVRPublisherSetupFiles([string[]]$Paths, [string]$Folder, [scriptblock]$Retry) {
    foreach ($path in $Paths) {
        Write-PCVRFileCheckResult -Path $path -Present (Test-Path -LiteralPath $path -PathType Leaf) -Phase 'after-publisher'
    }
    if (@($Paths | Where-Object { -not (Test-Path -LiteralPath $_ -PathType Leaf) }).Count) {
        throw 'The publisher setup has not completed in the selected folder. Check its window or log, then retry.'
    }
    if (-not (Confirm-PlacedFilesSurvive -Paths $Paths -GameDir $Folder -Recopy $Retry -NoClear)) {
        throw 'Required publisher files are still missing.'
    }
    foreach ($path in $Paths) {
        Write-PCVRFileCheckResult -Path $path -Present (Test-Path -LiteralPath $path -PathType Leaf) -Phase 'after-survival'
    }
}

function Get-PCVRWakerTarget($Profile, [string]$GameDir) {
    if ($GameDir) { return [IO.Path]::GetFullPath($GameDir) }
    $remembered = Get-PCVRRememberedGameFolder -GameId $Profile.Id -ProbeFiles @('wind-waker-hd-vr.exe')
    $default = if ($remembered) { $remembered } else { Join-Path $env:LOCALAPPDATA 'PCVR Mods Installer Hub\Wind Waker HD VR' }
    Write-Host ''
    Write-Host ('  Proposed VR folder: '+$default)
    Write-Host '  Use a dedicated folder for the PC port. It holds the build, saves and settings.'
    $answer = Read-Host 'Drop a destination folder here, paste its path, or press Enter to use the suggested folder (Q cancels)'
    if ($null -eq $answer -or $answer.Trim() -ieq 'Q') { throw 'Setup cancelled.' }
    if ($answer.Trim()) { return [IO.Path]::GetFullPath((ConvertTo-PCVRCanonicalUserPath $answer)) }
    return $default
}

function Invoke-PCVRWakerSetup([string]$InstallerFolder, [string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed) {
    $ErrorActionPreference = 'Stop'
    $profile = Get-PCVRPublisherArchiveProfile 'wind-waker-hd-vr'
    if (-not $Uninstall) { Show-PCVRInstallerHeading -Title $profile.Title }
    $folder = Get-PCVRWakerTarget $profile $GameDir
    $receipt = Join-Path $InstallerFolder '.installed_path'
    $ownership = '.pcvrhub_wind-waker-hd-vr_ownership.csv'
    if (Get-Process -Name 'wind-waker-hd-vr','wwhd','wwhd-vr-launcher' -ErrorAction SilentlyContinue) {
        throw 'Close Wind Waker HD and its setup window before continuing.'
    }
    if ($Uninstall) {
        if (-not (Test-Path -LiteralPath (Join-Path $folder $ownership) -PathType Leaf)) { throw 'No Hub install record was found in this folder.' }
        if (-not $HubConfirmed) { [void](Wait-PCVRExplicitEnter -Message 'Press Enter to remove the Hub-installed launcher and build tools...') }
        [void](Uninstall-OwnedModPayload -GameRoot $folder -Identity $profile.Id)
        foreach ($name in @((Join-Path $folder '.pcvrhub_version'),$receipt)) {
            if (Test-Path -LiteralPath $name -PathType Leaf) { Remove-Item -LiteralPath $name -Force }
        }
        Write-Host '  [OK] Launcher and tools removed. Saves and game data are in the data folder.' -ForegroundColor Green
        return
    }
    Write-Host ('  Installation folder: '+$folder) -ForegroundColor Cyan
    Write-Host '  VR mode by VR-WakerHD (https://github.com/VR-WakerHD/)'
    Write-Host '  Have your own Wii U Wind Waker HD dump ready. The publisher wizard accepts a WUA, WUD/WUX or an extracted game folder.'
    Write-Host '  For WUD/WUX, have your own disc key and Wii U common key ready. The publisher wizard handles those files.'
    Write-Host '  First setup builds the game and may take several minutes. Follow its progress bar.'
    Show-AntivirusNotice
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to download the Windows VR package...')
    $work = Join-Path ([IO.Path]::GetTempPath()) ('pcvr-waker-'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($work)
    $snapshot = $null
    try {
        $archive = Get-PCVRPublisherZip $profile $work
        $package = Find-PublisherVRPayload (Expand-PublisherVRArchive $archive (Join-Path $work 'package')) $profile.ArchiveAnchor
        foreach ($name in @('portable.txt','sdk\manifest.json','sdk\runtime\wwhd-vr-launcher.exe','tools\installer\setup.py')) {
            if (-not (Test-Path -LiteralPath (Join-Path $package $name) -PathType Leaf)) { throw "The Windows release is missing $name." }
        }
        [void][IO.Directory]::CreateDirectory($folder)
        if (-not (Test-InstallerTargetWritable -TargetPath $folder)) { throw "Setup cannot write to $folder." }
        Write-Host '  Preparing the Windows VR application and build tools. This may take a few seconds...' -ForegroundColor Cyan
        $snapshot = Save-PCVRPublisherZipSnapshot -GameRoot $folder -Stage $package -Identity $profile.Id -SnapshotRoot (Join-Path $work 'rollback')
        [void](Request-PCVRPublisherRomStorage -GameId 'wind-waker-hd-vr' -GameRoot $folder)
        $setupPath = Join-Path $folder $profile.LaunchExe
        $replace = @(Get-ChildItem -LiteralPath $package -File -Recurse |
            ForEach-Object { $_.FullName.Substring($package.Length + 1) })
        $copy = {
            [void](Install-OwnedModPayload -SourceRoot $package -GameRoot $folder -Identity $profile.Id `
                -ReplaceChangedOwnedRelativePaths $replace -ProgressLabel 'Preparing Wind Waker HD VR')
        }
        & $copy
        $runWizard = {
            Write-Host ''
            Write-Host '  In the publisher wizard, choose your original game files and finish the build. Close the wizard at the end.'
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open Wind Waker HD setup...')
            Write-Host '  Waiting for Wind Waker HD setup. Follow the progress in its window.' -ForegroundColor Cyan
            $process = Start-Process -FilePath $setupPath -ArgumentList '--setup' -WorkingDirectory $folder -PassThru -Wait
            if ($process.ExitCode -ne 0) { throw "Wind Waker HD setup exited with code $($process.ExitCode)." }
        }
        & $runWizard
        $statePath = Join-Path $folder 'data\install.json'
        $state = if (Test-Path -LiteralPath $statePath -PathType Leaf) { Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json }
        $sdk = Get-Content -LiteralPath (Join-Path $folder 'sdk\manifest.json') -Raw | ConvertFrom-Json
        if (-not $state.version -or $state.version -ne $sdk.version) { throw 'The publisher wizard has not completed the build for this release.' }
        Confirm-PCVRPublisherSetupFiles (Get-PCVRPublisherRequiredFiles $profile $folder) $folder { & $copy; & $runWizard }
        $contract = New-PCVRInstallerContract -Id $profile.Id -GameName $profile.Title -Acquisition GitHub `
            -RequiredInstalledFileGroups @($profile.VrInstallEvidence | Where-Object { $_ -ne '.pcvrhub_version' }) `
            -ReleasePageUrl $profile.DownloadUrl -AntivirusNotice
        [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $folder -Version $archive.Tag -InstalledPathReceiptPaths @($receipt))
        $snapshot = $null
        Write-Host '  Start in VR opens the publisher launcher. Choose Play VR.' -ForegroundColor Green
        Write-Host ''
        Write-Host ('  '+$profile.Quip) -ForegroundColor Magenta
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
    } catch {
        if ($snapshot) { Restore-PCVRPublisherZipSnapshot -GameRoot $folder -Snapshot $snapshot }
        throw
    } finally {
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Invoke-PCVRMostWanted2012Setup([string]$InstallerFolder, [string]$GameDir, [switch]$Uninstall) {
    $ErrorActionPreference = 'Stop'
    $profile = Get-PCVRPublisherArchiveProfile 'nfsmw-2012-sqofer-vr'
    if (-not $Uninstall) { Show-PCVRInstallerHeading -Title $profile.Title }
    $proof = @{Id=$profile.Id; Title=$profile.Title; Folder=$profile.SteamFolder; Exe=$profile.GameExe; App=$profile.SteamId; Base=$profile.BaseGameProofFiles}
    $folder = Get-PublisherVRGame $proof $(if ($GameDir) { @{Game=$GameDir} })
    if (Get-Process -Name 'NFS13','MostWantedVR' -ErrorAction SilentlyContinue) { throw 'Close Most Wanted and its VR launcher before continuing.' }
    $action = if ($Uninstall) { 'Uninstall VR mod' } else { 'Install / Update' }
    if (-not $Uninstall) { Write-Host ('  Installation folder: '+$folder) -ForegroundColor Cyan }
    Write-Host '  This setup requires the Steam edition of Most Wanted (2012) with the supported NFS13.exe v1.5.0.0.'
    Write-Host '  The publisher setup checks executable compatibility. If required files disappear, the Hub offers targeted recovery.'
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to download the publisher setup...')
    $work = Join-Path ([IO.Path]::GetTempPath()) ('pcvr-nfsmw2012-'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($work)
    try {
        $setup = Join-Path $work 'MostWantedVR-Setup.exe'
        $manual = Get-PCVRRecoveryInput -PathType Leaf
        if ($manual) {
            [void](Set-PCVRRecoveryInput '')
            $tag = Read-PCVRPublisherVersion
            Copy-Item -LiteralPath $manual -Destination $setup
        } else {
            Write-Host '  Checking GitHub for the current Most Wanted VR setup...' -ForegroundColor Cyan
            $release = Resolve-GitHubReleaseAsset -Repo $profile.GithubRepo -AssetPatterns $profile.GithubReleaseAssetPatterns -SkipReleasesWithoutMatchingAsset -IncludePrerelease
            if (-not $release.Resolved) { throw 'The publisher setup could not be found. Retry or supply the downloaded setup EXE.' }
            $result = Invoke-SafeDownload -Urls @($release.Url) -Destination $setup -Label 'Most Wanted VR Setup' `
                -ManualUrl $profile.DownloadUrl -AllowSkip:$false -FunctionalPayloadOnly -DisableGitHubAssetReresolution
            if ([string]$result -notin @('True','ok','retry')) { throw 'The publisher setup could not be downloaded.' }
            $tag = if ([string]$result -eq 'retry') { Read-PCVRPublisherVersion } else { $release.Tag }
        }
        $stream = [IO.File]::OpenRead($setup)
        try { if ($stream.ReadByte() -ne 77 -or $stream.ReadByte() -ne 90) { throw 'The downloaded file is not a Windows setup executable.' } }
        finally { $stream.Dispose() }
        $paths = @(Get-PCVRPublisherRequiredFiles $profile $folder)
        $before = @(Get-Item -LiteralPath $paths -ErrorAction SilentlyContinue | Select-Object FullName, LastWriteTimeUtc, Length)
        $runSetup = {
            Write-Host ''
            Write-Host ('  In Game folder, select or paste: '+$folder) -ForegroundColor Cyan
            Write-Host ('  Click '+$action+'. Allow the publisher UAC prompt and close its window when done.')
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open Most Wanted VR Setup (Windows may ask for administrator rights)...')
            Write-Host '  Waiting for the publisher setup. Follow its status in the setup window.' -ForegroundColor Cyan
            $process = Start-Process -FilePath $setup -WorkingDirectory $work -PassThru -Wait
            if ($process.ExitCode -ne 0) { throw "Publisher setup exited with code $($process.ExitCode)." }
        }
        & $runSetup
        $receipt = Join-Path $InstallerFolder '.installed_path'
        if ($Uninstall) {
            if (Test-Path -LiteralPath (Join-Path $folder $profile.LaunchExe) -PathType Leaf) { throw 'The VR launcher is still installed in this game folder.' }
            foreach ($name in @((Join-Path $folder '.pcvrhub_version'),$receipt)) {
                if (Test-Path -LiteralPath $name -PathType Leaf) { Remove-Item -LiteralPath $name -Force }
            }
            Write-Host '  [OK] The publisher removed Most Wanted VR.' -ForegroundColor Green
            return
        }
        Confirm-PCVRPublisherSetupFiles $paths $folder $runSetup
        $stamp = Join-Path $folder '.pcvrhub_version'
        $previousTag = if (Test-Path -LiteralPath $stamp -PathType Leaf) { [IO.File]::ReadAllText($stamp).Trim() }
        if ($previousTag -ne $tag -and $before.Count -eq $paths.Count) {
            $after = @(Get-Item -LiteralPath $paths | Select-Object FullName, LastWriteTimeUtc, Length)
            if (-not (Compare-Object $before $after -Property FullName,LastWriteTimeUtc,Length)) {
                throw 'The selected folder still has the same VR files. Confirm Install / Update in the publisher setup.'
            }
        }
        $contract = New-PCVRInstallerContract -Id $profile.Id -GameName $profile.Title -Acquisition GitHub `
            -RequiredInstalledFileGroups @($profile.VrInstallEvidence | Where-Object { $_ -ne '.pcvrhub_version' }) `
            -ReleasePageUrl $profile.DownloadUrl -AntivirusNotice
        [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $folder -Version $tag -InstalledPathReceiptPaths @($receipt))
        Write-Host '  Start in VR opens the Most Wanted VR launcher. Connect the headset and choose Save and launch.' -ForegroundColor Green
        if ($profile.Quip) {
            Write-Host ''
            Write-Host ('  '+$profile.Quip) -ForegroundColor Magenta
        }
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
    } finally {
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    }
}
