. (Join-Path $PSScriptRoot 'LateNovemberVRSetup.ps1')

function Get-PCVRJKXRProfile {
    param([Parameter(Mandatory=$true)][ValidateSet('JediOutcast','JediAcademy')][string]$Key)
    if ($Key -eq 'JediOutcast') {
        return @{
            Key                = 'JediOutcast'
            Id                 = 'jedi-knight-jedi-outcast-vr'
            Title              = 'Jedi Knight: Jedi Outcast VR'
            SteamId            = '6030'
            SteamFolder        = 'Jedi Outcast'
            GameExe            = 'GameData\jk2sp.exe'
            VrExe              = 'GameData\openjo_sp.x86_64.exe'
            FallbackPaths      = @('STEAM:Jedi Outcast', 'GOG:Star Wars Jedi Knight II Jedi Outcast', 'GOG:Jedi Outcast')
            BaseGameProofFiles = @('GameData\jk2sp.exe', 'GameData\base\assets0.pk3')
            Required           = @('GameData\TeamBeefVR.bat', 'GameData\openjo_sp.x86_64.exe')
            InnoAppId          = '{962B9188-98B6-4216-BEB8-C8BCF901C6D0}'
            ProcessNames       = @('jk2sp', 'openjo_sp.x86_64')
            Repo               = 'Team-Beef-Studios/JKXR'
            AssetName          = 'JKXR_JKO_Setup.exe'
            AssetPattern       = '(?i)^JKXR_JKO_Setup\.exe$'
            FallbackTag        = 'v1.1.28'
            FallbackUrl        = 'https://github.com/Team-Beef-Studios/JKXR/releases/download/v1.1.28/JKXR_JKO_Setup.exe'
            ReleasePageUrl     = 'https://github.com/Team-Beef-Studios/JKXR/releases'
        }
    }
    return @{
        Key                = 'JediAcademy'
        Id                 = 'jedi-knight-jedi-academy-vr'
        Title              = 'Jedi Knight: Jedi Academy VR'
        SteamId            = '6020'
        SteamFolder        = 'Jedi Academy'
        GameExe            = 'GameData\jasp.exe'
        VrExe              = 'GameData\openjk_sp.x86_64.exe'
        FallbackPaths      = @('STEAM:Jedi Academy', 'GOG:Star Wars Jedi Knight Jedi Academy', 'GOG:Jedi Academy')
        BaseGameProofFiles = @('GameData\jasp.exe', 'GameData\base\assets0.pk3')
        Required           = @('GameData\TeamBeefVR.bat', 'GameData\openjk_sp.x86_64.exe')
        InnoAppId          = '{330568D5-5C62-44D3-8C54-5D51FFEEDFFC}'
        ProcessNames       = @('jasp', 'openjk_sp.x86_64')
        Repo               = 'Team-Beef-Studios/JKXR'
        AssetName          = 'JKXR_JKA_Setup.exe'
        AssetPattern       = '(?i)^JKXR_JKA_Setup\.exe$'
        FallbackTag        = 'v1.1.28'
        FallbackUrl        = 'https://github.com/Team-Beef-Studios/JKXR/releases/download/v1.1.28/JKXR_JKA_Setup.exe'
        ReleasePageUrl     = 'https://github.com/Team-Beef-Studios/JKXR/releases'
    }
}

