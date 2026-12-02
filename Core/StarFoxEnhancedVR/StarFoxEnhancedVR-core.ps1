$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\Modules\InstallerFoundation.ps1')
. (Join-Path $PSScriptRoot '..\Modules\OwnedModFiles.ps1')
. (Join-Path $PSScriptRoot '..\Modules\PublisherZipTransaction.ps1')
$Host.UI.RawUI.WindowTitle='Star Fox Enhanced PCVR Installer'
$script:Id='star-fox-enhanced-vr'
$script:Title='Star Fox Enhanced PCVR'
$script:Required=@('starfox_pcvr.exe','starfox_asset_builder.exe','BUILD-ASSETS.bat','LAUNCH-PCVR.bat','START-HERE.txt')
function Test-StarFoxPayload([string]$Root) {
    if(-not $Root){return $false}
    foreach($relative in $script:Required){if(-not(Test-Path -LiteralPath (Join-Path $Root $relative) -PathType Leaf)){return $false}}
    return $true
}
function Test-StarFoxInstallation([string]$Root) {
    if (-not $Root) { return $false }
    return (Test-Path -LiteralPath (Join-Path $Root 'LAUNCH-PCVR.bat') -PathType Leaf) -or
        ((Test-Path -LiteralPath (Join-Path $Root 'starfox_pcvr.exe') -PathType Leaf) -and
         (Test-Path -LiteralPath (Join-Path $Root 'Starfox-Assets.BIN') -PathType Leaf))
}

function Resolve-StarFoxTarget([string]$Path) {
    $full = ConvertTo-PCVRCanonicalUserPath $Path
    if (Test-Path -LiteralPath $full -PathType Leaf) {
        if ((Split-Path -Leaf $full) -notin @('LAUNCH-PCVR.bat','starfox_pcvr.exe')) {
            throw 'Choose the Star Fox PCVR folder or its launcher. The ZIP and ROM are selected separately.'
        }
        $full = Split-Path -Parent $full
    }
    $full = [IO.Path]::GetFullPath($full)
    if ((Split-Path -Leaf $full.TrimEnd([char[]]'\/')) -ne $script:Title -and -not (Test-StarFoxInstallation $full)) {
        $full = Join-Path $full $script:Title
    }
    if ($full -match '^[A-Za-z]:\\(?:Windows|Program Files(?: \(x86\))?)(?:\\|$)') {
        throw 'Choose a writable games folder.'
    }
    return $full.TrimEnd([char[]]'\/')
}
function Get-StarFoxFolder {
    $test=(''+$env:PCVR_STARFOX_TEST_TARGET).Trim()
    if($env:PCVR_HUB_TEST_MODE -eq '1' -and $test){
        $full=Resolve-StarFoxTarget $test
        $temp=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd([char[]]'\/')+[IO.Path]::DirectorySeparatorChar
        if(-not $full.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase)){throw 'The test target must stay inside the temporary directory.'}
        return $full
    }
    $saved=Get-PCVRRememberedGameFolder -GameId $script:Id -StateNames @('installed_path','user_located') -ProbeFiles @('LAUNCH-PCVR.bat')
    if (Test-StarFoxInstallation $saved) {
        Write-Host "  Updating the existing PCVR folder: $saved" -ForegroundColor White
        return Resolve-StarFoxTarget $saved
    }
    $recovered = Get-PCVRRecoveryInput -PathType Container
    if ($recovered) { return Resolve-StarFoxTarget $recovered }
    Write-Host '  For an update, drop the folder containing LAUNCH-PCVR.bat or paste its path.' -ForegroundColor White
    Write-Host '  A new installation uses a dedicated folder under the location you choose.' -ForegroundColor Gray
    while ($true) {
        $choice = (''+(Read-Host 'Drop a destination folder here or paste its path (Enter = C:\Games\Star Fox Enhanced PCVR, Q = cancel)')).Trim()
        if ($choice -in @('q','quit')) { return $null }
        if (-not $choice) { $choice = 'C:\Games\Star Fox Enhanced PCVR' }
        try { return Resolve-StarFoxTarget $choice }
        catch { Write-Host "  $($_.Exception.Message)" -ForegroundColor Yellow }
    }
}

