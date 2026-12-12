param([Parameter(Mandatory=$true)][string]$PlanPath)
$ErrorActionPreference = 'Stop'
$planFile = (Resolve-Path -LiteralPath $PlanPath).Path
$trialRoot = Split-Path -Parent $planFile
if (-not $planFile.StartsWith('D:\workspace\OpenHyperAI\temp_build\',[StringComparison]::OrdinalIgnoreCase)) { throw 'Plan outside trial workspace' }
$plan = Get-Content -LiteralPath $planFile -Raw | ConvertFrom-Json
if ($plan.state -ne 'prepared' -or $plan.matchId) { throw 'Only before this trial starts' }
$scriptRoot = 'D:\steam\steam\steamapps\common\dota 2 beta\game\dota\scripts\vscripts'
$botLink = Get-Item -LiteralPath (Join-Path $scriptRoot 'bots')
if ($botLink.LinkType -ne 'Junction' -or [string]$botLink.Target -ne $plan.frozen -or -not (Test-Path -LiteralPath (Join-Path $scriptRoot 'bots_example'))) { throw 'Own frozen link differs' }
$workshop = 'D:\steam\steam\steamapps\workshop\content\570\1627071163'
$selector = Join-Path $workshop 'hero_selection.lua'
$mirror = Join-Path $trialRoot 'opponent-mirror.lua'
function Sha([string]$path) { (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant() }
if ((Sha $mirror) -ne $plan.opponentMirror) { throw 'Frozen mirror differs' }
$original = Join-Path $trialRoot 'opponent-original.lua'
if ((Sha $original) -ne $plan.opponentOriginal -or $plan.opponentRuntime.'hero_selection.lua' -ne $plan.opponentOriginal) { throw 'Opponent restore snapshot differs' }
if (@($plan.opponentRuntime.PSObject.Properties).Count -ne 76) { throw 'Expected76 original opponent files' }
foreach ($property in $plan.opponentRuntime.PSObject.Properties) {
    $actual = Sha (Join-Path $workshop $property.Name)
    if ($property.Name -eq 'hero_selection.lua') {
        if ($actual -ne $plan.opponentOriginal -and $actual -ne $plan.opponentMirror) { throw 'Unrecognized selector' }
    } elseif ($actual -ne $property.Value) { throw "Opponent behavior changed: $($property.Name)" }
}
$before = Sha $selector
if ($before -ne $plan.opponentMirror) { Copy-Item -LiteralPath $mirror -Destination $selector }
$after = Sha $selector
if ($after -ne $plan.opponentMirror) { throw 'Mirror changed before Start' }
$receipt = [pscustomobject]@{operation='PrepareMirrorBeforeStart';code=$plan.code;beforeSha=$before;opponentReadySha=$after;originalBehaviorFilesVerified=76;utc=[DateTime]::UtcNow.ToString('o')}
$receipt | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $trialRoot 'opponent-ready-before-start.json') -Encoding utf8
$receipt | ConvertTo-Json
