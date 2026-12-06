# Return the dedicated Hub launcher when a legacy Locate Game value is a
# known obsolete executable in the same recorded folder. Exact path equality
# keeps genuine custom-store overrides intact.
. (Join-Path $PSScriptRoot 'StoreLaunch.ps1')
. (Join-Path $PSScriptRoot 'DawnVRGame.ps1')
. (Join-Path $PSScriptRoot 'GameShortcut.ps1')

function global:Start-PCVRConfiguredRoute {
    param([string]$Path,[string]$Arguments,[string]$Root)
    if ([IO.Path]::GetExtension($Path) -ieq '.ps1') {
        if ($env:PCVR_LINUX_SHIM) {
            & $Path
        } else {
            $invocation = Get-PCVRGameShortcutInvocation $Path $Arguments
            Start-Process -FilePath $invocation.FilePath -ArgumentList $invocation.Arguments -WorkingDirectory $Root -WindowStyle Hidden -ErrorAction Stop
        }
        return
    }
    if ($Arguments) {
        Start-Process -FilePath $Path -ArgumentList $Arguments -WorkingDirectory $Root
    } else {
        Start-Process -FilePath $Path -WorkingDirectory $Root
    }
}

function global:Start-HubDawnVRGame {
    param($Game,[string]$Root)
    $appid=Get-DawnVRSteamAppId -Root $Root
    if(-not $appid){Write-HubActionFailure -Action 'Start DawnVR' -Message 'The complete Original or Remastered game could not be identified. Locate its installed game folder.';return}
    if($Root -match '(?i)[\\/]steamapps[\\/]common[\\/]'){
        Start-Process ('steam://rungameid/'+$appid) -ErrorAction Stop
    }else{
        Start-GameProcess -FilePath (Join-Path $Root 'Life is Strange - Before the Storm.exe') -Arguments '-vrmode OpenVR' -WorkingDirectory $Root -Game $Game
    }
}

function global:Start-OriginalGameImport {
    param($Game)
    $roots=@();try{$roots+=@($global:gameStateMap[$Game.Title].GameDir)}catch{}
    $action=Get-OriginalGameImportAction -Game $Game -Roots $roots
    if(-not $action){Write-HubActionFailure -Action ('Import '+$Game.Title) -Message 'The complete game importer is no longer available. Locate its folder or repair the VR application.';return}
    try{Start-GameProcess -FilePath $action.File -Arguments $action.Arguments -WorkingDirectory $action.Root -Game $Game}
    catch{Write-HubActionFailure -Action ('Import '+$Game.Title) -ErrorRecord $_}
}

function global:Start-HubStoreFallback {
    param($Game,[string]$GameRoot)
    $xbox=Get-PCVRXboxLaunchRegistration -GameRoot $GameRoot -Names (Get-PCVRStoreGameNames $Game)
    if($xbox.IsXbox){
        if(-not $xbox.AppId){
            Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -Message 'Windows could not identify this Xbox game. Start it once from the Xbox app, then try again. The Hub will not redirect this copy to Steam.'
            return
        }
        try { Start-PCVRXboxApplication -AppId $xbox.AppId -Arguments ([string]$Game.LaunchArgs) }
        catch { Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -ErrorRecord $_ }
        return
    }
    if($GameRoot -notmatch '(?i)[\\/]steamapps[\\/]common[\\/]' -and $GameRoot -match '(?i)[\\/](?:GOG Games|GOG Galaxy[\\/]Games|Epic Games|EA Games|Origin Games)[\\/]'){
        Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -Message 'This game belongs to another store and no matching launch action was found. Open it from that store, or use Locate Game to select its start app. The Hub will not redirect this copy to Steam.'
        return
    }
    if($Game.SteamId){
        try{Start-Process ("steam://rungameid/"+[string]$Game.SteamId) -ErrorAction Stop}
        catch{Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -ErrorRecord $_}
        return
    }
    Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -Message 'No verified game or VR launcher is configured for this entry.'
}

function global:Get-ReplacementForObsoleteBaseLaunchOverride {
    param($Game,[string]$InstalledRoot,[string]$LaunchOverride)
    if (-not $Game -or -not $InstalledRoot -or -not $LaunchOverride -or
        -not $Game.GameExe -or -not $Game.LaunchExe -or
        ([string]$Game.GameExe).Equals([string]$Game.LaunchExe,[StringComparison]::OrdinalIgnoreCase)) { return $null }
    try {
        $root = [IO.Path]::GetFullPath($InstalledRoot).TrimEnd([char[]]'\/')
        $saved = [IO.Path]::GetFullPath($LaunchOverride).TrimEnd([char[]]'\/')
        $baseGame = [IO.Path]::GetFullPath((Join-Path $root ([string]$Game.GameExe))).TrimEnd([char[]]'\/')
        $dedicated = [IO.Path]::GetFullPath((Join-Path $root ([string]$Game.LaunchExe))).TrimEnd([char[]]'\/')
        if ($Game.Id -eq 'thehunter-call-of-the-wild-vr') {
            $legacySettings = [IO.Path]::GetFullPath((Join-Path $root 'theHunterCotW VR Settings.exe')).TrimEnd([char[]]'\/')
            $pythonFolder = Join-Path $root 'VR Settings\_internal'
            $pythonRuntime = @(Get-ChildItem -LiteralPath $pythonFolder -Filter 'python*.dll' -File -ErrorAction SilentlyContinue |
                               Where-Object { $_.Name -match '^python[0-9]+\.dll$' } | Select-Object -First 1)
            $supportReady = $true
            foreach ($relative in @('VR Settings\_internal\base_library.zip','VR Settings\_internal\libcrypto-1_1.dll',
                'VR Settings\_internal\ucrtbase.dll','VR Settings\_internal\VCRUNTIME140.dll')) {
                if (-not (Test-Path -LiteralPath (Join-Path $root $relative) -PathType Leaf)) { $supportReady = $false; break }
            }
            if ($saved.Equals($legacySettings,[StringComparison]::OrdinalIgnoreCase) -and
                (Test-Path -LiteralPath $dedicated -PathType Leaf) -and $pythonRuntime.Count -gt 0 -and $supportReady) { return $dedicated }
        }
        if ($saved.Equals($baseGame,[StringComparison]::OrdinalIgnoreCase) -and
            (Test-Path -LiteralPath $dedicated -PathType Leaf)) { return $dedicated }
    } catch {}
    return $null
}

