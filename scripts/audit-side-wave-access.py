"""Compare which safe-lane and offlane wave deaths offered physical access.

Reads archived ReplayAudit / IdleEvidence TSVs, not live game state. Designed
for 7.42 mirrored Radiant OHA benchmark; pass the actual lineup assumptions
explicitly. Range describes geometry, never permission or a guaranteed hit.
"""
import argparse
import bisect
import collections
import dataclasses
import json
import math
from pathlib import Path


@dataclasses.dataclass(frozen=True)
class Unit:
    x: int
    y: int
    hp: int
    max_hp: int
    reach: float = 0


def rows(path):
    with path.open(encoding="utf-8") as stream:
        for line in stream:
            yield line.rstrip("\r\n").split("\t")


def creep_kind(name):
    if name in ("npc_dota_goodguys_siege", "npc_dota_badguys_siege"):
        return "siege"
    if name.startswith(("npc_dota_creep_goodguys_", "npc_dota_creep_badguys_")):
        for kind in ("ranged", "flagbearer", "melee"):
            if name.endswith("_" + kind):
                return kind
    return None


def possible_shape(kind, unit):
    # HP distinguishes ranged and siege from melee/flagbearer on this build.
    # Melee and flagbearer intentionally share a class.
    return (kind == "siege" and unit.max_hp >= 750
            or kind == "ranged" and unit.max_hp <= 400
            or kind in ("melee", "flagbearer") and 400 < unit.max_hp < 750)


def lane_of(unit):
    if unit.x <= -3500 and unit.y >= 900:
        return "top"
    if unit.y <= -3500 and unit.x >= 2800:
        return "bottom"
    return "other"


def series(folder, start, stop, history=5):
    origin = next(r for r in rows(folder / "actions.tsv") if r[1] == "GAME_STATE" and r[7] == "5")
    horn, horn_tick = float(origin[0]), int(origin[9])
    selected = {v.split("=")[-1] for r in rows(folder / "state.tsv")
                if r[1] == "CDOTA_PlayerResource" for v in r if ".m_hSelectedHero=" in v}
    waves, heroes = collections.defaultdict(dict), collections.defaultdict(dict)
    for row in rows(folder / "units.tsv"):
        tick = int(row[0])
        if tick < horn_tick + 30 * (start - history):
            continue
        if tick > horn_tick + 30 * (stop + 2):
            break
        side, kind, uid = row[1:4]
        if kind == "wave" and side in ("2", "3"):
            waves[tick][side, uid] = Unit(*map(int, row[4:8]))
        elif uid in selected and side in ("2", "3") and len(row) > 10:
            heroes[tick][side, kind] = Unit(*map(int, row[4:8]), float(row[10]))
    ticks = sorted(heroes)
    death_groups = collections.defaultdict(list)
    unbracketed = 0
    for row in rows(folder / "events.tsv"):
        if row[1] != "DEATH" or row[4] not in ("2", "3"):
            continue
        at = float(row[2]) - horn
        kind = creep_kind(row[6])
        if kind is None or not start <= at < stop:
            continue
        tick = int(row[0])
        nxt = bisect.bisect_left(ticks, tick)
        if nxt == 0 or nxt >= len(ticks) or ticks[nxt] - ticks[nxt - 1] > 31:
            unbracketed += 1
            continue
        death_groups[nxt, row[4]].append((at, kind, row[3], row[5], row[7]))
    return ticks, waves, heroes, death_groups, unbracketed


def compatible_lane(death, unit, positions):
    """Rule out opposite side lanes only. Do not assign by nearest hero."""
    _, _, side, killer, ability = death
    lane = lane_of(unit)
    if lane == "other" or ability != "dota_unknown":
        return True
    if killer.endswith(("_tower1_bot", "_tower1_top")):
        return lane == ("bottom" if killer.endswith("_bot") else "top")
    if not killer.startswith("npc_dota_hero_"):
        return True
    # Team matters in a mirror. Require both snapshots of a living melee
    # source across this interval. Never localize a named spell this way.
    key = killer[len("npc_dota_hero_"):].replace("_", "")
    for snapshot in positions:
        actors = [h for (team, name), h in snapshot.items()
                  if team == side and name.lower().replace("_", "") == key]
        if len(actors) != 1 or actors[0].hp <= 0 or not 0 < actors[0].reach < 326:
            return True
        if lane_of(actors[0]) in ("other", lane):
            return True
    return len(positions) != 2


def pair_unambiguous(deaths, removed, positions=()):
    """Only accept mutually unique matches; do not guess order of same-type kills."""
    options = [[uid for uid, u in removed.items()
                if possible_shape(d[1], u) and compatible_lane(d, u, positions)] for d in deaths]
    multiplicity = collections.Counter(uid for candidates in options for uid in candidates)
    return [cs[0] if len(cs) == 1 and multiplicity[cs[0]] == 1 else None for cs in options]


def geometry(category_rows, lane, duo, side):
    min_gap = math.inf
    present = set()
    in_range = set()
    for snapshot, position in category_rows:
        for name in duo[lane]:
            h = snapshot.get((side, name))
            if h is None or h.hp <= 0:
                continue
            d = math.hypot(h.x - position.x, h.y - position.y)
            min_gap = min(min_gap, d - h.reach)
            if d <= 1400:
                present.add(name)
            if d <= h.reach + 20:
                in_range.add(name)
    category = ("attack-geometry" if in_range else "within-250-step" if min_gap <= 250
                else "nearby-out-of-reach" if present else "both-out")
    return category, sorted(present), sorted(in_range), round(min_gap) if math.isfinite(min_gap) else None


