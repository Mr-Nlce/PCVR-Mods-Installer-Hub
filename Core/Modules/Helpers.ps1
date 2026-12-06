$installedStateModule=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot 'InstalledState.ps1'))
. (Join-Path $PSScriptRoot 'LibertyCityVRProof.ps1')
if ($global:HubInstalledStateModuleSource -ne $installedStateModule -or -not (Get-Command Get-InstalledPathFile -CommandType Function -ErrorAction SilentlyContinue)) {
    $existingInstalledPathReader=Get-Command Read-InstalledPath -CommandType Function -ErrorAction SilentlyContinue | Select-Object -ExpandProperty ScriptBlock
    . $installedStateModule
    # A native entry point can bind a selected route before loading Helpers.
    if ($existingInstalledPathReader) { Set-Item -LiteralPath Function:\global:Read-InstalledPath -Value $existingInstalledPathReader }
}
Remove-Variable installedStateModule,existingInstalledPathReader -ErrorAction SilentlyContinue
$registryDiscoveryModule=Join-Path $PSScriptRoot 'RegistryDiscovery.ps1'
if (Test-Path -LiteralPath $registryDiscoveryModule -PathType Leaf) { . $registryDiscoveryModule }
. (Join-Path $PSScriptRoot 'SomaLauncherProof.ps1')
. (Join-Path $PSScriptRoot 'FfxivPluginProof.ps1')
. (Join-Path $PSScriptRoot 'TeardownProof.ps1')
. (Join-Path $PSScriptRoot 'PublisherVrState.ps1')
# -------------------------------------------------------
# Scale factor (S=1.0, M=1.5, L=2.0)
# -------------------------------------------------------
$global:SCALE = 1.0

# VRModHub loads HubState first. Keep Helpers independently loadable as well:
# integration tests and maintenance scripts intentionally dot-source this file
# without booting the WPF shell.
if (-not (Get-Command Get-HubImageCacheRoot -ErrorAction SilentlyContinue)) {
    $hubStateModule = Join-Path $PSScriptRoot 'HubState.ps1'
    if (Test-Path -LiteralPath $hubStateModule -PathType Leaf) { . $hubStateModule }
}

# Fixed when this file is loaded, independent of whichever test/launcher later
# calls a global helper. A global function must not rely on the caller's
# $script:scriptDir: that variable belongs to a different script scope on some
# PowerShell hosts (and disappeared entirely in Linux maintenance runs).
$global:HubHelpersCoreRoot = [IO.Path]::GetFullPath((Split-Path -Parent $PSScriptRoot))

