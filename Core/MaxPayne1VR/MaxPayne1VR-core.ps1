$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../Modules/InstallerFoundation.ps1')

$repo = 'evilSheep/max-payne-1-vr'
$releasePage = 'https://github.com/evilSheep/max-payne-1-vr/releases'
$assetPattern = '(?i)^MaxPayneVR-v\d+(?:\.\d+)+\.zip$'
$base = @('maxpayne.exe','x_data.ras')
$proof = @('maxpaynevr.asi','d3d8.dll','maxpaynevr_triggers.exe','maxpaynevr.ini','data/menu/menu.txt','data/menu/menuid.h','mp1vr_install.txt')
$textureParts = @(1..3 | ForEach-Object { "MaxPayneVR-4K-Textures-part$_.zip" })
$contract = New-PCVRInstallerContract -Id 'max-payne-1-vr' -GameName 'Max Payne 1 VR' -Acquisition GitHub `
    -ReleasePageUrl $releasePage -AntivirusNotice -RequiredInstalledFileGroups ($base + $proof)

function Find-MaxPayneFolder {
    $handover = Get-PCVRRecoveryInput -PathType Container
    if ($handover) { return $handover }
    $folder = Get-PCVRRememberedGameFolder -GameId $contract.Id -ProbeFiles $base
    if (-not $folder) {
        $folder = Find-SteamGameFolder -AppId '12140' -SteamFolderNames @('Max Payne') -ProbeExe 'maxpayne.exe' -HubGameId $contract.Id
    }
    if (-not $folder) {
        $folder = Get-GameFolderInteractive -GameName 'Max Payne 1 (Steam)' -ProbeFile 'maxpayne.exe' -HubGameId $contract.Id
        if ($folder -in @('quit','skip')) { return }
    }
    return $folder
}

function Select-MaxPayneTextureFolder([string]$GameDir, [string]$Page) {
    Write-Host '  [1] Install / update VR. Keep your current texture setting.'
    Write-Host '  [2] Install / update VR with optional 4K textures (three ZIPs, about 3.7 GB).'
    do {
        $choice = Read-Host '  Choose 1 or 2, or Q to cancel'
    } until ($null -eq $choice -or $choice -in @('','1','2','Q'))
    if ($null -eq $choice -or $choice -eq 'Q') { return @{ Cancelled = $true } }
    if ($choice -ne '2') {
        $settings = Join-Path $GameDir 'maxpaynevr.ini'
        $keep4K = [IO.File]::Exists($settings) -and [IO.File]::Exists((Join-Path $GameDir 'mp1vr_hd/files.txt')) -and
            ((Get-Content -LiteralPath $settings -Raw) -match '(?im)^\s*HdTextures\s*=\s*1[ \t]*\r?$')
        return @{ Enabled = $keep4K }
    }
    if ([IO.File]::Exists((Join-Path $GameDir 'mp1vr_hd/files.txt'))) {
        Write-Host '  Using the already installed 4K texture pack.'
        return @{ Enabled = $true }
    }
    $folder = Get-PCVRDownloadsFolder
    while ($true) {
        $missing = @($textureParts | Where-Object { -not [IO.File]::Exists((Join-Path $folder $_)) })
        if (-not $missing.Count) {
            foreach ($name in $textureParts) {
                $file = Join-Path $folder $name
                if (-not (Test-DownloadedPayload -Path $file -IntendedPath $name)) {
                    throw "$name is unreadable or has unsafe ZIP entries. Download that part again."
                }
            }
            Write-Host "  [OK] All three texture ZIPs found in $folder" -ForegroundColor Green
            return @{ Enabled = $true; Folder = $folder }
        }
        Write-Host "  Looking for all three texture ZIPs in: $folder"
        Write-Host ('  Missing: ' + ($missing -join ', ')) -ForegroundColor Yellow
        Write-Host '  Drop or paste the folder containing the three ZIPs. Leave them zipped.'
        $answer = Read-Host '  Enter = rescan   O = open GitHub downloads   1 = continue without adding 4K   Q = cancel'
        if ($null -eq $answer -or $answer -eq 'Q') { return @{ Cancelled = $true } }
        if ($answer -eq '1') { return @{ Enabled = $false } }
        if ($answer -eq 'O') {
            [void](Open-PCVRPageAfterEnter -Message 'Press Enter to open GitHub. Download parts 1, 2 and 3, then return here...' -Url $Page)
        } elseif ($answer) {
            $path = ConvertTo-PCVRCanonicalUserPath $answer
            if ([IO.File]::Exists($path)) { $path = Split-Path -Parent $path }
            if ([IO.Directory]::Exists($path)) { $folder = $path }
            else { Write-Host '  That folder could not be opened.' -ForegroundColor Yellow }
        }
    }
}

function Invoke-MaxPaynePublisher([string]$Script, [string]$GameDir, [bool]$Textures, [string]$Work) {
    $needsAdmin = -not (Test-InstallerTargetWritable -TargetPath (Join-Path $GameDir 'maxpayne.exe'))
    $textureMode = if ($Textures) { 'On' } else { 'Off' }
    Write-Host '  The publisher applies its 4 GB patch and may download Steamless on the first install.'
    if ($Textures) { Write-Host '  The publisher will unpack the 4K textures. This can take several minutes.' }
    $prompt = 'Press Enter to install Max Payne VR...'
    if ($needsAdmin) { $prompt = 'Press Enter to install Max Payne VR (Windows administrator prompt / UAC)...' }
    [void](Wait-PCVRExplicitEnter -Message $prompt)
    $options = @{
        FilePath = (Join-Path $env:WINDIR 'System32/WindowsPowerShell/v1.0/powershell.exe')
        ArgumentList = "-NoProfile -ExecutionPolicy Bypass -File `"$Script`" -Game `"$GameDir`" -Quiet -Textures $textureMode"
        WorkingDirectory = $GameDir; Wait = $true; PassThru = $true
    }
    if ($needsAdmin) { $options.Verb = 'RunAs' } else { $options.NoNewWindow = $true }
    $originalTemp = $env:TEMP
    $originalTmp = $env:TMP
    $originalModulePath = $env:PSModulePath
    try {
        $env:TEMP = $env:TMP = $Work
        # The Windows PowerShell publisher uses inbox cmdlets such as Get-FileHash.
        # Prefer its modules if the Hub was itself started through PowerShell 7.
        $inboxModules = Join-Path (Split-Path -Parent $options.FilePath) 'Modules'
        $env:PSModulePath = @($inboxModules,$originalModulePath) -join [IO.Path]::PathSeparator
        $publisher = Start-Process @options
    } finally {
        $env:TEMP = $originalTemp
        $env:TMP = $originalTmp
        $env:PSModulePath = $originalModulePath
    }
    if ($null -eq $publisher.ExitCode -or $publisher.ExitCode -ne 0) {
        throw "Max Payne VR publisher setup stopped with exit code $($publisher.ExitCode). See its output above."
    }
}

