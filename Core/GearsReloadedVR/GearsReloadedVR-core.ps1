param([string]$GameDir)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\DecemberPublisherVRSetup.ps1')
Invoke-PCVRDecemberPublisherSetup -Id 'gears-of-war-reloaded-vr' -InstallerFolder $PSScriptRoot -GameDir $GameDir
