# ============================================================
#  Risk of Rain 2 - VR Mod Installer
# ============================================================

$Host.UI.RawUI.WindowTitle = "RoR2 VR Mod Installer"
$ErrorActionPreference = "Stop"

# Load shared installer safety helpers (Invoke-DownloadOrFallback,
# Expand-ArchiveOrFallback, Invoke-InstallerFallback)
. (Join-Path $PSScriptRoot "..\Modules\InstallerSafety.ps1")
. (Join-Path $PSScriptRoot "..\Modules\InstallerFoundation.ps1")

# -------------------------------------------------------
# Option 1 - current Steam build, resolved recursively from
# Thunderstore.  The snapshot is a last-known-good fallback only;
# a working API always wins. Current manifest dependency versions are
# minimum requirements; each dependency is resolved to its current release.
# -------------------------------------------------------
$CURRENT_AUTHOR   = "Blowntobytes"
$CURRENT_PACKAGE  = "Resurrected_VRMod"
$CURRENT_FALLBACK_VERSION = "1.1.3"
$CURRENT_FALLBACK_URL = "https://github.com/Blowntobytes/RoR2VRMod/releases/download/v1.1.3/Blowntobytes-Resurrected_VRMod-1.1.3.zip"
$CURRENT_FALLBACK_CDN_URL = "https://gcdn.thunderstore.io/live/repository/packages/Blowntobytes-Resurrected_VRMod-1.1.3.zip"

# -------------------------------------------------------
# Option 2 - last confirmed current pairing, frozen in its own depot.
# Option 3 - exact pinned original legacy set for the separate depot.
# -------------------------------------------------------
$CONFIRMED_GAME_VERSION = "1.4.1"
$CONFIRMED_GAME_BUILD   = "21587608"
$CONFIRMED_MANIFEST     = "5715419509320521739"
$CONFIRMED_MOD_VERSION  = "1.0.3"
$CONFIRMED_MAIN_INFO = [pscustomobject]@{
    Author=$CURRENT_AUTHOR; Name=$CURRENT_PACKAGE; Version=$CONFIRMED_MOD_VERSION
    DownloadUrl="https://thunderstore.io/package/download/$CURRENT_AUTHOR/$CURRENT_PACKAGE/$CONFIRMED_MOD_VERSION/"
    Deprecated=$false
}
# Historical requirements belong only to the frozen game-1.4.1 Depot.
# Current follows the live package manifests and current dependency metadata.
$CONFIRMED_COMPATIBILITY_REQUIREMENTS = @(
    [pscustomobject]@{ Author='RiskofThunder'; Name='RoR2BepInExPack';             Version='1.43.0'; Url='https://gcdn.thunderstore.io/live/repository/packages/RiskofThunder-RoR2BepInExPack-1.43.0.zip'; RequiredBy='frozen game 1.4.1 snapshot' }
    [pscustomobject]@{ Author='RiskofThunder'; Name='FixPluginTypesSerialization'; Version='1.0.4';  Url='https://gcdn.thunderstore.io/live/repository/packages/RiskofThunder-FixPluginTypesSerialization-1.0.4.zip'; RequiredBy='frozen game 1.4.1 snapshot' }
    [pscustomobject]@{ Author='RiskofThunder'; Name='BepInEx_GUI';                 Version='3.0.3';  Url='https://gcdn.thunderstore.io/live/repository/packages/RiskofThunder-BepInEx_GUI-3.0.3.zip'; RequiredBy='frozen game 1.4.1 snapshot' }
    [pscustomobject]@{ Author='pseudopulse';    Name='SeekersPatcher';              Version='1.4.1';  Url='https://gcdn.thunderstore.io/live/repository/packages/pseudopulse-SeekersPatcher-1.4.1.zip'; RequiredBy='frozen game 1.4.1 snapshot' }
    [pscustomobject]@{ Author='score';          Name='MiscFixes';                   Version='1.5.9';  Url='https://gcdn.thunderstore.io/live/repository/packages/score-MiscFixes-1.5.9.zip'; RequiredBy='frozen game 1.4.1 snapshot' }
)
# Exact package versions of the dependency graph paired with game 1.4.1.
# These versioned publisher URLs keep the confirmed route reproducible even
# when Thunderstore's "latest" package state has moved on.
$CONFIRMED_PACKAGE_PINS = @{
    'blowntobytes-resurrected_vrmod-1.0.3'            = @{ Url='https://gcdn.thunderstore.io/live/repository/packages/Blowntobytes-Resurrected_VRMod-1.0.3.zip' }
    'bbepis-bepinexpack-5.4.2121'                     = @{ Url='https://gcdn.thunderstore.io/live/repository/packages/bbepis-BepInExPack-5.4.2121.zip' }
    'riskofthunder-hookgenpatcher-1.2.9'              = @{ Url='https://gcdn.thunderstore.io/live/repository/packages/RiskofThunder-HookGenPatcher-1.2.9.zip' }
    'riskofthunder-bepinex_gui-3.0.3'                 = @{ Url='https://gcdn.thunderstore.io/live/repository/packages/RiskofThunder-BepInEx_GUI-3.0.3.zip' }
    'riskofthunder-fixplugintypesserialization-1.0.4' = @{ Url='https://gcdn.thunderstore.io/live/repository/packages/RiskofThunder-FixPluginTypesSerialization-1.0.4.zip' }
    'riskofthunder-ror2bepinexpack-1.43.0'            = @{ Url='https://gcdn.thunderstore.io/live/repository/packages/RiskofThunder-RoR2BepInExPack-1.43.0.zip' }
    'pseudopulse-seekerspatcher-1.4.1'                = @{ Url='https://gcdn.thunderstore.io/live/repository/packages/pseudopulse-SeekersPatcher-1.4.1.zip' }
    'score-miscfixes-1.5.9'                           = @{ Url='https://gcdn.thunderstore.io/live/repository/packages/score-MiscFixes-1.5.9.zip' }
}
$LEGACY_MODS = @(
    @{ Author="bbepis";        Name="BepInExPack";                Version="5.4.2115"; Type="bepinex"  },
    @{ Author="RiskofThunder"; Name="RoR2BepInExPack";            Version="1.16.0";   Type="bepinex"  },
    @{ Author="RiskofThunder"; Name="BepInEx_GUI";                Version="3.0.1";    Type="plugins"  },
    @{ Author="RiskofThunder"; Name="FixPluginTypesSerialization"; Version="1.0.3";    Type="patchers" },
    @{ Author="RiskofThunder"; Name="HookGenPatcher";             Version="1.2.3";    Type="patchers" },
    @{ Author="DrBibop";       Name="VRMod";                      Version="2.9.2";    Type="plugins"  }
)
$LEGACY_PACKAGE_PINS = @{}
foreach($legacyPackage in $LEGACY_MODS){
    $identity=($legacyPackage.Author+'-'+$legacyPackage.Name+'-'+$legacyPackage.Version).ToLowerInvariant()
    $LEGACY_PACKAGE_PINS[$identity]=@{Url=('https://gcdn.thunderstore.io/live/repository/packages/'+$legacyPackage.Author+'-'+$legacyPackage.Name+'-'+$legacyPackage.Version+'.zip')}
}

