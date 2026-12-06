. (Join-Path $PSScriptRoot 'PublisherInteractiveVRSetup.ps1')

function Test-PCVRGT2Discs([string]$Folder) {
    return (Test-Path -LiteralPath (Join-Path $Folder 'arcade\disc.raw2352') -PathType Leaf) -or
           (Test-Path -LiteralPath (Join-Path $Folder 'simulation\disc.raw2352') -PathType Leaf)
}

function Initialize-PCVRGT2Disc($Package, [string]$Folder) {
    $runtime = Join-Path $Folder 'runtime'
    if (Test-PCVRGT2Discs $runtime) {
        foreach ($name in @('gt2game.exe','gt2install.exe','openxr_loader.dll')) {
            Copy-Item -LiteralPath (Join-Path $Package "tools\$name") -Destination (Join-Path $runtime $name) -Force
        }
        return
    }
    Write-Host '  Use your own supported Gran Turismo 2 PS1 disc. A BIN with its matching CUE keeps the raw sectors.'
    $disc = ConvertTo-PCVRCanonicalUserPath (Read-Host 'Drop your BIN or CUE, or paste its full path')
    if (-not $disc -or [IO.Path]::GetExtension($disc) -notin @('.bin','.cue','.img','.iso') -or
        -not (Test-Path -LiteralPath $disc -PathType Leaf)) { throw 'Choose a readable game disc image.' }
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to import this disc with the publisher installer...')
    Write-Host '  Importing the disc. The publisher prints progress while it works.' -ForegroundColor Cyan
    & (Join-Path $Package 'scripts\install-player.ps1') -DiscImage @($disc) -Target PCVR -InstallDir $runtime -HdMedia Original -NoBios
    if (-not (Test-PCVRGT2Discs $runtime)) { throw 'Disc import did not produce a playable Arcade or Simulation disc.' }
}

function Test-PCVRBloodRushDump([string]$Folder) {
    return $Folder -and
        (Test-Path -LiteralPath (Join-Path $Folder 'eboot.bin') -PathType Leaf) -and
        (Test-Path -LiteralPath (Join-Path $Folder 'sce_sys\param.sfo') -PathType Leaf)
}

function Initialize-PCVRBloodRushDump([string]$Folder) {
    $destination = Join-Path $Folder 'games\CUSA02350'
    if (Test-PCVRBloodRushDump $destination) { return }
    Write-Host '  Supply your own extracted PS4 Until Dawn: Rush of Blood dump (CUSA02350).'
    Write-Host '  Choose the folder with eboot.bin and sce_sys. Copying the game can take several minutes.'
    $answer = Read-Host 'Drop an extracted dump folder, or press Enter to use the publisher PKG importer'
    if ($null -eq $answer) { throw 'Game import was cancelled.' }
    if (-not $answer.Trim()) {
        Write-Host '  In BloodRush, add your own base game PKG and any matching update. Choose Unpack and close the launcher after import.'
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open the BloodRush launcher...')
        $process = Start-Process -FilePath (Join-Path $Folder 'BloodRush.exe') -WorkingDirectory $Folder -PassThru -Wait
        if ($process.ExitCode -ne 0 -or -not (Test-PCVRBloodRushDump $destination)) { throw 'The publisher did not complete the game import.' }
        return
    }
    $source = ConvertTo-PCVRCanonicalUserPath $answer
    if (-not (Test-PCVRBloodRushDump $source)) { throw 'The extracted game folder must contain eboot.bin and sce_sys\param.sfo.' }
    if (Test-Path -LiteralPath $destination) { throw 'The destination already contains a partial game dump. Choose an empty VR setup folder or finish that dump.' }
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to copy your own dump into the BloodRush games folder...')
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $destination))
    Write-Host '  Copying your game dump...' -ForegroundColor Cyan
    $staging = "$destination.copying"
    if (Test-Path -LiteralPath $staging) { throw "A partial copy exists at $staging. Move it aside, then retry." }
    Copy-Item -LiteralPath $source -Destination $staging -Recurse
    if (-not (Test-PCVRBloodRushDump $staging)) { throw 'The copied game data is incomplete.' }
    Move-Item -LiteralPath $staging -Destination $destination
}