# Provider-free path construction for Hub-side probes. Join-Path asks the
# PowerShell provider to resolve a drive before a candidate is tested; that is
# wrong for optional D:/E: locations and for Linux path-contract tests. Keep
# this lightweight helper in the Hub itself instead of loading the much larger
# installer-only safety module during startup.
function global:Test-HubWindowsStylePathLexical {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
    return ($Path -match '^[A-Za-z]:(?:[\\/]|$)' -or
            $Path -match '^[\\/]{2}[^\\/]' -or
            (-not $Path.StartsWith('/') -and $Path.Contains('\')))
}

function global:Join-HubPathLexical {
    param(
        [Parameter(Mandatory=$true)][string]$BasePath,
        [Parameter(Mandatory=$true)][string]$ChildPath
    )
    if ([string]::IsNullOrWhiteSpace($BasePath)) { return $null }
    if ([string]::IsNullOrWhiteSpace($ChildPath)) { return $BasePath }
    $windowsStyle = Test-HubWindowsStylePathLexical $BasePath
    if (-not $windowsStyle -and -not $BasePath.StartsWith('/') -and -not $BasePath.Contains('/')) {
        $windowsStyle = ([IO.Path]::DirectorySeparatorChar -eq '\')
    }
    $separator = if ($windowsStyle) { '\' } else { '/' }
    $base = if ($windowsStyle) { $BasePath.Replace('/', '\') } else { $BasePath.Replace('\', '/') }
    $child = if ($windowsStyle) { $ChildPath.Replace('/', '\') } else { $ChildPath.Replace('\', '/') }
    $child = $child.TrimStart([char[]]"\/")
    $base = $base.TrimEnd([char[]]"\/")
    if ($windowsStyle -and $base -match '^[A-Za-z]:$') { return ($base + '\' + $child) }
    if (-not $windowsStyle -and [string]::IsNullOrEmpty($base) -and $BasePath.StartsWith('/')) { return ('/' + $child) }
    if ([string]::IsNullOrEmpty($base)) { return $child }
    return ($base + $separator + $child)
}

# Optional store locations come from registry values and launcher metadata that
# can outlive the drive or folder they reference.  Resolve those candidates
# lexically first: Join-Path asks the PowerShell provider to mount/resolve the
# drive and therefore throws before Test-Path can reject a stale D:/E: entry.
# Discovery evidence is best-effort, so malformed or inaccessible candidates
# are a normal miss and must never abort the installed-games scan.
function global:Get-HubExistingChildDirectory {
    param(
        [AllowNull()][object]$BasePath,
        [Parameter(Mandatory=$true)][string]$ChildPath
    )
    if ($null -eq $BasePath) { return $null }
    try {
        $base = ([string]$BasePath).Trim().Trim('"')
        if ([string]::IsNullOrWhiteSpace($base)) { return $null }
        $base = [Environment]::ExpandEnvironmentVariables($base)
        $candidate = Join-HubPathLexical -BasePath $base -ChildPath $ChildPath
        if ($candidate -and (Test-Path -LiteralPath $candidate -PathType Container -ErrorAction SilentlyContinue)) {
            return $candidate
        }
    } catch { }
    return $null
}

# -------------------------------------------------------
# Steam preview hover manager (singleton state).
# When the user pauses on a card with a SteamId, the card
# scales up via RenderTransform and shows the Steam header
# image (with optional trailer fade-in for HasVideo cards).
# Only one card may be enlarged at a time; only one
# MediaElement is ever active.
# -------------------------------------------------------
$global:HoverActiveCard   = $null
$global:HoverTimer        = $null
$global:HoverPendingCard  = $null
$global:HoverMediaElement = $null
$global:HoverDelayMs      = 600

# While a ScrollViewer is moving, cards repeatedly crossing the stationary
# mouse pointer would otherwise build sparks, spotlights and tint brushes on
# every MouseEnter. Pause only those expensive card-hover paths until 120 ms
# after the final wheel/ScrollChanged event, then restore the single card that
# actually remains under the pointer.
$global:CardScrollHoverDelayMs = 120
$global:CardScrollHoverActive  = $false
$global:CardScrollHoverReplay  = $false
$global:CardScrollHoverTimer   = $null

function global:Test-CardHoverSuppressed {
    return ([bool]$global:CardScrollHoverActive -and -not [bool]$global:CardScrollHoverReplay)
}

function global:Get-CardUnderPointer {
    $node = [System.Windows.Input.Mouse]::DirectlyOver
    while ($node -and $node -is [System.Windows.DependencyObject]) {
        if ($node -is [System.Windows.Controls.Border] -and
            $node.Resources -and $node.Resources.Contains("gameData")) {
            return $node
        }

        $parent = $null
        try { $parent = [System.Windows.Media.VisualTreeHelper]::GetParent($node) } catch { }
        if (-not $parent) {
            try { $parent = [System.Windows.LogicalTreeHelper]::GetParent($node) } catch { }
        }
        $node = $parent
    }
    return $null
}

function global:Invoke-CardHoverMouseEvent {
    param($Target, $RoutedEvent)
    if (-not $Target -or -not $RoutedEvent -or -not [System.Windows.Input.Mouse]::PrimaryDevice) { return }
    try {
        $args = [System.Windows.Input.MouseEventArgs]::new(
            [System.Windows.Input.Mouse]::PrimaryDevice,
            [Environment]::TickCount
        )
        $args.RoutedEvent = $RoutedEvent
        $Target.RaiseEvent($args)
    } catch { }
}

function global:Register-CardScrollActivity {
    # The first event in a scroll burst tears down a hover that may already be
    # running. Subsequent ScrollChanged events only restart the quiet timer.
    if (-not $global:CardScrollHoverActive) {
        $currentCard = Get-CardUnderPointer
        if ($currentCard) {
            Invoke-CardHoverMouseEvent -Target $currentCard -RoutedEvent ([System.Windows.Input.Mouse]::MouseLeaveEvent)
        }
        if ($global:HoverTimer) { try { $global:HoverTimer.Stop() } catch { } }
        $global:HoverPendingCard = $null
        if ($global:HoverActiveCard -and (Get-Command End-CardPreview -ErrorAction SilentlyContinue)) {
            try { End-CardPreview } catch { }
        }
    }

    $global:CardScrollHoverActive = $true
    $global:CardScrollHoverReplay = $false

    if (-not $global:CardScrollHoverTimer) {
        $global:CardScrollHoverTimer = New-Object System.Windows.Threading.DispatcherTimer
        $global:CardScrollHoverTimer.Add_Tick({
            $global:CardScrollHoverTimer.Stop()
            $global:CardScrollHoverActive = $false

            $card = Get-CardUnderPointer
            if (-not $card -or -not $card.IsMouseOver) { return }

            # Synthetic replay is exempt from the gate. MouseEnter is a direct
            # routed event, so replay the card and its preview hot-zone once.
            $global:CardScrollHoverReplay = $true
            try {
                Invoke-CardHoverMouseEvent -Target $card -RoutedEvent ([System.Windows.Input.Mouse]::MouseEnterEvent)
                if ($card.Resources.Contains("hotZone")) {
                    $hotZone = $card.Resources.Item("hotZone")
                    if ($hotZone -and $hotZone.IsMouseOver) {
                        Invoke-CardHoverMouseEvent -Target $hotZone -RoutedEvent ([System.Windows.Input.Mouse]::MouseEnterEvent)
                    }
                }
            } finally {
                $global:CardScrollHoverReplay = $false
            }
        })
    }

    $global:CardScrollHoverTimer.Stop()
    $global:CardScrollHoverTimer.Interval = [TimeSpan]::FromMilliseconds($global:CardScrollHoverDelayMs)
    $global:CardScrollHoverTimer.Start()
}

# Anomaly VR stores its VR mod under <gameDir>\MODS\ as a versioned
# folder named "amomaly_aoe_vr <version>" (the "amomaly" typo is
# upstream). To detect an available update we read the actually-
# installed version from that folder name and let the normal version
# comparison (installed vs the catalog Mod string) flag an update.
# This is Anomaly-specific - no other game uses this scheme. Returns
# the highest installed version string (e.g. "0.3.5") or $null.
function global:Get-AnomalyInstalledModVersion {
    param([string]$GameDir)
    if (-not $GameDir) { return $null }
    $modsDir = Join-Path $GameDir "MODS"
    if (-not (Test-Path $modsDir)) { return $null }
    $best = $null
    try {
        $dirs = Get-ChildItem -Path $modsDir -Directory -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -match '^amomaly_aoe_vr\s+(\d+\.\d+(?:\.\d+)*)' }
        foreach ($d in $dirs) {
            $m = [regex]::Match($d.Name, '^amomaly_aoe_vr\s+(\d+\.\d+(?:\.\d+)*)')
            if ($m.Success) {
                $vStr = $m.Groups[1].Value
                try {
                    $vObj = [version]$vStr
                    if (-not $best -or $vObj -gt $best.Obj) {
                        $best = @{ Obj = $vObj; Str = $vStr }
                    }
                } catch { }
            }
        }
    } catch { }
    if ($best) { return $best.Str }
    return $null
}

function global:Get-SteamHeaderUrl {
    param([string]$SteamId)
    "https://cdn.akamai.steamstatic.com/steam/apps/$SteamId/header.jpg"
}
function global:Get-SteamPortraitUrl {
    param([string]$SteamId)
    "https://cdn.akamai.steamstatic.com/steam/apps/$SteamId/library_600x900.jpg"
}
# Fallback CDN: Steam migrated newer titles to Fastly. Akamai 404s
# silently for some games (often newer indie releases, e.g. Moto
# Rush Reborn) so we keep a fastly URL ready as a second attempt.
function global:Get-SteamHeaderUrlFastly {
    param([string]$SteamId)
    "https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/$SteamId/header.jpg"
}
function global:Get-SteamPortraitUrlFastly {
    param([string]$SteamId)
    "https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/$SteamId/library_600x900.jpg"
}

# Steam discovery is shared by startup refreshes, the installed-game scan,
# detail-page launching and the depot repair pass.  Those paths used to query
# the same three registry keys independently with -ErrorAction Stop.  A missing
# key is normal (32/64-bit and per-user installs differ), but throwing and
# catching the exception is expensive and Start-Transcript still records every
# TerminatingError.  On a machine where none of the keys is visible this was
# repeated once per depot game while Explore was prewarming.
#
# Resolve the roots once per Hub process, never throw for an absent key, and
# accept both registry value names Steam has used.  The default folders are a
# final read-only fallback for valid installs without a usable registry value.
$global:HubSteamPathCacheReady = $false
$global:HubSteamPathCache = $null
$global:HubSteamLibrariesCacheReady = $false
$global:HubSteamLibrariesCache = @()

# Registry discovery is optional evidence, never an exceptional condition.
# Using the Registry provider here made an absent Steam/GOG key generate a
# transcripted PowerShell error on some 5.1 hosts even with SilentlyContinue.
# The .NET API simply returns $null and also lets us query the 32/64-bit views
# explicitly instead of relying on the bitness of the Hub process.
function global:Get-HubRegistryValueQuiet {
    param(
        [ValidateSet('LocalMachine','CurrentUser')] [string]$Hive,
        [string]$SubKey,
        [string]$Name,
        [ValidateSet('Default','Registry32','Registry64')] [string]$View = 'Default'
    )
    if (-not $SubKey -or -not $Name -or [Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { return $null }
    $base = $null
    $key = $null
    try {
        $hiveValue = [Microsoft.Win32.RegistryHive]([Enum]::Parse([Microsoft.Win32.RegistryHive], $Hive))
        $viewValue = [Microsoft.Win32.RegistryView]([Enum]::Parse([Microsoft.Win32.RegistryView], $View))
        $base = [Microsoft.Win32.RegistryKey]::OpenBaseKey($hiveValue, $viewValue)
        $key = $base.OpenSubKey($SubKey, $false)
        if (-not $key) { return $null }
        $value = $key.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        if ($null -eq $value) { return $null }
        return [string]$value
    } catch {
        return $null
    } finally {
        if ($key) { $key.Dispose() }
        if ($base) { $base.Dispose() }
    }
}

function global:Get-HubSteamInstallPath {
    param([switch]$Refresh)

    if ($Refresh) {
        $global:HubSteamPathCacheReady = $false
        $global:HubSteamPathCache = $null
        $global:HubSteamLibrariesCacheReady = $false
        $global:HubSteamLibrariesCache = @()
    }
    if ($global:HubSteamPathCacheReady) { return $global:HubSteamPathCache }

    $global:HubSteamPathCacheReady = $true
    $candidates = @()
    foreach ($probe in @(
        @{ Hive='LocalMachine'; View='Registry64'; Sub='SOFTWARE\Valve\Steam' },
        @{ Hive='LocalMachine'; View='Registry32'; Sub='SOFTWARE\Valve\Steam' },
        @{ Hive='LocalMachine'; View='Registry64'; Sub='SOFTWARE\WOW6432Node\Valve\Steam' },
        @{ Hive='CurrentUser';  View='Default';    Sub='SOFTWARE\Valve\Steam' }
    )) {
        foreach ($name in @('InstallPath','SteamPath')) {
            $value = Get-HubRegistryValueQuiet -Hive $probe.Hive -View $probe.View -SubKey $probe.Sub -Name $name
            if (-not [string]::IsNullOrWhiteSpace([string]$value)) {
                $candidates += ([string]$value -replace '/', '\')
            }
        }
    }
    foreach ($fallback in @(
        "${env:ProgramFiles(x86)}\Steam",
        "${env:ProgramFiles}\Steam"
    )) {
        if (-not [string]::IsNullOrWhiteSpace([string]$fallback)) { $candidates += $fallback }
    }

    foreach ($candidate in @($candidates | Select-Object -Unique)) {
        try {
            if (Test-Path -LiteralPath $candidate -PathType Container -ErrorAction SilentlyContinue) {
                $global:HubSteamPathCache = $candidate
                return $candidate
            }
        } catch { }
    }
    return $null
}

function global:Get-HubSteamLibraries {
    param([switch]$Refresh)

    if ($Refresh) {
        [void](Get-HubSteamInstallPath -Refresh)
    }
    if ($global:HubSteamLibrariesCacheReady) { return @($global:HubSteamLibrariesCache) }

    $global:HubSteamLibrariesCacheReady = $true
    $libraries = @()
    $steamPath = Get-HubSteamInstallPath
    if ($steamPath) {
        $libraries += $steamPath
        $vdf = Join-Path $steamPath 'steamapps\libraryfolders.vdf'
        try {
            if (Test-Path -LiteralPath $vdf -PathType Leaf -ErrorAction SilentlyContinue) {
                $content = Get-Content -LiteralPath $vdf -Raw -ErrorAction SilentlyContinue
                foreach ($match in [regex]::Matches([string]$content, '"path"\s+"([^"]+)"')) {
                    $library = $match.Groups[1].Value -replace '\\\\', '\'
                    if (Test-Path -LiteralPath $library -PathType Container -ErrorAction SilentlyContinue) {
                        $libraries += $library
                    }
                }
            }
        } catch { }
    }
    $global:HubSteamLibrariesCache = @($libraries | Select-Object -Unique)
    return @($global:HubSteamLibrariesCache)
}

# Per-process caches so opening the same detail page twice doesn't
# refetch. Description and screenshot are both populated by the
# same /appdetails fetch so we cache both side-by-side.
if (-not $global:SteamDescCache) { $global:SteamDescCache = @{} }
if (-not $global:SteamScreenshotCache) { $global:SteamScreenshotCache = @{} }

# Load the persisted Steam store info (short description + screenshot
# URL) from the LocalAppData image cache into the in-memory caches, so
# we never re-hit the /appdetails API for an app we've already seen.
# Path is built directly from $script:scriptDir so this is independent
# of when the cache-dir helpers load. Silent + best-effort: a missing
# or malformed file just leaves the caches empty (first-run behaviour).
function global:Import-SteamInfoCache {
    $base = Get-HubImageCacheRoot
    if (-not $base) { return }
    $file = Join-Path $base "steam_info.json"
    if (-not (Test-Path $file)) { return }
    try {
        $raw = Get-Content $file -Raw -ErrorAction Stop
        if (-not $raw) { return }
        $obj = $raw | ConvertFrom-Json
        foreach ($p in $obj.PSObject.Properties) {
            $sid = $p.Name
            $val = $p.Value
            # Stored as { desc = "..."; shot = "..." } per SteamId.
            if ($null -ne $val) {
                if (-not $global:SteamDescCache.ContainsKey($sid)) {
                    $global:SteamDescCache[$sid] = $val.desc
                }
                if (-not $global:SteamScreenshotCache.ContainsKey($sid)) {
                    $global:SteamScreenshotCache[$sid] = $val.shot
                }
            }
        }
    } catch { }
}
Import-SteamInfoCache

# The background warm runs in its OWN runspace and writes
# the LocalAppData steam_info.json as it goes. The UI process never saw any
# of it, because Import-SteamInfoCache runs exactly once at module load -
# so descriptions fetched during a session only showed up after a
# restart. This re-imports, but only when the file has actually changed.
#
# Cost, measured: the normal case is a single timestamp read at ~0.3 ms.
# A real re-import of ~160 entries is ~15 ms and only happens after the
# background pass has written something new.
#
# Unlike Import-SteamInfoCache this OVERWRITES: an id cached in memory as
# $null (nothing known yet) must be replaced once the file has a real
# description for it. A null in the file never overwrites a real value.
function global:Sync-SteamInfoCache {
    $base = Get-HubImageCacheRoot
    if (-not $base) { return }
    $file = Join-Path $base "steam_info.json"
    try {
        if (-not (Test-Path -LiteralPath $file)) { return }
        $stamp = (Get-Item -LiteralPath $file).LastWriteTimeUtc
        if ($global:SteamInfoCacheStamp -and $global:SteamInfoCacheStamp -eq $stamp) { return }
        $global:SteamInfoCacheStamp = $stamp
        $obj = (Get-Content $file -Raw -ErrorAction Stop) | ConvertFrom-Json
        foreach ($p in $obj.PSObject.Properties) {
            $val = $p.Value
            if ($null -eq $val) { continue }
            if ($val.desc) { $global:SteamDescCache[$p.Name] = $val.desc }
            elseif (-not $global:SteamDescCache.ContainsKey($p.Name)) { $global:SteamDescCache[$p.Name] = $null }
            if ($val.shot) { $global:SteamScreenshotCache[$p.Name] = $val.shot }
            elseif (-not $global:SteamScreenshotCache.ContainsKey($p.Name)) { $global:SteamScreenshotCache[$p.Name] = $null }
        }
    } catch { }
}

# Process-wide decoded-bitmap cache for LOCAL images only. A
# BitmapImage from a file:// URI loads synchronously, so it's safe
# to Freeze() immediately and share across controls. Remote
# (http) images are intentionally NOT cached here - freezing an
# async-downloading BitmapImage is unsafe and could block the UI
# thread; WPF already serves repeat remote loads from its WinINET
# HTTP cache. Local artwork (bundled hub images) is what benefits:
# without this, each tile rebuild on an S/M/L change re-decodes
# the same file from disk.
if (-not $global:BitmapCache) { $global:BitmapCache = @{} }

function global:Get-CachedBitmap {
    param([string]$Url)
    if (-not $Url) { return $null }
    # Only cache local file URIs - see note above.
    if ($Url -notmatch '^file:') { return $null }
    if ($global:BitmapCache.ContainsKey($Url)) { return $global:BitmapCache[$Url] }
    try {
        $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
        $bmp.BeginInit()
        $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $bmp.UriSource = New-Object System.Uri $Url
        $bmp.EndInit()
        if ($bmp.CanFreeze) { $bmp.Freeze() }
        $global:BitmapCache[$Url] = $bmp
        return $bmp
    } catch {
        return $null
    }
}

# --- On-disk image cache --------------------------------------------
# Steam header/portrait art is downloaded at display time. First-load
# network races sometimes leave a banner blank (it's there after a
# restart, served from the HTTP cache). To make that permanent: the
# first time art loads OK we save it to LocalAppData, and later runs
# load the local file synchronously - no network, no race. The cache
# folder is SEPARATE from any manually-bundled Assets\*.jpg so we never
# touch hand-placed art (games with no Steam page). All four functions
# are global so they're visible from background/delegate contexts.
function global:Get-ImageCacheDir {
    return (Get-HubImageCacheRoot)
}

# Stable per-game/per-kind cache file path. Keyed on SteamId so it
# never collides with the manual <Name>_header.jpg convention.
function global:Get-ImageCachePath {
    param([string]$SteamId, [string]$Kind)  # Kind: "header" | "portrait" | "screenshot"
    if (-not $SteamId) { return $null }
    $safeKind = switch ($Kind) {
        "portrait"   { "portrait" }
        "screenshot" { "screenshot" }
        default      { "header" }
    }
    return (Join-Path (Get-ImageCacheDir) "steam_${SteamId}_${safeKind}.jpg")
}

function global:Get-YtThumbCachePath {
    param([string]$Id)
    if (-not $Id) { return $null }
    $safe = ($Id -replace '[^A-Za-z0-9_-]', '')
    if (-not $safe) { return $null }
    $dir = Get-ImageCacheDir
    if (-not $dir) { return $null }
    return (Join-Path $dir "yt_${safe}.jpg")
}

# Build a real absolute file URI on every supported host. Casting a plain Unix
# path through [Uri] is host-dependent: some .NET/PowerShell combinations keep
# it relative and therefore return an empty AbsoluteUri. UriBuilder makes both
# C:\... and /tmp/... explicit file addresses and safely escapes spaces.
function global:ConvertTo-HubFileUri {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return $null }
    try {
        # Keep an already absolute Unix path intact even when this contract is
        # regression-tested from Windows; real Windows inputs carry a drive or
        # UNC prefix and still go through GetFullPath below.
        $fullPath = if ($Path.StartsWith('/')) { $Path } else { [IO.Path]::GetFullPath($Path) }
        $builder = [UriBuilder]::new()
        $builder.Scheme = [Uri]::UriSchemeFile
        $builder.Host = ''
        $builder.Path = $fullPath.Replace('\', '/')
        return $builder.Uri.AbsoluteUri
    } catch {
        return $null
    }
}

# If a non-empty cached file exists, return its file:// URI; else $null.
function global:Get-CachedImageUri {
    param([string]$SteamId, [string]$Kind)
    $p = Get-ImageCachePath -SteamId $SteamId -Kind $Kind
    if ($p -and (Test-Path $p)) {
        try {
            if ((Get-Item $p).Length -gt 0) {
                return (ConvertTo-HubFileUri -Path $p)
            }
        } catch { }
    }
    return $null
}

# Best-effort background download of a URL into the cache file. Uses
# WebClient.DownloadFileAsync (kept referenced until done so it isn't
# GC'd mid-transfer); validates + atomically moves a .tmp into place so
# a half-written file is never a valid cache hit. No-ops if already
# cached, already local, or no SteamId.
function global:Save-ImageToCache {
    param([string]$Url, [string]$SteamId, [string]$Kind)
    if (-not $Url -or -not $SteamId) { return }
    if ($Url -match '^file:') { return }
    $dest = Get-ImageCachePath -SteamId $SteamId -Kind $Kind
    if (-not $dest) { return }
    if (Test-Path $dest) { return }
    if (-not $global:ImageCacheInFlight) { $global:ImageCacheInFlight = @{} }
    if ($global:ImageCacheInFlight.ContainsKey($dest)) { return }
    $global:ImageCacheInFlight[$dest] = $true
    if (-not $global:ImageCacheClients) {
        $global:ImageCacheClients = New-Object System.Collections.ArrayList
    }
    $tmp = "$dest.tmp"
    try {
        $wc = New-Object System.Net.WebClient
        [void]$global:ImageCacheClients.Add($wc)
        $destCap = $dest
        $tmpCap  = $tmp
        $wcCap   = $wc
        $wc.add_DownloadFileCompleted({
            param($s, $e)
            try {
                if (-not $e.Error -and -not $e.Cancelled -and
                    (Test-Path $tmpCap) -and ((Get-Item $tmpCap).Length -gt 0)) {
                    Move-Item -Path $tmpCap -Destination $destCap -Force
                } else {
                    Remove-Item $tmpCap -ErrorAction SilentlyContinue
                }
            } catch {
                try { Remove-Item $tmpCap -ErrorAction SilentlyContinue } catch { }
            } finally {
                try { $global:ImageCacheInFlight.Remove($destCap) } catch { }
                try { [void]$global:ImageCacheClients.Remove($wcCap); $wcCap.Dispose() } catch { }
            }
        }.GetNewClosure())
        $wc.DownloadFileAsync((New-Object System.Uri $Url), $tmp)
    } catch {
        try { $global:ImageCacheInFlight.Remove($dest) } catch { }
        try { Remove-Item $tmp -ErrorAction SilentlyContinue } catch { }
    }
}

# Warm the on-disk image cache in ONE background runspace. Called once
# after the window renders. We compute the work list on the UI thread
# (which games, which dest files are missing, which URLs to try) and
# hand the runspace a plain array of @{ Dest; Urls } items plus nothing
# else - no UI objects, no callbacks, no shared scope. The runspace
# tries each URL until one downloads, writes via .tmp -> move, and
# exits. This is the deliberately-decoupled design: the earlier crash
# came from a WebClient async event handler firing a PowerShell
# scriptblock on a foreign thread; here there is no such handler.
function global:Start-ImageCacheWarm {
    param([object[]]$Games)
    # Deterministic offline UI labs render from their shipped/local assets and
    # must never start hundreds of unrelated network requests in the middle of
    # a timing run. Production never sets this switch.
    if ($global:HubDisableImageWarm) { return }
    if (-not $Games -or $Games.Count -eq 0) { return }
    $cacheDir = Get-ImageCacheDir
    if (-not $cacheDir) { return }

    # Build the work list on the UI thread (cheap: path/Test-Path only).
    $work = New-Object System.Collections.ArrayList
    foreach ($g in $Games) {
        if (-not $g.SteamId) { continue }
        $sid = [string]$g.SteamId
        foreach ($kind in @("header", "portrait")) {
            $dest = Get-ImageCachePath -SteamId $sid -Kind $kind
            if (-not $dest) { continue }
            if ([System.IO.File]::Exists($dest)) { continue }   # already cached
            if ($kind -eq "header") {
                $urls = @(
                    (Get-SteamHeaderUrl $sid),
                    (Get-SteamHeaderUrlFastly $sid)
                )
            } else {
                $urls = @(
                    (Get-SteamPortraitUrl $sid),
                    (Get-SteamPortraitUrlFastly $sid)
                )
            }
            [void]$work.Add(@{ Dest = $dest; Urls = $urls })
        }
    }

    # YouTube thumbnails for games with a VideoUrl - cache them once so the
    # description video strip is instant and works offline. Same {Dest;Urls}
    # shape as the Steam images above, so the existing runspace downloads
    # them the same way. Skipped for non-YouTube URLs (no thumbnail id).
    foreach ($g in $Games) {
        if (-not $g.VideoUrl) { continue }
        $vid = if (Get-Command Get-YouTubeId -ErrorAction SilentlyContinue) { Get-YouTubeId -Url $g.VideoUrl } else { $null }
        if (-not $vid) { continue }
        $dest = Get-YtThumbCachePath -Id $vid
        if (-not $dest) { continue }
        if ([System.IO.File]::Exists($dest)) { continue }
        $urls = @(
            "https://img.youtube.com/vi/$vid/mqdefault.jpg",
            "https://i.ytimg.com/vi/$vid/mqdefault.jpg",
            "https://img.youtube.com/vi/$vid/hqdefault.jpg"
        )
        [void]$work.Add(@{ Dest = $dest; Urls = $urls })
    }

    # Second work list: store-info (short description + screenshot).
    # Include any SteamId we don't have a REAL description for yet -
    # that's "never fetched" OR "fetched but came back null" (transient
    # failure, or the earlier buggy run that wrote all-null). The
    # runspace caps retries per id via a tries-counter so a game with
    # genuinely no store page isn't hit forever. An id with a real
    # cached description is skipped here.
    $infoIds = New-Object System.Collections.ArrayList
    foreach ($g in $Games) {
        if (-not $g.SteamId) { continue }
        $sid = [string]$g.SteamId
        if ($global:SteamDescCache.ContainsKey($sid) -and $global:SteamDescCache[$sid]) { continue }
        if ($infoIds -notcontains $sid) { [void]$infoIds.Add($sid) }
    }
    $infoJsonPath = Join-Path $cacheDir "steam_info.json"

    if ($work.Count -eq 0 -and $infoIds.Count -eq 0) { return }
    Write-Host ("[ImageWarm] queued {0} image(s) and {1} Steam info record(s)." -f $work.Count, $infoIds.Count)

    # The runspace script: pure data in, files out. No host scope.
    $script = {
        param($items, $infoIds, $infoJsonPath)
        try {
            [System.Net.ServicePointManager]::SecurityProtocol = `
                [System.Net.SecurityProtocolType]::Tls12 -bor `
                [System.Net.SecurityProtocolType]::Tls11 -bor `
                [System.Net.SecurityProtocolType]::Tls
        } catch { }
        foreach ($it in $items) {
            $dest = $it.Dest
            $tmp  = "$dest.tmp"
            # This isolated runspace deliberately stays on System.IO for file
            # work. Loading the PowerShell Management module here can collide
            # with host type data and used to emit hundreds of Import-Module
            # errors while the installed-games scan was running.
            if ([System.IO.File]::Exists($dest)) { continue }
            foreach ($u in $it.Urls) {
                try {
                    $wc = [System.Net.WebClient]::new()
                    $wc.DownloadFile($u, $tmp)
                    $wc.Dispose()
                    $tmpInfo = [System.IO.FileInfo]::new($tmp)
                    if ($tmpInfo.Exists -and $tmpInfo.Length -gt 0) {
                        if ([System.IO.File]::Exists($dest)) { [System.IO.File]::Delete($dest) }
                        [System.IO.File]::Move($tmp, $dest)
                        break
                    } else {
                        if ([System.IO.File]::Exists($tmp)) { [System.IO.File]::Delete($tmp) }
                    }
                } catch {
                    try { if ([System.IO.File]::Exists($tmp)) { [System.IO.File]::Delete($tmp) } } catch { }
                }
            }
        }

        # Store-info pass: fetch /appdetails for the missing ids. For
        # each, also download its screenshot into the local cache right
        # away (we only have the screenshot URL AFTER this fetch - that's
        # why info must be fetched before the screenshot file is saved).
        # Merge into a fresh read of the json, flushed incrementally.
        if ($infoIds -and $infoIds.Count -gt 0 -and $infoJsonPath) {
            $cacheDir = [System.IO.Path]::GetDirectoryName($infoJsonPath)
            $store = @{}
            if ([System.IO.File]::Exists($infoJsonPath)) {
                try {
                    $existing = ([System.IO.File]::ReadAllText($infoJsonPath)) | ConvertFrom-Json
                    foreach ($p in $existing.PSObject.Properties) {
                        $t = 0
                        if ($p.Value.tries) { $t = [int]$p.Value.tries }
                        $store[$p.Name] = @{ desc = $p.Value.desc; shot = $p.Value.shot; tries = $t }
                    }
                } catch { }
            }
            $changed = $false
            $flushCount = 0
            foreach ($sid in $infoIds) {
                # Self-healing: keep a real description if we have one;
                # retry missing/null entries, capped at 3 tries so a
                # game with genuinely no store page isn't hit forever.
                if ($store.ContainsKey($sid)) {
                    $cur = $store[$sid]
                    if ($cur.desc) { continue }
                    $curTries = 0
                    if ($cur.tries) { $curTries = [int]$cur.tries }
                    if ($curTries -ge 3) { continue }
                }
                $d = $null; $s = $null
                $hit429 = $false
                try {
                    $url = "https://store.steampowered.com/api/appdetails?appids=$sid&l=english"
                    # Same method proven reliable in the main-process
                    # fetch: Invoke-RestMethod + direct $resp.$sid access.
                    $resp = Invoke-RestMethod -Uri $url -TimeoutSec 8 -ErrorAction Stop
                    $entry = $resp.$sid
                    if ($entry -and $entry.success -and $entry.data) {
                        $data = $entry.data
                        if ($data.short_description) {
                            $d = [System.Net.WebUtility]::HtmlDecode($data.short_description)
                        }
                        if ($data.screenshots -and $data.screenshots.Count -gt 0) {
                            $s = $data.screenshots[0].path_thumbnail
                        }
                    }
                } catch {
                    # If Steam rate-limited us (429), back off hard so the
                    # background warm stops competing with the user. A
                    # user opening a game gets priority on the rate budget.
                    if ("$($_)" -match '429') { $hit429 = $true }
                }
                # Download the screenshot into the local cache so the
                # description panel image works offline next launch.
                if ($s -and $cacheDir) {
                    try {
                        $shotDest = [System.IO.Path]::Combine($cacheDir, "steam_${sid}_screenshot.jpg")
                        if (-not [System.IO.File]::Exists($shotDest)) {
                            $shotTmp = "$shotDest.tmp"
                            $swc = [System.Net.WebClient]::new()
                            $swc.DownloadFile($s, $shotTmp)
                            $swc.Dispose()
                            $shotTmpInfo = [System.IO.FileInfo]::new($shotTmp)
                            if ($shotTmpInfo.Exists -and $shotTmpInfo.Length -gt 0) {
                                if ([System.IO.File]::Exists($shotDest)) { [System.IO.File]::Delete($shotDest) }
                                [System.IO.File]::Move($shotTmp, $shotDest)
                            } else {
                                if ([System.IO.File]::Exists($shotTmp)) { [System.IO.File]::Delete($shotTmp) }
                            }
                        }
                    } catch {
                        try { if ($shotTmp -and [System.IO.File]::Exists($shotTmp)) { [System.IO.File]::Delete($shotTmp) } } catch { }
                    }
                }
                $prevTries = 0
                if ($store.ContainsKey($sid) -and $store[$sid].tries) {
                    $prevTries = [int]$store[$sid].tries
                }
                if ($d) {
                    $store[$sid] = @{ desc = $d; shot = $s; tries = 0 }
                } elseif ($hit429) {
                    # Rate-limited, not the game's fault - keep the entry
                    # absent/unchanged so it's retried, don't burn a try.
                    if (-not $store.ContainsKey($sid)) {
                        # leave it out entirely so a later pass retries it
                    }
                } else {
                    $store[$sid] = @{ desc = $null; shot = $s; tries = ($prevTries + 1) }
                }
                $changed = $true
                $flushCount = ($flushCount + 1)
                # Flush the json periodically so it exists/grows during
                # the pass (not only at the very end) - survives an
                # early check or the Hub closing mid-pass.
                if (($flushCount % 10) -eq 0) {
                    try {
                        $tmpJson = "$infoJsonPath.tmp"
                        $jsonText = ($store | ConvertTo-Json -Depth 4 -Compress)
                        [System.IO.File]::WriteAllText($tmpJson, $jsonText, [System.Text.UTF8Encoding]::new($false))
                        if ([System.IO.File]::Exists($infoJsonPath)) { [System.IO.File]::Delete($infoJsonPath) }
                        [System.IO.File]::Move($tmpJson, $infoJsonPath)
                    } catch { }
                }
                if ($hit429) {
                    [System.Threading.Thread]::Sleep(5000)   # back off hard, yield to user clicks
                } else {
                    [System.Threading.Thread]::Sleep(600)    # gentle steady pace
                }
            }
            if ($changed) {
                try {
                    $tmpJson = "$infoJsonPath.tmp"
                    $jsonText = ($store | ConvertTo-Json -Depth 4 -Compress)
                    [System.IO.File]::WriteAllText($tmpJson, $jsonText, [System.Text.UTF8Encoding]::new($false))
                    if ([System.IO.File]::Exists($infoJsonPath)) { [System.IO.File]::Delete($infoJsonPath) }
                    [System.IO.File]::Move($tmpJson, $infoJsonPath)
                } catch { }
            }
        }
    }

    try {
        $ps = [PowerShell]::Create()
        [void]$ps.AddScript($script).AddArgument($work.ToArray()).AddArgument($infoIds.ToArray()).AddArgument($infoJsonPath)
        # Keep a reference so the runspace isn't collected mid-run; the
        # async result is fire-and-forget (we never read it back).
        if (-not $global:ImageWarmPS) { $global:ImageWarmPS = New-Object System.Collections.ArrayList }
        [void]$global:ImageWarmPS.Add($ps)
        [void]$ps.BeginInvoke()
    } catch { }
}

# Start one targeted Steam app-details request without ever blocking the WPF
# thread. HttpClient performs the network work on its task scheduler; a small
# DispatcherTimer merely observes completion and invokes the callbacks on the
# UI thread. This avoids the old up-to-four-second pause when an uncached game
# detail page was opened. The regular background warm still persists the same
# data to disk; this request only gives the page that the user actually opened
# priority in the current session.
function global:Start-SteamDetailInfoFetch {
    param([string]$SteamId, [scriptblock]$Completed)
    if (-not $SteamId) { return }

    Sync-SteamInfoCache
    if ($global:SteamDescCache.ContainsKey($SteamId)) {
        if ($Completed) {
            & $Completed $global:SteamDescCache[$SteamId] $global:SteamScreenshotCache[$SteamId] $false
        }
        return
    }
    if ($global:SteamFetchDownUntil -and ([DateTime]::UtcNow -lt $global:SteamFetchDownUntil)) {
        if ($Completed) { & $Completed $null $null $true }
        return
    }

    if (-not $global:SteamDetailFetches) { $global:SteamDetailFetches = @{} }
    if ($global:SteamDetailFetches.ContainsKey($SteamId)) {
        if ($Completed) { [void]$global:SteamDetailFetches[$SteamId].Callbacks.Add($Completed) }
        return
    }

    try {
        Add-Type -AssemblyName System.Net.Http -ErrorAction SilentlyContinue
        $client = New-Object System.Net.Http.HttpClient
        $client.Timeout = [TimeSpan]::FromSeconds(4)
        $url = "https://store.steampowered.com/api/appdetails?appids=$SteamId&l=english"
        $callbacks = New-Object System.Collections.ArrayList
        if ($Completed) { [void]$callbacks.Add($Completed) }
        $state = [pscustomobject]@{
            Client    = $client
            Task      = $client.GetStringAsync($url)
            Timer     = $null
            Callbacks = $callbacks
        }
        $timer = New-Object System.Windows.Threading.DispatcherTimer
        $timer.Interval = [TimeSpan]::FromMilliseconds(100)
        $state.Timer = $timer
        $global:SteamDetailFetches[$SteamId] = $state
        $sidCap = $SteamId
        $timer.Add_Tick({
            $current = $global:SteamDetailFetches[$sidCap]
            if (-not $current -or -not $current.Task.IsCompleted) { return }
            $current.Timer.Stop()
            $desc = $null
            $shot = $null
            $failed = $false
            try {
                $json = $current.Task.GetAwaiter().GetResult()
                $resp = $json | ConvertFrom-Json
                $entry = $resp.$sidCap
                if ($entry -and $entry.success -and $entry.data) {
                    if ($entry.data.short_description) {
                        $desc = [System.Net.WebUtility]::HtmlDecode([string]$entry.data.short_description)
                    }
                    if ($entry.data.screenshots -and $entry.data.screenshots.Count -gt 0) {
                        $shot = [string]$entry.data.screenshots[0].path_thumbnail
                    }
                    $global:SteamDescCache[$sidCap] = $desc
                    $global:SteamScreenshotCache[$sidCap] = $shot
                } else {
                    # A valid Steam response with success=false is stable data,
                    # unlike a timeout. Remember it so repeated opens stay fast.
                    $global:SteamDescCache[$sidCap] = $null
                    $global:SteamScreenshotCache[$sidCap] = $null
                }
            } catch {
                $failed = $true
                $global:SteamFetchDownUntil = [DateTime]::UtcNow.AddSeconds(60)
            }
            foreach ($callback in @($current.Callbacks)) {
                try { & $callback $desc $shot $failed } catch { }
            }
            try { $current.Client.Dispose() } catch { }
            try { $global:SteamDetailFetches.Remove($sidCap) } catch { }
        }.GetNewClosure())
        $timer.Start()
    } catch {
        try { if ($client) { $client.Dispose() } } catch { }
        $global:SteamFetchDownUntil = [DateTime]::UtcNow.AddSeconds(60)
        if ($Completed) { & $Completed $null $null $true }
    }
}

# Compatibility wrapper for older callers. The name is retained, but the
# operation is now asynchronous and therefore safe to call from WPF events.
function global:_Steam-FetchAppDetails {
    param([string]$SteamId)
    Start-SteamDetailInfoFetch -SteamId $SteamId
}

# True if the free DOS Daggerfall (Steam app 1812390) is present on disk -
# either via its Steam appmanifest or the actual DAGGER.exe game files.
# Daggerfall Unity (and our VR build) reads this original 1996 game data.
# Used to suppress the "you'll need Daggerfall installed first" hint when
# the player already has it: the VR build lives in a SEPARATE folder, so
# the normal install-state scan (which looks at the mod folder) never sees
# the base game.
function global:Test-DosDaggerfallOnDisk {
    $libs = @(Get-HubSteamLibraries)
    if ($libs.Count -eq 0) { return $false }
    foreach ($lib in $libs) {
        if (Test-Path (Join-Path $lib "steamapps\appmanifest_1812390.acf")) { return $true }
        if (Test-Path (Join-Path $lib "steamapps\common\The Elder Scrolls Daggerfall\DF\DAGGER\DAGGER.exe")) { return $true }
    }
    return $false
}

# Return a cached Steam store description. This accessor is deliberately
# cache-only: opening a page must never perform network I/O on the UI thread.
function global:Get-SteamShortDescription {
    param([string]$SteamId)
    if (-not $SteamId) { return $null }
    Sync-SteamInfoCache
    return $global:SteamDescCache[$SteamId]
}

# Return a cached representative screenshot URL. A missing value falls back
# to the already-visible header image in the detail view while the targeted
# background request runs.
function global:Get-SteamScreenshot {
    param([string]$SteamId)
    if (-not $SteamId) { return $null }
    Sync-SteamInfoCache
    return $global:SteamScreenshotCache[$SteamId]
}

# Resolve which image URL to load for a game's portrait/header.
# Priority:
#   1. PortraitUrl / HeaderUrl on the game definition (manual override)
#   2. Steam default if SteamId set
#   3. $null - caller must handle (fall back to title placeholder)
# A local image path resolves to a file:// URI rooted at the Core folder that
# loaded Helpers.ps1, letting us bundle artwork without depending on mutable
# caller scope such as $script:scriptDir.
function global:Get-GameImageUrl {
    param($Game, [string]$Kind)  # Kind: "portrait" | "header" | "screenshot"
    $override = $null
    if ($Kind -eq "portrait") {
        $override = $Game.PortraitUrl
    } elseif ($Kind -eq 'screenshot') {
        $override = $Game.ScreenshotUrl
    } else {
        $override = $Game.HeaderUrl
    }
    if ($override) {
        if ($override -match '^https?://') {
            if($Kind -eq 'screenshot' -and $Game.SteamId){
                $cachedShot=Get-CachedImageUri -SteamId $Game.SteamId -Kind 'screenshot'
                if($cachedShot){return $cachedShot}
            }
            return $override
        }
        # Relative path: resolve against script root and convert to file:// URI
        $abs = Join-Path $global:HubHelpersCoreRoot $override
        if (Test-Path $abs) {
            return (ConvertTo-HubFileUri -Path $abs)
        }
        # Fall through if file missing - try Steam next
    }
    if ($Game.SteamId) {
        if($Kind -eq 'screenshot'){
            $cachedShot=Get-CachedImageUri -SteamId $Game.SteamId -Kind 'screenshot'
            if($cachedShot){return $cachedShot}
            return (Get-SteamScreenshot -SteamId $Game.SteamId)
        }
        if ($Kind -eq "portrait") {
            return (Get-SteamPortraitUrl $Game.SteamId)
        } else {
            return (Get-SteamHeaderUrl $Game.SteamId)
        }
    }
    return $null
}

# Tear down the currently-enlarged card. Disposes the
# MediaElement so the network stream is closed.
function global:End-CardPreview {
    if ($global:HoverMediaElement) {
        try { $global:HoverMediaElement.Stop()  } catch { }
        try { $global:HoverMediaElement.Close() } catch { }
        $global:HoverMediaElement.Source = $null
        $global:HoverMediaElement = $null
    }
    if ($global:HoverActiveCard) {
        $card = $global:HoverActiveCard
        $previewHost = $card.Resources.Item("previewHost")
        if ($previewHost) {
            $previewHost.Visibility = [System.Windows.Visibility]::Collapsed
            $img = $card.Resources.Item("previewImage")
            if ($img) { $img.Source = $null }
        }
        # Restore the elements we hid behind the preview image
        $famPill = $card.Resources.Item("famPill")
        if ($famPill) { $famPill.Visibility = [System.Windows.Visibility]::Visible }
        $infoPill = $card.Resources.Item("infoPill")
        if ($infoPill) { $infoPill.Visibility = [System.Windows.Visibility]::Visible }
        $authorText = $card.Resources.Item("authorText")
        if ($authorText) { $authorText.Visibility = [System.Windows.Visibility]::Visible }
        $modText = $card.Resources.Item("modText")
        if ($modText) { $modText.Visibility = [System.Windows.Visibility]::Visible }
        $addonBanner = $card.Resources.Item("addonBanner")
        if ($addonBanner) { $addonBanner.Visibility = [System.Windows.Visibility]::Visible }
        $previewGem = $card.Resources.Item("previewGem")
        if ($previewGem) {
            try { $previewGem.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null) } catch { }
            $previewGem.Opacity = 0.72
            $previewGem.Visibility = [System.Windows.Visibility]::Collapsed
        }

        $card.RenderTransform = $null
        [System.Windows.Controls.Panel]::SetZIndex($card, 0)
        $card.Effect = $card.Resources.Item("savedEffect")
        $card.Resources.Remove("savedEffect") | Out-Null
        $global:HoverActiveCard = $null
    }
}

# Build the hidden preview surface only when a deliberate card hover actually
# requests it. Constructing an Image, two Grids, a clipping geometry and the
# fade overlay for every catalog entry added about a second to every Hub start,
# even though most of those surfaces were never shown. The card already keeps
# all preview metadata, so this changes no lookup, search or sorting behavior.
function global:Ensure-CardPreviewVisual {
    param($Card)
    if (-not $Card) { return $null }
    $existing = $Card.Resources.Item("previewHost")
    if ($existing) { return $existing }
    $overlay = $Card.Child
    if (-not ($overlay -is [System.Windows.Controls.Grid])) { return $null }
    $sc = $Card.Resources.Item("cardScale")
    if (-not $sc) { $sc = 1.0 }

    $previewHost = [System.Windows.Controls.Grid]::new()
    $previewHost.Visibility = [System.Windows.Visibility]::Collapsed
    $previewHost.VerticalAlignment   = [System.Windows.VerticalAlignment]::Top
    $previewHost.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Stretch
    $previewHost.Height = [int](80 * $sc)
    $clip = [System.Windows.Media.RectangleGeometry]::new()
    $clip.Rect = [System.Windows.Rect]::new(0, 0, ([int](175*$sc)), ([int](80*$sc)))
    $clip.RadiusX = [int](7*$sc)
    $clip.RadiusY = [int](7*$sc)
    $previewHost.Clip = $clip

    $previewImage = [System.Windows.Controls.Image]::new()
    $previewImage.Stretch = [System.Windows.Media.Stretch]::UniformToFill
    [void]$previewHost.Children.Add($previewImage)
    $previewMediaHost = [System.Windows.Controls.Grid]::new()
    [void]$previewHost.Children.Add($previewMediaHost)

    $fadeBottom = [System.Windows.Shapes.Rectangle]::new()
    $fadeBottom.Height = [int](18*$sc)
    $fadeBottom.VerticalAlignment = [System.Windows.VerticalAlignment]::Bottom
    if (-not $global:CardPreviewFadeBrush) {
        $fadeGrad = [System.Windows.Media.LinearGradientBrush]::new()
        $fadeGrad.StartPoint = [System.Windows.Point]::new(0, 0)
        $fadeGrad.EndPoint   = [System.Windows.Point]::new(0, 1)
        [void]$fadeGrad.GradientStops.Add([System.Windows.Media.GradientStop]::new([System.Windows.Media.Color]::FromArgb(0,0,0,0), 0.0))
        [void]$fadeGrad.GradientStops.Add([System.Windows.Media.GradientStop]::new([System.Windows.Media.Color]::FromArgb(220,22,22,26), 1.0))
        $fadeGrad.Freeze()
        $global:CardPreviewFadeBrush = $fadeGrad
    }
    $fadeBottom.Fill = $global:CardPreviewFadeBrush
    [void]$previewHost.Children.Add($fadeBottom)

    if ($overlay.Children.Count -ge 1) { [void]$overlay.Children.Insert(1, $previewHost) }
    else                               { [void]$overlay.Children.Add($previewHost) }
    $Card.Resources.Add("previewHost",      $previewHost)
    $Card.Resources.Add("previewImage",     $previewImage)
    $Card.Resources.Add("previewMediaHost", $previewMediaHost)
    return $previewHost
}

function global:Start-CardPreview {
    param($Card)
    if ($Card -eq $global:HoverActiveCard) { return }
    End-CardPreview

    $hdrUrl = $Card.Resources.Item("previewHeaderUrl")
    if (-not $hdrUrl) { return }
    # Prefer the locally cached header if the background cache-warm has
    # written it since this card was built. previewHeaderUrl was frozen
    # at card-creation time - before the warm finished - so it can still
    # point at a CDN URL (akamai) that WPF fails to load, even though the
    # detail page (which re-resolves at open time) now loads cleanly from
    # the cache. Re-resolving here makes the hover behave like the detail
    # page. Only for Steam-image games (previewSteamId is null for cards
    # with a bundled HeaderUrl, e.g. Halo CE, so their art is untouched).
    $hoverSidEarly = $Card.Resources.Item("previewSteamId")
    if ($hoverSidEarly) {
        try {
            $cachedHover = Get-CachedImageUri -SteamId $hoverSidEarly -Kind "header"
            if ($cachedHover) { $hdrUrl = $cachedHover }
        } catch { }
    }
    $hasVideo = [bool]$Card.Resources.Item("hasVideo")
    $previewHost = Ensure-CardPreviewVisual -Card $Card
    if (-not $previewHost) { return }

    if ($Card.Resources.Contains("savedEffect")) { $Card.Resources.Remove("savedEffect") }
    $Card.Resources.Add("savedEffect", $Card.Effect)
    $Card.Effect = $null

    # Hide overlays that the steam image would otherwise cover/cut.
    # Restored in End-CardPreview.
    $famPill = $Card.Resources.Item("famPill")
    if ($famPill) { $famPill.Visibility = [System.Windows.Visibility]::Hidden }
    $infoPill = $Card.Resources.Item("infoPill")
    if ($infoPill) { $infoPill.Visibility = [System.Windows.Visibility]::Hidden }
    $authorText = $Card.Resources.Item("authorText")
    if ($authorText) { $authorText.Visibility = [System.Windows.Visibility]::Hidden }
    # modText is stashed for Jedi Knight + 15 long-title games
    # whose wrapped titles push the mod version under the preview
    # image. Hidden = slot is preserved.
    $modText = $Card.Resources.Item("modText")
    if ($modText) { $modText.Visibility = [System.Windows.Visibility]::Hidden }
    # Same for the addon banner (HL2VR + Unleashed family); without
    # this the blue "+ add-on" pill clips through the preview image.
    $addonBanner = $Card.Resources.Item("addonBanner")
    if ($addonBanner) { $addonBanner.Visibility = [System.Windows.Visibility]::Hidden }
    $previewGem = $Card.Resources.Item("previewGem")
    if ($previewGem) {
        $previewGem.Visibility = [System.Windows.Visibility]::Visible
        $sparkle = New-Object System.Windows.Media.Animation.DoubleAnimation
        $sparkle.From = 0.55
        $sparkle.To = 1.0
        $sparkle.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(900))
        $sparkle.AutoReverse = $true
        $sparkle.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $previewGem.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $sparkle)
    }

    $scale = New-Object System.Windows.Media.ScaleTransform 1.4, 1.4
    $Card.RenderTransformOrigin = New-Object System.Windows.Point 0.5, 0.5
    $Card.RenderTransform = $scale
    [System.Windows.Controls.Panel]::SetZIndex($Card, 1000)

    $shadow = New-Object System.Windows.Media.Effects.DropShadowEffect
    $shadow.Color = [System.Windows.Media.Color]::FromRgb(0,0,0)
    $shadow.BlurRadius = 24
    $shadow.ShadowDepth = 6
    $shadow.Opacity = 0.6
    $Card.Effect = $shadow

    if ($previewHost) {
        $previewHost.Visibility = [System.Windows.Visibility]::Visible
        $img = $Card.Resources.Item("previewImage")
        if ($img) {
            try {
                $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
                $bmp.BeginInit()
                $bmp.UriSource = New-Object System.Uri $hdrUrl
                $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
                # Mirror the detail hero's fallback chain so a game whose
                # header.jpg fails on BOTH CDNs still shows something on
                # hover instead of a blank banner: fastly header ->
                # portrait -> one retry at the primary URL.
                $hoverSid     = $Card.Resources.Item("previewSteamId")
                $hoverPortrait = $Card.Resources.Item("previewPortraitUrl")
                # Cache-first portrait too (the akamai portrait URL frozen
                # at card creation can fail the same way the header does).
                if ($hoverSid) {
                    try {
                        $cachedPort = Get-CachedImageUri -SteamId $hoverSid -Kind "portrait"
                        if ($cachedPort) { $hoverPortrait = $cachedPort }
                    } catch { }
                }
                $hdrUrlCap    = $hdrUrl
                $imgRef   = $img
                $bmp.Add_DownloadFailed({
                    param($s, $e)
                    # 1) Fastly header (akamai sometimes 404s/hiccups)
                    if ($hoverSid) {
                        try {
                            $hb = New-Object System.Windows.Media.Imaging.BitmapImage
                            $hb.BeginInit()
                            $hb.UriSource = New-Object System.Uri (Get-SteamHeaderUrlFastly $hoverSid)
                            $hb.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
                            $hb.EndInit()
                            $imgRef.Source = $hb
                            return
                        } catch { }
                    }
                    # 2) Portrait - what the detail page falls back to
                    if ($hoverPortrait) {
                        try {
                            $hb = New-Object System.Windows.Media.Imaging.BitmapImage
                            $hb.BeginInit()
                            $hb.UriSource = New-Object System.Uri $hoverPortrait
                            $hb.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
                            $hb.EndInit()
                            $imgRef.Source = $hb
                            return
                        } catch { }
                    }
                    # 3) One retry at the primary URL (transient TLS/CDN)
                    try {
                        $hb = New-Object System.Windows.Media.Imaging.BitmapImage
                        $hb.BeginInit()
                        $hb.UriSource = New-Object System.Uri $hdrUrlCap
                        $hb.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
                        $hb.EndInit()
                        $imgRef.Source = $hb
                    } catch { }
                }.GetNewClosure())
                $bmp.EndInit()
                $img.Source = $bmp
            } catch { }
        }
        # Trailer playback in hover preview is disabled - see comment
        # in Show-DiscoverDetail. Steam moved to per-game hashed .webm
        # URLs that WPF MediaElement cannot decode anyway.
    }
    $global:HoverActiveCard = $Card
}

# -------------------------------------------------------
# Alternative VR-mod definitions
# -------------------------------------------------------
# Catalog entries historically exposed exactly ModA and ModB.  Keep those
# fields fully compatible, but discover additional slots in one predictable
# place so a third (or later) mod does not require another rewrite of every
# card, scanner and detail-page branch.  Eight slots are intentionally more
# than the UI needs; a tile still renders at most two installed choices.
function global:Get-AlternativeModValue {
    param($Source, [string]$Name)
    if ($null -eq $Source -or [string]::IsNullOrWhiteSpace($Name)) { return $null }
    if ($Source -is [System.Collections.IDictionary]) {
        try { if ($Source.Contains($Name)) { return $Source[$Name] } } catch {}
    }
    try {
        $property = $Source.PSObject.Properties[$Name]
        if ($property) { return $property.Value }
    } catch {}
    return $null
}

function global:Get-AlternativeModDefinitions {
    param($Game, $State = $null)
    $definitions = New-Object 'System.Collections.Generic.List[object]'
    foreach ($slot in @('A','B','C','D','E','F','G','H')) {
        $name = Get-AlternativeModValue -Source $Game -Name ("Mod${slot}Name")
        if ([string]::IsNullOrWhiteSpace([string]$name)) { continue }
        $prefix = "Mod$slot"
        [void]$definitions.Add([pscustomobject]@{
            Slot              = $slot
            Mode              = $prefix
            Name              = [string]$name
            ButtonLabel       = $(if (Get-AlternativeModValue $Game "${prefix}ButtonLabel") { [string](Get-AlternativeModValue $Game "${prefix}ButtonLabel") } else { [string]$name })
            Sub               = Get-AlternativeModValue $Game "${prefix}Sub"
            Launch            = Get-AlternativeModValue $Game "${prefix}Launch"
            LaunchAlt         = Get-AlternativeModValue $Game "${prefix}LaunchAlt"
            ProbeFile         = Get-AlternativeModValue $Game "${prefix}ProbeFile"
            ProbeAbs          = Get-AlternativeModValue $Game "${prefix}ProbeAbs"
            RequiredAbs       = Get-AlternativeModValue $Game "${prefix}RequiredAbs"
            ProbeScope        = Get-AlternativeModValue $Game "${prefix}ProbeScope"
            RequiredFile      = Get-AlternativeModValue $Game "${prefix}RequiredFile"
            RequiredGroups    = Get-AlternativeModValue $Game "${prefix}RequiredFileGroups"
            RootLaunch        = [bool](Get-AlternativeModValue $Game "${prefix}RootLaunch")
            InstalledPathFile = Get-AlternativeModValue $Game "${prefix}InstalledPathFile"
            InstallerChoice   = Get-AlternativeModValue $Game "${prefix}InstallerChoice"
            Present           = [bool](Get-AlternativeModValue $State "${prefix}Present")
            Dir               = Get-AlternativeModValue $State "${prefix}Dir"
            Root              = Get-AlternativeModValue $State "${prefix}Root"
        })
    }
    return $definitions.ToArray()
}

function global:Set-AlternativeModStateFields {
    param([System.Collections.IDictionary]$State, $Game, $Presence)
    if (-not $State -or -not $Game) { return }
    foreach ($definition in @(Get-AlternativeModDefinitions -Game $Game -State $Presence)) {
        $prefix = [string]$definition.Mode
        $State["${prefix}Present"] = [bool](Get-AlternativeModValue $Presence "${prefix}Present")
        $State["${prefix}Dir"]     = Get-AlternativeModValue $Presence "${prefix}Dir"
        $State["${prefix}Root"]    = Get-AlternativeModValue $Presence "${prefix}Root"
        $State["${prefix}Name"]    = [string]$definition.Name
    }
    if ($Game.RouteModMatrix -and $Presence) {
        foreach ($name in @(
            'CurrentRoot','DepotRoot','CurrentModAPresent','CurrentModBPresent',
            'DepotModAPresent','DepotModBPresent','RouteUpdateTargets'
        )) {
            $value = Get-AlternativeModValue -Source $Presence -Name $name
            if ($null -ne $value) { $State[$name] = $value }
        }
    }
}

# Resolve an Update click to a preselected installer branch only when the
# scanner has exact single-slot evidence and that catalog slot explicitly
# opts into a choice value. Unknown or multi-slot updates keep opening the
# installer's normal menu, so this cannot guess the wrong mod.
function global:Get-InstallerChoiceForUpdate {
    param($Game, $State = $null)
    if (-not $Game) { return '' }
    # A route/mod matrix must remain visible. Preselecting only the mod would
    # throw away whether Current or Depot needs attention and recreates the
    # ambiguous two-stage Elden Ring flow this matrix replaces.
    if ($Game.RouteModMatrix) { return '' }
    if (-not $State -and $global:gameStateMap -and $Game.Title -and $global:gameStateMap.ContainsKey($Game.Title)) {
        $State = $global:gameStateMap[$Game.Title]
    }
    if ($Game.Id -eq 'bendy-vr' -and $State.Tag -eq 'vrupdate') { return 'Current' }
    $slot = [string](Get-AlternativeModValue -Source $State -Name 'UpdateTargetSlot')
    if ($slot -notmatch '^[A-H]$') { return '' }
    $choice = Get-AlternativeModValue -Source $Game -Name ("Mod${slot}InstallerChoice")
    if ([string]::IsNullOrWhiteSpace([string]$choice)) { return '' }
    return ([string]$choice).Trim()
}

# Keep update wording tied to the same exact physical slot used for installer
# routing.  A multi-mod tile must never merely say "Update Mod" when the scan
# can prove that only one of its installed alternatives is stale.
function global:Get-UpdateTargetDisplayName {
    param($Game, $State = $null)
    if (-not $Game) { return '' }
    if (-not $State -and $global:gameStateMap -and $Game.Title -and $global:gameStateMap.ContainsKey($Game.Title)) {
        $State = $global:gameStateMap[$Game.Title]
    }
    $slot = [string](Get-AlternativeModValue -Source $State -Name 'UpdateTargetSlot')
    if ($slot -notmatch '^[A-H]$') { return '' }
    $name = Get-AlternativeModValue -Source $Game -Name ("Mod${slot}Name")
    if ([string]::IsNullOrWhiteSpace([string]$name)) { return '' }
    $name = ([string]$name).Trim()
    $route = ('' + (Get-AlternativeModValue -Source $State -Name 'UpdateTargetRoute')).Trim()
    $count = 0
    try { $count = [int](Get-AlternativeModValue -Source $State -Name 'UpdateTargetCount') } catch {}
    if ($route) { return "$name ($route)" }
    if ($count -gt 1) { return "$name ($count builds)" }
    return $name
}

function global:Get-UpdateActionLabel {
    param($Game, $State = $null, [string]$Fallback = 'Update Mod')
    $name = Get-UpdateTargetDisplayName -Game $Game -State $State
    if ($name) { return "Update $name" }
    return $Fallback
}

function global:Get-AlternativeModTilePair {
    param($Game, $State)
    $present = @(Get-AlternativeModDefinitions -Game $Game -State $State | Where-Object Present)
    $order = @($Game.AlternativeTileOrder | Where-Object { $_ })
    if ($order.Count -eq 0) { return @($present | Select-Object -First 2) }
    $ordered = New-Object 'System.Collections.Generic.List[object]'
    foreach ($mode in $order) {
        foreach ($definition in $present) {
            if ($definition.Mode -eq [string]$mode -and -not @($ordered | Where-Object Mode -eq $definition.Mode).Count) {
                [void]$ordered.Add($definition)
            }
        }
    }
    foreach ($definition in $present) {
        if (-not @($ordered | Where-Object Mode -eq $definition.Mode).Count) { [void]$ordered.Add($definition) }
    }
    return @($ordered.ToArray() | Select-Object -First 2)
}

function global:Get-RouteModMatrixDefinitions {
    param($Game, $State)
    $result = New-Object 'System.Collections.Generic.List[object]'
    if (-not $Game -or -not $Game.RouteModMatrix -or -not $State) { return $result.ToArray() }
    foreach ($route in @('Current','Depot')) {
        foreach ($slot in @('A','B')) {
            $present = [bool](Get-AlternativeModValue $State "${route}Mod${slot}Present")
            if (-not $present) { continue }
            $modName = [string](Get-AlternativeModValue $Game "Mod${slot}Name")
            $routeLabel = if ($route -eq 'Depot') { 'Depot 1.16.2 (never update)' } else { 'Current' }
            [void]$result.Add([pscustomobject]@{
                Mode="${route}Mod${slot}"; Present=$true
                Name="$routeLabel + $modName"; ButtonLabel="$routeLabel + $modName"
                Route=$route; Slot=$slot
            })
        }
    }
    return $result.ToArray()
}

# -------------------------------------------------------
# Read game-specific README from disk and split into
# sections (## headings). Returns hashtable of section
# name -> body string. Empty hashtable if file missing.
# Used by the Discover detail view.
# -------------------------------------------------------
function global:Read-GameReadme {
    param($Game)
    $sections = [ordered]@{}
    # Resolve the folder that may contain a README. Two cases:
    #   1) Regular games with a Bat field -> README sits next to the
    #      installer .bat / .ps1
    #   2) External games (Type=steam) without a Bat but with an
    #      AddonInstaller -> README sits in the addon folder. Used
    #      for the HL2VR family which gets its README from the
    #      HL2VRU folder so all three cards (base + Ep1 + Ep2)
    #      surface the same combined info on their detail pages.
    $modDir = $null
    if ($Game.Bat) {
        $batPath = Join-Path $script:scriptDir $Game.Bat
        $modDir  = Split-Path -Parent $batPath
    } elseif ($Game.AddonInstaller) {
        $addonPath = Join-Path $script:scriptDir $Game.AddonInstaller
        $modDir    = Split-Path -Parent $addonPath
    } elseif ($Game.ReadmeDir) {
        # Guide-only entries (e.g. Wabbajack modlists) have no
        # installer but still ship a README in a dedicated folder.
        $modDir = Join-Path $script:scriptDir $Game.ReadmeDir
    }
    if (-not $modDir -or -not (Test-Path $modDir)) { return $sections }
    $readme = Get-ChildItem -Path $modDir -Filter "README*.md" -ErrorAction SilentlyContinue |
              Select-Object -First 1
    if (-not $readme) { return $sections }
    try {
        $raw = Get-Content $readme.FullName -Raw -Encoding UTF8
    } catch { return $sections }
    # Stash the README's folder so callers can resolve relative
    # image paths like ![alt](ControllerLayout.webp) to absolute
    # ones during rendering.
    $sections["_baseDir"] = $modDir
    # OPT-OUT OF THE AUTOMATIC SECTION ORDER.
    # The detail page normally re-sorts sections (a preferred set first,
    # then the rest, then support/uninstall/credits at the end). That is
    # right for a README about ONE mod, but it shreds a README that
    # covers TWO mods one after another - sections would get pulled out
    # of their mod's block. A README can switch the sorting off with a
    # single line anywhere in it:
    #     <!-- hub:keep-order -->
    # Then the page renders every section in FILE ORDER, exactly as
    # written. Nothing else changes.
    if ($raw -match '(?m)^\s*<!--\s*hub:keep-order\s*-->\s*$') { $sections["_keepOrder"] = $true }
    # Split on lines that begin with "## " (h2). The first chunk
    # before any h2 is the tagline; we record it under "_tagline".
    $lines = $raw -split "`r?`n"
    $current = "_tagline"
    $buffer = New-Object System.Collections.ArrayList
    $inFence = $false
    foreach ($line in $lines) {
        # Track code fences so that '##' comment lines INSIDE a fenced
        # config block aren't mistaken for section headings (which would
        # tear the block apart).
        if ($line -match '^\s*```') {
            $inFence = -not $inFence
            [void]$buffer.Add($line)
            continue
        }
        if (-not $inFence -and $line -match '^\s*>>>\s?(.*)$') {
            # Flavour quip: pull it out into its own key so it is
            # always rendered as the closing accent box, regardless of
            # which (possibly skipped, e.g. "More info") section it
            # textually sits under in the markdown.
            $sections["_quip"] = $matches[1].Trim()
            continue
        }
        if (-not $inFence -and $line -match '^##\s+(.+)$') {
            if ($buffer.Count -gt 0) {
                $sections[$current] = ($buffer -join "`n").Trim()
            }
            $current = $matches[1].Trim()
            $buffer = New-Object System.Collections.ArrayList
        } elseif (-not $inFence -and $line -match '^#\s+') {
            # Skip the h1 title line entirely (we already have $Game.Title)
            continue
        } else {
            [void]$buffer.Add($line)
        }
    }
    if ($buffer.Count -gt 0) {
        $sections[$current] = ($buffer -join "`n").Trim()
    }
    # A plain final README paragraph used to remain inside its donation/link
    # box while the catalog rendered the same quip again as the page footer.
    # Remove only complete, known quip lines; prose, links and code stay intact.
    $knownQuips=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach($quip in @($Game.Quip,$Game.ModAQuip,$Game.ModBQuip,$sections['_quip'])){
        if($quip){[void]$knownQuips.Add((([string]$quip).Trim().Trim([char[]]' *_') -replace '\s+',' '))}
    }
    foreach($key in @($sections.get_Keys())){
        if(([string]$key).StartsWith('_')){continue}
        $kept=[Collections.Generic.List[string]]::new();$inCode=$false
        foreach($bodyLine in ([string]$sections[$key] -split '\r?\n')){
            if($bodyLine -match '^\s*```'){$inCode=-not $inCode;$kept.Add($bodyLine);continue}
            $lineKey=$bodyLine.Trim().Trim([char[]]' *_') -replace '\s+',' '
            if(-not $inCode -and $knownQuips.Contains($lineKey)){continue}
            $kept.Add($bodyLine)
        }
        $sections[$key]=($kept -join "`n").Trim()
    }
    return $sections
}

# -------------------------------------------------------
# Color helpers

# -------------------------------------------------------
# Color helpers: derive tinted card backgrounds, family pill
# colors, and brushes used for the new visual states.
# All helpers stay self-contained - no globals, no caches -
# so callers can rebuild brushes any time without side-effects.
# -------------------------------------------------------

# Convert hex string ("#rrggbb") to a System.Windows.Media.Color.
# Returns black-with-zero-alpha if parsing fails (defensive).
function global:ConvertTo-MediaColor {
    param([string]$Hex)
    try {
        return [System.Windows.Media.ColorConverter]::ConvertFromString($Hex)
    } catch {
        return [System.Windows.Media.Color]::FromArgb(0,0,0,0)
    }
}

# Returns a glow-safe version of an accent colour. Very dark accents
# (e.g. Iron Lung's deep red #aa3333) produce a glow that's invisible
# against the dark card background. If the colour's perceived
# brightness is below a threshold we lighten it toward white just
# enough to read as a halo, while keeping its hue. Bright accents are
# returned unchanged. Always returns a System.Windows.Media.Color.
function global:Get-GlowColor {
    param([string]$Hex)
    $c = ConvertTo-MediaColor $Hex
    try {
        # Perceived luminance (Rec. 601).
        $lum = (0.299 * $c.R) + (0.587 * $c.G) + (0.114 * $c.B)
        $minLum = 140.0
        if ($lum -lt $minLum -and $lum -gt 0) {
            # Scale the channels up so luminance reaches the floor,
            # then clamp. Keeps the hue ratio, just brighter.
            $factor = $minLum / $lum
            $r = [int][math]::Min(255, $c.R * $factor)
            $g = [int][math]::Min(255, $c.G * $factor)
            $b = [int][math]::Min(255, $c.B * $factor)
            return [System.Windows.Media.Color]::FromRgb($r, $g, $b)
        }
    } catch {}
    return $c
}

# Attach a "shine sweep" hover effect to any clickable Border.
# The sweep reads whatever the button's Background looks like at
# MouseEnter time (so it adapts to install/update/VR-Ready/etc
# state without knowing about them) and animates a brighter band
# diagonally across. On MouseLeave the original background is
# restored exactly - this never causes a permanent color change.
#
# Skip cases (helper bails out, leaves button untouched):
#   - Background is null (no fill to sweep over)
#   - Background is a non-SolidColorBrush (already a gradient -
#     someone else is animating, don't fight)
#   - Button is disabled (IsEnabled false)
#
# If the same button has its own MouseEnter handler that does
# state-aware work (e.g. the Install card-button which also pulses
# the accent cap), that handler should run AFTER subscribing to
# this so it can override the simple sweep with its richer one.
# The Install button keeps its bespoke version; this helper is
# for everywhere else.
# ONE hover treatment for every button on the detail page: the sweep
# shine PLUS a glow ring in the button's own colour. Before this the
# page mixed three behaviours - some buttons brightened their
# background, some swept, the Flat/VR switch had a glow ring, some had
# nothing. This is now the standard; the Flat/VR switch was the model.
#
# WHY THE GLOW SITS ON ITS OWN RING AND NOT ON THE BUTTON:
# a WPF Effect renders the element AND ITS WHOLE CONTENT through the
# effect, so a DropShadowEffect on the button puts a coloured halo
# behind every glyph - the label looked smudged on hover (reported for
# Open in Steam, Mod Page and the Flat/VR switch). The glow therefore
# lives on a separate Border that has NO content: only its stroke can
# glow, and the text stays crisp.
#
# The ring is built on the FIRST hover, not at attach time. Several
# call sites assign the button's Child after wiring up hover, and
# wrapping a child that does not exist yet would be destroyed by that
# later assignment.
#
# The colour comes from the button's OWN border, so every button keeps
# its identity (green for launch, blue for Flat/VR and Update, grey for
# the neutral ones) while the BEHAVIOUR is identical everywhere. For a
# button whose border is a gradient (Add-ButtonGloss) the gradient's
# base stop is used.
function global:Add-StandardHover {
    param(
        [System.Windows.Controls.Border]$Border,
        [double]$Opacity = 0.85,
        [int]$Blur = 14,
        # How much white is mixed into the ring colour.
        [double]$Lighten = 0.35
    )
    if (-not $Border) { return }
    Add-SweepHover -Border $Border

    # Resolve one solid colour to build the ring from.
    $baseColor = $null
    try {
        $bb = $Border.BorderBrush
        if ($bb -is [System.Windows.Media.SolidColorBrush]) {
            $baseColor = $bb.Color
        } elseif ($bb -is [System.Windows.Media.GradientBrush] -and $bb.GradientStops.Count -gt 0) {
            # Add-ButtonGloss paints a top-lit gradient; its LAST stop is
            # the button's real border colour.
            $baseColor = $bb.GradientStops[$bb.GradientStops.Count - 1].Color
        } elseif ($Border.Background -is [System.Windows.Media.SolidColorBrush]) {
            $baseColor = $Border.Background.Color
        }
    } catch { }
    if (-not $baseColor) { return }   # nothing to build from; the sweep carries it

    $ringColor = [System.Windows.Media.Color]::FromRgb(
        [byte][Math]::Min(255, [int]($baseColor.R + (255 - $baseColor.R) * $Lighten)),
        [byte][Math]::Min(255, [int]($baseColor.G + (255 - $baseColor.G) * $Lighten)),
        [byte][Math]::Min(255, [int]($baseColor.B + (255 - $baseColor.B) * $Lighten)))
    $state = @{ Ring = $null }

    $Border.Add_MouseEnter({
        if (-not $this.IsEnabled) { return }
        try {
            if (-not $state.Ring) {
                $pad = $this.Padding
                $bt  = $this.BorderThickness
                if ($bt.Top -le 0) { $bt = [System.Windows.Thickness]::new(1.5) }
                $ring = New-Object System.Windows.Controls.Border
                $ring.CornerRadius     = $this.CornerRadius
                $ring.BorderThickness  = $bt
                $ring.BorderBrush      = New-Object System.Windows.Media.SolidColorBrush $ringColor
                $ring.Background       = [System.Windows.Media.Brushes]::Transparent
                $ring.IsHitTestVisible = $false
                # Negative padding pulls the ring back out to the button's
                # own edge - it wraps the CONTENT, so without this it would
                # sit inset and read as a second, smaller outline.
                $ring.Margin = [System.Windows.Thickness]::new(-$pad.Left, -$pad.Top, -$pad.Right, -$pad.Bottom)
                $g = New-Object System.Windows.Media.Effects.DropShadowEffect
                $g.Color = $ringColor; $g.BlurRadius = $Blur; $g.ShadowDepth = 0; $g.Opacity = $Opacity
                $ring.Effect = $g
                $holder = New-Object System.Windows.Controls.Grid
                $old = $this.Child
                $this.Child = $null
                if ($old) { [void]$holder.Children.Add($old) }
                [void]$holder.Children.Add($ring)
                $this.Child = $holder
                $state.Ring = $ring
            }
            $state.Ring.Visibility = [System.Windows.Visibility]::Visible
        } catch { }
    }.GetNewClosure())

    $Border.Add_MouseLeave({
        try { if ($state.Ring) { $state.Ring.Visibility = [System.Windows.Visibility]::Collapsed } } catch { }
    }.GetNewClosure())
}

function global:Add-SweepHover {
    param(
        [System.Windows.Controls.Border]$Border,
        [int]$DurationMs = 700,
        # Peak intensity = how much white-mix the sweep introduces.
        # 0.18 reads as a soft shine on dark buttons; 0.30 is more
        # noticeable on mid-tones; 0.45 is for transparent/very
        # dark fills where you want a clear band.
        [double]$PeakMix = 0.22
    )
    if (-not $Border) { return }

    $Border.Add_MouseEnter({
        if (-not $this.IsEnabled) { return }
        $bg = $this.Background
        if (-not $bg) { return }
        # Only sweep over solid colors. If something else has
        # already painted a gradient (custom hover, in-flight
        # animation), don't compete.
        if (-not ($bg -is [System.Windows.Media.SolidColorBrush])) { return }

        $base = $bg.Color
        # Peak: same color shifted toward white. The mix amount
        # is read from a per-button override if present, else
        # from a sensible default.
        $mix = if ($this.Resources.Contains("sweepPeakMix")) {
            [double]$this.Resources.Item("sweepPeakMix")
        } else { 0.22 }
        $peak = [System.Windows.Media.Color]::FromArgb(
            $base.A,
            [byte]([Math]::Min(255, [int]([Math]::Round($base.R + (255 - $base.R) * $mix)))),
            [byte]([Math]::Min(255, [int]([Math]::Round($base.G + (255 - $base.G) * $mix)))),
            [byte]([Math]::Min(255, [int]([Math]::Round($base.B + (255 - $base.B) * $mix))))
        )

        # Stash the resting brush. Key is namespaced so it can't
        # collide with the Install button's own preHoverBrush
        # which uses the same string; this helper is registered
        # via "swvBrush" only.
        if ($this.Resources.Contains("swvBrush")) {
            $this.Resources.Remove("swvBrush") | Out-Null
        }
        $this.Resources.Add("swvBrush", $bg)

        # Build the five-stop sweep: two outer anchors at base
        # color, three inner stops (lead/peak/tail) animated.
        $brush = New-Object System.Windows.Media.LinearGradientBrush
        $brush.StartPoint = New-Object System.Windows.Point 0, 0
        $brush.EndPoint   = New-Object System.Windows.Point 1, 1
        $sOutA = New-Object System.Windows.Media.GradientStop $base, 0.0
        $sLead = New-Object System.Windows.Media.GradientStop $base, 0.0
        $sPeak = New-Object System.Windows.Media.GradientStop $peak, 0.0
        $sTail = New-Object System.Windows.Media.GradientStop $base, 0.0
        $sOutB = New-Object System.Windows.Media.GradientStop $base, 1.0
        $brush.GradientStops.Add($sOutA) | Out-Null
        $brush.GradientStops.Add($sLead) | Out-Null
        $brush.GradientStops.Add($sPeak) | Out-Null
        $brush.GradientStops.Add($sTail) | Out-Null
        $brush.GradientStops.Add($sOutB) | Out-Null
        $this.Background = $brush

        $dur = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(700))
        if ($this.Resources.Contains("sweepDuration")) {
            $dur = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds([int]$this.Resources.Item("sweepDuration")))
        }
        $aLead = New-Object System.Windows.Media.Animation.DoubleAnimation -0.35, 1.05, $dur
        $aPeak = New-Object System.Windows.Media.Animation.DoubleAnimation -0.20, 1.20, $dur
        $aTail = New-Object System.Windows.Media.Animation.DoubleAnimation -0.05, 1.35, $dur
        $sLead.BeginAnimation([System.Windows.Media.GradientStop]::OffsetProperty, $aLead)
        $sPeak.BeginAnimation([System.Windows.Media.GradientStop]::OffsetProperty, $aPeak)
        $sTail.BeginAnimation([System.Windows.Media.GradientStop]::OffsetProperty, $aTail)
    })

    $Border.Add_MouseLeave({
        # Restore exactly what was there on Enter. If nothing
        # was stashed, leave the button alone - means MouseEnter
        # bailed out (disabled / null bg / non-solid brush) and
        # we have no business changing anything now.
        if ($this.Resources.Contains("swvBrush")) {
            $orig = $this.Resources.Item("swvBrush")
            if ($orig) { $this.Background = $orig }
            $this.Resources.Remove("swvBrush") | Out-Null
        }
    })
}

# Soft glow hover for state-aware buttons (filter pills, nav).
# Unlike Add-SweepHover, the *background* is left untouched - that
# matters for filters where bg encodes active/inactive state. We
# only flip the border to the accent color and brighten the text
# and any inline icons (Paths) inside the button. On leave we
# restore exactly what we stashed, so no permanent drift even if
# the button's state changed mid-hover.
function global:Add-GlowHover {
    param(
        [System.Windows.Controls.Border]$Border,
        # Accent for the hover-border. Default is the Hub's
        # ambient grey-purple - filters can pass their own.
        [string]$AccentHex = "#5566aa",
        # Optional: hex of the background that means "already
        # active/selected". When the button currently has this
        # background, the glow MouseEnter is skipped entirely.
        # Used for toggle-groups like S/M/L where active state is
        # bg-encoded and we don't want to glow over a selection.
        [string]$SkipWhenBgIs = $null
    )
    if (-not $Border) { return }

    # Walk the visual tree of the button and pick out the things
    # we want to brighten on hover. Returns @{TextBlocks=@(); Paths=@()}.
    $collectChildren = {
        param($root)
        $tbs = New-Object System.Collections.ArrayList
        $paths = New-Object System.Collections.ArrayList
        $shapes = New-Object System.Collections.ArrayList
        $stack = New-Object System.Collections.Stack
        $stack.Push($root)
        while ($stack.Count -gt 0) {
            $node = $stack.Pop()
            if ($node -is [System.Windows.Controls.TextBlock]) {
                [void]$tbs.Add($node)
            } elseif ($node -is [System.Windows.Shapes.Path]) {
                [void]$paths.Add($node)
            } elseif ($node -is [System.Windows.Shapes.Shape]) {
                # Other Shape subclasses (Ellipse, Rectangle, Line)
                # use Fill instead of Stroke for their visible color.
                # DiscoverBtn's icon-dots are Ellipses. Path is its
                # own branch above because it commonly uses Stroke.
                [void]$shapes.Add($node)
            }
            if ($node -is [System.Windows.Controls.Panel]) {
                foreach ($child in $node.Children) { $stack.Push($child) }
            } elseif ($node -is [System.Windows.Controls.Border]) {
                if ($node.Child) { $stack.Push($node.Child) }
            } elseif ($node -is [System.Windows.Controls.Canvas]) {
                # Canvas is a Panel subclass, but include it
                # explicitly here so the iteration stays correct
                # if Panel-detection misses for any reason.
                foreach ($child in $node.Children) { $stack.Push($child) }
            }
        }
        return @{ TextBlocks = $tbs; Paths = $paths; Shapes = $shapes }
    }

    $Border.Add_MouseEnter({
        if (-not $this.IsEnabled) { return }
        # Skip when the button is already in its "active" state -
        # caller passes a SkipWhenBgIs hex; if the current bg
        # matches, the glow would compete with the selection
        # signal. We compare by RGB bytes, not by brush identity:
        # a freshly-converted brush from the same hex is a different
        # instance.
        $skipHex = $this.Resources.Item("ghSkipBg")
        if ($skipHex -and ($this.Background -is [System.Windows.Media.SolidColorBrush])) {
            try {
                $skipCol = [System.Windows.Media.ColorConverter]::ConvertFromString($skipHex)
                $cur = $this.Background.Color
                if ($cur.R -eq $skipCol.R -and $cur.G -eq $skipCol.G -and $cur.B -eq $skipCol.B) {
                    return
                }
            } catch {}
        }

        # Stash so MouseLeave can restore. Border thickness is NOT
        # touched - layout shifts ripple through the whole row and
        # cause neighboring buttons to jitter. Callers must give
        # their button a 1px transparent border in XAML so this
        # helper only flips BorderBrush.
        if ($this.Resources.Contains("ghBdBrush")) { $this.Resources.Remove("ghBdBrush") | Out-Null }
        $this.Resources.Add("ghBdBrush", $this.BorderBrush)

        $accent = $this.Resources.Item("ghAccentHex")
        if (-not $accent) { $accent = "#5566aa" }
        $this.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($accent)

        # Brighten all text, stroke-paths and shape fills. Stash
        # originals on each element so restore can find them later.
        $collected = & $this.Resources.Item("ghCollect") $this
        foreach ($tb in $collected.TextBlocks) {
            if (-not $tb.Resources.Contains("ghFg")) {
                $tb.Resources.Add("ghFg", $tb.Foreground)
            }
            $tb.Foreground = [System.Windows.Media.Brushes]::White
        }
        foreach ($p in $collected.Paths) {
            if (-not $p.Resources.Contains("ghStroke")) {
                $p.Resources.Add("ghStroke", $p.Stroke)
            }
            $p.Stroke = [System.Windows.Media.Brushes]::White
        }
        foreach ($s in $collected.Shapes) {
            if (-not $s.Resources.Contains("ghFill")) {
                $s.Resources.Add("ghFill", $s.Fill)
            }
            $s.Fill = [System.Windows.Media.Brushes]::White
        }
    })

    $Border.Add_MouseLeave({
        if ($this.Resources.Contains("ghBdBrush")) {
            $orig = $this.Resources.Item("ghBdBrush")
            if ($orig) { $this.BorderBrush = $orig }
            $this.Resources.Remove("ghBdBrush") | Out-Null
        }

        $collected = & $this.Resources.Item("ghCollect") $this
        foreach ($tb in $collected.TextBlocks) {
            if ($tb.Resources.Contains("ghFg")) {
                $orig = $tb.Resources.Item("ghFg")
                if ($orig) { $tb.Foreground = $orig }
                $tb.Resources.Remove("ghFg") | Out-Null
            }
        }
        foreach ($p in $collected.Paths) {
            if ($p.Resources.Contains("ghStroke")) {
                $orig = $p.Resources.Item("ghStroke")
                if ($orig) { $p.Stroke = $orig }
                $p.Resources.Remove("ghStroke") | Out-Null
            }
        }
        foreach ($s in $collected.Shapes) {
            if ($s.Resources.Contains("ghFill")) {
                $orig = $s.Resources.Item("ghFill")
                if ($orig) { $s.Fill = $orig }
                $s.Resources.Remove("ghFill") | Out-Null
            }
        }
    })

    # Persist collector + accent + skip-bg on the button so closures find them.
    if ($Border.Resources.Contains("ghCollect")) { $Border.Resources.Remove("ghCollect") | Out-Null }
    if ($Border.Resources.Contains("ghAccentHex")) { $Border.Resources.Remove("ghAccentHex") | Out-Null }
    if ($Border.Resources.Contains("ghSkipBg")) { $Border.Resources.Remove("ghSkipBg") | Out-Null }
    $Border.Resources.Add("ghCollect", $collectChildren)
    $Border.Resources.Add("ghAccentHex", $AccentHex)
    if ($SkipWhenBgIs) {
        $Border.Resources.Add("ghSkipBg", $SkipWhenBgIs)
    }
}

# Reduce eye-strain on saturated accents when used as a button fill.
# Pure #ff0000 / #ffff00 / #00ff00 etc are great as theme stamps but
# painful as a 200x40 solid block. We desaturate ~30% and pull
# brightness down ~10%, only when the source is in the "too punchy"
# zone (high sat AND high val). Mild colors pass through.
function global:Get-DampenedAccentHex {
    param([string]$Hex)
    $c = ConvertTo-MediaColor $Hex
    $r = $c.R / 255.0; $g = $c.G / 255.0; $b = $c.B / 255.0
    $max = [Math]::Max([Math]::Max($r, $g), $b)
    $min = [Math]::Min([Math]::Min($r, $g), $b)
    $v = $max
    $delta = $max - $min
    $s = if ($max -eq 0) { 0 } else { $delta / $max }
    # Only dampen if saturation > 0.7 AND value > 0.75 (the truly punchy ones)
    if ($s -le 0.7 -or $v -le 0.75) { return $Hex }

    # Compute hue
    $h = 0.0
    if ($delta -ne 0) {
        if ($max -eq $r) {
            $h = (($g - $b) / $delta) % 6
        } elseif ($max -eq $g) {
            $h = ($b - $r) / $delta + 2
        } else {
            $h = ($r - $g) / $delta + 4
        }
        $h *= 60
        if ($h -lt 0) { $h += 360 }
    }

    # Dampen: -30% sat, -10% val
    $s = [Math]::Max(0.0, $s * 0.70)
    $v = [Math]::Max(0.0, $v * 0.90)

    # HSV -> RGB
    $cc = $v * $s
    $x = $cc * (1 - [Math]::Abs((($h / 60) % 2) - 1))
    $m = $v - $cc
    if     ($h -lt  60) { $r2 = $cc; $g2 = $x;  $b2 = 0  }
    elseif ($h -lt 120) { $r2 = $x;  $g2 = $cc; $b2 = 0  }
    elseif ($h -lt 180) { $r2 = 0;   $g2 = $cc; $b2 = $x }
    elseif ($h -lt 240) { $r2 = 0;   $g2 = $x;  $b2 = $cc }
    elseif ($h -lt 300) { $r2 = $x;  $g2 = 0;   $b2 = $cc }
    else                { $r2 = $cc; $g2 = 0;   $b2 = $x  }
    $rr = [int]([Math]::Round(($r2 + $m) * 255))
    $gg = [int]([Math]::Round(($g2 + $m) * 255))
    $bb = [int]([Math]::Round(($b2 + $m) * 255))
    return ("#{0:X2}{1:X2}{2:X2}" -f $rr, $gg, $bb)
}

# ---------------------------------------------------------------
# PC Power Scale: rough hardware-tier hint for each game.
# The scale runs LOW -> BASIC -> SOLID -> STRONG -> HIGH -> EXTREME.
# Each tier has a representative GPU/CPU pair shown in the detail
# view. Some games span two tiers (e.g. "SOLID-STRONG" for ones
# whose appetite varies a lot by settings) - those get a range
# instead of a single marker.
#
# A returned object has:
#   StartIdx  - 0..5, the leftmost tier index
#   EndIdx    - 0..5, the rightmost tier index (== StartIdx for single-tier)
#   IsRange   - bool ($true if EndIdx > StartIdx)
# ---------------------------------------------------------------
$global:PowerTiers = @(
    @{ Key="LOW";     Label="LOW";        Gpu="GTX 1070";          Cpu="i7-7700 / R5 1600" },
    @{ Key="BASIC";   Label="BASIC";      Gpu="GTX 1080 / RTX 2060";Cpu="i7-8700K / R5 3600" },
    @{ Key="SOLID";   Label="SOLID";      Gpu="RTX 3060 Ti";       Cpu="R5 5600 / i5-12400F" },
    @{ Key="STRONG";  Label="STRONG";     Gpu="RTX 4070 / Super";  Cpu="R5 7600 / i5-13600K" },
    @{ Key="HIGH";    Label="HIGH";       Gpu="RTX 4080 / Super";  Cpu="R7 7800X3D" },
    @{ Key="EXTREME"; Label="EXTREME";    Gpu="RTX 4090 / 5090";   Cpu="R7 9800X3D+" }
)

function global:Get-PowerTierIndex {
    param([string]$Key)
    for ($i = 0; $i -lt $global:PowerTiers.Count; $i++) {
        if ($global:PowerTiers[$i].Key -eq $Key) { return $i }
    }
    return 2  # default = SOLID
}

# ---------------------------------------------------------------
# GPU detection + rough tier mapping ("Compare my GPU" feature).
# Reading the GPU name happens ONLY when the user clicks Compare
# (the click is the consent). Local WMI only, no network; cached
# for the session. The mapping is deliberately coarse - PCVR
# performance is not an exact science - so tiers are broad bands.
# Return contract of Get-GpuTierIndex:
#    0..5 = tier index (LOW..EXTREME)
#   -1    = unknown GPU (not in the pattern list)
#   -2    = known but BELOW the LOW tier floor (~GTX 1070)
# ---------------------------------------------------------------
# Integrated graphics that sit in the CPU / on the board. These are
# the ones that must NEVER win over a dedicated card. Matching is by
# name because that is the only field Win32_VideoController fills
# reliably on every Windows build.
#   - Intel iGPUs: "Intel(R) UHD Graphics 770", "Iris Xe Graphics"
#   - Intel Meteor Lake iGPU is called "Intel(R) Arc(TM) Graphics" -
#     with NO model number. A real card is "Intel(R) Arc(TM) A770",
#     so the model number is what separates them.
#   - AMD APUs: "AMD Radeon(TM) Graphics", "Radeon(TM) Vega 8
#     Graphics", and the mobile 6xxM/7xxM/8xxM series.
$global:HubIntegratedGpuPattern =
    '(?i)(Intel.*(UHD|HD Graphics|Iris|Xe Graphics)' +
    '|Intel.*Arc.*Graphics(?!.*\b[A-B]\d{3}\b)' +
    '|Radeon\(?TM\)?\s*Graphics$' +
    '|Radeon Graphics$' +
    '|Vega \d+ Graphics' +
    '|\b(6[68]0M|7[678]0M|8[89]0M)\b' +
    '|Integrated Graphics)'

# Decide whether an adapter sits on the board / in the CPU or is a
# separately fitted card. The name is only the LAST resort here -
# two harder signals come first:
#
#   1. PCI vendor from PNPDeviceID. VEN_10DE is NVIDIA, and NVIDIA
#      builds no PC integrated graphics, so that answer is final.
#   2. Dedicated video memory. An add-in card owns its VRAM and
#      reports gigabytes; an iGPU borrows system RAM and reports 0
#      or a small carve-out. 1.5 GB is well above every carve-out
#      seen and well below the smallest VR-capable card.
#   3. Only then the name pattern (Intel UHD/Iris, Radeon(TM)
#      Graphics, Vega n, the mobile APU series).
#
# Returns "dedicated", "integrated" or "unknown". Unknown is NOT
# treated as integrated anywhere - an unrecognised card must never
# lose to an iGPU just because nobody has heard of it yet.
function global:Get-GpuKind {
    param([string]$Name, [int64]$Vram = 0, [string]$Pnp = "")
    if ($Pnp -match '(?i)VEN_10DE') { return "dedicated" }
    if ($Vram -ge 1610612736)       { return "dedicated" }   # >= 1.5 GB
    if ($Name -match $global:HubIntegratedGpuPattern) { return "integrated" }
    if ($Vram -gt 0 -and $Vram -lt 1610612736)        { return "integrated" }
    return "unknown"
}

# Pick the card the user actually games on out of a list of adapters.
# Kept separate from the WMI read so the decision can be tested with
# real adapter names without a graphics stack.
#
# $Candidates: array of hashtables @{ Name = <string>; Vram = <int64>;
#              Pnp = <string> }   (Vram and Pnp optional)
# Ranking, in this order:
#   1. dedicated, then unknown, then integrated  (the whole point)
#   2. higher recognised power tier before lower  (Get-GpuTierIndex,
#      the same mapping the comparison itself uses)
#   3. more dedicated video memory
#   4. original enumeration order
# Returns the winning name, or $null when the list is empty.
function global:Select-DedicatedGpuName {
    param([array]$Candidates)
    if (-not $Candidates -or $Candidates.Count -eq 0) { return $null }
    $i = 0
    $scored = foreach ($c in $Candidates) {
        $nm = [string]$c.Name
        $tier = -1
        if (Get-Command Get-GpuTierIndex -ErrorAction SilentlyContinue) { $tier = [int](Get-GpuTierIndex -Name $nm) }
        $kind = Get-GpuKind -Name $nm -Vram ([int64]$c.Vram) -Pnp ([string]$c.Pnp)
        [pscustomobject]@{
            Name       = $nm
            Kind       = $kind
            Integrated = switch ($kind) { "dedicated" { 0 } "unknown" { 1 } default { 2 } }
            Tier       = $tier
            Vram       = [int64]($c.Vram)
            Order      = $i++
        }
    }
    $best = $scored | Sort-Object @{Expression='Integrated';Ascending=$true},
                                  @{Expression='Tier';Ascending=$false},
                                  @{Expression='Vram';Ascending=$false},
                                  @{Expression='Order';Ascending=$true} |
            Select-Object -First 1
    return $best.Name
}

# Dedicated video memory in bytes for one adapter. Win32_VideoController
# .AdapterRAM is a uint32 and therefore caps out at 4 GB (and reads 0 on
# plenty of drivers), so the driver key is asked first: WDDM stores the
# true size as qwMemorySize under the display class. Returns 0 when
# nothing usable is found - the caller treats that as "no information",
# never as "no card".
function global:Get-GpuVramBytes {
    param([string]$Name, $Controller = $null)
    $bytes = 0
    try {
        $classRoot = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
        foreach ($k in @(Get-ChildItem -LiteralPath $classRoot -ErrorAction SilentlyContinue)) {
            $p = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue
            if (-not $p) { continue }
            if ([string]$p.DriverDesc -ne $Name) { continue }
            $q = $p.'HardwareInformation.qwMemorySize'
            if ($q) { $bytes = [int64]$q; break }
        }
    } catch { }
    if ($bytes -le 0 -and $Controller -and $Controller.AdapterRAM) {
        try { $bytes = [int64]$Controller.AdapterRAM } catch { }
    }
    if ($bytes -lt 0) { $bytes = 0 }
    return $bytes
}

function global:Get-InstalledGpuName {
    if ($global:HubGpuName) { return $global:HubGpuName }
    try {
        $gpus = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction Stop | Where-Object { $_.Name })
        if ($gpus.Count -eq 0) { return $null }
        # Drop virtual display adapters (streamers, remote desktop, VD).
        $virtualPat = 'Microsoft Basic|Virtual|Remote|Parsec|DisplayLink|Idd|VMware|VirtualBox'
        $real = @($gpus | Where-Object { $_.Name -notmatch $virtualPat })
        if ($real.Count -eq 0) { $real = $gpus }
        # Hand every adapter to the ranking - the old code took the FIRST
        # name that merely contained "NVIDIA|Radeon|Arc", which on a Ryzen
        # APU board matched the integrated "AMD Radeon(TM) Graphics"
        # before the dedicated card and reported the board chip.
        $cands = @($real | ForEach-Object {
            @{ Name = [string]$_.Name
               Vram = (Get-GpuVramBytes -Name ([string]$_.Name) -Controller $_)
               Pnp  = [string]$_.PNPDeviceID }
        })
        $picked = Select-DedicatedGpuName -Candidates $cands
        if (-not $picked) { $picked = [string]$real[0].Name }
        $global:HubGpuName = $picked
        return $global:HubGpuName
    } catch { return $null }
}

function global:Get-GpuTierIndex {
    param([string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name)) { return -1 }
    $n = $Name.ToUpperInvariant()
    $idx = -1

    # Ti/Super/GRE variants that outrun their base name are matched in a
    # HIGHER branch than the base number - the elseif cascade runs top-
    # down, so the first (strongest) branch that matches wins. Without
    # this, "1080 Ti" fell through to the plain \b1080\b tier and
    # "7900 GRE" was caught by the \b7900\b flagship tier.
    if ($n -match 'GEFORCE|NVIDIA|RTX|GTX|TITAN|QUADRO') {
        if     ($n -match '\b5090\b|\b4090\b')                                  { $idx = 5 }
        elseif ($n -match '5070 ?TI|\b5080\b|\b4080\b|3080 ?TI|4070 ?TI|\b3090\b') { $idx = 4 }
        elseif ($n -match '\b5070\b|\b4070\b|\b3080\b|5060 ?TI|RTX ?A6000|RTX ?A5000') { $idx = 3 }
        elseif ($n -match '\b5060\b|\b5050\b|\b4060\b|\b3070\b|\b3060\b|\b2080\b|\b2070\b|1080 ?TI|TITAN ?RTX|TITAN ?V|RTX ?A4[05]00') { $idx = 2 }
        elseif ($n -match '\b2060\b|\b1080\b|1070 ?TI|\b4050\b|TITAN|RTX ?A2000') { $idx = 1 }
        elseif ($n -match '\b1070\b|\b1660\b|\b3050\b|980 ?TI')               { $idx = 0 }
        elseif ($n -match '\b2050\b|\b1650\b|\b1630\b|\b1060\b|\b1050\b|\b1030\b|\bMX\d|\b9[0-9]0\b|\b7[0-9]0\b|\b6[0-9]0\b') { $idx = -2 }
    }
    elseif ($n -match 'RADEON|AMD') {
        if     ($n -match '9070 ?XT|7900 ?XT')                                  { $idx = 4 }
        elseif ($n -match '\b9070\b|7900 ?GRE|\b7800\b|\b6950\b|\b6900\b|\b6800\b') { $idx = 3 }
        elseif ($n -match '\b9060\b|\b7700\b|\b7600\b|\b6750\b|\b6700\b|\b6650\b') { $idx = 2 }
        elseif ($n -match '\b6600\b|\b5700\b|VEGA ?64|RADEON VII')              { $idx = 1 }
        elseif ($n -match '\b5600\b|VEGA ?56')                                  { $idx = 0 }
        elseif ($n -match '\b6500\b|\b6400\b|\b5500\b|\b5[0-9]0\b|\b4[0-9]0\b|VEGA|FURY|\bR9\b|\bR7\b|\b[6-8]\d0M\b|GRAPHICS$') { $idx = -2 }
    }
    elseif ($n -match 'INTEL|ARC') {
        if     ($n -match '\bB580\b|\bA770\b')                                  { $idx = 2 }
        elseif ($n -match '\bB570\b|\bA750\b|\bA580\b')                         { $idx = 1 }
        elseif ($n -match '\bA380\b|\bA310\b|IRIS|UHD|HD GRAPHICS')             { $idx = -2 }
    }

    # Laptop variants run well below their desktop namesakes.
    if ($n -match 'LAPTOP|MOBILE|MAX-Q') {
        if ($idx -ge 1) { $idx-- }
        elseif ($idx -eq 0) { $idx = -2 }
    }
    return $idx
}

# Resolve a game's power-tier band based on Martin's manual tier
# classification. Each title maps to one of:
#   LOW (0), BASIC (1), SOLID (2), STRONG (3), HIGH (4), EXTREME (5)
# Returns @{StartIdx, EndIdx, IsRange}. Prefer route-specific catalog tiers.
function global:Get-PowerTier {
    param($Game, [string]$Category = "")  # "MC" | "GP" | "EXT"
    $explicitTier = ([string]$Game.PowerTier).Trim() -replace '(?i)-P$', ''
    if ($explicitTier -and $global:PowerTiers.Key -contains $explicitTier) {
        $idx = Get-PowerTierIndex -Key $explicitTier
        return @{ StartIdx=$idx; EndIdx=$idx; IsRange=$false }
    }

    $title = if ($Game.Title) { $Game.Title } else { "" }
    $mod   = if ($Game.Mod)   { $Game.Mod }   else { "" }

    # Legacy estimates for entries without an explicit tier.
    # Source: Martin's compiled tier list. Edit here when revising.
    $tierMap = @{
        'Aliens versus Predator 2 VR' = 'SOLID-P'
        'Wreckfest 2 VR' = 'HIGH-P'
        'Wreckfest VR' = 'STRONG-P'
        'Hitman: Contracts VR' = 'SOLID-P'
        'Resident Evil 5 VR' = 'SOLID'
        'Gears of War: E-Day VR' = 'HIGH'
        'Resident Evil Code: Veronica X VR' = 'BASIC'
        'Agent 64: Spies Never Die VR' = 'BASIC'
        'I Hate This Place VR' = 'SOLID'
        'Blur VR' = 'SOLID-P'
        'Ratchet & Clank 1 VR' = 'STRONG-P'
        'Call of Duty: United Offensive VR' = 'SOLID-P'
        'Among the Sleep VR' = 'BASIC-P'
        'Black & White VR' = 'SOLID-P'
        'Dementium II HD VR' = 'SOLID-P'
        'Tomb Raider: Legend VR' = 'SOLID-P'
        'Final Fantasy VII Remake Intergrade VR' = 'STRONG-P'
        'Call of Duty: Black Ops VR' = 'SOLID-P'
        'Dead Space 2 VR' = 'STRONG-P'
        'Balatro VR' = 'SOLID-P'
        'Blood West VR' = 'SOLID-P'
        'GRID (2019) VR' = 'STRONG-P'
        'GRID Legends VR' = 'HIGH-P'
        'DiRT 4 VR' = 'STRONG-P'
        "Forza Horizon 4 VR - GrayHorizon" = "HIGH"
        "Forza Horizon 5 VR - GrayHorizon" = "HIGH"
        "Forza Horizon 6 VR - GrayHorizon" = "EXTREME"
        # Explicit estimates for the recently added publisher routes.
        "Arx Fatalis VR" = "BASIC"
        "Beyond: Two Souls VR" = "STRONG"
        "Fallout 3 VR" = "SOLID"
        "Fallout: New Vegas VR" = "SOLID"
        "Spec Ops: The Line VR" = "SOLID"
        "Journey VR" = "SOLID"
        "Penumbra: Black Plague VR" = "BASIC"
        "Penumbra: Requiem VR" = "BASIC"
        "Project Zomboid VR" = "SOLID"
        "Teardown VR" = "STRONG"
        "XIII Remake VR" = "SOLID"
        "Return to Castle Wolfenstein VR" = "BASIC"
        "Killing Floor 2 VR" = "STRONG"
        "Br$([char]0xFC)tal Legend VR" = "SOLID"
        "Forsaken VR" = "BASIC"
        "Rustler VR" = "SOLID"
        "Alan Wake VR" = "SOLID"
        "Call of Juarez VR" = "BASIC"
        "Call of Duty (2003) VR" = "SOLID"
        "Mirror's Edge Catalyst VR" = "HIGH"
        "Dungeon Keeper 2 VR" = "BASIC"
        # ---- LOW ----
        "Dredge VR"                               = "LOW"
        "Hexen II VR"                             = "LOW"
        "Lunistice VR"                            = "LOW"
        # 4032x2268 total, developed on an RTX 4090, and the game is
        # CPU-bound in places on top - the author says so himself.
        "Dishonored VR"                           = "STRONG"
        # KHARVOX renders DOOM 2016 in stereo at headset refresh rates;
        # the original game remains demanding even before VR overhead.
        "DOOM (2016) VR"                          = "STRONG"
        # Native stereo and tracked controllers add substantial load to an
        # already demanding renderer. HIGH stays conservative without claiming
        # an unproven RTX 4090/5090-class floor for this early alpha.
        "Warhammer 40K: Darktide VR"              = "HIGH"
        # Native stereo at a fixed 4K render target, with all four classes,
        # vehicles and tracked weapon presentation.
        "EARTH DEFENSE FORCE 6 VR"                = "STRONG"
        # A 2016 DX11 campaign rendered in alternate-frame stereo through
        # Northstar. The 75% default is intended for a broad range of GPUs.
        "Titanfall 2 VR"                          = "STRONG"
        # X4 is a heavy space simulation; the VR mod renders alternate eyes
        # and its author tested high-resolution 90 Hz on an RTX 3090.
        "X4: Foundations VR"                      = "HIGH"
        # The 2008 Forever engine is lightweight; TMFOXR adds native stereo
        # without replacing its renderer. BASIC leaves practical VR overhead.
        "TrackMania Nations Forever"              = "BASIC"
        "TrackMania United Forever"               = "BASIC"
        # A 1999 PlayStation game rebuilt as a native PC port. The
        # geometry is what it was in 1999; the stereo is generated on the
        # GPU from that same geometry, so there is very little to render
        # twice. The author develops it on an RTX A4500 over Virtual
        # Desktop, but the load is nowhere near that.
        "Silent Hill VR"                          = "LOW"

        # ---- BASIC ----
        "Alba VR"                      = "BASIC"
        "Flower VR"                    = "BASIC"
        "High Entropy: Challenges VR"  = "BASIC"
        "Aliens versus Predator VR"    = "BASIC"
        "MiSide VR"                   = "BASIC"
        "No One Lives Forever VR"     = "BASIC"
        "Super Mario 3D World VR"      = "STRONG"
        "Star Fox Enhanced PCVR"       = "BASIC"
        "Mario Kart Wii VR"            = "BASIC"
        "SOMA VR"                       = "SOLID"
        "Gran Turismo 2 PCVR"           = "BASIC"
        "Blade of Darkness VR"         = "BASIC"
        "No One Lives Forever 2 VR"    = "BASIC"
        "Richard Burns Rally VR"       = "BASIC"
        "Rebel Galaxy VR"              = "BASIC"
        # A small stylised Unity racer put through UUVR - light scene,
        # no heavy effects. BASIC.
        "Retrowave 2 VR"              = "BASIC"
        # The profile author reports excellent performance in this compact
        # Unity melee game; UUVR stereo still needs practical VR headroom.
        "ELDERBORN VR"                = "BASIC"
        "Amnesia VR"                   = "BASIC"
        "Apollo Justice: Ace Attorney Trilogy VR" = "BASIC"
        "Art of Rally VR"              = "BASIC"
        "Ashes 2063 VR"                = "BASIC"
        "Astrodogs VR"                 = "BASIC"
        "Mass Effect 1 LE VR"          = "STRONG"
        "Mass Effect 2 LE VR"          = "STRONG"
        "Mass Effect 3 LE VR"          = "STRONG"
        "GTA IV VR"                    = "SOLID"
        "Mouse P.I. For Hire VR"       = "STRONG"
        "My Friendly Neighborhood VR"  = "STRONG"
        "Outbound VR"                  = "STRONG"
        "Stardew Valley VR"            = "STRONG"
        "BioShock Remastered"          = "STRONG"
        "BioShock 2 Remastered"        = "STRONG"
        "Black Mesa VR"                = "STRONG"
        "Dinkum VR"                    = "STRONG"
        "New Star GP VR"                = "BASIC"
        "Mario Kart 64 VR"             = "BASIC"
        "Super Mario 64 VR"            = "BASIC"
        "Star Fox 64 VR"               = "BASIC"
        "Banjo-Kazooie VR"             = "BASIC"
        # Classic game rendering with stereo/OpenXR overhead; an estimated
        # entry-level PC VR tier until measured on real hardware.
        "Gothic II VR"                = "BASIC"
        "Turok VR"                    = "BASIC"
        # PS3 emulation plus two Vulkan views is demanding; individual
        # profiles and resolution settings can vary substantially.
        "RPCS3 VR"                    = "STRONG"
        "A Kingdom for Keflings VR"    = "BASIC"
        "Unreal Revived"              = "BASIC"
        "Mount & Blade II: Bannerlord VR" = "STRONG"
        "Diddy Kong Racing VR"         = "BASIC"
        "AWAY VR"                      = "SOLID"
        # Unity HDRP open world, and the mod draws TWO FULL RENDER PASSES
        # per frame - single-pass stereo cannot be added to a shipped
        # game. The author himself measures a 20 ms frame budget and
        # names shadows as the largest per-camera cost. STRONG.
        "Sons of the Forest"           = "STRONG"
        # The author states it plainly: the mod renders MULTI-PASS,
        # because the game's custom shaders are not compiled for
        # single-pass stereo - so every frame is drawn twice in full.
        # A small indie game, but that doubling is the whole cost.
        # renderScale is his own first lever against it.
        "White Knuckle VR"             = "SOLID"
        # A 1997 software-rendered game rebuilt into 3D. The scene is
        # tiny by modern standards and the mod does the reconstruction
        # on the CPU side; the GPU load is next to nothing. LOW.
        "Virtua Cop 2 VR"              = "LOW"
        "F-Zero X VR"                  = "BASIC"
        "Singularity VR"               = "SOLID"
        "Red Faction VR"               = "BASIC"
        "Pokemon Dramatic Shape VR"      = "BASIC"
        "Bendy VR"                     = "SOLID"
        "Call of Duty 4 VR"            = "STRONG"
        "Ghost Recon Wildlands VR"     = "STRONG"
        "Cloudpunk VR"                 = "BASIC"
        "Cloudpunk: City of Ghosts VR" = "BASIC"
        "Daggerfall VR"                = "BASIC"
        "Decimate Drive VR"            = "BASIC"
        "Doom 3 BFG VR"                = "BASIC"
        "Doom VR"                      = "BASIC"
        "Doom 2 VR"                    = "BASIC"
        "Dusk HD (DLC) VR"             = "BASIC"
        "Echo Generation 2 VR"         = "STRONG"
        "Firewatch VR"                 = "BASIC"
        "Garry's Mod VR"               = "BASIC"
        "Ghosts n Goblins Resurrection VR" = "BASIC"
        "Gunfire Reborn"               = "BASIC"
        "GTA Vice City VR"             = "SOLID"
        "Half-Life VR"                 = "BASIC"
        "Halo CE VR"                   = "BASIC"
        "Heretic VR"                   = "BASIC"
        "Iron Lung VR"                 = "BASIC"
        "Hexen VR"                     = "BASIC"
        "Hytale VR"                    = "SOLID"
        "Halo Master Chief Collection VR" = "SOLID"
        "Hollow Knight VR"             = "BASIC"
        "Horizon Chase Turbo"          = "BASIC"
        "Hypogea VR"                   = "BASIC"
        "I Can Gun VR"                 = "BASIC"
        "Jedi Knight: Jedi Academy VR" = "BASIC"
        "Jedi Knight: Jedi Outcast VR" = "BASIC"
        "Life is Strange: BtS"         = "BASIC"
        "Mirage Feathers VR"           = "BASIC"
        "Morrowind VR"                 = "BASIC"
        "Neon White VR"                = "BASIC"
        "Paperklay VR"                 = "BASIC"
        "PEAK VR"                      = "BASIC"
        "Penumbra: Overture VR"        = "BASIC"
        "Perfect Dark VR"              = "BASIC"
        "Portal 2 VR"                  = "BASIC"
        "Quake 2 VR"                   = "BASIC"
        "Quake 3 VR"                   = "BASIC"
        "Quake VR"                     = "BASIC"
        "Receiver VR"                  = "BASIC"
        "Rogue Flight VR"              = "BASIC"
        "Sayonara Wild Hearts"         = "BASIC"
        "Saints Row: The Third VR"     = "SOLID"
        "Selaco VR"                   = "SOLID"
        "Shipbreaker VR"              = "SOLID"
        "Silent Hill 3 VR"            = "BASIC"
        "SiN Episodes: Emergence"     = "BASIC"
        "Slime Rancher VR"             = "BASIC"
        "Slyders VR"                   = "BASIC"
        "Moto Rush Reborn VR"          = "BASIC"
        "Muck VR"                      = "BASIC"
        "The Witness"                  = "BASIC"
        "Stanley Parable VR"           = "BASIC"
        "StreetDog BMX VR"             = "BASIC"
        "Star Wars Episode I Racer"    = "BASIC"
        "Strife VR"                    = "BASIC"
        "Sunrise GP VR"                = "BASIC"
        "Tomb Raider 1 VR"             = "BASIC"
        # Tribes 2 uses a lightweight 2001 renderer. The early OpenVR layer
        # adds stereo and tracked input, but no modern high-end rendering
        # workload; BASIC keeps sensible VR headroom without the SOLID
        # fallback that previously applied only because no entry existed.
        "Tribes 2 VR"                  = "BASIC"
        # The 2008 D3D9 base game and native-stereo shim are light by current
        # standards. BASIC still preserves sensible headroom for headset
        # resolution without overstating the renderer as a SOLID-class load.
        "Mirror's Edge VR"             = "BASIC"
        "Yooka-Laylee VR"              = "BASIC"
        # RazeXR runs classic Build-engine data with lightweight voxel
        # weapon models. Stereo adds little load to these 1990s scenes.
        "Blood VR"                     = "BASIC"
        "Duke Nukem 3D VR"             = "BASIC"
        "NAM VR"                       = "BASIC"
        "PowerSlave / Exhumed VR"      = "BASIC"
        "Redneck Rampage VR"           = "BASIC"
        "Shadow Warrior VR"            = "BASIC"
        "World War II GI VR"           = "BASIC"

        # ---- SOLID ----
        "Dark Souls Remastered" = "SOLID"
        "Portal 2: Community Edition VR" = "SOLID"
        "Freespace 2 VR" = "SOLID"
        "Dark Souls II VR" = "SOLID"
        "Descent VR" = "BASIC"
        "Descent 2 VR" = "BASIC"
        "Star Wars: X-Wing VR"         = "SOLID"
        "7 Days to Die VR"             = "SOLID"
        "Alien: Isolation VR"          = "SOLID"
        "Another Crab's Treasure"      = "SOLID"
        "Black Mesa Source VR"         = "SOLID"
        "Borderlands GOTY Enhanced"    = "SOLID"
        "Circuit Superstars VR"        = "SOLID"
        "Content Warning VR"           = "SOLID"
        "Cruelty Squad VR"             = "SOLID"
        "Descenders VR"                = "SOLID"
        "Dino Trauma VR"               = "SOLID"
        "Driftwood VR"                 = "SOLID"
        "Far Cry VR"                   = "SOLID"
        "Far Cry 2 VR"                 = "SOLID"
        "Half-Life 2 VR"               = "SOLID"
        "HL2 VR Ep. One"               = "SOLID"
        "HL2 VR Ep. Two"               = "SOLID"
        "Hollow Knight Silksong"       = "SOLID"
        "Left 4 Dead 2 VR"             = "SOLID"
        "Lunacid VR"                   = "SOLID"
        "Legend of Zelda: Ocarina of Time VR" = "BASIC"
        "Lethal Company VR"            = "SOLID"
        "Scrap Mechanic VR"            = "STRONG"
        "Mage Arena VR"                = "SOLID"
        "How to Fish XR"               = "SOLID"
        "Max Payne 2 VR"               = "BASIC"
        "Mega Man Star Force Legacy VR"= "SOLID"
        "Big Walk VR"                  = "SOLID"
        "Moros Protocol VR"            = "SOLID"
        "Outer Wilds VR"               = "SOLID"
        "Outward DE VR"                = "SOLID"
        "Raft VR"                      = "SOLID"
        "Ratchet & Clank VR"           = "SOLID"
        "Receiver 2 VR"                = "SOLID"
        "R.E.P.O. VR"                  = "SOLID"
        "Risk of Rain 2"               = "SOLID"
        "Road Redemption VR"           = "SOLID"
        "Skate Story VR"               = "SOLID"
        "Sonic P-06 VR"                = "SOLID"
        # 2018 HD ports of Dreamcast titles - even with stereo doubling
        # the load, far below what this tier delivers. The 30 FPS cap is
        # a game limit, not a hardware question; it is compensated with
        # frame interpolation, not with a bigger card.
        # A 2002 engine, but large open maps with many players, vehicles
        # and aircraft - and stereo doubles that. Clearly more than the
        # plain Dreamcast ports a line below.
        # The mod author states plainly that Infinite is HEAVIER in VR
        # than the two remasters - UE3 from 2013, doubled by stereo, and
        # he recommends lowering the resolution first. The remasters sit
        # at SOLID; Infinite belongs one tier above.
        # Outlast is Unreal Engine 3 from 2013 - undemanding. Stereo
        # doubles the load, but it stays a light game: BASIC.
        # A 2003 game running through DXVK on Vulkan - undemanding, in
        # VR as well.
        "C&C Generals: Zero Hour" = "BASIC"
        # A 2006 GameCube title, but the reimplementation renders in
        # stereo through D3D12/WebGPU; the author explicitly recommends
        # Virtual Desktop "for performance". Hence SOLID, not BASIC.
        "Legend of Zelda: Twilight Princess" = "SOLID"
        "Outlast VR"            = "BASIC"
        "Outlast 2 VR"          = "SOLID"
        # A large open world, rendered twice in stereo. The author offers
        # DLSS to buy frames back - that says enough.
        # A 2018 Unity CRPG, mostly top-down - undemanding. The author
        # names only its own city hub as a dip: BASIC.
        # A 2008 shooter, but rendered twice in stereo. The author
        # offers his own resolution tiers up to "Performance" - which
        # argues for SOLID, not BASIC.
        "Call of Duty: World at War VR" = "SOLID"
        "Pathfinder: Kingmaker" = "BASIC"
        "theHunter: Call of the Wild VR" = "STRONG"
        "BioShock Infinite VR"  = "STRONG"
        "Battlefield 1942 VR"   = "SOLID"
        "Shenmue I & II"        = "BASIC"
        "Sonic Robo Blast 2 VR" = "BASIC"
        "GoldenEye 007 VR"      = "BASIC"
        # A current open-world truck simulation rendered for two eyes.
        # The early mod offers AER/DIBR trade-offs and was demonstrated on
        # RTX 4080-class hardware, so STRONG is the honest starting tier.
        "SnowRunner VR"               = "STRONG"
        "Ring Racers VR"        = "BASIC"
        "Little Witch Nobeta VR" = "BASIC"
        "Star Racer VR"                = "SOLID"
        "Star Trucker VR"              = "SOLID"
        "Techtonica VR"                = "SOLID"
        "Tinykin VR"                   = "SOLID"
        "Tormented Souls VR"           = "SOLID"
        "Total Chaos VR"               = "SOLID"
        "Trombone Champ VR"            = "BASIC"
        "ULTRAKILL VR"                 = "SOLID"
        "World of Warcraft VR"         = "SOLID"
        "Wolfenstein 3D VR"            = "BASIC"
        "Vivecraft"                    = "SOLID"

        # ---- STRONG ----
        "Metroid Prime VR"             = "BASIC"
        "Nuclear Option VR" = "STRONG"
        "The Dark Mod VR" = "STRONG"
        "Warhammer 40K: Rogue Trader VR" = "STRONG"
        "Watch Dogs VR" = "STRONG"
        "Far Cry Primal VR" = "STRONG"
        "Dark Souls III VR" = "STRONG"
        "Anomaly VR"                   = "STRONG"
        "Assassin's Creed Mirage VR" = "HIGH"
        "Assassin's Creed Odyssey VR" = "HIGH"
        "Assassin's Creed Valhalla VR" = "HIGH"
        "Anomaly GAMMA"                = "HIGH"
        "Bomb Rush Cyberfunk"          = "STRONG"
        "Breath of the Wild VR"        = "HIGH"
        "Crysis VR"                    = "STRONG"
        "Deep Rock Galactic VR"        = "STRONG"
        "Devil May Cry 5 VR"           = "STRONG"
        # Two mods on one tile. The motion mod renders BOTH eyes when AER
        # is on and does full hand IK, so the tile carries the heavier of
        # the two. HIGH (R.E.A.L. alone was STRONG).
        "Elden Ring VR (Motion Controls)" = "HIGH"
        "Far Cry 4 VR"                = "STRONG"
        "Far Cry 5 VR"                = "STRONG"
        "Far Cry New Dawn VR"         = "STRONG"
        "F.E.A.R. VR"                   = "BASIC"
        "Final Fantasy XIV VR"         = "STRONG"
        "Grounded VR"                 = "STRONG"
        "Horizon Zero Dawn VR"        = "STRONG"
        "House of the Dead Remake VR"  = "STRONG"
        "House of the Dead 2 Remake VR" = "STRONG"
        "Kerbal Space Program"         = "STRONG"
        "Monster Hunter Stories 3 VR"  = "STRONG"
        "Onimusha 2 VR"                = "STRONG"
        "Painkiller Black Edition"     = "SOLID"
        "Painkiller: Overdose VR"      = "SOLID"
        "Panzer Dragoon Remake"        = "STRONG"
        "Paranoia Place VR"            = "STRONG"
        "Resident Evil 2R VR"             = "STRONG"
        "Resident Evil 3R VR"             = "STRONG"
        "Resident Evil 7 VR"              = "STRONG"
        "RE Village VR"                   = "STRONG"
        "Spiderman Miles Morales VR"  = "STRONG"
        "Spiderman Remastered"     = "STRONG"
        "Street Fighter 6 VR"          = "STRONG"
        "Subnautica VR"                = "STRONG"
        "Subnautica: Below Zero"       = "STRONG"
        "Unmourned VR"                 = "STRONG"
        "Uncharted: Legacy of Thieves VR" = "STRONG"
        "Valheim VR"                   = "STRONG"
        "Watch Dogs 2 VR"             = "STRONG"
        "Witcher 3 VR"                = "STRONG"
        # Native same-frame stereo replays MGSV's large 2015 open world for
        # both eyes. The publisher's current 1440p Quest test targets about
        # 86 fresh frames, so STRONG is the honest baseline.
        "Metal Gear Solid V: The Phantom Pain VR" = "STRONG"

        # ---- HIGH ----
        "Stray VR" = "HIGH"
        "Grand Theft Auto V VR" = "HIGH"
        "Forza Horizon 6 VR" = "HIGH"
        "Forza Horizon 5 VR" = "HIGH"
        "Idols of Ash VR"    = "BASIC"
        "Ready Or Not VR" = "HIGH"
        "Cyberpunk 2077"              = "HIGH"
        "Skyrim VR" = "HIGH"
        "Doom Eternal VR" = "HIGH"
        "DOOM Eternal VR - Motion" = "HIGH"
        "Atomic Heart VR"             = "HIGH"
        "Days Gone VR"                = "HIGH"
        "Death Stranding VR"          = "HIGH"
        "Far Cry 6 VR"                = "HIGH"
        "FF VII Remake VR"            = "HIGH"
        "Ghost of Tsushima VR"        = "HIGH"
        "Ghostwire: Tokyo VR"         = "HIGH"
        "High on Life VR"             = "HIGH"
        "Horizon Zero Dawn Remastered VR" = "HIGH"
        "GTFO VR"                      = "HIGH"
        "Kunitsu-Gami: Path of the Goddess VR" = "HIGH"
        "Metal: Hellsinger VR"         = "HIGH"
        "Monster Hunter Rise VR"       = "HIGH"
        "Pragmata VR"                  = "HIGH"
        "RE Requiem VR"                   = "HIGH"
        "Resident Evil 4R VR"             = "HIGH"
        "Road to Vostok VR"            = "HIGH"
        "Spiderman 2 VR"              = "HIGH"
        "TLOU Part I VR"              = "HIGH"
        "TLOU Part II VR"             = "HIGH"
        "Watch Dogs Legion VR"        = "HIGH"

        # ---- EXTREME ----
        "Hogwarts Legacy VR" = "EXTREME"
        "Avatar: Frontiers of Pandora VR" = "EXTREME"
        "Dragon's Dogma 2 VR"          = "EXTREME"
        "Escape from Tarkov VR"        = "EXTREME"
        "FF VII Rebirth VR"           = "EXTREME"
        "Horizon Forbidden West VR"   = "EXTREME"
        "Indiana Jones: Great Circle VR" = "EXTREME"
        "Kingdom Come: Deliverance VR"    = "HIGH"
        "Kingdom Come: Deliverance II VR" = "EXTREME"
    "Oblivion (2006)"                 = "BASIC"
        "Thief (2014) VR"                 = "STRONG"
        "Monster Hunter Wilds"         = "EXTREME"
        "Star Wars Outlaws VR"        = "EXTREME"
        "Starfield VR"                 = "EXTREME"
    }

    $tier = $tierMap[$title]
    if ($tier) {
        # Backwards-compat: tolerate stray "-P" suffixes from older
        # versions of the map. We no longer expose ranges; everything
        # collapses to a single tier.
        if ($tier.EndsWith("-P")) {
            $tier = $tier.Substring(0, $tier.Length - 2)
        }
        $idx = Get-PowerTierIndex -Key $tier
        return @{ StartIdx=$idx; EndIdx=$idx; IsRange=$false }
    }

    # ---- Fallback for titles not in the map ----
    # REFramework family - modern RE Engine titles tend to be heavy
    # in VR. Default to STRONG.
    if ($mod -match 'REFramework|REF-nightly|REF auto-update') {
        return @{ StartIdx=3; EndIdx=3; IsRange=$false }
    }
    # Luke Ross fallback - LR titles are AAA games, default to STRONG.
    if ($title -match '^LR:' -or $mod -match 'R\.E\.A\.L\.') {
        return @{ StartIdx=3; EndIdx=3; IsRange=$false }
    }
    # UEVR Deluxe is a generic injector - depends entirely on the
    # host game. Range Strong->Extreme reflects the breadth: simple
    # UE4 titles run on Strong; demanding UE5 titles can humble even
    # an RTX 5090 down to 50fps. UEVR is the only legitimate range
    # case in the hub.
    if ($title -eq 'UEVR Deluxe') {
        return @{ StartIdx=3; EndIdx=5; IsRange=$true }
    }
    # Dolphin VR + ReduX is a GameCube/Wii VR emulator. Range
    # Solid->Strong since GameCube titles are light but stereo
    # rendering + Wii resolution scaling can push it higher.
    if ($title -eq 'Dolphin VR + ReduX') {
        return @{ StartIdx=2; EndIdx=3; IsRange=$true }
    }
    # UUVR / Rai Pal is a universal Unity VR injector - like UEVR,
    # the cost depends entirely on the host game. Range Solid->Strong:
    # light indie Unity titles run on Solid, heavier ones plus the VR
    # stereo overhead push toward Strong.
    if ($title -eq 'UUVR / Rai Pal') {
        return @{ StartIdx=2; EndIdx=3; IsRange=$true }
    }
    # Default: SOLID (middle-ground for anything else)
    return @{ StartIdx=2; EndIdx=2; IsRange=$false }
}

# Build a vertical LinearGradientBrush card background:
# - top: tint color at $TopAlpha (0..1) over the base
# - middle (60%): tint color at $MidAlpha
# - bottom: pure base color
# This is what gives each card its accent wash.
function global:New-CardTintBrush {
    param(
        [string]$BaseHex   = "#16161a",
        [string]$TintHex   = "#ffffff",
        [double]$TopAlpha  = 0.10,
        [double]$MidAlpha  = 0.02
    )
    $base = ConvertTo-MediaColor $BaseHex
    $tint = ConvertTo-MediaColor $TintHex

    if ($global:hubStyle -eq 'classic') {
        # Classic style: the original top->base vertical gradient.
        # Manually blend tint over base at given alpha so we end up with
        # a fully opaque gradient (no surprises with WPF compositing).
        $blend = {
            param($a)
            [byte]([Math]::Round($tint.R * $a + $base.R * (1 - $a)))
            [byte]([Math]::Round($tint.G * $a + $base.G * (1 - $a)))
            [byte]([Math]::Round($tint.B * $a + $base.B * (1 - $a)))
        }
        $top = & $blend $TopAlpha
        $mid = & $blend $MidAlpha
        $brush = New-Object System.Windows.Media.LinearGradientBrush
        $brush.StartPoint = New-Object System.Windows.Point 0, 0
        $brush.EndPoint   = New-Object System.Windows.Point 0, 1
        $brush.GradientStops.Add((New-Object System.Windows.Media.GradientStop ([System.Windows.Media.Color]::FromRgb($top[0],$top[1],$top[2])), 0.0))   | Out-Null
        $brush.GradientStops.Add((New-Object System.Windows.Media.GradientStop ([System.Windows.Media.Color]::FromRgb($mid[0],$mid[1],$mid[2])), 0.6))   | Out-Null
        $brush.GradientStops.Add((New-Object System.Windows.Media.GradientStop $base, 1.0))                                                               | Out-Null
        return $brush
    }

    # Frosted style: calm FLAT fill (no gradient). The vertical top->base
    # gradient made the grid look busy, so we blend the tint over the base
    # ONCE at the average of the old top/mid alphas - each state keeps about
    # its previous colour weight, just as a calm solid fill.
    $a = ($TopAlpha + $MidAlpha) / 2.0
    # Deep low-luminance accents (reds) almost vanish at the faint default
    # tint over the near-black base. Lift only that faint default tint for
    # such accents so red tiles stay visible; the stronger state tints
    # (amber/green/blue, avg >= 0.09) are already clear and left untouched.
    $lum = ($tint.R * 0.299 + $tint.G * 0.587 + $tint.B * 0.114) / 255.0
    if ($a -lt 0.09 -and $lum -lt 0.45) {
        $a = $a + (0.45 - $lum) * 0.30
    }
    $r = [byte]([Math]::Round($tint.R * $a + $base.R * (1 - $a)))
    $g = [byte]([Math]::Round($tint.G * $a + $base.G * (1 - $a)))
    $b = [byte]([Math]::Round($tint.B * $a + $base.B * (1 - $a)))
    $col = [System.Windows.Media.Color]::FromRgb($r, $g, $b)
    $brush = New-Object System.Windows.Media.SolidColorBrush $col
    return $brush
}

# Mod families -> short label for the family pill.
# 1) Explicit override: a Pill="..." field on the game hash wins
#    (used for short codes like "7D2DVR", "DRGVR"). The pill text
#    is also auto-added to Tags so search picks it up.
# 2) Otherwise: infer from the Mod string (R.E.A.L. VR -> Luke Ross, etc.)
# 3) Fallback: first word of the Mod string, or "Mod".
function global:Get-ModFamily {
    param($Game, $IsExternal)
    if ($Game.Pill) { return $Game.Pill }
    if ($IsExternal) { return "External" }
    if (-not $Game.Mod) { return "Mod" }
    if ($Game.Title -eq "UUVR / Rai Pal")     { return "Unity" }
    if ($Game.Mod -match "R\.E\.A\.L\.")       { return "Luke Ross" }
    if ($Game.Mod -match "REFramework|^REF( |-)|REF-nightly") { return "REFramework" }
    if ($Game.Mod -match "UEVR")             { return "UEVR" }
    if ($Game.Mod -match "BepInEx")          { return "BepInEx" }
    # Otherwise: take first word of the mod string
    $first = ($Game.Mod -split "\s+")[0]
    if ($first.Length -gt 0) { return $first }
    return "Mod"
}

# Find similar games for the detail page. Scoring mix:
#   +10  same Author (e.g. all praydog games)
#    +5  same mod family (Luke Ross, REFramework, ...)
#    +2  per shared tag
#    +1  same Controls type (MC / GP)
# Top 3 returned, excluding the source game itself.
function global:Get-SimilarGames {
    param($Game, [int]$Count = 3)
    $allGames = @()
    $allGames += $ownGames
    $allGames += $ownGamesGP
    $allGames += $externalGames

    $sourceFam   = Get-ModFamily -Game $Game -IsExternal $false
    $sourceTags  = @()
    if ($Game.Tags) { $sourceTags = $Game.Tags }

    # Genre vocabulary - tags that describe what KIND of game it
    # is, not which specific game. Matches on these score high
    # because two games sharing "horror" or "roguelite" really
    # are similar; matching on a specific game-name variant
    # ("ror2", "gunfire") just means same game.
    $genreVocab = @(
        "roguelite", "roguelike", "rogue-lite", "rogue-like",
        "fps", "shooter", "first person shooter",
        "horror", "survival horror", "psychological horror",
        "coop", "co-op", "multiplayer",
        "survival", "open world",
        "exploration", "adventure", "walking sim", "narrative",
        "puzzle", "mystery", "metroidvania",
        "stealth", "platformer", "rpg", "souls-like",
        "comedy", "story", "atmospheric",
        "bullet hell", "twin stick",
        "underwater", "space", "fantasy", "sci-fi", "cyberpunk",
        "fast paced", "action", "racing",
        "indie"
    )

    $scored = @()
    foreach ($g in $allGames) {
        if ($g.UntestedInstaller -or $g.InstallerParentId) { continue }
        if ($g.Title -eq $Game.Title) { continue }
        $score = 0

        # Same author = +6 (was +10 - too dominant)
        if ($g.Author -and $Game.Author -and $g.Author -eq $Game.Author) {
            $score += 6
        }

        # Same mod family = +2 (was +5). Useful as tiebreaker but
        # not enough alone - all Source Engine mods aren't similar
        # just because they share the engine.
        $candFam = Get-ModFamily -Game $g -IsExternal $false
        if ($candFam -eq $sourceFam) { $score += 2 }

        # Tag overlap - genre tags weighted higher than other tags.
        if ($g.Tags) {
            foreach ($t in $g.Tags) {
                if ($sourceTags -contains $t) {
                    $tLower = $t.ToString().ToLower()
                    if ($genreVocab -contains $tLower) {
                        $score += 8   # genre match - strong signal
                    } else {
                        $score += 1   # game-name variant or specific tag
                    }
                }
            }
        }

        # Same control scheme = +1 (weak filter, just preference)
        if ($g.Controls -and $Game.Controls -and $g.Controls -eq $Game.Controls) {
            $score += 1
        }

        # Tool-affinity bonus: both entries are universal VR tools
        # (external, no specific SteamId - meaning they mod many
        # games rather than one). UEVR <-> Dolphin VR is the case
        # that triggers this today. +12 puts the tool peer above
        # generic-tag-match noise (~8) but below strong genre
        # overlap (~24+), so themed similar-games still win when
        # they exist.
        $sourceIsTool = ($Game.Type -eq "external") -and (-not $Game.SteamId)
        $candIsTool   = ($g.Type    -eq "external") -and (-not $g.SteamId)
        if ($sourceIsTool -and $candIsTool) {
            $score += 12
        }

        if ($score -gt 0) {
            $scored += [PSCustomObject]@{ Game = $g; Score = $score }
        }
    }

    $top = $scored | Sort-Object -Property Score -Descending | Select-Object -First $Count
    return ($top | ForEach-Object { $_.Game })
}

# ----------------------------------------------------------------
# Soft hover for pills whose active state already uses a colored
# border (the filter row's All/MC/GP/Installed and the S/M/L
# switcher). For those, the Add-GlowHover helper would paint the
# same accent border on hover that we use for the active state,
# making it impossible to tell active from "merely hovered". This
# helper only brightens the background a touch - just enough for
# the user to feel "yes I am pointing at something interactive"
# without competing with the active-state visual.
#
# Implementation note: we stash + restore Background and Foreground
# on Resources of the Border and its inner TextBlocks, mirroring
# the same restore strategy as Add-GlowHover. Border thickness is
# never touched (layout-stable). The brightened bg is a 7% white
# tint, vs the resting 3% - subtle but noticeable on the dark hub.
# ----------------------------------------------------------------
function global:Add-SoftHover {
    param(
        [System.Windows.Controls.Border]$Border,
        # Optional override: hex of a brighter background to use on
        # hover. Default is a 7% white tint (~2x brighter than the
        # 3% glass base) which works against the dark hub bg.
        [string]$HoverBgHex = "#12ffffff"
    )
    if (-not $Border) { return }

    # Collect all TextBlocks under the border. Same walker shape as
    # Add-GlowHover for consistency.
    $collectTbs = {
        param($root)
        $tbs = New-Object System.Collections.ArrayList
        $stack = New-Object System.Collections.Stack
        $stack.Push($root)
        while ($stack.Count -gt 0) {
            $node = $stack.Pop()
            if ($node -is [System.Windows.Controls.TextBlock]) {
                [void]$tbs.Add($node)
            }
            if ($node -is [System.Windows.Controls.Panel]) {
                foreach ($ch in $node.Children) { $stack.Push($ch) }
            } elseif ($node -is [System.Windows.Controls.Border]) {
                if ($node.Child) { $stack.Push($node.Child) }
            }
        }
        return $tbs
    }

    $Border.Add_MouseEnter({
        if (-not $this.IsEnabled) { return }
        # Stash + brighten the background
        if ($this.Resources.Contains("shBg")) { $this.Resources.Remove("shBg") | Out-Null }
        $this.Resources.Add("shBg", $this.Background)
        $hex = $this.Resources.Item("shHoverHex")
        if (-not $hex) { $hex = "#12ffffff" }
        $this.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString($hex)
        # Brighten text by one notch - only for text that wasn't
        # already pure white (i.e. inactive pills). The active pill
        # is white already, so we leave it alone.
        $collected = & $this.Resources.Item("shCollect") $this
        foreach ($tb in $collected) {
            $cur = $tb.Foreground
            $isWhite = $false
            if ($cur -is [System.Windows.Media.SolidColorBrush]) {
                $c = $cur.Color
                if ($c.R -eq 255 -and $c.G -eq 255 -and $c.B -eq 255) { $isWhite = $true }
            }
            if (-not $isWhite) {
                if (-not $tb.Resources.Contains("shFg")) {
                    $tb.Resources.Add("shFg", $tb.Foreground)
                }
                $tb.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#dddddd")
            }
        }
    })

    $Border.Add_MouseLeave({
        if ($this.Resources.Contains("shBg")) {
            $orig = $this.Resources.Item("shBg")
            if ($orig) { $this.Background = $orig }
            $this.Resources.Remove("shBg") | Out-Null
        }
        $collected = & $this.Resources.Item("shCollect") $this
        foreach ($tb in $collected) {
            if ($tb.Resources.Contains("shFg")) {
                $orig = $tb.Resources.Item("shFg")
                if ($orig) { $tb.Foreground = $orig }
                $tb.Resources.Remove("shFg") | Out-Null
            }
        }
    })

    if ($Border.Resources.Contains("shCollect"))  { $Border.Resources.Remove("shCollect")  | Out-Null }
    if ($Border.Resources.Contains("shHoverHex")) { $Border.Resources.Remove("shHoverHex") | Out-Null }
    $Border.Resources.Add("shCollect",  $collectTbs)
    $Border.Resources.Add("shHoverHex", $HoverBgHex)
}

# ----------------------------------------------------------------
# Give a Border-based button a subtle "physical edge" highlight by
# replacing its solid border with a vertical-gradient BorderBrush:
# brighter at the top, fading to the original border color at the
# bottom. Reads as the catch-light on a slightly raised key, with
# no overlay layer competing with the icon/text content.
#
# Why not a Child overlay: earlier attempts wrapped the content
# in a Grid with a highlight Border on top. That gets pushed inside
# the host's Padding, landing the highlight stripe on top of the
# text instead of on the button's edge. Using BorderBrush keeps the
# highlight where borders actually live: between Margin and Padding.
#
# Why not a gradient Background: Add-SweepHover requires a Solid
# ColorBrush as Background to animate the sweep. Mutating Background
# to a gradient breaks the sweep. BorderBrush is untouched by Sweep
# Hover so the two effects coexist.
#
# IMPORTANT: this needs the host to already have a BorderBrush set
# (so we can read its color as the "fade-to" stop) and a non-zero
# BorderThickness (so the brush is actually visible). For buttons
# with BorderThickness=0 (the solid blue Update / Get on Steam) we
# bump thickness up to 1 because the highlight wouldn't otherwise
# render. The original solid color is preserved as the bottom stop.
# ----------------------------------------------------------------
function global:Add-ButtonGloss {
    param(
        [System.Windows.Controls.Border]$Border,
        # How much white to mix into the original border color at
        # the top stop. 0.45 reads as a clear catch-light on solid
        # buttons; 0.25 is muted, fitting the slate variants where
        # we don't want any extra visual weight.
        [double]$Intensity = 0.35
    )
    if (-not $Border) { return }

    # Read the existing border color so we have something to fade
    # back to. If there's no border brush set (BorderThickness=0
    # case), fall back to the button's own background tint so the
    # highlight blends naturally into the lower half.
    $baseBrush = $Border.BorderBrush
    if (-not ($baseBrush -is [System.Windows.Media.SolidColorBrush])) {
        $bg = $Border.Background
        if ($bg -is [System.Windows.Media.SolidColorBrush]) {
            $baseBrush = New-Object System.Windows.Media.SolidColorBrush $bg.Color
        } else {
            # Last-resort default: a neutral dark.
            $baseBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#2a2a35")
        }
    }
    $baseColor = $baseBrush.Color

    # Top stop: mix the base color with white by $Intensity. This
    # keeps the hue consistent with the button's color family - a
    # green button gets a green-tinted highlight, blue stays blue,
    # slate stays slate. Pure white at the top edge would look
    # disconnected on warmer buttons.
    $topColor = [System.Windows.Media.Color]::FromRgb(
        [byte]([Math]::Min(255, [int]([Math]::Round($baseColor.R + (255 - $baseColor.R) * $Intensity)))),
        [byte]([Math]::Min(255, [int]([Math]::Round($baseColor.G + (255 - $baseColor.G) * $Intensity)))),
        [byte]([Math]::Min(255, [int]([Math]::Round($baseColor.B + (255 - $baseColor.B) * $Intensity))))
    )

    # Vertical gradient: bright top, original base at 50% downward
    # so the highlight stays a thin band at the top edge rather
    # than washing the whole border.
    $grad = New-Object System.Windows.Media.LinearGradientBrush
    $grad.StartPoint = New-Object System.Windows.Point 0, 0
    $grad.EndPoint   = New-Object System.Windows.Point 0, 1
    $sTop = New-Object System.Windows.Media.GradientStop
    $sTop.Color = $topColor
    $sTop.Offset = 0.0
    $sMid = New-Object System.Windows.Media.GradientStop
    $sMid.Color = $baseColor
    $sMid.Offset = 0.5
    $sBot = New-Object System.Windows.Media.GradientStop
    $sBot.Color = $baseColor
    $sBot.Offset = 1.0
    [void]$grad.GradientStops.Add($sTop)
    [void]$grad.GradientStops.Add($sMid)
    [void]$grad.GradientStops.Add($sBot)

    # If the host had BorderThickness=0 (solid colored buttons like
    # Update Mod and Get on Steam) we'd render nothing at all -
    # set thickness to 1 so the gradient border can show. Width on
    # all sides for visual symmetry.
    $bt = $Border.BorderThickness
    if ($bt.Top -eq 0 -and $bt.Bottom -eq 0 -and $bt.Left -eq 0 -and $bt.Right -eq 0) {
        $Border.BorderThickness = [System.Windows.Thickness]::new(1)
    }
    $Border.BorderBrush = $grad
}

# ----------------------------------------------------------------
# Build a small monochrome icon (WPF Path) for use inside Detail-
# view action buttons. Each icon is hand-tuned to fit a 14x14
# box; ViewBox keeps the geometry crisp at any final size. The
# stroke approach (Fill=None + Stroke) reads better than fills
# at this tiny scale - hair-thin strokes stay legible.
#
# Available kinds:
#   "download"  - arrow pointing down with a base line (Install Mod)
#   "external"  - small square + outgoing arrow (Mod Page)
#   "steam"     - circle with smaller inner circle (Open in Steam)
#   "update"    - two arrows up/down (Update Mod)
#   "check"     - check mark (VR Ready, Get on Steam)
#   "play"      - right-pointing triangle (Start in VR)
# ----------------------------------------------------------------
function global:New-ActionIcon {
    param(
        [ValidateSet("download","external","steam","update","check","play")]
        [string]$Kind,
        [string]$ColorHex = "#FFFFFF",
        [double]$Size = 14,
        [double]$StrokeThickness = 1.8
    )
    $vb = New-Object System.Windows.Controls.Viewbox
    $vb.Width  = $Size
    $vb.Height = $Size
    $vb.Stretch = [System.Windows.Media.Stretch]::Uniform
    $vb.VerticalAlignment = [System.Windows.VerticalAlignment]::Center

    $canvas = New-Object System.Windows.Controls.Canvas
    $canvas.Width  = 14
    $canvas.Height = 14

    $brush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($ColorHex)

    $geo = switch ($Kind) {
        "download" { "M 7,1 L 7,10 M 3,7 L 7,11 L 11,7 M 1,13 L 13,13" }
        "external" { "M 9,3 L 13,3 L 13,7 M 13,3 L 7,9 M 11,9 L 11,12 L 2,12 L 2,4 L 5,4" }
        "steam"    { "M 7,1 A 6,6 0 1 0 7,13 A 6,6 0 1 0 7,1 M 7,5 A 2,2 0 1 0 7,9 A 2,2 0 1 0 7,5" }
        "update"   { "M 2,4 L 4,2 L 6,4 M 4,2 L 4,12 M 12,10 L 10,12 L 8,10 M 10,12 L 10,2" }
        "check"    { "M 2.5,7 L 6,10.5 L 11.5,3.5" }
        "play"     { "M 4,2 L 4,12 L 12,7 Z" }
        default    { "" }
    }
    $path = New-Object System.Windows.Shapes.Path
    $path.Stroke = $brush
    $path.StrokeThickness = $StrokeThickness
    $path.StrokeStartLineCap = [System.Windows.Media.PenLineCap]::Round
    $path.StrokeEndLineCap   = [System.Windows.Media.PenLineCap]::Round
    $path.StrokeLineJoin     = [System.Windows.Media.PenLineJoin]::Round
    if ($Kind -eq "play") {
        # Play icon is filled, not stroked - reads as a solid arrow.
        $path.Fill = $brush
        $path.Stroke = $null
    }
    $path.Data = [System.Windows.Media.Geometry]::Parse($geo)
    [void]$canvas.Children.Add($path)
    $vb.Child = $canvas
    return $vb
}

# -------------------------------------------------------
# Helper: create a game card
# -------------------------------------------------------

# ---------------------------------------------------------------
# Hub-settings persistence. The durable state module is loaded before
# Helpers.ps1, so settings share the same checksummed LocalAppData document
# and its one-way portable backup as game paths/versions.
# ---------------------------------------------------------------
if (-not $global:HubSettingsFile) {
    $global:HubSettingsFile = Get-HubStateFilePath
}
if (-not (Get-Command Get-HubSetting -ErrorAction SilentlyContinue)) {
    function Get-HubSetting {
        param([string]$Key, $Default = $null)
        return (Read-PersistentHubSetting -Key $Key -Default $Default)
    }
    function Set-HubSetting {
        param([string]$Key, $Value)
        Write-PersistentHubSetting -Key $Key -Value $Value
    }
}

# ---------------------------------------------------------------
# The Hub's own desktop shortcut.
#
# By community request the Hub (re)writes <Desktop>\VR Mods Hub.lnk
# on every launch: that is idempotent, repairs a broken shortcut and
# picks up icon changes. Some users don't want one at all, so the
# behaviour is opt-OUT via "Desktop Shortcut" in the 3-dots menu.
#
# The flag lives in the durable LocalAppData state and therefore survives a
# replaced, moved or deleted Hub folder. Core\UserData carries its recovery copy.
#
#   Get-HubShortcutFlag        -> $true when a shortcut is wanted (default)
#   Set-HubDesktopShortcut     -Enabled $true  -> (re)write the .lnk
#                              -Enabled $false -> delete it if present
# ---------------------------------------------------------------
function global:Get-HubShortcutPath {
    # GetFolderPath can come back empty on redirected / broken profiles.
    # Fall back to the profile's Desktop, and return $null rather than
    # letting Join-Path throw inside a caller that has no try/catch.
    $desk = ""
    try { $desk = [string][Environment]::GetFolderPath("Desktop") } catch { $desk = "" }
    if (-not $desk -and $env:USERPROFILE) { $desk = Join-Path $env:USERPROFILE "Desktop" }
    if (-not $desk) { return $null }
    return (Join-Path $desk "VR Mods Hub.lnk")
}
function global:Get-HubShortcutFlag {
    $raw = Get-HubSetting -Key "desktopShortcut" -Default $null
    # No entry yet = the long-standing default: yes, write one.
    if ($null -eq $raw) { return $true }
    if ($raw -is [bool]) { return [bool]$raw }
    # Older/hand-edited files may hold a string - treat anything
    # falsy-looking as off, everything else as on.
    return (-not ("$raw" -match '^(?i:false|0|off|no)$'))
}
function global:Set-HubDesktopShortcut {
    param([bool]$Enabled)
    $lnkPath = Get-HubShortcutPath
    if (-not $lnkPath) { return $false }
    if (-not $Enabled) {
        try {
            if (Test-Path -LiteralPath $lnkPath) {
                Remove-Item -LiteralPath $lnkPath -Force -ErrorAction Stop
            }
            return $true
        } catch { return $false }
    }
    try {
        # $global:scriptDir is Core\; the launcher .bat lives one level up.
        $coreDir = [string]$global:scriptDir
        $icoPath = Join-Path $coreDir "VR Mod Hub.ico"
        $batPath = Join-Path (Split-Path -Parent $coreDir) "Start PCVR Mods Hub.bat"
        $shell    = New-Object -ComObject WScript.Shell
        $shortcut = $shell.CreateShortcut($lnkPath)
        $shortcut.TargetPath       = $batPath
        $shortcut.WorkingDirectory = $coreDir
        $shortcut.Description      = "PCVR Mods Installer Hub"
        if (Test-Path $icoPath) { $shortcut.IconLocation = $icoPath }
        $shortcut.Save()
        return $true
    } catch { return $false }
}

# -------------------------------------------------------------
# Set-SafeBannerImage
#
# Central, robust image loader for every banner / hero / tile in
# the Hub. Loads the first URL in $Urls into $ImageEl, and on
# DownloadFailed walks the rest of the list, then retries the
# FIRST url one more time (most failures are transient TLS/CDN
# hiccups - the "it showed up after a Hub restart" case).
#
# If $TitleEl is given, it is shown whenever no image is loaded
# yet and hidden once one succeeds, so a banner never renders
# completely blank - at worst it shows the game title.
#
# Params:
#   -ImageEl  WPF Image element to fill (required)
#   -Urls     Ordered list of candidate URLs (first = primary)
#   -TitleEl  Optional TextBlock to use as the blank-state fallback
# -------------------------------------------------------------
function global:Get-HubFileSystemDriveRoots {
    # Fixed-letter FileSystem drive roots ("C:\", "D:\", ...). Same query
    # Expand-DrivePaths always used; split out so a caller that expands many
    # path lists (the installed-games scan) can resolve it once.
    $drives = @()
    try {
        $drives = @(Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue |
                  Where-Object { $_.Root -match '^[A-Za-z]:\\$' } |
                  ForEach-Object { $_.Root })
    } catch {}
    return $drives
}

function global:Get-HubUninstallInstallRoots {
    if (Get-Command Get-PCVRUninstallInstallRoots -ErrorAction SilentlyContinue) { return @(Get-PCVRUninstallInstallRoots) }
    return @()
}

function global:Expand-DrivePaths {
    # Drive-letter coverage. A catalog FallbackPath like "C:\Games\X" can
    # really sit on ANY fixed drive (D:, Q:, ...). Given a path list, this
    # returns the originals PLUS the same drive-less tail on every fixed
    # drive, so odd letters are covered. Tokenised entries (STEAM:, GOG:,
    # EPIC:, XBOX:, STEAM_CONTENT...) and UNC paths are passed through
    # untouched - only single-letter "X:\..." roots are expanded.
    #
    # -Drives (optional): a drive-root list the caller already resolved. The
    # installed-games scan calls this once per catalog entry; asking
    # Get-PSDrive every time cost one provider round trip per game. The scan
    # now resolves the list ONCE (Get-HubFileSystemDriveRoots) and hands it
    # in. Without -Drives the list is resolved here exactly as before, but
    # only when a path actually has a drive letter to expand.
    param([string[]]$Paths, [string[]]$Drives = $null)
    $out = [System.Collections.Generic.List[string]]::new()
    $drives = $Drives
    foreach ($rawPath in $Paths) {
        if (-not $rawPath) { continue }
        $p = [Environment]::ExpandEnvironmentVariables($rawPath)
        if (-not $out.Contains($p)) { [void]$out.Add($p) }
        if ($p -match '^[A-Za-z]:\\(.+)$') {
            $tail = $matches[1]
            if ($null -eq $drives) { $drives = @(Get-HubFileSystemDriveRoots) }
            foreach ($dr in $drives) {
                $alt = $dr + $tail
                if (-not $out.Contains($alt)) { [void]$out.Add($alt) }
            }
        }
    }
    return $out
}

function global:Set-BannerAmbientColor {
    # Sample the LEFT edge of a decoded banner image and recolor the banner's
    # background + fade gradient to that colour, so the art looks like its own
    # colour bleeds out to the left. Fully guarded: on any failure the static
    # dark gradient/background stays. $BgEl/$FadeEl are derived from the image
    # element name (OvBannerImage -> OvBannerBg / OvBannerFade) by the caller.
    param($BmpSrc, $BgEl, $FadeEl, $Attempt = 0)
    try {
        if (-not $BmpSrc -or -not $BgEl) { return }
        $w = [int]$BmpSrc.PixelWidth; $h = [int]$BmpSrc.PixelHeight
        if ($w -lt 4 -or $h -lt 4) {
            # Bitmap not decoded yet. This is the "first banner at startup has no
            # colour" case: the sample ran before the fresh download finished
            # decoding. Instead of silently bailing, retry on the dispatcher a
            # few times (~2.4s) until PixelWidth is valid, then colour it.
            if ($Attempt -lt 12) {
                $bs = $BmpSrc; $be = $BgEl; $fe = $FadeEl; $na = $Attempt + 1
                $t = New-Object System.Windows.Threading.DispatcherTimer
                $t.Interval = [TimeSpan]::FromMilliseconds(200)
                $t.Add_Tick({ $this.Stop(); Set-BannerAmbientColor $bs $be $fe $na }.GetNewClosure())
                $t.Start()
            }
            return
        }
        $stripW = $w   # WHOLE image: the left edge alone is too often dark/noisy
        $rect = New-Object System.Windows.Int32Rect 0, 0, $stripW, $h
        $crop = New-Object System.Windows.Media.Imaging.CroppedBitmap $BmpSrc, $rect
        $conv = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap
        $conv.BeginInit()
        $conv.Source = $crop
        $conv.DestinationFormat = [System.Windows.Media.PixelFormats]::Bgra32
        $conv.EndInit()
        $stride = $stripW * 4
        $buf = New-Object 'byte[]' ($stride * $h)
        $conv.CopyPixels($buf, $stride, 0)
        # Find the DOMINANT saturated colour with a coarse quantised histogram,
        # NOT a plain average. Averaging diverse art just yields a muddy grey
        # whose tiny channel imbalance the boost amplifies into a phantom hue
        # (the "everything looks green" problem). Instead each kept pixel votes
        # for its colour bucket, weighted by saturation^2, so vivid art wins
        # over flat backdrops and the tint matches a real colour in the image.
        # Skip near-black (letterbox/backdrop) and near-white (logos/text/sky).
        $bw = @{}; $bR = @{}; $bG = @{}; $bB = @{}; $bN = @{}
        for ($p = 0; ($p + 2) -lt $buf.Length; $p += 64) {   # subsample for speed
            $cb0 = $buf[$p]; $cg0 = $buf[$p + 1]; $cr0 = $buf[$p + 2]
            $sum0 = $cr0 + $cg0 + $cb0
            if ($sum0 -lt 60 -or $sum0 -gt 735) { continue }  # skip near-black AND near-white
            $mxp = [Math]::Max($cr0, [Math]::Max($cg0, $cb0))
            $mnp = [Math]::Min($cr0, [Math]::Min($cg0, $cb0))
            $satp = if ($mxp -gt 0) { ($mxp - $mnp) / $mxp } else { 0.0 }
            $brt = $mxp / 255.0
            $key = '' + [int]($cr0 / 43) + '_' + [int]($cg0 / 43) + '_' + [int]($cb0 / 43)
            $wt = ($satp * $satp * $brt) + 0.02
            if ($bw.ContainsKey($key)) {
                $bw[$key] += $wt; $bR[$key] += $cr0; $bG[$key] += $cg0; $bB[$key] += $cb0; $bN[$key]++
            } else {
                $bw[$key] = $wt; $bR[$key] = [double]$cr0; $bG[$key] = [double]$cg0; $bB[$key] = [double]$cb0; $bN[$key] = 1
            }
        }
        if ($bw.Count -lt 1) {
            # Everything was black/white - fall back to a plain average so we
            # still get *some* colour rather than bailing to flat dark.
            $rt = 0.0; $gt = 0.0; $bt = 0.0; $n = 0
            for ($p = 0; ($p + 2) -lt $buf.Length; $p += 64) {
                $bt += $buf[$p]; $gt += $buf[$p + 1]; $rt += $buf[$p + 2]; $n++
            }
            if ($n -lt 1) { return }
            $ar = $rt / $n; $ag = $gt / $n; $ab = $bt / $n
        } else {
            # Highest-weight (most saturated * most common) bucket wins.
            $bestK = $null; $bestW = -1.0
            foreach ($k in $bw.Keys) { if ($bw[$k] -gt $bestW) { $bestW = $bw[$k]; $bestK = $k } }
            $ar = $bR[$bestK] / $bN[$bestK]
            $ag = $bG[$bestK] / $bN[$bestK]
            $ab = $bB[$bestK] / $bN[$bestK]   # representative dominant art colour
        }
        # (No saturation gate: a grey/metallic left edge is common, and gating
        # it out left ~half the games with no tint at all. We'd rather show the
        # subtle (possibly greyish) tint than nothing - the BgEl tint below is
        # dark enough that a desaturated colour just reads as a neutral ground.)
        # BOOST dark colours up to a visible level, preserving hue, so the
        # gradient actually reads (a dark-red edge becomes a clear red, etc.).
        # Only ever brighten - never darken a colour that is already vivid.
        $mx = [Math]::Max($ar, [Math]::Max($ag, $ab))
        if ($mx -lt 1) { $mx = 1 }
        $boost = 175.0 / $mx
        if ($boost -lt 1.0) { $boost = 1.0 }
        if ($boost -gt 2.2) { $boost = 2.2 }
        $ar = [Math]::Min(255.0, $ar * $boost)
        $ag = [Math]::Min(255.0, $ag * $boost)
        $ab = [Math]::Min(255.0, $ab * $boost)
        # Two tints from the SAME boosted colour:
        #   $amb  - the visible "ambient" band that bleeds off the image edge
        #   $dark - a dark (but still hue-tinted) version for the FAR left, so
        #           the title sits on a dark ground.
        $mk = {
            param($mul)
            $cr = [byte][Math]::Min(255, [Math]::Max(0, [int][Math]::Round($ar * $mul)))
            $cg = [byte][Math]::Min(255, [Math]::Max(0, [int][Math]::Round($ag * $mul)))
            $cb = [byte][Math]::Min(255, [Math]::Max(0, [int][Math]::Round($ab * $mul)))
            [System.Windows.Media.Color]::FromRgb($cr, $cg, $cb)
        }
        $amb  = & $mk 0.90
        $dark = & $mk 0.28
        $BgEl.Fill = New-Object System.Windows.Media.SolidColorBrush $dark
        # NOTE: the per-game ambient FADE overlay is intentionally NOT applied.
        # Painted opaque over the banner middle, it showed an ugly (often
        # desaturated) band on every game. The banner keeps its static dark
        # XAML fade for a clean look; only the subtle BgEl tint above is kept.
    } catch { }
}

function global:Set-SafeBannerImage {
    param(
        [Parameter(Mandatory=$true)]$ImageEl,
        [Parameter(Mandatory=$true)][string[]]$Urls,
        $TitleEl = $null
    )
    if (-not $ImageEl) { return }

    # Derive the sibling background + fade rects from the image's own name
    # (e.g. "OvBannerImage" -> "OvBannerBg" / "OvBannerFade"), so the ambient
    # colour can be applied without threading extra params through every
    # caller. Null when this isn't a named banner image - then skipped.
    $bgRef   = $null
    $fadeRef = $null
    try {
        if ($ImageEl.Name -and $global:window) {
            $bn = $ImageEl.Name -replace 'Image$', ''
            $bgRef   = $global:window.FindName($bn + 'Bg')
            $fadeRef = $global:window.FindName($bn + 'Fade')
        }
    } catch { }

    # Reset the banner to a NEUTRAL DARK backdrop up front. This (a) clears any
    # ambient colour left over from a previously-featured game, and (b) means a
    # game whose art never loads shows neutral dark instead of its accent
    # colour. The image's own sampled colour (Set-BannerAmbientColor) overrides
    # this the moment the art decodes - sync or async - so it always wins.
    if ($bgRef) {
        try { $bgRef.Fill = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromRgb(15, 15, 21)) } catch { }
    }
    # The banner FADE keeps its static dark XAML gradient (a clean dark->clear
    # fade). We deliberately do NOT override it here - the code-built fade just
    # duplicated the XAML fade and was the hook the ambient recolor used to
    # paint a band across every banner. The BgEl reset above still clears any
    # leftover per-game tint.

    # Dedupe while preserving order, drop empties.
    $seen = @{}
    $clean = @()
    foreach ($u in $Urls) {
        if ($u -and -not $seen.ContainsKey($u)) {
            $seen[$u] = $true
            $clean += $u
        }
    }
    if ($clean.Count -eq 0) {
        if ($TitleEl) { $TitleEl.Visibility = [System.Windows.Visibility]::Visible }
        return
    }

    $imgRef   = $ImageEl
    $titleRef = $TitleEl
    $urlsCap  = $clean

    # Start with the title overlay visible; the first image that
    # decodes hides it. If every candidate fails it stays visible
    # instead of leaving a blank box.
    if ($titleRef) { $titleRef.Visibility = [System.Windows.Visibility]::Visible }

    # Sequential loader with DELAYED RETRY PASSES. Key insight (from
    # observed behaviour): a banner that's blank on first launch is
    # present after a Hub restart - the image URL is valid, the first
    # load just lost a race with cold network/CDN latency, and the
    # restart serves it from WPF's HTTP cache. So the fix isn't more
    # URLs, it's giving each candidate another try after a short pause.
    # Within a pass we walk every candidate (each attempt has its own
    # DownloadFailed/DecodeFailed handler advancing to the next). When a
    # pass is exhausted we wait a growing delay, then run another pass -
    # up to $maxPass passes total. Only after the last pass do we give
    # up and leave the title overlay showing.
    # Recursion without shared state: the loader takes ITSELF as $self
    # (a plain $tryLoad+GetNewClosure captures $null before assignment;
    # a $script: loader gets clobbered by a concurrent banner load).
    $maxPass = 3
    $passDelaysMs = @(400, 1200)   # pause before pass 2, then before pass 3
    $loader = {
        param($self, $i, $pass)
        if ($i -ge $urlsCap.Count) {
            if ($pass -lt ($maxPass - 1)) {
                # Wait a bit, then retry the whole list again. The pause
                # is what lets a transient first-load failure recover.
                $delay = $passDelaysMs[[Math]::Min($pass, $passDelaysMs.Count - 1)]
                $t = New-Object System.Windows.Threading.DispatcherTimer
                $t.Interval = [TimeSpan]::FromMilliseconds($delay)
                $t.Add_Tick({
                    $this.Stop()
                    & $self $self 0 ($pass + 1)
                }.GetNewClosure())
                $t.Start()
            } else {
                # All passes exhausted - leave the title fallback up.
                try {
                    $imgRef.Source = $null
                    if ($titleRef) { $titleRef.Visibility = [System.Windows.Visibility]::Visible }
                } catch { }
            }
            return
        }
        try {
            $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
            $bmp.BeginInit()
            $bmpUri = New-Object System.Uri $urlsCap[$i]
            $bmp.UriSource = $bmpUri
            if ($bmpUri.IsFile) {
                # Local cache file: load fully now (no network; frees the
                # file handle immediately after decode).
                $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
            } else {
                # Remote URL: load ASYNC. With OnLoad, EndInit() blocks the
                # UI thread until the (sometimes cold/slow) Steam CDN
                # responds - and each remote candidate blocks again, which
                # is the intermittent 10-15s startup freeze. OnDemand
                # returns immediately; the DownloadCompleted/DownloadFailed
                # handlers below drive the title overlay and the fallback.
                $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnDemand
            }
            $bmp.Add_DownloadCompleted({
                param($s, $e)
                if ($titleRef) { $titleRef.Visibility = [System.Windows.Visibility]::Collapsed }
                # Banner colour is now curated per-game (set in Set-BannerForGame
                # from BannerColors.ps1); no runtime image sampling.
            }.GetNewClosure())
            $bmp.Add_DownloadFailed({
                param($s, $e)
                & $self $self ($i + 1) $pass
            }.GetNewClosure())
            # DecodeFailed catches a downloaded-but-corrupt image, which
            # DownloadFailed alone misses.
            $bmp.Add_DecodeFailed({
                param($s, $e)
                & $self $self ($i + 1) $pass
            }.GetNewClosure())
            $bmp.EndInit()
            $imgRef.Source = $bmp
            # OnLoad file/cache images can decode synchronously without a
            # DownloadCompleted event. Hide the fallback in that case too.
            if ($titleRef -and -not $bmp.IsDownloading -and $bmp.PixelWidth -gt 0) {
                $titleRef.Visibility = [System.Windows.Visibility]::Collapsed
            }
            # Banner colour is curated per-game (Set-BannerForGame /
            # BannerColors.ps1); the bitmap is no longer sampled for colour.
        } catch {
            # Synchronous failure (bad URI etc.) - skip to next.
            & $self $self ($i + 1) $pass
        }
    }

    & $loader $loader 0 0
}

# ------------------------------------------------------------
# Write-HubActionFailure
# ------------------------------------------------------------
# One failure path for user-triggered Hub actions. Cosmetic effects may still
# fail quietly, but a scan, installer launch or other primary action must leave
# evidence and tell the user what happened. Help & Feedback opens the same
# Core\Logs folder used by the Hub and every installer wrapper.
function global:Write-HubActionFailure {
    param(
        [string]$Action,
        $ErrorRecord,
        [string]$Message = '',
        [switch]$Quiet
    )

    if ([string]::IsNullOrWhiteSpace($Action)) { $Action = 'Hub action' }
    $detail = $Message
    $trace = $Message
    try {
        if ($ErrorRecord -and $ErrorRecord.Exception) {
            if (-not $detail) { $detail = [string]$ErrorRecord.Exception.Message }
            $trace = [string]$ErrorRecord.Exception.ToString()
        } elseif ($ErrorRecord) {
            if (-not $detail) { $detail = [string]$ErrorRecord }
            $trace = [string]$ErrorRecord
        }
    } catch {}
    if (-not $detail) { $detail = 'No additional error information was returned.' }
    if (-not $trace) { $trace = $detail }

    try {
        $logsDir = Get-HubRuntimeLogsRoot
        if ($logsDir -and -not (Test-Path -LiteralPath $logsDir -PathType Container)) {
            [void][IO.Directory]::CreateDirectory($logsDir)
        }
        if ($logsDir) {
            $stamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
            Add-Content -LiteralPath (Join-Path $logsDir 'hub-errors.log') `
                -Value ("[{0}] {1}`r`n{2}`r`n" -f $stamp, $Action, $trace) `
                -Encoding UTF8 -ErrorAction SilentlyContinue
        }
    } catch {}
    try { Write-Host ("[HubError] {0}: {1}" -f $Action, $detail) -ForegroundColor Red } catch {}

    if (-not $Quiet -and -not $global:HubSuppressModalErrors) {
        try {
            [System.Windows.MessageBox]::Show(
                ($Action + ' could not be completed.' + [Environment]::NewLine + [Environment]::NewLine +
                 $detail + [Environment]::NewLine + [Environment]::NewLine +
                 'The Hub is still running. Open Help & Feedback > Logs & report a problem for the full report.'),
                'PCVR Mods Installer Hub',
                [System.Windows.MessageBoxButton]::OK,
                [System.Windows.MessageBoxImage]::Warning) | Out-Null
        } catch {}
    }
}

# ------------------------------------------------------------
# Start-LoggedInstaller
# ------------------------------------------------------------
# Launch an installer through Run-Installer.ps1 so its console output is saved
# to the portable Core\Logs folder. Returns the launched (wrapper)
# process so callers can poll HasExited for post-install refresh.
# Branch logic matches the legacy launch sites exactly:
#   Bat -like 'LukeRossVR\*'    -> powershell -File <bat> -GameTitle
#   Bat -like 'REFrameworkVR\*' -> powershell -File REFrameworkVR-core.ps1 (+Title/Folder/Exe)
#   else                        -> cmd /c <bat>
# A RequiresAdmin standard install keeps its elevated (RunAs) launch, which
# cannot be tee'd (the elevated child owns its own console); left unlogged on
# purpose rather than break elevation.
function global:Test-InstallerRefreshReady {
    param($Process, $Timer)
    if (-not $Process) { return $true }
    try {
        if ($Process.HasExited) {
            if ($Process.ExitCode -ne 0 -and $Process.PcvrUntestedLogPath) {
                $reportLog = [string]$Process.PcvrUntestedLogPath
                $Process.PcvrUntestedLogPath = ''
                try {
                    Save-PCVRInterruptedInstallerReport -LogPath $reportLog -GameId $Process.PcvrGameId -GameTitle $Process.PcvrGameTitle -Failure ('Setup stopped before completion (exit code {0}).' -f $Process.ExitCode) -Cancelled:($Process.ExitCode -in @(75,130,-1073741510))
                } catch {
                    Write-Warning ('The installer test report could not be recovered: ' + $_.Exception.Message)
                }
            }
            if ($Process.ExitCode -eq 73) {
                if ($Timer) {
                    $Timer.Stop()
                    try { [void][System.Windows.MessageBox]::Show('Another Hub installer is running. Finish or close it before starting this one.', 'Installer already running') } catch {}
                }
                return $false
            }
            if ($Process.ExitCode -in @(74,75)) {
                if ($Timer) { $Timer.Stop() }
                return $false
            }
            $parent = if ($global:CatalogGameById -and $Process.PcvrGameId) { $global:CatalogGameById[[string]$Process.PcvrGameId] }
            if ($parent.InstallerChildId -and $Process.PcvrStatusPath -and (Test-Path -LiteralPath $Process.PcvrStatusPath -PathType Leaf)) {
                $receipt = Get-Content -LiteralPath $Process.PcvrStatusPath -Raw | ConvertFrom-Json -ErrorAction Stop
                $variant = $global:CatalogGameById[[string]$parent.InstallerChildId]
                if ($receipt.outcome -eq 'success' -and $variant -and $receipt.contractId -eq $variant.Id -and $variant.InstallerParentId -eq $parent.Id) {
                    $Process.PcvrGameId = $variant.Id
                    $Process.PcvrGameTitle = $variant.Title
                }
            }
            return $true
        }
    } catch { return $true }
    # A typed status file proves that installation succeeded; it does NOT prove
    # that the installer process has ended. Save-InstalledStamp is deliberately
    # allowed to write that evidence before the final information/Enter screen.
    # Stopping the timer on the file therefore loses the only refresh attempt.
    # Keep polling until the wrapper process itself has exited.
    return $false
}

function global:Start-LoggedInstaller {
    param($Game, [string]$BatPath, [switch]$RequiresAdmin, [string]$InstallerChoice = '')
    # One obvious portable log folder shared by the Hub and all installers.
    $logsDir = Get-HubRuntimeLogsRoot
    try { if (-not (Test-Path -LiteralPath $logsDir -PathType Container)) { [void][IO.Directory]::CreateDirectory($logsDir) } } catch {}

    # A normal launch already receives its own titled installer log. Do not
    # create a second installer-launches.log containing one PID line per click:
    # it duplicates no useful installer output and makes the Logs folder look
    # noisier than it is. A rare pre-launch failure is written once to the
    # existing Hub session transcript and also shown directly to the user.
    $showLaunchError = {
        param([string]$Message)
        try { Write-Warning ("[InstallerLaunch] " + $Message) } catch {}
        try {
            [System.Windows.MessageBox]::Show(
                ($Message + [Environment]::NewLine + [Environment]::NewLine + 'The Hub is still running. Open Help & Feedback > Logs & report a problem if this repeats.'),
                'Installer could not start',
                [System.Windows.MessageBoxButton]::OK,
                [System.Windows.MessageBoxImage]::Error) | Out-Null
        } catch {}
    }.GetNewClosure()

    if (-not $Game -or [string]::IsNullOrWhiteSpace($BatPath)) {
        & $showLaunchError 'The Hub has no valid installer path for this entry.'
        return $null
    }

    $title = [string]$Game.Title
    if ($Game.Bat -like "LukeRossVR\*") {
        $kind = "LukeRoss"; $ps1 = ""
    } elseif ($Game.Bat -like "REFrameworkVR\*") {
        $kind = "Ref"; $ps1 = Join-Path (Split-Path $BatPath -Parent) "REFrameworkVR-core.ps1"
    } else {
        $kind = "Bat"; $ps1 = ""
    }
    $folder = if ($Game.SteamFolder) { [string]$Game.SteamFolder } else { "" }
    $exe    = if ($Game.GameExe)     { [string]$Game.GameExe }     else { "" }
    $gameId = if (Get-Command Get-HubGameStateId -ErrorAction SilentlyContinue) { '' + (Get-HubGameStateId -Game $Game) } else { '' }

    # One explicit set of marker paths for the child wrapper.  Deriving
    # these again from the core script is wrong for shared installers
    # (REFramework, Luke Ross, QuestZDoom): the core can live in a
    # different folder from the catalog entry, and multi-game folders use
    # title-keyed marker names.  Passing the Hub's own resolved paths keeps
    # both processes on the same files.
    $statusPath = Get-UpdateOkMarkerPath -Game $Game
    $versionPath = Get-InstalledVersionPath -Game $Game
    $versionPathB = Get-InstalledVersionPathB -Game $Game
    $versionPathC = if ($Game.ModCName -and $versionPath) { $versionPath + '_c' } else { '' }
    $installPath = Get-InstalledPathFile -Game $Game
    $wrapper = $global:RunInstallerPath
    if (-not $wrapper -or -not (Test-Path -LiteralPath $wrapper -PathType Leaf)) {
        & $showLaunchError ("The installer logging wrapper is missing: " + [string]$wrapper)
        return $null
    }
    # A missing catalog entry is itself recoverable. Launch the wrapper with
    # the intended path so its universal screen can accept a replacement BAT,
    # PS1 or installer folder instead of leaving the user at an OK-only dialog.
    $argString =
        "-NoProfile -ExecutionPolicy Bypass -File `"$wrapper`" " +
        "-Title `"$title`" -Kind $kind -BatPath `"$BatPath`" -Ps1Path `"$ps1`" " +
        "-GameTitle `"$title`" -GameFolder `"$folder`" -GameExe `"$exe`" -GameId `"$gameId`" -LogsDir `"$logsDir`" " +
        "-StatusPath `"$statusPath`" -VersionPath `"$versionPath`" -VersionPathB `"$versionPathB`" -VersionPathC `"$versionPathC`" -InstallPath `"$installPath`""
    $hasLiveVersionSource = [bool]($Game.GithubRepo -or $Game.GithubRepoB -or $Game.GitHubNightly -or $Game.GithubCommitRepo -or
        $Game.CodebergRepo -or ($Game.ThunderstoreAuthor -and $Game.ThunderstorePackage) -or $Game.WebVersionUrl -or
        (('' + $Game.Mod) -match '(?i)auto-update'))
    $installerMustWriteVersion = [bool]$Game.InstallerMustWriteVersion
    $versionTrackingDisabled = [bool]$Game.DisableVersionTracking
    $expectedInstalledVersion = ''
    if (-not $hasLiveVersionSource -and -not $installerMustWriteVersion -and -not $versionTrackingDisabled) {
        if ($Game.TrackedVersion) { $expectedInstalledVersion = ('' + $Game.TrackedVersion).Trim() }
        elseif (Get-Command Get-ModVersionFromString -ErrorAction SilentlyContinue) {
            $expectedInstalledVersion = ('' + (Get-ModVersionFromString -ModString ('' + $Game.Mod))).Trim()
        }
    }
    # Source metadata does not make an old path-only installer a version writer.
    $requiresExactVersion = [bool](-not $versionTrackingDisabled -and ($installerMustWriteVersion -or $expectedInstalledVersion))
    if ($requiresExactVersion) { $argString += ' -RequireVersionEvidence' }
    if ($expectedInstalledVersion) { $argString += " -ExpectedInstalledVersion `"$expectedInstalledVersion`"" }
    if ($InstallerChoice) { $argString += " -InstallerChoice `"$InstallerChoice`"" }
    $untestedLog = ''
    if ($Game.UntestedInstaller -and $gameId -match '^[a-z0-9_-]+$') {
        $untestedLog = Join-Path $logsDir ('installer-' + $gameId + '-' + [guid]::NewGuid().ToString('N') + '.log')
        $argString += " -LogPath `"$untestedLog`""
    }

    if ($RequiresAdmin -and $kind -eq "Bat") {
        # Elevated install (e.g. Alien Isolation, which needs admin for a
        # Windows 11 registry fix): run the WRAPPER itself elevated - one UAC
        # prompt. The elevated wrapper spawns the installer .bat (which
        # inherits elevation, no second prompt) while the transcript inside
        # the elevated process still captures everything to Core\Logs.
        # 'Start-Process $BatPath -Verb RunAs' could not be logged, because
        # output cannot be piped across the UAC elevation boundary.
        try {
            $process = Start-Process "powershell.exe" -ArgumentList $argString -Verb RunAs -PassThru -ErrorAction Stop
            try { [void]$process.Handle } catch {}
            $process | Add-Member -NotePropertyName PcvrStatusPath -NotePropertyValue $statusPath -Force
            $process | Add-Member -NotePropertyName PcvrGameId -NotePropertyValue $gameId -Force
            $process | Add-Member -NotePropertyName PcvrGameTitle -NotePropertyValue $title -Force
            return $process
        } catch {
            # UAC declined or elevation failed: fall back to the un-elevated
            # wrapper. The installer detects it is not elevated and prints its
            # "needs admin" notice - and that now lands in the log too.
            try {
                $process = Start-Process "powershell.exe" -ArgumentList $argString -PassThru -ErrorAction Stop
                try { [void]$process.Handle } catch {}
                $process | Add-Member -NotePropertyName PcvrStatusPath -NotePropertyValue $statusPath -Force
                $process | Add-Member -NotePropertyName PcvrGameId -NotePropertyValue $gameId -Force
                $process | Add-Member -NotePropertyName PcvrGameTitle -NotePropertyValue $title -Force
                return $process
            } catch {
                & $showLaunchError ("Windows could not start the installer: " + $_.Exception.Message)
                return $null
            }
        }
    }

    try {
        $process = Start-Process "powershell.exe" -ArgumentList $argString -PassThru -ErrorAction Stop
        try { [void]$process.Handle } catch {}
        $process | Add-Member -NotePropertyName PcvrStatusPath -NotePropertyValue $statusPath -Force
        $process | Add-Member -NotePropertyName PcvrGameId -NotePropertyValue $gameId -Force
        $process | Add-Member -NotePropertyName PcvrGameTitle -NotePropertyValue $title -Force
        if ($untestedLog) { $process | Add-Member -NotePropertyName PcvrUntestedLogPath -NotePropertyValue $untestedLog -Force }
        return $process
    } catch {
        & $showLaunchError ("Windows could not start the installer: " + $_.Exception.Message)
        return $null
    }
}

function global:Get-BannerColorForGame {
    param($Game)
    if (-not $Game) { return $null }
    if (-not $global:BannerColorMap) { return $null }
    $key = $null
    $hdr = [string]$Game.HeaderUrl
    if ($hdr -and ($hdr -notmatch '^https?://')) {
        $base = Split-Path $hdr -Leaf
        $base = $base -replace '_header\.\w+$', ''
        if ($base) { $key = 'name:' + $base }
    }
    if ((-not $key -or -not $global:BannerColorMap.ContainsKey($key)) -and $Game.SteamId) {
        $key = 'steam:' + [string]$Game.SteamId
    }
    if ($key -and $global:BannerColorMap.ContainsKey($key)) { return $global:BannerColorMap[$key] }
    # Some entries deliberately share one Steam app (Mass Effect Legendary
    # Edition). Their per-game title keys keep the banner colours separate.
    $title = [string]$Game.Title
    if ($title -and $global:BannerColorMap.ContainsKey($title)) { return $global:BannerColorMap[$title] }
    return $null
}

# -------------------------------------------------------
#  Stage-based mods: is the staged install still valid?
# -------------------------------------------------------
# A mod that installs OUTSIDE the game folder (F.E.A.R. VR stages into
# %USERPROFILE%\FearVR) keeps its files - and would keep reading as
# "VR Ready" - long after the game itself has been uninstalled. Nothing
# in the normal ModFile check ever looks at the game.
#
# When such a mod records what it was built against, we verify that
# record instead of trusting the stage. Catalog fields:
#   VrManifest        - manifest file, relative to the stage root
#   VrManifestPathKey - JSON key holding a path that must still exist
#
# Returns $true  = keep the current "VR Ready" verdict
#         $false = the stage is orphaned, the mod would refuse to launch
#
# Deliberately forgiving: no manifest, unreadable manifest or a missing
# key all return $true, so hand-made and older installs are never
# punished for something we cannot actually verify.
#
# THIS IS THE SINGLE SOURCE OF TRUTH - both the full scan (Filter.ps1)
# and the startup quick-scan (Startup.ps1) call it. They used to carry
# separate copies of the detection logic, which is exactly how a fresh
# Hub could still show a stale "VR Ready".
function global:Test-StagedModStillValid {
    param($Game, [string]$StageRoot)
    if (-not $Game.VrManifest -or -not $Game.VrManifestPathKey) { return $true }
    if (-not $StageRoot) { return $true }
    $manifestPath = Join-Path $StageRoot $Game.VrManifest
    if (-not (Test-Path -LiteralPath $manifestPath)) { return $true }
    $recordedTarget = $null
    try {
        $mf = Get-Content -Raw -LiteralPath $manifestPath -ErrorAction Stop | ConvertFrom-Json
        $recordedTarget = [string]$mf.($Game.VrManifestPathKey)
    } catch { return $true }
    if (-not $recordedTarget) { return $true }
    return (Test-Path -LiteralPath $recordedTarget)
}

# Resolves a catalog VrInstallRoot ("USERPROFILE:FearVR", "LOCALAPPDATA:X",
# an absolute path, ...) to a real folder. Returns $null when there is
# nothing to resolve.
function global:Resolve-VrInstallRoot {
    param([string]$Root)
    if (-not $Root) { return $null }
    # Isolated Hub labs must not probe real profile folders. Their catalog
    # fixtures use explicit absolute roots inside the disposable lab instead.
    if ($global:HubFileSystemLabRoot -and $Root -match '^(?i:LOCALAPPDATA|APPDATA|PROGRAMDATA|USERPROFILE):') { return $null }
    if($global:HubFileSystemLabRoot -and [IO.Path]::IsPathRooted($Root)){
        $lab=[IO.Path]::GetFullPath($global:HubFileSystemLabRoot).TrimEnd([char[]]'\/')
        $candidate=[IO.Path]::GetFullPath($Root).TrimEnd([char[]]'\/')
        if($candidate -ine $lab -and -not $candidate.StartsWith($lab+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){return $null}
    }
    $base = $null
    $tail = $null
    if ($Root -like "LOCALAPPDATA:*") {
        $base = [Environment]::GetFolderPath("LocalApplicationData")
        $tail = $Root.Substring("LOCALAPPDATA:".Length)
    } elseif ($Root -like "APPDATA:*") {
        $base = [Environment]::GetFolderPath("ApplicationData")
        $tail = $Root.Substring("APPDATA:".Length)
    } elseif ($Root -like "PROGRAMDATA:*") {
        $base = [Environment]::GetFolderPath("CommonApplicationData")
        $tail = $Root.Substring("PROGRAMDATA:".Length)
    } elseif ($Root -like "USERPROFILE:*") {
        # GetFolderPath(UserProfile) is empty on Windows PowerShell 5.1.
        $base = [Environment]::GetFolderPath("UserProfile")
        if (-not $base) { $base = $env:USERPROFILE }
        $tail = $Root.Substring("USERPROFILE:".Length)
    }
    if ($null -eq $tail) { return $Root }
    if ([string]::IsNullOrWhiteSpace($base)) { return $null }
    if (-not $tail) { return $base }
    return (Join-Path $base $tail)
}

# Optional evidence used by mod loaders whose publisher package keeps the
# runtime in a version-named child folder. All named files must coexist in one
# child directory; a loose file elsewhere cannot make the title VR Ready.
function global:Get-PCVRVrgRuntimePak {
    param([string]$Root)
    # VRG is a Blueprint mod. mod.io can rename its PAK or retain it in a
    # child folder. Read the Unreal package index, never a generated log,
    # subscription record, download filename or unrelated base-game PAK.
    if(-not $Root){return $null}
    $folders=@([IO.Path]::Combine($Root,'FSD\Content\Paks'),[IO.Path]::Combine($Root,'FSD\Mods'))
    # The game's built-in mod.io manager keeps installed packages outside the
    # Steam tree. Only its DRG installed-mod roots count; download caches and
    # subscription metadata never prove that the publisher payload is present.
    foreach($base in @($env:PUBLIC,$env:LOCALAPPDATA)){
        if(-not $base){continue}
        $candidate=[IO.Path]::Combine($base,'mod.io','2475','mods')
        if($global:HubFileSystemLabRoot){
            $lab=[IO.Path]::GetFullPath($global:HubFileSystemLabRoot).TrimEnd([char[]]'\/')+[IO.Path]::DirectorySeparatorChar
            if(-not [IO.Path]::GetFullPath($candidate).StartsWith($lab,[StringComparison]::OrdinalIgnoreCase)){continue}
        }
        $folders+=@($candidate)
    }
    foreach($folder in $folders){
        if(-not [IO.Directory]::Exists($folder)){continue}
        foreach($file in @(Get-ChildItem -LiteralPath $folder -File -Filter '*.pak' -Recurse -Depth 4 -ErrorAction SilentlyContinue|Where-Object{($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0})){
            $stream=$null;$reader=$null
            try{
                $key=$file.FullName+'|'+$file.Length+'|'+$file.LastWriteTimeUtc.Ticks
                if(-not $script:vrgPakPresenceCache){$script:vrgPakPresenceCache=@{}}
                if($script:vrgPakPresenceCache.ContainsKey($key)){if($script:vrgPakPresenceCache[$key]){return $file.FullName};continue}
                $script:vrgPakPresenceCache[$key]=$false
                $stream=[IO.File]::Open($file.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
                $reader=[IO.BinaryReader]::new($stream)
                $tailLength=[int][Math]::Min(65536,$stream.Length);[void]$stream.Seek(-$tailLength,[IO.SeekOrigin]::End);$tail=$reader.ReadBytes($tailLength)
                $latin=[Text.Encoding]::GetEncoding(28591);$tailText=$latin.GetString($tail);$magic=$latin.GetString([BitConverter]::GetBytes([uint32]0x5a6f12e1))
                for($i=$tailText.LastIndexOf($magic,[StringComparison]::Ordinal);$i -ge 1;$i=$tailText.LastIndexOf($magic,$i-1,[StringComparison]::Ordinal)){
                    if($i -gt $tail.Length-44){continue}
                    $version=[BitConverter]::ToUInt32($tail,$i+4);$offset=[BitConverter]::ToInt64($tail,$i+8);$size=[BitConverter]::ToInt64($tail,$i+16)
                    if($version -lt 3 -or $version -gt 11 -or $tail[$i-1] -ne 0 -or $offset -lt 0 -or $size -lt 12 -or $size -gt 32MB -or $offset -gt $stream.Length-$size){continue}
                    [void]$stream.Seek($offset,[IO.SeekOrigin]::Begin);$index=$reader.ReadBytes([int]$size)
                    $length=[BitConverter]::ToInt32($index,0)
                    if($length -lt 1 -or $length -gt 1024 -or $length+16 -gt $index.Length){continue}
                    $mount=[Text.Encoding]::UTF8.GetString($index,4,$length)
                    if([BitConverter]::ToInt32($index,4+$length) -lt 2){continue}
                    $directory=$index
                    if($version -ge 10){
                        $at=4+$length+4+8
                        for($part=0;$part -lt 2;$part++){
                            if($at+4 -gt $index.Length){throw 'Truncated Unreal package index'}
                            $present=[BitConverter]::ToInt32($index,$at);$at+=4
                            if($present -notin @(0,1)){throw 'Invalid Unreal directory flag'}
                            if($present){
                                if($at+36 -gt $index.Length){throw 'Truncated Unreal directory descriptor'}
                                $dirOffset=[BitConverter]::ToInt64($index,$at);$dirSize=[BitConverter]::ToInt64($index,$at+8);$at+=36
                                if($part -eq 1){
                                    if($dirOffset -lt 0 -or $dirSize -lt 8 -or $dirSize -gt 32MB -or $dirOffset -gt $stream.Length-$dirSize){throw 'Invalid Unreal directory bounds'}
                                    [void]$stream.Seek($dirOffset,[IO.SeekOrigin]::Begin);$directory=$reader.ReadBytes([int]$dirSize)
                                }
                            }elseif($part -eq 1){throw 'Unreal full directory index unavailable'}
                        }
                    }
                    $names=$mount+[Text.Encoding]::UTF8.GetString($directory)
                    if($names.IndexOf('VRG/',[StringComparison]::OrdinalIgnoreCase) -ge 0 -and
                       $names.Contains("BP_MotionController.uasset`0") -and $names.Contains("VRPlayerManager.uasset`0")){
                        $script:vrgPakPresenceCache[$key]=$true;return $file.FullName
                    }
                }
            }catch{}finally{if($reader){$reader.Dispose()}elseif($stream){$stream.Dispose()}}
        }
    }
    return $null
}

function global:Get-LocatedExternalVrContract {
    param($Game,[string]$Root,[switch]$Requested,[string]$RuntimeRoot='')
    if (-not $Game -or -not $Root -or -not [IO.Directory]::Exists($Root)) { return $null }
    if($Game.Id -eq 'deep-rock-galactic-vr'){$Requested=$true}
    if (-not $Requested) {
        if (-not (Get-Command Read-PersistentGameStateValue -ErrorAction SilentlyContinue)) { return $null }
        $matchesLocation=$false
        foreach ($key in @('user_located','located_vr_root')) {
            try {
                $saved=[string](Read-PersistentGameStateValue -Game $Game -Name $key)
                if ($saved -and [IO.Path]::GetFullPath($saved).TrimEnd([char[]]'\/') -ieq [IO.Path]::GetFullPath($Root).TrimEnd([char[]]'\/')) {$matchesLocation=$true;break}
            } catch {}
        }
        if (-not $matchesLocation) { return $null }
    }
    $copy=if($Game -is [hashtable]){$Game.Clone()}else{@{}}
    if ($Game -is [Collections.IDictionary] -and $Game -isnot [hashtable]) { foreach($key in $Game.Keys){$copy[$key]=$Game[$key]} }
    elseif($Game -isnot [Collections.IDictionary]) {foreach($property in $Game.PSObject.Properties){$copy[$property.Name]=$property.Value}}
    # Cloudpunk's two providers use different BepInEx layouts. Their slot
    # checks establish the runtime before Locate associates the folder.
    if ($copy.Id -eq 'cloudpunk-vr' -and $copy.TwoMods) {
        $copy._ExternalVrProbe=$true
        return $copy
    }
    # These are Hub bookkeeping, not publisher runtime files. A renamed DLL
    # such as winhttp.dll.pcvrhub_off remains real runtime evidence.
    $filter={param($Values)
        foreach($value in @($Values)) {
            $alternatives=@(foreach($part in ([string]$value -split '\|')){
                if($part -and $part -notmatch '(?i)(^|[\\/])\.pcvrhub[^\\/]*(?:[\\/]|$)|(^|[\\/])\.ts_versions[\\/]|^(?:PCVR-Launcher|PCVR-Cyberpunk)[\\/]'){$part}
            })
            if($alternatives.Count){$alternatives -join '|'}
        }
    }
    foreach($key in @('VrInstallEvidence','VrInstallLocalAppDataEvidence','VrInstallRoamingAppDataEvidence')) {
        if($copy[$key]){$copy[$key]=@(& $filter $copy[$key])}
    }
    if($copy.VrInstallEvidenceRoutes){
        $copy.VrInstallEvidenceRoutes=@(foreach($route in $copy.VrInstallEvidenceRoutes){
            $r=@{};foreach($key in $route.Keys){$r[$key]=$route[$key]}
            $r.Files=@(& $filter $route.Files)
            $r
        })
    }
    foreach($slot in @('A','B','C','D','E','F','G','H')){
        foreach($suffix in @('RequiredFile','RequiredFileGroups','UpdateRequiredFile')){
            $key='Mod'+$slot+$suffix
            if($copy[$key]){$copy[$key]=@(& $filter $copy[$key])}
        }
    }
    # Current can be adopted without ownership/version receipts. Depot/Legacy
    # build markers remain strict: a current payload cannot establish a pin.
    if($copy.CurrentRequiredFile){$copy.CurrentRequiredFile=@(& $filter $copy.CurrentRequiredFile)}
    # A few older entries used ownership alone as the marker. External
    # installs use their specific publisher payload instead, never a proxy by
    # itself. These names come from the existing reviewed installer contracts.
    switch([string]$Game.Id){
        'deep-rock-galactic-vr' {
            $pak=Get-PCVRVrgRuntimePak -Root $Root
            $prefix=[IO.Path]::GetFullPath($Root).TrimEnd([char[]]'\/')+[IO.Path]::DirectorySeparatorChar
            if($pak -and $pak.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)){
                $copy.ModFile=$pak.Substring($prefix.Length)
                $copy.VrInstallEvidence=@($copy.ModFile)
            }elseif($pak){
                # A second physical root is an explicit runtime-file proof,
                # never a relative path escaped out of the original game.
                $copy.ModFile=$null;$copy.VrInstallEvidence=@()
                $copy._ExternalRuntimeFiles=@($pak)
            }else{
                $copy.ModFile='.missing-publisher-vrg-runtime'
                $copy.VrInstallEvidence=@($copy.ModFile)
            }
        }
        'deus-ex-human-revolution-directors-cut-vr' {$copy.ModFile='DeusExHRVR\DeusExHRVRHost.exe'}
        'goldeneye-007-vr' {$copy.ModFile='goldeneye.exe'}
        'metal-gear-solid-v-the-phantom-pain-vr' {$copy.ModFile='dinput8.dll';$copy.VrInstallEvidence=@('dinput8.dll','mgs5vr.ini')}
        'prey-2006-vr' {$copy.ModFile='PreyVR.exe'}
        'project-zomboid-vr' {$copy.ModFile='zbNative.dll'}
        'call-of-duty-world-at-war-vr' {
            $copy.ModBProbeFile='wawvr-launcher.exe'
            $copy.ModBRequiredFileGroups=@('WorldWarVR.exe')
        }
        'painkiller-overdose-vr' {
            $publisher=Get-PainkillerOverdoseVrExecutable -Root $Root
            $copy.ModFile=if($publisher){$publisher.Name}else{'.missing-publisher-painkiller-vr-executable'}
            $copy.VrInstallEvidence=@($copy.ModFile)
        }
        'max-payne-2-vr' {
            $copy.ModAProbeFile='maxpayne2vr.asi';$copy.ModARequiredFile=$null;$copy.ModARequiredFileGroups=@('d3d8.dll','dinput.dll','Max Payne 2 VR.exe','maxpayne2vr_assets.bin','MP2VR_FirstPerson.mp2m')
            $copy.ModBProbeFile='winmm.dll';$copy.ModBRequiredFile=$null;$copy.ModBRequiredFileGroups=@('d3d8.dll','d3d9.dll','dxvk.conf')
            $copy.VrInstallEvidence=@();$copy.MaxPayne2DualLaunch=$false
        }
        'quake-vr' {$copy.ModBProbeFile='darkplaces-sdl.exe';$copy.ModBRequiredFileGroups=@('libopenxr_loader.dll','id1\pak0.pak')}
        'quake-2-vr' {$copy.ModAProbeFile='yquake2.exe';$copy.ModARequiredFileGroups=@('libopenxr_loader.dll','SDL2.dll','ref_gl1.dll','baseq2\game.dll','baseq2\pak0.pak')}
        'risk-of-rain-2' {
            if(-not(Get-Command Get-RoR2RecordedRuntimeFiles -ErrorAction SilentlyContinue)){
                . (Join-Path $PSScriptRoot 'RoR2Runtime.ps1')
            }
            $recorded=@(Get-RoR2RecordedRuntimeFiles -Root $Root -Route Current)
            if($recorded.Count){$copy.CurrentRequiredFile=$recorded}
            $copy.ModFile='BepInEx\plugins\VRMod.dll';$copy.VrInstallEvidence=@($copy.CurrentRequiredFile)
        }
        'snowrunner-vr' {$copy.ModFile='Sources\Bin\dxgi.dll';$copy.ModFileAlt='Sources\Bin\dxgi.dll.pcvrhub_off';$copy.VrInstallEvidence=if($copy.VrInstallEvidenceRoutes){@()}else{@('Sources\Bin\Snowrunner_VR_config.txt')}}
    }
    # Session-based mods deliberately keep their runtime outside the game.
    # Locate records that second root; it does not copy or "install" anything.
    if($Game.Id -in @('balatro-vr','ff7-remake-intergrade-vr')){
        $runtime=$RuntimeRoot
        if(-not $runtime -and (Get-Command Read-PersistentGameStateValue -ErrorAction SilentlyContinue)){try{$runtime=Read-PersistentGameStateValue -Game $Game -Name 'located_vr_root'}catch{}}
        $files=if($Game.Id -eq 'balatro-vr'){@('Balatro in VR.exe','Balatro in VR.pck')}else{@('ff7vr-launcher.ps1','ff7vr-stores.ps1','xinput1_3.dll','ff7vr.ini')}
        if(-not $runtime -and [IO.File]::Exists([IO.Path]::Combine($Root,$files[0]))){$runtime=$Root}
        if(-not $runtime -and $Game.HubLaunchRuntimeRoot){$runtime=Resolve-VrInstallRoot $Game.HubLaunchRuntimeRoot}
        $copy._ExternalRuntimeFiles=@();$copy._ExternalRuntimeRoot=$runtime
        foreach($file in $files){if($runtime){$copy._ExternalRuntimeFiles+=@([IO.Path]::Combine($runtime,$file))}}
        if(-not $runtime -or $copy._ExternalRuntimeFiles.Count -ne $files.Count){$copy._ExternalRuntimeFiles=@([IO.Path]::Combine($Root,'.missing-publisher-runtime'))}
        $copy.VrInstallLocalAppDataEvidence=@()
        if($Game.Id -eq 'ff7-remake-intergrade-vr'){$copy.ModFile=$null;$copy.VrInstallEvidence=@()}
    }
    if($Game.Id -eq 'final-fantasy-xiv-vr'){
        $plugin=@(Get-PCVRFfxivPluginProof)
        $copy._ExternalRuntimeFiles=if($plugin.Count){@($plugin[0].Files)}else{@([IO.Path]::Combine($Root,'.missing-Dalamud-FfxivVR.dll'))}
    }
    # Mod managers may put a known plugin below a package-named folder.
    # Resolve only a unique known DLL name inside BepInEx/plugins; never scan
    # the disk or accept an unrelated same-named root proxy.
    $pluginMap=@{}
    $resolvePlugin={param([string]$Relative)
        if($Relative -notmatch '(?i)^BepInEx[\\/]plugins[\\/].+\.dll$' -or [IO.File]::Exists([IO.Path]::Combine($Root,$Relative))){return $Relative}
        if($pluginMap.ContainsKey($Relative)){return $pluginMap[$Relative]}
        $pluginRoot=[IO.Path]::Combine($Root,'BepInEx','plugins');$leaf=[IO.Path]::GetFileName($Relative)
        $hits=@();if([IO.Directory]::Exists($pluginRoot)){$hits=@(Get-ChildItem -LiteralPath $pluginRoot -Filter $leaf -File -Recurse -Depth 4 -ErrorAction SilentlyContinue|Where-Object {($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0})}
        $mapped=if($hits.Count -eq 1){$hits[0].FullName.Substring($Root.TrimEnd([char[]]'\/').Length+1)}else{$Relative}
        $pluginMap[$Relative]=$mapped;return $mapped
    }
    foreach($key in @('ModFile','ModFileAlt','ModFileAlt2','CurrentModFile','CurrentRequiredFile','VrInstallEvidence')){
        if(-not $copy[$key]){continue}
        $mapped=@(foreach($value in @($copy[$key])){
            $parts=@(foreach($part in ([string]$value -split '\|')){
                if($part -match '(?i)^BepInEx[\\/]plugins[\\/].+\.dll$'){& $resolvePlugin $part}else{$part}
            })
            $parts -join '|'
        })
        $copy[$key]=if($key -in @('VrInstallEvidence','CurrentRequiredFile')){@($mapped)}elseif($mapped.Count -eq 1){[string]$mapped[0]}else{@($mapped)}
    }
    # Follow a mod manager's explicit Doorstop preloader location. Only known
    # BepInEx runtime files are resolved there; no search leaves that selected
    # configuration's local payload tree, and no configuration code is run.
    if($copy.ModFile -match '(?i)^BepInEx[\\/]plugins[\\/]' -and [IO.File]::Exists([IO.Path]::Combine($Root,'doorstop_config.ini'))){
        $configuration=[IO.File]::ReadAllText([IO.Path]::Combine($Root,'doorstop_config.ini'))
        $assemblyMatch=[regex]::Match($configuration,'(?im)^\s*target_?Assembly\s*=\s*(?<path>[^\r\n]+?)\s*$')
        if($assemblyMatch.Success){
            $assembly=[Environment]::ExpandEnvironmentVariables($assemblyMatch.Groups['path'].Value.Trim().Trim('"',"'"))
            if(-not [IO.Path]::IsPathRooted($assembly)){$assembly=[IO.Path]::Combine($Root,$assembly)}
            # Do not initiate a connection to an unrelated UNC host from INI data.
            if(-not $assembly.StartsWith('\\') -and [IO.File]::Exists($assembly)){
                $payload=[IO.Path]::GetDirectoryName($assembly);$configuredRoot=$null
                for($depth=0;$depth -lt 6 -and $payload;$depth++){
                    if([IO.File]::Exists([IO.Path]::Combine($payload,[string]$copy.ModFile))){$configuredRoot=$payload;break}
                    $payload=[IO.Path]::GetDirectoryName($payload.TrimEnd([char[]]'\/'))
                }
                if($configuredRoot -and $configuredRoot -ine $Root){
                    $mappedEvidence=@();$absoluteEvidence=@()
                    foreach($group in @($copy.VrInstallEvidence)){
                        $mapped=$false
                        foreach($relative in ([string]$group -split '\|')){
                            if($relative -match '(?i)^BepInEx[\\/]' -and [IO.File]::Exists([IO.Path]::Combine($configuredRoot,$relative))){$absoluteEvidence+=@([IO.Path]::Combine($configuredRoot,$relative));$mapped=$true;break}
                        }
                        if(-not $mapped){$mappedEvidence+=@($group)}
                    }
                    $absoluteEvidence+=@([IO.Path]::Combine($configuredRoot,[string]$copy.ModFile),$assembly)
                    $copy._ExternalRuntimeFiles=@($copy._ExternalRuntimeFiles|Where-Object {$_})+@($absoluteEvidence)
                    $copy.VrInstallEvidence=$mappedEvidence
                    $copy.DoorstopTargetModFile=[string]$copy.ModFile
                    $copy._ExternalDoorstopRequired=$true
                    if(-not $copy.DoorstopLoaderFile){$copy.DoorstopLoaderFile='winhttp.dll'}
                    foreach($proxy in @('winhttp.dll','version.dll','dinput8.dll','doorstop.dll')){
                        if([IO.File]::Exists([IO.Path]::Combine($Root,$proxy)) -or [IO.File]::Exists([IO.Path]::Combine($Root,$proxy+'.pcvrhub_off')) -or [IO.File]::Exists([IO.Path]::Combine($Root,([IO.Path]::GetFileNameWithoutExtension($proxy)+'_bak.dll')))){$copy.DoorstopLoaderFile=$proxy;break}
                    }
                }
            }
        }
    }
    # A plugin DLL without its bootstrapping loader is not an installed mod.
    # Apply the shared BepInEx runtime contract to older marker-only entries as
    # well. Rai Pal's explicit Doorstop target is a valid separate-loader route.
    $bepPrefix=$null
    foreach($marker in @($copy.ModFile,$copy.ModFileAlt,$copy.ModFileAlt2)){
        $match=[regex]::Match([string]$marker,'(?i)^(?<prefix>.*?)BepInEx[\\/]plugins[\\/]')
        if($match.Success){$bepPrefix=$match.Groups['prefix'].Value;break}
    }
    $externalDoorstop=$false
    if($copy.DoorstopTargetModFile -and (Get-Command Test-DoorstopTargetModMarker -ErrorAction SilentlyContinue)){
        $externalDoorstop=Test-DoorstopTargetModMarker -GameRoot $Root -TargetMarker $copy.DoorstopTargetModFile -LoaderFile $copy.DoorstopLoaderFile
    }
    $declaredLoader=[bool]((@($copy.VrInstallEvidence)+@($copy.VrInstallEvidenceRoutes|ForEach-Object {@($_.Files)})) -match '(?i)BepInEx[\\/]core[\\/]')
    if($null -ne $bepPrefix -and -not $externalDoorstop -and -not $declaredLoader){
        $proxies=@('winhttp.dll','winhttp_bak.dll','winhttp.dll.pcvrhub_off','winhttp.dll.off','winhttp.dll-','version.dll','version.dll.pcvrhub_off','version.dll.off','doorstop.dll','dinput8.dll','dinput8.dll.pcvrhub_off')
        $proxyGroup=@($proxies|ForEach-Object {$bepPrefix+$_}) -join '|'
        $coreGroup=@('BepInEx\core\BepInEx.Preloader.dll','BepInEx\core\BepInEx.Preloader.Core.dll','BepInEx\core\BepInEx.Unity.IL2CPP.dll','BepInEx\core\BepInEx.Unity.Mono.dll')|ForEach-Object {$bepPrefix+$_}
        $copy.VrInstallEvidence=@($copy.VrInstallEvidence)+@($proxyGroup,($bepPrefix+'doorstop_config.ini'),($coreGroup -join '|'))
    }
    if($copy.CurrentModFile -and -not @(& $filter $copy.CurrentModFile).Count){$copy.CurrentModFile=$copy.ModFile}
    $copy['_ExternalVrProbe']=$true
    return $copy
}

function global:Test-LocatedVrRuntime {
    param($Game,[string]$Root,[switch]$Requested,[string]$RuntimeRoot='',[string]$BaseGamePath='')
    $external=Get-LocatedExternalVrContract -Game $Game -Root $Root -Requested:$Requested -RuntimeRoot $RuntimeRoot
    if(-not $external){return $false}
    if(-not(Test-VrInstallEvidenceContract -Game $external -Root $Root -Strict)){return $false}
    if($external.TwoMods){
        $presenceGame=$external
        if($Requested -and $external.TwoModsSeparateBaseGame){
            # Locate reports the two independent claims separately. Finding
            # the publisher payload lets the existing picker request its base
            # game; it must not demand that association before finding it.
            $presenceGame=$external.Clone();$presenceGame.BaseGameProofFiles=@();$presenceGame.OriginalGameProofSets=@();$presenceGame.GameExe='';$presenceGame.TwoModsSeparateBaseGame=$false
        }
        $presence=Get-TwoModsPresence -Game $presenceGame -FallbackRoot $Root -BaseGamePath $BaseGamePath
        foreach($definition in @(Get-AlternativeModDefinitions -Game $external)){
            if(-not $presence[($definition.Mode+'Present')]){continue}
            $foundRoot=[string]$presence[($definition.Mode+'Root')]
            if(-not $foundRoot){$foundRoot=[string]$presence[($definition.Slot+'Root')]}
            if($foundRoot -and [IO.Path]::GetFullPath($foundRoot).TrimEnd([char[]]'\/') -ieq [IO.Path]::GetFullPath($Root).TrimEnd([char[]]'\/')){return $true}
        }
        return $false
    }
    if($external.DualMode){
        $routeGame=$external.Clone();$routeGame.CurrentStandalonePaths=@($Root)
        $presence=Get-DualModePresence -Game $routeGame -NoStateMigration -CurrentCandidatePaths @($Root)
        $wanted=[IO.Path]::GetFullPath($Root).TrimEnd([char[]]'\/')
        foreach($route in @('Current','Depot','Legacy')){
            $found=[string]$presence[($route+'Dir')]
            if($presence[($route+'Present')] -and $found -and [IO.Path]::GetFullPath($found).TrimEnd([char[]]'\/') -ieq $wanted){return $true}
        }
        return $false
    }
    $markers=@($external.ModFile,$external.ModFileAlt,$external.ModFileAlt2|Where-Object {$_})
    if($markers.Count -and (Test-RelativePathMarker -Root $Root -Values $markers)){return $true}
    if($external._ExternalRuntimeFiles -and (-not $markers.Count -or $external._ExternalDoorstopRequired)){return $true}
    if($external.DoorstopTargetModFile -and (Test-DoorstopTargetModMarker -GameRoot $Root -TargetMarker $external.DoorstopTargetModFile -LoaderFile $external.DoorstopLoaderFile)){return $true}
    if(-not $markers.Count -and $external.LaunchExe){return [bool](Test-RelativePathMarker -Root $Root -Values @($external.LaunchExe,$external.LaunchExeAlt))}
    return $false
}

function global:Get-PainkillerOverdoseVrExecutable {
    param([string]$Root)
    # The publisher ships the VR code in this versioned executable, while
    # the Hub's stable BAT is only a convenience entry point. Keep the
    # publisher installer's existing filename family, without a release pin.
    try {
        $matches=@(Get-ChildItem -LiteralPath $Root -File -Filter '*.exe' -ErrorAction Stop | Where-Object {
            $_.Name -match '(?i)^Painkiller\s*-\s*Overdose\s+VR\s+v?\.?[0-9].*\.exe$' -and $_.Length -gt 0
        })
        if($matches.Count -eq 1){return $matches[0]}
    }catch{}
    return $null
}

function global:Test-PCVRPublisherBinary {
    param([string]$Path,[string[]]$Markers)
    # Identify a generic proxy by its executable format and publisher-specific
    # runtime strings. No historical hash, size, release tag or optional file
    # is used as an identity gate. Nothing from the binary is executed.
    try {
        if (-not $Markers) {
            $stream=[IO.File]::OpenRead($Path)
            try {
                $header=[byte[]]::new(64)
                if ($stream.Read($header,0,64) -ne 64 -or $header[0] -ne 0x4d -or $header[1] -ne 0x5a) { return $false }
                $offset=[BitConverter]::ToInt32($header,0x3c)
                if ($offset -lt 64 -or $offset -gt $stream.Length-4) { return $false }
                $stream.Position=$offset
                $signature=[byte[]]::new(4)
                return ($stream.Read($signature,0,4) -eq 4 -and [BitConverter]::ToUInt32($signature,0) -eq 0x4550)
            } finally { $stream.Dispose() }
        }
        $info=[IO.FileInfo]$Path
        if(-not $info.Exists){return $false}
        $key=$info.FullName+'|'+$info.Length+'|'+$info.LastWriteTimeUtc.Ticks+'|'+($Markers -join '|')
        if(-not $script:publisherBinaryPresenceCache){$script:publisherBinaryPresenceCache=@{}}
        if($script:publisherBinaryPresenceCache.ContainsKey($key)){return [bool]$script:publisherBinaryPresenceCache[$key]}
        $valid=$false
        $bytes=[IO.File]::ReadAllBytes($Path)
        if($bytes.Length -ge 64 -and $bytes[0] -eq 0x4d -and $bytes[1] -eq 0x5a){
            $pe=[BitConverter]::ToInt32($bytes,0x3c)
            if($pe -ge 0 -and $pe -le $bytes.Length-4 -and $bytes[$pe] -eq 0x50 -and $bytes[$pe+1] -eq 0x45 -and $bytes[$pe+2] -eq 0 -and $bytes[$pe+3] -eq 0){
                $ascii=[Text.Encoding]::ASCII.GetString($bytes);$unicode=$null;$valid=$true
                foreach($marker in $Markers){
                    if($ascii.IndexOf($marker,[StringComparison]::OrdinalIgnoreCase) -ge 0){continue}
                    if($null -eq $unicode){$unicode=[Text.Encoding]::Unicode.GetString($bytes)}
                    if($unicode.IndexOf($marker,[StringComparison]::OrdinalIgnoreCase) -lt 0){$valid=$false;break}
                }
            }
        }
        if($script:publisherBinaryPresenceCache.Count -gt 256){$script:publisherBinaryPresenceCache.Clear()}
        $script:publisherBinaryPresenceCache[$key]=$valid
        return $valid
    }catch{return $false}
}

function global:Test-VrInstallEvidenceContract {
    param($Game, [string]$Root, [switch]$AllowExternal, [switch]$Strict, [switch]$Uncached)
    if(-not $Uncached -and $Game -and $Root -and $global:HubScanEvidenceCache){
        $games=$global:HubScanEvidenceCache.Vr
        if(-not $games.ContainsKey($Game)){$games.Add($Game,[Collections.Generic.Dictionary[string,bool]]::new([StringComparer]::Ordinal))}
        $roots=$games[$Game];$key=([string][bool]$AllowExternal)+'|'+([string][bool]$Strict)+'|'+$Root
        if($roots.ContainsKey($key)){$global:HubScanEvidenceCache.VrHits++;return $roots[$key]}
        $result=[bool](Test-VrInstallEvidenceContract -Game $Game -Root $Root -AllowExternal:$AllowExternal -Strict:$Strict -Uncached)
        $roots[$key]=$result
        return $result
    }
    if (-not $Strict -and -not $Game._ExternalVrProbe -and (Get-Command Get-LocatedExternalVrContract -ErrorAction SilentlyContinue)) {
        $located=Get-LocatedExternalVrContract -Game $Game -Root $Root -Requested:$AllowExternal
        if ($located) { return [bool](Test-VrInstallEvidenceContract -Game $located -Root $Root -Strict) }
    }
    if (-not $Root -or -not (Test-Path -LiteralPath $Root -PathType Container -ErrorAction SilentlyContinue)) { return $false }
    if ($Game.VrInstallConfigFile) {
        try {
            $file=[IO.Path]::GetFullPath((Join-Path $Root $Game.VrInstallConfigFile))
            $prefix=[IO.Path]::GetFullPath($Root).TrimEnd([char[]]'\/')+[IO.Path]::DirectorySeparatorChar
            if(-not $file.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)){return $false}
            $config=[IO.File]::ReadAllText($file)
            foreach($pattern in @($Game.VrInstallConfigRequiredPatterns)){if($pattern -and $config -notmatch $pattern){return $false}}
            foreach($pattern in @($Game.VrInstallConfigForbiddenPatterns)){if($pattern -and $config -match $pattern){return $false}}
        }catch{return $false}
    }
    if ($Game.Id -eq 'transformers-war-for-cybertron-vr') {
        $steam=($Root -match '(?i)[\\/]steamapps[\\/]common[\\/]') -or
            [IO.File]::Exists((Join-Path $Root 'Binaries/steam_api.dll')) -or [IO.File]::Exists((Join-Path $Root 'Binaries/Steam.dll'))
        if($steam){try{if([IO.File]::ReadAllText((Join-Path $Root 'BinariesVR/steam_appid.txt')).Trim() -ne '42650'){return $false}}catch{return $false}}
    }
    if ($Game.TrilexGame -and -not $Game.TwoMods -and
        -not (Get-PCVRTrilexReceipt -Root $Root -Game $Game.TrilexGame -Runtime $Game.TrilexHashProof)) { return $false }
    if ($Game.ModFileMustBePe) {
        $proxyPresent = $false
        foreach ($proxy in @($Game.ModFile,$Game.ModFileAlt,$Game.ModFileAlt2)) {
            if (-not $proxy) { continue }
            $path = Join-Path $Root $proxy
            if ($proxy -match '(?i)\.(dll|exe)(?:\.[^\\/]+)?$') {
                $proxyPresent = Test-PCVRPublisherBinary -Path $path
            } else {
                $proxyPresent = [IO.File]::Exists($path)
            }
            if ($proxyPresent) { break }
        }
        if (-not $proxyPresent) { return $false }
    }
    if($Game.Id -eq 'soma-vr'){
        try{foreach($file in @(Get-PCVRSomaLauncherFiles -Root $Root)){if(-not [IO.File]::Exists((Join-Path $Root $file))){return $false}}}catch{return $false}
    }
    if($Game.Id -eq 'liberty-city-vr'){
        if(-not(Test-PCVRLibertyRuntime $Root)){return $false}
    }
    if($Game.Id -eq 'final-fantasy-xiv-vr' -and -not @(Get-PCVRFfxivPluginProof).Count){return $false}
    if($Game.RDRProfileLaunch){
        try{
            if(-not(Get-Command Test-RdrProfilePresence -ErrorAction SilentlyContinue)){
                $rdrCore=if($script:scriptDir){[string]$script:scriptDir}elseif($PSScriptRoot){Split-Path $PSScriptRoot -Parent}else{''}
                . (Join-Path $rdrCore 'RDRVR\RDRVR-Profiles.ps1')
            }
            return [bool]((Test-RdrProfilePresence $Root main) -or (Test-RdrProfilePresence $Root fork))
        }catch{return $false}
    }
    if($Game.Id -eq 'painkiller-overdose-vr' -and -not(Get-PainkillerOverdoseVrExecutable -Root $Root)){return $false}
    if($Game.Id -eq 'deep-rock-galactic-vr' -and -not(Get-PCVRVrgRuntimePak -Root $Root)){return $false}
    $binaryProof=switch([string]$Game.Id){
        'grid-2019-vr' {@{Files=@('d3d12.dll');Markers=@('CodiesVR','xrCreateInstance','xrWaitFrame')}}
        'grid-legends-vr' {@{Files=@('d3d12.dll');Markers=@('CodiesVR','xrCreateInstance','xrWaitFrame')}}
        'dirt-4-vr' {@{Files=@('d3d11.dll');Markers=@('CodiesVR','xrCreateInstance','xrWaitFrame')}}
        'alan-wake-vr' {@{Files=@('d3d9.dll');Markers=@('Alan Wake VR','xrCreateInstance')}}
        'a-kingdom-for-keflings-vr' {@{Files=@('opengl32.dll');Markers=@('KeflingsVR','xrCreateInstance')}}
        'far-cry-2-vr' {@{Files=@('bin\dinput8.dll');Markers=@('FC2VR','xrCreateInstance')}}
        'kingdom-come-deliverance-vr' {@{Files=@('Bin\Win64\dinput8.dll');Markers=@('KCD1VR','xrCreateInstance')}}
        'forza-horizon-4-grayhorizon-vr' {@{Files=@('xinput1_3.dll');Markers=@('GrayHorizon','gh4vr','xrCreateInstance')}}
        'forza-horizon-5-grayhorizon-vr' {@{Files=@('xinput1_3.dll','xinput1_4.dll');Markers=@('GrayHorizon','gh5vr','xrCreateInstance')}}
        'forza-horizon-6-grayhorizon-vr' {@{Files=@('xinput1_3.dll','xinput1_4.dll');Markers=@('GrayHorizon','gh6vr','xrCreateInstance')}}
    }
    if ($binaryProof) {
        # A graphics proxy can belong to an unrelated mod or be the restored
        # Windows DLL. Prove this publisher's VR runtime inside the binary;
        # an ownership/version receipt cannot supply that identity.
        $identified=$false
        foreach($relative in $binaryProof.Files){
            if(Test-PCVRPublisherBinary -Path ([IO.Path]::Combine($Root,$relative)) -Markers $binaryProof.Markers){$identified=$true;break}
        }
        if(-not $identified){return $false}
    }
    foreach($file in @($Game._ExternalRuntimeFiles|Where-Object {$_})){if(-not [IO.File]::Exists([string]$file)){return $false};if([IO.Path]::GetExtension([string]$file) -in @('.dll','.exe','.asi','.jar','.pck') -and ([IO.FileInfo]$file).Length -eq 0){return $false}}
    if($Game._ExternalDoorstopRequired -and -not (Test-DoorstopTargetModMarker -GameRoot $Root -TargetMarker $Game.DoorstopTargetModFile -LoaderFile $Game.DoorstopLoaderFile)){return $false}
    if ($Game.VrDisableMarker) {
        try {
            if (Test-Path -LiteralPath (Join-Path $Root ([string]$Game.VrDisableMarker)) -PathType Leaf -ErrorAction SilentlyContinue) { return $false }
        } catch { return $false }
    }
    foreach ($evidence in @($Game.VrInstallEvidence)) {
        if (-not $evidence) { continue }
        # Presence describes the publisher runtime. Ownership and version
        # receipts describe our transaction, and may be absent from a valid
        # older or independently installed mod. Strict transaction callers
        # retain their complete evidence contract; route/build pins are not
        # relaxed here.
        if (-not $Strict) {
            $publisherEvidence=@(([string]$evidence -split '\|') | Where-Object { $_ -and $_ -notmatch '(?i)(^|[\\/])(?:\.pcvrhub(?:_[^\\/]+)?_version|\.pcvrhub\.install\.json|\.pcvrhub_[^\\/]+_ownership\.(?:csv|json))$' })
            if (-not $publisherEvidence.Count) { continue }
            $evidence=$publisherEvidence -join '|'
        }
        try {
              $evidenceFound=$false
              foreach($alternative in @(([string]$evidence) -split '\|' | ForEach-Object {$_.Trim()} | Where-Object {$_})) {
                  if([IO.Path]::IsPathRooted($alternative) -or $alternative -match '(^|[\\/])\.\.([\\/]|$)'){return $false}
                  if(Test-Path -LiteralPath (Join-Path $Root $alternative) -PathType Leaf -ErrorAction SilentlyContinue){if($Game._ExternalVrProbe -and [IO.Path]::GetExtension($alternative) -in @('.dll','.exe','.asi','.jar','.pck') -and ([IO.FileInfo]([IO.Path]::Combine($Root,$alternative))).Length -eq 0){continue};$evidenceFound=$true;break}
              }
              if(-not $evidenceFound){return $false}
        } catch { return $false }
    }
    if($Game.VrInstallLocalAppDataEvidence){
        $localRoot=$env:LOCALAPPDATA
        if($env:PCVR_HUB_TEST_MODE -eq '1' -and $env:PCVR_HUB_TEST_LOCALAPPDATA){$localRoot=$env:PCVR_HUB_TEST_LOCALAPPDATA}
        if($global:HubFileSystemLabRoot -and -not($env:PCVR_HUB_TEST_MODE -eq '1' -and $env:PCVR_HUB_TEST_LOCALAPPDATA)){return $false}
        if(-not $localRoot){return $false}
        foreach($relative in @($Game.VrInstallLocalAppDataEvidence)){
            if(-not $Strict -and [string]$relative -match '(?i)(^|[\\/])(?:\.pcvrhub(?:_[^\\/]+)?_version|\.pcvrhub\.install\.json|\.pcvrhub_[^\\/]+_ownership\.(?:csv|json))$'){continue}
            if(-not $relative -or [IO.Path]::IsPathRooted([string]$relative) -or [string]$relative -match '(^|[\/])\.\.([\/]|$)'){return $false}
            try{if(-not(Test-Path -LiteralPath (Join-Path $localRoot ([string]$relative)) -PathType Leaf -ErrorAction SilentlyContinue)){return $false}}catch{return $false}
        }
    }
    if($Game.VrInstallRoamingAppDataEvidence){
        if($global:HubFileSystemLabRoot -and $env:PCVR_HUB_TEST_MODE -ne '1'){return $false}
        if(-not $env:APPDATA){return $false}
        foreach($relative in @($Game.VrInstallRoamingAppDataEvidence)){
            if(-not $Strict -and [string]$relative -match '(?i)(^|[\\/])(?:\.pcvrhub(?:_[^\\/]+)?_version|\.pcvrhub\.install\.json|\.pcvrhub_[^\\/]+_ownership\.(?:csv|json))$'){continue}
            if(-not $relative -or [IO.Path]::IsPathRooted([string]$relative) -or [string]$relative -match '(^|[\\/])\.\.([\\/]|$)'){return $false}
            if(-not(Test-Path -LiteralPath (Join-Path $env:APPDATA ([string]$relative)) -PathType Leaf -ErrorAction SilentlyContinue)){return $false}
        }
        if($Game.Id -eq 'balatro-vr'){
            $libraries=@(Get-ChildItem -LiteralPath (Join-Path $env:APPDATA 'Balatro\Mods') -Directory -ErrorAction SilentlyContinue|Where-Object{(Test-Path -LiteralPath (Join-Path $_.FullName 'version.lua')) -and (Test-Path -LiteralPath (Join-Path $_.FullName 'src\core.lua'))})
            if($libraries.Count -ne 1){return $false}
            $smVersion=[IO.File]::ReadAllText((Join-Path $libraries[0].FullName 'version.lua'))
            if($smVersion -notmatch '(\d+\.\d+\.\d+)' -or [version]$Matches[1] -lt [version]'26.1002.0'){return $false}
        }
    }
    if($Game.Id -eq 'dead-space-2-vr'){
        $required=Join-Path $Root '.pcvrhub_deadspace2_marker_required.txt'
        if(-not(Test-Path -LiteralPath $required -PathType Leaf)){
            # This records the installer's compatibility decision, not the
            # existence of the publisher VR runtime. Discovery can adopt a
            # working copy without it; strict transaction checks still demand
            # the decision that the installer promised to write.
            if($Game._ExternalVrProbe -or -not $Strict){return $true};return $false
        }
        $markerFlag=[IO.File]::ReadAllText($required).Trim()
        if($markerFlag -notin @('0','1')){return $false}
        if($markerFlag -eq '1'){
            if(-not(Test-Path -LiteralPath (Join-Path $Root 'dinput8.dll')) -or -not(Test-Path -LiteralPath (Join-Path $Root 'MarkerPatch.ini'))){return $false}
            $settings=[IO.File]::ReadAllText((Join-Path $Root 'MarkerPatch.ini'))
            $sections=@{Fixes=@('FixSuitChangeTiming','FixHazardSuitIcon');Input=@('RawMouseInput','AutoHideMouseCursor');Graphics=@('ImprovedAntiAliasingMode');General=@('AchievementSupport')}
            foreach($section in $sections.Keys){
                $block=[regex]::Match($settings,('(?ims)^\s*\['+[regex]::Escape($section)+'\][^\r\n]*(?:\r?\n)(.*?)(?=^\s*\[|\z)'))
                if(-not $block.Success){return $false}
                foreach($setting in $sections[$section]){if($block.Groups[1].Value -notmatch ('(?im)^\s*'+$setting+'\s*=\s*0\s*(?:[;#].*)?$')){return $false}}
            }
        }
    }
    # PyInstaller settings apps need their adjacent Python runtime. The DLL
    # version may change with a publisher update, so prove the filename shape
    # inside the configured directory instead of pinning python310.dll.
    if ($Game.VrInstallPythonRuntimeDir) {
        try {
            $runtimeDir = Join-Path $Root ([string]$Game.VrInstallPythonRuntimeDir)
            if (-not (Test-Path -LiteralPath $runtimeDir -PathType Container -ErrorAction SilentlyContinue)) { return $false }
            $pythonDll = @(Get-ChildItem -LiteralPath $runtimeDir -Filter 'python*.dll' -File -ErrorAction SilentlyContinue |
                           Where-Object { $_.Name -match '^python[0-9]+\.dll$' } | Select-Object -First 1)
            if ($pythonDll.Count -eq 0) { return $false }
        } catch { return $false }
    }
    # Some installers expose two structurally different routes under one tile.
    # VrInstallEvidenceRoutes is an OR-list: every Files item of one route must
    # exist, and all SameChild leaf names of that route must coexist inside one
    # descendant directory. This prevents the direct and loader payloads from
    # being mixed into a false positive while keeping their evidence separate.
    $routes = @($Game.VrInstallEvidenceRoutes | Where-Object { $_ })
    if ($routes.Count -gt 0) {
        $routeMatched = $false
        foreach ($route in $routes) {
            $filesPresent = $true
            foreach ($file in @(@($route.Base) + @($route.Files) | Where-Object { $_ })) {
                if ([IO.Path]::IsPathRooted([string]$file) -or [string]$file -match '(^|[\\/])\.\.([\\/]|$)') { $filesPresent = $false; break }
                try {
                    if (-not (Test-Path -LiteralPath (Join-Path $Root ([string]$file)) -PathType Leaf -ErrorAction SilentlyContinue)) {
                        $filesPresent = $false
                        break
                    }
                } catch { $filesPresent = $false; break }
            }
            foreach ($absent in @($route.Absent | Where-Object { $_ })) {
                if ([IO.Path]::IsPathRooted([string]$absent) -or [string]$absent -match '(^|[\\/])\.\.([\\/]|$)' -or
                    (Test-Path -LiteralPath (Join-Path $Root ([string]$absent)) -PathType Leaf -ErrorAction SilentlyContinue)) { $filesPresent = $false; break }
            }
            if (-not $filesPresent) { continue }
            $sameChild = @($route.SameChild | Where-Object { $_ })
            if ($sameChild.Count -gt 0) {
                $sameChildMatched = $false
                foreach ($directory in @(Get-ChildItem -LiteralPath $Root -Directory -Recurse -ErrorAction SilentlyContinue)) {
                    $allPresent = $true
                    foreach ($leaf in $sameChild) {
                        if ([IO.Path]::GetFileName([string]$leaf) -ne [string]$leaf -or
                            -not (Test-Path -LiteralPath (Join-Path $directory.FullName ([string]$leaf)) -PathType Leaf -ErrorAction SilentlyContinue)) {
                            $allPresent = $false
                            break
                        }
                    }
                    if ($allPresent) { $sameChildMatched = $true; break }
                }
                if (-not $sameChildMatched) { continue }
            }
            $routeMatched = $true
            break
        }
        if (-not $routeMatched) { return $false }
    }
    $sameChildFiles = @($Game.VrInstallEvidenceSameChild | Where-Object { $_ })
    if ($sameChildFiles.Count -gt 0) {
        $matchedDirectory = $false
        foreach ($directory in @(Get-ChildItem -LiteralPath $Root -Directory -Recurse -ErrorAction SilentlyContinue)) {
            $allPresent = $true
            foreach ($leaf in $sameChildFiles) {
                if ([IO.Path]::GetFileName([string]$leaf) -ne [string]$leaf -or
                    -not (Test-Path -LiteralPath (Join-Path $directory.FullName ([string]$leaf)) -PathType Leaf -ErrorAction SilentlyContinue)) {
                    $allPresent = $false
                    break
                }
            }
            if ($allPresent) { $matchedDirectory = $true; break }
        }
        if (-not $matchedDirectory) { return $false }
    }
    if ($Game.Id -eq 'project-zomboid-vr') {
        $evidenceCore=if($script:scriptDir){[string]$script:scriptDir}elseif($global:scriptDir){[string]$global:scriptDir}else{Split-Path -Parent $PSScriptRoot}
        . ([IO.Path]::Combine($evidenceCore,'ProjectZomboidVR','PZEvidence.ps1'))
        if (-not (Get-PZVRExternalEvidence -GameRoot $Root)) { return $false }
    }
    return $true
}
# ---------------------------------------------------------------
#  Test-OnlineVersionIsNewer
# ---------------------------------------------------------------
#  !!! 2026-08-20: A TILE MAY ONLY REPORT AN UPDATE WHEN THE
#  !!! ONLINE BUILD IS GENUINELY NEWER.
#  Update detection used to test for INEQUALITY. As soon as the
#  installed build was NEWER than the source being queried, the
#  tile showed a permanent update that did not exist.
#  That is exactly what happened to PEAK VR: the installer now
#  fetches PeakVR from GitHub (1.4.1) while the check runs
#  against Thunderstore (1.4.0) - unequal, so an update badge
#  forever.
#
#  Returns $true ONLY when online is genuinely greater. Equal,
#  "installed is ahead", and anything that cannot be read as a
#  number sequence all return $false - better no badge than a
#  false one nobody can get rid of.
#  When the numeric parts are equal, the remainder decides: a
#  date stamp like 2026-08-01 against 2026-08-20 has "2026" as
#  its only leading number, so comparing numbers alone would
#  never see the change.
# ---------------------------------------------------------------
function global:Test-OnlineVersionIsNewer {
    param([string]$Installed, [string]$Online,
        [string[]]$SupersededInstalledVersions=@(), [string]$ResetMinimumVersion='')

    # SIX CHECKS, in order, and each one can settle it (2026-08-20).
    # Rebuilt because the tile kept nagging: the old version treated ANY
    # difference after the numbers as "newer", so a marker of "1.3.19"
    # against a tag of "1.3.19-hotfix" reported an update on every scan
    # and no reinstall could ever clear it.
    # The guiding rule: WHEN IN DOUBT, REPORT NO UPDATE. A missed update
    # is a small annoyance the next release fixes; a badge that cannot
    # be cleared destroys trust in every badge on the page.

    # 1. Normalise: trim, drop a leading v, fold case, and treat the
    #    common separators as equal so "1.3.19_beta" and "1.3.19-beta"
    #    are the same string.
    $a = ([string]$Installed).Trim() -replace '^[vV]', ''
    $b = ([string]$Online).Trim()    -replace '^[vV]', ''
    if (-not $a -or -not $b) { return $false }
    $an = ($a.ToLowerInvariant() -replace '[_\s]', '-')
    $bn = ($b.ToLowerInvariant() -replace '[_\s]', '-')

    # 2. Identical after normalising - nothing to do. This is the check
    #    that has to survive: it is what makes an install clear a badge.
    if ($an -eq $bn) { return $false }

    # A publisher may explicitly replace an early, incorrectly numbered
    # release with a lower number. Only catalogued old versions opt in;
    # ordinary games, equal versions and releases below the reset floor
    # keep the normal ordering. Never rewrite the actual installed receipt.
    if ($ResetMinimumVersion -and $bn -match '^\d+(\.\d+)+$') {
        $resetFloor = $ResetMinimumVersion.Trim() -replace '^[vV]', ''
        $superseded = @($SupersededInstalledVersions | ForEach-Object {
            ([string]$_).Trim().ToLowerInvariant() -replace '^v', ''
        })
        # A last-known tag from before the publisher reset must not become
        # an apparent upgrade after installing its lower-numbered replacement.
        if ($bn -in $superseded) { return $false }
        if ($an -in $superseded -and $resetFloor -match '^\d+(\.\d+)+$') {
            if ($bn -eq $resetFloor -or
                (Test-OnlineVersionIsNewer -Installed $resetFloor -Online $bn)) { return $true }
        }
    }

    # 3. Date stamps (2026-08-20 or 20260820) compare as dates, never as
    #    version numbers - "2026" alone would otherwise look equal.
    # Publishers also prefix dates (experimental-2026-10-02) and may issue
    # a same-day patch (experimental-2026-10-02.1). Comparing only the first
    # numeric component would miss that patch and can misread the day as a
    # suffix rank. Keep the complete date and its patch together.
    $reDate = '(?<!\d)(\d{4})[-.]?(\d{2})[-.]?(\d{2})(?:\.(\d+))?(?!\d)'
    $ma = [regex]::Match($an, $reDate)
    $mb = [regex]::Match($bn, $reDate)
    if ($ma.Success -and $mb.Success) {
        $da = [int]("$($ma.Groups[1].Value)$($ma.Groups[2].Value)$($ma.Groups[3].Value)")
        $db = [int]("$($mb.Groups[1].Value)$($mb.Groups[2].Value)$($mb.Groups[3].Value)")
        if ($db -ne $da) { return ($db -gt $da) }
        $patchA = if ($ma.Groups[4].Success) { [int]$ma.Groups[4].Value } else { 0 }
        $patchB = if ($mb.Groups[4].Success) { [int]$mb.Groups[4].Value } else { 0 }
        if ($patchB -ne $patchA) { return ($patchB -gt $patchA) }
        $an = $an.Remove($ma.Index, $ma.Length)
        $bn = $bn.Remove($mb.Index, $mb.Length)
        # Same date and patch - retain any remaining prerelease rank.
    } else {
        # 4. Numeric parts, component by component. Missing components
        #    count as 0, so "1.4" and "1.4.0" are equal.
        $maNumber = [regex]::Match($an, '^\d+(\.\d+)*')
        $mbNumber = [regex]::Match($bn, '^\d+(\.\d+)*')
        # TAGS THAT DO NOT START WITH A DIGIT still carry their number
        # further in: "alpha-0.7", "beta-2.1", "release-1.4". Looking
        # only at the start would call those uncomparable and silently
        # swallow every update on such a repo - Red Faction publishes
        # exactly this shape (alpha-0.1 ... alpha-0.7, then 0.8, 0.9).
        if (-not $maNumber.Success) { $maNumber = [regex]::Match($an, '\d+(\.\d+)+|\d+') }
        if (-not $mbNumber.Success) { $mbNumber = [regex]::Match($bn, '\d+(\.\d+)+|\d+') }
        $na = $maNumber.Value
        $nb = $mbNumber.Value
        if (-not $na -or -not $nb) {
            # Genuinely no digits anywhere on one side.
            return $false
        }
        $pa = @($na -split '\.' | ForEach-Object { [int]$_ })
        $pb = @($nb -split '\.' | ForEach-Object { [int]$_ })
        $n = [Math]::Max($pa.Count, $pb.Count)
        for ($i = 0; $i -lt $n; $i++) {
            $x = if ($i -lt $pa.Count) { $pa[$i] } else { 0 }
            $y = if ($i -lt $pb.Count) { $pb[$i] } else { 0 }
            if ($y -gt $x) { return $true }
            if ($y -lt $x) { return $false }
        }
        # Remove the matched numeric part at its ACTUAL position. Substring
        # by length only worked when the number started at index zero; for
        # alpha-1.0/beta-1.0 it accidentally discarded "alp"/"bet" and
        # made their release-channel rank impossible to recognise.
        $an = $an.Remove($maNumber.Index, $maNumber.Length)
        $bn = $bn.Remove($mbNumber.Index, $mbNumber.Length)
    }

    # 5. Numbers equal - now the pre-release suffix decides, by RANK and
    #    not by mere difference. A finished release outranks rc, rc
    #    outranks beta, beta outranks alpha.
    $rank = {
        param($t)
        if ($t -match 'alpha')            { return 1 }
        if ($t -match 'beta')             { return 2 }
        if ($t -match '(^|[-.])rc[\d-]*') { return 3 }
        if ($t -match 'pre')              { return 2 }
        if (-not $t.Trim('-.')) { return 5 }   # nothing left = final
        # UNKNOWN SUFFIX RANKS WITH "final", NOT BELOW IT. "1.3.19-hotfix"
        # may well be newer than "1.3.19" - we cannot know - so neither
        # direction may claim an update. Ranking it lower made the swap
        # back to the plain tag look like one.
        return 5
    }
    $ra = & $rank $an
    $rb = & $rank $bn
    if ($rb -ne $ra) { return ($rb -gt $ra) }

    # 6. SAME RANK - then a NUMBER inside the suffix still decides.
    #    "beta.5" against "beta.8" is a real update, and missing it is
    #    not caution, it is a hole: some projects publish ONLY
    #    prereleases (F.E.A.R. VR ships v1.0.0-beta.N and nothing else),
    #    so without this every single update there would go unnoticed.
    $da = [regex]::Match($an, '(\d+)\s*$')
    $db = [regex]::Match($bn, '(\d+)\s*$')
    if ($da.Success -and $db.Success) {
        $ia = [int]$da.Groups[1].Value
        $ib = [int]$db.Groups[1].Value
        if ($ib -ne $ia) { return ($ib -gt $ia) }
    }

    # 7. Same rank, no number to separate them - e.g. "1.3.19-hotfix"
    #    against "1.3.19-patch". There is no honest ordering between
    #    those, so NO update is reported. This is the case that used to
    #    nag forever, and silence is the right answer: the next real
    #    version bump raises the badge through check 3 or 4.
    return $false
}
