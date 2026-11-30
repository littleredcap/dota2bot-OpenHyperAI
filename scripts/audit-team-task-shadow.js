// Summarize one isolated Dota console capture; never promote the planner.
const fs = require('node:fs');

const header = /\[OHA engine\] (\d+\.\d+) p=(\d+) (\S+) task-shadow mode=-?\d+ desire=\S+ action=-?\d+ q=\d+ pos=-?\d+,-?\d+ (.*)$/;
const marker = /\[OHA engine\].* task-shadow(?: |$)/;
const jobSignature = /^\d+:(?:(?:mid-clear|mid-cover):mid@-?\d+,-?\d+|(?:watcher-exit|side-wave):\d+)$/;
// Mid anchors contain an internal comma (x,y); only split before a player ID.
const signatureFields = signature => signature.split(/,(?=\d+:)/);

function summarize(log) {
    const buckets = new Map();
    const missingSources = {};
    const observerReasons = {};
    const malformedLines = [];
    let clockRewind = false;
    let lastTime = -Infinity;
    const increment = (obj, key) => { obj[key] = (obj[key] ?? 0) + 1; };
    for (const [index, line] of log.split(/\r?\n/).entries()) {
        if (!marker.test(line)) continue;
        const match = header.exec(line);
        const bad = () => malformedLines.push(index + 1);
        if (!match) { bad(); continue; }
        const [, rawTime, rawPlayer, hero, payload] = match;
        const time = Number(rawTime);
        const player = Number(rawPlayer);
        const fields = payload.split(' ');
        let bucket = Math.floor(time / 2);
        let row;
        if (fields[0] === 'incomplete' && /^(roster-error|missing-team-slot-\d+) *$/.test(fields.slice(1).join(' '))) {
            // No explicit bucket in this path. Prefer the rounded clock only for diagnosis.
            row = { player, hero, time, error: fields[1] };
            increment(observerReasons, row.error);
        } else {
            const [rawBucket, rawRoster, state, signature, mid, wave, watcher] = fields;
            // An empty signature is intentional, as is an empty (possibly trimmed) reject list.
            if (!/^\d+$/.test(rawBucket) || !/^[1-5]$/.test(rawRoster) ||
                (state !== 'complete' && state !== 'incomplete') || !mid || !wave || !watcher ||
                fields.slice(8).some(Boolean) ||
                (state === 'incomplete' && !/^\d+:(mid|wave|watcher)(,\d+:(mid|wave|watcher))*$/.test(signature)) ||
                (state === 'complete' && signature !== '' && !signatureFields(signature).every(
                    field => jobSignature.test(field) || /^\d+:side-wave-held:\d+$/.test(field)
                        || /^\d+:locked:(teleport|channel|cast|retreat)$/.test(field)
                ))) {
                bad(); continue;
            }
            bucket = Number(rawBucket);
            if (bucket < 300 || bucket > 600 || (bucket !== Math.floor(time / 2) &&
                Math.abs(time - (bucket + 1) * 2) > 0.01)) { bad(); continue; }
            row = { player, hero, time, roster: Number(rawRoster), state, signature, mid, wave, watcher, rejected: fields[7] || '' };
            for (const source of ['mid', 'wave', 'watcher']) increment(observerReasons, source + ':' + row[source]);
            if (state === 'incomplete') {
                for (const field of signature.split(',')) increment(missingSources, field);
            }
        }
        if (time < lastTime - 10) clockRewind = true;
        lastTime = Math.max(lastTime, time);
        if (!buckets.has(bucket)) buckets.set(bucket, []);
        buckets.get(bucket).push(row);
    }
    const counts = { incomplete: 0, disagreement: 0, 'partial-coverage': 0, 'agreement-no-job': 0, 'agreement-with-job': 0 };
    const windows = [];
    for (const [bucket, rows] of [...buckets].sort((a, b) => a[0] - b[0])) {
        const complete = rows.filter(row => row.state === 'complete');
        const players = new Set(rows.map(row => row.player));
        const rosters = new Set(complete.map(row => row.roster));
        const signatures = new Set(complete.map(row => row.signature));
        const issues = [];
        if (complete.length !== rows.length) issues.push('incomplete');
        if (rosters.size > 1 || signatures.size > 1) issues.push('disagreement');
        if (complete.length && (players.size < 2 || rows.length !== players.size ||
            [...rosters].some(n => n !== players.size))) issues.push('partial-coverage');
        if (!issues.length) {
            issues.push(signatureFields(complete[0].signature).some(field => jobSignature.test(field))
                ? 'agreement-with-job' : 'agreement-no-job');
        }
        for (const issue of issues) counts[issue]++;
        windows.push({ fromSeconds: bucket * 2, issues, rows });
    }
    return {
        status: clockRewind || malformedLines.length ? 'check-input' : windows.length ? 'needs-replay-review' : 'no-evidence',
        clockRewind, malformedLines, counts, missingSources, observerReasons, windows
    };
}

module.exports = { summarize };
if (require.main === module) {
    const args = process.argv.slice(2);
    if (args.length !== 1) {
        console.error('Usage: node scripts/audit-team-task-shadow.js <single-match-console.log>');
        process.exitCode = 1;
    } else {
        const data = fs.readFileSync(args[0]);
        const encoding = data[0] === 0xff && data[1] === 0xfe ? 'utf16le' : 'utf8';
        const result = summarize(data.toString(encoding));
        console.log(JSON.stringify(result, null, 2));
        if (result.status === 'check-input') process.exitCode = 2;
    }
}
