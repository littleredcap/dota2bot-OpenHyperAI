"""Audit ordinary creep gold by its observed source wave, not recipient position.

Legacy receipt-location counters are retained and explicitly labelled proxies.
Source attribution needs a launch trajectory and a death bracket. Missing or
ambiguous evidence stays unknown; conservative bounds, never the proxies,
may establish whether a lane leads. No live Bot or fog information is read.
"""
from bisect import bisect_left, bisect_right
from collections import Counter, defaultdict
from pathlib import Path
from math import hypot
import argparse
import csv
import json

names = dict(zip(("sniper", "dragon_knight", "warlock", "skeleton_king", "shadow_shaman"),
                 ("Sniper", "DragonKnight", "Warlock", "SkeletonKing", "ShadowShaman")))
SIDES, LANES = ("2", "3"), ("top", "mid", "bottom")


def rows(folder, name):
    with (folder / name).open(encoding="utf-8-sig") as src:
        yield from csv.reader(src, delimiter="\t")


def lane(x, y):
    """Legacy receipt-location proxy; intentionally not used for source lanes."""
    if x < -3500 and y >= 900: return "top"
    if x >= 2800 and y < -3500: return "bottom"
    return "other"


def kind(name):
    if name in ("npc_dota_goodguys_siege", "npc_dota_badguys_siege"): return "siege"
    if name.startswith(("npc_dota_creep_badguys_", "npc_dota_creep_goodguys_")):
        ending = name.rsplit("_", 1)[1]
        if ending in ("melee", "ranged", "flagbearer"): return ending
    return None


def shaped(typ, maximum):
    # Exported lane entities do not name their subtype. This build's ranged
    # and siege health separate them; melee/flagbearer deliberately overlap.
    return (typ == "ranged" and maximum <= 400 or typ == "siege" and maximum >= 750
            or typ in ("melee", "flagbearer") and 400 < maximum < 750)


def sorted_counter(data):
    return {"/".join(map(str, key)): value for key, value in sorted(data.items())}


def launch_gate(side, x, y):
    """Disjoint 7.42 launch corridors, before the paths turn or meet heroes.

    These are map geometry, not the recipient's assigned lane. The first
    three full-health spawn samples and outbound movement must also agree.
    Once identified, a wave keeps its birth route even when pulled elsewhere.
    """
    if side == "2":
        if x <= -5800 and -5200 <= y <= -2500: return "top"
        if y <= -5400 and -5000 <= x <= -1500: return "bottom"
        if -5600 <= x <= -2500 and -5600 <= y <= -2500 and abs(x-y) <= 1200: return "mid"
    if side == "3":
        if y >= 5200 and 1500 <= x <= 5000: return "top"
        if x >= 5700 and 2000 <= y <= 5000: return "bottom"
        if 2500 <= x <= 5600 and 2500 <= y <= 5600 and abs(x-y) <= 1200: return "mid"
    return "unknown"


def source_wave(side, trajectory, horn):
    first = trajectory[:3]
    proof = {"lane": "unknown", "reason": "missing-launch-samples", "launch": [list(x) for x in first]}
    if len(first) < 3: return proof
    if first[0][0] < horn or (first[0][0]-horn) % 900 > 90:
        # Some exports include precreated active creeps waiting at their launch
        # point. Entity creation is not wave release. Accept only an uninterrupted
        # stationary, full-health prefix followed by the first actual movement;
        # never scan past damage or an earlier move to find a convenient route.
        birth = trajectory[0]
        moved = next((i for i, sample in enumerate(trajectory)
                      if sample[1:3] != birth[1:3]), None)
        if moved is not None and moved >= 2:
            observed = trajectory[:moved+3]
            intact = all(hp > 0 and hp == maximum for _, _, _, hp, maximum in observed)
            continuous = all(0 < b[0]-a[0] <= 31 for a,b in zip(observed,observed[1:]))
            birth_route = launch_gate(side,birth[1],birth[2])
            if (intact and continuous and birth_route != 'unknown'
                    and launch_gate(side,trajectory[moved][1],trajectory[moved][2]) == birth_route):
                first = trajectory[moved:moved+3]
                proof.update(held_origin=list(birth), launch=[list(x) for x in first])
                if len(first) < 3: return proof
    if first[0][0] < horn or (first[0][0]-horn) % 900 > 90:
        proof["reason"] = "first-observed-outside-spawn-window"; return proof
    if any(b[0]-a[0] > 31 or b[0] <= a[0] for a, b in zip(first, first[1:])):
        proof["reason"] = "launch-sampling-gap"; return proof
    if any(hp <= 0 or hp != maximum for _, _, _, hp, maximum in first):
        proof["reason"] = "first-observed-after-damage"; return proof
    route = launch_gate(side, first[0][1], first[0][2])
    if route == "unknown": proof["reason"] = "outside-launch-corridors"; return proof
    dx, dy = first[-1][1]-first[0][1], first[-1][2]-first[0][2]
    toward = (dy if route == "top" else dx) if side == "2" else (-dx if route == "top" else -dy)
    if route == "mid": toward = (dx+dy) * (1 if side == "2" else -1)
    if toward < 80:
        proof["reason"] = "no-outbound-launch-progress"; return proof
    proof.update(lane=route, reason="full-health-launch-and-progress")
    return proof


def can_match(options, forced=None):
    """Can every death be assigned a distinct disappeared entity?"""
    occupied = {}
    fixed_death = None
    if forced is not None:
        fixed_death, uid = forced
        occupied[uid] = fixed_death
    def visit(death, seen):
        for uid in options[death]:
            if uid in seen: continue
            seen.add(uid)
            previous = occupied.get(uid)
            if previous is None or previous != fixed_death and visit(previous, seen):
                occupied[uid] = death
                return True
        return False
    return all(d == fixed_death or visit(d, set()) for d in options)


def feasible_entities(options):
    """All edges in any complete matching, component by component.

    Same-type simultaneous deaths need not have unique identities. Their
    source lane is still provable if every feasible entity has the same route.
    A missing death bracket cannot consume an entity arbitrarily.
    """
    remaining, allowed = set(options), {}
    while remaining:
        group = {remaining.pop()}
        entities = set().union(*(set(options[d]) for d in group))
        while True:
            linked = {d for d in remaining if entities.intersection(options[d])}
            if not linked: break
            remaining -= linked; group |= linked
            entities.update(uid for d in linked for uid in options[d])
        component = {d: options[d] for d in group}
        if not can_match(component):
            allowed.update({d: [] for d in group}); continue
        for d in group:
            allowed[d] = [uid for uid in options[d] if can_match(component, (d, uid))]
    return allowed


