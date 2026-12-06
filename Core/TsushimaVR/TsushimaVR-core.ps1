param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\DecemberPublisherVRSetup.ps1')
Invoke-PCVRDecemberPublisherSetup -Id 'ghost-of-tsushima-tsushimavr' -InstallerFolder $PSScriptRoot `
    -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed
