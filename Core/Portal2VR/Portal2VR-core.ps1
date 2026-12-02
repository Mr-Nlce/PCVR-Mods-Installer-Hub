$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PublisherArchiveSetup.ps1')
$work = $null
try {
    $profile = Get-PCVRPublisherArchiveProfile 'portal-2-vr'
    Write-Host '  Portal 2 VR Enriched'
    Write-Host '  This installs the publisher launcher. In it, choose Portal 2 and Play in VR.'
    Write-Host ''
    $game = Get-PCVRArchiveGameFolder $profile
    if (Get-Process -Name 'portal2','Portal 2 VR Enriched Launcher' -ErrorAction SilentlyContinue) {
        throw 'Close Portal 2 and the Enriched launcher before continuing.'
    }
    $relative = Split-Path -Parent $profile.ModAProbeFile
    $destination = Join-Path $game $relative
    $required = @($profile.ModAProbeFile) + @($profile.ModARequiredFileGroups)
    $contract = New-PCVRInstallerContract -Id $profile.Id -GameName $profile.Title -Acquisition GitHub -RequiredInstalledFileGroups ($required + @($profile.BaseGameProofFiles)) -ReleasePageUrl $profile.DownloadUrl -AntivirusNotice
    Write-Host "  Launcher location: $destination"
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to download Portal 2 VR Enriched...')
    $work = New-PCVRInstallerTempSession -BasePath $game
    $archive = Get-PCVRPublisherZip $profile $work
    if (-not (Test-IsTrackableInstalledVersion $archive.Tag)) { throw 'The publisher release has no usable version.' }
    $expanded = Expand-PublisherVRArchive $archive (Join-Path $work 'extracted')
    $stage = Find-PublisherVRPayload $expanded $profile.ArchiveAnchor
    foreach ($file in $required) {
        $payloadFile = $file.Substring($relative.Length + 1)
        if (-not (Test-Path -LiteralPath (Join-Path $stage $payloadFile) -PathType Leaf)) {
            throw "The Enriched ZIP is missing $payloadFile."
        }
    }
    $copy = {
        [void][IO.Directory]::CreateDirectory($destination)
        Get-ChildItem -LiteralPath $stage -Force | ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination $destination -Recurse -Force
        }
    }
    & $copy
    $paths = @($required | ForEach-Object { Join-Path $game $_ })
    foreach ($path in $paths) {
        Write-PCVRFileCheckResult -Path $path -Present (Test-Path -LiteralPath $path -PathType Leaf) -Phase 'after-copy'
    }
    if (-not (Confirm-PlacedFilesSurvive -Paths $paths -GameDir $game -Recopy $copy -NoClear)) {
        throw 'Enriched launcher files are missing. Check the installer log.'
    }
    foreach ($path in $paths) {
        Write-PCVRFileCheckResult -Path $path -Present (Test-Path -LiteralPath $path -PathType Leaf) -Phase 'after-survival'
    }
    $receipt = Join-Path $PSScriptRoot '.installed_path_enriched'
    [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $game -Version $archive.Tag -InstalledPathReceiptPaths @($receipt) -VersionSlot Secondary -Route ModA)
    Write-Host ''
    Write-Host "  [OK] Portal 2 VR Enriched $($archive.Tag) installed."
    Write-Host '  Choose Enriched in the Hub, then choose Portal 2 and Play in VR in its launcher.'
    Write-Host '  The cake is a lie. The VR is real.'
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
} catch {
    Write-Host ('  [XX] ' + $_.Exception.Message) -ForegroundColor Red
    exit 1
} finally {
    if ($work) { Remove-PCVRInstallerTempSession -Path $work }
}