def run(folder, minutes=10, evidence_path=None):
    horn = next(r for r in rows(folder, "actions.tsv") if r[1] == "GAME_STATE" and r[7] == "5")
    start, duration = int(horn[9]), 1800*minutes
    events = list(rows(folder, "events.tsv"))
    track, snapshots, trajectories = defaultdict(list), defaultdict(dict), defaultdict(list)
    hero_names = dict(names)
    for r in rows(folder, "units.tsv"):
        tick = int(r[0]); side, cls, uid = r[1:4]
        # Retain empty wave snapshots: they prove disappearance too.
        snapshots[tick]
        if side in SIDES and cls == "wave":
            state = tuple(map(int, r[4:8]))
            snapshots[tick][side, uid] = state
            trajectories[side, uid].append((tick, *state))
        elif side in SIDES and cls not in ("wave", "camp", "tower"):
            track[side, cls].append((tick, float(r[4]), float(r[5])))
            hero_names.setdefault(cls.lower(), cls)
    for k in track: track[k].sort()
    ticks = {k: [r[0] for r in v] for k, v in track.items()}
    def gap(side, hero, tick, x, y):
        key = side, hero
        i = bisect_left(ticks.get(key, []), tick)
        return min((hypot(xx-x, yy-y) for t, xx, yy in track[key][max(0, i-2):i+2]
                    if abs(t-tick) <= 34), default=1e6)
    def hero_class(name):
        raw = name.removeprefix("npc_dota_hero_")
        return hero_names.get(raw) or hero_names.get(raw.replace("_", ""), raw)

    wave_proof = {key: source_wave(key[0], sorted(seq), start) for key, seq in trajectories.items()}
    sample_ticks = sorted(snapshots)
    deaths, groups = [], defaultdict(list)
    for row_index, r in enumerate(events, 1):
        typ = kind(r[6])
        if r[1] != "DEATH" or typ is None or r[4] not in SIDES: continue
        tick = int(r[0]); i = bisect_left(sample_ticks, tick)
        entry = {"id": len(deaths), "event_row": row_index, "tick": tick,
                 "seconds": round((tick-start)/30, 5), "victim_side": r[4], "killer_side": r[3],
                 "direct": r[5], "owner": r[17] if len(r) > 17 else r[5], "kind": typ,
                 "candidate_handles": [], "feasible_handles": [], "possible_lanes": ["unknown"],
                 "source_lane": "unknown", "reason": "missing-death-bracket"}
        deaths.append(entry)
        if i == 0 or i >= len(sample_ticks) or sample_ticks[i]-sample_ticks[i-1] > 31: continue
        before, after = sample_ticks[i-1:i+1]
        removed = {uid: state for (side, uid), state in snapshots[before].items()
                   if side == r[4] and state[2] > 0
                   and (snapshots[after].get((side, uid), (0,0,0,0))[2] <= 0)}
        entry["candidate_handles"] = sorted(uid for uid, state in removed.items() if shaped(typ, state[3]))
        entry["bracket"] = [before, after]
        entry["reason"] = "no-shape-compatible-disappearance"
        groups[i, r[4]].append(entry["id"])
    for ids in groups.values():
        options = {i: deaths[i]["candidate_handles"] for i in ids}
        feasible = feasible_entities(options)
        for i, handles in feasible.items():
            entry = deaths[i]; entry["feasible_handles"] = sorted(handles)
            if not handles:
                if options[i]: entry["reason"] = "incomplete-identity-matching"
                continue
            lanes = sorted({wave_proof[entry["victim_side"], uid]["lane"] for uid in handles})
            entry["possible_lanes"] = lanes
            entry["source_lane"] = lanes[0] if len(lanes) == 1 and lanes[0] != "unknown" else "unknown"
            entry["reason"] = ("unique-entity" if len(handles) == 1 else "same-route-ambiguous-entity") if entry["source_lane"] != "unknown" else "ambiguous-or-unobserved-wave-route"
    at_tick = defaultdict(list)
    legacy_deaths = defaultdict(list)
    for d in deaths:
        if d["killer_side"] in SIDES and d["killer_side"] != d["victim_side"]:
            at_tick[d["tick"], d["killer_side"]].append(d)
            legacy_deaths[d["killer_side"]].append((d["tick"],d["direct"],d["owner"],d["kind"]))
    for side in legacy_deaths: legacy_deaths[side].sort()
    dt = {s: [d[0] for d in ds] for s, ds in legacy_deaths.items()}
    total, sourced, bins, reason, missing = (Counter() for _ in range(5))
    income, unknown, recipients, source_kinds, raw, classified = (Counter() for _ in range(6))
    evidence = []
    for row_index, r in enumerate(events, 1):
        tick = int(r[0]); rel = tick-start
        if r[1] != "GOLD" or not 0 <= rel < duration: continue
        hero = hero_class(r[6]); period, gold = rel//9000, int(r[8])
        coordinate = len(r) > 11 and r[10] and r[11]
        a = b = None; proxy = "unknown"
        if coordinate:
            x,y = map(float,r[10:12]); a,b = (gap(s,hero,tick,x,y) for s in SIDES)
            side = "?" if min(a,b)>390 or abs(a-b)<100 else "2" if a<b else "3"
            proxy = lane(x,y)
            reason[period,side,r[15]] += gold
            if r[15] == "13":
                total[period,side,proxy] += gold; bins[period,side,hero] += gold
                seq = legacy_deaths.get(side, [])
                i,j = bisect_left(dt.get(side,[]),tick-12), bisect_right(dt.get(side,[]),tick+12)
                choices = [(direct,typ) for _,direct,owner,typ in seq[i:j] if r[6] in (direct,owner)]
                if side == "?" or len(choices) != 1: missing[period,side,proxy] += gold
                else:
                    direct,typ = choices[0]
                    sourced[period,side,proxy,typ,"hero" if direct==r[6] else "summon",hero] += gold
        else: side = r[4] if r[4] in SIDES else "?"
        if r[15] != "13": continue
        if gold < 0: raise ValueError("negative reason-13 receipt cannot be treated as ordinary source income")
        raw[period,side] += gold
        # Exact combat-log tick only. Delayed/absent linkage stays unknown.
        exact = [d for s in (SIDES if side == "?" else (side,)) for d in at_tick[tick,s]
                 if r[6] in (d["direct"],d["owner"]) or d["kind"] == "flagbearer"]
        # A nearby own kill is a possible delayed-receipt confounder, notably
        # when an unrelated same-tick flag could otherwise claim its money.
        # It cannot establish a positive match by itself.
        nearby = [d for s in (SIDES if side == "?" else (side,))
                  for other_tick in range(tick-12,tick+13) if other_tick != tick
                  for d in at_tick[other_tick,s] if r[6] in (d["direct"],d["owner"])]
        potential = exact + nearby if exact else []
        lanes = sorted({p for d in potential for p in d["possible_lanes"]}) or ["unknown"]
        # A mirror receipt with no proven team must not use one side's
        # coincident death to narrow the other side's possible source route.
        if side == "?": lanes = ["unknown"]
        route = lanes[0] if side != "?" and len(lanes) == 1 and lanes[0] != "unknown" else "unknown"
        typ = next(iter({d["kind"] for d in potential})) if potential and len({d["kind"] for d in potential}) == 1 else "unknown"
        if route != "unknown":
            income[period,side,route] += gold
            recipients[period,side,route,hero] += gold
            source_kinds[period,side,route,typ] += gold
        else: unknown[period,side] += gold
        classified[period,side] += gold
        evidence.append({"event_row":row_index,"tick":tick,"seconds":round(rel/30,5),"period":period,
                         "side":side,"hero":hero,"gold":gold,"receipt_location_proxy":proxy,
                         "recipient_gaps":[a,b],"candidate_deaths":[d["id"] for d in potential],
                         "same_tick_deaths":[d["id"] for d in exact],
                         "nearby_own_kill_confounds":[d["id"] for d in nearby],
                         "possible_source_lanes":lanes,"source_lane":route,"source_kind":typ,
                         "reason":"proven-source-route" if route!="unknown" else "unknown-team" if side=="?" else "missing-or-ambiguous-source"})
    bounds = {}
    for period in range(minutes//5):
        for side in SIDES:
            for route in LANES:
                certain = income[period,side,route]
                possible = sum(r["gold"] for r in evidence if r["period"]==period and r["source_lane"]=="unknown"
                               and r["side"] in (side,"?") and ("unknown" in r["possible_source_lanes"] or route in r["possible_source_lanes"]))
                bounds[f"{period}/{side}/{route}"] = [certain,certain+possible]
    comparisons = {}
    def comparison(rad,dire):
        lo,hi = rad[0]-dire[1],rad[1]-dire[0]
        return {"radiant_delta":[lo,hi],"status":"lead" if lo>0 else "trail" if hi<0 else "tie" if lo==hi==0 else "uncertain"}
    for period in range(minutes//5):
        for route in ("top","bottom"):
            comparisons[f"{period}/{route}"] = comparison(bounds[f"{period}/2/{route}"],bounds[f"{period}/3/{route}"])
    combined = {}
    for route in ("top","bottom"):
        combined[route] = comparison(*[[sum(bounds[f"{p}/{s}/{route}"][i] for p in range(minutes//5)) for i in (0,1)] for s in SIDES])
    conservation = {"raw_reason13": sorted_counter(raw), "classified_once":sorted_counter(classified),
                    "known_source":sorted_counter(Counter({key:sum(v for (p,s,_),v in income.items() if (p,s)==key) for key in raw})),
                    "unknown_source":sorted_counter(unknown),
                    "ok":raw==classified and all(raw[key]==sum(v for (p,s,_),v in income.items() if (p,s)==key)+unknown[key] for key in raw)}
    if not conservation["ok"]: raise AssertionError("source income does not conserve ordinary receipts")
    if evidence_path:
        Path(evidence_path).write_text(json.dumps({"receipts":evidence,"deaths":deaths,
            "wave_sources":[{"side":s,"handle":uid,**proof} for (s,uid),proof in sorted(wave_proof.items())]},indent=2),encoding="utf-8")
    return {"periods":[f"{m-5}-{m}" for m in range(5,minutes+1,5)],
            "method":{"receipt_fields_are_proxies":["ordinary_receipt_location","unique_source"],
                      "source_route":"7.42 full-health launch trajectory locked before first damage; bracketed death; same-tick gold",
                      "timestamp_contract":"requires ordinary gold and its combat death to share the exported tick; nearby own kills are ambiguity, not positive linkage",
                      "unknown_bounds":"per-lane maxima overlap and must not be added; unknown team may belong to either side",
                      "wave_routes":dict(Counter(p["lane"] for p in wave_proof.values())),"receipts":len(evidence)},
            "ordinary_receipt_location":sorted_counter(total),"ordinary_recipient":sorted_counter(bins),
            "unique_source":sorted_counter(sourced),"unjoined_source":sorted_counter(missing),"reasons":sorted_counter(reason),
            "source_lane_income":sorted_counter(income),"source_lane_unknown":sorted_counter(unknown),
            "source_lane_recipient":sorted_counter(recipients),"source_lane_kind":sorted_counter(source_kinds),
            "lane_income_bounds":bounds,"lane_comparison_bounds":comparisons,"combined_lane_comparison":combined,
            "both_lanes_proven_ahead":all(c["status"]=="lead" for c in combined.values()),"conservation":conservation}


if __name__ == "__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("replay",type=Path)
    p.add_argument("--minutes",type=int,choices=(10,15),default=10)
    p.add_argument("--evidence",type=Path,help="write per-receipt, death and wave-launch evidence as JSON")
    args=p.parse_args()
    print(json.dumps(run(args.replay,args.minutes,args.evidence),indent=2))
