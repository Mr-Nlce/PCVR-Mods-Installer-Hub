# ============================================================
# R.E.P.O. - RepoXR VR Mod Installer
# ============================================================
#
# Option 1: Current game version - downloads latest RepoXR
# and dependencies from Thunderstore, auto-updates on
# subsequent runs.
#
# Option 2: Older game version - uses a pinned Steam depot
# build with RepoXR 1.1.2.
# ============================================================


# Load installer-safety helpers (Invoke-SafeDownload,
# Invoke-InstallerFallback, Get-GameFolderInteractive).
# These replace hard "exit 1" aborts with manual fallback prompts.
. (Join-Path $PSScriptRoot "..\Modules\InstallerSafety.ps1")

$Host.UI.RawUI.WindowTitle = "R.E.P.O. VR Installer"
$ErrorActionPreference = "Stop"

$GAME_NAME = "REPO"
$GAME_EXE = "REPO.exe"
$STEAM_APP = "3241660"
$TS_COMMUNITY = "repo"

$PACKAGES_CURRENT = @(
 @{ Author="BepInEx"; Name="BepInExPack"; FriendlyName="BepInEx" },
 @{ Author="DaXcess"; Name="FixPluginTypesSerialization"; FriendlyName="FixPluginTypesSerialization" },
 @{ Author="DaXcess"; Name="RepoXR"; FriendlyName="RepoXR" }
)

$DEPOT_APPID = "3241660"
$DEPOT_DEPOTID = "3241661"
$DEPOT_MANIFEST = "180069324351455863"
$DEPOT_COMMAND = "download_depot $DEPOT_APPID $DEPOT_DEPOTID $DEPOT_MANIFEST"
$TARGET_NAME = "REPO VR"
$DEFAULT_PARENT = "C:\Games"
$DEFAULT_PATH = Join-PathLexical $DEFAULT_PARENT $TARGET_NAME

$LEGACY_URLS = @{
 BepInEx = "https://thunderstore.io/package/download/BepInEx/BepInExPack/5.4.2304/"
 FPTS = "https://thunderstore.io/package/download/DaXcess/FixPluginTypesSerialization/1.1.0/"
 RepoXR = "https://thunderstore.io/package/download/DaXcess/RepoXR/1.1.2/"
}
$LEGACY_REPOXR_VERSION = "1.1.2"

# -------------------------------------------------------
# Helpers
# -------------------------------------------------------
function Write-Header {
 try { Clear-Host } catch { }
 Write-Host "============================================================" -ForegroundColor Magenta
 Write-Host " R.E.P.O. - RepoXR VR Mod Installer" -ForegroundColor Cyan
 Write-Host " by DaXcess | via Thunderstore" -ForegroundColor Gray
 Write-Host "============================================================" -ForegroundColor Magenta
 Write-Host ""
}
function Write-Step { param($n,$t,$x) Write-Host ""; Write-Host "--- [$n/$t] $x ---" -ForegroundColor Cyan; Write-Host "" }
function Write-Info { param($x) Write-Host " [..] $x" -ForegroundColor Gray }
function Write-Warn { param($x) Write-Host " [!!] $x" -ForegroundColor Yellow }
function Write-Fail { param($x) Write-Host " [XX] $x" -ForegroundColor Red }
function Pause-User { param($text = "Press Enter to continue...", $Color = "Yellow") Write-Host ""; Write-Host " >>> $text " -ForegroundColor Black -BackgroundColor Yellow; Read-Host }

