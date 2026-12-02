# Read-only Locate worker. State is committed by the normal Hub action only
# after this inspection accepts the selected installation.
param([string]$Core,$Game,[string]$SelectedPath,$Context)
$ErrorActionPreference='Stop'
$global:scriptDir=$Core;$script:scriptDir=$Core
foreach($name in $Context.Keys){Set-Variable -Scope Global -Name $name -Value $Context[$name]}
. (Join-Path $Core 'Modules\HubState.ps1')
foreach($file in @('Helpers.ps1','InstalledState.ps1','Filter.ScanSources.ps1','Filter.Banners.ps1','DetailView.Actions.ps1')){
 $tokens=$null;$errors=$null
 $ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $Core ('Modules\'+$file)),[ref]$tokens,[ref]$errors)
 if($errors.Count){throw $errors[0]}
 foreach($function in $ast.FindAll({param($node)$node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Parent -is [Management.Automation.Language.NamedBlockAst]},$true)){
  Invoke-Expression $function.Extent.Text
 }
}
. (Join-Path $Core 'Modules\GameInstallProof.ps1')
$path=Resolve-LocatedInputPath $SelectedPath
$inspection=Resolve-LocatedGameInstall -Game $Game -SelectedPath $path
[pscustomobject]@{Path=$path;Inspection=$inspection;Message=$(if(-not $inspection.Found){Get-LocatedGameFailureMessage -Game $Game -Path $path}else{''})}
