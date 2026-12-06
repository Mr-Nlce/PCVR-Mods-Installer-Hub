param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PublisherArchiveSetup.ps1')

function Get-CoD2Archive($Profile, [string]$Work) {
    $manual = Get-PCVRRecoveryInput -PathType Leaf
    $ext = if ($manual) { [IO.Path]::GetExtension($manual) } else { '' }
    $mode = if ($ext -ieq '.zip') { '2' } elseif ($ext -ieq '.exe') { '1' } else { '' }
    if (-not $mode) {
        Write-Host '  [1] Publisher Setup (Windows administrator approval)'
        Write-Host '  [2] Manual ZIP (Hub copies the official manual files)'
        do {
            $mode = Read-Host 'Choose 1 or 2, drop a publisher file, or press Enter for the manual ZIP (Q cancels)'
            if ($null -eq $mode -or $mode.Trim() -ieq 'Q') { throw 'Setup cancelled.' }
            $mode = $mode.Trim()
            if (-not $mode) { $mode = '2' }
            if ($mode -notin '1','2') {
                $candidate = ConvertTo-PCVRCanonicalUserPath $mode
                if ($candidate -and [IO.File]::Exists($candidate)) {
                    $ext = [IO.Path]::GetExtension($candidate)
                    if ($ext -in '.zip','.exe') {
                        [void](Set-PCVRRecoveryInput $candidate)
                        $manual = $candidate
                        $mode = if ($ext -ieq '.zip') { '2' } else { '1' }
                    }
                }
            }
        } until ($mode -in '1','2')
    }
    if ($mode -eq '2') {
        return Get-PCVRPublisherZip $Profile $Work
    }

    $path = Join-Path $Work 'CoD2-VR-Setup.exe'
    if ($manual) {
        if ($ext -ine '.exe') { throw 'Choose the official CoD2-VR-Setup.exe or the official manual ZIP.' }
        Copy-Item -LiteralPath $manual -Destination $path
        [void](Set-PCVRRecoveryInput '')
    } else {
        $release = Resolve-GitHubReleaseAsset -Repo $Profile.GithubRepo -AssetPatterns @('(?i)^CoD2-VR-Setup\.exe$') -SkipReleasesWithoutMatchingAsset
        if (-not $release.Resolved) { throw 'Publisher Setup could not be found. Retry and choose the manual ZIP, or supply the official Setup EXE.' }
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to download the publisher Setup...')
        $status = Invoke-SafeDownload -Urls @($release.Url) -Destination $path -Label 'Call of Duty 2 VR publisher Setup' `
            -ManualUrl $Profile.DownloadUrl -AllowSkip:$false -FunctionalPayloadOnly -DisableGitHubAssetReresolution
        if ([string]$status -notin @('True','ok','retry')) { throw 'Publisher Setup was not downloaded. The manual ZIP is available when you retry.' }
    }
    $stream = [IO.File]::OpenRead($path)
    try {
        $reader = [IO.BinaryReader]::new($stream)
        if ($stream.Length -lt 64 -or $reader.ReadUInt16() -ne 0x5A4D) {
            throw 'The downloaded Setup is not a usable Windows executable.'
        }
        $stream.Position = 60
        $header = $reader.ReadUInt32()
        if ($header -lt 64 -or $header -gt ($stream.Length - 4)) {
            throw 'The downloaded Setup has no usable Windows executable header.'
        }
        $stream.Position = $header
        if ($reader.ReadUInt32() -ne 0x4550) { throw 'The downloaded Setup has no usable Windows executable header.' }
    } finally { $stream.Dispose() }
    $version = [Diagnostics.FileVersionInfo]::GetVersionInfo($path).FileVersion
    if ($version -match '^\d+\.\d+\.\d+$') {
        $version = 'v' + $version
    } elseif ($release -and [string]$status -ne 'retry') {
        $version = [string]$release.Tag
    }
    if (-not (Test-IsTrackableInstalledVersion $version)) { $version = Read-PCVRPublisherVersion }
    $origin = if ($manual) { $manual } else { $release.Url }
    return @{Path=$path; Tag=$version; Origin=$origin; PublisherSetup=$true}
}

function Get-CoD2Stage($Profile, $Archive, [string]$Work, [string]$Game) {
    if (-not $Archive.PublisherSetup) { return Get-PCVRPublisherInstallStage $Profile $Archive $Work $Game }
    $stage = Join-Path $Work 'publisher-stage'
    [void][IO.Directory]::CreateDirectory($stage)
    $base = Join-Path $stage $Profile.GameExe
    [IO.File]::Copy((Join-Path $Game $Profile.GameExe), $base)
    Write-Host '  Windows may ask for administrator approval. Setup prepares the mod files in a temporary folder, then the Hub installs them into your selected game folder.' -ForegroundColor Cyan
    Write-Host ('  Setup source: ' + $Archive.Origin)
    Write-Host '  If the approval is declined or Setup fails, retry and choose the manual ZIP.' -ForegroundColor Gray
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to run the publisher Setup...')
    Write-Host '  Waiting for the publisher Setup to prepare its files...' -ForegroundColor Cyan
    try {
        $process = Start-Process -FilePath $Archive.Path -ArgumentList ('/silent /dir="' + $stage + '"') -WorkingDirectory $stage -Verb RunAs -WindowStyle Hidden -Wait -PassThru
        if ($process.ExitCode -ne 0) { throw "Publisher Setup exited with code $($process.ExitCode)." }
    } catch { throw ($_.Exception.Message + ' Retry with option 2 to install from the manual ZIP.') }

    $payload = Join-Path $Work 'publisher-payload'
    [void][IO.Directory]::CreateDirectory($payload)
    foreach ($name in @('d3d9.dll','openxr_loader.dll','Call of Duty 2 VR.exe','cod2_vr.ini','supporters.ini')) {
        $source = Join-Path $stage $name
        if ([IO.File]::Exists($source)) { [IO.File]::Copy($source, (Join-Path $payload $name)) }
    }
    return $payload
}

if (-not $Uninstall) {
    Write-Host '  Call of Duty 2 VR by lambda-gab. Use the single-player game patched to 1.3 and connect a 32-bit OpenXR runtime.' -ForegroundColor Cyan
    Write-Host '  Start in VR opens the Call of Duty 2 VR launcher. Choose PLAY there.'
}
if ($GameDir) {
    $selected = Resolve-PCVRGameInstallRoot -GameId 'call-of-duty-2-vr' -Path $GameDir
    if ($selected) { $GameDir = $selected }
}
Invoke-PCVRPublisherArchiveSetup -Id 'call-of-duty-2-vr' -InstallerFolder $PSScriptRoot -GameDir $GameDir `
    -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed -AcquireArchive ${function:Get-CoD2Archive} -PrepareStage ${function:Get-CoD2Stage} `
    -Acquisition GitHub -RequiredModFiles @('d3d9.dll','openxr_loader.dll','Call of Duty 2 VR.exe')