if ($IsLinux) { throw 'The publisher supports Max Payne VR on Windows 10/11 with SteamVR.' }

Write-Host ' Max Payne 1 VR by evilSheep' -ForegroundColor Cyan
Write-Host ''
Write-Host ' Requires Steam Max Payne 1.05, started once in flatscreen, and SteamVR.'
Show-AntivirusNotice -Compact

while ($true) {
    $ownedFolders = @()
    try {
        Write-Host ''
        Write-Host '--- [1/4] Finding Max Payne ---' -ForegroundColor Cyan
        $game = Find-MaxPayneFolder
        if (-not $game) { return }
        $game = (Get-Item -LiteralPath $game).FullName.TrimEnd('\','/')
        foreach ($name in $base) {
            $file = Get-Item -LiteralPath (Join-Path $game $name) -ErrorAction SilentlyContinue
            if (-not $file -or $file.PSIsContainer -or $file.Length -le 0) { throw "Choose the Steam Max Payne folder containing maxpayne.exe and x_data.ras. Missing: $name" }
        }
        if (Get-Process -Name 'maxpayne','mp1bake' -ErrorAction SilentlyContinue) { throw 'Close Max Payne and its lighting baker before setup.' }
        Write-Host "  [OK] $game" -ForegroundColor Green

        Write-Host ''
        Write-Host '--- [2/4] Getting the VR release ---' -ForegroundColor Cyan
        $work = Join-Path ([IO.Path]::GetTempPath()) ('pcvr-max-payne-vr-' + [guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory($work)
        $ownedFolders += $work
        $source = Get-PCVRRecoveryInput -PathType Leaf
        if ($source -and [IO.Path]::GetExtension($source) -ine '.zip') { $source = $null }
        $page = $releasePage
        if (-not $source) {
            Write-Host '  Setup downloads the newest Max Payne VR ZIP, including beta releases.'
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to check GitHub and download the VR mod...')
            Write-Host '  Checking GitHub. Download progress appears when the transfer starts.'
            $release = Resolve-GitHubReleaseAsset -Repo $repo -AssetPatterns @($assetPattern) -IncludePrerelease $true -SkipReleasesWithoutMatchingAsset
            if (-not $release.Url) { throw 'No matching Max Payne VR release could be resolved. Retry or drop its official ZIP.' }
            $page = "${releasePage}/tag/$([Uri]::EscapeDataString($release.Tag))"
            $source = Join-Path $work 'MaxPayneVR.zip'
            $downloaded = Invoke-SafeDownload -Urls @($release.Url) -Destination $source -Label "Max Payne VR $($release.Tag)" `
                -ManualUrl $page -AllowSkip:$false -PlainProgress -FunctionalPayloadOnly -DisableGitHubAssetReresolution
            if ($downloaded -ne $true) { throw 'Max Payne VR download did not complete.' }
        }
        if (-not (Test-DownloadedPayload -Path $source -IntendedPath 'MaxPayneVR.zip')) { throw 'Supply the readable official MaxPayneVR ZIP.' }
        $expanded = Join-Path $work 'expanded'
        $result = Expand-ArchiveOrFallback -ArchivePath $source -DestinationFolder $expanded -Label 'Max Payne VR' -AllowSkip $false -QuietProgress
        if ($result -notin @('ok','retry','manual')) { throw 'Max Payne VR could not be unpacked.' }
        $setups = @(Get-ChildItem -LiteralPath $expanded -Filter 'Install.ps1' -File -Recurse | Where-Object { $_.Directory.Name -eq 'installer' })
        if ($setups.Count -ne 1) { throw 'The ZIP must contain the Max Payne VR publisher installer. Use the small mod ZIP from Releases.' }
        $setup = $setups[0].FullName
        $package = $setups[0].Directory.Parent.FullName
        foreach ($file in @('installer/install_4gb_exe.ps1','installer/vr_page.txt','installer/version.txt','mod/d3d8.dll','mod/maxpaynevr.asi','mod/maxpaynevr_triggers.exe','mod/maxpaynevr.ini')) {
            if (-not [IO.File]::Exists((Join-Path $package $file))) { throw "Max Payne VR package is missing $file." }
        }
        $version = [IO.File]::ReadAllText((Join-Path $package 'installer/version.txt')).Trim()
        if (-not (Test-IsTrackableInstalledVersion $version)) { throw 'The publisher installer has no readable version.' }

        Write-Host ''
        Write-Host '--- [3/4] Installing Max Payne VR ---' -ForegroundColor Cyan
        $textures = Select-MaxPayneTextureFolder -GameDir $game -Page $page
        if ($textures.Cancelled) { return }
        if ($textures.Folder) {
            # The publisher reads the parts from the directory beside its package.
            # Place only the small setup there; the original texture ZIPs stay where they are.
            $besideTextures = Join-Path $textures.Folder ('pcvr-max-payne-vr-' + [guid]::NewGuid().ToString('N'))
            [void][IO.Directory]::CreateDirectory($besideTextures)
            $ownedFolders += $besideTextures
            foreach ($item in Get-ChildItem -LiteralPath $package) { Copy-Item -LiteralPath $item.FullName -Destination $besideTextures -Recurse }
            $setup = Join-Path $besideTextures 'installer/Install.ps1'
        }
        Invoke-MaxPaynePublisher -Script $setup -GameDir $game -Textures ([bool]$textures.Enabled) -Work $work

        Write-Host ''
        Write-Host '--- [4/4] Confirming the VR installation ---' -ForegroundColor Cyan
        $paths = @($proof | ForEach-Object { Join-Path $game $_ })
        if ($textures.Enabled) { $paths += Join-Path $game 'mp1vr_hd/files.txt' }
        $missing = @($paths | Where-Object { -not [IO.File]::Exists($_) })
        if ($missing.Count) { throw ('Publisher setup finished with missing files: ' + ($missing -join ', ')) }
        $record = [IO.File]::ReadAllText((Join-Path $game 'mp1vr_install.txt'))
        if ($record -notmatch '(?i)^Max Payne VR (\S+) installed\b' -or $Matches[1] -ne $version) {
            throw 'Publisher setup did not confirm the selected installed version.'
        }
        foreach ($file in $paths) { Write-Verbose "After publisher setup: $file exists" -Verbose }
        if (-not (Confirm-PlacedFilesSurvive -GameDir $game -Paths $paths)) { throw 'Required Max Payne VR files are missing. Review the setup log and retry.' }
        foreach ($file in $paths) { Write-Verbose "After file observation: $file exists" -Verbose }

        $dxFolder = if ([Environment]::Is64BitOperatingSystem) { 'SysWOW64' } else { 'System32' }
        if (-not [IO.File]::Exists((Join-Path $env:WINDIR "$dxFolder/d3dx9_43.dll"))) {
            $directX = 'https://www.microsoft.com/en-us/download/details.aspx?id=35'
            Write-Host '  Microsoft DirectX End-User Runtime is needed to play. The 32-bit d3dx9_43.dll is missing.' -ForegroundColor Yellow
            [void](Open-PCVRPageAfterEnter -Message 'Press Enter to open the official Microsoft DirectX download page...' -Url $directX)
        }
        [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $game -Version $version `
            -InstalledPathReceiptPaths @((Join-Path $PSScriptRoot '.installed_path')))
        [void](Save-HubRememberedGameFolder -GameId $contract.Id -Title $contract.GameName -GameDir $game -ProbeFiles $base)
        Write-Host '  Start SteamVR, then choose Start in VR in the Hub. VR Settings is under Options in the game.'
        Write-Host ''
        Write-Host '  The snow falls slower in bullet time.' -ForegroundColor Magenta
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
        return
    } catch {
        $recovery = Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -InstallerFolder $PSScriptRoot -RecoveryPageUrl $releasePage -GameId $contract.Id
        if ($recovery.Action -ne 'retry') { throw }
    } finally {
        foreach ($folder in $ownedFolders) {
            $owned = [IO.Path]::GetFullPath($folder)
            if ((Split-Path -Leaf $owned) -match '^pcvr-max-payne-vr-[0-9a-f]{32}$' -and [IO.Directory]::Exists($owned)) {
                Remove-Item -LiteralPath $owned -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
    }
}