function Get-StarFoxRom {
    $test=(''+$env:PCVR_STARFOX_TEST_ROM).Trim()
    if($env:PCVR_HUB_TEST_MODE -eq '1' -and $test){if(Test-Path -LiteralPath $test -PathType Leaf){return [IO.Path]::GetFullPath($test)};throw 'The isolated ROM fixture is missing.'}
    Write-Host '  Select your own unmodified retail Star Fox / Starwing SNES ROM (usually .sfc or .smc).' -ForegroundColor White
    Write-Host '  The matching builder needs this file to regenerate Starfox-Assets.BIN after an update.' -ForegroundColor Gray
    while ($true) {
        $choice = (''+(Read-Host 'ROM file path (drop the ROM here or paste its full path, Q = cancel)')).Trim()
        if (-not $choice -or $choice -in @('q','quit')) { return $null }
        $path = ConvertTo-PCVRCanonicalUserPath $choice
        if ((Test-Path -LiteralPath $path -PathType Container) -or [IO.Path]::GetExtension($path) -in @('.zip','.7z','.rar') -or
            [IO.Path]::GetFileName($path) -eq 'Starfox-Assets.BIN') {
            Write-Host '  Select the original ROM file itself. If your ROM is archived, extract it first.' -ForegroundColor Yellow
            continue
        }
        if (Test-Path -LiteralPath $path -PathType Leaf) { return $path }
        Write-Host '  ROM file not found. Copy its full path from File Explorer and paste it here.' -ForegroundColor Yellow
    }
}

function Get-StarFoxArchiveTag([string]$Path) {
    if ($Path -and (Split-Path -Leaf $Path) -match '^StarFoxEnhanced-(?<version>\d+(?:\.\d+)+)-windows-pcvr(?: \(\d+\))?\.zip$') {
        return 'v'+$Matches.version
    }
}

