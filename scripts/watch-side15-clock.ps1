param(
    [Parameter(Mandatory)][string]$Log,
    [ValidateRange(0,3000)][double]$Target = 600,
    [ValidateRange(0,600)][int]$WaitSeconds = 0
)
$ErrorActionPreference = 'Stop'
$deadline = [DateTime]::UtcNow.AddSeconds($WaitSeconds)
$rx = '\[OHA side15 clock\]\s+(-?\d+\.\d+)\s+p=\d+\s+lane=\d+'
do {
    $share = [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete
    $f = [IO.File]::Open($Log, 'Open', 'Read', $share)
    try {
        $null = $f.Seek([Math]::Max(0,$f.Length-131072), 'Begin')
        $tail = [IO.StreamReader]::new($f).ReadToEnd()
    } finally { $f.Dispose() }
    $last = [regex]::Matches($tail,$rx) | Select-Object -Last 1
    $game = if ($last) { [double]::Parse($last.Groups[1].Value, [Globalization.CultureInfo]::InvariantCulture) } else { $null }
    $ended = $tail -match 'GameShutdown uninstalled game|NETWORK_DISCONNECT_DISCONNECT_BY_USER|DOTA_GAMERULES_STATE_POST_GAME'
    $due = $null -ne $game -and $game -ge $Target
    if ($due -or $ended -or [DateTime]::UtcNow -ge $deadline) {
        [pscustomobject]@{gameSeconds=$game;target=$Target;due=$due;ended=$ended;readAt=[DateTime]::UtcNow.ToString('o')} | ConvertTo-Json -Compress
        return
    }
    Start-Sleep -Milliseconds 180
} while ($true)
