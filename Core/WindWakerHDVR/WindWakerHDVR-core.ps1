param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PublisherInteractiveVRSetup.ps1')
while ($true) {
    try {
        Invoke-PCVRWakerSetup -InstallerFolder $PSScriptRoot -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed
        break
    } catch {
        if ($Uninstall -or $env:PCVR_HUB_TEST_MODE -eq '1') { throw }
        [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId 'wind-waker-hd-vr' -InstallerFolder $PSScriptRoot -RecoveryPageUrl 'https://github.com/VR-WakerHD/VR-WakerHD/releases')
    }
}
