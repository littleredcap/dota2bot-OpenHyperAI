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

function Get-SpeedSample($first, $last) {
    if ($null -eq $first -or $null -eq $last -or $last.game -le $first.game) { return }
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

function Read-LogBlock($stream, [long]$start, [int]$count) {
    $null = $stream.Seek($start, 'Begin')
    $bytes = [byte[]]::new($count)
    $read = 0
    while ($read -lt $count) {
        $n = $stream.Read($bytes, $read, $count - $read)
        if ($n -le 0) { break }
        $read += $n
    }
    return [Text.Encoding]::UTF8.GetString($bytes, 0, $read)
}

# Read exactly the length observed on opening. Neither noise beyond the last
# heartbeat nor a live writer can hide that heartbeat or extend a scan forever.
function Read-ClockSnapshot {
    $stream = [IO.File]::Open($Log, 'Open', 'Read', $share)
    $datedClock = [regex]::new(('(?m)^(\d{2}/\d{2} \d{2}:\d{2}:\d{2}) [^\r\n]*?' + $rx))
    $game, $first, $last, $wall = $null, $null, $null, $null
    $ended = $false
    try {
        $length = $stream.Length
        $position = $length
        do {
            $start = [Math]::Max(0, $position - 131072)
            $count = [int]([Math]::Min($length, $position + 256) - $start)
            $block = Read-LogBlock $stream $start $count
            $ended = $ended -or $block -match 'GameShutdown uninstalled game|NETWORK_DISCONNECT_DISCONNECT_BY_USER|DOTA_GAMERULES_STATE_POST_GAME'
            $matches = [regex]::Matches($block, $rx)
            if ($matches.Count -gt 0) {
                $game = [double]::Parse($matches[$matches.Count - 1].Groups[1].Value, $culture)
                $dated = $datedClock.Matches($block)
                if ($dated.Count -gt 0) {
                    $sample = $dated[$dated.Count - 1]
                    $seconds = [double]::Parse($sample.Groups[2].Value, $culture)
                    if ($seconds -eq $game) {
                        $wall = $sample.Groups[1].Value
                        if ($seconds -ge 0) { $last = @{game=$seconds; wall=$wall} }
                    }
                }
            }
            $position = $start
        } while ($position -gt 0 -and $null -eq $game)

        if ($MeasureSpeed -and $null -ne $last) {
            for ($offset = 0L; $offset -lt $length -and $null -eq $first; $offset += 131072) {
                $block = Read-LogBlock $stream $offset ([int][Math]::Min(131328, $length - $offset))
                foreach ($sample in $datedClock.Matches($block)) {
                    $seconds = [double]::Parse($sample.Groups[2].Value, $culture)
                    if ($seconds -ge 0) {
                        $first = @{game=$seconds; wall=$sample.Groups[1].Value}
                        break
                    }
                }
            }
        }
    } finally { $stream.Dispose() }
    return [pscustomobject]@{game=$game; ended=$ended; first=$first; last=$last; wall=$wall}
}

do {
    $snapshot = Read-ClockSnapshot
    $game, $ended = $snapshot.game, $snapshot.ended
    $age = $null
    $clockDate = [DateTime]::MinValue
    $now = [DateTime]::Now
    if ($snapshot.wall -and [DateTime]::TryParseExact("$($now.Year)/$($snapshot.wall)",
        'yyyy/MM/dd HH:mm:ss', $culture, [Globalization.DateTimeStyles]::None, [ref]$clockDate)) {
        if ($clockDate -gt $now.AddDays(1)) { $clockDate = $clockDate.AddYears(-1) }
        $age = [Math]::Max(0, ($now - $clockDate).TotalSeconds)
    }
    # Observation failure is an abort signal, never permission to invent time.
    $status = if ($null -eq $game) { 'missing' } elseif ($null -eq $age) { 'undated' }
        elseif ($age -gt 40) { 'stale' } else { 'ready' }
    $stale = $status -ne 'ready'
    $due = $null -ne $game -and $game -ge $Target
    if ($due -or $ended -or $stale -or [DateTime]::UtcNow -ge $deadline) {
        $result = [ordered]@{gameSeconds=$game;target=$Target;due=$due;ended=$ended;
            clockStatus=$status;stale=$stale;heartbeatAgeSeconds=$age;readAt=[DateTime]::UtcNow.ToString('o')}
        if ($MeasureSpeed) { $result.speedSample = Get-SpeedSample $snapshot.first $snapshot.last }
        $result | ConvertTo-Json -Compress
        return
    }
    Start-Sleep -Milliseconds 180
} while ($true)