# Steam Depot details
$DEPOT_APPID    = "632360"
$DEPOT_DEPOTID  = "632361"
$LEGACY_MANIFEST = "9058106608706845920"

# Final stable install location - moved out of steamapps\content
# so Steam can't overwrite it on a future depot download.
$DEFAULT_PARENT = "C:\Games"
$CONFIRMED_DEFAULT_PATH = Join-PathLexical $DEFAULT_PARENT "Risk of Rain 2 $CONFIRMED_GAME_VERSION VR"
$LEGACY_DEFAULT_PATH    = Join-PathLexical $DEFAULT_PARENT "Risk of Rain 2 VR"
$GAME_EXE       = "Risk of Rain 2.exe"

# -------------------------------------------------------
# Helpers
# -------------------------------------------------------
function Write-Header {
    Clear-Host
    Write-Host "============================================================" -ForegroundColor Magenta
    Write-Host " Risk of Rain 2 - VR Mod Installer" -ForegroundColor Cyan
    Write-Host " Installs: current, confirmed or original legacy VR" -ForegroundColor Gray
    Write-Host "============================================================" -ForegroundColor Magenta
    Write-Host ""
}

function Write-Step {
    param($num, $total, $text)
    Write-Host ""
    Write-Host "--- [$num/$total] $text ---" -ForegroundColor Cyan
    Write-Host ""
}

function Write-OK   { param($text) Write-Host "  [OK] $text" -ForegroundColor Green }
function Write-Info { param($text) Write-Host "  [..] $text" -ForegroundColor Gray }
function Write-Warn { param($text) Write-Host "  [!!] $text" -ForegroundColor Yellow }
function Write-Fail { param($text) Write-Host "  [XX] $text" -ForegroundColor Red }

function Pause-User {
    param($text = "Press Enter to continue...")
    Write-Host ""
    Write-Host "  $text" -ForegroundColor White
    Read-Host "  "
}

function Get-InstalledTSVersion {
    param([string]$Key, [string]$GamePath)
    $path = Join-Path $GamePath "BepInEx\.ts_versions\$Key"
    if (Test-Path -LiteralPath $path -PathType Leaf) {
        try { return (Get-Content -LiteralPath $path -Raw -ErrorAction Stop).Trim() } catch {}
    }
    return $null
}

function Set-InstalledTSVersion {
    param([string]$Key, [string]$Version, [string]$GamePath)
    $dir = Join-Path $GamePath "BepInEx\.ts_versions"
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $dir $Key), $Version, (New-Object Text.UTF8Encoding $false))
}

function Get-TSPackageInfo {
    param([string]$Author, [string]$Name)
    foreach ($url in @(
        "https://thunderstore.io/api/experimental/package/$Author/$Name/"
    )) {
        try {
            $oldProgress=$ProgressPreference
            try {$ProgressPreference='SilentlyContinue';$data=Invoke-RestMethod -Uri $url -TimeoutSec 10 -ErrorAction Stop}
            finally {$ProgressPreference=$oldProgress}
            if ($data -and $data.latest -and $data.latest.version_number) {
                return [pscustomobject]@{
                    Author      = $Author
                    Name        = $Name
                    Version     = [string]$data.latest.version_number
                    DownloadUrl = [string]$data.latest.download_url
                    Deprecated  = ($data.is_deprecated -eq $true)
                }
            }
        } catch {}
    }
    return $null
}

function ConvertFrom-TSDependency {
    param([string]$Dependency, [string]$RequiredBy = "")
    $parts = @($Dependency -split '-')
    if ($parts.Count -lt 3) { return $null }
    $version = [string]$parts[-1]
    $author  = [string]$parts[0]
    $name    = [string](($parts[1..($parts.Count - 2)]) -join '-')
    if (-not $author -or -not $name -or $version -notmatch '^\d+\.\d+\.\d+$') { return $null }
    return [pscustomobject]@{ Author=$author; Name=$name; Version=$version; RequiredBy=$RequiredBy }
}

function Compare-TSVersion {
    param([string]$Left, [string]$Right)
    try { return ([version]$Left).CompareTo([version]$Right) } catch {
        return [string]::Compare($Left, $Right, [StringComparison]::OrdinalIgnoreCase)
    }
}

function Get-TSPackageArchive {
    param($Requirement, [string]$TempDir, [switch]$MainPackage, [switch]$PinnedSnapshot, [hashtable]$PackagePins=$CONFIRMED_PACKAGE_PINS)
    $author  = [string]$Requirement.Author
    $name    = [string]$Requirement.Name
    $version = [string]$Requirement.Version
    $key     = "$author-$name"
    $zip     = Join-Path $TempDir "$key-$version.zip"
    $primary = "https://thunderstore.io/package/download/$author/$name/$version/"
    $urls = @($primary)
    $pinKey = "$author-$name-$version".ToLowerInvariant()
    if ($PinnedSnapshot -and $PackagePins.ContainsKey($pinKey)) {
        $pin = $PackagePins[$pinKey]
        # Pinning is provided by the exact package version and its publisher
        # URL. A stored fingerprint must never reject the package.
        $urls += [string]$pin.Url
    }
    $urls += "https://gcdn.thunderstore.io/live/repository/packages/$key-$version.zip"
    if (-not $PinnedSnapshot -and $MainPackage -and $version -eq $CURRENT_FALLBACK_VERSION) {
        # These are two publisher-controlled routes for the same moving Current
        # package. They are ordinary download fallbacks; no reviewed hash, byte
        # count, filename or archive identity is allowed to reject a future build.
        $urls += @($CURRENT_FALLBACK_CDN_URL, $CURRENT_FALLBACK_URL)
    }
    $downloadArgs = @{
        Urls=@($urls | Where-Object { $_ } | Select-Object -Unique)
        Destination=$zip; Label="$name $version"
        ManualUrl="https://thunderstore.io/c/riskofrain2/p/$author/$name/"
        Instructions="Download exactly $key $version, drag the ZIP into this window, then choose Retry."
        SkipMessage="Skipped - $key $version is missing; this installation will be reported as incomplete."
    }
    $result = Invoke-SafeDownload @downloadArgs
    if ([string]$result -eq 'quit') { return 'quit' }
    if (-not ($result -is [bool] -and $result)) { return $null }
    return $zip
}

function Expand-TSPackage {
    param([string]$ArchivePath, [string]$Destination, [string]$Label)
    $result = Expand-ArchiveOrFallback -ArchivePath $ArchivePath -DestinationFolder $Destination -Label $Label `
        -SkipMessage "Skipped - $Label could not be extracted; the installation will be reported as incomplete."
    if ([string]$result -eq 'quit') { return 'quit' }
    if ([string]$result -notin @('ok','manual')) { return $null }
    $manifestPath = Join-Path $Destination 'manifest.json'
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) { return $null }
    try { return (Get-Content -LiteralPath $manifestPath -Raw -ErrorAction Stop | ConvertFrom-Json) } catch { return $null }
}

function Test-TSPackageGraph {
    param([hashtable]$Packages)
    $visiting=@{};$visited=@{}
    function Visit-PackageNode([string]$Key){
        if($visiting.ContainsKey($Key)){throw ('Cyclic publisher dependency graph at '+$Key)}
        if($visited.ContainsKey($Key)){return}
        if(-not $Packages.ContainsKey($Key)){throw ('Missing publisher dependency '+$Key)}
        $visiting[$Key]=$true
        foreach($raw in @($Packages[$Key].Dependencies)){
            $dependency=ConvertFrom-TSDependency -Dependency $raw
            if(-not $dependency){throw ('Invalid publisher dependency '+$raw)}
            Visit-PackageNode ($dependency.Author+'-'+$dependency.Name).ToLowerInvariant()
        }
        [void]$visiting.Remove($Key);$visited[$Key]=$true
    }
    foreach($key in $Packages.Keys){Visit-PackageNode $key}
}

function Resolve-CurrentPackageSet {
    param($MainInfo, [string]$TempDir, [array]$CompatibilityRequirements = @(), [switch]$PinnedSnapshot, [hashtable]$PackagePins=$CONFIRMED_PACKAGE_PINS)
    $queue = New-Object 'System.Collections.Generic.Queue[object]'
    $queue.Enqueue([pscustomobject]@{ Author=$MainInfo.Author; Name=$MainInfo.Name; Version=$MainInfo.Version; RequiredBy='Risk of Rain 2 VR'; Main=$true })
    foreach ($compatibilityRequirement in @($CompatibilityRequirements)) {
        $queue.Enqueue([pscustomobject]@{
            Author=[string]$compatibilityRequirement.Author
            Name=[string]$compatibilityRequirement.Name
            Version=[string]$compatibilityRequirement.Version
            RequiredBy=[string]$compatibilityRequirement.RequiredBy
            Main=$false
        })
    }
    $resolved = @{}
    $failed = New-Object Collections.Generic.List[string]
    $packageSequence = 0

    while ($queue.Count -gt 0) {
        $requirement = $queue.Dequeue()
        $key = "$($requirement.Author)-$($requirement.Name)".ToLowerInvariant()
        if ($resolved.ContainsKey($key)) {
            if ((Compare-TSVersion -Left ([string]$resolved[$key].Version) -Right ([string]$requirement.Version)) -ge 0) { continue }
        }

        if ($PinnedSnapshot) {
            $pins=@($PackagePins.Keys | Where-Object { $_.StartsWith($key+'-',[StringComparison]::OrdinalIgnoreCase) })
            if($pins.Count -ne 1){$failed.Add($key+': the frozen Depot has no unique package pin');continue}
            $pinnedVersion=$pins[0].Substring($key.Length+1)
            if((Compare-TSVersion $pinnedVersion ([string]$requirement.Version)) -lt 0){$failed.Add($key+': the Depot pin is below its publisher requirement');continue}
            $requirement.Version=$pinnedVersion
        }

        if (-not $PinnedSnapshot -and -not $requirement.Main) {
            $current = Get-TSPackageInfo -Author $requirement.Author -Name $requirement.Name
            if (-not $current -or -not $current.Version) {
                Write-Warn "Could not check the current Thunderstore release of $($requirement.Author)-$($requirement.Name). Retry this option when the package service is reachable. No old profile version was substituted."
                $failed.Add("$($requirement.Author)-$($requirement.Name): current metadata unavailable")
                continue
            }
            if ((Compare-TSVersion -Left ([string]$current.Version) -Right ([string]$requirement.Version)) -lt 0) {
                Write-Warn "The current $($requirement.Name) release is below the publisher's required minimum $($requirement.Version). No package was copied."
                $failed.Add("$($requirement.Author)-$($requirement.Name): current release below required minimum")
                continue
            }
            $requirement.Version = [string]$current.Version
        }

        Write-Info "Resolving $($requirement.Author)-$($requirement.Name) $($requirement.Version) (required by $($requirement.RequiredBy))"
        $zip = Get-TSPackageArchive -Requirement $requirement -TempDir $TempDir -MainPackage:([bool]$requirement.Main) -PinnedSnapshot:$PinnedSnapshot -PackagePins $PackagePins
        if ([string]$zip -eq 'quit') { return [pscustomobject]@{ Quit=$true; Packages=@(); Failed=@() } }
        if (-not $zip) { $failed.Add("$($requirement.Author)-$($requirement.Name) $($requirement.Version)"); continue }
        do {
            $extract = Join-Path $TempDir ('p' + $packageSequence.ToString('x'))
            $packageSequence++
        } while (Test-Path -LiteralPath $extract)
        $manifest = Expand-TSPackage -ArchivePath $zip -Destination $extract -Label "$($requirement.Name) $($requirement.Version)"
        if ([string]$manifest -eq 'quit') { return [pscustomobject]@{ Quit=$true; Packages=@(); Failed=@() } }
        if (-not $manifest) {
            $failed.Add("$($requirement.Author)-$($requirement.Name) $($requirement.Version)")
            continue
        }
        if ($requirement.Main) {
            $requiredMainFiles = @('plugins\VRMod.dll','patchers\VRPatcher.dll')
            $missingMainFile = @($requiredMainFiles | Where-Object { -not (Test-Path -LiteralPath (Join-Path $extract $_) -PathType Leaf) })
            if ($missingMainFile.Count -gt 0) {
                $failed.Add("$($requirement.Author)-$($requirement.Name) $($requirement.Version)")
                continue
            }
        }

        # Reuse the same live metadata that selected this package. A second
        # request can drift mid-resolution and needlessly repeats every call.
        $status = if($PinnedSnapshot){$null}elseif($requirement.Main){$MainInfo}else{$current}
        $resolved[$key] = [pscustomobject]@{
            Key        = "$($requirement.Author)-$($requirement.Name)"
            Author     = [string]$requirement.Author
            Name       = [string]$requirement.Name
            Version    = [string]$requirement.Version
            Archive    = $zip
            Extract    = $extract
            Deprecated = [bool]($status -and $status.Deprecated)
            Main       = [bool]$requirement.Main
            Dependencies = @($manifest.dependencies)
        }
        foreach ($dependency in @($manifest.dependencies)) {
            $parsed = ConvertFrom-TSDependency -Dependency ([string]$dependency) -RequiredBy ([string]$requirement.Name)
            if ($parsed) { $queue.Enqueue($parsed) }
            else { $failed.Add($key+': invalid publisher dependency '+[string]$dependency) }
        }
    }
    if(-not $failed.Count){try{Test-TSPackageGraph -Packages $resolved}catch{$failed.Add($_.Exception.Message)}}
    return [pscustomobject]@{ Quit=$false; Packages=@($resolved.Values); Failed=@($failed) }
}

function Get-TSPackageInstallLayout {
    param($Package)
    $source=[string]$Package.Extract;$handled=@{}
    $metadata=@('manifest.json','README.md','CHANGELOG.md','INSTALL.txt','LICENSE','LICENSE.md','icon.png')
    foreach($root in @(@{Name='BepInExPack';Target='';Kind='Loader'},@{Name='BepInEx';Target='BepInEx';Kind='BepInEx'})){
        $path=Join-Path $source $root.Name
        if(Test-Path -LiteralPath $path -PathType Container){
            [pscustomobject]@{Source=$path;TargetRelative=$root.Target;Kind=$root.Kind;KeepConfig=$true}
            $handled[$root.Name]=$true
        }
    }
    foreach($route in @('plugins','patchers','core','monomod','config')){
        $path=Join-Path $source $route
        if(-not(Test-Path -LiteralPath $path -PathType Container)){continue}
        $target='BepInEx\'+$route
        if($route -eq 'plugins' -and $Package.Name -eq 'RoR2BepInExPack'){$target+='\'+$Package.Key}
        [pscustomobject]@{Source=$path;TargetRelative=$target;Kind=$(if($route -eq 'config'){'Config'}else{'Runtime'});KeepConfig=($route -eq 'config')}
        $handled[$route]=$true
    }
    foreach($item in @(Get-ChildItem -LiteralPath $source -Force | Where-Object {$_.Name -notin $metadata -and -not $handled.ContainsKey($_.Name)})){
        [pscustomobject]@{Source=$item.FullName;TargetRelative=('BepInEx\plugins\'+$Package.Key+'\'+$item.Name);Kind='Loose';KeepConfig=$false}
    }
}

function Get-TSPackageRuntimeFiles {
    param($Package)
    foreach($mapping in @(Get-TSPackageInstallLayout $Package)){
        if($mapping.Kind -eq 'Config'){continue}
        $isFile=[IO.File]::Exists($mapping.Source)
        $files=if($isFile){@(Get-Item -LiteralPath $mapping.Source)}else{@(Get-ChildItem -LiteralPath $mapping.Source -Recurse -File -Force)}
        foreach($file in $files){
            $tail=if($isFile){''}else{$file.FullName.Substring($mapping.Source.TrimEnd('\').Length+1)}
            $relative=if($tail -and $mapping.TargetRelative){$mapping.TargetRelative+'\'+$tail}elseif($tail){$tail}else{$mapping.TargetRelative}
            if($relative -like 'BepInEx\config\*'){continue}
            # Executable assemblies, native components and data read by these
            # packages come from the selected archives. Personal config remains
            # independently preserved, and package documentation is not a gate.
            if($file.Extension -in '.dll','.exe','.so','.dylib','.bundle','.bin','.dat','.json','.config','.ini','.cfg'){$relative}
        }
    }
}

function Install-TSResolvedPackage {
    param($Package,[string]$GamePath)
    foreach($mapping in @(Get-TSPackageInstallLayout $Package)){
        $destination=if($mapping.TargetRelative){Join-Path $GamePath $mapping.TargetRelative}else{$GamePath}
        if($mapping.Kind -eq 'Config'){
            foreach($file in @(Get-ChildItem -LiteralPath $mapping.Source -Recurse -File -Force)){
                $relative=$file.FullName.Substring($mapping.Source.TrimEnd('\').Length+1)
                $target=Join-Path $destination $relative
                if(Test-Path -LiteralPath $target -PathType Leaf){Write-Info ('Keeping existing config: BepInEx\config\'+$relative);continue}
                [void](Merge-PathItemVerified -Source $file.FullName -Destination $target -Label ($Package.Name+' config '+$relative))
            }
        }elseif($mapping.Kind -eq 'Loose'){
            [void](Merge-PathItemVerified -Source $mapping.Source -Destination $destination -Label ($Package.Name+' '+[IO.Path]::GetFileName($mapping.Source)))
        }else{
            $mergeArguments=@{Source=$mapping.Source;Destination=$destination;Label=($Package.Name+' '+$mapping.Kind+' files')}
            if($mapping.Kind -eq 'Loader'){$mergeArguments.KeepExistingRelativePaths=@('BepInEx\config')}
            elseif($mapping.Kind -eq 'BepInEx'){$mergeArguments.KeepExistingRelativePaths=@('config')}
            [void](Merge-DirectoryTreeVerified @mergeArguments)
        }
    }
}


function Install-ResolvedModSet {
    param(
        [string]$GamePath, $MainInfo, [string]$PathFile, [string]$VersionFile,
        [string]$TempLabel='Current', [array]$CompatibilityRequirements=@(),
        [switch]$PinnedSnapshot, [string]$ReceiptRoot=$PSScriptRoot, [hashtable]$PackagePins=$CONFIRMED_PACKAGE_PINS
    )
    $tempDir=Join-Path $env:TEMP ('r2-'+[IO.Path]::GetRandomFileName())
    [void][IO.Directory]::CreateDirectory($tempDir)
    try {
        $resolution=Resolve-CurrentPackageSet -MainInfo $MainInfo -TempDir $tempDir -CompatibilityRequirements $CompatibilityRequirements -PinnedSnapshot:$PinnedSnapshot -PackagePins $PackagePins
        if($resolution.Quit){return [pscustomobject]@{Quit=$true;Packages=@();Failed=@()}}
        $failed=@($resolution.Failed)
        # Resolve and inspect the whole graph before the first game-file write.
        if($failed.Count){return [pscustomobject]@{Quit=$false;Packages=@($resolution.Packages);Failed=$failed}}
        if(@(Get-Process -Name 'Risk of Rain 2' -ErrorAction SilentlyContinue).Count){throw 'Risk of Rain 2 is running. Close the game completely, then choose Retry.'}
        $ordered=@($resolution.Packages|Sort-Object @{Expression={if($_.Name -eq 'BepInExPack'){0}elseif($_.Main){20}else{10}}},Name)
        $main=@($ordered|Where-Object Main)
        if($main.Count -ne 1 -or -not $ordered.Count){throw 'The publisher dependency graph has no unique main VR package.'}
        $proofRelative=@($ordered|ForEach-Object {Get-TSPackageRuntimeFiles $_}|Sort-Object -Unique)
        if($PinnedSnapshot){$proofRelative+=@('steam_appid.txt')}
        if(-not $proofRelative.Count){throw 'The selected publisher packages contain no functional runtime files.'}
        $completionRoute=if($TempLabel -eq 'Confirmed'){'Depot'}else{$TempLabel}
        $contract=New-PCVRInstallerContract -Id 'risk-of-rain-2' -GameName 'Risk of Rain 2 VR' -Acquisition Thunderstore -Routes @($completionRoute) -RequiredInstalledFileGroups $proofRelative -AntivirusNotice
        if(@($ordered|Where-Object Deprecated).Count){Write-Warn 'Thunderstore marks a selected dependency deprecated. Review the publisher instructions before playing.'}
        if(-not(Test-InstallerTargetWritable -TargetPath $GamePath)){throw ('The game folder is not writable: '+$GamePath)}
        if($PinnedSnapshot){
            # Steam identity is part of this Depot's executable launch route,
            # not an optional action after a success receipt has been written.
            Write-PCVRAtomicText -Path (Join-Path $GamePath 'steam_appid.txt') -Value '632360'
        }
        foreach($pkg in $ordered){
            try {Install-TSResolvedPackage -Package $pkg -GamePath $GamePath;Write-OK ($pkg.Key+' '+$pkg.Version+' files copied.')}
            catch {Write-Fail ($pkg.Key+' could not be copied: '+$_.Exception.Message);$failed+=($pkg.Key+' '+$pkg.Version)}
        }
        $checkFiles={
            param([string]$Phase)
            foreach($relative in $proofRelative){
                $path=Join-Path $GamePath $relative
                $present=[IO.File]::Exists($path)
                Write-PCVRFileCheckResult -Path $path -Present $present -Phase $Phase -DisplayName $relative
                if(-not $present){$relative}
            }
        }
        $missing=@(& $checkFiles 'after-copy')
        if($failed.Count){return [pscustomobject]@{Quit=$false;Packages=$ordered;Failed=@($failed+$missing|Select-Object -Unique)}}
        $proofPaths=@($proofRelative|ForEach-Object {Join-Path $GamePath $_})
        $recover={
            $null=@(& $checkFiles 'before-retry')
            foreach($pkg in $ordered){Install-TSResolvedPackage -Package $pkg -GamePath $GamePath}
            $null=@(& $checkFiles 'after-retry')
        }
        # The survival helper invokes this synchronously while the installation
        # scope is alive. Keep its script session state: GetNewClosure creates
        # a separate module which cannot resolve these local package functions.
        if(-not(Confirm-PlacedFilesSurvive -Paths $proofPaths -GameDir $GamePath -Recopy $recover)){
            return [pscustomobject]@{Quit=$false;Packages=$ordered;Failed=@('Required runtime files are missing. Check the copy result, target path, permissions and security history, then retry.')}
        }
        $missing=@(& $checkFiles 'after-observation')
        if($missing.Count){return [pscustomobject]@{Quit=$false;Packages=$ordered;Failed=$missing}}
        # The runtime record describes this resolved package set, not historical
        # bytes or a fixed publisher inventory. User configuration is not a gate.
        $runtime=[ordered]@{schema=1;route=$TempLabel;version=[string]$main[0].Version;files=$proofRelative;packages=@($ordered|ForEach-Object {[ordered]@{key=$_.Key;version=$_.Version}})}
        Write-PCVRAtomicText -Path (Join-Path $GamePath '.pcvrhub_ror2_runtime.json') -Value ($runtime|ConvertTo-Json -Depth 6 -Compress)
        foreach($pkg in @($ordered|Where-Object {-not $_.Main})){Set-InstalledTSVersion -Key $pkg.Key -Version $pkg.Version -GamePath $GamePath}
        [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $GamePath -Version ([string]$main[0].Version) -Route $completionRoute -InstalledPathReceiptPaths @((Join-Path $ReceiptRoot $PathFile)) -InstalledVersionReceiptPaths @((Join-Path $ReceiptRoot $VersionFile)) -AdditionalVersionReceiptPaths @((Join-Path $GamePath ('BepInEx\.ts_versions\'+$main[0].Key))))
        return [pscustomobject]@{Quit=$false;Packages=$ordered;Failed=@()}
    } finally {
        if([IO.Directory]::Exists($tempDir)){try{Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction Stop}catch{Write-Warn ('Could not remove installer temporary files: '+$tempDir)}}
    }
}


function Show-CurrentFinish {
    param([string]$GamePath, [string]$Version, [array]$Packages, [array]$Failed, [switch]$SeparateDepot, [switch]$LegacyDepot)
    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Magenta
    Write-Host " Installation Summary" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Magenta
    Write-Host ""
    foreach ($pkg in @($Packages | Sort-Object Main, Name)) {
        $installed = Get-InstalledTSVersion -Key $pkg.Key -GamePath $GamePath
        if ($installed -eq $pkg.Version) { Write-Host " [x] $($pkg.Key) $installed" -ForegroundColor Green }
        else { Write-Host " [ ] $($pkg.Key) $($pkg.Version) -- FAILED" -ForegroundColor Red }
    }
    foreach ($name in $Failed) { Write-Host " [ ] $name -- FAILED" -ForegroundColor Red }
    Write-Host ""
    if ($Failed.Count -eq 0) {
        if ($LegacyDepot) {
            Write-Host ' Start with Start Legacy in the Hub or the dedicated desktop shortcut.' -ForegroundColor White
            Write-Host ' Do not launch this depot through Steam; Steam opens the current copy.' -ForegroundColor Gray
            Write-Host ' This legacy route uses SteamVR. Disable Steam Desktop Game Theatre.' -ForegroundColor Gray
        } elseif ($SeparateDepot) {
            Write-Host " Start with" -NoNewline -ForegroundColor White
            Write-Host " Start 1.4.1 " -NoNewline -ForegroundColor Black -BackgroundColor Yellow
            Write-Host "in the Hub, or its dedicated desktop shortcut." -ForegroundColor White
            Write-Host " Do not launch this depot through Steam; Steam opens the current copy." -ForegroundColor Gray
        } else {
            Write-Host " Start with" -NoNewline -ForegroundColor White
            Write-Host " Start in VR " -NoNewline -ForegroundColor Black -BackgroundColor Yellow
            Write-Host "in the Hub, or launch normally through Steam." -ForegroundColor White
        }
        if(-not $LegacyDepot){
            Write-Host " The first launch places the OpenXR native files. If the" -ForegroundColor Gray
            Write-Host " headset stays black that first time, close it and launch again." -ForegroundColor Gray
        }
    } else {
        Write-Warn "This installation is incomplete. Use Retry below to resolve and install the complete package set again."
        return
    }
    Write-Host ""
    Write-Host " Seek and destroy. It's raining again!" -ForegroundColor Magenta
    Write-Host ""
    Pause-User "Press Enter to exit."
}

# -------------------------------------------------------
# OPTION SELECTION
# -------------------------------------------------------
while($true){
try {
Write-Header
Show-AntivirusNotice -Compact
Write-Host ' Close Risk of Rain 2 before continuing.' -ForegroundColor Gray
Write-Host ' Current installs Resurrected VRMod and its current Thunderstore dependencies.' -ForegroundColor Gray
Write-Host ' Current uses OpenXR. Disable Steam Desktop Game Theatre for this game.' -ForegroundColor Gray
Write-Host ' Do not load a second VRMod copy from a mod-manager profile.' -ForegroundColor Gray
Write-Step 1 4 "Select installation mode"
Write-Host "  [1] Current game version - Resurrected VRMod by Blowntobytes" -ForegroundColor White
$currentInfo = Get-TSPackageInfo -Author $CURRENT_AUTHOR -Name $CURRENT_PACKAGE
if (-not $currentInfo) {
    $currentInfo = [pscustomobject]@{
        Author=$CURRENT_AUTHOR; Name=$CURRENT_PACKAGE; Version=$CURRENT_FALLBACK_VERSION
        DownloadUrl="https://thunderstore.io/package/download/$CURRENT_AUTHOR/$CURRENT_PACKAGE/$CURRENT_FALLBACK_VERSION/"
        Deprecated=$false
    }
    Write-Warn "Thunderstore status unavailable - the last known publisher package $CURRENT_FALLBACK_VERSION will be used."
} elseif ($currentInfo.Deprecated) {
    Write-Host "      [DEPRECATED on Thunderstore - current option may be broken]" -ForegroundColor Yellow
} else {
    Write-Host "      [current Steam build / Thunderstore $($currentInfo.Version) / not deprecated]" -ForegroundColor Green
}
Write-Host ""
Write-Host "  [2] Last confirmed working game version (never update) - recommended fallback" -ForegroundColor White
Write-Host "      [game $CONFIRMED_GAME_VERSION / build $CONFIRMED_GAME_BUILD / Resurrected VRMod $CONFIRMED_MOD_VERSION]" -ForegroundColor Gray
Write-Host "      Default game folder: $CONFIRMED_DEFAULT_PATH (or choose another)." -ForegroundColor Gray
if (Test-Path -LiteralPath (Join-Path $CONFIRMED_DEFAULT_PATH $GAME_EXE) -PathType Leaf) {
    Write-Host "      [installed at $CONFIRMED_DEFAULT_PATH]" -ForegroundColor Green
} else {
    Write-Host "      [separate pinned build / not installed]" -ForegroundColor Gray
}
Write-Host ""
Write-Host "  [3] Original legacy depot (never update) - VRMod 2.9.2 by DrBibop" -ForegroundColor White
Write-Host "      Default game folder: $LEGACY_DEFAULT_PATH (or choose another)." -ForegroundColor Gray
if (Test-Path -LiteralPath (Join-Path $LEGACY_DEFAULT_PATH $GAME_EXE) -PathType Leaf) {
    Write-Host "      [installed at $LEGACY_DEFAULT_PATH]" -ForegroundColor Green
} else {
    Write-Host "      [original separate fallback / not installed]" -ForegroundColor Gray
}
Write-Host ""
$mode = ''
while ($mode -notin @('1','2','3')) { $mode = ('' + (Read-Host '  Choice (1, 2 or 3)')).Trim() }

# -------------------------------------------------------
# OPTION 1: CURRENT STEAM VERSION
# -------------------------------------------------------
if ($mode -eq '1') {
    Write-Step 2 4 "Locating the current Risk of Rain 2 install"
    $gamePath = Find-SteamGameFolder -AppId $DEPOT_APPID -SteamFolderNames @('Risk of Rain 2')
    if (-not $gamePath) {
        $gamePath = Get-GameFolderInteractive -GameName 'Risk of Rain 2' -ProbeFile $GAME_EXE `
            -ManualUrl 'https://store.steampowered.com/app/632360/Risk_of_Rain_2/'
    }
    if ($gamePath -in @('quit','skip',$null,'')) {
        Write-Warn "No game folder selected; nothing was changed."
        Pause-User "Press Enter to exit."
        exit 0
    }
    Write-OK "Found: $gamePath"

    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to download and install the current VR package and its dependencies...')

    Write-Step 3 4 "Resolving and installing Thunderstore requirements"
    $result = Install-ResolvedModSet -GamePath $gamePath -MainInfo $currentInfo `
        -PathFile '.installed_path' -VersionFile '.installed_version' -TempLabel 'Current'
    if ($result.Quit) {
        Write-Warn "Installer stopped by request; nothing was installed."
        Pause-User "Press Enter to exit."
        exit 0
    }
    Write-Step 4 4 "Verifying the current-version package set"
    Show-CurrentFinish -GamePath $gamePath -Version $currentInfo.Version -Packages $result.Packages -Failed $result.Failed
    if($result.Failed.Count){throw ('The Current package set is incomplete: '+($result.Failed -join ', '))}
    exit 0
}

# -------------------------------------------------------
# OPTIONS 2 / 3: Steam Depot Download
# -------------------------------------------------------
$depotRoute = if ($mode -eq '2') { 'Confirmed' } else { 'Legacy' }
if ($depotRoute -eq 'Confirmed') {
    $DEPOT_MANIFEST = $CONFIRMED_MANIFEST
    $DEFAULT_PATH = $CONFIRMED_DEFAULT_PATH
} else {
    $DEPOT_MANIFEST = $LEGACY_MANIFEST
    $DEFAULT_PATH = $LEGACY_DEFAULT_PATH
}
$DEPOT_COMMAND = "download_depot $DEPOT_APPID $DEPOT_DEPOTID $DEPOT_MANIFEST"
Write-Step 2 4 "Steam Depot Download"

$depotPath = Find-SteamDepotPath -AppId $DEPOT_APPID -DepotId $DEPOT_DEPOTID -GameExe $GAME_EXE
if ($depotPath) {
    Write-OK "The depot is already downloaded: $depotPath"
    Write-Info "Skipping the Steam Console and download prompts."
} else {
Write-Host "  We need to download a specific older version of Risk of Rain 2 via Steam." -ForegroundColor White
Write-Host ""
Write-Host "  Here's what's about to happen:" -ForegroundColor Cyan
Write-Host "    1) The Steam Console will open automatically" -ForegroundColor White
Write-Host "    2) The download command is already copied to your clipboard" -ForegroundColor White
Write-Host "    3) Paste with Ctrl+V into the Steam Console and hit Enter" -ForegroundColor Yellow
Write-Host "    4) Wait for Steam to finish, then come back here" -ForegroundColor White
Write-Host ""
Write-Host "  When Steam finishes it will show:" -ForegroundColor Gray
Write-Host "    Depot download complete : ...\depot_632361" -ForegroundColor Yellow
Write-Host ""

try { Set-Clipboard -Value $DEPOT_COMMAND -DeferManualFallback } catch {}

Write-Host ""
Write-Host "  ============================================================" -ForegroundColor Yellow
Write-Host "   ACTION REQUIRED - Paste into Steam Console" -ForegroundColor Yellow
Write-Host "  ============================================================" -ForegroundColor Yellow
Write-Host ""
Write-Host "  [OK] Depot command copied to clipboard." -ForegroundColor Yellow
Write-Host ""
Write-Host "  Press Enter to open the Steam Console..." -ForegroundColor Yellow
Write-Host "  Then click the input field, paste (Ctrl+V) and hit Enter." -ForegroundColor Yellow
Write-Host ""
Write-Host ""
if (Get-Process -Name 'VirtualDesktop.Streamer','VirtualDesktop.Server' -ErrorAction SilentlyContinue) {
    Write-Host "  (i) Virtual Desktop users: the Steam Console may not open" -ForegroundColor DarkGray
    Write-Host "      automatically from inside a VD streaming session. If it" -ForegroundColor DarkGray
    Write-Host "      doesn't, open it manually: Steam menu bar - View - Console," -ForegroundColor DarkGray
    Write-Host "      then paste-and-Enter. Alternatively, choose [3] in the" -ForegroundColor DarkGray
    Write-Host "      next menu to use the DepotDownloader fallback." -ForegroundColor DarkGray
    Write-Host ""
}
Pause-User "Press Enter to open the Steam Console..."
[void](Open-PCVRSteamConsole)
Show-PCVRClipboardManualFallback -Text $DEPOT_COMMAND
Write-OK "Steam Console confirmed visible."

Write-Host ""
Pause-User "Press Enter once the Steam depot download is complete..."
}

# -------------------------------------------------------
# Auto-detect depot path from Steam registry
# -------------------------------------------------------
Write-Host ""
Write-Host "  Looking for Steam installation..." -ForegroundColor White

$steamInstallPath = $null
$steamRegPaths = @(
    "HKLM:\SOFTWARE\WOW6432Node\Valve\Steam",
    "HKLM:\SOFTWARE\Valve\Steam",
    "HKCU:\SOFTWARE\Valve\Steam"
)
foreach ($reg in $steamRegPaths) {
    try {
        $p = (Get-ItemProperty -Path $reg -ErrorAction Stop).InstallPath
        if ($p -and (Test-Path $p)) { $steamInstallPath = $p; break }
    } catch {}
}

$probePaths = @(Get-SteamDepotProbePaths -AppId $DEPOT_APPID -DepotId $DEPOT_DEPOTID -AdditionalSteamRoots @($steamInstallPath))
if (-not $depotPath) {
    $depotPath = Find-SteamDepotPath -AppId $DEPOT_APPID -DepotId $DEPOT_DEPOTID -GameExe $GAME_EXE -AdditionalSteamRoots @($steamInstallPath)
    if ($depotPath) { Write-OK "Depot folder found automatically: $depotPath" }
    else { Write-Warn "Depot folder not found yet in any Steam library." }
}

# Fallback: ask user
if (-not $depotPath) {
    $depotPath = Resolve-DepotPath -GameName "Risk of Rain 2" -DepotCommand $DEPOT_COMMAND -GameExe $GAME_EXE -ProbePaths $probePaths -AppId $DEPOT_APPID -DepotId $DEPOT_DEPOTID -Manifest $DEPOT_MANIFEST
    if (-not $depotPath) {
        Write-Fail "No depot folder provided."
        Pause-User "Press Enter to exit..."
        exit 1
    }
}

# -------------------------------------------------------
# STEP 1.5: Move depot to stable folder
# -------------------------------------------------------
# The depot is delivered into steamapps\content\app_<id>\depot_<id>
# which Steam may overwrite during a future depot download. Move
# it to a stable, separate folder under C:\Games\ so the VR
# install survives Steam updates and stays separate from the
# retail RoR2 install.
Write-Step 3 4 "Moving game to stable folder"

Write-Host "  (Recommended. C:\games\ keeps the install off the Steam" -ForegroundColor DarkGray
Write-Host "   library and away from any 'Program Files' UAC weirdness.)" -ForegroundColor DarkGray
Write-Host ""
$targetPath = Select-PCVRDepotInstallPath -DefaultPath $DEFAULT_PATH

$targetParent = Get-PathParentLexical $targetPath
if (-not (Test-InstallerTargetWritable -TargetPath $targetPath)) {
    Write-Fail "The target folder is not writable: $targetParent"
    Pause-User "Press Enter to exit..."; exit 1
}

if (Test-LiteralPathSafe -Path $targetPath -PathType Container) {
    Write-Info "Existing installation found. The depot will be merged; saves, settings and additional mods are preserved."
}

try {
    $parentOfDepot = Get-PathParentLexical $depotPath
    $null = Merge-DirectoryTreeVerified -Source $depotPath -Destination $targetPath -RemoveSource -Label "Risk of Rain 2 depot build"
    Write-OK "Game merged into: $targetPath"
    # Clean up empty app_<id> folder
    try {
        if ((Get-ChildItem $parentOfDepot -Force -ErrorAction SilentlyContinue | Measure-Object).Count -eq 0) {
            Remove-Item $parentOfDepot -Force
        }
    } catch {}
} catch {
    Write-Fail "Move failed: $_"
    Write-Info "The game files are still at: $depotPath"
    Pause-User "Press Enter to exit..."
    exit 1
}

$gamePath = $targetPath

if ($depotRoute -eq 'Confirmed') {
    Write-Step 4 4 "Installing the confirmed package snapshot"
    $result = Install-ResolvedModSet -GamePath $gamePath -MainInfo $CONFIRMED_MAIN_INFO `
        -PathFile '.installed_path_depot' -VersionFile '.installed_version_depot' -TempLabel 'Confirmed' `
        -CompatibilityRequirements $CONFIRMED_COMPATIBILITY_REQUIREMENTS -PinnedSnapshot
    if ($result.Quit) {
        Write-Warn "Installer stopped by request; the depot game files remain available at $gamePath."
        Pause-User "Press Enter to exit."
        exit 0
    }
    $confirmedExe = Join-Path $gamePath $GAME_EXE
    if ($result.Failed.Count -eq 0 -and (Test-Path -LiteralPath $confirmedExe -PathType Leaf)) {
        try {
            $null = New-DesktopShortcut -LnkPath "$env:USERPROFILE\Desktop\Risk of Rain 2 $CONFIRMED_GAME_VERSION VR.lnk" `
                -TargetPath $confirmedExe -WorkingDir $gamePath -IconPath "$confirmedExe,0"
            Write-OK "Desktop shortcut 'Risk of Rain 2 $CONFIRMED_GAME_VERSION VR' created."
        } catch { Write-Warn "Could not create the confirmed-version shortcut: $($_.Exception.Message)" }
    }
    Show-CurrentFinish -GamePath $gamePath -Version $CONFIRMED_MAIN_INFO.Version `
        -Packages $result.Packages -Failed $result.Failed -SeparateDepot
    if($result.Failed.Count){throw ('The confirmed Depot package set is incomplete: '+($result.Failed -join ', '))}
    exit 0
}

Write-Step 4 4 "Installing the frozen original legacy package set"
$legacyMain=[pscustomobject]@{Author='DrBibop';Name='VRMod';Version='2.9.2';Deprecated=$false}
$result=Install-ResolvedModSet -GamePath $gamePath -MainInfo $legacyMain `
    -PathFile '.installed_path_legacy_depot' -VersionFile '.installed_version_legacy_depot' `
    -TempLabel Legacy -PinnedSnapshot -PackagePins $LEGACY_PACKAGE_PINS
if($result.Quit){
    Write-Warn "Installer stopped by request; the depot game files remain available at $gamePath."
    Pause-User 'Press Enter to exit.'
    exit 0
}
if($result.Failed.Count){
    Show-CurrentFinish -GamePath $gamePath -Version '2.9.2' -Packages $result.Packages -Failed $result.Failed -LegacyDepot
    throw ('The original Legacy package set is incomplete: '+($result.Failed -join ', '))
}
$legacyExe=Join-Path $gamePath $GAME_EXE
if([IO.File]::Exists($legacyExe)){
    try{
        $null=New-DesktopShortcut -LnkPath "$env:USERPROFILE\Desktop\Risk of Rain 2 Legacy VR.lnk" -TargetPath $legacyExe -WorkingDir $gamePath -IconPath "$legacyExe,0"
        Write-OK "Desktop shortcut 'Risk of Rain 2 Legacy VR' created."
    }catch{Write-Warn "Could not create the legacy shortcut: $($_.Exception.Message)"}
}
Show-CurrentFinish -GamePath $gamePath -Version '2.9.2' -Packages $result.Packages -Failed $result.Failed -LegacyDepot
exit 0
} catch {
    Write-Fail $_.Exception.Message
    $recovery=Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -InstallerFolder $PSScriptRoot -GameId 'risk-of-rain-2' -RecoveryPageUrl 'https://thunderstore.io/c/riskofrain2/p/Blowntobytes/Resurrected_VRMod/' -LogPath $env:PCVR_HUB_INSTALL_LOG_PATH
    if($recovery.Action -ne 'retry'){throw 'Installer recovery did not request a retry.'}
}
}
