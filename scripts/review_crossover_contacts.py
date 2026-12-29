"""Pair carry positions at the same observed fights. Read-only replay diagnostic.

Usage: python -B scripts/review_crossover_contacts.py 514 515 ...
Results describe presence, not visibility, reachability, or a duty to join.
"""
from bisect import bisect_right
from collections import Counter, defaultdict
import json
import math
from pathlib import Path
import sys

SIDES = ("xy", "tdx")
RATE = 30


def sample(frames, tick):
    i = bisect_right(frames, tick, key=lambda row: row[0]) - 1
    if i < 0 or tick - frames[i][0] >= RATE:
        return None
    return frames[i]


def neighborhood(points, edges):
    """Choose one compact group with direct contacts from all four participants."""
    choices = []
    for key, center in sorted(points.items()):
        near = {k for k, p in points.items() if math.dist(center, p) <= 1200}
        contacts = [(a, b) for a, b in edges if a in near and b in near]
        members = {k for pair in contacts for k in pair}
        if all(sum(k.startswith(side + ".") for k in members) >= 2 for side in SIDES):
            # Use a deterministic spatial tie-break, independent of faction.
            choices.append((-len(members), -len(contacts), center, sorted(members)))
    if choices:
        return min(choices)[-1]


def encounters(game, frames, combat):
    horn, end = game["horn"], game["endTick"]
    records = combat["heroDamage"]
    participants = game["actors"]
    edges = defaultdict(set)
    for tick, a, b, damage, _, source in records:
        if not (horn + 600 * RATE <= tick < end) or damage <= 0:
            continue
        if a.endswith(".carry") or b.endswith(".carry") or source != participants[a]["name"]:
            continue
        if a.split(".")[0] != b.split(".")[0]:
            edges[(tick - horn) // RATE].add((a, b))
    # Each start uses a nonoverlapping 20s window. Do not split prolonged
    # fights or keep sampling the same fight each time the carry moves.
    last = None
    previous_contact = None
    for second in range(600, (end - horn) // RATE - 19):
        tick = horn + second * RATE
        if not edges.get(second):
            continue
        relevant = set().union(*(edges.get(s, set()) for s in range(second, second + 5)))
        points = {}
        for k in {k for pair in relevant for k in pair}:
            row = sample(frames[k], tick)
            if row and row[3] > 0:
                points[k] = row[1:3]
        members = neighborhood(points, relevant)
        if not members or not any(a in members and b in members for a, b in edges[second]):
            continue
        gap = second - previous_contact if previous_contact is not None else math.inf
        previous_contact = second
        if last is not None and (second - last < 20 or gap < 12):
            continue
        last = second
        center = [round(sum(points[m][i] for m in members) / len(members)) for i in (0, 1)]
        yield tick, center, members


def exchange(game, combat, opportunities, key, start):
    finish = start + 60 * RATE
    if finish > game["endTick"]:
        return None
    lane = None
    if finish <= game["ticks"]["25"]:
        lane = sum(start < r["tick"] <= finish and r["killer"] == key and
                   r["category"] in ("carry", "carryOwned") for r in opportunities["rows"])
    own = key.split(".")[0]
    towers = []
    for tick, _, name in combat["objectiveDeaths"]:
        if start < tick <= finish and "tower" in name:
            lost = game["teams"]["2" if "goodguys" in name else "3"]["side"]
            towers.append([tick, name, lost == own])
    return dict(laneKills=lane, towers=towers,
                buildingDamage=sum(v for t, a, _, v in combat["structureHits"] if a == key and start < t <= finish))


def summarize(game, frames, combat, proof, opportunities):
    out = []
    if game["formal"] or game["matchId"] != proof["matchId"] or game["replaySha256"] != proof["replaySha256"]:
        raise ValueError("mixed trials or formal match")
    if (game["matchId"], game["code"]) != (opportunities["matchId"], opportunities["code"]):
        raise ValueError("wrong creep events")
    if set(frames) != set(game["actors"]) or len(frames) != 10:
        raise ValueError("incomplete frames")
    for start, center, members in encounters(game, frames, combat):
        sec = (start - game["horn"]) // RATE
        until = start + 20 * RATE
        data = dict(second=sec, center=center, participants=members)
        for side in SIDES:
            key = side + ".carry"
            actor = game["actors"][key]
            own = frames[key]
            distances = []
            for s in range(-5, 20):
                r = sample(own, start + s * RATE)
                distances.append(None if not r else -1 if not r[3] else round(math.dist(r[1:3], center)))
            # Coordinates are relative to the initial cluster, not the global
            # hero damage total. Include incoming hits to an entering carry.
            contact = []
            for t, a, b, value, _, source in combat["heroDamage"]:
                if t < start or t >= until or value <= 0 or key not in (a, b):
                    continue
                if source != game["actors"][a]["name"]:
                    continue
                r = sample(own, t)
                if r and r[3] > 0 and math.dist(r[1:3], center) <= 2000:
                    contact.append((t, value if a == key else 0))
            modes = Counter(row[1] for row in proof["modes"].get(key, []) if sec - 5 <= row[0] < sec + 5)
            arrival = next((round((r[0] - start) / RATE, 2) for r in own
                            if start <= r[0] < until and r[3] > 0 and math.dist(r[1:3], center) <= 2000), None)
            tps = [round((row[0] - start) / RATE, 2) for row in proof.get("tp", [])
                   if row[1] == key and start - 7 * RATE <= row[0] < until]
            data[side] = dict(hero=actor["name"], distance=distances[5],
                              firstNearbyFrame=arrival, tpStartsRelative=tps,
                              remote=all(x is not None and x > 2800 for x in distances[:11]),
                              sampledDistances=distances, modes=dict(modes) or None,
                              firstContact=round((min(contact)[0] - start) / RATE, 2) if contact else None,
                              localDamage=sum(d for _, d in contact),
                              buildingDamage=sum(v for t, a, _, v in combat["structureHits"] if a == key and start <= t < until),
                              exchange60=exchange(game, combat, opportunities, key, start),
                              trueDeaths=sum(start < d["tick"] <= until and d["actor"].startswith(side + ".")
                                             for d in game["lives"]["deaths"]))
        out.append(data)
    return dict(round=game["round"], matchId=game["matchId"], sha256=game["replaySha256"], windows=out)


def review(n, folder=Path("docs/evidence")):
    def read(name):
        return json.loads((folder / f"xingyi-r{n}-{name}.json").read_bytes())
    c = read("crossover")
    if c["round"] != n:
        raise ValueError("wrong round")
    return summarize(c, read("frames"), read("combat"), read("proof"), read("opportunities"))


if __name__ == "__main__":
    print(json.dumps([review(int(n)) for n in sys.argv[1:]], ensure_ascii=False, indent=2))
