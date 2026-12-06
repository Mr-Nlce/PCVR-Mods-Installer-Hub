$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../Modules/PublisherGameHandoff.ps1')
. (Join-Path $PSScriptRoot '../Utils/GameDetection.ps1')

$repo = 'bymodify-ux/Dying-Light-VR'
$page = "https://github.com/$repo/releases"
$env:PCVR_HUB_RECOVERY_PAGE = $page
$launcher = 'DyingLightVR_Launcher.exe'
$base = @('DyingLightGame.exe','DW/Data0.pak')
$record = 'dlvr/launcher_installed.txt'
$vrFiles = @('LibOVRRT64_1.dll','xinput1_3.dll','DW/Data3.pak','amd_fidelityfx_loader_dx12.dll','amd_fidelityfx_upscaler_dx12.dll')
$contract = New-PCVRInstallerContract -Id 'dying-light-vr' -GameName 'Dying Light VR' -Acquisition GitHub `
    -Routes @('Current') -AntivirusNotice -ReleasePageUrl $page -RequiredInstalledFileGroups @($base + $vrFiles + @($launcher,$record))

function Get-DyingLightGameFolder {
    $candidate = Get-PCVRRememberedGameFolder -GameId 'dying-light-vr' -ProbeFiles $base
    if (-not $candidate) { $candidate = Find-SteamGameFolder -AppId '239140' -SteamFolderNames @('Dying Light') -ProbeExe $base[0] -HubGameId 'dying-light-vr' }
    if (-not $candidate) { $candidate = Get-EpicGameInstall -AppName 'Dying Light' -FolderName 'DyingLight' -ExeName $base[0] }
    while ($true) {
        if ($candidate -and [IO.File]::Exists($candidate)) { $candidate = Split-Path -Parent $candidate }
        if ($candidate -and -not @($base | Where-Object { -not [IO.File]::Exists((Join-PathLexical $candidate $_)) }).Count) {
            return [IO.Path]::GetFullPath($candidate)
        }
        if ($candidate) { Write-Host '  Choose the folder containing DyingLightGame.exe and DW/Data0.pak.' -ForegroundColor Yellow }
        $candidate = ('' + (Read-Host '  Drop or paste your Steam or Epic Dying Light folder, or enter Q to cancel')).Trim().Trim('"',"'")
        if (-not $candidate -or $candidate -ieq 'Q') { return }
    }
}

function Open-DyingLightPublisher([string]$App,[string]$GameDir) {
    $exitCode = Invoke-PCVRGuiPublisher -FilePath $App -WorkingDirectory $GameDir -Arguments ('--game-dir "{0}"' -f $GameDir)
    if ($exitCode -ne 0) { throw "The Dying Light VR launcher exited with code $exitCode." }
}

function Get-DyingLightInstalledVersion([string]$GameDir) {
    $path = Join-Path $GameDir $record
    if (-not [IO.File]::Exists($path)) { return }
    $text = [IO.File]::ReadAllText($path)
    if ($text -match '(?m)^mode=vr\s*$' -and $text -match '(?m)^release=(v?[0-9]+(?:\.[0-9]+)+)\s*$') { return $Matches[1] }
}

Write-Host '  DYING LIGHT VR' -ForegroundColor Cyan
Write-Host '  Requires the original Dying Light on Steam or Epic and an active OpenXR runtime.'
Write-Host '  The official launcher installs the mod, updates it, and switches between VR and flatscreen.'
Show-AntivirusNotice -Compact

$work = $null
try {
    $game = Get-DyingLightGameFolder
    if (-not $game) { return }
    if (Get-ChildItem -LiteralPath $game -Filter 'goggame-*.info' -File -ErrorAction SilentlyContinue) {
        throw 'Choose your Steam or Epic copy. The publisher does not support GOG builds of Dying Light VR.'
    }
    foreach ($protected in @($env:ProgramFiles,${env:ProgramFiles(x86)},$env:ProgramW6432) | Where-Object { $_ }) {
        if ($game.StartsWith($protected.TrimEnd('\') + '\',[StringComparison]::OrdinalIgnoreCase)) {
            throw 'The official launcher requires the game outside Program Files. Move the game with Steam or Epic, then run this setup again.'
        }
    }
    if (Get-Process -Name 'DyingLightGame','DyingLightVR_Launcher' -ErrorAction SilentlyContinue) { throw 'Close Dying Light and its VR launcher, then retry.' }
    if (-not (Test-InstallerTargetWritable -TargetPath $game)) { throw "The game folder is not writable: $game" }
    Write-Host ''
    Write-Host "  Game folder: $game"
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to download the official Dying Light VR launcher from GitHub...')
    $work = New-PCVRInstallerTempSession -BasePath ([IO.Path]::GetTempPath())
    $source = Get-PublisherVrApp -Work $work -Repo $repo -Pattern '^DyingLightVR_Launcher\.exe$' -TagOrder published
    $app = Join-Path $game $launcher
    Copy-Item -LiteralPath $source -Destination $app -Force

    Write-Host ''
    Write-Host '  In the launcher, choose Check for updates, then Install or Update.'
    Write-Host '  Select VR if the launcher shows Flatscreen. Close the launcher when it is finished.'
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open the Dying Light VR launcher...')
    Open-DyingLightPublisher -App $app -GameDir $game

    $version = Get-DyingLightInstalledVersion $game
    if (-not $version) { throw 'The publisher launcher did not complete a VR installation in the selected folder. Use Install or Update and select VR in the launcher.' }
    $paths = @($vrFiles + @($app,$record) | ForEach-Object { if ([IO.Path]::IsPathRooted($_)) { $_ } else { Join-Path $game $_ } })
    foreach ($path in $paths) { Write-PCVRFileCheckResult -Path $path -Present ([IO.File]::Exists($path)) -Phase 'after-publisher' }
    $retry = { Open-DyingLightPublisher -App $app -GameDir $game }
    if (-not (Confirm-PlacedFilesSurvive -Paths $paths -GameDir $game -Recopy $retry -NoClear)) { throw 'Required VR files are missing. Use Repair in the official launcher and check the selected game folder.' }
    $version = Get-DyingLightInstalledVersion $game
    if (-not $version) { throw 'The launcher no longer reports VR mode.' }
    [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $game -Version $version -Route Current `
        -InstalledPathReceiptPaths @((Join-Path $PSScriptRoot '.installed_path')))
    Write-Host "  [OK] Dying Light VR $version confirmed. Choose Start in VR in the Hub, then Launch in VR in the publisher window." -ForegroundColor Green
    Write-Host ''
    Write-Host '  Good night, good luck. Mind the gap between rooftops.' -ForegroundColor Magenta
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
} finally {
    if ($work) { Remove-PCVRInstallerTempSession -Path $work }
}
