param([Parameter(Mandatory)][string]$GameDir,[switch]$HubConfirmed)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\InstallerFoundation.ps1')
$launcher = Join-Path $GameDir 'DyingLightVR_Launcher.exe'
$record = Join-Path $GameDir 'dlvr/launcher_installed.txt'
if (-not [IO.File]::Exists($record) -or -not [IO.File]::Exists($launcher) -or
    -not [IO.File]::Exists((Join-Path $GameDir 'DyingLightGame.exe'))) { throw 'No publisher installation was found in the selected Dying Light folder.' }
if (Get-Process -Name 'DyingLightGame','DyingLightVR_Launcher' -ErrorAction SilentlyContinue) { throw 'Close Dying Light and its VR launcher first.' }
if (-not $HubConfirmed) {
    Write-Host 'Open the official launcher, go to Support, then select Uninstall and confirm.'
    if ((Read-Host 'Press Enter to open the launcher, or type Q to cancel') -ne '') { return }
}
$personal=@{}
$dataFolder=Join-Path $GameDir 'dlvr'
foreach($file in @(Get-ChildItem -LiteralPath $dataFolder -Recurse -File -ErrorAction Stop)) {
    $relative=$file.FullName.Substring($dataFolder.TrimEnd('\','/').Length+1)
    if($relative -match '^(?i:stock|flat_off)[\\/]' -or $relative -ieq 'launcher_installed.txt'){continue}
    if($file.Extension -in @('.cfg','.ini','.toml','.json','.sav','.save','.profile','.dat','.txt')){
        $personal[$file.FullName]=[IO.File]::ReadAllBytes($file.FullName)
    }
}
try {
    $exitCode = Invoke-PCVRGuiPublisher -FilePath $launcher -WorkingDirectory $GameDir -Arguments ('--game-dir "{0}"' -f $GameDir)
} finally {
    # The publisher removes its whole dlvr directory. Personal settings are
    # user-owned even when stored there, and must survive the removal.
    if(-not [IO.File]::Exists($record)){
        foreach($path in $personal.Keys){
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
            [IO.File]::WriteAllBytes($path,$personal[$path])
        }
    }
}
if ($exitCode -ne 0) { throw "The publisher launcher exited with code $exitCode." }
if ([IO.File]::Exists($record)) { throw 'Dying Light VR remains installed. Open Support in the launcher, select Uninstall, confirm and close the launcher.' }
$version = Join-Path $GameDir '.pcvrhub_version'
if ([IO.File]::Exists($version)) { Remove-Item -LiteralPath $version -Force }
