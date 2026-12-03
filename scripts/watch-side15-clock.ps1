param(
    [Parameter(Mandatory)][string]$Log,
    [ValidateRange(0,3000)][double]$Target = 600,
    [ValidateRange(0,600)][int]$WaitSeconds = 0,
    [switch]$MeasureSpeed
)
$ErrorActionPreference = 'Stop'
$deadline = [DateTime]::UtcNow.AddSeconds($WaitSeconds)
$rx = '\[OHA side15 clock\]\s+(-?\d+\.\d+)\s+p=\d+\s+lane=\d+'
$share = [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete
$culture = [Globalization.CultureInfo]::InvariantCulture

function Measure-MatchClock {
    $datedClock = [regex]::new(('^(\d{2}/\d{2} \d{2}:\d{2}:\d{2}) [^\r\n]*?' + $rx))
    $stream = [IO.File]::Open($Log, 'Open', 'Read', $share)
    $reader = [IO.StreamReader]::new($stream)
    $first, $last = $null, $null
    try {
        while ($null -ne ($line = $reader.ReadLine())) {
            if (!$line.Contains('[OHA side15 clock]')) { continue }
            $sample = $datedClock.Match($line)
            if (!$sample.Success) { continue }
            $seconds = [double]::Parse($sample.Groups[2].Value, $culture)
            if ($seconds -lt 0) { continue }
            $last = @{game = $seconds; wall = $sample.Groups[1].Value}
            if ($null -eq $first) { $first = $last }
        }
    } finally { $reader.Dispose() }
    if ($null -eq $first -or $last.game -le $first.game) { return }
    # The console omits the year. Use a leap year for archived February logs.
    $year = 2000
    $format = 'yyyy/MM/dd HH:mm:ss'
    $start = [DateTime]::ParseExact("$year/$($first.wall)", $format, $culture)
    $end = [DateTime]::ParseExact("$year/$($last.wall)", $format, $culture)
    if ($start.Month -eq 12 -and $end.Month -eq 1) { $end = $end.AddYears(1) }
    $wallSeconds = ($end - $start).TotalSeconds
    if ($wallSeconds -lt 30) { return }
    [pscustomobject]@{
        gameStart = $first.game
        gameEnd = $last.game
        wallSeconds = $wallSeconds
        effectiveSpeed = [Math]::Round(($last.game - $first.game) / $wallSeconds, 2)
    }
}

do {
    $f = [IO.File]::Open($Log, 'Open', 'Read', $share)
    try {
        $null = $f.Seek([Math]::Max(0,$f.Length-131072), 'Begin')
        $tail = [IO.StreamReader]::new($f).ReadToEnd()
    } finally { $f.Dispose() }
    $last = [regex]::Matches($tail,$rx) | Select-Object -Last 1
    $game = if ($last) { [double]::Parse($last.Groups[1].Value, $culture) } else { $null }
    $ended = $tail -match 'GameShutdown uninstalled game|NETWORK_DISCONNECT_DISCONNECT_BY_USER|DOTA_GAMERULES_STATE_POST_GAME'
    $due = $null -ne $game -and $game -ge $Target
    if ($due -or $ended -or [DateTime]::UtcNow -ge $deadline) {
        $result = [ordered]@{gameSeconds=$game;target=$Target;due=$due;ended=$ended;readAt=[DateTime]::UtcNow.ToString('o')}
        if ($MeasureSpeed) { $result.speedSample = Measure-MatchClock }
        $result | ConvertTo-Json -Compress
        return
    }
    Start-Sleep -Milliseconds 180
} while ($true)
