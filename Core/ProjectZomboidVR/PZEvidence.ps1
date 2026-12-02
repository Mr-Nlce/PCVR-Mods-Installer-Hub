# Project Zomboid VR keeps its three Workshop packages outside the game folder.
# This title-specific proof is shared by its installer and the Hub scanner.
function Get-PZVRWorkshopRoot([string]$GameRoot) {
    if ($env:PCVR_HUB_TEST_MODE -eq '1' -and $env:PCVR_PZ_TEST_WORKSHOP_ROOT) {
        return $env:PCVR_PZ_TEST_WORKSHOP_ROOT
    }
    if ($global:HubFileSystemLabRoot) { return $null }
    $normal = [IO.Path]::GetFullPath($GameRoot).TrimEnd([char[]]'\/')
    if ($normal -notmatch '(?i)^(?<apps>.+[\\/]steamapps)[\\/]common[\\/][^\\/]+$') { return $null }
    return (Join-Path $Matches.apps 'workshop\content\108600')
}

function Get-PZVRApprovalPath {
    if ($env:PCVR_HUB_TEST_MODE -eq '1' -and $env:PCVR_PZ_TEST_APPROVALS) {
        return $env:PCVR_PZ_TEST_APPROVALS
    }
    if ($global:HubFileSystemLabRoot) { return $null }
    return (Join-Path $env:USERPROFILE '.zombie_buddy\mod_approvals.json')
}

function Get-PZVRVersionPath {
    if ($env:PCVR_HUB_TEST_MODE -eq '1' -and $env:PCVR_PZ_TEST_VERSION_FILE) {
        return $env:PCVR_PZ_TEST_VERSION_FILE
    }
    if ($global:HubFileSystemLabRoot) { return $null }
    return (Join-Path $env:USERPROFILE 'Zomboid\version.txt')
}

function Get-PZVRWorkshopFiles([string]$Workshop) {
    if (-not $Workshop) { return $null }
    $files = @{
        ZbNative = Join-Path $Workshop '3619862853\mods\ZombieBuddy\libs\zbNative.dll'
        ZbJar = Join-Path $Workshop '3619862853\mods\ZombieBuddy\libs\ZombieBuddy.jar'
        ViewInfo = Join-Path $Workshop '3809306528\mods\Viewpoint\common\mod.info'
        PzInfo = Join-Path $Workshop '3816830877\mods\PZVR\42\mod.info'
    }
    foreach ($mod in @(
        @{Key='ViewJar'; Folder='3809306528\mods\Viewpoint\42\media\java'; Name='Viewpoint.jar'},
        @{Key='PzJar'; Folder='3816830877\mods\PZVR\42\media\java'; Name='PZVR.jar'}
    )) {
        $java = Join-Path $Workshop $mod.Folder
        $jar = Join-Path $java $mod.Name
        if (-not (Test-Path -LiteralPath $jar -PathType Leaf)) {
            $jar = Join-Path (Join-Path $java 'client') $mod.Name
        }
        $files[$mod.Key] = $jar
    }
    foreach ($path in $files.Values) {
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $null }
    }
    return $files
}

function Test-PZVRDeclaredGameBuild([version]$Build, [string]$ModInfo, [switch]$LegacyViewpoint) {
    $min = [regex]::Match($ModInfo, '(?im)^versionMin=([0-9]+\.[0-9]+)\s*$')
    $max = [regex]::Match($ModInfo, '(?im)^versionMax=([0-9]+\.[0-9]+)\s*$')
    if ($min.Success -and $max.Success) {
        return ($Build -ge [version]$min.Groups[1].Value -and $Build -le [version]$max.Groups[1].Value)
    }
    return ($LegacyViewpoint -and $Build -eq [version]'42.21' -and
        $ModInfo -notmatch '(?im)^version(?:Min|Max)=' -and $ModInfo -match '(?im)^modversion=0\.1\.6\.1\s*$')
}

