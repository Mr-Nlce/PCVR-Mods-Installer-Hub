param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PublisherArchiveSetup.ps1')

function Get-GranblueVRArchive($Profile, [string]$Work) {
    $fixture = Get-PublisherVRTestContext
    if (-not $fixture) { return Get-PCVRPublisherZip $Profile $Work }
    return Get-PublisherVRArchive -Repo $Profile.GithubRepo -Patterns $Profile.GithubReleaseAssetPatterns `
        -Label 'Granblue VR' -Work $Work -Test $fixture -TestKey 'Granblue'
}

$fixture = Get-PublisherVRTestContext
if (-not $GameDir -and $fixture) { $GameDir = [string]$fixture.Game }
Invoke-PCVRPublisherArchiveSetup -Id 'granblue-fantasy-relink-vr' -InstallerFolder $PSScriptRoot `
    -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed -AcquireArchive ${function:Get-GranblueVRArchive} `
    -RequiredModFiles @('dinput8.dll')
