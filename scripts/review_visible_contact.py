"""Post-game review only. No imports or calls in client Bot code."""
import argparse
import bisect
import collections
import csv
import json
import math
from pathlib import Path

NAMES = ('Sniper', 'DragonKnight', 'SkeletonKing', 'ShadowShaman', 'Warlock')
SLOTS = ('sniper', 'dragon_knight', 'skeleton_king', 'shadow_shaman', 'warlock')
RADIANT, DIRE = (-7175, -6670), (7025, 6450)


def load_frames(directory, details, horn):
    # Associate original heroes before horn. Never count a later illusion by name.
    handles = {}
    with details.open(encoding='utf8') as f:
        for line in f:
            tick, team, name, handle, _ = line.split('\t', 4)
            if int(tick) > horn:
                break
            if name in NAMES:
                i = (int(team)-2)*5 + NAMES.index(name)
                if handles.setdefault(i, handle) != handle:
                    raise ValueError('ambiguous pre-horn hero')
    assert set(handles) == set(range(10))
    meta = json.loads((directory/'complete.json').read_bytes())
    assert meta['complete'] and meta['hornTick'] == horn
    frames = collections.defaultdict(dict)
    with (directory/'visibility.tsv').open(encoding='utf8') as f:
        for index, row in enumerate(csv.DictReader(f, delimiter='\t'), 1):
            if row['handle'] not in handles.values():
                continue
            slot = (int(row['team'])-2)*5 + NAMES.index(row['class'].removeprefix('CDOTA_Unit_Hero_'))
            assert handles[slot] == row['handle']
            seconds = float(row['seconds'])
            assert abs(seconds-(int(row['tick'])-horn)/30) < .001
            assert slot not in frames[seconds]
            frames[seconds][slot] = (float(row['x']), float(row['y']), int(row['hp']), row['rad_visible'])
    assert frames and index == meta['rows']
    return frames


def candidate(frame, actor):
    if len(frame) != 10:
        return None
    v = frame[actor]
    if v[2] <= 0 or math.dist(v[:2], DIRE) >= math.dist(v[:2], RADIANT):
        return None
    allies = [j for j in range(5) if frame[j][2] > 0 and math.dist(frame[j][:2], v[:2]) <= 2400]
    # Only consider the location of a living, visible enemy. An unknown
    # visibility bit does not establish absence or roll over a previous bit.
    enemies = [j for j in range(5, 10) if frame[j][3] == 'true' and frame[j][2] > 0
               and math.dist(frame[j][:2], v[:2]) <= 1600]
    if len(enemies) >= len(allies)+2:
        return {'actor': actor, 'allies': allies, 'visible': enemies}


def audit(q):
    def read(key):
        return json.loads((q/(key+'.json')).read_bytes())

    game, support, rotation = read('midgame'), read('review-support'), read('rotation')
    plan = read('plan')
    assert game['matchId'] == plan['matchId'] and game['code'] == plan['code']
    assert plan['heroes'] == ['npc_dota_hero_'+name for name in SLOTS]
    assert read('entry-ready')['scripts'] == dict(radiant=['1'], dire=['1627071163'])
    details = q.parent / f"review-r{game['round']}-{game['matchId']}-analysis" / 'hero-details.tsv'
    frames = load_frames(q/'midvis', details, game['horn'])
    times = sorted(frames)
    end = game['endSeconds']
    def previous(t):
        i = bisect.bisect_right(times, t)-1
        if i >= 0 and t-times[i] <= .25:
            return times[i]

    def consequences(t):
        return dict(deaths20=[w for w in rotation['deaths'] if t < w[0] <= min(end, t+20)],
                    buildings60=[w for w in rotation['buildings'] if t < w[0] <= min(end, t+60)],
                    secondsObserved=min(60, round(end-t, 3)))

    windows = []
    for t, actor, mode, action, _ in sorted(support['modeAction']):
        if actor >= 5 or not 1200 <= t <= end or mode != 2:
            continue
        stamp = previous(t)
        if stamp is None:
            continue
        group = candidate(frames[stamp], actor)
        if not group:
            continue
        # The same team fight can have several attackers. Keep the raw
        # observations for manual review rather than awarding decision points.
        if not windows or t-windows[-1]['last'] > 5:
            windows.append(dict(first=t, observations=[], **consequences(t)))
        windows[-1]['observations'].append(dict(seconds=t, frame=stamp, action=action, **group))
        windows[-1]['last'] = t

    trace = []
    for row in read('safety-traces'):
        if row.get('tradeExit') != 'visible-overmatch' and row['event'] != 'visible-overmatch':
            continue
        t = row['t']
        if t > end:
            continue
        actor = SLOTS.index(row['hero'].removeprefix('npc_dota_hero_'))
        event = {k: row.get(k) for k in ['t','hero','event','mode','pos','dest','target','hp','tradeExit']}
        stamp = previous(t)
        event['frame'] = stamp
        event['group'] = candidate(frames[stamp], actor) if stamp is not None else None
        if row['event'] == 'retreat-move-submitted':
            event.update(consequences(t))
            if row.get('dest') and row.get('pos'):
                dest, origin = [tuple(map(float,row[key].split(','))) for key in ('dest','pos')]
                event['progress'] = []
                for dt in (.5, 1, 2, 4):
                    after = previous(t+dt)
                    if after is None or after > end or actor not in frames[after]:
                        continue
                    state = frames[after][actor]
                    if state[2] <= 0:
                        break
                    event['progress'].append([after, round(math.dist(origin,dest)-math.dist(state[:2],dest)),state[2]])
        trace.append(event)
    return dict(round=game['round'], matchId=game['matchId'], code=game['code'],
                method='20m to end. A/A Radiant mode 2 with most recent team visibility <=250ms. Enemy half, visible slots within 1600 minus allies within 2400 >=2. Five-second grouping for screening only. No invulnerability, attack point, terrain or queue inference. All actual traces included independently from match start. Progress toward a submitted point is not causal proof. Consequences are global.',
                fullFrames=sum(len(f)==10 for f in frames.values()), frames=len(frames),
                unknownMasks=sum(h[3] not in ('true','false') for f in frames.values() for h in f.values()),
                windows=windows, trace=trace)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('archive', type=Path)
    result = audit(parser.parse_args().archive)
    print(json.dumps(result, ensure_ascii=False, indent=2))