function Get-PZVRExternalEvidence([string]$GameRoot,[switch]$AllowPzApprovalMismatch) {
    if (-not $GameRoot -or -not (Test-Path -LiteralPath $GameRoot -PathType Container)) { return $null }
    $workshop = Get-PZVRWorkshopRoot $GameRoot
    $approvals = Get-PZVRApprovalPath
    $versionPath = Get-PZVRVersionPath
    $files = Get-PZVRWorkshopFiles $workshop
    if (-not $files -or -not $approvals -or -not $versionPath) { return $null }
    foreach ($name in @('ProjectZomboid64.exe','steam_api64.dll','zbNative.dll','ZombieBuddy.jar','ProjectZomboid64.json','ProjectZomboid64.bat')) {
        if (-not (Test-Path -LiteralPath (Join-Path $GameRoot $name) -PathType Leaf)) { return $null }
    }
    if (-not (Test-Path -LiteralPath $approvals -PathType Leaf) -or
        -not (Test-Path -LiteralPath $versionPath -PathType Leaf)) { return $null }
    try {
        $gameVersion = [IO.File]::ReadAllText($versionPath)
        $pzInfo = [IO.File]::ReadAllText($files.PzInfo)
        $viewInfo = [IO.File]::ReadAllText($files.ViewInfo)
        if ($gameVersion -notmatch '^(42\.[0-9]+)(?:\.|\s|$)') { return $null }
        $build = [version]$Matches[1]
        if (-not (Test-PZVRDeclaredGameBuild $build $pzInfo) -or
            -not (Test-PZVRDeclaredGameBuild $build $viewInfo -LegacyViewpoint)) { return $null }
        $modVersion = [regex]::Match($pzInfo,'(?m)^modversion=(?<version>[0-9]+(?:\.[0-9]+)+)\s*$').Groups['version'].Value
        if (-not $modVersion) { return $null }
        $json = [IO.File]::ReadAllText((Join-Path $GameRoot 'ProjectZomboid64.json'))
        $bat = [IO.File]::ReadAllText((Join-Path $GameRoot 'ProjectZomboid64.bat'))
        if ($json -notmatch '(?i)-agentlib:zbNative' -or $bat -notmatch '(?i)-agentlib:zbNative') { return $null }
        if ((Get-FileHash -LiteralPath (Join-Path $GameRoot 'zbNative.dll') -Algorithm SHA256).Hash -ne
            (Get-FileHash -LiteralPath $files.ZbNative -Algorithm SHA256).Hash) { return $null }
        if ((Get-FileHash -LiteralPath (Join-Path $GameRoot 'ZombieBuddy.jar') -Algorithm SHA256).Hash -ne
            (Get-FileHash -LiteralPath $files.ZbJar -Algorithm SHA256).Hash) { return $null }
        $approved = Get-Content -LiteralPath $approvals -Raw | ConvertFrom-Json
        $viewHash = (Get-FileHash -LiteralPath $files.ViewJar -Algorithm SHA256).Hash.ToLowerInvariant()
        $pzHash = (Get-FileHash -LiteralPath $files.PzJar -Algorithm SHA256).Hash.ToLowerInvariant()
        $pzApproved = $false
        foreach ($needed in @(@{Id='Viewpoint';Hash=$viewHash},@{Id='PZVR';Hash=$pzHash})) {
            $row = @($approved.mods | Where-Object {
                $_.id -ieq $needed.Id -and $_.decision -eq $true -and $_.jar_hash -eq $needed.Hash
            })
            if ($row.Count -ne 1) {
                if ($needed.Id -ne 'PZVR' -or -not $AllowPzApprovalMismatch) { return $null }
            } elseif ($needed.Id -eq 'PZVR') { $pzApproved = $true }
        }
        return [pscustomobject]@{ Version=$modVersion; Workshop=$workshop; PzJar=$files.PzJar;
            PzHash=$pzHash; ViewHash=$viewHash; Game=$GameRoot; PzApproved=$pzApproved }
    } catch { return $null }
}

# A Workshop update can replace a previously approved JAR in place. Keep the
# old Hub receipt as proof of the former install, but require a fresh explicit
# ZombieBuddy approval before reporting the new code as VR Ready.
function Get-PZVRPendingWorkshopUpdate([string]$GameRoot) {
    $current = Get-PZVRExternalEvidence -GameRoot $GameRoot -AllowPzApprovalMismatch
    if (-not $current -or $current.PzApproved) { return $null }
    $marker = Join-Path $GameRoot '.pcvrhub_pzvr_activation.json'
    if (-not (Test-Path -LiteralPath $marker -PathType Leaf)) { return $null }
    try {
        $previous = Get-Content -LiteralPath $marker -Raw -Encoding UTF8 | ConvertFrom-Json
        if (-not $previous.version -or -not $previous.pzJarSha256 -or
            $previous.pzJarSha256 -eq $current.PzHash) { return $null }
        $approvals = Get-Content -LiteralPath (Get-PZVRApprovalPath) -Raw -Encoding UTF8 | ConvertFrom-Json
        $oldApproved = @($approvals.mods | Where-Object {
            $_.id -ieq 'PZVR' -and $_.decision -eq $true -and
            $_.jar_hash -eq $previous.pzJarSha256
        })
        if ($oldApproved.Count -ne 1) { return $null }
        if ([version]$current.Version -lt [version]$previous.version) { return $null }
        return [pscustomobject]@{PreviousVersion=[string]$previous.version;
            CurrentVersion=[string]$current.Version; Game=$GameRoot;
            Evidence="Steam Workshop PZVR $($current.Version) replaced approved $($previous.version); approve the new PZVR JAR in ZombieBuddy"}
    } catch { return $null }
}