function Resolve-PCVRJKXRParentRoot([string]$Path, $Profile) {
    if (-not $Path) { return '' }
    $full = [IO.Path]::GetFullPath($Path).TrimEnd('\', '/')
    if ([IO.File]::Exists($full)) { $full = [IO.Path]::GetDirectoryName($full) }
    if ([IO.Path]::GetFileName($full) -ieq 'GameData') {
        $parent = Split-Path -Path $full -Parent
        if ($parent -and (Test-PublisherVRGame @{ Base = $Profile.BaseGameProofFiles } $parent)) {
            return $parent
        }
    }
    return $full
}

function Get-PCVRJKXRUninstaller($Profile, [string]$GameDataDir) {
    $key = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\' + $Profile.InnoAppId + '_is1'
    $target = [IO.Path]::GetFullPath($GameDataDir).TrimEnd('\')
    foreach ($hive in [Microsoft.Win32.RegistryHive]::CurrentUser, [Microsoft.Win32.RegistryHive]::LocalMachine) {
        foreach ($view in [Microsoft.Win32.RegistryView]::Registry32, [Microsoft.Win32.RegistryView]::Registry64) {
            $base = $null; $entry = $null
            try {
                $base = [Microsoft.Win32.RegistryKey]::OpenBaseKey($hive, $view)
                $entry = $base.OpenSubKey($key)
                if (-not $entry) { continue }
                $location = ([string]$entry.GetValue('InstallLocation')).Trim().Trim('"')
                if (-not $location) { $location = ([string]$entry.GetValue('Inno Setup: App Path')).Trim().Trim('"') }
                if (-not $location -or [IO.Path]::GetFullPath($location).TrimEnd('\') -ine $target) { continue }
                $command = [string]$entry.GetValue('UninstallString')
                $m = [regex]::Match($command, '^"([^"]+[.]exe)"|^(.+[.]exe)$')
                if ($m.Success) {
                    $app = if ($m.Groups[1].Success) { $m.Groups[1].Value } else { $m.Groups[2].Value }
                    if ([IO.Path]::GetDirectoryName($app).TrimEnd('\') -ieq $target -and (Test-PublisherVrPe $app)) {
                        return $app
                    }
                }
            } finally {
                if ($entry) { $entry.Dispose() }
                if ($base) { $base.Dispose() }
            }
        }
    }
    $fallback = Join-Path $target 'unins000.exe'
    if ([IO.File]::Exists($fallback) -and (Test-PublisherVrPe $fallback)) { return $fallback }
    throw ('The JKXR uninstaller was not found in ' + $target + '. Use Windows Installed apps, or rerun JKXR setup here first.')
}

function Invoke-PCVRJKXRSetup {
    param(
        [Parameter(Mandatory=$true)][ValidateSet('JediOutcast','JediAcademy')][string]$Key,
        [string]$InstallerFolder,
        [string]$GameDir,
        [switch]$Uninstall,
        [switch]$HubConfirmed
    )
    $ErrorActionPreference = 'Stop'
    $profile = Get-PCVRJKXRProfile -Key $Key
    while ($true) {
        $work = $null
        try {
            Write-Host ('  ' + $profile.Title + ' - Team Beef JKXR') -ForegroundColor Cyan
            Write-Host '  Automatically detects your Steam or GOG install and passes the GameData folder to Team Beef Setup.'
            Show-AntivirusNotice -Compact
            if (-not $HubConfirmed) {
                [void](Wait-PCVRExplicitEnter -Message 'After reading this, press Enter to locate the game...')
            }
            $rawRoot = if ($GameDir) { Resolve-PCVRGameInstallRoot -GameId $profile.Id -Path $GameDir } else { Get-PCVRArchiveGameFolder $profile }
            $root = Resolve-PCVRJKXRParentRoot -Path $rawRoot -Profile $profile
            if (-not $root -or -not (Test-PublisherVRGame @{ Base = $profile.BaseGameProofFiles } $root)) {
                throw ('Choose the ' + $profile.SteamFolder + ' install folder (containing GameData\base\assets0.pk3).')
            }
            if (-not (Save-HubRememberedGameFolder -GameId $profile.Id -Title $profile.Title -GameDir $root -ProbeFiles @($profile.GameExe) -UserSelected)) {
                throw 'The verified game folder could not be remembered. Retry before opening the publisher setup.'
            }
            foreach ($proc in $profile.ProcessNames) {
                if (Get-Process -Name $proc -ErrorAction SilentlyContinue) {
                    throw ('Close ' + $profile.Title + ' (' + $proc + ') before changing VR files.')
                }
            }
            $gameData = Join-Path $root 'GameData'
            $work = New-PCVRInstallerTempSession -BasePath ([IO.Path]::GetTempPath())
            $logRoot = Join-Path (Get-HubRuntimeRoot) 'Logs'
            [void][IO.Directory]::CreateDirectory($logRoot)
            $log = Join-Path $logRoot ('jkxr-' + $profile.Key.ToLowerInvariant() + '-' + [guid]::NewGuid().ToString('N') + '.log')

            if ($Uninstall) {
                $app = Get-PCVRJKXRUninstaller -Profile $profile -GameDataDir $gameData
                Write-Host '  Complete the Team Beef JKXR uninstaller. Your base game and saves are kept.'
                if (-not $HubConfirmed) { [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open the JKXR uninstaller...') }
                Invoke-PCVRLateProgram -App $app -Arguments ('/NORESTART /LOG="' + $log + '"') -WorkingDirectory $gameData -LogDirectory $work
                if ([IO.File]::Exists((Join-Path $root $profile.VrExe))) {
                    throw 'JKXR is still installed. Complete its uninstaller before retrying.'
                }
                foreach ($name in @('.installed_path', '.installed_version')) { [IO.File]::Delete((Join-Path $InstallerFolder $name)) }
                [IO.File]::Delete((Join-Path $root '.pcvrhub_version'))
                foreach ($name in @('installed_path', 'installed_version')) { Reset-PersistentGameStateValue -Game $profile -Name $name }
                Write-Host ('  ' + $profile.Title + ' removed.') -ForegroundColor Green
            } else {
                Write-Host '  Checking Team Beef JKXR GitHub releases for the latest PCVR setup...' -ForegroundColor Cyan
                $app = Join-Path $work $profile.AssetName
                $manual = Get-PCVRRecoveryInput -PathType Leaf
                if ($manual -and [IO.Path]::GetExtension($manual) -ieq '.exe') {
                    Copy-Item -LiteralPath $manual -Destination $app
                    [void](Set-PCVRRecoveryInput '')
                    $version = ([Diagnostics.FileVersionInfo]::GetVersionInfo($app)).ProductVersion
                    if (-not (Test-IsTrackableInstalledVersion $version)) { $version = Read-PCVRPublisherVersion }
                } else {
                    $release = Resolve-GitHubReleaseAsset -Repo $profile.Repo -AssetPatterns @($profile.AssetPattern) -FallbackUrl $profile.FallbackUrl -FallbackTag $profile.FallbackTag -FallbackAssetName $profile.AssetName -SkipReleasesWithoutMatchingAsset
                    $url = if ($release.Url) { [string]$release.Url } elseif ($release.DownloadUrl) { [string]$release.DownloadUrl } else { $profile.FallbackUrl }
                    $resolvedVer = if ($release.Tag) { [string]$release.Tag } elseif ($release.Version) { [string]$release.Version } else { $profile.FallbackTag }
                    $result = Invoke-SafeDownload -Urls @($url) -Destination $app -Label ('JKXR ' + $resolvedVer + ' setup') -ManualUrl $profile.ReleasePageUrl -AllowSkip:$false -FunctionalPayloadOnly -DisableGitHubAssetReresolution
                    if ([string]$result -notin @('True', 'ok', 'retry')) { throw 'The JKXR setup download did not complete.' }
                    $version = if ([string]$result -eq 'retry') { Read-PCVRPublisherVersion } else { $resolvedVer }
                }
                if (-not (Test-PublisherVrPe $app)) { throw ('Choose the official ' + $profile.AssetName + ' Windows setup EXE, not a web page.') }
                Write-Host ('  Pre-filled destination folder: ' + $gameData) -ForegroundColor Cyan
                Write-Host '  Confirm the path in the Team Beef wizard, finish installation, and close Setup.'
                [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open JKXR Setup...')
                Invoke-PCVRLateProgram -App $app -Arguments ('/SP- /NORESTART /DIR="' + $gameData + '" /LOG="' + $log + '"') -WorkingDirectory $work -LogDirectory $work
                foreach ($req in $profile.Required) {
                    $found = [IO.File]::Exists((Join-Path $root $req))
                    Write-Information ('Non-blocking publisher file observation: ' + $req + '; present=' + $found) -InformationAction SilentlyContinue
                }
                $contract = New-PCVRInstallerContract -Id $profile.Id -GameName $profile.Title -Acquisition External -RequiredInstalledFileGroups @() -PublisherManaged -ReleasePageUrl $profile.ReleasePageUrl -AntivirusNotice
                [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $root -Version $version -Route Default -InstalledPathReceiptPaths @((Join-Path $InstallerFolder '.installed_path')) -InstalledVersionReceiptPaths @((Join-Path $InstallerFolder '.installed_version')) -PublisherExitCode 0)
                Write-Host '  Use Start in VR in the Hub to launch.' -ForegroundColor Green
            }
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
            return
        } catch {
            if ($env:PCVR_HUB_TEST_MODE -eq '1') { throw }
            [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId $profile.Id -InstallerFolder $InstallerFolder -RecoveryPageUrl $profile.ReleasePageUrl)
            $GameDir = ''
        } finally {
            if ($work) { Remove-PCVRInstallerTempSession -Path $work }
        }
    }
}