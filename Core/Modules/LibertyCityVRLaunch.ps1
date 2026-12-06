$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'LibertyCityVRProof.ps1')
if(-not(Test-PCVRLibertyRuntime $PSScriptRoot)){throw 'Liberty City VR runtime or prepared game data is missing. Use Install / Repair.'}
$c=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'pcvrhub-liberty-launch.json'))|ConvertFrom-Json
$exe=Join-Path $c.App 'libertyvr-game.exe'
# The portable launcher selects its engine DLL. Older builds use a separate Upstate executable.
if((Get-PCVRLibertyRuntimeFiles $c.App) -contains 'libertyvr-pcvr.exe' -and [IO.File]::Exists((Join-Path $c.Data 'mods\upstate-liberty.enabled'))){
    $exe=Join-Path $c.App 'libertyvr-upstate.exe'
    $capability=Join-Path $c.App 'pcvr-mod-capabilities.txt'
    if(-not [IO.File]::Exists($exe) -or -not [IO.File]::Exists((Join-Path $c.Data 'mods\upstate-liberty\.lcvr-package.json')) -or -not [IO.File]::Exists($capability) -or [IO.File]::ReadAllLines($capability) -notcontains 'upstate-liberty/1'){
        throw 'Upstate Liberty is enabled but its engine or data is missing. Repair or disable it in Liberty City VR Setup.'
    }
}
$args='--game-data "'+$c.Data+'" --user-data "'+$c.User+'" --frames 0'
[void](Start-Process -FilePath $exe -ArgumentList $args -WorkingDirectory $c.Data -ErrorAction Stop)
