param([string]$GameDir,[switch]$Uninstall,[switch]$HubConfirmed)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\Modules\DarkProjectVRSetup.ps1')
Invoke-PCVRDarkProjectSetup -Id 'thief-gold-darkproject-vr' -InstallerFolder $PSScriptRoot -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed
