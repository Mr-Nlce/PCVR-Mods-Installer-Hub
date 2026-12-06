. (Join-Path $PSScriptRoot 'PublisherArchiveSetup.ps1')

function Get-CommunityThunderstorePackage([string]$Author, [string]$Name) {
    $package = Invoke-RestMethod -Uri "https://thunderstore.io/api/experimental/package/$Author/$Name/" -TimeoutSec 30
    if ($package.full_name -ne "$Author-$Name" -or $package.is_deprecated -or
        $package.latest.version_number -notmatch '^\d+\.\d+\.\d+$' -or -not $package.latest.is_active) {
        throw "Thunderstore has no active release for $Author/$Name."
    }
    return $package.latest
}

function Get-CommunityDependency([string]$Url, [string]$Label, [string]$Page, [string]$Work) {
    $zip = Join-Path $Work 'dependency.zip'
    $result = Invoke-SafeDownload -Urls @($Url) -Destination $zip -Label $Label -ManualUrl $Page `
        -AllowSkip:$false -FunctionalPayloadOnly -DisableGitHubAssetReresolution
    if ([string]$result -notin @('True','ok','retry')) { throw "$Label was not downloaded." }
    return Expand-PublisherVRArchive @{Path=$zip} (Join-Path $Work 'dependency')
}

function Copy-CommunityPackagePaths([string]$Source, [string]$Target, [string[]]$Paths) {
    foreach ($relative in $Paths) {
        $from = Join-Path $Source $relative
        if (-not (Test-Path -LiteralPath $from)) { continue }
        $to = Join-Path $Target $relative
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
        Copy-Item -LiteralPath $from -Destination $to -Recurse -Force
    }
}

function Get-CommunityMimesisArchive($Profile, [string]$Work) {
    $path = Join-Path $Work 'mod.zip'
    $manual = Get-PCVRRecoveryInput -PathType Leaf
    if ($manual) {
        [void](Set-PCVRRecoveryInput '')
        Copy-Item -LiteralPath $manual -Destination $path
    } else {
        $release = Get-CommunityThunderstorePackage $Profile.ThunderstoreAuthor $Profile.ThunderstorePackage
        $url = "https://thunderstore.io/package/download/$($Profile.ThunderstoreAuthor)/$($Profile.ThunderstorePackage)/$($release.version_number)/"
        $status = Invoke-SafeDownload -Urls @($url) -Destination $path -Label $Profile.Title `
            -ManualUrl $Profile.DownloadUrl -AllowSkip:$false -FunctionalPayloadOnly
        if ([string]$status -notin @('True','ok','retry')) { throw 'The MIMESIS VR package was not downloaded.' }
    }
    return @{Path=$path; Tag=''}
}

function Set-CommunityMelonLoader($Profile, [string]$Package, [string]$Stage, [string]$Work, $Archive) {
    $author = 'LavaGang'
    $name = 'MelonLoader'
    $version = '0.7.3'
    if ($Profile.Id -eq 'mimesis-vr') {
        $manifest = Get-Content -LiteralPath (Join-Path $Package 'manifest.json') -Raw | ConvertFrom-Json
        $Archive.Tag = [string]$manifest.version_number
        $dependencies = @($manifest.dependencies)
        if ($manifest.name -ne 'MIMESIS_VR' -or $dependencies.Count -ne 1 -or
            [string]$dependencies[0] -notmatch '^LavaGang-MelonLoader-(\d+\.\d+\.\d+)$') {
            throw 'The package declares a different dependency list. See the Thunderstore instructions for this release.'
        }
        $minimum = [version]$Matches[1]
        $current = Get-CommunityThunderstorePackage $author $name
        $version = [string]$current.version_number
        if ([version]$version -lt $minimum -or @($current.dependencies | Where-Object { $_ }).Count) {
            throw 'The current MelonLoader dependency could not be resolved from its publisher metadata.'
        }
    }
    $url = "https://thunderstore.io/package/download/$author/$name/$version/"
    $loader = Get-CommunityDependency $url "MelonLoader $version" 'https://thunderstore.io/package/LavaGang/MelonLoader/' $Work
    if (-not [IO.File]::Exists((Join-Path $loader 'version.dll')) -or
        -not [IO.Directory]::Exists((Join-Path $loader 'MelonLoader'))) {
        throw 'The downloaded dependency does not have a usable Windows MelonLoader layout.'
    }
    Copy-CommunityPackagePaths $loader $Stage @('version.dll','MelonLoader')
}

