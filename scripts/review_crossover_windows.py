"""Read-only match context for reviewed crossover decisions. No formal scores."""
from bisect import bisect_left
from collections import Counter, defaultdict

from calculate_mirror_lane import require
from review_crossover import SIDES, STATS
from review_tactical_intervals import FIELDS, KINDS, RESULTS, counts, interval


def sides(game):
    teams = {a['side']: team for team, a in game['teams'].items()}
    require(set(teams) == set(SIDES) and set(teams.values()) == {'2', '3'}, "teams")
    return teams


def grouped(game, minute):
    """Group by actual starting lane after validating the ten main heroes."""
    teams = sides(game)
    actors = game['actors']
    tick = str(game['ticks'][str(minute)])
    pr = game['playerResources'][tick]
    stats = game['snapshots'][str(minute)]
    result = {}
    for lane in ('top', 'mid', 'bottom', 'all'):
        rows = []
        for side in SIDES:
            team = teams[side]
            keys = [k for k, a in actors.items() if a['team'] == team and
                    (lane == 'all' or a['lane'] == lane)]
            require(len(keys) == {'all': 5, 'mid': 1}.get(lane, 2), "lane count")
            require(all(k.startswith(side+'.') for k in keys), "team mismatch")
            row = {f: sum(stats[k][f] for k in keys) for f in STATS}
            for f in ('Kills', 'Deaths', 'Assists', 'BountyRunes', 'WaterRunes', 'PowerRunes'):
                values = [pr[k][f] for k in keys]
                row[f] = None if None in values else sum(values)
            periods = game['damage']['periods'][:minute//5]
            require(len(periods) == minute//5, 'partial damage period')
            row['damage'] = sum(p['team_totals'][team] if lane == 'all' else p['damage'][lane][team]
                                for p in periods)
            rows.append(row)
        a, b = rows
        delta = {f: a[f] - b[f] if None not in (a[f], b[f]) else None for f in a}
        result[lane] = dict(xy=a, tdx=b, delta=delta)
    return result


def differences(game, ledgers):
    teams = sides(game)
    pairs = defaultdict(dict)
    for row in ledgers:
        tick = row['tick']
        if tick > game['endTick']:
            continue
        require(row['team'] not in pairs[tick] and len(row['players']) == 5, "bad ledger")
        pairs[tick][row['team']] = [sum(p['m_i'+f] for p in row['players']) for f in FIELDS]
    return {t: [x-y for x, y in zip(pair[teams['xy']], pair[teams['tdx']])]
            for t, pair in sorted(pairs.items()) if set(pair) == {'2', '3'}}


def review(game, ledgers, buildings, notes):
    require(game['formal'] is False, "exploration only")
    for key in ('round', 'matchId', 'code', 'replaySha256', 'crossoverIndex'):
        require(game[key] == notes[key], "bad notes identity: "+key)
    teams = sides(game)
    horn, end = game['horn'], game['endTick']
    delta = differences(game, ledgers)
    ticks = sorted(delta)

    def first(at):
        i = bisect_left(ticks, at)
        if i < len(ticks) and at <= ticks[i] < at + 30:
            return ticks[i]

    def changes(a, b):
        if a is None or b is None:
            return None
        return {f: y-x for f, x, y in zip(FIELDS, delta[a], delta[b])}

    periods = {}
    for start in (10, 15, 20):
        a, b = [game['ticks'].get(str(m)) for m in (start, start+5)]
        periods[f'{start}-{start+5}'] = changes(a, b)
    rows = []
    seen = set()
    for e in notes['observations']:
        start = horn + round(e['seconds']*30)
        key = (start, e['choice'])
        require(key not in seen and horn <= start <= end and e['choice'] in KINDS and
                e['outcome'] in RESULTS and e['evidence'].strip(), "bad or duplicate note")
        seen.add(key)
        a, b = first(start), first(start+1800)
        d = Counter(x['actor'].split('.')[0] for x in game['lives']['deaths']
                    if start < x['tick'] <= start+600)
        towers = []
        for t, _, name in buildings:
            if start < t <= start+1800 and 'tower' in name:
                team = '2' if 'goodguys' in name else '3'
                towers.append(dict(tick=t, tower=name, lostBy=game['teams'][team]['side']))
        seg = interval(e['seconds']) if 600 <= e['seconds'] < 1500 else None
        rows.append(dict(e, segment=seg, dimension=e['choice'],
                         deaths20={k: d[k] for k in SIDES} if start+600 <= end else None,
                         towers60=towers if start+1800 <= end else None,
                         ledgerTicks=[a, b], change60=changes(a, b)))
    return dict(formal=False, teams=teams, changes=periods, counts=counts(rows), decisions=rows,
                cumulative={m: grouped(game, int(m)) for m in game['ticks'] if int(m) > 0},
                interpretation="XY minus TDX. Global windows overlap. Damage ends at exact minutes. "
                               "Resource counters use first common tick. No causal attribution.")
