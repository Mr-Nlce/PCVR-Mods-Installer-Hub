param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PublisherArchiveSetup.ps1')

function Get-AmalurVRArchive($Profile, [string]$Work) {
    $fixture = Get-PublisherVRTestContext
    if (-not $fixture) { return Get-PCVRPublisherZip $Profile $Work }
    return Get-PublisherVRArchive -Repo $Profile.GithubRepo -Patterns $Profile.GithubReleaseAssetPatterns `
        -Label 'Amalur VR' -Work $Work -Test $fixture -TestKey 'Amalur'
}

$fixture = Get-PublisherVRTestContext
if (-not $GameDir -and $fixture) { $GameDir = [string]$fixture.Game }
Invoke-PCVRPublisherArchiveSetup -Id 'kingdoms-of-amalur-re-reckoning-vr' -InstallerFolder $PSScriptRoot `
    -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed -AcquireArchive ${function:Get-AmalurVRArchive} `
    -RequiredModFiles @('dinput8.dll','AmalurVR_XrHost.exe')