# Some publisher mods must enter a Steam-owned copy through Steam so the
# store launcher can supply its authentication/session context. Keep this
# conditional for titles that also expose an unverified non-Steam fallback:
# a user with an Xbox/GOG path must never be redirected to a Steam license
# they may not own. SteamLaunchOnly remains the unconditional legacy route.
function global:Test-UseSteamBootstrapForInstall {
    param($Game,[string]$GameRoot)
    if (-not $Game -or -not $Game.SteamId) { return $false }
    $xbox=Get-PCVRXboxLaunchRegistration -GameRoot $GameRoot -Names (Get-PCVRStoreGameNames $Game)
    if($xbox.IsXbox){return $false}
    if($GameRoot -notmatch '(?i)[\\/]steamapps[\\/]common[\\/]' -and $GameRoot -match '(?i)[\\/](?:GOG Games|GOG Galaxy[\\/]Games|Epic Games|EA Games|Origin Games)[\\/]'){return $false}
    if ($Game.SteamLaunchOnly) { return $true }
    if (-not $Game.SteamLaunchForSteamInstall -or [string]::IsNullOrWhiteSpace($GameRoot)) { return $false }
    if($Game.Id -eq 'dead-space-2-vr'){
        $marker=Join-Path $GameRoot '.pcvrhub_deadspace2_store.txt'
        if(Test-Path -LiteralPath $marker -PathType Leaf){
            $store=[IO.File]::ReadAllText($marker).Trim()
            if($store -in @('Steam','EA')){return $store -eq 'Steam'}
        }
    }
    if($Game.Id -eq 'tomb-raider-legend-vr'){
        $marker=Join-Path $GameRoot '.pcvrhub_trl_store.txt'
        if(Test-Path -LiteralPath $marker -PathType Leaf){$store=[IO.File]::ReadAllText($marker).Trim();if($store -in @('Steam','GOG')){return $store -eq 'Steam'}}
    }
    try {
        $normal = [IO.Path]::GetFullPath($GameRoot).Replace('/','\')
        return ($normal.IndexOf('\steamapps\common\',[StringComparison]::OrdinalIgnoreCase) -ge 0)
    } catch { return $false }
}

# A Locate Game record may still point at the ordinary game executable. For
# publisher titles that explicitly require Steam's session/bootstrap, that
# stale base-EXE override must not outrank the Steam launch route. A genuinely
# different executable selected by the user remains authoritative.
function global:Test-IgnoreBaseLaunchOverrideForSteamBootstrap {
    param($Game,[string]$InstalledRoot,[string]$LaunchOverride)
    if (-not (Test-UseSteamBootstrapForInstall -Game $Game -GameRoot $InstalledRoot) -or
        -not $Game.GameExe -or [string]::IsNullOrWhiteSpace($LaunchOverride)) { return $false }
    try {
        # Path.Combine does not require the recorded drive to be mounted while
        # we compare a persisted Locate Game value. Join-Path would reject an
        # otherwise valid stale/non-local drive before equality can be tested.
        $baseExe=[IO.Path]::GetFullPath([IO.Path]::Combine($InstalledRoot,([string]$Game.GameExe))).TrimEnd([char[]]'\/')
        $saved=[IO.Path]::GetFullPath($LaunchOverride).TrimEnd([char[]]'\/')
        return $saved.Equals($baseExe,[StringComparison]::OrdinalIgnoreCase)
    } catch { return $false }
}

# A title-specific Hub launch controller is the authoritative Start in VR
# route. A persisted Locate Game/base-EXE value describes where the game is,
# not how its VR runtime must be started. Letting that generic override run
# first bypasses required orchestration such as KCD1VR's Steam +exec configs.
function global:Test-AllowGenericLaunchOverride {
    param($Game)
    # The old Titanfall alpha may have persisted NorthstarLauncher.exe as a
    # launch override. The replacement always opens CircuitLord's app.
    return [bool]($Game -and -not $Game.HubLaunchScript -and -not $Game.PreferDedicatedLaunchExe -and $Game.Id -ne 'titanfall-2-vr')
}

# Optional Hub-side launch controller for a publisher runtime that must remain
# in the game folder. This lets a Hub update repair launch/recovery behavior
# immediately without rewriting an already installed third-party runtime.
function global:Get-LocatedPublisherLaunchInvocation {
    param($Game)
    if(-not $Game -or $Game.TwoMods -or -not(Get-Command Read-PersistentGameStateValue -ErrorAction SilentlyContinue) -or (Read-PersistentGameStateValue -Game $Game -Name 'located_launch_explicit') -ne '1'){return $null}
    $root=Read-PersistentGameStateValue -Game $Game -Name 'located_vr_root'
    $base=Read-PersistentGameStateValue -Game $Game -Name 'base_game_path'
    $target=Read-PersistentGameStateValue -Game $Game -Name 'located_launch_exe'
    $active=Read-PersistentGameStateValue -Game $Game -Name 'installed_path'
    if($active -and $active -ine $root -and $active -ine $base){return $null}
    if(-not $root -or -not $target -or -not [IO.File]::Exists($target) -or
       -not [IO.Path]::GetFullPath($target).StartsWith(([IO.Path]::GetFullPath($root).TrimEnd([char[]]'\/')+'\'),[StringComparison]::OrdinalIgnoreCase) -or
       -not (Test-LocatedVrRuntime -Game $Game -Root $root) -or
       ($base -and -not(Test-BaseGameInstallProof -Game $Game -Root $base))){return $null}
    $cwd=Read-PersistentGameStateValue -Game $Game -Name 'located_launch_workdir'
    if(-not $cwd -or -not [IO.Directory]::Exists($cwd)){$cwd=Split-Path $target -Parent}
    return [pscustomobject]@{FilePath=$target;Arguments=[string](Read-PersistentGameStateValue -Game $Game -Name 'located_launch_args');WorkingDirectory=$cwd}
}

function global:Get-HubLaunchScriptInvocation {
    param($Game,[string]$GameRoot)
    if (-not $Game -or -not $Game.HubLaunchScript -or [string]::IsNullOrWhiteSpace($GameRoot)) { return $null }
    try {
        $coreRoot=Split-Path -Parent $PSScriptRoot
        $scriptPath=[IO.Path]::GetFullPath((Join-Path $coreRoot ([string]$Game.HubLaunchScript)))
        $launchRoot=[IO.Path]::GetFullPath((Join-Path $GameRoot ([string]$Game.HubLaunchSubdirectory)))
        $runtimeRoot=if($Game.HubLaunchRuntimeRoot){Resolve-VrInstallRoot ([string]$Game.HubLaunchRuntimeRoot)}else{[IO.Path]::GetFullPath((Join-Path $GameRoot ([string]$Game.HubLaunchRuntimeSubdirectory)))}
        if($Game.Id -in @('balatro-vr','ff7-remake-intergrade-vr') -and (Get-Command Read-PersistentGameStateValue -ErrorAction SilentlyContinue)){
            $locatedRuntime=Read-PersistentGameStateValue -Game $Game -Name 'located_vr_root'
            if($locatedRuntime -and (Test-LocatedVrRuntime -Game $Game -Root $GameRoot)){$runtimeRoot=[string]$locatedRuntime}
        }
        if (-not(Test-Path -LiteralPath $scriptPath -PathType Leaf) -or
            -not(Test-Path -LiteralPath $launchRoot -PathType Container) -or
            -not(Test-Path -LiteralPath $runtimeRoot -PathType Container)) { return $null }
        if($Game.SeparateLauncherBaseGame -and -not (Test-Path -LiteralPath (Join-Path $runtimeRoot 'PCVR-Launcher\launch.json')) -and (Get-Command Read-PersistentGameStateValue -ErrorAction SilentlyContinue)){
            $locatedBase=Read-PersistentGameStateValue -Game $Game -Name 'base_game_path'
            if($locatedBase -and (Test-BaseGameInstallProof -Game $Game -Root $locatedBase)){$launchRoot=[string]$locatedBase}
        }
        # Windows command-line parsing treats a backslash immediately before a
        # closing quote as an escape. Directory roots may end in backslashes;
        # double those trailing runs so the next named argument stays separate.
        $quotedLaunchRoot=$launchRoot -replace '(\\+)$','${1}${1}'
        $quotedRuntimeRoot=$runtimeRoot -replace '(\\+)$','${1}${1}'
        $arguments="-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`" -GameDirectory `"$quotedLaunchRoot`" -RuntimeRoot `"$quotedRuntimeRoot`""
        if($Game.HubLaunchWindowStyle -eq 'Hidden'){$arguments='-WindowStyle Hidden '+$arguments}
        [pscustomobject]@{FilePath='powershell.exe';Arguments=$arguments;WorkingDirectory=$launchRoot;ScriptPath=$scriptPath;RuntimeRoot=$runtimeRoot}
    } catch { return $null }
}

# Launch a VR-installed game using the most reliable method we
# have for it. Priority:
#   1. LaunchExe with optional LaunchArgs, run from the detected
#      install folder (gameDir from the last Check Installed scan).
#      Used for depot-installed games that need specific launch
#      parameters (Gunfire's -vrmode OpenVR, BMS's MO2 profile).
#   2. Fall back to Steam if SteamId is set - works for the
#      majority of native VR mods (REFramework, UEVR, Luke Ross
#      etc.) that auto-inject when the game starts.
#   3. If neither route is valid, report the launch failure. A Play
#      action never opens an installer or web page as a fallback.
function global:Get-DishonoredGogGalaxyLaunch {
    param([string]$GameRoot)
    if (-not $GameRoot -or -not (Test-Path -LiteralPath (Join-Path $GameRoot 'Binaries\Win32\Dishonored.exe') -PathType Leaf)) { return $null }
    $id = $null
    foreach ($info in @(Get-ChildItem -LiteralPath $GameRoot -Filter 'goggame-*.info' -File -ErrorAction SilentlyContinue)) {
        try {
            $metadata = Get-Content -LiteralPath $info.FullName -Raw -ErrorAction Stop | ConvertFrom-Json
            $candidate = if ($metadata.rootGameId) { ''+$metadata.rootGameId } else { ''+$metadata.gameId }
            if ($candidate -match '^[0-9]+$') { $id = $candidate; break }
        } catch {}
    }
    if (-not $id) { return $null }
    $clients = @()
    foreach ($key in @('HKLM:\SOFTWARE\GOG.com\GalaxyClient\paths','HKCU:\SOFTWARE\GOG.com\GalaxyClient\paths','HKLM:\SOFTWARE\WOW6432Node\GOG.com\GalaxyClient\paths')) {
        if (-not (Test-Path -LiteralPath $key -ErrorAction SilentlyContinue)) { continue }
        $entry=Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
        if ($entry -and $entry.client) { $clients += [string]$entry.client }
    }
    if (${env:ProgramFiles(x86)}) { $clients += (Join-Path ${env:ProgramFiles(x86)} 'GOG Galaxy\GalaxyClient.exe') }
    if ($env:ProgramFiles) { $clients += (Join-Path $env:ProgramFiles 'GOG Galaxy\GalaxyClient.exe') }
    foreach ($candidate in @($clients | Where-Object { $_ } | Select-Object -Unique)) {
        $exe = if ((Split-Path -Leaf $candidate) -ieq 'GalaxyClient.exe') { $candidate } else { Join-Path $candidate 'GalaxyClient.exe' }
        if (Test-Path -LiteralPath $exe -PathType Leaf) {
            return @{ File=$exe; Arguments=@('/command=runGame',("/gameId="+$id),("/path=`""+$GameRoot+"`"")) }
        }
    }
    return $null
}

function global:Test-HubDirectVrLaunchEvidence {
    param($Game,[string]$Root)
    if (-not $Game.LaunchRequiresVrEvidence) { return $true }
    if ([string]::IsNullOrWhiteSpace($Root)) { return $false }
    if ($Game.SeparateLauncherBaseGame) {
        return [bool](Test-VrInstallEvidenceContract -Game $Game -Root $Root)
    }
    return [bool]((Test-BaseGameInstallProof -Game $Game -Root $Root) -and
        (Test-VrInstallEvidenceContract -Game $Game -Root $Root))
}

# The two Descent ports keep licensed HOG data in the retail folder and put
# their own publisher launchers in its VR child (or in Documents if unwritable).
# A fresh Hub has no portable path receipt, so resolve both roots explicitly.
function global:Get-DescentVrLaunchTarget {
    param($Game)
    if (-not $Game -or $Game.Id -notin @('descent-vr','descent-2-vr')) { return $null }
    $isD2 = $Game.Id -eq 'descent-2-vr'
    $launcherName = if ($isD2) { 'Descent 2 VR.cmd' } else { 'Descent VR.cmd' }
    $engineName = if ($isD2) { 'd2x-redux.exe' } else { 'd1x-redux.exe' }
    $hogName = if ($isD2) { 'descent2.hog' } else { 'descent.hog' }
    $companionName = if ($isD2) { 'descent2.ham' } else { 'descent.pig' }
    $candidates = New-Object System.Collections.Generic.List[string]
    try { $saved = Read-InstalledPath -Game $Game; if ($saved) { $candidates.Add([string]$saved) } } catch {}
    try {
        $state = $global:gameStateMap[$Game.Title]
        if ($state -and $state.GameDir) { $candidates.Add([string]$state.GameDir) }
    } catch {}
    if ($Game.VrInstallRoot) { $candidates.Add([string]$Game.VrInstallRoot) }
    try {
        foreach ($base in @(Expand-DrivePaths $Game.FallbackPaths)) { if ($base) { $candidates.Add([string]$base) } }
    } catch {}
    try {
        if ($Game.SteamFolder -and (Get-Command Get-HubSteamLibraries -ErrorAction SilentlyContinue)) {
            foreach ($library in @(Get-HubSteamLibraries)) {
                if ($library) { $candidates.Add((Join-Path $library ('steamapps\common\' + $Game.SteamFolder))) }
            }
        }
    } catch {}
    $seen = @{}
    foreach ($candidate in $candidates) {
        try {
            $candidateRoot = [IO.Path]::GetFullPath($candidate)
            foreach ($root in @($candidateRoot,(Join-Path $candidateRoot 'VR'))) {
                $key = $root.TrimEnd([char[]]'\/').ToLowerInvariant()
                if ($seen.ContainsKey($key)) { continue }
                $seen[$key] = $true
                $launcher = Join-Path $root $launcherName
                if (-not (Test-Path -LiteralPath $launcher -PathType Leaf) -or
                    -not (Test-VrInstallEvidenceContract -Game $Game -Root $root)) { continue }
                $lines = @(Get-Content -LiteralPath $launcher -ErrorAction Stop)
                $startPattern = '^start\s+""\s+"\.\\' + [regex]::Escape($engineName) + '"\s+-hogdir\s+"%HOGDIR%"\s+-vr(?:\s|$)'
                if (-not @($lines | Where-Object { $_ -match $startPattern }).Count) { continue }
                $dataLine = @($lines | Where-Object { $_ -match '^set "HOGDIR=(.+)"$' } | Select-Object -First 1)
                if ($dataLine.Count -ne 1 -or $dataLine[0] -notmatch '^set "HOGDIR=(.+)"$') { continue }
                $dataValue = [string]$Matches[1]
                $dataValue = $dataValue.Replace('%~dp0',($root.TrimEnd([char[]]'\/') + '\'))
                if (-not [IO.Path]::IsPathRooted($dataValue)) { continue }
                $dataRoot = [IO.Path]::GetFullPath($dataValue)
                if (-not (Test-Path -LiteralPath (Join-Path $dataRoot $hogName) -PathType Leaf) -or
                    -not (Test-Path -LiteralPath (Join-Path $dataRoot $companionName) -PathType Leaf)) { continue }
                return [pscustomobject]@{FilePath=$launcher;WorkingDirectory=$root;DataRoot=$dataRoot}
            }
        } catch {}
    }
    return $null
}

# HotD2VR installs a separate publisher runtime. Its copied Hod2.exe is
# source game data and must never become the Hub's VR launch target.
function global:Get-HotD2PC2VRLaunchTarget {
    param($Game)
    if(-not $Game -or $Game.Id -ne 'house-of-the-dead-2-original-vr'){return $null}
    $roots=@()
    $st=if($global:gameStateMap){$global:gameStateMap[$Game.Title]}else{$null}
    if($st -and $st.ModBRoot){$roots+=@([string]$st.ModBRoot)}
    if(Get-Command Read-PersistentGameStateValue -ErrorAction SilentlyContinue){try{$roots+=@(Read-PersistentGameStateValue -Game $Game -Name 'mod_b_path')}catch{}}
    try{$roots+=@(Read-InstalledPath -Game $Game)}catch{}
    foreach($root in @($roots|Where-Object{$_}|Select-Object -Unique)){
        $ready=$true
        foreach($relative in @('Hod2.exe','Config.exe','vr\Start-PC2VR.ps1','vr\HOTD2VR.exe','vr\HOTD2Bridge.dll','vr\openxr_loader.dll','vr\injector.exe','vr\gun.obj','vr\gun.mtl','vr\gun.bmp','.pcvrhub_hotd2pc2vr_ownership.csv','.pcvrhub_version_b')){
            if(-not(Test-Path -LiteralPath (Join-Path $root $relative) -PathType Leaf)){$ready=$false;break}
        }
        if($ready){return [pscustomobject]@{FilePath='powershell.exe';Arguments='-NoProfile -ExecutionPolicy Bypass -File "'+(Join-Path $root 'vr\Start-PC2VR.ps1')+'"';WorkingDirectory=Join-Path $root 'vr';Controller=Join-Path $root 'vr\Start-PC2VR.ps1';Root=$root}}
    }
    return $null
}
function global:Get-HotD2VrLaunchTarget {
    param($Game)
    if (-not $Game -or $Game.Id -ne 'house-of-the-dead-2-original-vr') { return $null }
    $roots = @()
    if($Game.TwoModsIndependentRoots){
        try{$roots+=@(Read-PersistentGameStateValue -Game $Game -Name 'mod_a_path')}catch{}
        try{if($global:gameStateMap[$Game.Title].ModARoot){$roots+=@([string]$global:gameStateMap[$Game.Title].ModARoot)}}catch{}
    }
    try { $roots += @(Read-InstalledPath -Game $Game) } catch {}
    try {
        $state = if ($global:gameStateMap) { $global:gameStateMap[$Game.Title] }
        if ($state -and $state.GameDir) { $roots += @([string]$state.GameDir) }
    } catch {}
    try {
        $desktop = if ($env:PCVR_HUB_TEST_MODE -eq '1') { $env:PCVR_HOTD_TEST_DESKTOP } else { [Environment]::GetFolderPath('DesktopDirectory') }
        $linkPath = if ($desktop) { Join-Path $desktop 'Play HotD2VR.lnk' }
        if ($linkPath -and (Test-Path -LiteralPath $linkPath -PathType Leaf)) {
            $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($linkPath)
            $target = [string]$shortcut.TargetPath
            if (([string]$shortcut.Arguments).Trim() -ieq '/play') {
                if ($target -and (Split-Path -Leaf $target) -ieq 'HotD2VR.exe') {
                    $roots += @(Split-Path -Parent $target)
                } elseif (-not $target -and $shortcut.WorkingDirectory -and
                    (Test-Path -LiteralPath (Join-Path ([string]$shortcut.WorkingDirectory) 'HotD2VR.exe') -PathType Leaf)) {
                    # Some publisher shortcuts expose no TargetPath through
                    # WScript.Shell, but retain the exact /play work folder.
                    $roots += @([string]$shortcut.WorkingDirectory)
                }
            }
        }
    } catch {}
    if ($Game.VrInstallRoot) { $roots += @([string]$Game.VrInstallRoot) }
    foreach ($candidate in @($roots | Where-Object { $_ } | Select-Object -Unique)) {
        try {
            $root = [IO.Path]::GetFullPath([Environment]::ExpandEnvironmentVariables([string]$candidate))
            if ($global:HubFileSystemLabRoot) {
                $labPrefix=[IO.Path]::GetFullPath([string]$global:HubFileSystemLabRoot).TrimEnd([char[]]'\/')+[IO.Path]::DirectorySeparatorChar
                if (-not $root.StartsWith($labPrefix,[StringComparison]::OrdinalIgnoreCase)) { continue }
            }
            $launcher = Join-Path $root 'HotD2VR.exe'
            $manifestPath = Join-Path $root 'install.json'
            $versionPath = Join-Path $root '.pcvrhub_version'
            $routeProof=$Game
            if($Game.ModARequiredFileGroups){$routeProof=@{VrInstallEvidence=(@('HotD2VR.exe')+@($Game.ModARequiredFileGroups))}}
            if (-not (Test-Path -LiteralPath $launcher -PathType Leaf) -or
                -not (Test-Path -LiteralPath $manifestPath -PathType Leaf) -or
                -not (Test-Path -LiteralPath $versionPath -PathType Leaf) -or
                -not (Test-VrInstallEvidenceContract -Game $routeProof -Root $root)) { continue }
            $manifest = Get-Content -LiteralPath $manifestPath -Raw -ErrorAction Stop | ConvertFrom-Json
            $version = (Get-Content -LiteralPath $versionPath -Raw -ErrorAction Stop).Trim()
            if ($manifest.product -ne 'HotD2VR' -or $manifest.release -ne $version -or
                -not $manifest.root -or
                [IO.Path]::GetFullPath([string]$manifest.root).TrimEnd([char[]]'\/') -ine
                    $root.TrimEnd([char[]]'\/')) { continue }
            return [pscustomobject]@{FilePath=$launcher;Arguments='/play';WorkingDirectory=$root}
        } catch {}
    }
    return $null
}

# The publisher keeps Unleashed outside Quake. Its own shortcut specifies
# both base directories; launching ironwail.exe without them can open flat
# Quake or miss the licensed game data.
function global:Get-QuakeUnleashedLaunchTarget {
    param($Game, $State=$null)
    if (-not $Game -or $Game.Title -ne 'Quake VR') { return $null }
    $roots=@()
    if ($State -and $State.ModCRoot) { $roots+=@([string]$State.ModCRoot) }
    try {
        $receipt=Join-Path $script:scriptDir 'QuakeVR\.installed_path_unleashed'
        if (Test-Path -LiteralPath $receipt -PathType Leaf) {
            $roots+=@((Get-Content -LiteralPath $receipt -Raw -ErrorAction Stop).Trim())
        }
    } catch {}
    try {
        $desktop=[Environment]::GetFolderPath('Desktop')
        if ($env:PCVR_HUB_TEST_MODE -eq '1' -and $env:PCVR_QUAKEU_TEST_DESKTOP) {
            $desktop=[string]$env:PCVR_QUAKEU_TEST_DESKTOP
        }
        $link=Join-Path $desktop 'Quake VR Unleashed.lnk'
        if (Test-Path -LiteralPath $link -PathType Leaf) {
            $shortcut=(New-Object -ComObject WScript.Shell).CreateShortcut($link)
            if ([IO.Path]::GetFileName([string]$shortcut.TargetPath) -ieq 'ironwail.exe') {
                $roots+=@(Split-Path -Parent ([string]$shortcut.TargetPath))
            }
        }
    } catch {}
    $roots+=@((Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Programs\QuakeVR'))
    foreach ($candidate in @($roots | Where-Object { $_ } | Select-Object -Unique)) {
        try {
            $root=[IO.Path]::GetFullPath([string]$candidate).TrimEnd([char[]]'\/')
            foreach ($relative in @('ironwail.exe','ironwail.pak','openxr_loader.dll','quakevr\progs.dat','install.json','setup\QuakeVR-Setup.exe')) {
                if (-not (Test-Path -LiteralPath (Join-Path $root $relative) -PathType Leaf)) { throw 'Incomplete runtime' }
            }
            $manifest=Get-Content -LiteralPath (Join-Path $root 'install.json') -Raw -ErrorAction Stop | ConvertFrom-Json
            if ($manifest.product -cne 'Quake VR: Unleashed' -or [string]$manifest.version -notmatch '^1\.\d+\.\d+') { continue }
            $versionFile=Join-Path $root '.pcvrhub_version_c'
            if (Test-Path -LiteralPath $versionFile -PathType Leaf) {
                $version=(Get-Content -LiteralPath $versionFile -Raw -ErrorAction Stop).Trim()
                if ([string]$manifest.version -notmatch ('^'+[regex]::Escape($version)+'\b')) { continue }
            }
            $base=[IO.Path]::GetFullPath([string]$manifest.quakeDir).TrimEnd([char[]]'\/')
            $original=((Test-Path -LiteralPath (Join-Path $base 'id1\PAK0.PAK') -PathType Leaf) -and
                       (Test-Path -LiteralPath (Join-Path $base 'id1\PAK1.PAK') -PathType Leaf))
            $rerelease=(Test-Path -LiteralPath (Join-Path $base 'rerelease\id1\PAK0.PAK') -PathType Leaf)
            if (-not ($original -or $rerelease)) { continue }
            $args='-basedir "'+$base+'" -basedir "'+$root+'" -game quakevr'
            return [pscustomobject]@{FilePath=(Join-Path $root 'ironwail.exe');Arguments=$args;WorkingDirectory=$root}
        } catch {}
    }
    return $null
}

function global:Get-HubVrLaunchIndicatorTarget {
    param([System.Windows.DependencyObject]$Hit)
    try {
        $node = if ($Hit) { $Hit } else { [System.Windows.Input.Mouse]::DirectlyOver }
        $candidate = $null
        for ($depth=0; $node -and $depth -lt 12; $depth++) {
            if ($node -is [System.Windows.FrameworkElement] -and
                $node.Resources.Contains('gameData') -and $node.Resources.Contains('btnBorder')) {
                return $node.Resources.Item('btnBorder')
            }
            if ($node -is [System.Windows.FrameworkElement] -and $node.IsVisible -and
                $node.ActualWidth -ge 24 -and $node.ActualWidth -le 420 -and
                $node.ActualHeight -ge 20 -and $node.ActualHeight -le 75 -and
                ($node -is [System.Windows.Controls.Border] -or $node -is [System.Windows.Controls.Button])) {
                if ($node.Resources.Contains('launchMode')) { return $node }
                if ($node.Resources.Contains('ownerCard')) {
                    $owner = $node.Resources.Item('ownerCard')
                    if ($owner -and $owner.Resources.Contains('reloadPill') -and
                        [object]::ReferenceEquals($node, $owner.Resources.Item('reloadPill'))) { return $node }
                    if ($owner -and $owner.Resources.Contains('btnBorder')) {
                        return $owner.Resources.Item('btnBorder')
                    }
                }
                if ($node -is [System.Windows.Controls.Button]) { return $node }
                if (-not $candidate -or $node.ActualWidth -gt $candidate.ActualWidth) { $candidate = $node }
            }
            $node = [System.Windows.Media.VisualTreeHelper]::GetParent($node)
        }
        return $candidate
    } catch { }
    return $null
}

function global:Start-GameInVR {
    param(
        $Game,
        # For DualMode games (REPO VR, CW VR): "Current" launches the
        # Thunderstore mod inside the Steam library via the regular
        # Steam protocol; "Depot" launches the pinned legacy install
        # directly from C:\Games\<Name> VR\ with DepotLaunchArgs.
        # Unset = use normal priority-chain detection (default).
        [string]$Mode = $null,
        $IndicatorTarget = $null
    )

    $launchIndicatorToken = $null
    $launchIndicatorStarted = [datetime]::UtcNow
    try {
        $launchIndicatorTarget = if ($IndicatorTarget) { $IndicatorTarget } else { Get-HubVrLaunchIndicatorTarget }
        if ($launchIndicatorTarget) {
            $rightInset = 0.0
            if ($launchIndicatorTarget.Resources.Contains('ownerCard')) {
                $owner = $launchIndicatorTarget.Resources.Item('ownerCard')
                if ($owner -and $owner.Resources.Contains('btnBorder') -and
                    [object]::ReferenceEquals($launchIndicatorTarget, $owner.Resources.Item('btnBorder')) -and
                    $owner.Resources.Contains('reloadPill')) {
                    $pill = $owner.Resources.Item('reloadPill')
                    if ($pill -and $pill.Visibility -eq [System.Windows.Visibility]::Visible) {
                        $rightInset = [double]$pill.ActualWidth
                    }
                }
            }
            $launchIndicatorToken = Start-HubActionIndicator -Target $launchIndicatorTarget -DelayMilliseconds 0 -RightInset $rightInset -FitTargetEdges
        }
    } catch { }
    try {

    if ($Game.InstallerConflictProbe) {
        $base = $global:gameStateMap[$Game.Title].GameDir
        if ($base -and (Test-Path -LiteralPath (Join-Path $base $Game.InstallerConflictProbe)) -and
            ((Test-Path -LiteralPath (Join-Path $base 'xinput1_3.dll')) -or (Test-Path -LiteralPath (Join-Path $base 'xinput1_4.dll')))) {
            Write-HubActionFailure -Action 'Start in VR' -Message 'Remove GrayHorizon through its Hub section before starting another injector.'
            return
        }
    }
    # Track this launch in the play history FIRST, before any launch path
    # returns. Most-recent-first ringbuffer (max 8). A game permanently
    # hidden from its Recently Played tile is deliberately not re-added.
    # Tests use an isolated state root, so production history is untouched.
    if ($Game -and $Game.Title) {
        try {
            $gameId = Get-HubGameStateId -Game $Game
            $historyChanged = Add-HubRecentlyPlayedGame -Title $Game.Title -GameId $gameId
            # Rebuild the Recently Played row so the launch becomes
            # visible immediately, without waiting for a Hub restart.
            if ($historyChanged -and (Get-Command Build-RecentlyPlayed -ErrorAction SilentlyContinue)) {
                try { Build-RecentlyPlayed } catch { }
            }
            if ($historyChanged -and (Get-Command Refresh-LibraryRecentPlacement -ErrorAction SilentlyContinue)) {
                try { Refresh-LibraryRecentPlacement } catch { }
            }
        } catch { }
    }

    if ($Game.ExternalVrStartApp) {
        $vrStartApp = Get-ExternalVrStartApp -Game $Game
        if (-not $vrStartApp) {
            Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -Message 'The saved VR mod start app is missing. Choose it again on this game page.'
            return
        }
        try {
            Start-GameProcess -FilePath $vrStartApp -WorkingDirectory (Split-Path -Parent $vrStartApp) -Game $Game
            try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized } } catch {}
        } catch { Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -ErrorRecord $_ }
        return
    }

    if ($Game.Id -eq 'house-of-the-dead-2-original-vr') {
        $hotdState=if($global:gameStateMap){$global:gameStateMap[$Game.Title]}else{$null}
        $pc2vrChosen=$Mode -eq 'ModB' -or (-not $Mode -and $hotdState -and $hotdState.ModBPresent -and -not $hotdState.ModAPresent)
        $hotdLaunch = if($pc2vrChosen){Get-HotD2PC2VRLaunchTarget -Game $Game}else{Get-HotD2VrLaunchTarget -Game $Game}
        if (-not $hotdLaunch) {
            Write-HubActionFailure -Action 'Start The House of the Dead 2 in VR' -Message 'The HotD2VR launcher or its installed VR copy is incomplete. Run the installer or scan games again.'
            return
        }
        try {
            Start-GameProcess -FilePath $hotdLaunch.FilePath -Arguments $hotdLaunch.Arguments `
                -WorkingDirectory $hotdLaunch.WorkingDirectory -Game $Game
            try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized } } catch {}
        } catch {
            Write-HubActionFailure -Action 'Start The House of the Dead 2 in VR' -ErrorRecord $_
        }
        return
    }

    if ($Game.Title -eq 'Quake VR' -and ($Mode -eq 'ModC' -or
        (-not $Mode -and $global:gameStateMap[$Game.Title].ModCPresent))) {
        $target=Get-QuakeUnleashedLaunchTarget -Game $Game -State $global:gameStateMap[$Game.Title]
        if (-not $target) {
            Write-HubActionFailure -Action 'Start Quake VR Unleashed in VR' -Message 'The Unleashed installation or its original Quake data is incomplete. Run the installer or scan games again.'
            return
        }
        try {
            Start-GameProcess -FilePath $target.FilePath -Arguments $target.Arguments -WorkingDirectory $target.WorkingDirectory -Game $Game
            try { if ($global:window) { $global:window.WindowState=[System.Windows.WindowState]::Minimized } } catch {}
        } catch { Write-HubActionFailure -Action 'Start Quake VR Unleashed in VR' -ErrorRecord $_ }
        return
    }

    if ($Game.Id -in @('descent-vr','descent-2-vr')) {
        $descentLaunch = Get-DescentVrLaunchTarget -Game $Game
        if (-not $descentLaunch) {
            Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -Message 'The Descent VR launcher or its original game data is incomplete. Run the installer or scan games again.'
            return
        }
        try {
            Start-GameProcess -FilePath $descentLaunch.FilePath -WorkingDirectory $descentLaunch.WorkingDirectory -Game $Game
            try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized } } catch {}
        } catch {
            Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -ErrorRecord $_
        }
        return
    }

    # The Elden Ring motion entry never executes its historical common
    # launcher. Older copies of that file contain a console choice between
    # Hotbite and ERVR. Even a generic Current/Depot launch is kept inside
    # the Hub: try the installed payloads directly and otherwise point back
    # to the two explicit Play buttons.
    if ($Game.EldenRingDirectMotionLaunch -and $Mode -in @('Current','Depot')) {
        $erState = $global:gameStateMap[$Game.Title]
        $erRoot = if ($Mode -eq 'Depot') {
            if ($erState -and $erState.DepotDir) { [string]$erState.DepotDir } else { [string]$Game.DepotPath }
        } else {
            if ($erState -and $erState.CurrentDir) { [string]$erState.CurrentDir } else { [string]$erState.GameDir }
        }
        foreach ($erKind in @('Hotbite','ERVR')) {
            if ($erRoot -and (Invoke-EldenRingDirectMotionLaunch -Kind $erKind -GameDir $erRoot)) {
                try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized } } catch {}
                return
            }
        }
        try { [void](Show-EldenRingSaveMessage -Text 'Use Play Hotbite or Play ERVR on this page. The Hub will not reopen the obsolete console chooser.' -Title 'Choose the Elden Ring VR mod' -Icon Information) } catch {}
        return
    }

    # The detail page exposes every installed Current/Depot x Hotbite/ERVR
    # coordinate independently. Never guess the other axis after the user has
    # clicked one of these exact actions.
    if ($Game.RouteModMatrix -and $Game.EldenRingDirectMotionLaunch -and $Mode -match '^(Current|Depot)Mod([AB])$') {
        $route = [string]$matches[1]
        $slot = [string]$matches[2]
        $matrixState = $global:gameStateMap[$Game.Title]
        $matrixRoot = if ($route -eq 'Depot') { [string]$matrixState.DepotRoot } else { [string]$matrixState.CurrentRoot }
        if (-not $matrixRoot) { $matrixRoot = if ($route -eq 'Depot') { [string]$matrixState.DepotDir } else { [string]$matrixState.CurrentDir } }
        $matrixKind = if ($slot -eq 'B') { 'ERVR' } else { 'Hotbite' }
        if ($matrixRoot -and (Invoke-EldenRingDirectMotionLaunch -Kind $matrixKind -GameDir $matrixRoot)) {
            try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized } } catch {}
            return
        }
        try { [void](Show-EldenRingSaveMessage -Text "$route + $matrixKind is no longer complete. Run the installer or Scan games again." -Title 'Elden Ring VR route not ready' -Icon Warning) } catch {}
        return
    }

    # An explicit publisher starter is different from an automatically saved
    # base EXE. Revalidate the complete associated mod on every click.
    if(-not $Mode -and -not $Game.TwoMods -and (Get-Command Get-LocatedPublisherLaunchInvocation -ErrorAction SilentlyContinue)){
        $selectedLaunch=Get-LocatedPublisherLaunchInvocation -Game $Game
        if($selectedLaunch){
            try{Start-GameProcess -FilePath $selectedLaunch.FilePath -Arguments $selectedLaunch.Arguments -WorkingDirectory $selectedLaunch.WorkingDirectory -Game $Game}
            catch{Write-HubActionFailure -Action ('Start '+$Game.Title+' in VR') -ErrorRecord $_}
            return
        }
    }
    # A single installed PEAK variant still uses the ordinary card click.
    # Resolve it here once for every surface (card and detail page): prefer
    # the recommended 2.1.a depot when no current copy is present, and fall
    # back to the legacy depot only when it is the sole detected choice.
    if (-not $Mode -and $Game.DualMode) {
        $autoState = $global:gameStateMap[$Game.Title]
        if ($autoState -and $autoState.DepotPresent -and -not $autoState.CurrentPresent) {
            $Mode = "Depot"
        } elseif ($Game.Id -in @('thehunter-call-of-the-wild-vr','bendy-vr','cyberpunk-2077') -and $autoState -and $autoState.CurrentPresent) {
            $Mode = 'Current'
        } elseif ($Game.LegacyDepotLaunchExe -and (-not $autoState -or (-not $autoState.CurrentPresent -and -not $autoState.DepotPresent))) {
            foreach ($cand in (Get-LegacyDepotCandidatePaths -Game $Game)) {
                if (Test-LegacyDepotRouteReady -Game $Game -Root $cand) {
                    $Mode = "LegacyDepot"; break
                }
            }
        }
    }

    # A breaking-update title may retain its original depot as a third,
    # detail-page-only choice. It deliberately stays outside DualMode:
    # the normal Depot half is reserved for the last confirmed snapshot.
    if ($Mode -eq "LegacyDepot" -and $Game.LegacyDepotLaunchExe) {
        $legacyRoot = $null
        $legacyExe = $null
        foreach ($cand in (Get-LegacyDepotCandidatePaths -Game $Game)) {
            if (-not $cand) { continue }
            $tryExe = Join-Path $cand $Game.LegacyDepotLaunchExe
            if (Test-LegacyDepotRouteReady -Game $Game -Root $cand) {
                $legacyRoot = $cand; $legacyExe = $tryExe; break
            }
        }
        if ($legacyExe) {
            if ($Game.SteamId) {
                try { Set-Content -LiteralPath (Join-Path $legacyRoot "steam_appid.txt") -Value $Game.SteamId -Encoding ASCII -NoNewline -Force } catch {}
            }
            try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized } } catch {}
            try {
                if ($Game.LegacyDepotLaunchArgs) {
                    Start-Process -FilePath $legacyExe -ArgumentList $Game.LegacyDepotLaunchArgs -WorkingDirectory $legacyRoot
                } else {
                    Start-Process -FilePath $legacyExe -WorkingDirectory $legacyRoot
                }
            } catch {}
            return
        }
        $legacyName = if ($Game.LegacyDepotButtonLabel) { [string]$Game.LegacyDepotButtonLabel } else { 'Legacy depot' }
        try { [System.Windows.Forms.MessageBox]::Show("The $legacyName copy of $($Game.Title) is no longer present. Run the installer and choose the original legacy option again.", "$($Game.Title) legacy depot") | Out-Null } catch {}
        return
    }

    # DualMode shortcut: when the caller explicitly picks a variant,
    # bypass the priority chain and launch the requested variant
    # directly. This keeps the dual-button hover behaviour simple -
    # the click handlers pass "Current" or "Depot" and we route
    # straight to the matching launch path.
    if ($Mode -and $Game.DualMode) {
        $state = $global:gameStateMap[$Game.Title]
        if ($Mode -eq "Depot" -and $Game.DepotPath -and $Game.DepotLaunchExe) {
            # The user may pick the depot folder freely; the installer
            # records the chosen one. Catalog path first, then the
            # recorded one - otherwise the button launches into nothing.
            $depotRoot = $Game.DepotPath
            $depotExe  = [System.IO.Path]::Combine(([string]$depotRoot).TrimEnd([char[]]"\/"), ([string]$Game.DepotLaunchExe).TrimStart([char[]]"\/"))
            if ($Game.DepotPinnedReceipt) {
                # A pinned route may have a stale launcher at the default path.
                # Launch only the depot root proven by the scanner.
                $depotRoot = if ($state -and $state.DepotPresent) { [string]$state.DepotDir } else { $null }
                $depotExe = if ($depotRoot) { Join-Path $depotRoot $Game.DepotLaunchExe } else { $null }
                if (-not $depotExe -or -not (Test-DepotPinnedReceiptContract -Game $Game -Root $depotRoot) -or
                    -not (Test-VrInstallEvidenceContract -Game $Game -Root $depotRoot)) { $depotExe = $null }
            } elseif (-not (Test-Path -LiteralPath $depotExe)) {
                foreach ($cand in (Get-DepotCandidatePaths -Game $Game)) {
                    $try = [System.IO.Path]::Combine(([string]$cand).TrimEnd([char[]]"\/"), ([string]$Game.DepotLaunchExe).TrimStart([char[]]"\/"))
                    if (Test-Path -LiteralPath $try) { $depotRoot = $cand; $depotExe = $try; break }
                }
            }
            if ($depotExe -and (Test-Path -LiteralPath $depotExe -PathType Leaf)) {
                # steam_appid.txt safety net (same as the normal path)
                if ($Game.SteamId) {
                    $appidRelative = if ($Game.DepotSteamAppIdFile) { [string]$Game.DepotSteamAppIdFile } else { 'steam_appid.txt' }
                    $appidFile = [System.IO.Path]::Combine(([string]$depotRoot).TrimEnd([char[]]"\/"), $appidRelative.TrimStart([char[]]"\/"))
                    if (-not (Test-Path -LiteralPath $appidFile)) {
                        try { Set-Content -LiteralPath $appidFile -Value $Game.SteamId -Encoding ASCII -NoNewline -Force } catch { }
                    }
                }
                $depotWorkingDirectory = $depotRoot
                if ($Game.DepotWorkingDirectory) {
                    $workingCandidate = [System.IO.Path]::Combine(([string]$depotRoot).TrimEnd([char[]]"\/"), ([string]$Game.DepotWorkingDirectory).TrimStart([char[]]"\/"))
                    if (Test-Path -LiteralPath $workingCandidate -PathType Container) { $depotWorkingDirectory = $workingCandidate }
                }
                try {
                    if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized }
                } catch { }
                try {
                    Start-PCVRConfiguredRoute $depotExe $Game.DepotLaunchArgs $depotWorkingDirectory
                } catch { Write-HubActionFailure -Action ('Start ' + $Game.Title + ' in VR') -ErrorRecord $_ }
                return
            }
        }
        if ($Mode -eq 'Depot' -and $Game.DepotPinnedReceipt) {
            Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -Message 'The pinned depot is incomplete or no longer matches its installed receipt. Run the depot installer again.'
            return
        }
        if ($Mode -eq "Current" -and $Game.CurrentLaunchExe) {
            # Some current-build variants need their own offline/mod launcher
            # rather than steam:// (Elden Ring would otherwise start EAC and
            # bypass the selected VR route). The scan records the exact Steam
            # root in CurrentDir when both variants are present.
            $currentRoot = if ($state -and $state.CurrentDir) { [string]$state.CurrentDir } else { $null }
            if ($currentRoot) {
                $currentExe = Join-Path $currentRoot $Game.CurrentLaunchExe
                $currentReady=(Test-Path -LiteralPath $currentExe -PathType Leaf)
                if ($currentReady -and $Game.Id -in @('thehunter-call-of-the-wild-vr','bendy-vr','cyberpunk-2077')) {
                    $currentReady=(Test-VrInstallEvidenceContract -Game $Game -Root $currentRoot)
                }
                if ($currentReady) {
                    $currentWorkingDirectory = if ($Game.Id -eq 'thehunter-call-of-the-wild-vr') { Split-Path $currentExe -Parent } else { $currentRoot }
                    try {
                        if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized }
                    } catch { }
                    try {
                        Start-PCVRConfiguredRoute $currentExe $Game.CurrentLaunchArgs $currentWorkingDirectory
                    } catch { Write-HubActionFailure -Action ('Start ' + $Game.Title + ' in VR') -ErrorRecord $_ }
                    return
                }
            }
        }
        if ($Mode -eq 'Current' -and $Game.Id -in @('thehunter-call-of-the-wild-vr','bendy-vr','cyberpunk-2077')) {
            Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -Message 'The VR settings runtime is missing from the Current game folder. Run the Current installer again.'
            return
        }
        if ($Mode -eq "Current" -and $Game.SteamId) {
            try {
                if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized }
            } catch { }
            $currentStoreRoot=if($state -and $state.CurrentDir){[string]$state.CurrentDir}elseif($state -and $state.GameDir){[string]$state.GameDir}else{''}
            Start-HubStoreFallback -Game $Game -GameRoot $currentStoreRoot
            return
        }
    }

    # TwoMods routing (separate from DualMode): launch one of the two
    # alternative VR mods from its subfolder under the .installed_path
    # parent. The detail-page split passes -Mode "ModA"/"ModB"; a plain
    # Start in VR (no Mode) launches whichever single mod is present, or
    # falls back to mod A when both exist.
    if ($Game.TwoMods) {
        if ($Game.Id -eq 'dragons-dogma-2-dd2vr') {
            try {
                $dd2State = $global:gameStateMap[$Game.Title]
                $slot = if ($Mode -eq 'ModB' -or (-not $Mode -and $dd2State.ModBPresent -and -not $dd2State.ModAPresent)) { 'B' } else { 'A' }
                $dd2Root = Get-AlternativeModValue -Source $dd2State -Name ('Mod' + $slot + 'Root')
                if (-not $dd2Root) { $dd2Root = Read-InstalledPath -Game $Game }
                if (-not $dd2Root) { throw 'Locate your Dragon''s Dogma 2 game folder first.' }
                . (Join-Path (Split-Path $PSScriptRoot -Parent) $Game.HubLaunchScript)
                $mod = if ($slot -eq 'B') { 'reframework' } else { 'dd2vr' }
                Start-DD2VRHubRoute -Game $dd2Root -Mod $mod
            } catch {
                Write-HubActionFailure -Action ('Start ' + $Game.Title) -Message $_.Exception.Message -ErrorRecord $_
            }
            return
        }
        if ($Game.Id -match '^mass-effect-([123])-le-vr$') {
            $titleNumber = [int]$Matches[1]
            try {
                $state = $global:gameStateMap[$Game.Title]
                $slot = if ($Mode -eq 'ModB' -or (-not $Mode -and $state -and -not $state.ModAPresent -and $state.ModBPresent)) { 'B' } else { 'A' }
                $specific = Get-AlternativeModValue -Source $state -Name ('Mod' + $slot + 'Root')
                $root = if ($specific) { [string]$specific } elseif ($state -and $state.GameDir) { [string]$state.GameDir } else { Read-InstalledPath -Game $Game }
                if (-not $root -or -not [IO.File]::Exists((Join-Path $root "Game\ME$titleNumber\Binaries\Win64\MassEffect$titleNumber.exe"))) { throw 'Locate Mass Effect Legendary Edition first.' }
                $steam = $root -match '(?i)[\\/]steamapps[\\/]common[\\/]'
                $win64 = Join-Path $root "Game\ME$titleNumber\Binaries\Win64"
                if ($slot -eq 'A') {
                    . (Join-Path (Split-Path $PSScriptRoot -Parent) 'MassEffect1VR\MEVR-State.ps1')
                    $setup = Join-Path $win64 'ASI\MEVR-Setup.exe'
                    if (-not (Get-MEVRInstalledVersion $root $titleNumber) -or -not [IO.File]::Exists($setup) -or -not [IO.File]::Exists((Join-Path $win64 "ASI\LE${titleNumber}MEVR.asi"))) { throw 'MEVR is incomplete. Run the Motion Controls installer to repair it.' }
                    $source = if ($steam) { 'Steam' } else { 'Folder' }
                    $select = if ($titleNumber -eq 1) { '' } else { " --for LE$titleNumber" }
                    Start-GameProcess -FilePath $setup -Arguments ('--launch{2} --game "{0}" --source {1}' -f $root.TrimEnd('\','/'),$source,$select) -WorkingDirectory $root -Game $Game
                } else {
                    $rendererIni = if ($titleNumber -eq 1) { 'MELEVR.ini' } else { "MELE${titleNumber}VR.ini" }
                    foreach ($file in @('dxgi.dll','openxr_loader.dll',$rendererIni)) {
                        if (-not [IO.File]::Exists((Join-Path $win64 $file))) { throw 'MELE-VR is incomplete or parked by MEVR. Remove MEVR or repair the Gamepad installation.' }
                    }
                    $target = if ($steam) { 'steam://rungameid/1328670' } else { Join-Path $root 'Game\Launcher\MassEffectLauncher.exe' }
                    if (-not $steam -and -not [IO.File]::Exists($target)) { throw 'The original Legendary Edition launcher is missing.' }
                    Start-GameProcess -FilePath $target -WorkingDirectory $root -Game $Game
                }
            } catch { Write-HubActionFailure -Action ('Start ' + $Game.Title + ' in VR') -ErrorRecord $_ }
            return
        }
        if ($Game.Id -eq 'portal-2-vr') {
            try {
                $portalState = $global:gameStateMap[$Game.Title]
                $slot = if ($Mode -eq 'ModB' -or (-not $Mode -and $portalState -and -not $portalState.ModAPresent -and $portalState.ModBPresent)) { 'B' } else { 'A' }
                $routeRoot = Get-AlternativeModValue -Source $portalState -Name ('Mod'+$slot+'Root')
                $portalRoot = if ($routeRoot) { [string]$routeRoot } elseif ($portalState -and $portalState.GameDir) { [string]$portalState.GameDir } else { Read-InstalledPath -Game $Game }
                if (-not $portalRoot) { throw 'Locate Portal 2 before starting VR.' }
                $portalCore = if ($script:scriptDir) { [string]$script:scriptDir } else { Split-Path $PSScriptRoot -Parent }
                . (Join-Path $portalCore $Game.HubLaunchScript)
                Start-Portal2VRRoute -Game $Game -Root $portalRoot -Slot $slot
            } catch {
                Write-HubActionFailure -Action ('Start '+$Game.Title+' in VR') -Message $_.Exception.Message -ErrorRecord $_
            }
            return
        }
        if($Game.TeardownDualLaunch){
            try{
                $tdState=$global:gameStateMap[$Game.Title]
                $tdSlot=if($Mode -eq 'ModB' -or (-not $Mode -and $tdState -and -not $tdState.ModAPresent -and $tdState.ModBPresent)){'B'}else{'A'}
                $tdSpecificRoot=Get-AlternativeModValue -Source $tdState -Name ('Mod'+$tdSlot+'Root')
                $tdRoot=if($tdSpecificRoot){[string]$tdSpecificRoot}elseif($tdState -and $tdState.GameDir){[string]$tdState.GameDir}else{Read-InstalledPath -Game $Game}
                if(-not $tdRoot){throw 'Locate the original Teardown game first.'}
                $tdCore=if($script:scriptDir){[string]$script:scriptDir}else{Split-Path $PSScriptRoot -Parent}
                . (Join-Path $tdCore 'TeardownVR\TeardownVR-Modes.ps1')
                Set-TeardownVRMode -Game $tdRoot -Mod $(if($tdSlot -eq 'B'){'markos'}else{'legacy'})
                Start-GameProcess -FilePath 'steam://rungameid/1167630' -WorkingDirectory $tdRoot -Game $Game
            }catch{Write-HubActionFailure -Action ('Start '+$Game.Title+' in VR') -Message $_.Exception.Message -ErrorRecord $_}
            return
        }
        if ($Game.RDRProfileLaunch) {
            try {
                $rdrState=$global:gameStateMap[$Game.Title]
                $rdrMod=if($Mode -eq 'ModB' -or (-not $Mode -and $rdrState -and -not $rdrState.ModAPresent -and $rdrState.ModBPresent)){'fork'}else{'main'}
                $rdrRoot=if($rdrState -and $rdrState.GameDir){[string]$rdrState.GameDir}else{Read-InstalledPath -Game $Game}
                if(-not $rdrRoot){throw 'Locate the Red Dead Redemption game folder first.'}
                $rdrCore=if($script:scriptDir){[string]$script:scriptDir}else{Split-Path $PSScriptRoot -Parent}
                . (Join-Path $rdrCore 'RDRVR\RDRVR-Profiles.ps1')
                if(-not(Test-RdrProfilePresence $rdrRoot $rdrMod)){throw 'The selected RDRVR version is incomplete. Use its install / update action to repair it.'}
                $rdrLaunch=Join-Path $rdrCore 'RDRVR\Start-RDRVR.ps1'
                if(-not(Test-Path -LiteralPath $rdrLaunch -PathType Leaf)){throw 'The RDRVR launch controller is missing.'}
                $quoted=([IO.Path]::GetFullPath($rdrRoot) -replace '(\\+)$','${1}${1}')
                Start-GameProcess -FilePath 'powershell.exe' -Arguments ('-WindowStyle Hidden -NoProfile -ExecutionPolicy Bypass -File "'+$rdrLaunch+'" -GameDirectory "'+$quoted+'" -Mod '+$rdrMod) -WorkingDirectory $rdrRoot -Game $Game
            }catch{Write-HubActionFailure -Action ('Start '+$Game.Title+' in VR') -ErrorRecord $_}
            return
        }
        if ($Game.Id -eq 'pragmata-vr') {
            try {
                $pragState=$global:gameStateMap[$Game.Title]
                $pragRoot=if($pragState -and $pragState.GameDir){[string]$pragState.GameDir}else{Read-InstalledPath -Game $Game}
                if(-not$pragRoot){throw 'Locate your complete PRAGMATA game folder first.'}
                $pragMod=if($Mode -eq 'ModB'){'legacy'}elseif($Mode -eq 'ModA'){'modern'}elseif($pragState -and $pragState.ModAPresent){'modern'}elseif($pragState -and $pragState.ModBPresent){'legacy'}elseif([IO.File]::Exists((Join-Path $pragRoot 'PragmataVR_README.txt'))){'modern'}else{'legacy'}
                $pragCore=if($script:scriptDir){[string]$script:scriptDir}else{Split-Path $PSScriptRoot -Parent}
                $pragScript=Join-Path $pragCore 'PragmataVR\Start-VR.ps1'
                if(-not[IO.File]::Exists($pragScript)){throw 'The Pragmata VR launch controller is missing.'}
                $quoted=([IO.Path]::GetFullPath($pragRoot) -replace '(\\+)$','${1}${1}')
                Start-GameProcess -FilePath 'powershell.exe' -Arguments ('-WindowStyle Hidden -NoProfile -ExecutionPolicy Bypass -File "'+$pragScript+'" -GameDirectory "'+$quoted+'" -Mod '+$pragMod) -WorkingDirectory $pragRoot -Game $Game
            }catch{Write-HubActionFailure -Action 'Start Pragmata in VR' -ErrorRecord $_}
            return
        }
        if ($Game.GTA4ProfileLaunch) {
            try {
                $gtaState=$global:gameStateMap[$Game.Title]
                $gtaMod=if($Mode -eq 'ModB' -or (-not $Mode -and $gtaState -and -not $gtaState.ModAPresent -and $gtaState.ModBPresent)){'gamepad'}else{'bordplate'}
                $gtaRoot=if($gtaState -and $gtaState.GameDir){[string]$gtaState.GameDir}else{Read-InstalledPath -Game $Game}
                if(-not $gtaRoot){throw 'Locate the GTA IV game folder first.'}
                $gtaCore=if($script:scriptDir){[string]$script:scriptDir}else{Split-Path $PSScriptRoot -Parent}
                $gtaScript=Join-Path $gtaCore 'GTA4VR\Start-GTA4VR.ps1'
                if(-not(Test-Path -LiteralPath $gtaScript -PathType Leaf)){throw 'The Hub GTA IV launch controller is missing.'}
                $gtaQuoted=([IO.Path]::GetFullPath($gtaRoot) -replace '(\\+)$','${1}${1}')
                Start-GameProcess -FilePath 'powershell.exe' -Arguments ('-WindowStyle Hidden -NoProfile -ExecutionPolicy Bypass -File "'+$gtaScript+'" -GameDirectory "'+$gtaQuoted+'" -Mod '+$gtaMod) -WorkingDirectory $gtaRoot -Game $Game
            } catch { Write-HubActionFailure -Action ('Start '+$Game.Title+' in VR') -ErrorRecord $_ }
            return
        }
        if ($Game.Id -eq 'fallout-new-vegas-vr') {
            try {
                $fnvState = $global:gameStateMap[$Game.Title]
                $fnvSlot = if ($Mode -eq 'ModB' -or (-not $Mode -and $fnvState.ModBPresent -and -not $fnvState.ModAPresent)) { 'B' } else { 'A' }
                $fnvRoot = if ($fnvState) { [string]$fnvState["Mod${fnvSlot}Root"] }
                if (-not $fnvRoot) { $fnvRoot = Read-InstalledPath -Game $Game }
                if (-not $fnvRoot -or -not [IO.File]::Exists((Join-Path $fnvRoot 'FalloutNV.exe'))) { throw 'Locate the New Vegas game folder or repair the selected VR mod.' }
                . (Join-Path $PSScriptRoot '..\FNVVR\FNVVR-profiles.ps1')
                $fnvProfile = if ($fnvSlot -eq 'B') { 'MCassador' } else { 'Reborn' }
                Set-FNVActiveProfile -GameRoot $fnvRoot -Profile $fnvProfile
                if ($fnvRoot.Replace('\','/') -match '(?i)/steamapps/common/') {
                    Start-Process 'steam://rungameid/22380' -ErrorAction Stop
                } else {
                    Start-Process -FilePath (Join-Path $fnvRoot 'FalloutNV.exe') -WorkingDirectory $fnvRoot -ErrorAction Stop
                }
                try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized } } catch {}
            } catch { Write-HubActionFailure -Action ('Start '+$Game.Title+' in VR') -ErrorRecord $_ }
            return
        }
        if ($Game.MaxPayne2DualLaunch) {
            try {
                $mpState=$global:gameStateMap[$Game.Title]
                . (Join-Path $PSScriptRoot '..\MaxPayne2VR\MaxPayne2VR-Dual.ps1')
                $mpSlot=if($Mode -eq 'ModB' -or (-not $Mode -and $mpState -and -not $mpState.ModAPresent -and $mpState.ModBPresent)){'B'}else{'A'}
                $mpStoredPath=try{Read-InstalledPath -Game $Game}catch{''}
                $mpScanRoot=if($mpState -and $mpState.GameDir){[string]$mpState.GameDir}else{''}
                $mpSlotRoot=if($mpState -and $mpSlot -eq 'A' -and $mpState.ModARoot){[string]$mpState.ModARoot}
                            elseif($mpState -and $mpSlot -eq 'B' -and $mpState.ModBRoot){[string]$mpState.ModBRoot}else{''}
                if(Get-Command Get-LocatedExternalVrContract -ErrorAction SilentlyContinue){
                foreach($externalRoot in @($mpSlotRoot,$mpStoredPath,$mpScanRoot|Where-Object {$_}|Select-Object -Unique)){
                    if(-not(Get-LocatedExternalVrContract -Game $Game -Root $externalRoot) -or
                       (Test-Path -LiteralPath (Join-Path $externalRoot '.pcvrhub_maxpayne2_profiles')) -or
                       (Test-Path -LiteralPath (Join-Path $externalRoot 'MP2VR-Install\receipt.json')) -or
                       (Test-Path -LiteralPath (Join-Path $externalRoot '.pcvrhub_maxpayne2vr_ownership.csv'))){continue}
                    $externalPresence=Get-TwoModsPresence -Game $Game -FallbackRoot $externalRoot
                    $slotReady=if($mpSlot -eq 'A'){$externalPresence.ModAPresent}else{$externalPresence.ModBPresent}
                    if(-not $slotReady){continue}
                    # A native manual install has no Hub-owned parked profiles.
                    # Start its proven active runtime; do not rewrite its files.
                    $native=Get-MP2LaunchTarget -Game $externalRoot -Slot $mpSlot
                    if($native.Kind -eq 'Uri'){Start-Process $native.Target -ErrorAction Stop}
                    else{Start-Process -FilePath $native.Target -WorkingDirectory $native.WorkingDirectory -ErrorAction Stop}
                    return
                }
                }
                $mpRoot=Resolve-MP2LaunchRoot -Candidates @($mpSlotRoot,$mpStoredPath,$mpScanRoot) -Slot $mpSlot
                if(-not((Test-MP2Slot -Game $mpRoot -Slot $mpSlot -Parked) -or
                         (Test-MP2Slot -Game $mpRoot -Slot $mpSlot))) {
                    throw "The selected Max Payne 2 VR profile is incomplete. Repair it with Install / manage VR mods."
                }
                Activate-MP2Mode -Game $mpRoot -Slot $mpSlot
                $launch=Get-MP2LaunchTarget -Game $mpRoot -Slot $mpSlot
                if($launch.Kind -eq 'Uri') {
                    # The publisher's Steam route shows the startup dialog
                    # for MP2VR_FirstPerson and D3D Hardware T&L.
                    Start-Process $launch.Target -ErrorAction Stop
                } else {
                    Start-Process -FilePath $launch.Target -WorkingDirectory $launch.WorkingDirectory -ErrorAction Stop
                }
                try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized } } catch {}
            } catch { Write-HubActionFailure -Action ('Start ' + $Game.Title + ' in VR') -ErrorRecord $_ }
            return
        }
        if ($Game.RogueTraderDualLaunch) {
            try {
                $rtState=$global:gameStateMap[$Game.Title]
                $rtRoot=if($rtState -and $rtState.GameDir){[string]$rtState.GameDir}else{Read-InstalledPath -Game $Game}
                if(-not $rtRoot -or -not(Test-Path -LiteralPath (Join-Path $rtRoot 'WH40KRT.exe') -PathType Leaf)) { throw 'The base game WH40KRT.exe was not found. Locate the installed game again.' }
                $rtMode=if($Mode -eq 'ModB' -or (-not $Mode -and $rtState -and -not $rtState.ModAPresent -and $rtState.ModBPresent)){'RTVR'}else{'Maqueta'}
                . (Join-Path $PSScriptRoot '..\RogueTraderVR\RogueTraderVR-Mode.ps1')
                $rtProfile=Get-RogueTraderProfileRoot
                Set-RogueTraderModMode -Mode $rtMode -ProfileRoot $rtProfile
                if($rtMode -eq 'Maqueta'){
                    $rtLauncher=Join-Path $rtProfile 'RTMaquetaXR\W40KRT-VR-Launcher.exe'
                    if(-not(Test-Path -LiteralPath $rtLauncher -PathType Leaf)){throw 'The publisher VR launcher is missing. Repair W40KRT_VR.'}
                    Start-Process -FilePath $rtLauncher -WorkingDirectory (Split-Path -Parent $rtLauncher) -ErrorAction Stop
                } elseif($rtRoot -match '(?i)[\\/]steamapps[\\/]common[\\/]') {
                    Start-Process 'steam://rungameid/2186680' -ErrorAction Stop
                } else {
                    Start-Process -FilePath (Join-Path $rtRoot 'WH40KRT.exe') -WorkingDirectory $rtRoot -ErrorAction Stop
                }
                try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized } } catch {}
            } catch { Write-HubActionFailure -Action ('Start ' + $Game.Title + ' in VR') -ErrorRecord $_ }
            return
        }
        # WHERE TO LOOK. Read-InstalledPath alone is NOT enough: that
        # marker lives in the HUB folder, so a freshly unpacked Hub has
        # none even though both mods sit in the game folder - and this
        # function would then find no launcher and open the INSTALLER
        # instead of starting the game. So: the recorded path first
        # (precise), then the folder the scan already resolved for this
        # title, then the game folder each mod's launcher was found in.
        $tmParent = $null
        try { $tmParent = Read-InstalledPath -Game $Game } catch { }
        $tmState = $global:gameStateMap[$Game.Title]
        if ((-not $tmParent) -and $tmState -and $tmState.GameDir) {
            try { if (Test-Path -LiteralPath $tmState.GameDir) { $tmParent = $tmState.GameDir } } catch { }
        }
        # Elden Ring used to fall back to a shared batch file which asked
        # Hotbite or ERVR AGAIN in a console. The split-button click already
        # made that choice. Launch its real payload directly, including old
        # installations which never received the dedicated launchers.
        if ($Game.EldenRingDirectMotionLaunch -and ($Mode -in @('ModA','ModB') -or -not $Mode)) {
            $kind = if ($Mode -eq 'ModB' -or (-not $Mode -and $tmState -and -not $tmState.ModAPresent -and $tmState.ModBPresent)) { 'ERVR' } else { 'Hotbite' }
            $preferred = if ($Mode -eq 'ModA' -and $tmState -and $tmState.ModARoot) { [string]$tmState.ModARoot }
                         elseif ($Mode -eq 'ModB' -and $tmState -and $tmState.ModBRoot) { [string]$tmState.ModBRoot }
                         else { [string]$tmParent }
            $directRoots = @($preferred)
            if ($tmState) { $directRoots += @($tmState.GameDir, $tmState.CurrentDir, $tmState.DepotDir) }
            foreach ($directRoot in @($directRoots | Where-Object { $_ } | Select-Object -Unique)) {
                if (Invoke-EldenRingDirectMotionLaunch -Kind $kind -GameDir ([string]$directRoot)) {
                    try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized } } catch { }
                    return
                }
            }
        }
        # Resolve every declared mod slot, not just A/B. Each launcher is
        # searched recursively below its isolated subfolder so wrapped ZIPs
        # remain usable. The scan's exact directory is the final authority.
        $tmPaths = @{}
        $tmDefinitions = @(Get-AlternativeModDefinitions -Game $Game -State $tmState)
        foreach ($definition in $tmDefinitions) {
            $candidateRoot = if ($definition.Root) { [string]$definition.Root } else { [string]$tmParent }
            if ($Game.TrilexGame -eq 'singularity' -and $candidateRoot) {
                if ($definition.Mode -eq 'ModB' -and
                    -not (Get-PCVRTrilexReceipt -Root $candidateRoot -Game 'singularity' -Runtime $Game.TrilexHashProof)) { continue }
                if ($definition.Mode -eq 'ModA' -and [IO.File]::Exists((Join-Path $candidateRoot 'Binaries\dinput8.dll'))) { continue }
            }
            $candidatePath = $null
            if ($Game.DoomVrLaunchers -and $definition.Slot -eq 'B') {
                $candidatePath = Get-PCVRDoomVRLaunchTarget -Game $Game -Root $candidateRoot
                if ($candidatePath) { $tmPaths[[string]$definition.Mode] = $candidatePath }
                continue
            }
            if ($candidateRoot -and (Test-Path -LiteralPath $candidateRoot -PathType Container) -and $definition.Sub -and ($definition.Launch -or $definition.LaunchAlt)) {
                $sub = Join-Path $candidateRoot ([string]$definition.Sub)
                if (Test-Path -LiteralPath $sub -PathType Container) {
                    foreach ($launchName in @(@($definition.Launch,$definition.LaunchAlt) | Where-Object { $_ })) {
                        $hit = Get-ChildItem -LiteralPath $sub -Filter ([string]$launchName) -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
                        if ($hit) { $candidatePath = $hit.FullName; break }
                    }
                }
            }
            if (-not $candidatePath -and $definition.RootLaunch -and $candidateRoot -and ($definition.Launch -or $definition.LaunchAlt)) {
                foreach ($launchName in @(@($definition.Launch,$definition.LaunchAlt) | Where-Object { $_ })) {
                    $rootLaunch = Join-Path $candidateRoot ([string]$launchName)
                    if (Test-Path -LiteralPath $rootLaunch -PathType Leaf) { $candidatePath = $rootLaunch; break }
                }
            }
            if (-not $candidatePath -and $definition.Dir -and ($definition.Launch -or $definition.LaunchAlt)) {
                foreach ($launchName in @(@($definition.Launch,$definition.LaunchAlt) | Where-Object { $_ })) {
                    $scanned = Join-Path ([string]$definition.Dir) ([string]$launchName)
                    if (Test-Path -LiteralPath $scanned -PathType Leaf) { $candidatePath = $scanned; break }
                }
            }
            if ($candidatePath) { $tmPaths[[string]$definition.Mode] = $candidatePath }
        }
        $tmPick = $null
        if ($Mode -and $tmPaths.ContainsKey([string]$Mode)) {
            $tmPick = [string]$tmPaths[[string]$Mode]
        } elseif (-not $Mode) {
            foreach ($definition in $tmDefinitions) {
                if ($tmPaths.ContainsKey([string]$definition.Mode)) { $tmPick = [string]$tmPaths[[string]$definition.Mode]; break }
            }
        }
        if ($tmPick) {
            if ($Game.Id -eq 'grand-theft-auto-v-vr' -and $tmPick -eq $tmPaths['ModA']) {
                $gtavxrCore = if ($script:scriptDir) { $script:scriptDir } else { Split-Path $PSScriptRoot -Parent }
                . (Join-Path $gtavxrCore 'GTAVR/GTAVXR-state.ps1')
                if (Test-GTAVXRSuiteRunning) {
                    Write-HubActionFailure -Action 'Start GTAVXR' -Message 'GTAVXR is already open. Use the open Suite window. If it was opened as administrator during setup, close it and click Start GTAVXR again.'
                    return
                }
            }
            try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized } } catch { }
            try {
                $targetRoot = Split-Path -Parent $tmPick
                $registeredSteam = $false
                if ($Game.Id -in 'echo-generation-2-vr','cloudpunk-vr' -and $tmPick.Replace([char]92, '/').ToLowerInvariant().Contains('/steamapps/common/')) {
                    $steamCopy = Find-SteamGameFolder -AppId $Game.SteamId -SteamFolderNames @($Game.SteamFolder) -ProbeExe $Game.GameExe
                    $registeredSteam = $steamCopy -and [IO.Path]::GetFullPath($steamCopy).TrimEnd('\','/') -ieq [IO.Path]::GetFullPath($targetRoot).TrimEnd('\','/')
                }
                $selectedMode=if($tmPick -eq $tmPaths['ModA']){'ModA'}else{'ModB'}
                $adminField=$selectedMode+'LaunchAsAdmin'
                $hasRouteAdmin=if($Game -is [Collections.IDictionary]){$Game.Contains($adminField)}else{$null -ne $Game.PSObject.Properties[$adminField]}
                if ($hasRouteAdmin) {
                    $start=@{FilePath=$tmPick;WorkingDirectory=$targetRoot;ErrorAction='Stop'}
                    if($Game[$adminField]){$start.Verb='RunAs'}
                    Start-Process @start
                } elseif ($registeredSteam) {
                    Start-Process ('steam://rungameid/' + $Game.SteamId)
                } elseif ($Game.DoomVrLaunchers -or $Game.Id -in 'echo-generation-2-vr','cloudpunk-vr') {
                    $arguments = if ($tmPick -eq $tmPaths['ModA']) { [string]$Game.ModALaunchArgs } else { '' }
                    Start-GameProcess -FilePath $tmPick -Arguments $arguments -WorkingDirectory $targetRoot -Game $Game
                } else {
                    Start-Process -FilePath $tmPick -WorkingDirectory $targetRoot -ErrorAction Stop
                }
            } catch {
                Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -ErrorRecord $_
            }
            return
        }
        # Migration fallback for Elden Ring installs made by a Hub version
        # that wrote only the shared chooser, before dedicated Hotbite/ERVR
        # launchers existed. Real probe markers still decide presence; this
        # fallback only supplies a usable launch path. A new install/reinstall
        # writes the dedicated launchers and no longer reaches this branch.
        $requestedPresent = [bool]($Mode -and $tmState -and (Get-AlternativeModValue $tmState ("${Mode}Present")))
        if ($requestedPresent -and $Game.LaunchExe -and -not $Game.DisableSharedTwoModsFallback) {
            $legacyRoots = @($tmParent)
            if ($tmState) { $legacyRoots += @($tmState.GameDir, $tmState.CurrentDir, $tmState.DepotDir) }
            foreach ($legacyRoot in $legacyRoots) {
                if (-not $legacyRoot) { continue }
                if ($Mode -eq "ModB" -and $Game.ModBProbeFile -and -not (Test-RelativePathMarker -Root $legacyRoot -Values $Game.ModBProbeFile)) { continue }
                $legacyCommon = Join-Path $legacyRoot $Game.LaunchExe
                if (Test-Path -LiteralPath $legacyCommon -PathType Leaf) {
                    try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized } } catch { }
                    try { Start-Process -FilePath $legacyCommon -WorkingDirectory (Split-Path -Parent $legacyCommon) } catch { }
                    return
                }
            }
        }
        # A Play action never changes meaning. Missing launch evidence is an
        # actionable error; installation belongs exclusively to the installer
        # buttons, and the author's page belongs exclusively to Mod Page.
        $requestedName = if ($Mode -match '^Mod[A-H]$') { [string](Get-AlternativeModValue $Game ("${Mode}Name")) } else { '' }
        $missingDetail = if ($requestedName) {
            "The launcher for $requestedName was not found. Use its update/reinstall arrow to repair the installation."
        } else {
            "No installed VR launcher was found. Use the update/reinstall arrow to repair the installation."
        }
        Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -Message $missingDetail
        return
    }

    $state = $global:gameStateMap[$Game.Title]
    $gameDir = $null

    # Some mods require the store bootstrap even when a valid executable or
    # an older locate-game override exists. Unconditional SteamLaunchOnly
    # titles always take this path. SteamLaunchForSteamInstall is narrower:
    # Darktide needs Steam authentication for its Steam build, while its
    # separately catalogued Xbox fallback must not launch an unrelated Steam
    # copy. This route intentionally outranks saved executable paths.
    $steamBootstrapRoot = $null
    try { if ($state -and $state.GameDir) { $steamBootstrapRoot = [string]$state.GameDir } } catch {}
    if (-not $steamBootstrapRoot) {
        try { $steamBootstrapRoot = Read-InstalledPath -Game $Game } catch {}
    }
    if($Game.Id -eq 'painkiller-overdose-vr'){
        if(-not $steamBootstrapRoot){try{$steamBootstrapRoot=Read-PersistentGameStateValue -Game $Game -Name 'user_located'}catch{}}
        if($steamBootstrapRoot -and -not [IO.File]::Exists((Join-Path $steamBootstrapRoot $Game.LaunchExe))){
            $publisher=Get-PainkillerOverdoseVrExecutable -Root $steamBootstrapRoot
            if($publisher -and (Test-BaseGameInstallProof -Game $Game -Root $steamBootstrapRoot) -and (Test-VrInstallEvidenceContract -Game $Game -Root $steamBootstrapRoot -AllowExternal)){
                try{Start-GameProcess -FilePath $publisher.FullName -WorkingDirectory $steamBootstrapRoot -Game $Game}
                catch{Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -ErrorRecord $_}
                return
            }
        }
    }
    if($Game.Id -eq 'life-is-strange-bts'){
        $dawnHasCustomStarter=$false
        try{
            $chosen=Read-LaunchOverride -Game $Game
            if($chosen -and [IO.File]::Exists($chosen)){
                $baseExe=Join-Path $steamBootstrapRoot 'Life is Strange - Before the Storm.exe'
                $dawnHasCustomStarter=-not [IO.Path]::GetFullPath($chosen).Equals([IO.Path]::GetFullPath($baseExe),[StringComparison]::OrdinalIgnoreCase)
            }
        }catch{}
        if(-not $dawnHasCustomStarter){
            try{Start-HubDawnVRGame -Game $Game -Root $steamBootstrapRoot}catch{Write-HubActionFailure -Action 'Start DawnVR' -ErrorRecord $_}
            return
        }
    }
    if($Game.Id -in @('forza-horizon-4-grayhorizon-vr','forza-horizon-5-grayhorizon-vr','forza-horizon-6-grayhorizon-vr','far-cry-2-vr') -and
       $steamBootstrapRoot -and -not [IO.File]::Exists([IO.Path]::Combine($steamBootstrapRoot,[string]$Game.LaunchExe))){
        # A manually installed publisher DLL does not need a Hub-created
        # shortcut or a renamed copy of the publisher's maintenance launcher.
        # Keep an existing launcher, otherwise use the verified game/store.
        if(-not(Test-HubDirectVrLaunchEvidence -Game $Game -Root $steamBootstrapRoot)){
            Write-HubActionFailure -Action ('Start '+$Game.Title+' in VR') -Message 'The selected game folder has no complete VR runtime. Locate the complete installation.'
            return
        }
        if($Game.Id -eq 'far-cry-2-vr' -and $steamBootstrapRoot -notmatch '(?i)[\\/]steamapps[\\/]common[\\/]'){
            $target=[IO.Path]::Combine($steamBootstrapRoot,'bin\FarCry2.exe')
            try{Start-GameProcess -FilePath $target -WorkingDirectory ([IO.Path]::GetDirectoryName($target)) -Game $Game}catch{Write-HubActionFailure -Action 'Start Far Cry 2 VR' -ErrorRecord $_}
        }else{Start-HubStoreFallback -Game $Game -GameRoot $steamBootstrapRoot}
        return
    }
    if (Test-UseSteamBootstrapForInstall -Game $Game -GameRoot $steamBootstrapRoot) {
        if ($Game.Id -in @('grid-2019-vr','grid-legends-vr','dirt-4-vr','teardown-vr','journey-vr','project-zomboid-vr','alan-wake-vr','forza-horizon-4-grayhorizon-vr','forza-horizon-5-grayhorizon-vr','forza-horizon-6-grayhorizon-vr','tomb-raider-legend-vr') -and
            -not (Test-HubDirectVrLaunchEvidence -Game $Game -Root $steamBootstrapRoot)) {
            Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -Message ("The Steam game folder has no complete " + $Game.Title + " installation. Run the installer or scan games again.")
            return
        }
        try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized } } catch {}
        try { Start-Process ("steam://rungameid/" + [string]$Game.SteamId) } catch {}
        return
    }

    if ($Game.Id -eq 'journey-vr' -and $steamBootstrapRoot -match '(?i)\\Epic Games\\Journey(?:\\|$)') {
        if (-not (Test-HubDirectVrLaunchEvidence -Game $Game -Root $steamBootstrapRoot)) {
            Write-HubActionFailure -Action 'Start Journey VR in VR' -Message 'The selected Epic folder has no complete Journey VR installation. Run the installer or scan games again.'
            return
        }
        $epicLaunch = Join-Path $steamBootstrapRoot 'Journey.exe'
        try {
            if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized }
            Start-GameProcess -FilePath $epicLaunch -WorkingDirectory $steamBootstrapRoot -Game $Game
        } catch { Write-HubActionFailure -Action 'Start Journey VR in VR' -Message $_.Exception.Message }
        return
    }

    if ($Game.Title -eq 'Dishonored VR') {
        $gogLaunch = Get-DishonoredGogGalaxyLaunch -GameRoot $steamBootstrapRoot
        if (-not $gogLaunch) {
            Write-HubActionFailure -Action 'Start Dishonored in VR' -Message 'GOG Galaxy launch information was not found. Start the game from GOG Galaxy or use Launch via GOG in the publisher launcher.'
            return
        }
        try {
            if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized }
            Start-Process -FilePath $gogLaunch.File -ArgumentList $gogLaunch.Arguments -ErrorAction Stop
        } catch { Write-HubActionFailure -Action 'Start Dishonored in VR' -Message $_.Exception.Message }
        return
    }

    # Launch override (from the "Locate Game" exe-picker): a genuinely
    # different store executable wins, except when the catalog defines a
    # dedicated Hub launch controller. In that case the saved path is location
    # evidence only; the controller below remains the authoritative VR route.
    # An obsolete root-level settings EXE has no adjacent PyInstaller runtime.
    # Never let a generic saved override bypass the route-specific proof.
    if ($Game.Id -eq 'thehunter-call-of-the-wild-vr') {
        Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -Message 'No complete Current or 9.2 Depot VR settings runtime was found. Run the corresponding installer again.'
        return
    }

    # A legacy base-EXE override is upgraded to the installer's dedicated
    # launcher when both resolve in one folder.
    if (Test-AllowGenericLaunchOverride -Game $Game) { try {
        # HIGHEST PRIORITY: the starter that sits in the GAME folder. For mods
        # that moved into the game folder this is the only file that is
        # guaranteed to be the current one - recorded paths and recorded
        # starters can both still point at a previous install elsewhere, and
        # those files usually still exist, so no check on them can tell.
        if ($Game.LaunchExeAlt) {
            try {
                $altBase = $null
                if ($global:gameStateMap -and $global:gameStateMap[$Game.Title]) {
                    $altBase = $global:gameStateMap[$Game.Title].GameDir
                }
                if (-not $altBase) {
                    foreach ($fp in @($Game.FallbackPaths)) {
                        if ($fp -and ($fp -notmatch '^(EPIC|XBOX|STEAM):') -and (Test-Path -LiteralPath $fp)) { $altBase = $fp; break }
                    }
                }
                if ($altBase) {
                    $altLaunch = Join-Path $altBase $Game.LaunchExeAlt
                    if (Test-Path -LiteralPath $altLaunch) {
                        try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized } } catch { }
                        Start-GameProcess -FilePath $altLaunch -WorkingDirectory (Split-Path -Parent $altLaunch) -Game $Game
                        return
                    }
                }
            } catch { }
        }

        $launchOverride = Read-LaunchOverride -Game $Game
        $recordedForOverride = Read-InstalledPath -Game $Game
        if (Test-IgnoreBaseLaunchOverrideForSteamBootstrap -Game $Game -InstalledRoot $recordedForOverride -LaunchOverride $launchOverride) {
            $launchOverride = $null
        }
        $replacementOverride = Get-ReplacementForObsoleteBaseLaunchOverride -Game $Game -InstalledRoot $recordedForOverride -LaunchOverride $launchOverride
        if ($replacementOverride) {
            Write-PersistentGameStateValue -Game $Game -Name 'launch_exe' -Value $replacementOverride
            $launchOverride = $replacementOverride
        }
        if ($launchOverride -and [IO.Path]::GetExtension($launchOverride) -ieq '.vbs') {
            $launchOverride = $null
        }
        if ($launchOverride -and (Test-Path -LiteralPath $launchOverride)) {
            if ($Game.LaunchRequiresVrEvidence) {
                $overrideRoot = Split-Path -Parent $launchOverride
                if (-not (Test-HubDirectVrLaunchEvidence -Game $Game -Root $overrideRoot)) {
                    Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -Message 'The selected launch folder has no complete VR installation. Run the installer or scan games again.'
                    return
                }
            }
            try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Minimized } } catch { }
            $ovDir = Split-Path -Parent $launchOverride
            $overrideArguments=[string]$Game.LaunchArgs
            $locatedLaunch=Read-PersistentGameStateValue -Game $Game -Name 'located_launch_exe'
            if($locatedLaunch -and $locatedLaunch -ieq $launchOverride){
                $locatedArguments=Read-PersistentGameStateValue -Game $Game -Name 'located_launch_args'
                $locatedWorking=Read-PersistentGameStateValue -Game $Game -Name 'located_launch_workdir'
                if($locatedArguments){$overrideArguments=[string]$locatedArguments}
                if($locatedWorking -and (Test-Path -LiteralPath $locatedWorking -PathType Container)){$ovDir=[string]$locatedWorking}
            }
            if ($overrideArguments) {
                Start-GameProcess -FilePath $launchOverride -Arguments $overrideArguments -WorkingDirectory $ovDir -Game $Game
            } else {
                Start-GameProcess -FilePath $launchOverride -WorkingDirectory $ovDir -Game $Game
            }
            return
        }
    } catch { } }

    # Priority 0: an installer-recorded .installed_path wins over
    # everything (same rule the Check-Installed scan uses). Games we
    # copied OUT of Steam to C:\Games (e.g. Penumbra VR - the old
    # engine breaks under Program Files) must launch from that copy,
    # never via steam://rungameid which would start the unmodded
    # retail build in steamapps\common. We only trust the recorded
    # path if it still resolves AND holds the expected LaunchExe.
    try {
        $recordedLaunchPath = Read-InstalledPath -Game $Game
        if ($recordedLaunchPath -and (Test-Path -LiteralPath $recordedLaunchPath)) {
            if ($Game.LaunchExe) {
                if (Test-Path -LiteralPath (Join-Path $recordedLaunchPath $Game.LaunchExe)) {
                    $gameDir = $recordedLaunchPath
                }
            } else {
                $gameDir = $recordedLaunchPath
            }
        }
    } catch { }

    # Resolve VrInstallRoot if the game has one (GZDoomVR titles
    # install the engine into %LocalAppData%\GZDoomVR\ rather than
    # the Steam folder - the Steam install only holds the IWAD).
    # Tokens supported here match what Filter.ps1 resolves during
    # the scan: LOCALAPPDATA, APPDATA, PROGRAMDATA, USERPROFILE.
    # Anything else is taken as an absolute path.
    if (-not $gameDir -and $Game.VrInstallRoot -and $Game.LaunchExe) {
        $vrRoot = $Game.VrInstallRoot
        if     ($vrRoot -like "LOCALAPPDATA:*") { $vrRoot = Join-Path ([Environment]::GetFolderPath("LocalApplicationData")) ($vrRoot.Substring("LOCALAPPDATA:".Length)) }
        elseif ($vrRoot -like "APPDATA:*")      { $vrRoot = Join-Path ([Environment]::GetFolderPath("ApplicationData"))      ($vrRoot.Substring("APPDATA:".Length)) }
        elseif ($vrRoot -like "PROGRAMDATA:*")  { $vrRoot = Join-Path ([Environment]::GetFolderPath("CommonApplicationData")) ($vrRoot.Substring("PROGRAMDATA:".Length)) }
        elseif ($vrRoot -like "USERPROFILE:*")  { $vrRoot = Join-Path ([Environment]::GetFolderPath("UserProfile"))           ($vrRoot.Substring("USERPROFILE:".Length)) }
        if ((Test-Path -LiteralPath $vrRoot) -and (Test-Path -LiteralPath (Join-Path $vrRoot $Game.LaunchExe))) {
            $gameDir = $vrRoot
        }
    }

    # Trust state.GameDir only if the folder still exists AND contains
    # the expected LaunchExe. Stale state entries (uninstall, drive
    # reorganization, hub interrupted mid-scan) would otherwise carry
    # an invalid path and skip the FallbackPaths walk below.
    if (-not $gameDir -and $state -and $state.GameDir -and (Test-Path -LiteralPath $state.GameDir)) {
        if ($Game.LaunchExe) {
            if (Test-Path -LiteralPath (Join-Path $state.GameDir $Game.LaunchExe)) {
                $gameDir = $state.GameDir
            }
        } else {
            $gameDir = $state.GameDir
        }
    }

    # Walk FallbackPaths for any game that has them, not just
    # DepotInstall. Lots of titles can live in C:\Games\... outside
    # the state map (post-install state never refreshed, manual move,
    # etc.) - we should still find them. STEAM: tokens expand to
    # <library>\steamapps\common\<name> for each Steam library.
    if (-not $gameDir -and $Game.FallbackPaths) {
        # Lazily build the list of Steam libraries; only needed if a
        # STEAM: token appears in this game's FallbackPaths.
        $steamLibsResolved = $null
        foreach ($p in (Expand-DrivePaths $Game.FallbackPaths)) {
            $candidatePaths = @()
            if ($p -like "STEAM:*") {
                if ($null -eq $steamLibsResolved) {
                    $steamLibsResolved = if (Get-Command Get-HubSteamLibraries -ErrorAction SilentlyContinue) {
                        @(Get-HubSteamLibraries)
                    } else { @() }
                }
                $folder = $p.Substring("STEAM:".Length)
                foreach ($lib in $steamLibsResolved) {
                    $candidatePaths += (Join-HubPathLexical $lib "steamapps\common\$folder")
                }
            } else {
                $candidatePaths += $p
            }

            foreach ($cp in $candidatePaths) {
                if (-not (Test-Path -LiteralPath $cp)) { continue }
                if ($Game.LaunchExe) {
                    if (Test-Path -LiteralPath (Join-Path $cp $Game.LaunchExe)) {
                        $gameDir = $cp
                        break
                    }
                } else {
                    $gameDir = $cp
                    break
                }
            }
            if ($gameDir) { break }
        }
    }

    # Hide the Hub window before launching - VR games need full
    # foreground focus, otherwise the Hub stays on top and the
    # game window can't claim focus / SteamVR doesn't pick up
    # the right HWND. We minimise rather than close so the user
    # can come back to the Hub when they alt-tab out of the game.
    try {
        if ($global:window) {
            $global:window.WindowState = [System.Windows.WindowState]::Minimized
        }
    } catch { }

    # A Hub-side controller may wrap an installed publisher runtime when the
    # launch preparation itself needs recoverable UI. The actual runtime and
    # game remain in the detected game folder; only the orchestration script
    # comes from the current Hub so older installs receive launch fixes too.
    if ($Game.HubLaunchScript -and $gameDir) {
        $hubLaunch=Get-HubLaunchScriptInvocation -Game $Game -GameRoot $gameDir
        if ($hubLaunch) {
            try {
                Start-GameProcess -FilePath $hubLaunch.FilePath -Arguments $hubLaunch.Arguments -WorkingDirectory $hubLaunch.WorkingDirectory -Game $Game
            } catch {
                try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Normal } } catch {}
                Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -ErrorRecord $_
            }
            return
        }
        try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Normal } } catch {}
        Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -Message 'The installed VR runtime is incomplete. Run the installer again to restore its launcher files.'
        return
    }

    if ($Game.LaunchExe -and $gameDir) {
        if (-not (Test-HubDirectVrLaunchEvidence -Game $Game -Root $gameDir)) {
            Write-HubActionFailure -Action ("Start " + $Game.Title + " in VR") -Message 'The selected game folder has no complete VR installation. Run the installer or scan games again.'
            return
        }
        $exePath = Join-Path $gameDir $Game.LaunchExe
        if (Test-Path -LiteralPath $exePath) {
            # Revive launch route: some VR builds target the Oculus runtime
            # only (e.g. Quake 2 VR) and must run THROUGH Revive on a non-
            # Oculus headset. When the installer set that up it drops a
            # ".revive_launch" marker (holding the injector path) in the
            # game folder. If present - and ONLY then - launch via
            # ReviveInjector.exe with the game EXE as its argument, exactly
            # like the desktop shortcut but independent of it (the user may
            # have deleted the shortcut).
            $reviveMarker = Join-Path $gameDir ".revive_launch"
            if (Test-Path -LiteralPath $reviveMarker) {
                $reviveInjector = $null
                try { $storedInj = (Get-Content $reviveMarker -Raw -ErrorAction Stop).Trim() } catch { $storedInj = "" }
                if ($storedInj -and (Test-Path -LiteralPath $storedInj)) { $reviveInjector = $storedInj }
                if (-not $reviveInjector) {
                    $injCands = @(
                        (Join-Path $env:ProgramFiles "Revive\ReviveInjector.exe"),
                        (Join-Path $env:ProgramFiles "Revive\Revive\ReviveInjector.exe")
                    )
                    $pf86 = ${env:ProgramFiles(x86)}
                    if ($pf86) { $injCands += (Join-Path $pf86 "Revive\ReviveInjector.exe") }
                    foreach ($cand in $injCands) { if (Test-Path -LiteralPath $cand) { $reviveInjector = $cand; break } }
                }
                if ($reviveInjector) {
                    try { Start-Process -FilePath $reviveInjector -ArgumentList "`"$exePath`"" -WorkingDirectory $gameDir; return } catch { }
                }
                # Injector not found: fall through to a direct launch as a
                # last resort (better than doing nothing).
            }
            # Safety net: depot-installed games need steam_appid.txt
            # next to the EXE, or Steam intercepts the launch with an
            # "install this game" dialog. Older installs from before
            # this file was written by the installers won't have it -
            # drop it in now if it's missing.
            # EXCLUDE Scrap Mechanic VR only: its launch target is the
            # mod's own manager (ScrapMechanicVR.exe), which links
            # Steamworks itself. A steam_appid.txt in that folder makes
            # it read the wrong appid and lose its managed install - and
            # the desktop shortcut, sharing that folder, breaks too.
            $isDepotInstall = [bool]$Game.DepotInstall
            $isOutsideSteamCommon = ($gameDir -notmatch '\\steamapps\\common\\')
            if ($Game.SteamId -and $Game.Title -ne "Scrap Mechanic VR" -and -not $Game.SeparateLauncherBaseGame -and ($isDepotInstall -or $isOutsideSteamCommon) -and -not $Game.NoSteamAppIdSidecar) {
                $appidFile = Join-Path $gameDir "steam_appid.txt"
                if (-not (Test-Path -LiteralPath $appidFile)) {
                    try { Set-Content -LiteralPath $appidFile -Value $Game.SteamId -Encoding ASCII -NoNewline -Force } catch { }
                }
            }
            try {
                # Working directory: default to the game root (the
                # long-standing behaviour for every title). The four
                # titles below launch an exe that lives in a SUBFOLDER
                # of the game dir, and their desktop shortcuts already
                # set that subfolder as the working directory. We mirror
                # that here so "Start in VR" behaves identically to the
                # shortcut. This matters most for Penumbra (old HPL1
                # engine loads shaders relative to CWD - wrong CWD gives
                # the "couldn't load pointlight2d" crash); the others are
                # included for shortcut/Hub parity. Explicit whitelist so
                # no game outside this set changes behaviour.
                $subfolderExeTitles = @(
                    "Crysis VR",
                    "Cyberpunk 2077",
                    "Jedi Knight: Jedi Academy VR",
                    "Jedi Knight: Jedi Outcast VR",
                    "Penumbra: Overture VR",
                    "Outer Wilds VR",
                    "Outward DE VR",
                    "Outlast 2 VR",
                    "Selaco VR",
                    "Halo Master Chief Collection VR",
                    "X4: Foundations VR"
                )
                $launchWorkDir = $gameDir
                if ($subfolderExeTitles -contains $Game.Title -or $Game.Id -eq 'colin-mcrae-rally-2-vr') {
                    $exeParent = Split-Path -Parent $exePath
                    if ($exeParent) { $launchWorkDir = $exeParent }
                }

                # Start-GameProcess applies per-IWAD installed GZDoom arguments
                # for every route, including saved EXE and Locate overrides.
                $effectiveArgs = $Game.LaunchArgs

                if ($effectiveArgs) {
                    Start-GameProcess -FilePath $exePath -Arguments $effectiveArgs -WorkingDirectory $launchWorkDir -Game $Game
                } else {
                    Start-GameProcess -FilePath $exePath -WorkingDirectory $launchWorkDir -Game $Game
                }
                return
            } catch { }
        }
    }

    # Custom-install detection: games that have a VrInstallRoot or
    # a recorded .installed_path (e.g. Tomb Raider 1 VR, Outward DE
    # VR, Tormented Souls VR) live OUTSIDE Steam. If we got here
    # without finding a valid $gameDir + LaunchExe, the user has
    # deleted the install folder under us. The state map is stale
    # and the next Check-Installed scan will repair it - but we
    # must NOT fall through to the steam://rungameid handler below,
    # which would launch the unmodded retail game instead.
    $isCustomInstall = ($Game.VrInstallRoot -or (Get-InstalledPathFile -Game $Game))

    # !!! BUT FIRST: IS THE MOD ITSELF STILL THERE? (2026-08-20)
    # Not finding the LAUNCHER is not the same as the install being gone.
    # An entry whose LaunchExe is a batch file the installer writes can
    # lose that one file - an older install, a cleanup, a new Hub build
    # that added the launcher - while the mod sits perfectly fine next to
    # it. Wiping the recorded path and the state in that situation
    # destroys a working install and tells the user something false.
    # So: if the ModFile is still on disk, say what is actually missing
    # and leave everything alone.
    $modStillThere = $false
    if ($isCustomInstall -and -not $gameDir -and $Game.ModFile) {
        $probeRoots = @()
        if ($Game.VrInstallRoot) {
            $pr = $Game.VrInstallRoot
            if     ($pr -like "LOCALAPPDATA:*") { $pr = Join-Path ([Environment]::GetFolderPath("LocalApplicationData")) ($pr.Substring("LOCALAPPDATA:".Length)) }
            elseif ($pr -like "APPDATA:*")      { $pr = Join-Path ([Environment]::GetFolderPath("ApplicationData"))      ($pr.Substring("APPDATA:".Length)) }
            elseif ($pr -like "PROGRAMDATA:*")  { $pr = Join-Path ([Environment]::GetFolderPath("CommonApplicationData")) ($pr.Substring("PROGRAMDATA:".Length)) }
            elseif ($pr -like "USERPROFILE:*")  { $pr = Join-Path ([Environment]::GetFolderPath("UserProfile"))           ($pr.Substring("USERPROFILE:".Length)) }
            $probeRoots += $pr
        }
        try { $rp = Read-InstalledPath -Game $Game; if ($rp) { $probeRoots += $rp } } catch {}
        foreach ($rt in $probeRoots) {
            if (-not $rt) { continue }
            try { if (Test-Path -LiteralPath "$($rt.TrimEnd('\'))\$($Game.ModFile)") { $modStillThere = $true; break } } catch {}
        }
    }
    if ($modStillThere) {
        try { if ($global:window) { $global:window.WindowState = [System.Windows.WindowState]::Normal } } catch {}
        try {
            [System.Windows.MessageBox]::Show(
                "$($Game.Title) is installed, but the file that starts it is missing.`n`nRun the installer once from this page - it writes that file and changes nothing else about your install.",
                "Launcher missing",
                [System.Windows.MessageBoxButton]::OK,
                [System.Windows.MessageBoxImage]::Information) | Out-Null
        } catch {}
        return
    }

    if ($isCustomInstall -and -not $gameDir) {
        # Clear the cached "VR Ready" state so the card flips back
        # to "Install" on next paint, and wipe any stale
        # .installed_path so the next Check-Installed scan sees
        # a clean slate.
        try {
            if ($global:gameStateMap.ContainsKey($Game.Title)) {
                $global:gameStateMap.Remove($Game.Title) | Out-Null
            }
        } catch { }
        try {
            $stalePath = Get-InstalledPathFile -Game $Game
            if ($stalePath -and (Test-Path -LiteralPath $stalePath)) {
                Remove-Item $stalePath -Force -EA SilentlyContinue
            }
            $staleVer = Get-InstalledVersionPath -Game $Game
            if ($staleVer -and (Test-Path -LiteralPath $staleVer)) {
                Remove-Item $staleVer -Force -EA SilentlyContinue
            }
        } catch { }
        # Restore the hub window we minimised above so the user
        # sees the message, then trigger a full re-scan so all
        # cards reflect reality.
        try {
            if ($global:window) {
                $global:window.WindowState = [System.Windows.WindowState]::Normal
            }
        } catch { }
        try {
            [System.Windows.MessageBox]::Show(
                "$($Game.Title) install folder no longer exists.`n`nThe install has been cleared. Run the installer again to reinstall.",
                "Install missing",
                [System.Windows.MessageBoxButton]::OK,
                [System.Windows.MessageBoxImage]::Warning
            ) | Out-Null
        } catch { }
        # Repair the state only as far as the user has opted in: a full
        # rescan is fine for someone who already ran Scan games, but for
        # anyone who never did, scanning the whole PC off the back of a
        # failed launch would be unrequested. Clearing this one game's
        # state above is enough for them - the card falls back to
        # "Install" on the next paint.
        if ($global:UserRanFullScan) {
            try { Invoke-CheckInstalledScan } catch { Fail-InstalledScan -ErrorRecord $_ -Quiet }
        }
        return
    }

    # Some mods do NOT run through the retail exe: they have their own
    # launcher and steam://rungameid would start the plain, flat game.
    # Reaching this point means every VR route above failed, so launching
    # via Steam would silently hand the user the desktop version instead
    # of VR. Say so rather than pretend it worked.
    #   NeverSteamLaunch = $true  in the catalog opts a game into this.
    if ($Game.NeverSteamLaunch) {
        try {
            [System.Windows.MessageBox]::Show(
                ("$($Game.Title) starts through its own launcher, and the Hub " +
                 "could not find it.`n`nRun the installer again from this page - " +
                 "it re-creates the launcher and reconnects 'Start in VR'."),
                "Cannot start in VR", "OK", "Warning") | Out-Null
        } catch { }
        return
    }

    # SteamId is also metadata, not proof that a Microsoft Store copy belongs
    # to Steam. Dedicated VR launchers above retain their priority.
    $storeRoot=if($gameDir){$gameDir}else{$steamBootstrapRoot}
    Start-HubStoreFallback -Game $Game -GameRoot $storeRoot
    } finally {
        if ($launchIndicatorToken) {
            $minimized = $false
            try { $minimized = ($global:window -and $global:window.WindowState -eq [System.Windows.WindowState]::Minimized) } catch { }
            $remaining = 850 - [int]([datetime]::UtcNow - $launchIndicatorStarted).TotalMilliseconds
            if ($minimized -or $remaining -le 0) {
                Stop-HubActionIndicator -Token $launchIndicatorToken
            } else {
                $stopTimer = New-Object System.Windows.Threading.DispatcherTimer
                $stopTimer.Interval = [TimeSpan]::FromMilliseconds($remaining)
                $stopTimer.Tag = $launchIndicatorToken
                $stopTimer.Add_Tick({
                    $this.Stop()
                    Stop-HubActionIndicator -Token ([string]$this.Tag)
                })
                $stopTimer.Start()
            }
        }
    }
}
