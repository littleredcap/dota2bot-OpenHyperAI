const assert = require('node:assert/strict');
const { summarize } = require('../scripts/audit-team-task-shadow');
const row = (clock, player, payload) => '11/30 10:30:00 [VScript] [OHA engine] ' + clock +
    ' p=' + player + ' npc_dota_hero_sniper task-shadow mode=4 desire=1.000 action=2 q=0 pos=-10,20 ' + payload;
const agree = '0:mid-clear:mid@-1440,792,1:mid-cover:mid@-1440,792';
const fixed = 'mid-clear unsafe-lane no-route';
const result = summarize([
    row('602.00', 0, '301 2 complete ' + agree + ' ' + fixed + ' '),
    row('602.10', 1, '301 2 complete ' + agree + ' mid-cover unsafe-lane no-route'),
    row('604.10', 0, '302 2 complete  no-plan unsafe-lane no-route'),
    row('604.15', 1, '302 2 complete  no-plan unsafe-lane no-route '),
    row('606.10', 0, '303 2 complete ' + agree + ' ' + fixed),
    row('606.20', 1, '303 2 complete  no-plan unsafe-lane no-route'),
    row('608.01', 0, '304 2 incomplete 1:wave ' + fixed),
    row('608.20', 1, 'incomplete missing-team-slot-3'),
    row('610.28', 0, '305 2 complete ' + agree + ' ' + fixed),
    row('612.11', 0, '306 2 complete ' + agree + ' ' + fixed),
    row('612.12', 0, '306 2 complete ' + agree + ' ' + fixed),
    row('614.15', 0, '307 1 complete 1:locked:cast no-plan unsafe-lane no-route'),
    row('616.00', 0, '307 2 complete ' + agree + ' ' + fixed),
].join('\r\n'));
assert.equal(result.status, 'needs-replay-review');
assert.deepEqual(result.counts, {
    incomplete: 1, disagreement: 2, 'partial-coverage': 3, 'agreement-no-job': 1, 'agreement-with-job': 1,
});
assert.deepEqual(result.missingSources, { '1:wave': 1 });
assert.equal(result.observerReasons['missing-team-slot-3'], 1);
assert.equal(result.windows[0].rows[0].rejected, '');
assert.equal(summarize('other event').status, 'no-evidence');
assert.deepEqual(summarize(row('602.00', 0, 'broken')).malformedLines, [1]);
assert.equal(summarize(row('640.00', 0, '320 2 complete ' + agree + ' ' + fixed) + '\n' +
    row('602.00', 0, '301 2 complete ' + agree + ' ' + fixed)).clockRewind, true);
const sameInput = 'inputs=r~0~-;r~1~-!';
const otherInput = 'inputs=j~0~mid-clear~mid@-1440,792~2;r~0~-;r~1~-!';
const snapshotAudit = summarize([
    row('602.01', 0, '301 2 complete  no-plan unsafe-lane no-route  ' + sameInput),
    row('602.20', 1, '301 2 complete  no-plan unsafe-lane no-route  ' + sameInput),
    row('604.01', 0, '302 2 complete  no-plan unsafe-lane no-route  ' + sameInput),
    row('604.20', 1, '302 2 complete ' + agree + ' ' + fixed + '  ' + otherInput),
    row('606.01', 0, '303 2 complete  no-plan unsafe-lane no-route  ' + sameInput),
    row('606.20', 1, '303 2 complete ' + agree + ' ' + fixed + '  ' + sameInput),
].join('\n'));
assert.deepEqual(snapshotAudit.snapshotComparison, { comparable: 2, identicalInputDisagreement: 1, differentInputs: 1 });
assert.equal(summarize(row('606.01', 0, '303 2 complete  no-plan unsafe-lane no-route  ' + sameInput.slice(0, -1))).status, 'check-input');
assert.equal(result.snapshotComparison.comparable, 0, 'old rows have no input evidence');

const onlyHeld = '306 2 complete 0:side-wave-held:3 side-wave-held no-task no-route';
const hold = summarize(row('612.01', 0, onlyHeld) + '\n' + row('612.30', 1, onlyHeld));
assert.equal(hold.counts['agreement-no-job'], 1, 'existing ownership is not a fresh assignment');
assert.equal(hold.counts['agreement-with-job'], 0);

const { check } = require('../scripts/check-shadow-log-preflight');
const nonce = '25be3010b8a50001';
const a = 'OHA_SHADOW_PREFLIGHT_' + nonce + '_A';
const b = 'OHA_SHADOW_PREFLIGHT_' + nonce + '_B';
const runtime = p => '11/30 10:30:00 [VScript] [OHA engine] -89.00 p=' + p + ' npc_dota_hero_sniper runtime mode=4';
assert.equal(check('> echo ' + a + '\n> echo ' + b, nonce).writing, false);
assert.equal(check(b + '\n' + a, nonce).writing, false);
assert.equal(check([runtime(1), a, b, runtime(1)].join('\n'), nonce).preHornRuntime, false);
assert.deepEqual(check([a, '11/30 10:30:00 [Console] ' + b, ...[4, 0, 1, 2, 4, 3].map(runtime)].join('\n'), nonce),
    { writing: true, preHornRuntime: true, players: [0, 1, 2, 3, 4] });
assert.equal(check(a + '\n' + b.replace(nonce, '11ab71501ba5b849'), nonce).writing, false);
console.log('Team task shadow log audit regression passed');
const { checkRotated } = require('../scripts/check-shadow-log-preflight');
const id = '9111464184';
const rotation = "11/30 10:30:00 [EngineServiceManager] Tearing off console log, will continue using suffix '." + id + "'";
const matchHead = '11/30 10:30:00 [Client] Lobby MatchID: ' + id;
const runtimeRows = [0, 1, 2, 3, 4].map(runtime);
assert.equal(checkRotated([a, b, rotation].join('\n'), [matchHead, ...runtimeRows].join('\n'), nonce, id).preHornRuntime, true);
assert.equal(checkRotated([a, rotation, b].join('\n'), [matchHead, ...runtimeRows].join('\n'), nonce, id).writing, false);
assert.equal(checkRotated([a, b, rotation].join('\n'), [matchHead + '9', ...runtimeRows].join('\n'), nonce, id).preHornRuntime, false);
assert.equal(checkRotated([a, b, rotation].join('\n'), [...runtimeRows, matchHead].join('\n'), nonce, id).preHornRuntime, false);
