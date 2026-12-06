# Safe, game-side ownership manifests for small drop-in VR mods.
# The manifest records only files copied by the selected mod package. Shared
# loaders can be installed outside this helper and are therefore never removed.
if (-not (Get-Command Get-FileHash -ErrorAction SilentlyContinue)) {
    $pcvrUtilityModule = Join-Path $PSHOME 'Modules\Microsoft.PowerShell.Utility\Microsoft.PowerShell.Utility.psd1'
    if (Test-Path -LiteralPath $pcvrUtilityModule -PathType Leaf) {
        Import-Module $pcvrUtilityModule -Global -Force -ErrorAction Stop
    }
    Remove-Variable pcvrUtilityModule -ErrorAction SilentlyContinue
}

function global:ConvertTo-PCVROwnedIOPath {
    param([Parameter(Mandatory=$true)][string]$Path,[switch]$Force)
    if([IO.Path]::DirectorySeparatorChar -ne '\' -or $Path.StartsWith('\\?\') -or (-not $Force -and $Path.Length -lt 248)){return $Path}
    $absolute=[IO.Path]::GetFullPath($Path)
    if($absolute.StartsWith('\\')){return '\\?\UNC\'+$absolute.Substring(2)}
    return '\\?\'+$absolute
}

function global:Assert-PCVROwnedRelativePath {
    param([Parameter(Mandatory=$true)][string]$Relative)
    if ([string]::IsNullOrWhiteSpace($Relative) -or [IO.Path]::IsPathRooted($Relative) -or
        $Relative -match '[:\x00-\x1F]' -or $Relative -match '(^|[\\/])\.{1,2}([\\/]|$)' -or
        $Relative -match '^[\\/]' -or $Relative -match '[\\/]$') {
        throw "Unsafe owned file path in manifest: $Relative"
    }
    return $Relative.Replace('/','\')
}
function global:Join-OwnedRelativePath {
    param([Parameter(Mandatory=$true)][string]$Root,[Parameter(Mandatory=$true)][string]$Relative)
    $Relative=Assert-PCVROwnedRelativePath -Relative $Relative
    $value=$Root
    foreach($part in @($Relative -split '[\\/]' | Where-Object { $_ })) { $value=[IO.Path]::Combine($value,$part) }
    return (ConvertTo-PCVROwnedIOPath $value)
}

function global:Install-OwnedModPayload {
    param(
        [Parameter(Mandatory=$true)][string]$SourceRoot,
        [Parameter(Mandatory=$true)][string]$GameRoot,
        [Parameter(Mandatory=$true)][string]$Identity,
        [string[]]$IncludeRelativePrefixes = @(),
        [string[]]$SkipRelativePaths = @(),
        [string[]]$KeepExistingRelativePaths = @(),
        # Narrow opt-in for publisher-owned/generated files which the
        # publisher's own launcher legitimately rewrites after installation
        # (for example an API-layer manifest receiving an absolute DLL path).
        # Personal configuration is preserved by default. An explicit opt-in
        # can place a configuration the caller has already merged deliberately.
        [string[]]$ReplaceChangedOwnedRelativePaths = @(),
        [switch]$AdoptIdenticalExisting,
        # Reconcile a publisher file already updated outside the Hub while
        # keeping its original backup and protecting unrelated local edits.
        [switch]$ReconcileIdenticalOwnedFiles,
        # The caller has scoped the payload to its dedicated runtime files.
        [switch]$NoOriginalBackup,
        [string]$FirstRelativePath,
        [string]$ProgressLabel = ''
    )
    $manifest = ConvertTo-PCVROwnedIOPath (Join-Path $GameRoot ".pcvrhub_${Identity}_ownership.csv")
    $backupRoot = ConvertTo-PCVROwnedIOPath (Join-Path $GameRoot ".pcvrhub_${Identity}_backup")
    $old = @{}
    if (Test-Path -LiteralPath $manifest -PathType Leaf) {
        foreach ($row in @(Import-Csv -LiteralPath $manifest -ErrorAction Stop)) {
            $relative=Assert-PCVROwnedRelativePath -Relative ([string]$row.RelativePath)
            if($old.ContainsKey($relative)){throw "Duplicate owned file path in manifest: $relative"}
            if(-not $row.PSObject.Properties['PreserveOnUninstall']){Add-Member -InputObject $row -MemberType NoteProperty -Name PreserveOnUninstall -Value $null}
            $old[$relative] = $row
        }
    }
    $skip = @($SkipRelativePaths | ForEach-Object { ([string]$_).Replace('/','\').Trim('\') })
    $include = @($IncludeRelativePrefixes | ForEach-Object { ([string]$_).Replace('/','\').Trim('\') })
    $keep = @($KeepExistingRelativePaths | ForEach-Object { ([string]$_).Replace('/','\').Trim('\') })
    $replaceChangedOwned = @($ReplaceChangedOwnedRelativePaths | ForEach-Object { ([string]$_).Replace('/','\').Trim('\') })
    $rows = New-Object System.Collections.Generic.List[object]
    $sourceIoRoot = ConvertTo-PCVROwnedIOPath $SourceRoot -Force
    $sourceFiles = @(Get-ChildItem -LiteralPath $sourceIoRoot -Recurse -File -ErrorAction Stop)
    $sourceBase=[IO.Path]::GetFullPath($sourceIoRoot).TrimEnd([char[]]"\/")
    if ($FirstRelativePath) {
        $firstFile = [IO.Path]::Combine($sourceBase, (Assert-PCVROwnedRelativePath -Relative $FirstRelativePath))
        $sourceFiles = @($sourceFiles | Where-Object FullName -EQ $firstFile) +
            @($sourceFiles | Where-Object FullName -NE $firstFile)
    }
    $progressIndex = 0
    try {
      foreach ($file in $sourceFiles) {
        $progressIndex++
        if ($ProgressLabel) {
            $percent = if ($sourceFiles.Count -gt 0) { [Math]::Min(100, [int](($progressIndex * 100) / $sourceFiles.Count)) } else { 100 }
            Write-Progress -Activity $ProgressLabel -Status ("Copying file {0} of {1}" -f $progressIndex, $sourceFiles.Count) -PercentComplete $percent -CurrentOperation $file.Name
        }
        $relative = $file.FullName.Substring($sourceBase.Length + 1).Replace('/','\')
        $sourceIo = ConvertTo-PCVROwnedIOPath $file.FullName
        if ($include.Count -gt 0) {
            $included = $false
            foreach ($prefix in $include) {
                if ($relative.Equals($prefix, [StringComparison]::OrdinalIgnoreCase) -or $relative.StartsWith($prefix + '\', [StringComparison]::OrdinalIgnoreCase)) { $included=$true; break }
            }
            if (-not $included) { continue }
        }
        if ($skip -contains $relative) { continue }
        $target = Join-OwnedRelativePath $GameRoot $relative
        $prior = $old[$relative]
        $personalConfig=([IO.Path]::GetExtension($relative) -in @('.cfg','.ini','.toml')) -or
            ([IO.Path]::GetFileName($relative) -match '(?i)^(?:settings|config|controls|user[_-]config)(?:[._-][^\\/]*)?[.]json$') -or
            ($prior -and [IO.Path]::GetFileName($relative) -match '(?i)^bindings(?:[._-][^\\/]*)?[.]json$')
        $preserveOnUninstall=($prior -and [string]$prior.PreserveOnUninstall -eq 'True')
        if($personalConfig -and $prior -and $replaceChangedOwned -contains $relative -and [IO.File]::Exists($target)){
            # Older manifests did not retain the fact that a caller merged
            # personal edits. Their installed hash may already include them.
            if([string]$prior.PreserveOnUninstall -eq '' -or (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -ine [string]$prior.InstalledSha256){$preserveOnUninstall=$true}
        }
        $preserveConfig=$false
        if($personalConfig -and $replaceChangedOwned -notcontains $relative -and [IO.File]::Exists($target)){
            $preserveConfig=(-not $prior -or -not $prior.InstalledSha256 -or
                (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -ine [string]$prior.InstalledSha256)
        }
        if ((($keep -contains $relative) -or $preserveConfig) -and (Test-Path -LiteralPath $target -PathType Leaf)) {
            # KeepExisting is also an update promise.  If this file belonged
            # to the previous install, retain its ownership row so the later
            # retired-file pass cannot mistake the preserved configuration
            # for a file removed by the publisher's new package.
            if ($prior) { $rows.Add($prior) }
            continue
        }
        $hadOriginal = $false
        if ($prior) {
            $hadOriginal = ([string]$prior.HadOriginal -eq 'True')
            # Owned program files can be changed by the publisher updater.
            # Replace them with the selected package; retain the first original
            # backup. Personal settings were handled before this branch.
        } elseif (Test-Path -LiteralPath $target -PathType Leaf) {
            # A standalone build installed by an older Hub may predate ownership
            # manifests.  When its file is byte-identical to the freshly
            # downloaded official payload, adopt it as mod-owned instead of
            # backing the mod up as if it were an original game file.  This is
            # opt-in; normal game-folder installs retain the conservative rule.
            $identicalExisting = $false
            if ($AdoptIdenticalExisting) {
                try { $identicalExisting = ((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -eq (Get-FileHash -LiteralPath $sourceIo -Algorithm SHA256).Hash) } catch {}
            }
            if (-not $identicalExisting -and -not $NoOriginalBackup) {
                $hadOriginal = $true
                $backup = Join-OwnedRelativePath $backupRoot $relative
                $parent = Split-Path $backup -Parent
                if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
                Copy-Item -LiteralPath $target -Destination $backup -Force -ErrorAction Stop
            }
        }
        $parent = Split-Path $target -Parent
        if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
        Copy-Item -LiteralPath $sourceIo -Destination $target -Force -ErrorAction Stop
        if ((Get-Item -LiteralPath $target).Length -ne $file.Length) { throw "Copy verification failed: $relative" }
        $rows.Add([pscustomobject]@{
            RelativePath=$relative
            HadOriginal=$hadOriginal
            InstalledSha256=(Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
            PreserveOnUninstall=$preserveOnUninstall
        })
      }
    } finally {
        if ($ProgressLabel) { Write-Progress -Activity $ProgressLabel -Completed }
    }

    # Retire files dropped by a newer upstream package, but only when the
    # previous installed hash proves the destination is still ours.
    $newNames = @($rows | ForEach-Object RelativePath)
    foreach ($prior in $old.Values) {
        $relative = [string]$prior.RelativePath
        if ($newNames -contains $relative) { continue }
        $target = Join-OwnedRelativePath $GameRoot $relative
        # A publisher may stop shipping a still-preserved file, for example
        # Cyberpunk's previous native loader. KeepExisting also applies here.
        if(($keep -contains $relative) -or ([string]$prior.PreserveOnUninstall -eq 'True')){
            if(Test-Path -LiteralPath $target -PathType Leaf){$rows.Add($prior)}
            continue
        }
        if (-not (Test-Path -LiteralPath $target -PathType Leaf)) {
            $backup = Join-OwnedRelativePath $backupRoot $relative
            if (([string]$prior.HadOriginal -eq 'True') -and (Test-Path -LiteralPath $backup -PathType Leaf)) {
                $parent=Split-Path $target -Parent
                if(-not(Test-Path -LiteralPath $parent)){New-Item -ItemType Directory -Path $parent -Force|Out-Null}
                Copy-Item -LiteralPath $backup -Destination $target -Force -ErrorAction Stop
            }
            continue
        }
        if ((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -ne [string]$prior.InstalledSha256) {
            $rows.Add($prior); continue
        }
        $backup = Join-OwnedRelativePath $backupRoot $relative
        if (([string]$prior.HadOriginal -eq 'True') -and (Test-Path -LiteralPath $backup -PathType Leaf)) {
            Copy-Item -LiteralPath $backup -Destination $target -Force -ErrorAction Stop
        } else {
            Remove-Item -LiteralPath $target -Force -ErrorAction Stop
        }
    }
    $tmp = "$manifest.new"
    $rows | Export-Csv -LiteralPath $tmp -NoTypeInformation -Encoding UTF8
    Move-Item -LiteralPath $tmp -Destination $manifest -Force
    return $manifest
}

function global:Uninstall-OwnedModPayload {
    param(
        [Parameter(Mandatory=$true)][string]$GameRoot,
        [Parameter(Mandatory=$true)][string]$Identity,
        [hashtable]$ParkedAlternates = @{}
    )
    $manifest = ConvertTo-PCVROwnedIOPath (Join-Path $GameRoot ".pcvrhub_${Identity}_ownership.csv")
    $backupRoot = ConvertTo-PCVROwnedIOPath (Join-Path $GameRoot ".pcvrhub_${Identity}_backup")
    if (-not (Test-Path -LiteralPath $manifest -PathType Leaf)) { return [pscustomobject]@{Removed=0;Restored=0;Preserved=0;Found=$false} }
    $remaining = New-Object System.Collections.Generic.List[object]
    $removed=0; $restored=0; $preserved=0
    $manifestRows=@(Import-Csv -LiteralPath $manifest -ErrorAction Stop)
    $seen=@{}
    foreach($row in $manifestRows){
        $relative=Assert-PCVROwnedRelativePath -Relative ([string]$row.RelativePath)
        if($seen.ContainsKey($relative)){throw "Duplicate owned file path in manifest: $relative"}
        $seen[$relative]=$true
    }
    foreach ($row in $manifestRows) {
        $relative = [string]$row.RelativePath
        $target = Join-OwnedRelativePath $GameRoot $relative
        if (-not (Test-Path -LiteralPath $target -PathType Leaf) -and $ParkedAlternates.ContainsKey($relative)) {
            $parkedRelative = [string]$ParkedAlternates[$relative]
            $parked = Join-OwnedRelativePath $GameRoot $parkedRelative
            if (Test-Path -LiteralPath $parked -PathType Leaf) { $target=$parked }
        }
        if (-not (Test-Path -LiteralPath $target -PathType Leaf)) {
            $backup = Join-OwnedRelativePath $backupRoot $relative
            if (([string]$row.HadOriginal -eq 'True') -and (Test-Path -LiteralPath $backup -PathType Leaf)) {
                $liveTarget=Join-OwnedRelativePath $GameRoot $relative
                $parent=Split-Path $liveTarget -Parent
                if(-not(Test-Path -LiteralPath $parent)){New-Item -ItemType Directory -Path $parent -Force|Out-Null}
                Copy-Item -LiteralPath $backup -Destination $liveTarget -Force -ErrorAction Stop
                $restored++
            }
            continue
        }
        if($row.PSObject.Properties['PreserveOnUninstall'] -and [string]$row.PreserveOnUninstall -eq 'True'){
            $remaining.Add($row); $preserved++; continue
        }
        if ((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -ne [string]$row.InstalledSha256) {
            $remaining.Add($row); $preserved++; continue
        }
        $backup = Join-OwnedRelativePath $backupRoot $relative
        if (([string]$row.HadOriginal -eq 'True') -and (Test-Path -LiteralPath $backup -PathType Leaf)) {
            $liveTarget=Join-OwnedRelativePath $GameRoot $relative
            Copy-Item -LiteralPath $backup -Destination $liveTarget -Force -ErrorAction Stop
            if ($target -ne $liveTarget) { Remove-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue }
            $restored++
        } else {
            Remove-Item -LiteralPath $target -Force -ErrorAction Stop
            $removed++
        }
    }
    if ($remaining.Count -gt 0) {
        $remaining | Export-Csv -LiteralPath "$manifest.new" -NoTypeInformation -Encoding UTF8
        Move-Item -LiteralPath "$manifest.new" -Destination $manifest -Force
    } else {
        Remove-Item -LiteralPath $manifest -Force -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $backupRoot) { Remove-Item -LiteralPath (ConvertTo-PCVROwnedIOPath $backupRoot -Force) -Recurse -Force -ErrorAction SilentlyContinue }
    }
    return [pscustomobject]@{Removed=$removed;Restored=$restored;Preserved=$preserved;Found=$true}
}
