param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PublisherArchiveSetup.ps1')
while ($true) {
    try {
        Invoke-PCVRPublisherArchiveSetup -Id 'twisted-tower-vr' -InstallerFolder $PSScriptRoot -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed
        break
    } catch {
        if ($Uninstall -or $env:PCVR_HUB_TEST_MODE -eq '1') { throw }
        [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId 'twisted-tower-vr' -InstallerFolder $PSScriptRoot -RecoveryPageUrl 'https://github.com/King-EJ/Twisted-Tower-VR-Mod/releases')
    }
}
