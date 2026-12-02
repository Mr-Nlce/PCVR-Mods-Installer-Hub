param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PCVRPortablePublisherSetup.ps1')
while ($true) {
    try {
        Invoke-PCVRPortablePublisherSetup -Id 'time-crisis-2-vr' -InstallerFolder $PSScriptRoot -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed
        break
    } catch {
        if ($Uninstall -or $env:PCVR_HUB_TEST_MODE -eq '1') { throw }
        [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId 'time-crisis-2-vr' -InstallerFolder $PSScriptRoot -RecoveryPageUrl 'https://github.com/DR-89/time-crisis-2-vr/releases')
    }
}