function Invoke-PCVRPortablePublisherSetup([string]$Id, [string]$InstallerFolder, [string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed) {
    $ErrorActionPreference = 'Stop'
    $p = Get-PCVRPublisherArchiveProfile $Id
    if (-not $Uninstall) { Show-PCVRInstallerHeading -Title $p.Title }
    $folder = Join-Path $env:LOCALAPPDATA ('PCVR Mods Installer Hub\' + $p.ArchivePortableFolder)
    if ($p.ArchivePortableMode -ne 'WaW') {
        $remembered = Get-PCVRRememberedGameFolder -GameId $Id -ProbeFiles @($p.LaunchExe)
        if ($remembered) { $folder = $remembered }
        if ($GameDir) { $folder = [IO.Path]::GetFullPath($GameDir) }
    }
    $processNames = @($p.ArchiveRunningProcesses)
    if (Get-Process -Name $processNames -ErrorAction SilentlyContinue) { throw 'Close the game and its VR launcher first.' }
    $receipt = Join-Path $InstallerFolder '.installed_path'
    $ownership = ".pcvrhub_${Id}_ownership.csv"
    if ($Uninstall) {
        if (-not (Test-Path -LiteralPath (Join-Path $folder $ownership) -PathType Leaf)) { throw 'The selected VR folder has no Hub install record.' }
        if (-not $HubConfirmed) { [void](Wait-PCVRExplicitEnter -Message 'Press Enter to remove the Hub-installed VR program...') }
        [void](Uninstall-OwnedModPayload -GameRoot $folder -Identity $Id)
        if ($p.ArchivePortableMode -eq 'GT2') {
            foreach ($file in @('gt2game.exe','gt2install.exe','openxr_loader.dll','PLAY-PCVR.bat','PLAY-PCVR-META.bat','PLAY-PCVR-STEAMVR.bat','PLAY-PCVR-VD.bat')) {
                $path = Join-Path $folder ("runtime\"+$file)
                if (Test-Path -LiteralPath $path -PathType Leaf) { Remove-Item -LiteralPath $path }
            }
        }
        foreach ($file in @($receipt,(Join-Path $folder '.pcvrhub_version'))) {
            if (Test-Path -LiteralPath $file -PathType Leaf) { Remove-Item -LiteralPath $file }
        }
        Write-Host '  [OK] VR program removed. Game data and saves are kept.'
        return
    }
    if ($p.ArchivePortableMode -eq 'WaW') {
        $finderProfile=$p
        if($p.ParentGameId){$finderProfile=$p.PSObject.Copy();$finderProfile.Id=[string]$p.ParentGameId}
        $base = if ($GameDir) { $GameDir } else { Get-PCVRArchiveGameFolder $finderProfile }
        if (-not (Test-PublisherVRGame @{Base=$p.BaseGameProofFiles} $base)) { throw 'A compatible World at War installation is required.' }
        if (-not (Save-HubRememberedGameFolder -GameId $Id -Title $p.Title -GameDir $base -ProbeFiles $p.BaseGameProofFiles -StateName 'base_game_path')) {
            throw 'The Hub could not save the original World at War folder. Check that its state directory is writable, then retry.'
        }
        if($p.ParentGameId){
            if(-not (Save-HubRememberedGameFolder -GameId $p.ParentGameId -Title $p.Title -GameDir $base -ProbeFiles $p.BaseGameProofFiles -StateName 'base_game_path')){throw 'The Hub could not save the shared original game folder.'}
        }
        Write-Host ('  In World War VR, choose the World at War 1.7 folder: '+$base)
    }
    Write-Host ('  VR application folder: '+$folder)
    if ($p.ArchivePortableMode -eq 'Arcade') {
        Write-Host '  The Windows package includes the arcade ROM data. Connect your headset before launching.'
    }
    Show-AntivirusNotice
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to download the publisher package...')
    $work = New-PCVRInstallerTempSession -BasePath ([IO.Path]::GetTempPath())
    $snapshot = $null
    try {
        $archive = Get-PCVRPublisherZip $p $work
        $stage = Find-PublisherVRPayload (Expand-PublisherVRArchive $archive (Join-Path $work 'package')) $p.ArchiveAnchor
        if ($p.ArchivePortableMode -eq 'Arcade' -and -not (Test-PublisherVRGame @{Base=$p.BaseGameProofFiles} $stage)) {
            throw 'The Windows release is missing its bundled arcade data. Choose the complete publisher ZIP.'
        }
        [void][IO.Directory]::CreateDirectory($folder)
        if (-not (Test-InstallerTargetWritable -TargetPath $folder)) { throw "Cannot write to $folder." }
        switch ($p.ArchivePortableMode) {
            'GT2' { Initialize-PCVRGT2Disc $stage $folder }
        }
        $keep = @($p.ArchivePreserve | Where-Object { $_ })
        $replace = @(Get-ChildItem -LiteralPath $stage -File -Recurse | ForEach-Object { $_.FullName.Substring($stage.Length + 1) })
        Write-Host '  Installing the portable VR application. Larger packages can take a few seconds.' -ForegroundColor Cyan
        $snapshot = Save-PCVRPublisherZipSnapshot -GameRoot $folder -Stage $stage -Identity $Id -SnapshotRoot (Join-Path $work 'rollback') -KeepExistingRelativePaths $keep
        $copy = {
            [void](Install-OwnedModPayload -SourceRoot $stage -GameRoot $folder -Identity $Id -KeepExistingRelativePaths $keep -ReplaceChangedOwnedRelativePaths $replace -ProgressLabel 'Installing VR application')
        }
        & $copy
        if ($p.ArchivePortableMode -eq 'BloodRush') { Initialize-PCVRBloodRushDump $folder }
        $required = @($p.VrInstallEvidence | Where-Object { $_ -ne '.pcvrhub_version' })
        if ($p.ArchivePortableMode -eq 'GT2') {
            $installedDisc = @('runtime\arcade\disc.raw2352','runtime\simulation\disc.raw2352') |
                Where-Object { Test-Path -LiteralPath (Join-Path $folder $_) -PathType Leaf } | Select-Object -First 1
            $required += $installedDisc
        }
        Confirm-PCVRPublisherSetupFiles @($required | ForEach-Object { Join-Path $folder $_ }) $folder $copy
        $contractId=if($p.ParentGameId){[string]$p.ParentGameId}else{$Id}
        $contract = New-PCVRInstallerContract -Id $contractId -GameName $p.Title -Acquisition GitHub -RequiredInstalledFileGroups $required -ReleasePageUrl $p.DownloadUrl -AntivirusNotice
        if($p.ParentGameId -and $p.ParentModSlot){
            $slotState='mod_'+([string]$p.ParentModSlot).ToLowerInvariant()+'_path'
            if(-not (Save-HubRememberedGameFolder -GameId $p.ParentGameId -Title $p.Title -GameDir $folder -ProbeFiles @($p.LaunchExe) -StateName $slotState)){throw 'The Hub could not save the selected VR mod location.'}
        }
        [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $folder -Version $archive.Tag -InstalledPathReceiptPaths @($receipt))
        $snapshot = $null
        Write-Host '  [OK] Setup finished. Use Start in VR in the Hub.' -ForegroundColor Green
        if ($p.Quip) {
            Write-Host ''
            Write-Host ('  '+$p.Quip) -ForegroundColor Magenta
        }
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
    } catch {
        if ($snapshot) { Restore-PCVRPublisherZipSnapshot -GameRoot $folder -Snapshot $snapshot }
        throw
    } finally {
        Remove-PCVRInstallerTempSession -Path $work
    }
}
