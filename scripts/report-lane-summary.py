"""Report opening-lane LH/NW and team bounty runes at actual common cutoffs.

Lane assignment is supplied from the reviewed opening, never inferred from
hero names. Player IDs are joined through selected hero handles and the raw
hero ID; no slot-order or divide-by-two assumption is permitted.
"""
from collections import Counter
from importlib.util import module_from_spec, spec_from_file_location
from itertools import product
from pathlib import Path
import argparse
import csv
import json
import re

spec = spec_from_file_location("side_cutoffs", Path(__file__).with_name("report-side15-cutoff.py"))
cutoffs = module_from_spec(spec)
spec.loader.exec_module(cutoffs)
KINDS = {35: "Sniper", 49: "DragonKnight", 42: "SkeletonKing", 27: "ShadowShaman", 37: "Warlock"}
LANES = ("top", "mid", "bottom")


def rows(path):
    with Path(path).open(encoding="utf-8-sig") as stream:
        yield from csv.reader(stream, delimiter="\t")


def fields(row):
    return dict(value.split("=", 1) for value in row[5:] if "=" in value)


def join_heroes(sample, resource, units):
    """A bijection across PR slot -> handle -> raw hero ID -> team ledger."""
    result, seen = {}, set()
    for slot in range(10):
        side = "2" if slot < 5 else "3"
        prefix = f"m_vecPlayerTeamData.{slot:04d}."
        handle = resource[prefix + "m_hSelectedHero"]
        unit = units[handle]
        hero_id = int(resource[prefix + "m_nSelectedHeroID"])
        if unit[1] != side or KINDS.get(hero_id) != unit[2]:
            raise ValueError(f"selected hero/side mismatch at slot {slot}")
        raw_id = int(unit[11])
        ledger = [p for p in sample["teams"]["Radiant" if side == "2" else "Dire"]
                  if p["player_id"] == raw_id]
        if len(ledger) != 1 or (side, raw_id) in seen:
            raise ValueError(f"nonunique raw hero/ledger ID at slot {slot}")
        seen.add((side, raw_id))
        result[slot] = {"hero": unit[2], "side": side, "raw_id": raw_id,
                        "hero_handle": handle, "ledger_slot": ledger[0]["slot"],
                        "values": ledger[0]["values"]}
    if len({p["hero_handle"] for p in result.values()}) != 10:
        raise ValueError("selected main hero handles are not distinct")
    return result


def lane_totals(heroes, assignment, oha):
    if set(assignment) != set(heroes) or set(assignment.values()) != set(LANES):
        raise ValueError("lane map must cover exactly the ten reviewed playing slots and three lanes")
    enemy = "3" if oha == "2" else "2"
    answer = {}
    for lane in LANES:
        groups = {side: [p for slot, p in heroes.items() if p["side"] == side and assignment[slot] == lane]
                  for side in (oha, enemy)}
        if not all(groups.values()):
            raise ValueError(f"missing side in opening lane {lane}")
        values = {side: {"net_worth": sum(p["values"][0] for p in players),
                         "last_hits": sum(p["values"][2] for p in players)}
                  for side, players in groups.items()}
        answer[lane] = {"oha": values[oha], "opponent": values[enemy],
                        "net_worth_delta": values[oha]["net_worth"] - values[enemy]["net_worth"],
                        "last_hits_delta": values[oha]["last_hits"] - values[enemy]["last_hits"]}
    return answer


def bounty_interval(delta, awards, rosters):
    """Allocate complete five-player payouts against uniform team-ledger deltas.

    Multiple same-tick pickups remain multiple payouts. Unequal gold amounts
    are solved from the receipts, not a patch-specific bounty formula.
    """
    if any(len(v) != 5 or len(set(v)) != 1 or v[0] < 0 for v in delta.values()):
        raise ValueError("missing/nonuniform/negative bounty ledger delta")
    amounts = sorted({gold for _, gold in awards})
    counts = {gold: Counter(hero for hero, value in awards if value == gold) for gold in amounts}
    packets = {}
    for gold, recipients in counts.items():
        n, rest = divmod(sum(recipients.values()), 5)
        if gold <= 0 or rest:
            raise ValueError("incomplete five-player bounty payout")
        packets[gold] = n
    if sum(packets.values()) > 16:
        raise ValueError("bounty interval too wide to verify")
    if sum(gold for _, gold in awards) != 5 * (delta["2"][0] + delta["3"][0]):
        raise ValueError("bounty receipts and team ledgers do not conserve")
    solutions = []
    for allocation in product(*(range(packets[gold] + 1) for gold in amounts)):
        if sum(gold * n for gold, n in zip(amounts, allocation)) != delta["2"][0]:
            continue
        valid = True
        for gold, n in zip(amounts, allocation):
            expected = Counter({hero: number * n for hero, number in rosters["2"].items()})
            expected.update({hero: number * (packets[gold] - n) for hero, number in rosters["3"].items()})
            if +expected != counts[gold]:
                valid = False
                break
        if valid:
            a = sum(allocation)
            solutions.append((a, sum(packets.values()) - a))
    if not solutions:
        raise ValueError("bounty payout cannot be assigned to the observed rosters/ledgers")
    return {side: [min(v[i] for v in solutions), max(v[i] for v in solutions)]
            for i, side in enumerate(("2", "3"))}


