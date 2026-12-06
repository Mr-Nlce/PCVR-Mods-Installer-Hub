param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PublisherArchiveSetup.ps1')
if (-not $Uninstall) {
    Show-PCVRInstallerHeading -Title 'Uncharted: Legacy of Thieves VR'
    Write-Host '  [1] KHARVOX THIEF by CactusVRStudios - first-person motion controls'
    Write-Host '  [2] R.E.A.L. VR by Luke Ross - gamepad or keyboard and mouse'
    Write-Host '  Use separate game folders to keep both mods.'
    do { $choice = ([string](Read-Host 'Choose 1, 2 or Q [1]')).Trim() } until ($choice -in '', '1', '2', 'Q')
    if ($choice -eq 'Q') {
        $global:PCVRInstallerCancelled = $true
        return
    }
    if ($choice -eq '2') {
        & (Join-Path $PSScriptRoot '..\LukeRossVR\LukeRossVR-core.ps1') -GameTitle 'Uncharted: Legacy of Thieves VR' -GamePath $GameDir
        return
    }
}
Invoke-PCVRPublisherArchiveSetup -Id 'uncharted-kharvox-thief-vr' -InstallerFolder $PSScriptRoot -GameDir $GameDir `
    -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed -RequiredModFiles @('KHARVOX-THIEF\ThiefLauncher.exe')
