param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PCVRGamePublisherHandoff.ps1')
while ($true) {
    try {
        Invoke-PCVRGamePublisherHandoff -Id 'batman-arkham-knight-vr' -InstallerFolder $PSScriptRoot -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed
        break
    } catch {
        if ($Uninstall -or $env:PCVR_HUB_TEST_MODE -eq '1') { throw }
        [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId 'batman-arkham-knight-vr' -InstallerFolder $PSScriptRoot -RecoveryPageUrl 'https://github.com/junglejuz/Batman-Arkham-Knight-VR/releases')
    }
}
