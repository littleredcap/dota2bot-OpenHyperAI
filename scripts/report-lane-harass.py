"""Actual two-way hero damage, using reviewed PR identities and opening lane groups.

Counts enemy damage events once, including a summon only with a rostered hero
damage-source owner. Opening opponents and cross-group combat stay separate.
"""
import argparse
import csv
import hashlib
import json
from collections import Counter
from pathlib import Path


def groups_from_inputs(roster, assignment, summary):
    if summary.get("bot_status") != "ConfirmedTenBots" or summary.get("roster_issues"):
        raise ValueError("reviewed ten-Bot identity bridge required")
    names = roster["roster"]
    expected = set(str(i) for i in range(10))
    if set(names) != expected or set(assignment) != expected:
        raise ValueError("ten actual PR names and lane assignments required")
    snapshots = summary["cutoffs"]
    if not snapshots:
        raise ValueError("cutoff identity missing")
    first = snapshots[0]["heroes"]
    if set(first) != expected:
        raise ValueError("ten main hero identities required")
    groups = {}
    for slot in sorted(expected):
        actor = first[slot]
        identity = tuple(actor[k] for k in ("side", "raw_id", "hero_handle"))
        if any(tuple(s["heroes"][slot][k] for k in ("side", "raw_id", "hero_handle")) != identity
               for s in snapshots):
            raise ValueError("hero identity changed across cutoffs")
        team, name, lane = actor["side"], names[slot], assignment[slot]
        if team not in ("2", "3") or not name.startswith("npc_dota_hero_"):
            raise ValueError("invalid actual hero/team")
        if lane not in ("top", "mid", "bottom") or (team, name) in groups:
            raise ValueError("ambiguous hero or lane")
        groups[team, name] = lane
    if Counter(team for team, _ in groups) != {"2": 5, "3": 5}:
        raise ValueError("five actual heroes per team required")
    return groups


def collect(events, horn, groups, minutes=10):
    totals = {(period, team): Counter() for period in range(minutes // 5) for team in ("2", "3")}
    heroes, owned, environment, unresolved = Counter(), Counter(), Counter(), Counter()
    for e in events:
        if e[1] != "DAMAGE":
            continue
        if len(e) < 27:
            raise ValueError("complete damage columns required")
        seconds = (int(e[0]) - horn) / 30
        if not 0 <= seconds < minutes * 60 or e[14] == "true" or e[23] != "true":
            continue
        if e[3] == e[4]:
            continue
        value = int(e[8])
        if value < 0:
            raise ValueError("negative damage event")
        period = int(seconds // 300)
        attacker, target = (e[3], e[5]), (e[4], e[6])
        if target not in groups:
            unresolved[period, "target-or-team"] += value
            continue
        if e[3] not in ("2", "3"):
            if e[3] == "4" and e[19] != "true" and not e[17].startswith("npc_dota_hero_"):
                environment[period, e[4]] += value
            else:
                unresolved[period, "attacker-team"] += value
            continue
        owner = (e[3], e[17])
        if attacker in groups and owner in groups and attacker != owner:
            unresolved[period, "conflicting-hero-source"] += value
            continue
        source = attacker if attacker in groups else owner
        if source not in groups:
            if e[19] == "true" or e[17].startswith("npc_dota_hero_"):
                unresolved[period, "hero-owner"] += value
            else:
                environment[period, e[4]] += value
            continue
        lane = groups[source] if groups[source] == groups[target] else "cross-group"
        totals[period, e[3]][lane] += value
        heroes[period, e[3], source[1]] += value
        if attacker != source or e[19] != "true":
            owned[period, e[3], source[1]] += value
    periods = []
    for period in range(minutes // 5):
        teams = {team: sum(totals[period, team].values()) for team in ("2", "3")}
        assert all(sum(n for (p, t, _), n in heroes.items() if p == period and t == team) == teams[team]
                   for team in teams)
        periods.append({
            "period": f"{period * 5}-{period * 5 + 5}",
            "damage": {lane: {team: totals[period, team][lane] for team in ("2", "3")}
                       for lane in ("top", "mid", "bottom", "cross-group")},
            "team_totals": teams,
            "by_hero": [{"team": t, "hero": hero, "damage": n, "owned_unit_damage": owned[p, t, hero]}
                        for (p, t, hero), n in sorted(heroes.items()) if p == period],
            "environment_received": {team: environment[period, team] for team in ("2", "3")},
            "unresolved_damage": {why: n for (p, why), n in unresolved.items() if p == period},
        })
    return {"status": "partial" if unresolved else "confirmed",
            "definition": "enemy combat damage to real nonillusion heroes; opening opponents grouped, cross-group separate; rostered hero or explicit hero-owned damage source only",
            "periods": periods}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("replay", type=Path)
    parser.add_argument("--roster", type=Path, required=True, help="actual entry-ready PR roster")
    parser.add_argument("--lane-map", type=Path, required=True)
    parser.add_argument("--summary", type=Path, required=True, help="verified report-lane-summary output")
    parser.add_argument("--minutes", type=int, choices=(10, 15), default=10)
    args = parser.parse_args()
    try:
        read = lambda path: json.loads(path.read_text(encoding="utf-8-sig"))
        meta, roster, assignment, summary = [read(path) for path in (
            args.replay / "parser-complete.json", args.roster, args.lane_map, args.summary)]
        if not meta["complete"] or meta["lastTick"] < meta["hornTick"] + args.minutes * 1800:
            raise ValueError("complete requested clock interval missing")
        if set(s["minute"] for s in summary["cutoffs"]) != set(range(5, args.minutes + 1, 5)):
            raise ValueError("matching complete cutoff identities required")
        groups = groups_from_inputs(roster, assignment, summary)
        with (args.replay / "events.tsv").open(encoding="utf-8") as src:
            result = collect(csv.reader(src, delimiter="\t"), meta["hornTick"], groups, args.minutes)
        result["match_id"] = roster["matchId"]
        result["inputs_sha256"] = {str(path): hashlib.sha256(path.read_bytes()).hexdigest()
                                   for path in (args.roster, args.lane_map, args.summary, args.replay / "events.tsv")}
    except (OSError, ValueError, KeyError, IndexError) as error:
        print(json.dumps({"status": "unverified", "reason": str(error)}))
        return 1
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0 if result["status"] == "confirmed" else 2


if __name__ == "__main__":
    raise SystemExit(main())
