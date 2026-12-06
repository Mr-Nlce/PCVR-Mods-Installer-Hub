. (Join-Path $PSScriptRoot '..\Modules\PublisherGameHandoff.ps1')
. (Join-Path $PSScriptRoot 'FNVVR-profiles.ps1')

$script:MCassadorRepo = 'MCassador/FalloutNewVegas-VR'
$script:MCassadorAsset = '(?i)^(?=.*(?:fallout|new.?vegas))(?=.*(?:instalador|installer|setup)).+\.exe$'
$script:MCassadorPage = "https://github.com/$script:MCassadorRepo/releases"
$script:MCassadorGame = @{ Id='fallout-new-vegas-vr'; Title='Fallout: New Vegas VR' }
$script:MCassadorFiles = @('d3d9.dll','openvr_api.dll','opencomposite.ini','dxvk.conf','nvse_1_4.dll','nvse_steam_loader.dll','Data\NVSE\Plugins\FNVVR_Bridge.dll','Data\NVSE\Plugins\jip_nvse.dll','fnvvr\instalado.txt','fnvvr\versao.txt')

function New-MCassadorProfile([string]$PublisherGame,[string]$Destination) {
    $installed = Join-Path $PublisherGame 'fnvvr\instalado.txt'
    if (-not [IO.File]::Exists($installed)) { throw 'MCassador was not installed in the setup folder selected in Alterar.' }
    $paths = @([IO.File]::ReadAllLines($installed) | Where-Object { $_.Trim() }) + @('FalloutNV.exe','fnvvr\instalado.txt','fnvvr\vr_options.ini')
    foreach ($path in ($paths | Select-Object -Unique)) {
        $source = Join-OwnedRelativePath $PublisherGame $path
        if ([IO.File]::Exists($source)) {
            Copy-FNVProfileFile $source (Join-OwnedRelativePath $Destination $path)
        }
    }
    $missing = @($script:MCassadorFiles | Where-Object { -not [IO.File]::Exists((Join-Path $Destination $_)) })
    if ($missing.Count) { throw ('The publisher setup is incomplete. Required files: ' + ($missing -join ', ')) }
}

