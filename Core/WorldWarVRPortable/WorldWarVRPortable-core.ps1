param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PCVRPortablePublisherSetup.ps1')
while ($true) {
    try {
        Invoke-PCVRPortablePublisherSetup -Id 'world-at-war-worldwarvr' -InstallerFolder $PSScriptRoot -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed
        break
    } catch {
        if ($Uninstall -or $env:PCVR_HUB_TEST_MODE -eq '1') { throw }
        [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId 'world-at-war-worldwarvr' -InstallerFolder $PSScriptRoot -RecoveryPageUrl 'https://github.com/jplakon/WorldWarVR/releases')
    }
}
