// Before a shadow trial, require evidence that this client is actually writing.
const fs = require('node:fs');

function inspectMenu(log, nonce) {
    if (!/^[a-f0-9]{16,64}$/.test(nonce)) throw new Error('Expected a fresh hex nonce (16–64 characters)');
    const markers = ['A', 'B'].map(letter => 'OHA_SHADOW_PREFLIGHT_' + nonce + '_' + letter);
    const lines = log.split(/\r?\n/);
    let next = 0;
    for (const [index, line] of lines.entries()) {
        const body = line.trim().replace(/^(?:\d{2}\/\d{2} \d{2}:\d{2}:\d{2}\s+)?(?:\[Console\]\s+)?/, '');
        if (body === markers[next] && ++next === 2) return { found: true, tail: lines.slice(index + 1) };
    }
    return { found: false, tail: [] };
}

function assessRuntime(writing, lines) {
    const players = new Set();
    for (const line of lines) {
        const match = /\[VScript\]\s+\[OHA engine\] -\d+\.\d+ p=(\d+) \S+ runtime\b/.exec(line);
        if (match) players.add(Number(match[1]));
    }
    return { writing, preHornRuntime: players.size === 5, players: [...players].sort((a, b) => a - b) };
}

function check(log, nonce) {
    const menu = inspectMenu(log, nonce);
    return assessRuntime(menu.found, menu.tail);
}

function checkRotated(menuLog, matchLog, nonce, matchId) {
    if (!/^\d+$/.test(matchId)) throw new Error('Expected a numeric match ID');
    const menu = inspectMenu(menuLog, nonce);
    // Source 2 rolls to console.<matchId>.log on connecting. Require the
    // matching hand-off in the first file, not merely a similar filename.
    const handedOff = menu.tail.some(line => /\[EngineServiceManager\]/.test(line) &&
        line.endsWith("Tearing off console log, will continue using suffix '." + matchId + "'"));
    const lines = matchLog.split(/\r?\n/);
    const index = lines.findIndex(line => line.endsWith('[Client] Lobby MatchID: ' + matchId));
    return assessRuntime(menu.found && handedOff && index >= 0, handedOff && index >= 0 ? lines.slice(index + 1) : []);
}

function readLog(path) {
    const bytes = fs.readFileSync(path);
    const encoding = bytes[0] === 0xff && bytes[1] === 0xfe ? 'utf16le' : 'utf8';
    return bytes.toString(encoding).replace(/^\uFEFF/, '');
}

module.exports = { check, checkRotated };
if (require.main === module) {
    const [phase, menuLog, nonce, matchLog, matchId, ...extra] = process.argv.slice(2);
    const rotated = phase === 'pre-horn' && matchLog && matchId;
    if (!['menu', 'pre-horn'].includes(phase) || !menuLog || !nonce || extra.length ||
        (!rotated && (matchLog || matchId))) {
        console.error('Usage: node scripts/check-shadow-log-preflight.js <menu|pre-horn> <menu-console.log> <fresh-hex-nonce> [match-console.log match-id]');
        process.exitCode = 1;
    } else {
        try {
            const result = rotated ? checkRotated(readLog(menuLog), readLog(matchLog), nonce, matchId) :
                check(readLog(menuLog), nonce);
            console.log(JSON.stringify(result));
            if (!result.writing || (phase === 'pre-horn' && !result.preHornRuntime)) process.exitCode = 2;
        } catch (err) {
            console.error(err.message);
            process.exitCode = 1;
        }
    }
}
