param([string]$GameDirectory)
$ErrorActionPreference='Stop'
if(-not $GameDirectory){$GameDirectory=Split-Path $PSScriptRoot -Parent}
try{
 if(Get-Process -Name Cyberpunk2077 -ErrorAction SilentlyContinue){throw 'Close Cyberpunk 2077, then retry Uninstall.'}
 $helpers=Join-Path $PSScriptRoot 'OwnedModFiles.ps1'
 if(-not(Test-Path -LiteralPath $helpers)){$helpers=Join-Path $PSScriptRoot '..\Modules\OwnedModFiles.ps1'}
 . $helpers
 $shortcutModule=Join-Path $PSScriptRoot 'GameShortcut.ps1'
 if(-not [IO.File]::Exists($shortcutModule)){$shortcutModule=Join-Path $PSScriptRoot '..\Modules\GameShortcut.ps1'}
 if([IO.File]::Exists($shortcutModule)){. $shortcutModule}
 Write-Host '  Remove the VR mod from this game copy? Your saves, settings and other game copy are kept.' -ForegroundColor Yellow
 Write-Host '  If Depot saves are active, the launcher restores your separate Current save profile first.' -ForegroundColor White
 if((''+(Read-Host '  Type REMOVE to continue')).Trim() -cne 'REMOVE'){return}
 . (Join-Path $PSScriptRoot 'Start-CyberpunkVR.ps1') -GameDirectory $GameDirectory -FunctionsOnly
 $saveRoot=Get-CyberpunkSaveRoot
 Switch-CyberpunkSaveProfile -SaveRoot $saveRoot -Target Current
 $alternates=@{}
 $nativeRemoval=[IO.File]::Exists((Join-Path $GameDirectory 'cyberpunkvrport\cyberpunkvrport.dll')) -or [IO.File]::Exists((Join-Path $GameDirectory 'cyberpunkvrport\cyberpunkvrport.dll.pcvrhub_off')) -or [IO.File]::Exists((Join-Path $GameDirectory '.pcvrhub_cyberpunkvrport_native_ownership.csv'))
 foreach($plugin in @('cyberpunkvrport\cyberpunkvrport.dll','red4ext\plugins\cyberpunkvrport\cyberpunkvrport.dll','red4ext\plugins\CyberpunkVR_Stereo\CyberpunkVR_Stereo.dll')){$alternates[$plugin]=$plugin+'.pcvrhub_off';$alternates[$plugin+'.pcvrhub_off']=$plugin}
 [void](Uninstall-OwnedModPayload -GameRoot $GameDirectory -Identity 'cyberpunkvrport_native' -ParkedAlternates $alternates)
 [void](Uninstall-OwnedModPayload -GameRoot $GameDirectory -Identity 'cyberpunkvrport' -ParkedAlternates $alternates)
 if($nativeRemoval){
  # A user can remove the new port before its first-start migration. The old
  # same-port DLL must not silently reactivate; preserve its bytes, disable it.
  foreach($rel in @('red4ext\plugins\cyberpunkvrport\cyberpunkvrport.dll','red4ext\plugins\CyberpunkVR_Stereo\CyberpunkVR_Stereo.dll','red4ext\plugins\CyberpunkVR_Hands\CyberpunkVR_Hands.dll')){
   foreach($path in @((Join-Path $GameDirectory $rel),((Join-Path $GameDirectory $rel)+'.pcvrhub_off'))){
    if([IO.File]::Exists($path)){
     $inactive=$path+'.pcvrhub_removed'
     if([IO.File]::Exists($inactive)){$inactive+='-'+[guid]::NewGuid().ToString('N')}
     [IO.File]::Move($path,$inactive)
     Write-Host ('  Disabled an older copy of this VR port: '+$rel) -ForegroundColor Gray
    }
   }
  }
 }
 foreach($rel in @('.pcvrhub_cyberpunk_25_profile.json','.pcvrhub_cyberpunk_231_profile.json','.pcvrhub_version')){
  $p=Join-Path $GameDirectory $rel;if(Test-Path -LiteralPath $p -PathType Leaf){[IO.File]::Delete($p)}
 }
 $desktop=[Environment]::GetFolderPath('DesktopDirectory')
 if($env:PCVR_HUB_TEST_MODE -eq '1'){$desktop=$env:PCVR_CYBERPUNK_TEST_DESKTOP}
 if($desktop -and (Get-Command Set-PCVRGameShortcut -ErrorAction SilentlyContinue)){
  foreach($name in @('Cyberpunk 2077 VR','Cyberpunk 2077 VR 2.31')){
   Set-PCVRGameShortcut -Path (Join-Path $desktop ($name+'.lnk')) -Root $GameDirectory -ScriptPath (Join-Path $GameDirectory 'PCVR-Cyberpunk\Start-CyberpunkVR.ps1') -OldScript (Join-Path $GameDirectory 'PCVR-Cyberpunk\Start VR.vbs') -Remove
  }
 }
 # Frameworks are shared with other mods and remain installed. The launcher
 # and save manager remain usable for restoring the other save profile.
 Write-Host '  [OK] VR files removed or originals restored. User-modified files were kept.' -ForegroundColor Green
 Write-Host '  Shared frameworks, game files and separate save profiles were kept.' -ForegroundColor White
 [void](Read-Host 'Press Enter to close')
}catch{
 Write-Host $_.Exception.Message -ForegroundColor Yellow
 [void](Read-Host 'Uninstall did not complete. Press Enter to close, then retry')
 exit 1
}