def bounty_counts(frames, awards, origin, target, rosters):
    common = sorted(t for t, teams in frames.items() if set(teams) == {"2", "3"} and t <= target)
    before = [t for t in common if t <= origin]
    if not before or target not in common:
        raise ValueError("bounty baseline or exact common cutoff missing")
    prior = before[-1]
    if any(value != 0 for values in frames[prior].values() for value in values):
        raise ValueError("bounty baseline is not zero; earlier pickups need their own evidence")
    bounds = {"2": [0, 0], "3": [0, 0]}
    for tick in (t for t in common if t > prior):
        delta = {side: [b - a for a, b in zip(frames[prior][side], frames[tick][side])]
                 for side in ("2", "3")}
        interval = bounty_interval(delta, [(hero, gold) for at, hero, gold in awards if prior < at <= tick], rosters)
        for side in bounds:
            bounds[side] = [a + b for a, b in zip(bounds[side], interval[side])]
        prior = tick
    return {"status": "confirmed" if all(a == b for a, b in bounds.values()) else "ambiguous",
            "counts": bounds, "baseline_tick": before[-1], "cutoff_tick": target}


def run(folder, assignment, ledger_state, oha="2", minutes=10):
    folder = Path(folder)
    report = cutoffs.run(folder, minutes)
    samples = report["cutoffs"]
    if not all(s["available"] for s in samples):
        raise ValueError("actual common cutoff missing")
    targets = {s["tick"] for s in samples}
    resources, units, bounty = {}, {}, {}
    for row in rows(folder / "state.tsv"):
        if int(row[0]) in targets and row[1] == "CDOTA_PlayerResource":
            resources[int(row[0])] = fields(row)
    for row in rows(folder / "units.tsv"):
        if int(row[0]) in targets and row[2] in KINDS.values():
            units.setdefault(int(row[0]), {})[row[3]] = row
    bounty_error = None
    try:
        for row in rows(ledger_state):
            tick = int(row[0])
            if tick > max(targets):
                break
            if row[1] in ("CDOTA_DataRadiant", "CDOTA_DataDire"):
                side = "2" if row[1] == "CDOTA_DataRadiant" else "3"
                values = {}
                for value in row[5:]:
                    match = re.fullmatch(r"m_vecDataTeam\.(\d{4})\.m_iBountyGold=(\d+)", value)
                    if match:
                        values[int(match[1])] = int(match[2])
                if set(values) != set(range(5)):
                    raise ValueError("five bounty ledger members missing")
                bounty.setdefault(tick, {})[side] = [values[i] for i in range(5)]
    except (OSError, ValueError) as error:
        bounty_error = str(error)
    awards = [(int(e[0]), e[6], int(e[8])) for e in rows(folder / "events.tsv")
              if e[1] == "GOLD" and e[15] == "17"]
    result = {"scope": "reviewed opening-lane hero totals; scoreboard LH includes neutrals/summons",
              "identity": "PR selected handle -> main hero raw ID -> same raw team-ledger ID",
              "oha_team": oha, "bot_status": report["bot_status"],
              "roster_issues": report["roster_issues"], "cutoffs": []}
    for s in samples:
        tick = s["tick"]
        heroes = join_heroes(s, resources[tick], units[tick])
        rosters = {side: Counter("npc_dota_hero_" + {
            "Sniper": "sniper", "DragonKnight": "dragon_knight", "Warlock": "warlock",
            "SkeletonKing": "skeleton_king", "ShadowShaman": "shadow_shaman"}[p["hero"]]
                                for p in heroes.values() if p["side"] == side) for side in ("2", "3")}
        try:
            if bounty_error:
                raise ValueError(bounty_error)
            runes = bounty_counts(bounty, awards, report["origin"], tick, rosters)
        except ValueError as error:
            runes = {"status": "unverified", "reason": str(error)}
        result["cutoffs"].append({"minute": s["minute"], "clock": s["clock"], "tick": tick,
                                  "lanes": lane_totals(heroes, assignment, oha),
                                  "heroes": heroes, "bounty_runes": runes})
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("replay", type=Path)
    parser.add_argument("--lane-map", type=Path, required=True, help="JSON mapping reviewed PR slots 0..9 to top/mid/bottom")
    parser.add_argument("--ledger-state", type=Path, required=True, help="actual state.tsv containing m_iBountyGold")
    parser.add_argument("--oha-team", choices=("2", "3"), default="2")
    parser.add_argument("--minutes", type=int, choices=(10, 15), default=10)
    args = parser.parse_args()
    try:
        assignment = {int(k): v for k, v in json.loads(args.lane_map.read_text(encoding="utf-8-sig")).items()}
        result = run(args.replay, assignment, args.ledger_state, args.oha_team, args.minutes)
    except (OSError, ValueError, KeyError) as error:
        print(json.dumps({"status": "unverified", "reason": str(error)}))
        return 1
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0 if all(s["bounty_runes"]["status"] == "confirmed" for s in result["cutoffs"]) else 2


if __name__ == "__main__":
    raise SystemExit(main())
