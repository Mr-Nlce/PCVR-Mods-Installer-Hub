. (Join-Path $PSScriptRoot 'InstallerFoundation.ps1')
. (Join-Path $PSScriptRoot 'RomStorage.ps1')
. (Join-Path $PSScriptRoot 'OwnedModFiles.ps1')
. (Join-Path $PSScriptRoot 'PublisherInteractiveVRSetup.ps1')

function Get-MetroidPrime2RequiredFiles {
    return @('PrimedGunEchoes.exe','metroid_prime2_port.exe','Qt6Core.dll','Qt6Gui.dll','Qt6Widgets.dll','Qt6Svg.dll','platforms\qwindows.dll','webgpu_dawn.dll','dxcompiler.dll','dxil.dll')
}
function Get-MetroidPrime2Folder([string]$GameDir,[switch]$Prompt) {
    $default=Join-Path $env:LOCALAPPDATA 'PCVR Games\Metroid Prime 2 VR'
    if(-not $GameDir){$GameDir=Get-PCVRRememberedGameFolder -GameId 'metroid-prime-2-vr' -ProbeFiles @('PrimedGunEchoes.exe')}
    if(-not $GameDir -and $Prompt){
        Write-Host ('  Default: '+$default) -ForegroundColor Cyan
        $GameDir=Read-Host 'Installation folder, existing PrimedGunEchoes.exe, or Enter for default'
    }
    if([string]::IsNullOrWhiteSpace($GameDir)){$GameDir=$default}
    $GameDir=ConvertTo-PCVRCanonicalUserPath $GameDir
    if([IO.File]::Exists($GameDir)){
        if([IO.Path]::GetFileName($GameDir) -ine 'PrimedGunEchoes.exe'){throw 'Choose the Echoes launcher or its folder, not a game disc or Prime 1 executable.'}
        $GameDir=[IO.Path]::GetDirectoryName($GameDir)
    }
    if(-not [IO.Path]::IsPathRooted($GameDir)){throw 'Choose a full installation folder path.'}
    $GameDir=[IO.Path]::GetFullPath($GameDir)
    if([IO.File]::Exists((Join-Path $GameDir 'PrimedGun.exe')) -or [IO.File]::Exists((Join-Path $GameDir 'metroid_prime_port.exe'))){throw 'This folder belongs to Metroid Prime 1. Choose a separate folder for Echoes.'}
    return $GameDir
}
function Test-MetroidPrime2Files([string]$Root,[string]$Phase) {
    $missing=@()
    foreach($file in Get-MetroidPrime2RequiredFiles){
        $path=Join-Path $Root $file
        $present=[IO.File]::Exists($path)
        Write-PCVRFileCheckResult -Path $path -Present $present -Phase $Phase -DisplayName $file
        if(-not $present){$missing+=$file}
    }
    return $missing
}
function Invoke-MetroidPrime2Setup([string]$InstallerFolder,[string]$GameDir='') {
    $id='metroid-prime-2-vr'
    $profile=Get-PCVRPublisherArchiveProfile $id
    Show-PCVRInstallerHeading -Title $profile.Title
    Write-Host '  PrimedGun Echoes' -ForegroundColor Gray
    Write-Host '  Native OpenXR; Windows releases and prereleases update automatically.'
    Write-Host '  Your own Echoes disc is required. No game data is downloaded.' -ForegroundColor Yellow
    Write-Host '  USA G2ME01 revision 0 is recommended; PAL and Trilogy are experimental.'
    Write-Host '  Install separately from Prime 1. Both games keep their own saves.'
    Show-AntivirusNotice -Compact
    [void](Wait-PCVRExplicitEnter -Message 'After reading this, press Enter to choose the Echoes folder...')
    $folder=Get-MetroidPrime2Folder -GameDir $GameDir -Prompt
    if(Get-Process -Name 'PrimedGunEchoes','metroid_prime2_port' -ErrorAction SilentlyContinue){throw 'Close PrimedGun Echoes and its game before updating.'}
    Write-Host ('  Installation folder: '+$folder) -ForegroundColor Cyan
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to download the current Windows x64 release...')
    $work=New-PCVRInstallerTempSession -BasePath ([IO.Path]::GetTempPath())
    try {
        $archive=Get-PCVRPublisherZip $profile $work
        $stage=Find-PublisherVRPayload (Expand-PublisherVRArchive $archive (Join-Path $work 'package')) 'PrimedGunEchoes.exe'
        if(@(Test-MetroidPrime2Files $stage 'package').Count){throw 'Choose the complete Windows-x64 ZIP. Required Echoes runtime files are missing.'}
        # Publisher/user data is never taken into the runtime ownership plan.
        $skip=@(Get-ChildItem -LiteralPath $stage -Recurse -File | Where-Object {
            $relative=$_.FullName.Substring($stage.Length+1)
            $relative -match '^(?i:user|ROM|roms|game)([\\/]|$)|(^|[\\/])\.pcvrhub|(?i)\.(iso|gcm|rvz|wia|gcz|ciso|wbfs)$'
        } | ForEach-Object {$_.FullName.Substring($stage.Length+1)})
        $replace=@(Get-ChildItem -LiteralPath $stage -Recurse -File | ForEach-Object {$_.FullName.Substring($stage.Length+1)})
        [void][IO.Directory]::CreateDirectory($folder)
        if(-not(Test-InstallerTargetWritable -TargetPath $folder)){throw ('Cannot write to '+$folder+'. Choose a writable folder or correct its permissions.')}
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to install the complete Echoes runtime; user data stays in place...')
        $copy={
            [void](Install-OwnedModPayload -SourceRoot $stage -GameRoot $folder -Identity $id -SkipRelativePaths $skip -ReplaceChangedOwnedRelativePaths $replace -NoOriginalBackup -ProgressLabel 'Installing PrimedGun Echoes')
        }
        & $copy
        [void](Test-MetroidPrime2Files $folder 'after-copy')
        Confirm-PCVRPublisherSetupFiles @((Get-MetroidPrime2RequiredFiles)|ForEach-Object {Join-Path $folder $_}) $folder $copy
        if(@(Test-MetroidPrime2Files $folder 'before-commit').Count){throw 'Required Echoes runtime files are missing; installation was not confirmed.'}
        $contract=New-PCVRInstallerContract -Id $id -GameName $profile.Title -Acquisition GitHub -AntivirusNotice -ReleasePageUrl $profile.DownloadUrl -RequiredInstalledFileGroups ((Get-MetroidPrime2RequiredFiles)+@('.pcvrhub_metroid-prime-2-vr_ownership.csv'))
        [void](Request-PCVRPublisherRomStorage -GameId 'metroid-prime-2-vr' -GameRoot $folder)
        [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $folder -Version $archive.Tag -InstalledPathReceiptPaths @((Join-Path $InstallerFolder '.installed_path')) -Route Current)
        Write-Host '  [OK] Echoes runtime installed.' -ForegroundColor Green
        Write-Host '  If your disc still needs to be selected, Install in the Hub opens the Echoes launcher.'
        Write-Host '  In PrimedGun Echoes: Select Game -> your own Echoes disc image.'
        Write-Host '  Start your OpenXR runtime. Port Config -> Enable VR -> Save Settings -> Play.'
        Write-Host '  After selecting the disc, refresh/scan in the Hub to confirm VR Ready.'
        Write-Host '  Settings, memory cards and saves stay in the user folder. Prime 1 saves cannot transfer.'
        Write-Host ''
        Write-Host ('  '+$profile.Quip) -ForegroundColor Magenta
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
    } finally { Remove-PCVRInstallerTempSession -Path $work }
}
function Invoke-MetroidPrime2Uninstall([string]$InstallerFolder,[string]$GameDir='',[switch]$HubConfirmed) {
    $folder=Get-MetroidPrime2Folder -GameDir $GameDir
    if(-not [IO.File]::Exists((Join-Path $folder '.pcvrhub_metroid-prime-2-vr_ownership.csv'))){throw 'This Echoes folder has no Hub ownership record. No files were removed.'}
    if(Get-Process -Name 'PrimedGunEchoes','metroid_prime2_port' -ErrorAction SilentlyContinue){throw 'Close Echoes and its launcher before removing the runtime.'}
    if(-not $HubConfirmed){[void](Wait-PCVRExplicitEnter -Message 'Press Enter to remove unchanged Hub-owned Echoes runtime files; discs and user data remain...')}
    [void](Uninstall-OwnedModPayload -GameRoot $folder -Identity 'metroid-prime-2-vr')
    foreach($path in @((Join-Path $folder '.pcvrhub_version'),(Join-Path $InstallerFolder '.installed_path'),(Join-Path $InstallerFolder '.installed_version'))){if([IO.File]::Exists($path)){Remove-Item -LiteralPath $path -Force}}
    . (Join-Path $PSScriptRoot 'HubState.ps1')
    $game=@{Id='metroid-prime-2-vr';Title='Metroid Prime 2: Echoes VR'}
    foreach($name in @('installed_version','installed_path','located_vr_root')){Reset-PersistentGameStateValue -Game $game -Name $name}
    Write-Host '  [OK] Echoes runtime removed. Discs, saves, settings and Prime 1 remain.' -ForegroundColor Green
}
