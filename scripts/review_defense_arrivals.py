"""Replay-only evidence for Radiant A/A tower defense arrivals. No scoring."""
import argparse
import bisect
import json
import math
from pathlib import Path
import re

from review_visible_contact import SLOTS, load_frames

TAGS = 'SDKYWsdkyw'


def records(lines, end):
    """Keep proposal, final target computation, and actual request distinct."""
    audit = []
    for line in lines:
        if not any(k in line for k in ('[XY tp-arrival]', '[XY tp-motive]', 'event=item_tpscroll-submitted')):
            continue
        data = dict(re.findall(r'(\w+)=([^\s]+)', line))
        t = float(data['t'])
        if not 600 <= t <= end:
            continue
        event = dict(t=t, hero=data['hero'])
        if '[XY tp-arrival]' in line:
            event.update(stage=data['stage'], lane=int(data['lane']), tier=int(data['tier']),
                         enemies=int(data['enemies']), allies=int(data['allies']))
            for key in ('front', 'rear'):
                event[key] = [int(n) for n in data[key].split(',')]
        elif '[XY tp-motive]' in line:
            defense = data['motive'].startswith('前往守塔:')
            event.update(stage='request' if defense else 'other', motive=data['motive'])
        else:
            event.update(stage='writer')
        audit.append(event)
    return audit


def around(frame, point, actor):
    if len(frame) != 10 or any(frame[i][3] not in ('true', 'false') for i in range(5, 10)):
        return None
    return {TAGS[i]: round(math.dist(v[:2], point))
            for i, v in frame.items()
            if i != actor and (i < 5 or v[3] == 'true') and v[2] > 0 and math.dist(v[:2], point) <= 1600}


def inspect(events, channels, frames, rotation, end):
    times = sorted(frames)

    def previous(t):
        i = bisect.bisect_right(times, t)-1
        if t <= end and i >= 0 and t-times[i] <= .25:
            return frames[times[i]]
        return {}

    def span(rows, t, n):
        return [v for v in rows if t < v[0] <= min(t+n, end)]

    entries = []
    used = set()
    for n, event in enumerate(events):
        if event['stage'] != 'request':
            continue
        t, hero = event['t'], event['hero']
        i = SLOTS.index(hero.removeprefix('npc_dota_hero_'))
        same = [(j, e['stage']) for j, e in enumerate(events) if e['t'] == t and e['hero'] == hero]
        reroute = [j for j, stage in same if stage == 'submit' and j < n]
        writers = [j for j, stage in same if stage == 'writer' and j > n]
        entry = dict(**event, writer=len(writers) == 1, reroute=reroute, readout=None)
        entries.append(entry)
        # Reject ambiguous pairings instead of crediting two choices for one TP.
        if sum(stage == 'request' for _, stage in same) != 1:
            continue
        candidates = [(k, w) for k, w in enumerate(channels)
                      if int(w['slot']) == i and -.05 <= w['a']-t < .5 and w['a'] <= end]
        if len(candidates) != 1 or candidates[0][0] in used:
            continue
        k, tp = candidates[0]
        used.add(k)
        entry['otherRequests'] = [j for j, e in enumerate(events) if j != n and e['hero'] == hero
                                  and e['stage'] in ('request', 'other') and -.05 <= tp['a']-e['t'] < .5]
        entry['uniqueAttribution'] = not entry['otherRequests'] and len(reroute) <= 1
        tt = tp['b']
        if tt is None or tt > end:
            continue
        start = previous(t)
        after = previous(tt+.2)
        if i not in start or i not in after or not start[i][2] or not after[i][2]:
            continue
        point = after[i][:2]
        result = dict(channelStart=tp['a'], channelEnd=tt, fromXY=start[i][:2], afterXY=point,
                      displacement=round(math.dist(start[i][:2], point)),
                      atSubmitNearPostChannelLocation=around(start, point, i),
                      atLanding=around(after, point, i),
                      deaths20=span(rotation['deaths'], tt, 20),
                      buildings60=span(rotation['buildings'], tt, 60), complete=tt+60 <= end)
        if len(reroute) == 1 and entry['uniqueAttribution']:
            route = events[reroute[0]]
            for key in ('front', 'rear'):
                result[key] = dict(error=round(math.dist(point, route[key])),
                                   nearAtRequest=around(start, route[key], i))
        entry['readout'] = result
    return entries


def audit(q):
    read = lambda key: json.loads((q/(key+'.json')).read_bytes())
    p, game, entry = read('plan'), read('midgame'), read('entry-ready')
    if (p['code'] != game['code'] or p['matchId'] != game['matchId'] or entry['matchId'] != p['matchId']
            or p['round'] != game['round'] or entry['scripts'] != dict(radiant=['1'], dire=['1627071163'])
            or p['heroes'] != ['npc_dota_hero_'+name for name in SLOTS]
            or any(entry['picks'][str(i)] != p['heroes'][i % 5] for i in range(10))):
        raise ValueError('requires matching Radiant A/A evidence')
    details = q.parent / f"review-r{game['round']}-{game['matchId']}-analysis" / 'hero-details.tsv'
    frames = load_frames(q/'midvis', details, game['horn'])
    end = game['endSeconds']
    with (q/f"console.{game['matchId']}.log").open(encoding='utf8', errors='replace') as f:
        events = records(f, end)
    entries = inspect(events, read('brief')['teleports'], frames, read('rotation'), end)
    return dict(round=p['round'], matchId=p['matchId'], code=p['code'], legend=TAGS,
                method='From 10m. Stage submit only recomputes target. Writer log precedes native action and is rate-limited. Overlapping requests share outcome only. '
                       'Route references are zero-based event indices. Team-visible enemies only. '
                       'Location at channel end +0.2s, previous frame max age 0.25s. Distances within 1600. '
                       'Includes interruptions. Null means missing evidence. Global outcomes, not causal credit.',
                events=events, entries=entries)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('archive', type=Path)
    args = parser.parse_args()
    print(json.dumps(audit(args.archive), ensure_ascii=False, indent=2))
