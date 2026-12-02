param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PublisherArchiveSetup.ps1')
while ($true) {
    try {
        Invoke-PCVRPublisherArchiveSetup -Id 'mgs4-pcvr' -InstallerFolder $PSScriptRoot -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed
        break
    } catch {
        if ($Uninstall -or $env:PCVR_HUB_TEST_MODE -eq '1') { throw }
        [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId 'mgs4-pcvr' -InstallerFolder $PSScriptRoot -RecoveryPageUrl 'https://github.com/Shiffo0/MGS4-PCVR/releases')
    }
}