function Get-StarFoxRelease {
    $local = Get-PCVRRecoveryInput -PathType Leaf
    if ($local -and [IO.Path]::GetExtension($local) -ne '.zip') { $local = $null }
    $page = 'https://github.com/kandowontu2/starfox-enhanced/releases'
    if (-not $local) {
        Write-Host '  Use a Windows PCVR ZIP you already downloaded, or let setup download it.' -ForegroundColor White
        while ($true) {
            $choice = (''+(Read-Host 'Drop the downloaded archive here or paste its path (Enter = auto-download, Q = cancel)')).Trim()
            if ($choice -in @('q','quit')) { return $null }
            if (-not $choice) { break }
            $candidate = ConvertTo-PCVRCanonicalUserPath $choice
            if ([IO.Path]::GetExtension($candidate) -eq '.zip' -and (Test-Path -LiteralPath $candidate -PathType Leaf)) {
                $local = $candidate
                break
            }
            Write-Host '  Choose the complete Windows PCVR ZIP from the release page.' -ForegroundColor Yellow
        }
    }
    if ($local) {
        $tag = Get-StarFoxArchiveTag $local
        while (-not $tag) {
            $version = (''+(Read-Host 'Version from the release page for this renamed ZIP (Q = cancel)')).Trim()
            if (-not $version -or $version -in @('q','quit')) { return $null }
            if ($version -match '^v?(\d+(?:\.\d+)+)$') { $tag = 'v'+$Matches[1] }
            else { Write-Host '  Enter the version shown on the release page, for example 0.0.8.8.3.' -ForegroundColor Yellow }
        }
        return [pscustomobject]@{Tag=$tag;Url=$local;PageUrl=$page;Local=$true}
    }
    $asset = Resolve-GitHubReleaseAsset -Repo 'kandowontu2/starfox-enhanced' -IncludePrerelease $true `
        -AssetPatterns @('(?i)^StarFoxEnhanced-[0-9].*-windows-pcvr\.zip$') -SkipReleasesWithoutMatchingAsset `
        -FallbackUrl 'https://github.com/kandowontu2/starfox-enhanced/releases/download/v0.0.8.8.3/StarFoxEnhanced-0.0.8.8.3-windows-pcvr.zip' `
        -FallbackTag 'v0.0.8.8.3' -FallbackAssetName 'StarFoxEnhanced-0.0.8.8.3-windows-pcvr.zip'
    return [pscustomobject]@{Tag=[string]$asset.Tag;Url=[string]$asset.Url;PageUrl=$page;Local=$false}
}
function Invoke-StarFoxBuilder([string]$Builder,[string]$Rom,[string]$Bundle) {
    if($env:PCVR_HUB_TEST_MODE -eq '1' -and $env:PCVR_STARFOX_TEST_BUILDER){$Builder=$env:PCVR_STARFOX_TEST_BUILDER}
    $start=[Diagnostics.ProcessStartInfo]::new()
    $start.FileName=$Builder
    $start.Arguments=('"'+$Rom+'" "'+$Bundle+'"')
    $start.WorkingDirectory=Split-Path -Parent $Builder
    $start.UseShellExecute=$false
    $start.RedirectStandardOutput=$true
    $start.RedirectStandardError=$true
    $p=[Diagnostics.Process]::new();$p.StartInfo=$start
    try {
        if(-not $p.Start()){throw 'The asset builder did not start.'}
        $outTask=$p.StandardOutput.ReadToEndAsync();$errTask=$p.StandardError.ReadToEndAsync()
        $p.WaitForExit();$out=$outTask.Result;$err=$errTask.Result
        $exitCode=$p.ExitCode
    } finally { $p.Dispose() }
    if($out){Write-Host $out.TrimEnd()}
    if($err){Write-Host $err.TrimEnd() -ForegroundColor Yellow}
    if($exitCode -ne 0){throw "The asset builder failed (exit $exitCode). Check your own supported ROM and the log above."}
    if(-not(Test-Path -LiteralPath $Bundle -PathType Leaf) -or (Get-Item -LiteralPath $Bundle).Length -eq 0){throw 'The asset builder did not create Starfox-Assets.BIN.'}
}
function Invoke-StarFoxInstaller {
    $work=$null;$target=$null;$snapshot=$null;$changed=$false
    try{
        Clear-Host
        Write-Host ('='*60) -ForegroundColor Magenta
        Write-Host ' Star Fox Enhanced PCVR - Installer' -ForegroundColor Cyan
        Write-Host ' OpenXR alpha | your own Star Fox / Starwing ROM required' -ForegroundColor Gray
        Write-Host ('='*60) -ForegroundColor Magenta
        Write-Host ''
        Write-Host ' The complete PCVR package includes the matching asset builder.' -ForegroundColor White
        Write-Host ' Keep your original Star Fox / Starwing ROM handy. Setup rebuilds the bundle for this release.' -ForegroundColor White
        Write-Host ' Existing VR saves, settings and optional music are kept.' -ForegroundColor White
        Write-Host ' Close Star Fox Enhanced before installing.' -ForegroundColor Yellow
        Show-AntivirusNotice -Compact
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to choose the PCVR folder, package and ROM...')
        $target=Get-StarFoxFolder;if(-not $target){return}
        if(Get-Process -Name starfox_pcvr -ErrorAction SilentlyContinue){throw 'Close Star Fox Enhanced PCVR before setup.'}
        $local=(''+$env:PCVR_STARFOX_TEST_ARCHIVE).Trim()
        if($env:PCVR_HUB_TEST_MODE -eq '1' -and $local){
            $release=[pscustomobject]@{Tag=(Get-StarFoxArchiveTag $local);Url=$local;PageUrl='https://github.com/kandowontu2/starfox-enhanced/releases';Local=$true}
        } else {
            $release=Get-StarFoxRelease
            if (-not $release) { return }
        }
        $rom=Get-StarFoxRom;if(-not $rom){return}
        $work=Join-Path ([IO.Path]::GetTempPath()) ('pcvr_starfox_'+[Guid]::NewGuid().ToString('N'));[void][IO.Directory]::CreateDirectory($work)
        $archive=Join-Path $work 'publisher.zip'
        Write-Host '';Write-Host '--- [1/3] Download and verify the PCVR release ---' -ForegroundColor Cyan
        if($release.Local){Copy-Item -LiteralPath $release.Url -Destination $archive -Force -ErrorAction Stop}
        else{$got=Invoke-SafeDownload -Urls @([string]$release.Url) -Destination $archive -Label "Star Fox Enhanced $($release.Tag) PCVR" -FunctionalPayloadOnly -DisableGitHubAssetReresolution -ManualUrl ([string]$release.PageUrl) -AllowSkip $false;if(-not($got -eq $true -or [string]$got -in @('retry','manual'))){throw 'No PCVR release ZIP was downloaded.'}}
        $extract=Join-Path $work 'release';$result=Expand-ArchiveOrFallback -ArchivePath $archive -DestinationFolder $extract -Label 'Star Fox Enhanced PCVR' -AllowSkip $false -QuietProgress
        if([string]$result -notin @('ok','manual','retry')){throw 'The PCVR ZIP could not be extracted.'}
        $payload=Get-ExtractedPayloadRoot -ExtractDir $extract -RelModFile 'starfox_pcvr.exe'
        if(-not(Test-StarFoxPayload $payload)){throw 'The package lacks the player, matching builder or launcher.'}
        Write-Host '';Write-Host '--- [2/3] Build assets and install the PCVR release ---' -ForegroundColor Cyan
        if (Test-Path -LiteralPath $target -PathType Container) {
            $item = Get-Item -LiteralPath $target -Force
            if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw 'Choose the actual Star Fox location instead of a linked folder.'
            }
        }
        $builtBundle = Join-Path $work 'Starfox-Assets.BIN'
        Invoke-StarFoxBuilder -Builder (Join-Path $payload 'starfox_asset_builder.exe') -Rom $rom -Bundle $builtBundle
        $files = @(Get-ChildItem -LiteralPath $payload -File -Recurse | ForEach-Object {
            $_.FullName.Substring($payload.TrimEnd('\','/').Length + 1)
        })
        $snapshot=Save-PCVRPublisherZipSnapshot -GameRoot $target -Stage $payload -Identity 'starfoxenhanced' `
            -SnapshotRoot (Join-Path $work 'rollback') -ExtraPaths @('Starfox-Assets.BIN')
        [void][IO.Directory]::CreateDirectory($target);$changed=$true
        [void](Install-OwnedModPayload -SourceRoot $payload -GameRoot $target -Identity 'starfoxenhanced' `
            -AdoptIdenticalExisting -ReplaceChangedOwnedRelativePaths $files)
        Copy-Item -LiteralPath $builtBundle -Destination (Join-Path $target 'Starfox-Assets.BIN') -Force -ErrorAction Stop
        Write-Host '';Write-Host '--- [3/3] Verify and record this release ---' -ForegroundColor Cyan
        foreach($name in $script:Required){if(-not(Test-Path -LiteralPath (Join-Path $target $name) -PathType Leaf)){throw "Missing required player file: $name"}}
        $contract=New-PCVRInstallerContract -Id $script:Id -GameName $script:Title -Acquisition GitHub -AntivirusNotice -ReleasePageUrl ([string]$release.PageUrl) -RequiredInstalledFileGroups (@($script:Required)+@('Starfox-Assets.BIN','.pcvrhub_starfoxenhanced_ownership.csv'))
        [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $target -Version ([string]$release.Tag) -InstalledPathReceiptPaths @((Join-Path $PSScriptRoot '.installed_path')) -Route Current)
        $changed=$false
        Write-Host "  [OK] $($release.Tag) is installed with assets from your own ROM." -ForegroundColor Green
        Write-Host '  Hub Play opens LAUNCH-PCVR.bat. Connect OpenXR and your headset first.' -ForegroundColor White
        Write-Host ''
        Write-Host '  Good luck, Fox. Slippy promised to stay out of the way this time.' -ForegroundColor Magenta
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
    }catch{
        if($changed -and $target -and $snapshot){
            try{
                Restore-PCVRPublisherZipSnapshot -GameRoot $target -Snapshot $snapshot
                Write-Host '  [!!] The previous installation was restored.' -ForegroundColor Yellow
            }catch{Write-Host "  [!!] Rollback needs review: $($_.Exception.Message)" -ForegroundColor Yellow}
        }
        Write-Host "  [XX] $($_.Exception.Message)" -ForegroundColor Red;throw
    }finally{if($work -and (Test-Path -LiteralPath $work -PathType Container)){Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue}}
}
if($env:PCVR_STARFOX_LIBRARY_ONLY -ne '1'){Invoke-StarFoxInstaller}