function Invoke-MCassadorSetup([switch]$Uninstall) {
    $receipt = Join-Path $PSScriptRoot '.installed_path_mcassador'
    $game = if ([IO.File]::Exists($receipt)) { [IO.File]::ReadAllText($receipt).Trim() } else {
        Find-SteamGameFolder -AppId '22380' -SteamFolderNames @('Fallout New Vegas') -ProbeExe 'FalloutNV.exe'
    }
    if (-not $game -or $game.Replace('\','/') -notmatch '(?i)/steamapps/common/' -or -not (Test-PCVRGameInstallProof -GameId $script:MCassadorGame.Id -Root $game)) {
        throw 'MCassador needs the Steam edition of Fallout: New Vegas. Install the game in Steam and run it once.'
    }
    if (Get-Process -Name 'FalloutNV','FalloutNV-VR-Instalador' -ErrorAction SilentlyContinue) { throw 'Close New Vegas and the publisher setup first.' }
    $profiles = Get-FNVProfiles $game
    $destination = Join-Path $profiles 'MCassador'
    if ($Uninstall) {
        if (-not [IO.Directory]::Exists($destination)) { throw 'The MCassador profile is missing.' }
        if ((Get-FNVActiveProfile $game) -eq 'MCassador') {
            $next = if ([IO.File]::Exists((Join-Path $game '.pcvrhub_fnvvr_ownership.csv'))) { 'Reborn' } else { 'Flat' }
            Set-FNVActiveProfile -GameRoot $game -Profile $next
        }
        foreach ($file in @(Get-FNVProfilePaths $destination)) {
            if ($file -match '(?i)vr_options\.ini$|(?:grip|hold)_adjust\.txt$') { continue }
            [IO.File]::Delete((Join-OwnedRelativePath $destination $file))
        }
        [IO.File]::Delete($receipt)
        [IO.File]::Delete((Join-Path $game '.pcvrhub_version_b'))
        Write-Host '  MCassador was removed. Reborn and the base game are available.'
        return
    }

    Write-Host '  The Hub will download the official MCassador installer.'
    Write-Host '  The publisher lists required components on the left, including xNVSE, JIP LN and the 4GB patch.'
    Write-Host '  Items on the right are optional or informational. If required files go missing, use installer recovery.'
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to get the MCassador setup from GitHub...')
    $work = New-PCVRInstallerTempSession -BasePath ([IO.Path]::GetTempPath())
    try {
        $setup = Get-PublisherVrApp -Work $work -Repo $script:MCassadorRepo -Pattern $script:MCassadorAsset
        $staging = Join-Path $work 'New Vegas - MCassador setup'
        [void][IO.Directory]::CreateDirectory($staging)
        foreach ($file in @('FalloutNV.exe','Fallout_default.ini')) {
            Copy-FNVProfileFile (Join-Path $game $file) (Join-Path $staging $file)
        }
        Write-Host ''
        Write-Host '  In the publisher window, choose Alterar (Change) and paste this setup folder:'
        Write-Host "  $staging" -ForegroundColor Cyan
        Write-Host '  Click Instalar (Install). When setup finishes, close the publisher window and return here.'
        Write-Host '  Use the Hub to start the mod after setup.'
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to copy the setup folder and open the installer. Windows may ask for permission.')
        try { Set-Clipboard -Value $staging -ErrorAction Stop } catch { Write-Host '  The path is displayed above.' }
        $process = Start-Process -FilePath $setup -WorkingDirectory $work -PassThru -Wait -ErrorAction Stop
        if ($null -eq $process.ExitCode -or $process.ExitCode -ne 0) { throw "Publisher setup exited with code $($process.ExitCode)." }

        $pack = Join-Path $work 'profile'
        New-MCassadorProfile -PublisherGame $staging -Destination $pack
        $version = [IO.File]::ReadAllText((Join-Path $pack 'fnvvr\versao.txt')).Trim()
        if (-not (Test-IsTrackableInstalledVersion $version)) { throw 'The publisher did not report an installed version.' }
        if ((Get-FNVActiveProfile $game) -eq 'MCassador') { Set-FNVActiveProfile -GameRoot $game -Profile Flat }
        [void][IO.Directory]::CreateDirectory($profiles)
        $previous = Join-Path $profiles ('MCassador-previous-' + [guid]::NewGuid().ToString('N'))
        if ([IO.Directory]::Exists($destination)) { [IO.Directory]::Move($destination,$previous) }
        try {
            foreach ($path in @(Get-FNVProfilePaths $pack)) {
                $candidate = Join-OwnedRelativePath $previous $path
                $source = if ($path -match '(?i)vr_options\.ini$|(?:grip|hold)_adjust\.txt$' -and [IO.File]::Exists($candidate)) { $candidate } else { Join-OwnedRelativePath $pack $path }
                Copy-FNVProfileFile $source (Join-OwnedRelativePath $destination $path)
            }
            $relative = '_vrmods\NewVegas\MCassador\'
            $required = @($script:MCassadorFiles | ForEach-Object { $relative + $_ })
            $contract = New-PCVRInstallerContract -Id $script:MCassadorGame.Id -GameName 'MCassador' -Acquisition GitHub -AntivirusNotice -ReleasePageUrl $script:MCassadorPage -RequiredInstalledFileGroups $required
            [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $game -Version $version -Route ModB -VersionSlot Secondary -InstalledPathReceiptPaths @($receipt))
        } catch {
            if ([IO.Directory]::Exists($destination)) { Remove-Item -LiteralPath $destination -Recurse -Force }
            if ([IO.Directory]::Exists($previous)) { [IO.Directory]::Move($previous,$destination) }
            throw
        }
        if ([IO.Directory]::Exists($previous)) { Remove-Item -LiteralPath $previous -Recurse -Force }
        Write-Host '  Connect your headset, then choose MCassador on the New Vegas tile. The Hub will activate that profile.'
        Write-Host ''
        Write-Host '  The Mojave has room for two ways to see it.' -ForegroundColor Magenta
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to return to the Hub...')
    } finally {
        Remove-PCVRInstallerTempSession -Path $work
    }
}