function Get-CommunityVRStage($Profile, $Archive, [string]$Work, [string]$Game) {
    $expanded = Expand-PublisherVRArchive $Archive (Join-Path $Work 'package')
    $package = Find-PublisherVRPayload $expanded $Profile.ArchiveAnchor
    $stage = Join-Path $Work 'payload'
    [void][IO.Directory]::CreateDirectory($stage)
    switch ($Profile.Id) {
        'cloudpunk-vrevival' {
            $existingLoader = Join-Path $Game 'BepInEx\core\BepInEx.Unity.IL2CPP.dll'
            if (-not [IO.File]::Exists($existingLoader)) {
                $url = 'https://builds.bepinex.dev/projects/bepinex_be/793/BepInEx-Unity.IL2CPP-win-x64-6.0.0-be.793%2Bdbc82f0.zip'
                $loader = Get-CommunityDependency $url 'BepInEx IL2CPP build 793' 'https://builds.bepinex.dev/projects/bepinex_be' $Work
                if (-not [IO.File]::Exists((Join-Path $loader 'BepInEx\core\BepInEx.Unity.IL2CPP.dll'))) {
                    throw 'The loader archive does not contain BepInEx for Unity IL2CPP.'
                }
                Copy-CommunityPackagePaths $loader $stage @('BepInEx','dotnet','winhttp.dll','doorstop_config.ini','.doorstop_version')
            } else {
                $version = [Diagnostics.FileVersionInfo]::GetVersionInfo($existingLoader).ProductVersion
                if ($version -notmatch '-be\.793\b') { Write-Warning 'The installed BepInEx build differs from the publisher baseline (793).' }
            }
            Copy-CommunityPackagePaths $package $stage @('BepInEx\plugins\CloudpunkVR','BepInEx\patchers\CloudpunkVR')
            break
        }
        'ghostbusters-remastered-vr' {
            $versionFile = Join-Path $package 'VERSION.txt'
            if ([IO.File]::Exists($versionFile)) {
                $version = [regex]::Match([IO.File]::ReadAllText($versionFile), '(?im)^v(\d+(?:\.\d+)+)\s*$')
                if ($version.Success) { $Archive.Tag = 'v' + $version.Groups[1].Value }
            }
            if (-not (Test-IsTrackableInstalledVersion $Archive.Tag)) { $Archive.Tag = Read-PCVRPublisherVersion }
            Copy-CommunityPackagePaths (Join-Path $package 'bin') $stage @('d3d11.dll','openvr_api.dll','gbvr_menu_music.mp3')
            Copy-CommunityPackagePaths $package (Join-Path $stage '_GBVR') @('tools','COLLECT_LOGS.cmd','PLAYER_GUIDE.pdf','VERSION.txt')
            break
        }
        'witcher-2-vr' {
            Copy-Item -LiteralPath $package -Destination (Join-Path $stage 'bin') -Recurse
            break
        }
        'the-coin-game-vr' {
            Set-CommunityMelonLoader $Profile $package $stage $Work $Archive
            Copy-CommunityPackagePaths $package $stage @('Mods','TCGVR_OpenXR.dll','openxr_loader.dll')
            break
        }
        'mimesis-vr' {
            Set-CommunityMelonLoader $Profile $package $stage $Work $Archive
            Copy-CommunityPackagePaths $package $stage @('Mods','UserLibs')
            break
        }
        'colin-mcrae-rally-2-vr' {
            Copy-Item -LiteralPath $package -Destination (Join-Path $stage '_OpenCMR2VR') -Recurse
            break
        }
        default { throw "Unknown community VR package: $($Profile.Id)" }
    }
    return $stage
}

function Invoke-CommunityVRSetup([string]$Id, [string]$InstallerFolder, [string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed) {
    $required = switch ($Id) {
        'cloudpunk-vrevival' { 'BepInEx\plugins\CloudpunkVR\CloudpunkVR.dll'; 'BepInEx\patchers\CloudpunkVR\CloudpunkVR.Patcher.dll' }
        'ghostbusters-remastered-vr' { 'd3d11.dll' }
        'witcher-2-vr' { 'bin\xinput1_3.dll' }
        'the-coin-game-vr' { 'Mods\TheCoinGameVR.dll'; 'TCGVR_OpenXR.dll' }
        'mimesis-vr' { 'Mods\MimesisVR.dll'; 'Mods\MimesisVRNative.dll' }
        'colin-mcrae-rally-2-vr' { '_OpenCMR2VR\opencmr2.exe'; '_OpenCMR2VR\SDL3.dll' }
        default { throw "Unknown community VR installer: $Id" }
    }
    $acquisition = if ($Id -eq 'mimesis-vr') { 'Thunderstore' } else { 'GitHub' }
    $archive = if ($Id -eq 'mimesis-vr') { ${function:Get-CommunityMimesisArchive} } else { ${function:Get-PCVRPublisherZip} }
    Invoke-PCVRPublisherArchiveSetup -Id $Id -InstallerFolder $InstallerFolder -GameDir $GameDir `
        -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed -AcquireArchive $archive `
        -PrepareStage ${function:Get-CommunityVRStage} -Acquisition $acquisition -RequiredModFiles $required
}
