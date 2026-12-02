param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PCVRGamePublisherHandoff.ps1')
while ($true) {
    try {
        Invoke-PCVRGamePublisherHandoff -Id 'bf2142-vr' -InstallerFolder $PSScriptRoot -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed
        break
    } catch {
        if ($Uninstall -or $env:PCVR_HUB_TEST_MODE -eq '1') { throw }
        [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId 'bf2142-vr' -InstallerFolder $PSScriptRoot -RecoveryPageUrl 'https://github.com/justiceofrip/BF2142VR/releases')
    }
}
