param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PublisherArchiveSetup.ps1')
. (Join-Path $PSScriptRoot '..\Modules\PublisherGameHandoff.ps1')

function Get-DarkArisenVRStage($Profile, $Archive, [string]$Work, [string]$Game) {
    $distribution = Get-PCVRPublisherInstallStage $Profile $Archive $Work $Game
    $stage = Join-Path $distribution 'manual_install'
    $launcher = @(Get-ChildItem -LiteralPath $distribution -Filter 'DragonsDogmaVR-Launcher*.exe' -File)
    if ($launcher.Count -eq 1 -and (Test-PublisherVrPe $launcher[0].FullName)) {
        Copy-Item -LiteralPath $launcher[0].FullName -Destination (Join-Path $stage 'DragonsDogmaVR-Launcher.exe')
        $licenses = Join-Path $distribution 'licenses'
        if ([IO.Directory]::Exists($licenses)) {
            Copy-Item -LiteralPath $licenses -Destination (Join-Path $stage 'DragonsDogmaVR-licenses') -Recurse
        }
    }
    return $stage
}

$fixture = Get-PublisherVRTestContext
if (-not $GameDir -and $fixture) { $GameDir = [string]$fixture.Game }
function Get-DarkArisenVRArchive($Profile, [string]$Work) {
    $fixture = Get-PublisherVRTestContext
    if (-not $fixture) { return Get-PCVRPublisherZip $Profile $Work }
    return Get-PublisherVRArchive -Repo $Profile.GithubRepo -Patterns $Profile.GithubReleaseAssetPatterns `
        -Label 'Dragon''s Dogma: Dark Arisen VR' -Work $Work -Test $fixture -TestKey 'DDDA'
}
function Confirm-DarkArisenPreparation($Profile, [string]$Folder) {
    Confirm-PCVRPublisherGamePreparation -Profile $Profile -Folder $Folder -Steps @(
        'In the regular game, open Graphics options.'
        'Set Screen Mode to Windowed, V-Sync to Off, and Frame Rate to Variable.'
        'Keep View Range at Farthest. Apply the settings and close the game.'
    ) -CanStartFlat {
        param($Root)
        if (-not [IO.File]::Exists((Join-Path $Root 'd3d9.dll'))) { return $true }
        $ini = Join-Path $Root 'ddda_vr.ini'
        [IO.File]::Exists($ini) -and [IO.File]::ReadAllText($ini) -match '(?im)^\s*XR\s*=\s*0\s*(?:[;#].*)?$'
    }
}
Invoke-PCVRPublisherArchiveSetup -Id 'dragons-dogma-dark-arisen-vr' -InstallerFolder $PSScriptRoot -GameDir $GameDir `
    -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed -AcquireArchive ${function:Get-DarkArisenVRArchive} `
    -BeforeInstall ${function:Confirm-DarkArisenPreparation} `
    -PrepareStage ${function:Get-DarkArisenVRStage} `
    -RequiredModFiles @('d3d9.dll', 'openxr_loader.dll')
