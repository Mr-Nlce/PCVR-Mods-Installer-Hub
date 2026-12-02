# The publisher owns the shared runtime. The Hub verifies each individual
# game before recording an install or offering its launcher.

function global:Get-PCVRDoomVRLaunchTarget {
    param($Game, [string]$Root)
    if ([IO.Path]::DirectorySeparatorChar -ne '\' -or -not $Root) { return }
    $data = Join-Path $Root 'game'
    foreach ($file in @('version.txt','install-manifest.txt','game/uzdoom.exe','game/openxr_loader.dll','game/uzdoom.pk3','game/game_support.pk3','game/hands.pk3')) {
        if (-not [IO.File]::Exists((Join-Path $Root $file))) { return }
    }
    $version = Get-Content -LiteralPath (Join-Path $Root 'version.txt') -TotalCount 1 -ErrorAction SilentlyContinue
    if ($version -notmatch '^Doom VR\s+v?\d+(?:\.\d+)+\s*$') { return }
    $proof = Get-PCVRGameInstallProof -GameId $Game.Id
    $container = @($proof.FileSets)[0].Containers[0].Clone()
    if ($Game.Id -eq 'doom-2-vr') { $container.Excluded += @('REDTNT2','CAMO1') }
    foreach ($entry in $Game.DoomVrLaunchers) {
        $target = Join-Path $data ('launchers/' + $entry.Name)
        if (-not [IO.File]::Exists($target)) { continue }
        if (@($entry.Files | Where-Object { $_ -and -not [IO.File]::Exists((Join-Path $data $_)) }).Count) { continue }
        $container.File = $entry.Wad
        if (Test-PCVRGameContainerProof -Root $data -Container $container) { return $target }
    }
}

function global:Get-PCVRDoomVRRoots {
    param([string[]]$GameRoots)
    if ([IO.Path]::DirectorySeparatorChar -ne '\') { return }
    foreach ($path in $GameRoots) { if ($path) { Join-Path $path 'VR' } }
    $documents = [Environment]::GetFolderPath('MyDocuments')
    foreach ($path in @($documents, (Join-Path $env:USERPROFILE 'Games'))) {
        if ($path) { Join-Path $path 'Doom VR'; Join-Path $path 'DoomVR' }
    }
}

function Invoke-PCVRDoomPublisherSetup {
    param([string]$Setup, [string[]]$PublisherArguments)
    $installedRoot = $null
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & $Setup -Quiet -NoSteam -NoShortcuts @PublisherArguments 2>&1 | ForEach-Object {
            Write-Host $_
            if ([string]$_ -match '^Installing to (.+)$') { $installedRoot = $Matches[1].Trim() }
        }
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previous }
    if ($code -ne 0) { throw "Publisher setup returned exit code $code. See the setup output above." }
    if (-not $installedRoot) { throw 'The publisher did not report its install folder. Use Locate Doom VR folder to finish.' }
    return $installedRoot
}

function Select-PCVRDoomVRPort {
    param([string]$GameId, [string]$Mod)
    if ($Mod -eq 'gzdoomvr') { return $false }
    if (-not $Mod) {
        Write-Host ''
        Write-Host '  [1] Game Or Die Doom VR (OpenXR, shared by the Doom family)'
        Write-Host '  [2] GZDoomVR (existing OpenVR port)'
        do {
            $answer = Read-Host '  Choose 1, 2 or Q'
            if ($null -eq $answer -or $answer.Trim() -eq 'Q') { return $true }
            if ($answer.Trim() -eq '2') { return $false }
        } until ($answer.Trim() -eq '1')
    }
    . (Join-Path $PSScriptRoot 'PublisherVRSetup.ps1')
    $game = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'Catalog.json') -Raw -Encoding UTF8 | ConvertFrom-Json).games |
        Where-Object Id -eq $GameId | Select-Object -First 1
    if (-not $game.DoomVrLaunchers) { throw 'The selected Doom VR game is missing from the Hub catalog.' }
    if ([IO.Path]::DirectorySeparatorChar -ne '\') { throw 'Select GZDoomVR on Linux. The Game Or Die installer requires Windows.' }
    $receipt = Join-Path $PSScriptRoot '../QuestZDoomShared/.installed_path_gameordie'
    $combined = Find-SteamGameFolder -AppId '2280' -SteamFolderNames @('Ultimate Doom','DOOM + DOOM II')
    $known = @(Get-PCVRDoomVRRoots @($combined))
    if (Test-Path -LiteralPath $receipt -PathType Leaf) { $known = @([IO.File]::ReadAllText($receipt).Trim()) + $known }
    $base = Get-PCVRRememberedGameFolder -GameId $GameId -StateNames @('user_located')
    $repo = 'GameOrDie007/Doom-VR'
    $page = "https://github.com/$repo/releases"
    $source = 'zip'
    Write-Host ''
    Write-Host "  Game Or Die Doom VR for $($game.Title)"
    Write-Host '  The publisher setup finds your owned Doom-family games and adds them to one VR folder.'
    Write-Host '  For a full first install, the publisher estimates about 5.5 GB of free games and mods.'
    Show-AntivirusNotice -Compact
    while ($true) {
        $work = Join-Path ([IO.Path]::GetTempPath()) ('pcvr-doom-vr-' + [guid]::NewGuid().ToString('N'))
        try {
            $root = $null
            if ($source -eq 'locate') {
                $entry = Read-Host 'Drop or paste the shared Doom VR folder (the one containing game and version.txt)'
                $root = ConvertTo-PCVRCanonicalUserPath $entry
            } else {
                [void](Wait-PCVRExplicitEnter -Message $(if ($source -eq 'zip') {
                    'Press Enter to download the PCVR ZIP and run the publisher setup...'
                } else { 'Press Enter to download and open the publisher installer. Select Doom VR for PCVR in its window.' }))
                if (Get-Process -Name uzdoom -ErrorAction SilentlyContinue) { throw 'Close Doom VR before installing or updating.' }
                [void][IO.Directory]::CreateDirectory($work)
                if ($source -eq 'zip') {
                    $archive = Get-PublisherVRArchive $repo $game.GithubRepoBReleaseAssetPatterns 'Doom VR PCVR' $work $null 'doom-vr' -PlainProgress
                    $package = Find-PublisherVRPayload (Expand-PublisherVRArchive $archive (Join-Path $work 'expanded')) 'files/game/uzdoom.exe'
                    $setup = Join-Path $package 'Setup.bat'
                    if (-not [IO.File]::Exists($setup)) { throw 'The PCVR ZIP is missing Setup.bat.' }
                    $paths = @()
                    # A bare folder argument follows the publisher's drag-and-drop
                    # route and retains its Steam and GOG search.
                    if ($base) { $paths = @($base) }
                    Write-Host '  Publisher setup is finding games and preparing the shared VR folder...' -ForegroundColor Cyan
                    $root = Invoke-PCVRDoomPublisherSetup -Setup $setup -PublisherArguments $paths
                } else {
                    $asset = Resolve-GitHubReleaseAsset -Repo $repo -AssetPatterns @('(?i)^Doom\.VR\.Installer\.exe$') -SkipReleasesWithoutMatchingAsset
                    if (-not $asset.Resolved) { throw 'The publisher EXE could not be resolved.' }
                    $exe = Join-Path $work 'Doom.VR.Installer.exe'
                    $status = Invoke-SafeDownload -Urls @($asset.Url) -Destination $exe -Label 'Doom VR publisher installer' -ManualUrl $page -AllowSkip:$false -FunctionalPayloadOnly -DisableGitHubAssetReresolution
                    if ([string]$status -notin @('True','ok','retry')) { throw 'The publisher EXE could not be downloaded.' }
                    $process = Start-Process -FilePath $exe -PassThru
                    $process.WaitForExit()
                    if ($process.ExitCode -ne 0) { throw "Publisher installer returned exit code $($process.ExitCode)." }
                    $root = $known | Where-Object { Get-PCVRDoomVRLaunchTarget $game $_ } | Select-Object -First 1
                }
            }
            $launch = Get-PCVRDoomVRLaunchTarget $game $root
            if (-not $launch) { throw "The shared setup has not prepared $($game.Title). Add the original game folder or locate an existing Doom VR installation." }
            $versionLine = Get-Content -LiteralPath (Join-Path $root 'version.txt') -TotalCount 1
            if ($versionLine -notmatch '^Doom VR\s+v?(\d+(?:\.\d+)+)\s*$') { throw 'The installed Doom VR version could not be read.' }
            $version = $Matches[1]
            $contract = New-PCVRInstallerContract -Id $GameId -GameName $game.Title -Acquisition 'GitHub' -RequiredInstalledFileGroups @(
                'install-manifest.txt','version.txt','game/uzdoom.exe','game/openxr_loader.dll','game/hands.pk3',
                ('game/launchers/' + [IO.Path]::GetFileName($launch))
            ) -ReleasePageUrl $page -AntivirusNotice
            [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $root -Version $version -VersionSlot Secondary -Route 'GameOrDie' -InstalledPathReceiptPaths @($receipt))
            Write-Host '  Open Start Game Or Die in the Hub. Other covered titles are detected separately.'
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
            return $true
        } catch {
            if ($env:PCVR_HUB_TEST_MODE -eq '1') { throw }
            Write-Host ('  ' + $_.Exception.Message) -ForegroundColor Yellow
            Write-Host '  [R] Retry PCVR ZIP   [E] Publisher installer EXE'
            Write-Host '  [G] Supply original game folder   [L] Locate Doom VR folder   [Q] Return to Hub'
            do { $choice = ('' + (Read-Host '  Choose')).Trim() } until ($choice -in @('R','E','G','L','Q',''))
            switch ($choice) {
                'E' { $source = 'exe' }
                'L' { $source = 'locate' }
                'R' { $source = 'zip' }
                'G' {
                    $base = ConvertTo-PCVRCanonicalUserPath (Read-Host 'Drop or paste the original game folder')
                    $source = 'zip'
                }
                default { throw 'Doom VR setup was cancelled.' }
            }
        } finally {
            if ([IO.Directory]::Exists($work)) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }
}
