// Before a shadow trial, require evidence that this client is actually writing.
const fs = require('node:fs');

function check(log, nonce) {
    if (!/^[a-f0-9]{16,64}$/.test(nonce)) throw new Error('Expected a fresh hex nonce (16–64 characters)');
    const markers = ['A', 'B'].map(letter => 'OHA_SHADOW_PREFLIGHT_' + nonce + '_' + letter);
    let next = 0;
    let started = false;
    const players = new Set();
    for (const line of log.split(/\r?\n/)) {
        const body = line.trim().replace(/^(?:\d{2}\/\d{2} \d{2}:\d{2}:\d{2}\s+)?(?:\[Console\]\s+)?/, '');
        if (body === markers[next]) {
            next++;
            if (next === 2) started = true;
            continue;
        }
        if (!started) continue;
        const match = /\[VScript\]\s+\[OHA engine\] -\d+\.\d+ p=(\d+) \S+ runtime\b/.exec(line);
        if (match) players.add(Number(match[1]));
    }
    return { writing: next === 2, preHornRuntime: players.size === 5, players: [...players].sort((a, b) => a - b) };
}

module.exports = { check };
if (require.main === module) {
    const [phase, log, nonce, ...extra] = process.argv.slice(2);
    if (!['menu', 'pre-horn'].includes(phase) || !log || !nonce || extra.length) {
        console.error('Usage: node scripts/check-shadow-log-preflight.js <menu|pre-horn> <console.log> <fresh-hex-nonce>');
        process.exitCode = 1;
    } else {
        try {
            const bytes = fs.readFileSync(log);
            const encoding = bytes[0] === 0xff && bytes[1] === 0xfe ? 'utf16le' : 'utf8';
            const result = check(bytes.toString(encoding).replace(/^\uFEFF/, ''), nonce);
            console.log(JSON.stringify(result));
            if (!result.writing || (phase === 'pre-horn' && !result.preHornRuntime)) process.exitCode = 2;
        } catch (err) {
            console.error(err.message);
            process.exitCode = 1;
        }
    }
}
