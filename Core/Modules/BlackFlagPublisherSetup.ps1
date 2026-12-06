. (Join-Path $PSScriptRoot 'PublisherArchiveSetup.ps1')

function Invoke-BlackFlagPublisherScript([string]$Path, [string]$GameDir, [string[]]$Options) {
    $modulePath = $env:PSModulePath
    try {
        # The embedded console may inherit a module path from another host.
        $env:PSModulePath = (Join-Path $PSHOME 'Modules') + [IO.Path]::PathSeparator + $modulePath
        $ErrorActionPreference = 'Continue'
        & (Join-Path $PSHOME 'powershell.exe') -NoLogo -NoProfile -ExecutionPolicy Bypass -File $Path -GameDir $GameDir -Yes @Options 2>&1 |
            ForEach-Object { Write-Host ([string]$_) }
        $exitCode = $LASTEXITCODE
    } finally { $env:PSModulePath = $modulePath }
    if ($exitCode -ne 0) { throw "Black Flag's publisher setup returned exit code $exitCode. See the preceding output and the installer log." }
}

function Invoke-BlackFlagVRSetup([string]$InstallerFolder, [string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed) {
    $ErrorActionPreference = 'Stop'
    $profile = Get-PCVRPublisherArchiveProfile 'assassins-creed-iv-black-flag-vr'
    if (-not $Uninstall) { Show-PCVRInstallerHeading -Title $profile.Title }
    $proof = @{Id=$profile.Id;Title=$profile.Title;Folder=$profile.SteamFolder;App=$profile.SteamId;Exe=$profile.GameExe;Base=$profile.BaseGameProofFiles}
    $receipt = Join-Path $InstallerFolder '.installed_path'
    if (-not $GameDir -and [IO.File]::Exists($receipt)) {
        $recorded = [IO.File]::ReadAllText($receipt).Trim()
        if (Test-PublisherVRGame $proof $recorded) { $GameDir = $recorded }
    }
    if (-not $GameDir) { $GameDir = Get-PCVRArchiveGameFolder $profile }
    $game = Get-PublisherVRGame $proof @{Game=$GameDir}
    if ($Uninstall) {
        if (-not $HubConfirmed) { [void](Wait-PCVRExplicitEnter -Message 'Press Enter to run the publisher uninstaller...') }
        Invoke-BlackFlagPublisherScript (Join-Path $game 'Uninstall-BlackFlagVR.ps1') $game @('-KeepSettings','-KeepShortcuts')
        foreach ($marker in $receipt,(Join-Path $game '.pcvrhub_version')) {
            if ([IO.File]::Exists($marker)) { [IO.File]::Delete($marker) }
        }
        return
    }

    Write-Host "  Installation folder: $game" -ForegroundColor Cyan
    Write-Host '  The publisher checks the Steam game build, preserves the original EXE if needed and moves conflicting graphics mods aside.'
    Show-AntivirusNotice
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to download the publisher package and run its setup...')
    $work = Join-Path ([IO.Path]::GetTempPath()) ('pcvr-blackflag-' + [guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($work)
    try {
        $archive = Get-PCVRPublisherZip $profile $work
        $package = Find-PublisherVRPayload (Expand-PublisherVRArchive $archive (Join-Path $work 'package')) $profile.ArchiveAnchor
        $installer = Join-Path $package 'Install-BlackFlagVR.ps1'
        $required = @('ac4vr.dll','version.dll','ac4vr\Launch-VR.ps1',"Assassin's Creed IV Black Flag VR.bat")
        $contract = New-PCVRInstallerContract -Id $profile.Id -GameName $profile.Title -Acquisition GitHub `
            -RequiredInstalledFileGroups $required -ReleasePageUrl $profile.DownloadUrl -AntivirusNotice
        $apply = { Invoke-BlackFlagPublisherScript $installer $game @('-NoShortcuts') }
        & $apply
        $paths = @($required | ForEach-Object { Join-Path $game $_ })
        foreach ($path in $paths) {
            Write-PCVRFileCheckResult -Path $path -Present ([IO.File]::Exists($path)) -Phase 'after-publisher-setup'
        }
        if (-not (Confirm-PlacedFilesSurvive -Paths $paths -GameDir $game -Recopy $apply -NoClear)) {
            throw 'Required Black Flag VR launch files are missing after publisher setup.'
        }
        [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $game -Version $archive.Tag -InstalledPathReceiptPaths @($receipt))
        Write-Host '  Start your OpenXR runtime and use Start in VR in the Hub.' -ForegroundColor Green
        Write-Host ''
        Write-Host ('  ' + $profile.Quip) -ForegroundColor Magenta
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
    } finally {
        $temp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
        if ([IO.Path]::GetFullPath($work).StartsWith($temp,[StringComparison]::OrdinalIgnoreCase)) {
            Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}
