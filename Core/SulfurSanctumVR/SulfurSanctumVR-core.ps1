param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PublisherArchiveSetup.ps1')

function Get-SanctumStage($Profile, $Archive, [string]$Work, [string]$Game) {
    $expanded = Expand-PublisherVRArchive $Archive (Join-Path $Work 'package')
    $package = Find-PublisherVRPayload $expanded $Profile.ArchiveAnchor
    $stage = Join-Path $Work 'payload'
    $parts = @(
        'BepInEx\plugins\SulfurVR',
        'Sulfur_Data\Plugins\x86_64',
        'Sulfur_Data\StreamingAssets\SteamVR',
        'Sulfur_Data\UnitySubsystems\XRSDKOpenVR'
    )
    $loaderPaths = @('BepInEx\core\BepInEx.dll','BepInEx\core\BepInEx.Preloader.dll','winhttp.dll','doorstop_config.ini')
    $workingLoader = -not @($loaderPaths | Where-Object { -not [IO.File]::Exists((Join-Path $Game $_)) }).Count
    $manifest = Join-Path $Game $Profile.UninstallProbeFile
    $ownsLoader = [IO.File]::Exists($manifest) -and @(
        Import-Csv -LiteralPath $manifest | Where-Object { $_.RelativePath -eq 'winhttp.dll' -or $_.RelativePath -like 'BepInEx\core\*' }
    ).Count
    if (-not $workingLoader -or $ownsLoader) {
        $parts += @('BepInEx\core','winhttp.dll','doorstop_config.ini','.doorstop_version')
    }
    foreach ($part in $parts) {
        $source = Join-Path $package $part
        if (-not (Test-Path -LiteralPath $source)) { continue }
        $destination = Join-Path $stage $part
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination))
        Copy-Item -LiteralPath $source -Destination $destination -Recurse
    }
    return $stage
}

if (-not $Uninstall) {
    Write-Host '  Sanctum VR by NathanKneT adds motion controls through SteamVR.' -ForegroundColor Cyan
    Write-Host '  Start SteamVR before SULFUR. Without SteamVR, the game opens in flat mode.'
    Write-Host '  The publisher tested PS VR2. The Controls page opens on the first VR launch.'
}
if ($GameDir) {
    $selected = Resolve-PCVRGameInstallRoot -GameId 'sulfur-sanctum-vr' -Path $GameDir
    if ($selected) { $GameDir = $selected }
}
$setup = @{
    Id = 'sulfur-sanctum-vr'
    InstallerFolder = $PSScriptRoot
    GameDir = $GameDir
    Uninstall = $Uninstall
    HubConfirmed = $HubConfirmed
    PrepareStage = ${function:Get-SanctumStage}
    Acquisition = 'GitHub'
    RequiredModFiles = @('BepInEx\plugins\SulfurVR\SulfurVR.dll','Sulfur_Data\Plugins\x86_64\XRSDKOpenVR.dll')
}
Invoke-PCVRPublisherArchiveSetup @setup
