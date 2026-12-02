param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PublisherArchiveSetup.ps1')
while ($true) {
    try {
        Invoke-PCVRPublisherArchiveSetup -Id 'nfsmw-2005-immersion-vr' -InstallerFolder $PSScriptRoot -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed
        break
    } catch {
        if ($Uninstall -or $env:PCVR_HUB_TEST_MODE -eq '1') { throw }
        [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId 'nfsmw-2005-immersion-vr' -InstallerFolder $PSScriptRoot -RecoveryPageUrl 'https://github.com/cook1e0/mw2005-immersion-pack/releases')
    }
}
