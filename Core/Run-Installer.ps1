# ============================================================
#  PCVR Mods Installer Hub - installer log wrapper
# ============================================================
# Runs a single installer with its console output captured to
#   Core\Logs\<Title>-<timestamp>.log
# so a failed install can be attached to a GitHub bug report.
#
# Launched via Start-Process by Start-LoggedInstaller (Helpers.ps1); it is
# never started by hand. The installer's core .ps1 runs in a child PowerShell
# runspace attached to this console host. That preserves Write-Host colours and
# interactive prompts, while containing old cores that finish with `exit` so
# the wrapper can always finalize evidence and show its recovery screen.
param(
    [string]$Title      = "Installer",
    [string]$Kind       = "Bat",     # Bat | LukeRoss | Ref
    [string]$BatPath    = "",
    [string]$Ps1Path    = "",
    [string]$GameTitle  = "",
    [string]$GameFolder = "",
    [string]$GameExe    = "",
    [string]$GameId     = "",
    [string]$LogsDir    = "",
    [string]$LogPath    = "",
    [string]$StatusPath = "",
    [string]$VersionPath = "",
    [string]$VersionPathB = "",
    [string]$VersionPathC = "",
    [string]$InstallPath = "",
    [string]$InstallerChoice = "",
    [string]$ExpectedInstalledVersion = "",
    [string]$InstallerScript = "",
    [switch]$RequireVersionEvidence,
    [switch]$NoProcessExit
)

$ErrorActionPreference = 'Continue'
$wrapperDir = Split-Path -Parent $PSCommandPath
if (-not $LogsDir) { $LogsDir = Join-Path $wrapperDir 'Logs' }
$script:logsDir = $LogsDir

function Get-InstallerLogHeader {
    return @(
        '=== PCVR Mods Installer Hub - Installer Log ===',
        "Title:      $Title",
        "Installer ID: $GameId",
        "Date:       $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
        "Windows:    $([Environment]::OSVersion.VersionString)",
        "PowerShell: $($PSVersionTable.PSVersion) ($($PSVersionTable.PSEdition))",
        '================================================'
    )
}

