param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PublisherArchiveSetup.ps1')

if (-not $Uninstall) {
    Show-PCVRInstallerHeading -Title 'Kingdom Come: Deliverance II VR'
    Write-Host '  [1] KCD2VR by mikulasdump - motion controls and a VR menu'
    Write-Host '  [2] R.E.A.L. VR by Luke Ross - gamepad or keyboard and mouse'
    Write-Host '  Use separate game folders to keep both mods.'
    do { $choice = ([string](Read-Host 'Choose 1, 2 or Q [1]')).Trim() } until ($choice -in '', '1', '2', 'Q')
    if ($choice -eq 'Q') {
        $global:PCVRInstallerCancelled = $true
        return
    }
    if ($choice -eq '2') {
        & (Join-Path $PSScriptRoot '..\LukeRossVR\LukeRossVR-core.ps1') -GameTitle 'Kingdom Come: Deliverance II VR' -GamePath $GameDir
        return
    }
}

function Get-KCD2Archive($Profile, [string]$Work) {
    $path = Join-Path $Work 'kcd2vr.zip'
    $manual = Get-PCVRRecoveryInput -PathType Leaf
    $release = Resolve-GitHubReleaseAsset -Repo $Profile.GithubRepo -AssetPatterns $Profile.GithubReleaseAssetPatterns `
        -TagOrder published -SkipReleasesWithoutMatchingAsset
    $version = Get-PCVRGitHubSelectedAssetTimestamp -Release $release
    if ($manual) {
        [void](Set-PCVRRecoveryInput '')
        Copy-Item -LiteralPath $manual -Destination $path
        if (-not $release.Resolved -or [IO.Path]::GetFileName($manual) -cne $release.AssetName) { $version = '' }
    } else {
        if (-not $release.Resolved) { throw 'GitHub has no matching KCD2VR package. Retry or supply the official full ZIP.' }
        $status = Invoke-SafeDownload -Urls @($release.Url) -Destination $path -Label 'KCD2VR' -ManualUrl $Profile.DownloadUrl `
            -AllowSkip:$false -FunctionalPayloadOnly -DisableGitHubAssetReresolution
        if ([string]$status -notin @('True','ok','retry')) { throw 'The KCD2VR package was not downloaded.' }
        if ([string]$status -eq 'retry') { $version = '' }
    }
    if (-not $version) {
        Write-Host '  The selected asset has no verified upload timestamp. Enter its GitHub asset upload time in UTC if known.' -ForegroundColor Yellow
        do {
            $version = ([string](Read-Host 'UTC upload time (YYYY-MM-DDTHH:MM:SSZ), or Q to cancel')).Trim()
            if (-not $version -or $version -ieq 'Q') { throw 'Setup cancelled before writing files.' }
        } until ($version -match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$')
    }
    return @{Path=$path; Tag=$version}
}

function Get-KCD2Stage($Profile, $Archive, [string]$Work, [string]$Game) {
    $expanded = Expand-PublisherVRArchive $Archive (Join-Path $Work 'package')
    $package = Find-PublisherVRPayload $expanded $Profile.ArchiveAnchor
    $bin = 'Bin\Win64MasterMasterSteamPGO'
    $from = Join-Path $package $bin
    if (-not [IO.File]::Exists((Join-Path $from 'dinput8.dll'))) {
        $from = $package
    }
    if (-not [IO.File]::Exists((Join-Path $from 'dinput8.dll'))) {
        throw 'The full KCD2VR archive must contain dinput8.dll and Mods\KCD2VR. Download the combined release package.'
    }
    $stage = Join-Path $Work 'payload'
    $target = Join-Path $stage $bin
    [void][IO.Directory]::CreateDirectory($target)
    Copy-Item -LiteralPath (Join-Path $from 'dinput8.dll') -Destination $target
    $config = Join-Path $from 'KCD2VR.ini'
    if ([IO.File]::Exists($config)) { Copy-Item -LiteralPath $config -Destination $target }
    $mods = Join-Path $stage 'Mods'
    [void][IO.Directory]::CreateDirectory($mods)
    Copy-Item -LiteralPath (Join-Path $package 'Mods\KCD2VR') -Destination $mods -Recurse
    return $stage
}

if (-not $Uninstall) {
    Write-Host '  KCD2VR by mikulasdump. Use the Steam game and connect your OpenXR headset before starting.' -ForegroundColor Cyan
    Write-Host '  On first launch, use the KCD2VR desktop setup to select your headset, controls and graphics. Save and restart the game.'
    Write-Host '  Change resolution in KCD2VR Setup, since applying the game graphics menu can crash VR.' -ForegroundColor Yellow
}
if ($GameDir) {
    $selected = Resolve-PCVRGameInstallRoot -GameId 'kingdom-come-deliverance-ii-kcd2vr' -Path $GameDir
    if ($selected) { $GameDir = $selected }
}
Invoke-PCVRPublisherArchiveSetup -Id 'kingdom-come-deliverance-ii-kcd2vr' -InstallerFolder $PSScriptRoot -GameDir $GameDir `
    -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed -AcquireArchive ${function:Get-KCD2Archive} -PrepareStage ${function:Get-KCD2Stage} `
    -Acquisition GitHub -RequiredModFiles @('Bin\Win64MasterMasterSteamPGO\dinput8.dll','Mods\KCD2VR\Data\KCD2VR.pak')
