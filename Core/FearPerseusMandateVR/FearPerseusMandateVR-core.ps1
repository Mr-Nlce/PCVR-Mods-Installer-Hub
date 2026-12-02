param([string]$GameDir,[switch]$Uninstall,[switch]$HubConfirmed)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\Modules\November26VRSetup.ps1')
Invoke-PCVRNovember26Setup -Id 'fear-perseus-mandate-neuroloc-vr' -InstallerFolder $PSScriptRoot -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed
