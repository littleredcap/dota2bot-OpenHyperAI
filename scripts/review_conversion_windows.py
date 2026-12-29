"""Post-match diagnostics for reviewed Radiant A/A conversions. Does not alter scores."""
import argparse
from bisect import bisect_right
from collections import defaultdict
import csv
import json
from pathlib import Path

from calculate_tactical import STANDARD

PREFIX = 'npc_dota_badguys_'
WAVE = ('npc_dota_creep_goodguys_', 'npc_dota_goodguys_siege')


def incidents(events, horn, end_tick, roster):
    for row in events:
        tick = int(row[0])
        if not horn <= tick <= end_tick or row[1] not in ('DAMAGE', 'DEATH'):
            continue
        if len(row) < 18:
            raise ValueError('incomplete combat event')
        if row[1] == 'DAMAGE' and row[14] == 'true':
            continue
        target = row[6].removeprefix(PREFIX)
        if row[4] != '3' or not row[6].startswith(PREFIX) or not (
                target.startswith('tower') or '_rax_' in target or target == 'fort'):
            continue
        seconds = (tick - horn) / 30
        if row[1] == 'DEATH':
            yield seconds, target, 'destroyed', 0
        elif row[3] == '2' and int(row[8]) > 0:
            source = row[5]
            if source.startswith(WAVE):
                owner = 'lane'
            elif source in roster and row[13] == 'false':
                owner = 'hero'
            elif row[17] in roster:
                owner = 'controlled'
            else:
                owner = 'other'
            yield seconds, target, owner, int(row[8])


def window(start, end, events, deaths):
    # Open left boundary avoids counting buildings already taken at the decision.
    stop = min(start + 60, end)
    by_target = defaultdict(dict)
    for t, target, source, amount in events:
        if not start < t <= stop:
            continue
        obj = by_target[target]
        if source == 'destroyed':
            obj.setdefault('destroyedAt', []).append(round(t, 3))
        else:
            part = obj.setdefault(source, dict(firstAt=round(t, 3), damage=0))
            part['damage'] += amount
    return dict(start=start, observed=round(stop-start, 3), complete=start+60 <= end,
                targets=dict(by_target),
                deaths20=[row for row in deaths if start < row[0] <= min(start+20, end)])


def audit(report, archive):
    read = lambda name: json.loads((archive / (name + '.json')).read_bytes())
    plan = read('plan')
    entry = read('entry-ready')
    game = json.loads(report.read_bytes())
    for key in ('matchId', 'round', 'code', 'standard'):
        if game[key] != plan[key]:
            raise ValueError('mismatched ' + key)
    if (game['standard'] != STANDARD or entry['matchId'] != plan['matchId']
            or entry['scripts'] != {'radiant': ['1'], 'dire': ['1627071163']}
            or any(entry['picks'][str(i)] != plan['heroes'][i % 5] for i in range(10))):
        raise ValueError('requires verified Radiant A/A')
    raw = archive.parent / f"review-r{game['round']}-{game['matchId']}-analysis"
    meta = json.loads((raw / 'parser-complete.json').read_bytes())
    if not meta['complete'] or meta['hornTick'] != game['horn'] or meta['lastTick'] < game['endTick']:
        raise ValueError('incomplete export')
    with (raw / 'events.tsv').open(encoding='utf8') as f:
        ev = list(incidents(csv.reader(f, delimiter='\t'), game['horn'],
                            game['endTick'], set(plan['heroes'])))
    if not ev or not any(x[2] != 'destroyed' for x in ev):
        raise ValueError('no objective evidence')
    ledgers = defaultdict(dict)
    for row in read('ledgers'):
        if game['horn'] <= row['tick'] <= game['endTick']:
            ledgers[row['tick']][row['team']] = [
                sum(p['m_i' + k] for p in row['players'])
                for k in ('NetWorth', 'CreepKillGold', 'BuildingGold', 'HeroKillGold', 'TotalEarnedXP')]
    ticks = sorted(k for k, v in ledgers.items() if set(v) == {'2', '3'})

    def point(t):
        raw_tick = game['horn'] + 30*t
        idx = bisect_right(ticks, raw_tick + 1e-6) - 1
        if idx < 0 or raw_tick - ticks[idx] > 31:
            return None
        pair = ledgers[ticks[idx]]
        return dict(tick=ticks[idx], delta=[x-y for x, y in zip(pair['2'], pair['3'])])

    results = []
    for event in game['decisions']:
        if event['choice'] != 'convert':
            continue
        t = event['seconds']
        data = window(t, game['endSeconds'], ev, game['rotation']['deaths'])
        before, after = point(t), point(min(t+60, game['endSeconds']))
        data.update(recorded=event['outcome'], before=before, after=after)
        if before and after:
            data['change'] = [x-y for x, y in zip(after['delta'], before['delta'])]
        results.append(data)
    return dict(round=game['round'], matchId=game['matchId'], code=game['code'],
                method='Observed (start, start+60] clipped at endpoint. Global events, not causal credit. '
                       'Gross damage, not retained HP loss. Controlled includes illusions. '
                       'Tier 4 shares one name. No wave damage does not imply absent creeps. '
                       'Overlapping time windows must not be summed. No Roshan or Aegis inference.',
                vector=['netWorth', 'creepGold', 'buildingGold', 'heroKillGold', 'earnedXP'],
                windows=results)


if __name__ == '__main__':
    cli = argparse.ArgumentParser()
    cli.add_argument('report', type=Path)
    cli.add_argument('archive', type=Path)
    args = cli.parse_args()
    print(json.dumps(audit(args.report, args.archive), ensure_ascii=False, indent=2))