def approach_samples(ticks, waves, heroes, end_index, victim, uid, farming, names, death_tick, seconds):
    """Return preceding sampled positions only; never interpolate or infer visibility."""
    samples = []
    for index in range(end_index - 1, -1, -1):
        tick = ticks[index]
        age = (death_tick - tick) / 30
        if age > seconds:
            break
        unit = waves[tick].get((victim, uid))
        if not unit or unit.hp <= 0:
            continue
        if age < 0:
            continue
        players = []
        for name in names:
            hero = heroes[tick].get((farming, name))
            if hero is None or hero.hp <= 0:
                continue
            players.append({"hero": name, "position": [hero.x, hero.y], "hp": hero.hp,
                            "gap": round(math.hypot(hero.x - unit.x, hero.y - unit.y) - hero.reach)})
        samples.append({"seconds_before_death": round(age, 2), "creep_position": [unit.x, unit.y],
                        "creep_hp": unit.hp, "allies": players})
    return list(reversed(samples))


def analyze(folder, start, stop, duo, leadup=0, *, dire_duo=None):
    ticks, waves, heroes, death_groups, unbracketed = series(folder, start, stop, history=max(5, leadup))
    horn_tick = (int(next(r for r in rows(folder / "actions.tsv")
                          if r[1] == "GAME_STATE" and r[7] == "5")[9]) if leadup else 0)
    report = {"archive": folder.name, "unbracketed": unbracketed}
    stats = collections.Counter()
    windows = []
    for (i, victim), deaths in sorted(death_groups.items()):
        before, after = ticks[i - 1:i + 1]
        # ReplayRestore retains dead entities. Use the first positive-to-zero
        # transition, not the later removal of the zero-HP corpse. Older
        # exports may omit the entity completely on death.
        removed = {uid: u for (side, uid), u in waves[before].items()
                   if side == victim and u.hp > 0
                   and ((side, uid) not in waves[after] or waves[after][side, uid].hp <= 0)}
        assigned = pair_unambiguous(deaths, removed, (heroes[before], heroes[after]))
        farming = "3" if victim == "2" else "2"
        for (at, kind, source, killer, spell), uid in zip(deaths, assigned):
            name = "unmapped" if uid is None else lane_of(removed[uid])
            hero_kill = killer.startswith("npc_dota_hero_")
            outcome = ("own-last-hit" if source == farming else "enemy-deny") if hero_kill else (
                "tower" if "tower" in killer else "nonhero")
            stats[farming, name, outcome] += 1
            # Opt in to symmetric samples, including successful receipts.
            # The legacy report keeps its Radiant-misses-only schema and counts.
            if uid is None or name == "other":
                continue
            if dire_duo is None and (farming != "2" or outcome == "own-last-hit"):
                continue
            farming_duo = duo if farming == "2" else dire_duo
            unit = removed[uid]
            last3 = [(heroes[t], waves[t][victim, uid]) for t in ticks[max(0, i - 5):i]
                     if before - t <= 90 and (victim, uid) in waves[t]]
            category, nearby, in_range, min_gap = geometry(last3, name, farming_duo, farming)
            if dire_duo is None:
                stats[farming, name, category] += 1
            else:
                stats[farming, name, outcome, category] += 1
            event = {"time": round(at, 2), "lane": name, "period": 30 * int(at // 30), "unit": kind,
                            "outcome": outcome, "category": category, "position": [unit.x, unit.y],
                            "sample_hp": unit.hp, "nearby": nearby, "in_range": in_range,
                            "gap": min_gap, "killer": killer, "ability": spell}
            if dire_duo is not None:
                event["entity_id"] = uid
                event["live_tick"] = before
                event["terminal_tick"] = after
                event["observed_zero_hp"] = (victim, uid) in waves[after]
                event["farming_team"] = "Radiant" if farming == "2" else "Dire"
            if leadup:
                event["leadup"] = approach_samples(
                    ticks, waves, heroes, i, victim, uid, farming, farming_duo[name],
                    horn_tick + at * 30, leadup)
            windows.append(event)
    report["counts"] = {"/".join(k): v for k, v in sorted(stats.items())}
    report["events"] = windows
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("replays", type=Path, nargs="+")
    parser.add_argument("--start", type=float, default=300)
    parser.add_argument("--stop", type=float, default=600)
    parser.add_argument("--leadup", type=float, default=0,
                        help="include up to this many seconds of raw preceding geometry per matched miss (0-15)")
    parser.add_argument("--top", nargs=2, required=True, help="two Radiant heroes assigned top (TSV names)")
    parser.add_argument("--bottom", nargs=2, required=True, help="two Radiant heroes assigned bottom (TSV names)")
    parser.add_argument("--dire-top", nargs=2, help="two Dire heroes assigned top (enables symmetric receipts and misses)")
    parser.add_argument("--dire-bottom", nargs=2, help="two Dire heroes assigned bottom (required with --dire-top)")
    args = parser.parse_args()
    if bool(args.dire_top) != bool(args.dire_bottom):
        parser.error("--dire-top and --dire-bottom must be provided together")
    dire_duo = {"top": args.dire_top, "bottom": args.dire_bottom} if args.dire_top else None
    if args.start < 0 or args.stop <= args.start:
        parser.error("require 0 <= start < stop")
    if not 0 <= args.leadup <= 15:
        parser.error("require 0 <= leadup <= 15")
    result = [analyze(p, args.start, args.stop, {"top": args.top, "bottom": args.bottom}, args.leadup, dire_duo=dire_duo) for p in args.replays]
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
