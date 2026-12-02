# User-owned original data is never part of the VR program ownership manifest.
if(-not(Get-Command Wait-PCVRExplicitEnter -ErrorAction SilentlyContinue)){
 . (Join-Path $PSScriptRoot 'InstallerFoundation.ps1')
}
function Get-PCVRRomStorageChoice {
 param([string]$Source,[string]$Destination,[scriptblock]$ReadInput)
 Write-Host ''
 Write-Host '  Keep your original game data in a permanent location.' -ForegroundColor Cyan
 if($Source){Write-Host ('  Selected original: '+$Source)}
 Write-Host ('  [C] Copy into '+$Destination+' (recommended).') -ForegroundColor Green
 Write-Host '      The source stays untouched. Emptying Downloads will not remove the installed copy.'
 Write-Host '  [K] Keep at its current location, without another copy.'
 Write-Host '      It must remain there permanently. Moving or deleting it can stop the game.' -ForegroundColor Yellow
 Write-Host '  [Q] Cancel.'
 while($true){
  $answer=if($ReadInput){[string](& $ReadInput)}else{[string](Read-Host '  C / K / Q (Enter = C)')}
  switch -Regex ($answer.Trim()){
   '^(?i:c|copy)?$' {return 'Copy'}
   '^(?i:k|keep)$' {return 'Keep'}
   '^(?i:q)$' {throw 'Original game storage selection cancelled.'}
   default {Write-Host '  Choose C, K or Q.' -ForegroundColor Yellow}
  }
 }
}
function Get-PCVRRomCompanionFiles {
 param([string]$Source)
 $base=[IO.Path]::GetDirectoryName($Source)
 $boundary=$base.TrimEnd([char[]]'\/')+[IO.Path]::DirectorySeparatorChar
 $files=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
 $pending=[Collections.Generic.Queue[string]]::new();$pending.Enqueue($Source)
 if([IO.Path]::GetExtension($Source) -ieq '.bin'){
  $cue=[IO.Path]::ChangeExtension($Source,'.cue');if([IO.File]::Exists($cue)){$pending.Enqueue($cue)}
 }
 while($pending.Count){
  $file=[IO.Path]::GetFullPath($pending.Dequeue())
  if(-not $file.StartsWith($boundary,[StringComparison]::OrdinalIgnoreCase)){throw 'A disc companion points outside its folder. Select the complete disc folder instead.'}
  if(-not[IO.File]::Exists($file)){throw ('A required disc companion is missing: '+$file)}
  if(-not $files.Add($file)){continue}
  $references=@()
  switch([IO.Path]::GetExtension($file).ToLowerInvariant()){
   '.cue' {foreach($line in [IO.File]::ReadAllLines($file)){if($line -match '^\s*(?i:FILE)\s+(?:"([^"]+)"|(\S+))'){$references+=@($(if($Matches[1]){$Matches[1]}else{$Matches[2]}))}}}
   '.m3u' {$references=@([IO.File]::ReadAllLines($file)|Where-Object {$_ -and $_ -notmatch '^\s*#'}|ForEach-Object {$_.Trim()})}
   '.mds' {$references+=@([IO.Path]::GetFileName([IO.Path]::ChangeExtension($file,'.mdf')))}
   '.ccd' {$references+=@([IO.Path]::GetFileName([IO.Path]::ChangeExtension($file,'.img')));$sub=[IO.Path]::ChangeExtension($file,'.sub');if([IO.File]::Exists($sub)){$references+=@([IO.Path]::GetFileName($sub))}}
  }
  foreach($reference in $references){if([IO.Path]::IsPathRooted($reference)){throw 'A disc companion uses an absolute path. Select the complete game-data folder instead.'};$pending.Enqueue([IO.Path]::Combine([IO.Path]::GetDirectoryName($file),$reference))}
 }
 return @($files)
}
function Copy-PCVRRomData {
 param([string]$Source,[string]$Destination,[scriptblock]$ValidateCopy)
 $Source=[IO.Path]::GetFullPath($Source.Trim().Trim('"').Trim("'"))
 $Destination=[IO.Path]::GetFullPath($Destination)
 $prefix=$Destination.TrimEnd([char[]]'\/')+[IO.Path]::DirectorySeparatorChar
 if(($Source.TrimEnd([char[]]'\/' ).Equals($Destination.TrimEnd([char[]]'\/'),[StringComparison]::OrdinalIgnoreCase) -or $Source.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)) -and ([IO.File]::Exists($Source) -or [IO.Directory]::Exists($Source))){return $Source}
 if(-not[IO.File]::Exists($Source) -and -not[IO.Directory]::Exists($Source)){throw ('Original game data was not found: '+$Source)}
 # A separate directory preserves all CUE/BIN tracks and relative references.
 $folder=[IO.Directory]::Exists($Source)
 if($folder -and $Source.TrimEnd([char[]]'\/') -eq [IO.Path]::GetPathRoot($Source).TrimEnd([char[]]'\/')){throw 'Select the game-data folder, not an entire drive.'}
 $companions=if(-not $folder){@(Get-PCVRRomCompanionFiles $Source)}else{@()}
 $bundle=$companions.Count -gt 1
 $copySource=if($bundle){[IO.Path]::GetDirectoryName($Source)}else{$Source}
 $name=if($bundle){[IO.Path]::GetFileNameWithoutExtension($Source)}else{[IO.Path]::GetFileName($Source.TrimEnd([char[]]'\/'))}
 if(($folder -or $bundle) -and $Destination.StartsWith($copySource.TrimEnd([char[]]'\/')+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'Choose a destination outside the original data folder to avoid copying a folder into itself.'}
 [void][IO.Directory]::CreateDirectory($Destination)
 $target=Join-Path $Destination $name
 if([IO.File]::Exists($target) -or [IO.Directory]::Exists($target)){$target=Join-Path $Destination ([IO.Path]::GetFileNameWithoutExtension($name)+'-'+[guid]::NewGuid().ToString('N').Substring(0,8)+[IO.Path]::GetExtension($name))}

 $partial=$target+'.copy-'+[guid]::NewGuid().ToString('N')
 Write-Host ('  Copying original game data to '+$target+'. Large images or folders may take several minutes...') -ForegroundColor Cyan
 try{
  if($folder -or $bundle){
   if($bundle){
    Write-Host '  Copying the disc image with its referenced tracks and companion files.' -ForegroundColor Yellow
    [void][IO.Directory]::CreateDirectory($partial)
    foreach($file in $companions){$relative=$file.Substring($copySource.Length).TrimStart([char[]]'\/');$placed=Join-Path $partial $relative;[void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($placed));[IO.File]::Copy($file,$placed,$false)}
   }else{Copy-Item -LiteralPath $copySource -Destination $partial -Recurse -ErrorAction Stop}
   $copied=if($bundle){Join-Path $partial ([IO.Path]::GetFileName($Source))}else{$partial}
  }else{[IO.File]::Copy($Source,$partial,$false);$copied=$partial}
  if($ValidateCopy -and -not(& $ValidateCopy $copied)){throw 'The copied original data could not be read. The source was kept.'}
  if($folder -or $bundle){[IO.Directory]::Move($partial,$target)}else{
   if(([IO.FileInfo]$partial).Length -ne ([IO.FileInfo]$Source).Length){throw 'The copy is incomplete. The original was kept.'}
   [IO.File]::Move($partial,$target)
  }
  $result=if($bundle){Join-Path $target ([IO.Path]::GetFileName($Source))}else{$target}
  Write-Host ('  [OK] Permanent original data: '+$result) -ForegroundColor Green
  return $result
 }finally{
  if([IO.File]::Exists($partial)){[IO.File]::Delete($partial)}
  if([IO.Directory]::Exists($partial) -and [IO.Path]::GetFullPath($partial).StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)){Remove-Item -LiteralPath $partial -Recurse -Force}
 }
}
function Request-PCVRPublisherRomStorage {
 param([string]$GameId,[Parameter(Mandatory=$true)][ValidateNotNullOrEmpty()][string]$GameRoot,[string]$SourcePath,[scriptblock]$ReadInput)
 if(-not[IO.Path]::IsPathRooted($GameRoot)){throw 'Choose an absolute, permanent game installation folder before copying original data.'}
 $destination=Join-Path $GameRoot ('ROM\'+$GameId)
 # Existing isolated suites have no interactive publisher. Dedicated storage
 # tests exercise both choices through ReadInput and real temporary data.
 $reader=if($ReadInput){$ReadInput}elseif($env:PCVR_HUB_TEST_MODE -eq '1'){{'K'}}else{$null}
 $choice=Get-PCVRRomStorageChoice -Source $SourcePath -Destination $destination -ReadInput $reader
 if($choice -eq 'Keep'){
  Write-Host '  In the publisher launcher, select your existing permanent original data.' -ForegroundColor Yellow
  return
 }
 while($true){
  $source=if($SourcePath){$SourcePath}else{([string](Read-Host '  Drop your owned ROM / disc image or complete game-data folder here, Q cancels')).Trim().Trim('"').Trim("'")}
  if($source -match '^(?i:q)$'){throw 'Original data selection cancelled.'}
  try{
   $stored=Copy-PCVRRomData -Source $source -Destination $destination
   Write-Host ('  In the publisher launcher, choose this copied data: '+$stored) -ForegroundColor Green
   [void](Wait-PCVRExplicitEnter -Message 'Read the saved location above, then press Enter to continue...')
   return $stored
  }catch{if($SourcePath){throw};Write-Host ('  '+$_.Exception.Message) -ForegroundColor Yellow}
 }
}