function Get-SteamPath {
 if ($PSVersionTable.PSEdition -eq 'Core' -and $IsLinux -and $env:PCVR_STEAM_ROOT -and (Test-Path -LiteralPath $env:PCVR_STEAM_ROOT)) { return $env:PCVR_STEAM_ROOT } # Linux Hub only
 foreach ($r in @("HKLM:\SOFTWARE\WOW6432Node\Valve\Steam","HKLM:\SOFTWARE\Valve\Steam","HKCU:\SOFTWARE\Valve\Steam")) {
 try { $p=(Get-ItemProperty -Path $r -EA Stop).InstallPath; if($p -and (Test-Path $p)){return $p} } catch {}
 }; return $null
}
function Get-SteamLibraries { param($sp)
 $libs=@($sp); $vdf=Join-Path $sp "steamapps\libraryfolders.vdf"
 if(Test-Path $vdf){ [regex]::Matches((Get-Content $vdf -Raw),'"path"\s+"([^"]+)"') | ForEach-Object {
 $l=$_.Groups[1].Value -replace '\\\\','\'; if(Test-Path $l){$libs+=$l} } }
 return $libs
}
function Get-InstalledVersion { param($packageName,$gamePath)
 $f=Join-Path $gamePath "BepInEx\.ts_versions\$packageName"
 if(Test-LiteralPathSafe -Path $f -PathType Leaf){
  $v=[IO.File]::ReadAllText((ConvertTo-PCVRFileSystemIOPath $f)).Trim()
  $record=Read-RepoPackageFiles $packageName $gamePath
  if($record -and $record.version -eq $v -and (Test-PkgFiles $gamePath $packageName) -and (Test-RepoProgramFiles $gamePath @($record.files))){return $v}
 }; return $null
}
function Set-InstalledVersion { param($packageName,$version,$gamePath)
 $d=Join-Path $gamePath "BepInEx\.ts_versions"
 [void][IO.Directory]::CreateDirectory((ConvertTo-PCVRFileSystemIOPath $d))
 $files=@($script:RepoInstalledFiles[$packageName])
 if(-not $files.Count -or -not (Test-RepoProgramFiles $gamePath $files)){throw "Cannot record incomplete $packageName runtime files."}
 $record=@{schema=1;package=$packageName;version=$version;files=$files}
 [IO.File]::WriteAllText((ConvertTo-PCVRFileSystemIOPath (Join-Path $d ($packageName+'.files.json'))),($record|ConvertTo-Json -Depth 6),[Text.UTF8Encoding]::new($false))
 [IO.File]::WriteAllText((ConvertTo-PCVRFileSystemIOPath (Join-Path $d $packageName)),$version,[Text.UTF8Encoding]::new($false))
}
function Get-TSPackageInfo { param($author,$name)
 try {
  $oldProgress=$ProgressPreference
  try{$ProgressPreference='SilentlyContinue';$d=Invoke-RestMethod -Uri "https://thunderstore.io/api/experimental/package/$author/$name/" -TimeoutSec 20 -ErrorAction Stop}
  finally{$ProgressPreference=$oldProgress}
  $url=[uri][string]$d.latest.download_url
  if($d.latest.version_number -match '^\d+\.\d+\.\d+$' -and $url.Scheme -eq 'https' -and $url.Host -eq 'thunderstore.io'){
   return @{Version=[string]$d.latest.version_number;DownloadUrl=$url.AbsoluteUri;Deprecated=($d.is_deprecated -eq $true);Dependencies=@($d.latest.dependencies)}
  }
 }catch{}
 return $null
}
function Resolve-RepoCurrentPackages {
 $queue=New-Object 'Collections.Generic.Queue[object]'
 $queue.Enqueue(@{Author='DaXcess';Name='RepoXR';Minimum='0.0.0'})
 $resolved=@{};$edges=@{}
 while($queue.Count){
  $req=$queue.Dequeue();$key=$req.Author+'-'+$req.Name
  if($resolved.ContainsKey($key)){
   if([version]$resolved[$key].Info.Version -lt [version]$req.Minimum){throw "$key is below publisher requirement $($req.Minimum)."};continue
  }
  $info=Get-TSPackageInfo $req.Author $req.Name
  if(-not $info){throw "Could not read current Thunderstore requirements for $key. Retry when Thunderstore is reachable. No historical package was substituted."}
  if([version]$info.Version -lt [version]$req.Minimum){throw "$key current version is below publisher requirement $($req.Minimum)."}
  $resolved[$key]=@{Author=$req.Author;Name=$req.Name;FriendlyName=$req.Name;Info=$info}
  $edges[$key]=@()
  foreach($dependency in @($info.Dependencies)){
   if([string]$dependency -notmatch '^([A-Za-z0-9_]+)-([A-Za-z0-9_]+)-(\d+\.\d+\.\d+)$'){throw "Invalid publisher dependency: $dependency"}
   $next=@{Author=$matches[1];Name=$matches[2];Minimum=$matches[3]}
   $edges[$key]+=($next.Author+'-'+$next.Name);$queue.Enqueue($next)
  }
 }
 $visiting=@{};$visited=@{};$ordered=New-Object Collections.Generic.List[object]
 function Visit-RepoPackage([string]$Key){
  if($visiting.ContainsKey($Key)){throw "Cyclic publisher dependency at $Key"}
  if($visited.ContainsKey($Key)){return}
  $visiting[$Key]=$true
  foreach($dependency in $edges[$Key]){Visit-RepoPackage $dependency}
  [void]$visiting.Remove($Key);$visited[$Key]=$true;$ordered.Add($resolved[$Key])
 }
 Visit-RepoPackage 'DaXcess-RepoXR'
 return $ordered.ToArray()
}
function Get-RepoProgramFiles { param($payload)
 foreach($file in @(Get-ChildItem -LiteralPath $payload -Recurse -File -Force)){
  $relative=$file.FullName.Substring($payload.TrimEnd('\').Length+1)
  if($relative -like 'BepInEx\config\*' -or $file.Name -match '^(manifest\.json|icon\.png|README.*|CHANGELOG.*|LICENSE.*|\.doorstop_version)$' -or $file.Extension -in '.md','.txt','.sig','.xml','.pdb'){continue}
  [pscustomobject]@{path=$relative;mayBeEmpty=($file.Length -eq 0)}
 }
}
function Test-RepoProgramFiles { param($root,$files)
 foreach($file in @($files)){
  $relative=[string]$file.path
  if(-not $relative -or [IO.Path]::IsPathRooted($relative) -or $relative -match '(^|[\\/])\.\.([\\/]|$)'){return $false}
  $target=ConvertTo-PCVRFileSystemIOPath ([IO.Path]::Combine($root,$relative))
  if(-not [IO.File]::Exists($target) -or (-not $file.mayBeEmpty -and ([IO.FileInfo]$target).Length -eq 0)){return $false}
 };return $true
}
function Read-RepoPackageFiles { param($packageName,$gamePath)
 try{
  $path=ConvertTo-PCVRFileSystemIOPath ([IO.Path]::Combine($gamePath,'BepInEx','.ts_versions',$packageName+'.files.json'))
  if(-not [IO.File]::Exists($path)){return $null}
  $record=[IO.File]::ReadAllText($path)|ConvertFrom-Json
  if($record.schema -eq 1 -and $record.package -eq $packageName -and @($record.files).Count -gt 0){return $record}
 }catch{};return $null
}
function Get-RepoUnityPdbIdentity { param([string]$Path)
 $reader=$null
 try{
  $reader=[IO.BinaryReader]::new([IO.File]::OpenRead((ConvertTo-PCVRFileSystemIOPath $Path)))
  $stream=$reader.BaseStream
  if($stream.Length -lt 64 -or $reader.ReadUInt16() -ne 0x5a4d){return $null}
  $stream.Position=60;$pe=$reader.ReadUInt32()
  if($pe+24 -gt $stream.Length){return $null}
  $stream.Position=$pe;if($reader.ReadUInt32() -ne 0x4550){return $null}
  $stream.Position=$pe+6;$sections=$reader.ReadUInt16();$stream.Position=$pe+20;$optionalSize=$reader.ReadUInt16()
  $optional=$pe+24;$stream.Position=$optional;$magic=$reader.ReadUInt16()
  $directories=if($magic -eq 0x20b){112}elseif($magic -eq 0x10b){96}else{return $null}
  if($sections -gt 96 -or $optionalSize -lt $directories+56){return $null}
  $stream.Position=$optional+$directories+48;$rva=$reader.ReadUInt32();$size=$reader.ReadUInt32()
  if(-not $rva -or $size -lt 28 -or $size -gt 1048576){return $null}
  $debugOffset=$null
  for($i=0;$i -lt $sections;$i++){
   $stream.Position=$optional+$optionalSize+40*$i+8
   $virtualSize=$reader.ReadUInt32();$address=$reader.ReadUInt32();$rawSize=$reader.ReadUInt32();$raw=$reader.ReadUInt32()
   if($rva -ge $address -and [uint64]$rva -lt ([uint64]$address+[Math]::Max($virtualSize,$rawSize))){$debugOffset=[uint64]$raw+$rva-$address;break}
  }
  if($null -eq $debugOffset -or $debugOffset+$size -gt $stream.Length){return $null}
  for($offset=0;$offset+28 -le $size;$offset+=28){
   $stream.Position=$debugOffset+$offset+12;$kind=$reader.ReadUInt32();$length=$reader.ReadUInt32();[void]$reader.ReadUInt32();$raw=$reader.ReadUInt32()
   if($kind -ne 2 -or $length -lt 24 -or [uint64]$raw+$length -gt $stream.Length){continue}
   $stream.Position=$raw;if($reader.ReadUInt32() -ne 0x53445352){continue}
   $guid=[guid]::new($reader.ReadBytes(16));$age=$reader.ReadUInt32()
   return $guid.ToString('N').ToUpperInvariant()+$age.ToString()
  }
 }catch{}finally{if($reader){$reader.Dispose()}}
 return $null
}
function Update-RepoSerializationCache { param([string]$Payload,[string]$GamePath)
 $relative='BepInEx\config\FixPluginTypesSerialization.cfg'
 $source=ConvertTo-PCVRFileSystemIOPath ([IO.Path]::Combine($Payload,$relative))
 $target=ConvertTo-PCVRFileSystemIOPath ([IO.Path]::Combine($GamePath,$relative))
 if(-not [IO.File]::Exists($source) -or -not [IO.File]::Exists($target)){return}
 $publisher=[IO.File]::ReadAllText($source);$existing=[IO.File]::ReadAllText($target)
 if($existing -match '(?im)^FunctionOffsetLookupType[ \t]*=[ \t]*Manual[ \t]*(?=[\r\n]|$)' -or $existing -match '(?im)^UnityVersionOverride[ \t]*=[ \t]*[^\r\n \t][^\r\n]*'){Write-Info 'Keeping explicit manual serialization offsets or Unity version override.';return}
 $expected=[regex]::Match($publisher,'(?im)^LastDownloadedGUID[ \t]*=[ \t]*([0-9A-F]+)').Groups[1].Value
 $actual=Get-RepoUnityPdbIdentity ([IO.Path]::Combine($GamePath,'UnityPlayer.dll'))
 if(-not $actual -or $actual -cne $expected){Write-Info 'Keeping the serialization cache for this game engine; the publisher cache targets a different Unity build.';return}
 $pattern='(?ims)^\[Cache\][\s\S]*?(?=^\[|\z)';$cache=[regex]::Match($publisher,$pattern);$old=[regex]::Match($existing,$pattern)
 if(-not $cache.Success){return}
 $value=if($old.Success){$existing.Substring(0,$old.Index)+$cache.Value.TrimEnd()+"`r`n`r`n"+$existing.Substring($old.Index+$old.Length)}else{$existing+"`r`n"+$cache.Value}
 [IO.File]::WriteAllText($target,$value,[Text.UTF8Encoding]::new($false))
 Write-Info 'Updated publisher serialization offsets for the matching Unity build. Personal options are kept.'
}
function Get-Zip { param($name,$url,$dest)
 $sources = @($url, "https://web.archive.org/web/0/$url")
 foreach ($u in $sources) {
   Write-Host " Downloading $name from $u ... " -NoNewline -ForegroundColor White
   try {
     Invoke-PCVRWebRequest -Uri $u -OutFile $dest -UseBasicParsing -EA Stop
     Write-Host "OK" -ForegroundColor Green
     return $true
   } catch {
     Write-Host "FAILED" -ForegroundColor Red
   }
 }
 $r = Invoke-InstallerFallback `
        -Action "$name download" `
        -Url "https://thunderstore.io/c/repo/" `
        -Instructions "Find '$name' on the Thunderstore page that just opened, download the latest ZIP, place it at '$dest', then choose Retry." `
        -SkipMessage "Skipped - $name was not downloaded; install is incomplete (questionable result)." `
        -DestFolder (Split-Path "$dest" -Parent) `
        -AllowSkip $true
 if ([string]$r -eq "quit") { Pause-User "Press Enter to exit..."; exit 1 }
 return ((Test-Path $dest) -and ((Get-Item $dest).Length -gt 0))
}
function Get-PkgRequiredFiles { param([string]$packageName)
 switch -Wildcard ($packageName) {
  '*BepInExPack*' { return @('winhttp.dll','BepInEx\core\BepInEx.Preloader.dll') }
  '*FixPluginTypesSerialization*' { return @('BepInEx\patchers\FixPluginTypesSerialization\FixPluginTypesSerialization.dll') }
  '*RepoXR*' { return @('BepInEx\patchers\RepoXR\RepoXR.Preload.dll','BepInEx\plugins\RepoXR\RepoXR.dll') }
  default { return @() }
 }
}
function Get-PkgPayload { param($dest)
 $skip=@("manifest.json","icon.png","README.md","CHANGELOG.md","LICENSE")
 $top=@(Get-ChildItem -LiteralPath $dest|Where-Object{$_.Name -notin $skip})
 $payload=if($top.Count -eq 1 -and $top[0].PSIsContainer -and $top[0].Name -ne "BepInEx"){$top[0].FullName}else{$dest}
 return $payload
}
function Test-PkgFiles { param($root,$packageName)
 foreach($relative in @(Get-PkgRequiredFiles $packageName)) {
  if(-not(Test-LiteralPathSafe -Path (Join-Path $root $relative) -PathType Leaf)){return $false}
 }
 return $true
}
function Stage-Pkg { param($zip,$dest,$packageName)
 while($true) {
  try {
   if(Test-Path -LiteralPath $dest){Remove-Item -LiteralPath $dest -Recurse -Force}
   $zipSafety=Test-ZipArchiveEntrySafety -ArchivePath $zip -DestinationFolder $dest
   if($zipSafety.Inspectable -and -not $zipSafety.Safe){throw "Unsafe archive entry: $($zipSafety.Entry)"}
   $expanded=Expand-ArchiveOrFallback -ArchivePath $zip -DestinationFolder $dest -Label $packageName -SkipMessage 'The package was not extracted.'
   if([string]$expanded -notin @('ok','manual')){throw "Could not extract $packageName."}
   $payload=Get-PkgPayload $dest
   if(-not(Test-PkgFiles $payload $packageName) -or -not @(Get-RepoProgramFiles $payload).Count){
    throw "The selected $packageName ZIP lacks required runtime files. No package files were copied."
   }
   return
  } catch {
   Write-Fail "Package check failed: $($_.Exception.Message)"
   $null=Invoke-InstallerFallback -Action "$packageName package" `
    -Url 'https://thunderstore.io/c/repo/' `
    -Instructions "Download the complete $packageName package and drag its ZIP here." `
    -DestFile $zip -AllowSkip $false
  }
 }
}
function Install-Pkg { param($zip,$dest,$gamePath,$packageName)
 if(-not(Test-Path -LiteralPath $dest)){Stage-Pkg $zip $dest $packageName}
 $payload=Get-PkgPayload $dest
 if(-not(Test-PkgFiles $payload $packageName)){throw "Staged $packageName files changed before copy."}
 $skip=@("manifest.json","icon.png","README.md","CHANGELOG.md","LICENSE")
 Get-ChildItem -LiteralPath $payload|Where-Object{$_.Name -notin $skip}|ForEach-Object{
  $target=Join-Path $gamePath $_.Name
  if($_.Name -ieq 'doorstop_config.ini' -and (Test-LiteralPathSafe -Path $target -PathType Leaf)){Write-Info 'Keeping existing Doorstop configuration.';return}
  $keep=if($_.Name -ieq "BepInEx"){@("config")}else{@()}
  $null=Merge-PathItemVerified -Source $_.FullName -Destination $target -Label "$($_.Name) package files" -KeepExistingRelativePaths $keep
 }
 if($packageName -eq 'DaXcess-FixPluginTypesSerialization'){Update-RepoSerializationCache $payload $gamePath}
 $files=@(Get-RepoProgramFiles $payload)
 if(-not $files.Count -or -not (Test-RepoProgramFiles $gamePath $files)){throw "$packageName program files are missing after copy."}
 if(-not $script:RepoInstalledFiles){$script:RepoInstalledFiles=@{}}
 $script:RepoInstalledFiles[$packageName]=$files
 if(-not(Test-PkgFiles $gamePath $packageName)){throw "$packageName required files are missing after copy."}
}

# -------------------------------------------------------
# STEP 1: Mode selection
# -------------------------------------------------------
Write-Header
Write-Host " RepoXR by DaXcess is a full 6DoF motion-controlled VR mod for R.E.P.O.," -ForegroundColor White
Write-Host " built on Unity's OpenXR plugin. Works in lobbies with non-VR players." -ForegroundColor White
Write-Host ' If required files disappear after copying, setup will offer targeted antivirus recovery.' -ForegroundColor Gray
Write-Host ""
# Check the dependencies of the dependencies. Our package list only
# knows the DIRECT level; Thunderstore knows what those packages require
# in turn. Changes nothing, only reports - see PEAK, where exactly this
# was missing.
try {
    $tsMissing = @(Test-ThunderstoreDependencies -PackageUrls @($LEGACY_URLS.Values))
    Show-ThunderstoreDependencyWarning -Missing $tsMissing
} catch {}

Write-Step 1 4 "Select Installation Mode"

$repoXRDeprecated = $false
$repoXRStatus = ""
try {
 $tsInfo = Get-TSPackageInfo -author "DaXcess" -name "RepoXR"
 if ($tsInfo) {
 $repoXRDeprecated = $tsInfo.Deprecated -eq $true
 if ($repoXRDeprecated) { $repoXRStatus = " [DEPRECATED]" } else { $repoXRStatus = " [OK - v$($tsInfo.Version)]" }
 }
} catch {}

if ($repoXRDeprecated) {
 Write-Host " [1] Current game version (auto-updates from Thunderstore)" -ForegroundColor White
 Write-Host " $repoXRStatus" -ForegroundColor Yellow
} else {
 Write-Host " [1] Current game version (auto-updates from Thunderstore)" -ForegroundColor White
 if ($repoXRStatus) { Write-Host " $repoXRStatus" -ForegroundColor Green }
}
Write-Host ""
# Check whether the legacy depot install already exists at the
# default destination - if so, annotate Option [2] like Option [1]
# already is, so the user can see at a glance which variant is
# present on disk.
$depotInstalledStatus = $null
$depotInstalledColor  = "Gray"
try {
 $depotTargetCheck = Join-PathLexical "C:\Games" "REPO VR"
 $depotExeCheck    = Join-PathLexical $depotTargetCheck "REPO.exe"
 if (Test-Path $depotExeCheck) {
   $depotInstalledStatus = " [installed at $depotTargetCheck]"
   $depotInstalledColor  = "Green"
 } else {
   $depotInstalledStatus = " [not yet installed]"
   $depotInstalledColor  = "Gray"
 }
} catch {}

Write-Host " [2] Older game version (never update), pinned depot / RepoXR 1.1.2" -ForegroundColor White
if ($depotInstalledStatus) { Write-Host " $depotInstalledStatus" -ForegroundColor $depotInstalledColor }
Write-Host " Default game folder: $DEFAULT_PATH (or choose another)." -ForegroundColor Gray
Write-Host " Use this if the current version above is marked as deprecated." -ForegroundColor White
Write-Host ""
$mode = ""
while ($mode -notin @("1","2")) { $mode = (Read-Host " Choice (1 or 2)").Trim() }
$useLegacy = ($mode -eq "2")

# -------------------------------------------------------
# CURRENT VERSION
# -------------------------------------------------------
if (-not $useLegacy) {

 Write-Step 2 4 "Locating R.E.P.O."
 $gamePath = $null
 $sp = Get-SteamPath
 if ($sp) {
 foreach ($lib in (Get-SteamLibraries $sp)) {
 # Lexical: $lib comes from libraryfolders.vdf and may name a drive
 # that no longer exists - Join-Path would resolve it and throw.
 $c=Join-PathLexical $lib "steamapps\common\$GAME_NAME"
 if(Test-LiteralPathSafe -Path (Join-PathLexical $c $GAME_EXE) -PathType Leaf){$gamePath=$c;Write-Info "Found: $gamePath";break}
 }
 }
 if (-not $gamePath) { $gamePath = Find-SteamGameFolder -AppId "3241660" -SteamFolderNames @("REPO") }
 if (-not $gamePath) {
 Write-Warn "R.E.P.O. not found automatically."
 Write-Host " Enter the game folder:" -ForegroundColor White
 while (-not $gamePath) {
 $r=(Read-Host " Path").Trim().Trim('"')
 if(Test-Path(Join-Path $r $GAME_EXE)){$gamePath=$r;Write-Info "Path set: $gamePath"}else{Write-Fail "REPO.exe not found: $r"}
 }
 }

 Write-Step 3 4 "Checking Thunderstore for latest versions"
 $PACKAGES_CURRENT=@(Resolve-RepoCurrentPackages)
 $packageInfos=@{}; $toInstall=@()
 foreach ($pkg in $PACKAGES_CURRENT) {
 $key="$($pkg.Author)-$($pkg.Name)"
 $installed=Get-InstalledVersion -packageName $key -gamePath $gamePath
 Write-Host " $($pkg.FriendlyName) ... " -NoNewline -ForegroundColor White
 $info=$pkg.Info
 if ($info) {
 $packageInfos[$key]=$info
 if($key -eq 'DaXcess-FixPluginTypesSerialization'){Write-Host "checking current runtime cache ($($info.Version))" -ForegroundColor Cyan;$toInstall+=$pkg}
 elseif($installed -eq $info.Version -and (Test-PkgFiles $gamePath $key)){Write-Host "up to date ($($info.Version))" -ForegroundColor Green}
 elseif($installed){Write-Host "update: $installed -> $($info.Version)" -ForegroundColor Yellow;$toInstall+=$pkg}
 else{Write-Host "not installed ($($info.Version))" -ForegroundColor Cyan;$toInstall+=$pkg}
 } else {
 Write-Host "could not check" -ForegroundColor Gray
 if(-not $installed){$toInstall+=$pkg}
 }
 }

 if ($toInstall.Count -eq 0) {
 Write-Host ""; Write-Host " [OK] All packages are up to date!" -ForegroundColor Green; Write-Host ""
 # Continue through the common finish block so path and exact version are
 # repaired even when there was nothing new to download.
 }

 Write-Host ""; Write-Host " $($toInstall.Count) package(s) to install/update." -ForegroundColor White
 Write-Step 4 4 "Installing"
 $tmp=Join-Path $env:TEMP "RepoVRInstaller_$([System.IO.Path]::GetRandomFileName())"
 New-Item -ItemType Directory -Path $tmp|Out-Null
 $failed=@();$staged=@()
 foreach ($pkg in $toInstall) {
 $key="$($pkg.Author)-$($pkg.Name)"; $info=$packageInfos[$key]
 if(-not $info){$failed+=$pkg.FriendlyName;continue}
 $zipDest="$tmp\$key.zip"
 if(-not(Get-Zip "$($pkg.FriendlyName) $($info.Version)" $info.DownloadUrl $zipDest)){$failed+=$pkg.FriendlyName;continue}
 Stage-Pkg $zipDest "$tmp\$key" $key
 $manifestPath=Join-Path "$tmp\$key" 'manifest.json'
 $manifest=Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8|ConvertFrom-Json
 if($manifest.name -ne $pkg.Name -or $manifest.version_number -ne $info.Version -or ((@($manifest.dependencies)|Sort-Object) -join '|') -ne ((@($info.Dependencies)|Sort-Object) -join '|')){throw "$key package manifest disagrees with its current publisher requirements. Retry to resolve the release again."}
 $staged+=@{Package=$pkg;Key=$key;Info=$info;Zip=$zipDest;Folder="$tmp\$key"}
 }
 if($failed.Count -eq 0) {
  foreach($entry in $staged) {
   Install-Pkg $entry.Zip $entry.Folder $gamePath $entry.Key
   Write-Info "$($entry.Package.FriendlyName) $($entry.Info.Version) installed and verified."
  }
  foreach($pkg in $PACKAGES_CURRENT){
   $key="$($pkg.Author)-$($pkg.Name)"
   $files=@(if($script:RepoInstalledFiles -and $script:RepoInstalledFiles.ContainsKey($key)){$script:RepoInstalledFiles[$key]}else{(Read-RepoPackageFiles $key $gamePath).files})
   if(-not(Test-PkgFiles $gamePath $key) -or -not $files.Count -or -not(Test-RepoProgramFiles $gamePath $files)){throw "Complete package check failed for $($pkg.FriendlyName); version markers were not changed."}
  }
  $runtimePaths=@(foreach($pkg in $PACKAGES_CURRENT){
   $key=$pkg.Author+'-'+$pkg.Name
   $files=@(if($script:RepoInstalledFiles -and $script:RepoInstalledFiles.ContainsKey($key)){$script:RepoInstalledFiles[$key]}else{(Read-RepoPackageFiles $key $gamePath).files})
   foreach($file in $files){[IO.Path]::Combine($gamePath,[string]$file.path)}
  })
  $repair={foreach($entry in $staged){Install-Pkg $entry.Zip $entry.Folder $gamePath $entry.Key}}
  if(-not(Confirm-PlacedFilesSurvive -Paths $runtimePaths -GameDir $gamePath -Recopy $repair -NoClear)){throw 'Required R.E.P.O. runtime files remain missing. No version markers were changed.'}
  foreach($entry in $staged){Set-InstalledVersion -packageName $entry.Key -version $entry.Info.Version -gamePath $gamePath}
  $runtimeFiles=@(foreach($pkg in $PACKAGES_CURRENT){(Read-RepoPackageFiles ($pkg.Author+'-'+$pkg.Name) $gamePath).files.path})
  $runtimeFiles=@($runtimeFiles|Sort-Object -Unique)
  $runtimePackages=@(foreach($pkg in $PACKAGES_CURRENT){@{key=($pkg.Author+'-'+$pkg.Name);version=[string]$pkg.Info.Version}})
  $runtimeRecord=@{schema=1;route='Current';version=[string]$packageInfos['DaXcess-RepoXR'].Version;packages=$runtimePackages;files=$runtimeFiles}
  [IO.File]::WriteAllText((ConvertTo-PCVRFileSystemIOPath (Join-Path $gamePath '.pcvrhub_repo_runtime.json')),($runtimeRecord|ConvertTo-Json -Depth 7),[Text.UTF8Encoding]::new($false))
 }
 try{Remove-Item $tmp -Recurse -Force -EA SilentlyContinue}catch{}
 $repoXRVersion = Get-InstalledVersion -packageName "DaXcess-RepoXR" -gamePath $gamePath

} else {

 # -------------------------------------------------------
 # LEGACY VERSION - Steam depot
 # -------------------------------------------------------
 Write-Step 2 4 "Steam Depot Download"

 Write-Host " RepoXR 1.1.2 requires a specific older version of R.E.P.O." -ForegroundColor White
 Write-Host " We download it as a separate copy - your retail install stays untouched." -ForegroundColor White
 Write-Host ""
 try { Set-Clipboard -Value $DEPOT_COMMAND -DeferManualFallback } catch {}

 Write-Host " ============================================================" -ForegroundColor Yellow
 Write-Host " ACTION REQUIRED - Paste into Steam Console" -ForegroundColor Yellow
 Write-Host " ============================================================" -ForegroundColor Yellow
 Write-Host ""
 Write-Host " [OK] Depot command copied to clipboard." -ForegroundColor Yellow
 Write-Host ""
 Write-Host " Press Enter to open the Steam Console..." -ForegroundColor Yellow
 Write-Host " Then click the input field, paste (Ctrl+V) and hit Enter." -ForegroundColor Yellow
 Write-Host ""
 Write-Host ""
 if (Get-Process -Name 'VirtualDesktop.Streamer','VirtualDesktop.Server' -ErrorAction SilentlyContinue) {
 Write-Host " (i) Virtual Desktop users: the Steam Console may not open" -ForegroundColor DarkGray
 Write-Host "     automatically from inside a VD streaming session. If it" -ForegroundColor DarkGray
 Write-Host "     doesn't, open it manually: Steam menu bar - View - Console," -ForegroundColor DarkGray
 Write-Host "     then paste-and-Enter. Alternatively, choose [3] in the" -ForegroundColor DarkGray
 Write-Host "     next menu to use the DepotDownloader fallback." -ForegroundColor DarkGray
 Write-Host ""
 }
# !!! LOOK BEFORE ASKING. Steam keeps a finished depot in
# steamapps\content, so a second run - or a run after a crash - already
# has the files. Prompting first and probing only afterwards sends the
# user to fetch gigabytes that are already on disk. Find-SteamDepotPath
# is cheap and touches nothing.
$script:PreFoundDepot = Find-SteamDepotPath -AppId $DEPOT_APPID -DepotId $DEPOT_DEPOTID -GameExe $GAME_EXE
if ($script:PreFoundDepot) {
    Write-OK "The depot is already downloaded: $script:PreFoundDepot"
    Write-Info "Skipping the download - nothing to fetch again."
}
if (-not $script:PreFoundDepot) {

 Pause-User "Press Enter to open the Steam Console..."
 [void](Open-PCVRSteamConsole)
 Show-PCVRClipboardManualFallback -Text $DEPOT_COMMAND
}
 Pause-User "Press Enter once the Steam depot download is complete..."

 $sp = Get-SteamPath
 $probePaths = @(Get-SteamDepotProbePaths -AppId $DEPOT_APPID -DepotId $DEPOT_DEPOTID -AdditionalSteamRoots @($sp))
 $depotPath = Find-SteamDepotPath -AppId $DEPOT_APPID -DepotId $DEPOT_DEPOTID -GameExe $GAME_EXE -AdditionalSteamRoots @($sp)
 if ($depotPath) { Write-Info "Depot found: $depotPath" }
 if (-not $depotPath) {
 $depotPath = Resolve-DepotPath -GameName "R.E.P.O." -DepotCommand $DEPOT_COMMAND -GameExe $GAME_EXE -ProbePaths $probePaths -AppId $DEPOT_APPID -DepotId $DEPOT_DEPOTID -Manifest $DEPOT_MANIFEST
 if (-not $depotPath) {
 Write-Fail "No depot folder provided."
 Pause-User "Press Enter to exit..."
 exit 1
 }
 }

 Write-Step 3 4 "Moving to stable folder"

 Write-Host " (Recommended. C:\games\ keeps the install off the Steam" -ForegroundColor DarkGray
 Write-Host "  library and away from any 'Program Files' UAC weirdness.)" -ForegroundColor DarkGray
 Write-Host ""
 $targetPath = Select-PCVRDepotInstallPath -DefaultPath $DEFAULT_PATH

 $targetParent = Get-PathParentLexical $targetPath
 if (-not (Test-InstallerTargetWritable -TargetPath $targetPath)) {
 Write-Fail "The target folder is not writable: $targetParent"
 Pause-User "Press Enter to exit..."; exit 1
 }

 if (Test-LiteralPathSafe -Path $targetPath -PathType Container) {
 Write-Warn "Folder already exists: $targetPath"
 Write-Info "Merging the pinned build; saves, BepInEx configs/plugins and other additional files are preserved."
 }
 $null = Merge-DirectoryTreeVerified -Source $depotPath -Destination $targetPath -RemoveSource -Label "REPO depot build"
 Write-Info "Installed at: $targetPath"
 try{$pd=Get-PathParentLexical $depotPath;if((Get-ChildItem -LiteralPath $pd -Force|Measure-Object).Count -eq 0){Remove-Item -LiteralPath $pd -Force}}catch{}
 $gamePath = $targetPath

 # MANDATORY: steam_appid.txt next to the EXE. Without this, Steam
 # intercepts the EXE launch and prompts to install the game.
 try { Set-Content -Path (Join-Path $gamePath "steam_appid.txt") -Value $DEPOT_APPID -Encoding ASCII -NoNewline -Force } catch {}

 Write-Step 4 4 "Installing RepoXR 1.1.2"
 $tmp=Join-Path $env:TEMP "RepoVRInstaller_$([System.IO.Path]::GetRandomFileName())"
 New-Item -ItemType Directory -Path $tmp|Out-Null
 $failed=@()

 if(Get-Zip "BepInEx 5.4.2304" $LEGACY_URLS.BepInEx "$tmp\bep.zip"){
 Install-Pkg "$tmp\bep.zip" "$tmp\bep" $gamePath 'BepInEx-BepInExPack'
 if(Test-Path(Join-Path $gamePath "winhttp.dll")){Write-Info "BepInEx OK."}else{$failed+="BepInEx"}
 }else{$failed+="BepInEx"}

 if(Get-Zip "FixPluginTypesSerialization 1.1.0" $LEGACY_URLS.FPTS "$tmp\fpts.zip"){
 Install-Pkg "$tmp\fpts.zip" "$tmp\fpts" $gamePath 'DaXcess-FixPluginTypesSerialization'
 if(Test-PkgFiles $gamePath 'DaXcess-FixPluginTypesSerialization'){Write-Info "FixPluginTypesSerialization OK."}else{$failed+="FixPluginTypesSerialization"}
 }else{$failed+="FixPluginTypesSerialization"}

 if(Get-Zip "RepoXR 1.1.2" $LEGACY_URLS.RepoXR "$tmp\repo.zip"){
 Install-Pkg "$tmp\repo.zip" "$tmp\repo" $gamePath 'DaXcess-RepoXR'
 if(Test-Path(Join-Path $gamePath "BepInEx\plugins\RepoXR\RepoXR.dll")){Write-Info "RepoXR OK."}else{$failed+="RepoXR"}
 }else{$failed+="RepoXR"}

 try{Remove-Item $tmp -Recurse -Force -EA SilentlyContinue}catch{}
 $repoXRVersion = $LEGACY_REPOXR_VERSION

 # Desktop shortcut for Mode 2 - same pattern as other DepotInstall
 # games. We launch REPO.exe directly from C:\Games\REPO VR\ with
 # the checksum-skip launch arg baked in, so the user doesn't need
 # to set a Steam launch option (which would apply to the retail
 # install in steamapps\common\REPO instead of this legacy depot).
 $repoExe = Join-Path $gamePath $GAME_EXE
 if (Test-Path $repoExe) {
 try {
 $desktopPath = [Environment]::GetFolderPath("Desktop")
  $sc = New-DesktopShortcut -LnkPath (Join-Path $desktopPath "REPO VR.lnk") -TargetPath $repoExe -WorkingDir $gamePath -IconPath "$repoExe,0" -Arguments "--repoxr-skip-checksum=$LEGACY_REPOXR_VERSION" -Description "R.E.P.O. VR (RepoXR 1.1.2 legacy build)"
 Write-Info "Desktop shortcut created: REPO VR"
 } catch {
 Write-Warn "Could not create shortcut: $_"
 }
 }
}

# Launch option - only for Mode 1 (current Steam-native install).
# Mode 2 already has a desktop shortcut with the launch arg baked in,
# so the user doesn't need to set a Steam launch option.
if (-not $useLegacy -and $repoXRVersion) {
 $launchOpt = "--repoxr-skip-checksum=$repoXRVersion"
 try{Set-Clipboard -Value $launchOpt -DeferManualFallback}catch{}
 Write-Host ""
 Write-Host " ============================================================" -ForegroundColor Yellow
 Write-Host " ACTION REQUIRED - Steam Launch Option" -ForegroundColor Yellow
 Write-Host " ============================================================" -ForegroundColor Yellow
 Write-Host ""
 Write-Host " [OK] Launch parameter copied to clipboard." -ForegroundColor Yellow
 Write-Host ""
 Write-Host " (--repoxr-skip-checksum=$repoXRVersion)" -ForegroundColor Gray
 Write-Host ""
 Write-Host " Press Enter to open Steam Launch Options..." -ForegroundColor Yellow
 Write-Host " Then paste (Ctrl+V) and close Properties." -ForegroundColor Yellow
 Write-Host ""
 Pause-User "Press Enter to open Steam Launch Options..."
 Start-Process "steam://gameproperties/$STEAM_APP"
 try{Set-Clipboard -Value $launchOpt -DeferManualFallback}catch{}
 Show-PCVRClipboardManualFallback -Text $launchOpt
 Pause-User "Press Enter once you have pasted the launch option and closed Properties..."
}

$repoProof = Join-Path $gamePath "BepInEx\plugins\RepoXR\RepoXR.dll"
$repoComplete = ($repoXRVersion -and $failed.Count -eq 0 -and
    (Test-PkgFiles $gamePath 'BepInEx-BepInExPack') -and
    (Test-PkgFiles $gamePath 'DaXcess-FixPluginTypesSerialization') -and
    (Test-PkgFiles $gamePath 'DaXcess-RepoXR'))
if ($repoComplete) {
 try { Set-Content -Path (Join-Path $PSScriptRoot ".installed_path") -Value $gamePath -Encoding UTF8 -Force } catch {}
 try { Set-Content -LiteralPath (Join-Path $PSScriptRoot ".installed_version") -Value $repoXRVersion -Encoding UTF8 -Force } catch {}
 Save-InstalledStamp -GameDir $gamePath -Version $repoXRVersion
}

# Summary
Write-Host ""
Write-Host "============================================================" -ForegroundColor Magenta
Write-Host " Installation Summary" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Magenta
Write-Host ""
if ($useLegacy) {
 foreach ($m in @("BepInEx","FixPluginTypesSerialization","RepoXR")) {
 if($m -notin $failed -and (Test-PkgFiles $gamePath $(switch($m){'BepInEx'{'BepInEx-BepInExPack'} 'FixPluginTypesSerialization'{'DaXcess-FixPluginTypesSerialization'} 'RepoXR'{'DaXcess-RepoXR'}}))){Write-Host " [x] $m" -ForegroundColor Green}
 else{Write-Host " [ ] $m -- FAILED" -ForegroundColor Red}
 }
} else {
 foreach ($pkg in $PACKAGES_CURRENT) {
 $key="$($pkg.Author)-$($pkg.Name)"
 $v=Get-InstalledVersion -packageName $key -gamePath $gamePath
 if($v -and $pkg.FriendlyName -notin $failed -and (Test-PkgFiles $gamePath $key)){Write-Host " [x] $($pkg.FriendlyName) $v" -ForegroundColor Green}
 else{Write-Host " [ ] $($pkg.FriendlyName) -- FAILED" -ForegroundColor Red}
 }
}
Write-Host ""
if ($repoComplete) {
 Write-Host " Start SteamVR before launching R.E.P.O." -ForegroundColor White
 Write-Host " Launch with" -NoNewline -ForegroundColor White; Write-Host " Start in VR " -NoNewline -ForegroundColor Black -BackgroundColor Yellow; Write-Host "in the Hub, or via Steam normally." -ForegroundColor White
} else {
 Write-Fail "Installation incomplete. A VR Ready receipt was not written."
}
Write-Host ""
Write-Host " Issues: https://github.com/DaXcess/RepoXR" -ForegroundColor Gray
Write-Host ""
Write-Host " Ready to extract valuables. In VR." -ForegroundColor Magenta
Write-Host ""
Pause-User "Press Enter to exit."