function ConvertTo-PrivacySafeInstallerLogText {
    param([string]$Text)
    if ($null -eq $Text) { return '' }
    $safeText = [string]$Text
    # Installer paths are useful, but a Windows profile name and machine name
    # are not. Replace only known local identity roots; game and mod paths
    # outside the profile remain visible for diagnosis.
    $replacements = @(
        # GitHub token from Options & help > Accounts: never in a log.
        @($env:PCVR_GITHUB_TOKEN, '%PCVR_GITHUB_TOKEN%'),
        @($env:LOCALAPPDATA, '%LOCALAPPDATA%'),
        @($env:APPDATA, '%APPDATA%'),
        @($env:TEMP, '%TEMP%'),
        @($env:USERPROFILE, '%USERPROFILE%'),
        @($env:COMPUTERNAME, '%COMPUTERNAME%')
    )
    foreach ($pair in $replacements) {
        $value = [string]$pair[0]
        if ([string]::IsNullOrWhiteSpace($value)) { continue }
        $safeText = [regex]::Replace($safeText, [regex]::Escape($value), [string]$pair[1], [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    }
    return $safeText
}


function New-InstallerLog {
    param([int]$Attempt)
    $safe = ($Title -replace '[\\/:*?"<>|\x00-\x1F]', '').Trim()
    if (-not $safe) { $safe = 'Installer' }
    if ($safe.Length -gt 100) { $safe = $safe.Substring(0,100) }
    $stamp = (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss-fff') + "-try$Attempt"
    $name = "$safe-$stamp.log"
    $fallback = [IO.Path]::Combine([IO.Path]::GetTempPath(),'PCVR Mods Installer Hub','Logs')
    $preferred = if ($LogPath) { $LogPath } else { Join-Path $script:logsDir $name }
    foreach ($candidate in @($preferred,(Join-Path $fallback $name)) | Select-Object -Unique) {
        try {
            $file = [IO.Path]::GetFullPath($candidate)
            $parent = [IO.Path]::GetDirectoryName($file)
            [void][IO.Directory]::CreateDirectory($parent)
            $header = (Get-InstallerLogHeader) -join [Environment]::NewLine
            [IO.File]::WriteAllText($file,$header + [Environment]::NewLine,[Text.UTF8Encoding]::new($true))
            $script:logsDir = $parent
            return $file
        } catch {}
    }
    Write-Warning "Could not create an installer log in '$LogsDir' or '$fallback'. You can still copy the installer output."
    return ''
}

function Write-InstallerLogLine {
    param([string]$Text)
    if (-not $log) { return }
    try {
        [IO.File]::AppendAllText($log,(ConvertTo-PrivacySafeInstallerLogText $Text) + [Environment]::NewLine,[Text.UTF8Encoding]::new($false))
    } catch {
        Write-Warning "Could not write to the installer log: $log"
    }
}

$log = New-InstallerLog -Attempt 1
$installerStarted = [DateTime]::UtcNow
$oldReportRun = $env:PCVR_HUB_REPORT_RUN
$oldReportWritten = $env:PCVR_HUB_REPORT_WRITTEN
$env:PCVR_HUB_REPORT_RUN = [Guid]::NewGuid().ToString('N')
$env:PCVR_HUB_REPORT_WRITTEN = ''
$sessionFailure = ''
$exitForReport = 1
$testReportModule = Join-Path $wrapperDir 'Modules\InstallerTestReport.ps1'
$showStartupLog = $false
if ($GameId -and [IO.File]::Exists($testReportModule)) {
    try {
        . $testReportModule
        $showStartupLog = Test-PCVRUntestedInstaller -InstallerId $GameId
    } catch { Write-Verbose $_.Exception.Message }
}

function Save-WrapperTestReport {
    param([string]$Outcome,[string]$Message)
    if (-not $log -or -not $GameId -or $env:PCVR_HUB_REPORT_WRITTEN -or
        -not [IO.File]::Exists($testReportModule)) { return }
    try {
        . $testReportModule
        if (-not (Test-PCVRUntestedInstaller -InstallerId $GameId)) { return }
        $receipt = if ($publishedStatusPath -and [IO.File]::Exists($publishedStatusPath)) {
            [IO.File]::ReadAllText($publishedStatusPath) | ConvertFrom-Json
        }
        $version = @($receipt.versionValue,$receipt.versionBValue,$receipt.versionCValue | Where-Object { $_ } | Select-Object -First 1)
        $destination = Join-Path ([IO.Path]::GetDirectoryName($log)) 'Untested'
        $hubVersion = try { [IO.File]::ReadAllText((Join-Path $wrapperDir 'version.txt')).Trim() } catch { 'unknown' }
        $session = [pscustomobject]@{
            InstallerId=$GameId; GameTitle=$Title; ModName=''; FileStem=''
            GameDir=[string]$receipt.installedPath; Route=[string]$receipt.route; ModVersion=''
            HubVersion=$hubVersion; StartedUtc=$installerStarted; Targets=@()
            TranscriptPath=$log; OwnTranscript=$false; KeepTranscript=$true
            Completed=$false; ReportPath=''; LogNotice=''; ReportFolder=$destination
        }
        $report = Complete-PCVRInstallerTestReport -Session $session -Outcome $Outcome -FailureMessage $Message -ModVersion ($version -join '')
        Write-InstallerLogLine ("[WRAPPER] Test result: $report")
    } catch {
        Write-InstallerLogLine ("[WRAPPER] Could not save the test result: " + $_.Exception.Message)
    }
}
if ($log) {
    try {
        Get-ChildItem -LiteralPath $logsDir -Filter '*.log' -File -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -Skip 30 |
            Where-Object { $_.FullName -ne $log } | ForEach-Object {
                Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue
            }
    } catch {}
}

$installerLockKey = if ([IO.Path]::DirectorySeparatorChar -eq '/') { 'user_' + [Environment]::UserName } else { [Security.Principal.WindowsIdentity]::GetCurrent().User.Value }
if ($env:PCVR_HUB_TEST_MODE -eq '1' -and $env:PCVR_HUB_TEST_LOCALAPPDATA) {
    $testRoot = [IO.Path]::GetFullPath($env:PCVR_HUB_TEST_LOCALAPPDATA).TrimEnd('\','/').ToUpperInvariant()
    $hash = [Security.Cryptography.SHA256]::Create()
    try { $installerLockKey += '_' + [BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($testRoot))) }
    finally { $hash.Dispose() }
}
if ($PSVersionTable.PSEdition -eq 'Core' -and $IsLinux) {
    # Linux only: dot-file markers are hidden to Get-Item/Get-ChildItem/Remove-Item
    # unless -Force is given. Windows PowerShell 5.1 does not define $IsLinux.
    foreach ($cmdlet in @('Get-Item', 'Get-ChildItem', 'Remove-Item')) {
        $global:PSDefaultParameterValues["${cmdlet}:Force"] = $true
    }
}
$installerLock = [Threading.Mutex]::new($false, ('Local\PCVRModsHub_Installer_' + $installerLockKey))
$installerLockHeld = $false
function ConvertTo-PCVRInstallerIOPath {
    param([string]$Path)
    if(-not $Path){return $Path}
    $absolute=[IO.Path]::GetFullPath($Path)
    if([IO.Path]::DirectorySeparatorChar -eq '\' -and -not $absolute.StartsWith('\\?\')){
        if($absolute.StartsWith('\\')){return '\\?\UNC\'+$absolute.Substring(2)}
        return '\\?\'+$absolute
    }
    return $absolute
}

$privateStatusPath = ''
try {
    try { $installerLockHeld = $installerLock.WaitOne(0) }
    catch [Threading.AbandonedMutexException] { $installerLockHeld = $true }
    if (-not $installerLockHeld) {
        $exitForReport = 73
        $sessionFailure = 'Another Hub installer is running.'
        Write-InstallerLogLine '[WRAPPER] Another Hub installer is running (exit 73).'
        Write-Host 'Another Hub installer is running. Finish or close it before starting this one.' -ForegroundColor Yellow
        if (-not $NoProcessExit) { exit 73 }
        $global:LASTEXITCODE = 73
        return
    }

# Only the wrapper can see the in-flight receipt. Scans and other Hub windows
# read the normal path after the child returns from its last prompt.
$publishedStatusPath = $StatusPath
if ($publishedStatusPath) {
    $publishedStatusPath = ConvertTo-PCVRInstallerIOPath $publishedStatusPath
    $privateStatusPath = ConvertTo-PCVRInstallerIOPath ([IO.Path]::Combine([IO.Path]::GetDirectoryName($publishedStatusPath), ('install_.active-' + [Guid]::NewGuid().ToString('N') + '.json')))
    $StatusPath = $privateStatusPath
    if ([IO.File]::Exists($publishedStatusPath)) { [IO.File]::Delete($publishedStatusPath) }
}
$recoveryModule = Join-Path (Split-Path -Parent $PSCommandPath) 'Modules\InstallerRecovery.ps1'
if (-not (Test-Path -LiteralPath $recoveryModule -PathType Leaf)) {
    if ($log -and $showStartupLog) { Write-Host "  Installer log: $log" -ForegroundColor Gray }
    throw "Universal installer recovery module is missing: $recoveryModule"
}
. $recoveryModule

# The wrapper is its own process. Redirect only this installer's scratch files
# when the inherited TEMP drive is nearly full or unwritable. Installer cores,
# native tools and .NET GetTempPath() then share the same writable session.
$oldInstallerTemp = $env:TEMP
$oldInstallerTmp = $env:TMP
$installerTempSession = ''
$installerTempNote = ''
$primaryInstallerTemp = if ($env:TEMP) { $env:TEMP } else { [IO.Path]::GetTempPath() }
$downloadsInstallerTemp = Get-PCVRDownloadsFolder
$tempChoice = Select-PCVRInstallerTempBase -PrimaryPath $primaryInstallerTemp -DownloadsPath $downloadsInstallerTemp
if ($tempChoice.NeedsFallback) {
    while (-not $installerTempSession) {
        if (-not $tempChoice.BasePath) {
            Write-Host ''
            Write-Host ('  ' + $tempChoice.Reason) -ForegroundColor Yellow
            Write-Host '  The registered Downloads folder cannot provide a usable alternate drive.' -ForegroundColor Yellow
            Write-Host '  Choose an existing folder on a drive with at least 512 MB free.' -ForegroundColor White
            $manualTemp = ConvertTo-PCVRCanonicalUserPath (Read-Host '  Alternate temporary folder')
            if (-not $manualTemp) { continue }
            try {
                $tempChoice = Select-PCVRInstallerTempBase -PrimaryPath $primaryInstallerTemp -DownloadsPath $manualTemp
            } catch { Write-Host ('  That folder cannot be used: ' + $_.Exception.Message) -ForegroundColor Yellow }
            if (-not $tempChoice.BasePath) { continue }
        }
        try { $installerTempSession = New-PCVRInstallerTempSession -BasePath $tempChoice.BasePath }
        catch {
            Write-Host ('  Cannot create temporary work folder: ' + $_.Exception.Message) -ForegroundColor Yellow
            $tempChoice.BasePath = ''
        }
    }
    $env:TEMP = $installerTempSession
    $env:TMP = $installerTempSession
    $installerTempNote = '  Temporary installer files use: ' + $installerTempSession
}
# Whether THIS wrapper process is already elevated. Set when the
# RequiresAdmin path (Start-LoggedInstaller) relaunched us via RunAs - in
# that case a self-elevating installer .bat can run its core in-process here
# instead of spawning a second elevated window.
$wrapperIsAdmin = $false
try { $wrapperIsAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) } catch {}
try { [Console]::Title = "$Title - Installer" } catch {}

# This wrapper runs inside a fresh powershell.exe window, whose default
# background is the classic PowerShell blue. Force the standard installer
# look (black background, cyan text - same as the START_INSTALLER.bat
# 'color 0B') so logged installs match the non-logged ones. The installer
# cores now run in-process (see below), so the per-bat 'color' no longer
# executes when launched from the Hub - this is what sets the look.
$wrapperExitCode = 0
$oldInstallStatusPath = $env:PCVR_HUB_INSTALL_STATUS_PATH
$oldInstallRunId = $env:PCVR_HUB_INSTALL_RUN_ID
$oldHubGameId = $env:PCVR_HUB_GAME_ID
$oldRecoveryInput = $env:PCVR_HUB_RECOVERY_INPUT
$oldRecoveryPage = $env:PCVR_HUB_RECOVERY_PAGE
Remove-Item Env:PCVR_HUB_RECOVERY_INPUT -ErrorAction SilentlyContinue
Remove-Item Env:PCVR_HUB_RECOVERY_PAGE -ErrorAction SilentlyContinue
if (-not [string]::IsNullOrWhiteSpace($GameId)) { $env:PCVR_HUB_GAME_ID = $GameId }
if (-not [string]::IsNullOrWhiteSpace($StatusPath)) {
    $env:PCVR_HUB_INSTALL_STATUS_PATH = $StatusPath
    $env:PCVR_HUB_INSTALL_RUN_ID = [Guid]::NewGuid().ToString('N')
}
$installerAttempt = 0
:InstallerRun while ($true) {
$installerAttempt++
if (-not [string]::IsNullOrWhiteSpace($StatusPath)) { $env:PCVR_HUB_INSTALL_RUN_ID = [Guid]::NewGuid().ToString('N') }
$wrapperExitCode = 0
try {
    $rawUI = $Host.UI.RawUI
    $rawUI.BackgroundColor = 'Black'
    $rawUI.ForegroundColor = 'Cyan'
    Clear-Host
} catch {}
if ($installerTempNote) {
    Write-Host ('  ' + $tempChoice.Reason) -ForegroundColor Yellow
    Write-Host $installerTempNote -ForegroundColor Cyan
    Write-InstallerLogLine $installerTempNote
    Write-Host '  The installer may need more free space for large downloads and extraction.' -ForegroundColor Gray
    Write-Host ''
}

if ($installerAttempt -gt 1 -and -not $LogPath) {
    $log = New-InstallerLog -Attempt $installerAttempt
}
if ($log -and $showStartupLog) { Write-Host "  Installer log: $log" -ForegroundColor Gray }
Write-InstallerLogLine "[WRAPPER] Attempt $installerAttempt"
$logPrefix = if ($log) { try { [IO.File]::ReadAllText($log) } catch { '' } } else { '' }

# Resolve the installer's core .ps1 so we can run it IN-PROCESS, in this
# wrapper's own console. This is what brings the text colors back: piping a
# child through "2>&1 | Tee-Object" makes PowerShell drop every Write-Host
# color (redirected output becomes plain text) - that is why the installers
# went monochrome. Running the core in-process keeps a real console (colors
# intact). A temporary child transcript makes output visible in the log while
# the installer is still open; completion immediately rewrites that transcript
# into one concise, privacy-safe copy of the captured installer output.
# Calling a .ps1 with "&" runs it in its own child scope AND sets that
# script's own $PSScriptRoot, so its relative paths keep working and nothing
# leaks into this wrapper.
$coreScript = $null
$coreArgs   = @{}
if (-not [string]::IsNullOrWhiteSpace($InstallerScript)) {
    $coreScript = if ([IO.Path]::IsPathRooted($InstallerScript)) { $InstallerScript } else { Join-Path $wrapperDir $InstallerScript }
} else { switch ($Kind) {
    "LukeRoss" { $coreScript = $BatPath; $coreArgs = @{ GameTitle = $GameTitle } }
    "Ref"      { $coreScript = $Ps1Path; $coreArgs = @{ GameTitle = $GameTitle; GameFolder = $GameFolder; GameExe = $GameExe } }
    "Direct"   { $coreScript = $BatPath }
    default {
        # Bat kind: normally pull the -File "%~dp0<core>.ps1" the bat launches
        # and run that core in-process (keeps colors + full transcript).
        # EXCEPTION: if the bat manages its own admin elevation (net session /
        # RunAs - e.g. Alien Isolation), leave $coreScript null so the bat runs
        # as-is below. Bypassing it would skip the UAC prompt and the core
        # would just print "needs admin". Such elevated installs can't be
        # transcript-logged across the UAC boundary anyway, so nothing is lost.
        try {
            $batText = Get-Content -LiteralPath $BatPath -Raw -Encoding UTF8 -ErrorAction Stop
            $selfElevates = ($batText -match '(?i)net session|RunAs')
            # Pull the core .ps1 and run it in-process (keeps colors + a full
            # transcript). For a self-elevating bat (e.g. Alien Isolation) only
            # do this when THIS wrapper is ALREADY elevated - i.e. the
            # RequiresAdmin path relaunched us via RunAs - so the core runs here
            # under the transcript. If we are not elevated, leave it to the
            # bat's own RunAs (a fresh, unavoidably unlogged elevated window) so
            # the UAC prompt still appears.
            if ((-not $selfElevates) -or $wrapperIsAdmin) {
                # Some launchers hand an installer core to this wrapper. Do
                # not mistake Run-Installer.ps1 itself for the game installer
                # and recursively start the wrapper without its BatPath.
                $handoff = [regex]::Match($batText, '(?i)-InstallerScript\s+"%~dp0([^"]+\.ps1)"')
                if ($handoff.Success) { $coreScript = Join-Path (Split-Path $BatPath -Parent) $handoff.Groups[1].Value }
                else {
                    $m = [regex]::Match($batText, '(?i)-File\s+"%~dp0([^"]+\.ps1)"')
                    if ($m.Success -and ([IO.Path]::GetFileName($m.Groups[1].Value) -ine 'Run-Installer.ps1')) {
                        $coreScript = Join-Path (Split-Path $BatPath -Parent) $m.Groups[1].Value
                    }
                    # 32 of the bats build the path in a variable first
                    # (set "PS1=%SCRIPT_DIR%X-core.ps1" ... -File "%PS1%"),
                    # which the pattern above cannot see. Those installers ran
                    # fine, but OUTSIDE this wrapper: no full transcript and no
                    # .update_ok marker, so a mod that had just been updated
                    # could keep showing "Update available".
                    # So: take any .ps1 NAME the bat mentions and accept the
                    # first one that really sits next to the bat. Works for
                    # both styles and for whatever a future bat invents.
                    if (-not $coreScript) {
                        $batDir = Split-Path $BatPath -Parent
                        foreach ($cand in [regex]::Matches($batText, '(?i)([A-Za-z0-9._-]+\.ps1)')) {
                            if ($cand.Groups[1].Value -ieq 'Run-Installer.ps1') { continue }
                            $try = Join-Path $batDir $cand.Groups[1].Value
                            if (Test-Path -LiteralPath $try) { $coreScript = $try; break }
                        }
                    }
                }
            }
        } catch {}
    }
} }
if ($InstallerChoice) { $coreArgs['Mod'] = $InstallerChoice }
$bootstrapFailure = ''
if (-not [string]::IsNullOrWhiteSpace($InstallerScript) -and (-not $coreScript -or -not (Test-Path -LiteralPath $coreScript -PathType Leaf -ErrorAction SilentlyContinue))) {
    $bootstrapFailure = "The selected installer core is missing: $InstallerScript"
} elseif ([string]::IsNullOrWhiteSpace($InstallerScript) -and ([string]::IsNullOrWhiteSpace($BatPath) -or -not (Test-Path -LiteralPath $BatPath -PathType Leaf -ErrorAction SilentlyContinue))) {
    $bootstrapFailure = "The selected installer entry point is missing: $BatPath"
} elseif ($coreScript -and -not (Test-Path -LiteralPath $coreScript -PathType Leaf -ErrorAction SilentlyContinue)) {
    $bootstrapFailure = "The selected installer core is missing: $coreScript"
}
$entryReplacementMode = [bool]$bootstrapFailure

# Snapshot the exact files the Hub reads before the installer runs.  A
# successful core may write an authoritative downloaded tag; generic older
# installers write no version at all.  The parent must distinguish those
# cases, otherwise its old "clear and reseed" step erases good Forza-style
# markers as soon as they are written.
function Get-MarkerSnapshot {
    param([string]$Path)
    $o = [ordered]@{ Path = $Path; Exists = $false; Ticks = 0; Length = 0; Value = '' }
    $pathIo=ConvertTo-PCVRInstallerIOPath $Path
    if (-not $pathIo -or -not [IO.File]::Exists($pathIo)) { return [pscustomobject]$o }
    try {
        $i = Get-Item -LiteralPath $pathIo -Force -ErrorAction Stop
        $o.Exists = $true
        $o.Ticks = $i.LastWriteTimeUtc.Ticks
        $o.Length = $i.Length
        $o.Value = "" + (Get-Content -LiteralPath $pathIo -Raw -Encoding UTF8 -ErrorAction SilentlyContinue)
    } catch {}
    return [pscustomobject]$o
}

function Test-MarkerChanged {
    param($Before, $After)
    if (-not $Before -or -not $After) { return $false }
    return (($Before.Path -cne $After.Path) -or ($Before.Exists -ne $After.Exists) -or ($Before.Ticks -ne $After.Ticks) -or
            ($Before.Length -ne $After.Length) -or ($Before.Value -cne $After.Value))
}

function ConvertTo-InstallerReceiptVersion {
    param([string]$Value)
    # Set-Content writes a terminal newline on Windows. A text-file delimiter
    # is not part of the version transported to either Hub edition.
    $version = $Value.Trim()
    if (-not $version -or $version.Length -gt 128 -or $version -match '[\r\n{}]' -or $version -notmatch '\d') {
        throw 'The installer wrote an unusable version value. Setup was not marked complete. Check the log and Retry.'
    }
    return $version
}

function Get-RecordedInstallRoot {
    param([string]$Path)
    $pathIo=ConvertTo-PCVRInstallerIOPath $Path
    if (-not $pathIo -or -not [IO.File]::Exists($pathIo)) { return $null }
    try {
        $v = ("" + (Get-Content -LiteralPath $pathIo -Raw -Encoding UTF8 -ErrorAction Stop)).Trim()
        if ($v -and [IO.Directory]::Exists((ConvertTo-PCVRInstallerIOPath $v))) { return $v }
    } catch {}
    return $null
}

# A retry must start with fresh evidence from its own attempt.
if (-not [string]::IsNullOrWhiteSpace($StatusPath) -and (Test-Path -LiteralPath $StatusPath -PathType Leaf)) {
    try { Remove-Item -LiteralPath $StatusPath -Force -ErrorAction Stop } catch {}
}

$beforeVersion  = Get-MarkerSnapshot -Path $VersionPath
$beforeVersionB = Get-MarkerSnapshot -Path $VersionPathB
$beforeVersionC = Get-MarkerSnapshot -Path $VersionPathC
$beforeInstallPath = Get-MarkerSnapshot -Path $InstallPath
$beforeRoot = Get-RecordedInstallRoot -Path $InstallPath
$beforeGameVersion  = Get-MarkerSnapshot -Path $(if ($beforeRoot) { Join-Path $beforeRoot '.pcvrhub_version' } else { '' })
$beforeGameVersionB = Get-MarkerSnapshot -Path $(if ($beforeRoot) { Join-Path $beforeRoot '.pcvrhub_version_b' } else { '' })
$beforeGameVersionC = Get-MarkerSnapshot -Path $(if ($beforeRoot) { Join-Path $beforeRoot '.pcvrhub_version_c' } else { '' })

# Finalize a successful installer from fresh evidence only. This is a function
# because many older installer cores end with `exit 0`. PowerShell executes a
# surrounding finally block before honoring that exit, but code placed after
# the `& $coreScript` call is skipped completely. Keeping the finalizer in the
# finally block below makes both normal returns and successful exit-based cores
# produce the same typed transaction result. A cancel/failure still has no
# freshly changed version/path marker and therefore cannot claim success.
function Write-FreshInstallerSuccessResult {
    try {
        # A governed menu may install Depot while the legacy primary marker
        # still names Current. Its fresh typed transaction identifies the
        # selected root; do not infer that route from the primary marker.
        if ($StatusPath -and (Test-Path -LiteralPath $StatusPath -PathType Leaf)) {
            $governed = Get-Content -LiteralPath $StatusPath -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
            if ($governed.contractId) {
                $version = if ($governed.versionWritten) { [string]$governed.versionValue }
                           elseif ($governed.versionBWritten) { [string]$governed.versionBValue }
                           elseif ($governed.versionCWritten) { [string]$governed.versionCValue }
                           else { '' }
                $stamp = if ($governed.versionWritten) { '.pcvrhub_version' } elseif ($governed.versionBWritten) { '.pcvrhub_version_b' } else { '.pcvrhub_version_c' }
                $root = [string]$governed.installedPath
                if ($governed.outcome -ne 'success' -or
                    (-not (@($governed.evidence) -contains 'payload') -and -not (@($governed.evidence) -contains 'publisher_process' -and $governed.publisherManaged -eq $true -and $null -ne $governed.publisherExitCode -and $governed.publisherExitCode -eq 0)) -or
                    -not $governed.route -or -not $governed.installedPathWritten -or
                    -not $governed.runId -or $governed.runId -ne $env:PCVR_HUB_INSTALL_RUN_ID -or
                    -not $root -or -not $version -or
                    -not (Test-Path -LiteralPath $root -PathType Container)) {
                    throw 'The governed installer receipt does not match this completed run and installed route.'
                }
                $relativeStamp = if ($governed.PSObject.Properties['gameVersionReceipt'] -and $governed.gameVersionReceipt) {
                    [string]$governed.gameVersionReceipt
                } else { $stamp }
                if ([IO.Path]::IsPathRooted($relativeStamp) -or [IO.Path]::GetFileName($relativeStamp) -ne $stamp) {
                    throw 'The governed installer receipt names an invalid version marker.'
                }
                $rootPrefix = [IO.Path]::GetFullPath($root).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
                $stampPath = [IO.Path]::GetFullPath([IO.Path]::Combine($rootPrefix,$relativeStamp))
                if (-not $stampPath.StartsWith($rootPrefix,[StringComparison]::OrdinalIgnoreCase)) {
                    throw 'The governed installer version marker escapes the selected game folder.'
                }
                if (-not [IO.File]::Exists((ConvertTo-PCVRInstallerIOPath $stampPath)) -or
                    [IO.File]::ReadAllText((ConvertTo-PCVRInstallerIOPath $stampPath)).Trim() -cne $version.Trim()) {
                    throw 'The governed installer receipt has no matching exact version in its selected game folder.'
                }
                return
            }
        }
        $afterVersion  = Get-MarkerSnapshot -Path $VersionPath
        $afterVersionB = Get-MarkerSnapshot -Path $VersionPathB
        $afterVersionC = Get-MarkerSnapshot -Path $VersionPathC
        $afterInstallPath = Get-MarkerSnapshot -Path $InstallPath
        $afterRoot = Get-RecordedInstallRoot -Path $InstallPath
        # Linux/pwsh only: installers build roots like "$lib\steamapps\common\X".
        if ([IO.Path]::DirectorySeparatorChar -eq '/' -and $afterRoot) { $afterRoot = ([string]$afterRoot).Replace('\','/') }
        $afterGameVersion  = Get-MarkerSnapshot -Path $(if ($afterRoot) { Join-Path $afterRoot '.pcvrhub_version' } else { '' })
        $afterGameVersionB = Get-MarkerSnapshot -Path $(if ($afterRoot) { Join-Path $afterRoot '.pcvrhub_version_b' } else { '' })
        $afterGameVersionC = Get-MarkerSnapshot -Path $(if ($afterRoot) { Join-Path $afterRoot '.pcvrhub_version_c' } else { '' })
        # A path becoming known is not version evidence. The resulting marker
        # must actually exist and differ from the pre-run snapshot; otherwise a
        # newly written install path could make an absent game-folder marker
        # look like a freshly written version marker.
        $primaryWritten = ($afterVersion.Exists -and (Test-MarkerChanged -Before $beforeVersion -After $afterVersion)) -or
                          ($afterGameVersion.Exists -and (Test-MarkerChanged -Before $beforeGameVersion -After $afterGameVersion))
        $secondaryWritten = ($afterVersionB.Exists -and (Test-MarkerChanged -Before $beforeVersionB -After $afterVersionB)) -or
                            ($afterGameVersionB.Exists -and (Test-MarkerChanged -Before $beforeGameVersionB -After $afterGameVersionB))
        $thirdWritten = ($afterVersionC.Exists -and (Test-MarkerChanged -Before $beforeVersionC -After $afterVersionC)) -or
                        ($afterGameVersionC.Exists -and (Test-MarkerChanged -Before $beforeGameVersionC -After $afterGameVersionC))
        # A normal return is NOT proof of success. Several older cores display
        # [X] and use `return` after a handled failure. Only a freshly written
        # marker is authoritative enough to clear an Update badge.
        $installPathWritten = $afterInstallPath.Exists -and
                              (Test-MarkerChanged -Before $beforeInstallPath -After $afterInstallPath) -and [bool]$afterRoot
        $pinnedVersionReceipt = $false
        if (-not ($primaryWritten -or $secondaryWritten -or $thirdWritten) -and $installPathWritten -and
            -not [string]::IsNullOrWhiteSpace($ExpectedInstalledVersion) -and
            $ExpectedInstalledVersion -match '\d') {
            # Fixed/manual packages have no live publisher identity. Their
            # reviewed catalog version is part of the installer contract and
            # may be committed only after this run produced fresh install-path
            # evidence. Live GitHub/Thunderstore/etc. routes never receive this
            # argument and must write the release they actually downloaded.
            $primaryWritten = $true
            $pinnedVersionReceipt = $true
        }
        $successEvidence = @()
        if ($primaryWritten)     { $successEvidence += $(if ($pinnedVersionReceipt) { 'catalog_pinned_version' } else { 'version' }) }
        if ($secondaryWritten)   { $successEvidence += 'version_b' }
        if ($thirdWritten)       { $successEvidence += 'version_c' }
        if ($installPathWritten) { $successEvidence += 'installed_path' }

        if ($RequireVersionEvidence -and -not ($primaryWritten -or $secondaryWritten -or $thirdWritten)) {
            throw 'This version-tracked installer finished without an exact version receipt. The Hub did not mark the update complete.'
        }
        if ($successEvidence.Count -gt 0) {
            # A governed core has already committed its payload, route and
            # exact version as one transaction. The marker fallback below is
            # for legacy installers only; replacing the governed receipt
            # would discard the stronger installation proof.
            if ($StatusPath -and (Test-Path -LiteralPath $StatusPath -PathType Leaf)) {
                $governed = Get-Content -LiteralPath $StatusPath -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
                if ($governed.contractId) {
                    if ($governed.outcome -ne 'success' -or
                        (-not (@($governed.evidence) -contains 'payload') -and -not (@($governed.evidence) -contains 'publisher_process' -and $governed.publisherManaged -eq $true -and $null -ne $governed.publisherExitCode -and $governed.publisherExitCode -eq 0)) -or
                        -not $governed.route -or
                        -not $governed.installedPathWritten -or
                        -not $governed.runId -or
                        $governed.runId -ne $env:PCVR_HUB_INSTALL_RUN_ID -or
                        -not $afterRoot -or
                        [IO.Path]::GetFullPath([string]$governed.installedPath).TrimEnd('\','/') -ine [IO.Path]::GetFullPath($afterRoot).TrimEnd('\','/')) {
                        throw 'The governed installer receipt does not match this completed run and installed route.'
                    }
                    return
                }
            }
            $okMk = $StatusPath
            if ([string]::IsNullOrWhiteSpace($okMk)) { $okMk = Join-Path (Split-Path $coreScript -Parent) ".update_ok" }
            $okParent = Split-Path -Parent $okMk
            if ($okParent -and -not (Test-Path -LiteralPath $okParent)) { New-Item -ItemType Directory -Path $okParent -Force | Out-Null }
            $status = [ordered]@{
                outcome = 'success'
                completedAt = (Get-Date -Format o)
                evidence = @($successEvidence)
                versionWritten = [bool]$primaryWritten
                versionBWritten = [bool]$secondaryWritten
                versionCWritten = [bool]$thirdWritten
                installedPathWritten = [bool]$installPathWritten
                installedPathConfirmed = $false
                installedPath = [string]$afterRoot
                versionValue = if ($primaryWritten) {
                    if ($pinnedVersionReceipt) { ConvertTo-InstallerReceiptVersion $ExpectedInstalledVersion }
                    elseif ((Test-MarkerChanged -Before $beforeVersion -After $afterVersion) -and $afterVersion.Value) { ConvertTo-InstallerReceiptVersion $afterVersion.Value }
                    elseif ($afterGameVersion.Value) { ConvertTo-InstallerReceiptVersion $afterGameVersion.Value }
                    else { '' }
                } else { '' }
                versionBValue = if ($secondaryWritten) {
                    if ((Test-MarkerChanged -Before $beforeVersionB -After $afterVersionB) -and $afterVersionB.Value) { ConvertTo-InstallerReceiptVersion $afterVersionB.Value }
                    elseif ($afterGameVersionB.Value) { ConvertTo-InstallerReceiptVersion $afterGameVersionB.Value }
                    else { '' }
                } else { '' }
                versionCValue = if ($thirdWritten) {
                    if ((Test-MarkerChanged -Before $beforeVersionC -After $afterVersionC) -and $afterVersionC.Value) { ConvertTo-InstallerReceiptVersion $afterVersionC.Value }
                    elseif ($afterGameVersionC.Value) { ConvertTo-InstallerReceiptVersion $afterGameVersionC.Value }
                    else { '' }
                } else { '' }
            }
            [System.IO.File]::WriteAllText($okMk, ($status | ConvertTo-Json -Compress), (New-Object System.Text.UTF8Encoding $false))
        }
    } catch { throw }
}

# Run installer cores in their own PowerShell runspace while keeping this
# wrapper's console host. Old cores commonly use `exit 0` / `exit 1`. When a
# core was invoked directly with `&`, either exit terminated THIS wrapper too:
# a failure could flash and vanish before the Retry / Log screen was reached.
# A child runspace contains that exit, preserves interactive Read-Host and
# Write-Host colours through the shared host, and returns an inspectable exit
# state to the wrapper.
function Invoke-InstallerCoreRunspace {
    param([string]$Path,[hashtable]$Arguments,[string]$TranscriptPath='')
    $runspace = $null
    $pipeline = $null
    try {
        $runspace = [RunspaceFactory]::CreateRunspace($Host)
        try { $runspace.ApartmentState = 'STA' } catch { }
        $runspace.Open()
        try { $runspace.SessionStateProxy.Path.SetLocation((Split-Path $Path -Parent)) } catch {}
        $pipeline = [PowerShell]::Create()
        $pipeline.Runspace = $runspace
        # A transcript started in the PARENT wrapper cannot see Write-Host from
        # this child runspace. Start one inside the runspace instead so the log
        # fills while an interactive installer is still open, not only after
        # its last "Press Enter" prompt has closed.
        $invokeScript = {
            param([string]$InstallerPath,[hashtable]$InstallerArguments,[string]$LiveTranscriptPath,[string]$RecoveryModulePath)
            $liveTranscript = $false
            try {
                . $RecoveryModulePath
                # Linux/pwsh only: COM stand-ins (desktop shortcuts) for Windows installers.
                if ([IO.Path]::DirectorySeparatorChar -eq '/') {
                    $linuxShim = Join-Path (Split-Path (Split-Path $RecoveryModulePath -Parent) -Parent) 'Linux/LinuxInstallerShim.ps1'
                    if (Test-Path -LiteralPath $linuxShim) { . $linuxShim }
                }
                Enable-PCVRReadHostPathGuard
                if ($LiveTranscriptPath) {
                    try {
                        Start-Transcript -LiteralPath $LiveTranscriptPath -Append -ErrorAction Stop | Out-Null
                        $liveTranscript = $true
                        $global:PCVRInstallerLiveLogPath = $LiveTranscriptPath
                    } catch { Write-Warning "Live transcript could not start for $LiveTranscriptPath. The Hub will still capture the final installer output." }
                }
                $global:PCVRInstallerCoreCallSucceeded = $false
                $global:LASTEXITCODE = $null
                & $InstallerPath @InstallerArguments
                # This is the script invocation result, before transcript or
                # logging commands can change it. A handled native status
                # (notably robocopy 1..7) is not the script's exit status.
                $global:PCVRInstallerCoreCallSucceeded = $?
            } finally {
                if ($liveTranscript) { try { Stop-Transcript | Out-Null } catch {} }
            }
        }
        [void]$pipeline.AddScript($invokeScript.ToString())
        [void]$pipeline.AddArgument($Path)
        [void]$pipeline.AddArgument($Arguments)
        [void]$pipeline.AddArgument($TranscriptPath)
        [void]$pipeline.AddArgument($recoveryModule)

        $invokeFailure = $null
        $output = @()
        try { $output = @($pipeline.Invoke()) } catch { $invokeFailure = $_ }
        $exitCode = $runspace.SessionStateProxy.GetVariable('LASTEXITCODE')
        $callSucceeded = $runspace.SessionStateProxy.GetVariable('PCVRInstallerCoreCallSucceeded') -eq $true
        $state = $pipeline.InvocationStateInfo.State
        $reason = $pipeline.InvocationStateInfo.Reason

        $capture = New-Object System.Collections.Generic.List[string]
        foreach ($item in $output) {
            $line = ('' + $item).TrimEnd()
            # Write-Host / Information records were already rendered live by
            # the shared console host. Ordinary pipeline objects only belong
            # in the diagnostic log: replaying them here happens after the
            # installer's final Enter prompt and makes text flash while the
            # successful window is closing.
            if ($line) { [void]$capture.Add($line) }
        }
        foreach ($record in @($pipeline.Streams.Information)) {
            $message = $null
            try {
                if ($record.MessageData -is [Management.Automation.HostInformationMessage]) { $message = [string]$record.MessageData.Message }
                else { $message = [string]$record.MessageData }
            } catch { $message = '' + $record }
            if ($message) { [void]$capture.Add($message) }
        }
        foreach ($record in @($pipeline.Streams.Warning)) { [void]$capture.Add('[WARNING] ' + $record) }
        foreach ($record in @($pipeline.Streams.Error))   { [void]$capture.Add('[ERROR] ' + $record) }
        foreach ($record in @($pipeline.Streams.Verbose)) { [void]$capture.Add('[VERBOSE] ' + $record) }
        foreach ($record in @($pipeline.Streams.Debug))   { [void]$capture.Add('[DEBUG] ' + $record) }

        $numericExit = 0
        $hasNumericExit = ($null -ne $exitCode -and [int]::TryParse(('' + $exitCode),[ref]$numericExit))
        $success = (-not $invokeFailure) -and $callSucceeded -and
                   ($state -eq [Management.Automation.PSInvocationState]::Completed)
        [void]$capture.Add(('[WRAPPER] Core state={0}; exit={1}; hadErrors={2}; invocationSucceeded={3}' -f $state,$(if($hasNumericExit){$numericExit}else{'none'}),$pipeline.HadErrors,$callSucceeded))
        return [pscustomobject]@{
            Success = $success
            Cancelled = $runspace.SessionStateProxy.GetVariable('PCVRInstallerCancelled') -eq $true
            ExitCode = $(if ($hasNumericExit -and (-not $callSucceeded -or $numericExit -eq 0)) { $numericExit } else { $null })
            State = $state
            Failure = $(if ($invokeFailure) { $invokeFailure } elseif ($pipeline.Streams.Error.Count) { $pipeline.Streams.Error[$pipeline.Streams.Error.Count - 1] })
            Reason = $reason
            Capture = @($capture)
        }
    } finally {
        if ($pipeline) { $pipeline.Dispose() }
        if ($runspace) { $runspace.Dispose() }
    }
}

function Test-PCVRInstallerCaptureFailureSignal {
    param($Result)
    if(-not $Result){return $false}
    foreach($line in @($Result.Capture)){
        $text=(''+$line).Trim()
        if($text -cmatch '^(\[X{1,2}\]|\[FAIL\]|\[ERROR\])(?:\s|$)'){return $true}
    }
    return $false
}

function Save-InstallerCoreCapture {
    param($Result)
    if (-not $Result -or -not $log) { return }
    # The child transcript above is useful only while an installer is still
    # running. Its automatic header repeats usernames, computer names, command
    # lines and PowerShell internals, and the transcript already contains the
    # same Write-Host output as Capture. Replace it atomically with one compact
    # diagnostic record as soon as the core returns.
    try {
        $lines = New-Object 'System.Collections.Generic.List[string]'
        [void]$lines.Add($logPrefix.TrimEnd())
        [void]$lines.Add('')
        [void]$lines.Add('=== Installer output ===')
        foreach ($line in @($Result.Capture)) {
            [void]$lines.Add((ConvertTo-PrivacySafeInstallerLogText ([string]$line)))
        }
        [void]$lines.Add('=== End installer output ===')
        [void]$lines.Add('')
        [IO.File]::WriteAllLines($log, [string[]]$lines, (New-Object Text.UTF8Encoding($false)))
    } catch { Write-Warning "Could not save the final installer output to $log" }
}

function Publish-InstallerReceipt {
    if ($privateStatusPath -and [IO.File]::Exists($privateStatusPath)) {
        [IO.File]::Move($privateStatusPath, $publishedStatusPath)
    }
}

$reviewCompletion = $false
try {
    if ($bootstrapFailure) { throw $bootstrapFailure }
    if ($coreScript -and (Test-Path -LiteralPath $coreScript -PathType Leaf)) {
        $coreResult = Invoke-InstallerCoreRunspace -Path $coreScript -Arguments $coreArgs -TranscriptPath $log
        Save-InstallerCoreCapture -Result $coreResult
        if ($coreResult.Cancelled -or $coreResult.ExitCode -eq 75) {
            $wrapperExitCode = 75
            break InstallerRun
        }
        if (-not $coreResult.Success) {
            $why = if ($coreResult.Failure) { $coreResult.Failure.Exception.Message }
                   elseif ($coreResult.Reason) { $coreResult.Reason.Message }
                   elseif ($null -ne $coreResult.ExitCode) { "Installer stopped with exit code $($coreResult.ExitCode)." }
                   else { "Installer stopped in state $($coreResult.State)." }
            throw $why
        }
        $reviewCompletion = $privateStatusPath -and [IO.File]::Exists($privateStatusPath)
        Write-FreshInstallerSuccessResult
        if((Test-PCVRInstallerCaptureFailureSignal -Result $coreResult) -and
           (-not $StatusPath -or -not(Test-Path -LiteralPath $StatusPath -PathType Leaf))){
            throw 'The installer reported a failure but returned without an error code or completed transaction.'
        }
    } else {
        # Could not resolve a core .ps1: run the bat the old way. No pipe, so
        # colors still work; the bat's nested powershell just isn't captured.
        if ([IO.Path]::DirectorySeparatorChar -eq '\') {
            $cmd = Join-Path ([Environment]::SystemDirectory) 'cmd.exe'
            $start = [Diagnostics.ProcessStartInfo]::new($cmd, '/d /v:off /s /c ""%PCVR_HUB_INSTALLER_BATCH%""')
            $start.UseShellExecute = $false
            $start.EnvironmentVariables['PCVR_HUB_INSTALLER_BATCH'] = [IO.Path]::GetFullPath($BatPath)
            $process = [Diagnostics.Process]::Start($start)
            try {
                $process.WaitForExit()
                $LASTEXITCODE = $process.ExitCode
            } finally { $process.Dispose() }
        } else {
            & cmd.exe /c $BatPath
        }
        if ($LASTEXITCODE -eq 75) {
            $wrapperExitCode = 75
            break InstallerRun
        }
        if ($LASTEXITCODE -ne 0) { throw "Installer stopped with exit code $LASTEXITCODE." }
        $reviewCompletion = $privateStatusPath -and [IO.File]::Exists($privateStatusPath)
        Write-FreshInstallerSuccessResult
    }
    Publish-InstallerReceipt
    break InstallerRun
} catch {
    $wrapperExitCode = 1
    Write-InstallerLogLine ('[WRAPPER] Failure: ' + $_.Exception.Message)
    $failureMessage=$_.Exception.Message
    $sessionFailure=$failureMessage
    if ($PSVersionTable.PSEdition -eq 'Core' -and $IsLinux -and $failureMessage -match "A drive with the name '[A-Za-z]' does not exist") {
        # Linux only: name the real cause of this common stop (Windows drive letters such as C:\Games).
        $failureMessage = 'This installer expects a Windows drive letter (for example C:\Games) and is not ready for Linux yet. ' + $failureMessage
    }
    if ($reviewCompletion) {
        $wrapperExitCode = 74
        while (Read-PCVRInstallerCompletionReview -FailureMessage $failureMessage -LogPath $log) {
            try {
                Write-FreshInstallerSuccessResult
                Publish-InstallerReceipt
                $wrapperExitCode = 0
                break InstallerRun
            } catch {
                $failureMessage = $_.Exception.Message
                Write-InstallerLogLine ('[WRAPPER] Completion recheck: ' + $failureMessage)
            }
        }
        break InstallerRun
    }
    $installerFolder = if ($coreScript) { Split-Path -Parent $coreScript } elseif ($BatPath) { Split-Path -Parent $BatPath } else { $wrapperDir }
    while ($true) {
        try {
            $decision=Invoke-PCVRUniversalRecovery -FailureMessage $failureMessage -LogPath $log -InstallerFolder $installerFolder -RecoveryPageUrl ([string]$env:PCVR_HUB_RECOVERY_PAGE)
            if($decision.Action -eq 'retry'){
                # A payload or game path handed over after an ordinary failure
                # belongs to the same installer. Only a missing entry point may
                # be replaced with a different .ps1 or START_INSTALLER.bat.
                $replacement=if($entryReplacementMode){Resolve-PCVRRecoveryEntryPoint -Path $decision.RecoveryInput}else{$null}
                if($replacement){
                    $BatPath=$replacement.Path
                    $Kind=$replacement.Kind
                    $Ps1Path=''
                    $InstallerScript=''
                    $coreScript=if($replacement.Kind -eq 'Direct'){$replacement.Path}else{$null}
                    $coreArgs=@{}
                    $bootstrapFailure=''
                    Write-Host ('  Using replacement installer entry point: '+$BatPath) -ForegroundColor Cyan
                }
                Write-Host ''
                Write-Host '  Retrying with all available recovery information...' -ForegroundColor Green
                continue InstallerRun
            }
        }catch{
            if($_.Exception.GetBaseException() -is [IO.EndOfStreamException]){
                Write-Host '  Recovery input ended; no installation was marked complete.' -ForegroundColor Yellow
                break InstallerRun
            }
            Write-Host ('  The recovery screen itself encountered a problem: '+$_.Exception.Message) -ForegroundColor Yellow
            Write-Host '  It will be rebuilt now; the installer remains open.' -ForegroundColor DarkGray
        }
    }
}
}

$transaction = if ($wrapperExitCode -eq 0 -and $publishedStatusPath -and [IO.File]::Exists($publishedStatusPath)) { 'confirmed' } else { 'not confirmed' }
Write-InstallerLogLine ("[WRAPPER] Finished with exit code {0}; installation transaction: {1}." -f $wrapperExitCode,$transaction)
if ($null -eq $oldInstallStatusPath) { Remove-Item Env:PCVR_HUB_INSTALL_STATUS_PATH -ErrorAction SilentlyContinue } else { $env:PCVR_HUB_INSTALL_STATUS_PATH = $oldInstallStatusPath }
if ($null -eq $oldInstallRunId) { Remove-Item Env:PCVR_HUB_INSTALL_RUN_ID -ErrorAction SilentlyContinue } else { $env:PCVR_HUB_INSTALL_RUN_ID = $oldInstallRunId }
if ($null -eq $oldHubGameId) { Remove-Item Env:PCVR_HUB_GAME_ID -ErrorAction SilentlyContinue } else { $env:PCVR_HUB_GAME_ID = $oldHubGameId }
if ($null -eq $oldRecoveryInput) { Remove-Item Env:PCVR_HUB_RECOVERY_INPUT -ErrorAction SilentlyContinue } else { $env:PCVR_HUB_RECOVERY_INPUT = $oldRecoveryInput }
if ($null -eq $oldRecoveryPage) { Remove-Item Env:PCVR_HUB_RECOVERY_PAGE -ErrorAction SilentlyContinue } else { $env:PCVR_HUB_RECOVERY_PAGE = $oldRecoveryPage }
if ($installerTempSession -and $wrapperExitCode -eq 0) {
    try { Remove-PCVRInstallerTempSession -Path $installerTempSession }
    catch { Write-Host ('  Temporary work folder could not be removed: ' + $installerTempSession) -ForegroundColor Yellow }
}
if ($null -eq $oldInstallerTemp) { Remove-Item Env:TEMP -ErrorAction SilentlyContinue } else { $env:TEMP = $oldInstallerTemp }
if ($null -eq $oldInstallerTmp) { Remove-Item Env:TMP -ErrorAction SilentlyContinue } else { $env:TMP = $oldInstallerTmp }
$exitForReport = $wrapperExitCode
if (-not $NoProcessExit) { exit $wrapperExitCode }
} catch {
    $sessionFailure = $_.Exception.Message
    Write-InstallerLogLine ('[WRAPPER] Failure: ' + $_.Exception.Message)
    throw
} finally {
    $outcome = if ($exitForReport -eq 0) { 'Success' } elseif ($exitForReport -eq 75 -or $exitForReport -eq 73) { 'Cancelled' } else { 'Failed' }
    Save-WrapperTestReport -Outcome $outcome -Message $(if ($exitForReport -ne 0) { $sessionFailure })
    $env:PCVR_HUB_REPORT_RUN = $oldReportRun
    $env:PCVR_HUB_REPORT_WRITTEN = $oldReportWritten
    if ($privateStatusPath) {
        try { [IO.File]::Delete($privateStatusPath) } catch {}
    }
    if ($installerLockHeld) { $installerLock.ReleaseMutex() }
    $installerLock.Dispose()
}
