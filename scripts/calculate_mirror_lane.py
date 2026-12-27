"""Read a trial directory and print mirror-pair scores as JSON.

Usage: python -B scripts/calculate_mirror_lane.py TRIAL_DIR [xp/state.tsv]
Call evaluate_batch(rows) with chronological results after annotating each
with qualified (bool), settings (fixed verified match conditions),
fullReview (all five heroes over 0–600) and unresolvedFaults (list).
"""
import json
from pathlib import Path
import re
import sys
from statistics import median


STANDARD = "team-xp-mirror-medians-v2"
FIRST_ROUND = 472
NAMES = {"Sniper": "sniper", "DragonKnight": "dragon_knight",
         "SkeletonKing": "skeleton_king", "ShadowShaman": "shadow_shaman",
         "Warlock": "warlock"}
PAIR = ("SkeletonKing", "ShadowShaman")
FIELDS = {"netWorth": "m_iNetWorth", "earnedXP": "m_iTotalEarnedXP",
          "lastHits": "m_iLastHitCount", "denies": "m_iDenyCount",
          "m_iCreepKillGold": "m_iCreepKillGold"}


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def identities(brief, entry):
    """Roster IDs identify heroes. Ledger slots are local to each team."""
    require(str(entry["matchId"]) == str(brief["matchId"]), "match ID mismatch")
    require(entry["scripts"]["dire"] == ["1627071163"], "unexpected opponent")
    code = brief["playedCode"]
    require(re.fullmatch("[0-9a-f]{40}", code), "missing behavior SHA")
    teams = {"2": {}, "3": {}}
    expected_loads = set()
    heroes = brief["hero10"]
    require(len(heroes) == 10 and heroes.keys() == entry["roster"].keys(), "incomplete roster")
    for pid, hero in heroes.items():
        side, name, slot = str(hero["side"]), hero["hero"], hero["ledger_slot"]
        require(side in teams and name in NAMES and name not in teams[side], "invalid mirror lineup")
        require(type(slot) is int and 0 <= slot < 5, "invalid ledger slot")
        npc = "npc_dota_hero_" + NAMES[name]
        require(entry["roster"][pid] == npc, f"roster mismatch for {pid}")
        teams[side][name] = hero
        if side == "2":
            expected_loads.add((code, side, pid, npc))
    require(set(map(tuple, entry["loaded"])) == expected_loads, "loaded behavior or team mismatch")
    for team in teams.values():
        require({h["ledger_slot"] for h in team.values()} == set(range(5)), "duplicate slot")
    require(len({h["raw_id"] for h in heroes.values()}) == 10, "duplicate raw player")
    return teams


def player_kills(lines, brief):
    """Use the same PR snapshots as the economy. Final PR may include late kills."""
    ticks = {c["tick"] for c in brief["cutoffs"] if c["minute"] in (5, 10)}
    heroes = brief["hero10"]
    result = {}
    for line in lines:
        if "\tCDOTA_PlayerResource\t" not in line:
            continue
        fields = line.rstrip("\r\n").split("\t")
        tick = int(fields[0])
        if tick not in ticks:
            continue
        require(tick not in result, "duplicate player snapshot")
        data = {}
        for field in fields[5:]:
            match = re.fullmatch(r"m_vecPlayerTeamData\.(\d{4})\.(m_hSelectedHero|m_iKills)=(\d+)", field)
            if match:
                pid = str(int(match[1]))
                key = (pid, match[2])
                require(key not in data, "duplicate player field")
                data[key] = int(match[3])
        kills = {}
        for pid, hero in heroes.items():
            handle = int(hero["hero_handle"])
            require(data.get((pid, "m_hSelectedHero")) == handle, "player hero mismatch")
            require((pid, "m_iKills") in data and handle not in kills, "missing or duplicate kill identity")
            kills[handle] = data[pid, "m_iKills"]
        result[tick] = kills
    require(result.keys() == ticks, "missing kill snapshot at cutoff")
    return result


def score_side(heroes, row, cutoff, kills):
    players = row["players"]
    require(len(players) == 5, "incomplete team ledger")
    for hero in heroes.values():
        player = players[hero["ledger_slot"]]
        require(player["m_nPlayerID"] == hero["raw_id"], "ledger identity mismatch")
        if cutoff["minute"] == 10:
            values = [player[FIELDS[key]] for key in ("netWorth", "earnedXP", "lastHits", "denies")]
            require(values == hero["values"], "10-minute hero vector mismatch")
    pair = [players[heroes[name]["ledger_slot"]] for name in PAIR]
    result = {key: sum(p[field] for p in pair) for key, field in FIELDS.items()}
    result["teamNetWorth"] = sum(p["m_iNetWorth"] for p in players)
    result["teamEarnedXP"] = sum(p["m_iTotalEarnedXP"] for p in players)
    result["sniperNW"] = players[heroes["Sniper"]["ledger_slot"]]["m_iNetWorth"]
    result["dkWarlockNW"] = sum(players[heroes[name]["ledger_slot"]]["m_iNetWorth"]
                                for name in ("DragonKnight", "Warlock"))
    require(result["teamEarnedXP"] == cutoff["team"][str(row["team"])][1], "team XP mismatch")
    result["kills"] = sum(kills[int(heroes[name]["hero_handle"])] for name in PAIR)
    result["teamKills"] = sum(kills[int(h["hero_handle"])] for h in heroes.values())
    require(result["teamNetWorth"] == cutoff["team"][str(row["team"])][0], "team NW mismatch")
    return result


def first_common_tick(ledgers, seconds):
    """Match the scoreboard's first common sample, regardless of input order."""
    ticks = {"2": set(), "3": set()}
    for row in ledgers:
        side = str(row["team"])
        if side in ticks and row["seconds"] >= seconds:
            ticks[side].add(row["tick"])
    return min(ticks["2"] & ticks["3"], default=None)


def score_delta(xy, tdx):
    keys = (*FIELDS, "teamNetWorth", "teamEarnedXP", "sniperNW", "dkWarlockNW", "kills", "teamKills")
    require(all(type(side.get(k)) is int for side in (xy, tdx) for k in keys),
            "missing or invalid mirror score")
    for side in (xy, tdx):
        require(side["teamNetWorth"] == side["netWorth"] + side["sniperNW"] + side["dkWarlockNW"],
                "mirror groups must cover team NW")
    return {k: xy[k] - tdx[k] for k in keys}


def numeric_pass(delta):
    return delta["teamNetWorth"] > 0 and delta["teamEarnedXP"] >= 0 and delta["netWorth"] >= -200


def summarize_numeric(deltas):
    """All five games enter every median, including a missed single-game gate."""
    passed = sum(numeric_pass(d) for d in deltas)
    medians = {}
    if len(deltas) == 5:
        medians = {k: median(d[k] for d in deltas)
                   for k in ("teamNetWorth", "sniperNW", "dkWarlockNW", "netWorth")}
    ok = (passed >= 4 and bool(medians) and medians["teamNetWorth"] >= 1500
          and min(medians.values()) >= 0)
    return dict(numericPasses=passed, medians=medians, numericBatchPass=ok)


def calculate(brief, ledgers, entry, player_rows):
    teams = identities(brief, entry)
    kills = player_kills(player_rows, brief)
    require(brief["vectorFields"] == ["NW", "earnedXP", "LH", "deny"], "unexpected hero vector")
    scores = []
    for minute in (5, 10):
        cuts = [c for c in brief["cutoffs"] if c["minute"] == minute]
        require(len(cuts) == 1, f"missing or duplicate {minute}-minute cutoff")
        cutoff = cuts[0]
        require(cutoff["tick"] == first_common_tick(ledgers, minute * 60),
                f"expected the first common {minute}-minute ledger tick")
        rows = [r for r in ledgers if r["tick"] == cutoff["tick"]]
        by_side = {str(r["team"]): r for r in rows}
        require(len(rows) == 2 and by_side.keys() == teams.keys(), "need both sides on one tick")
        seconds = by_side["2"]["seconds"]
        require(seconds == by_side["3"]["seconds"] and minute*60 <= seconds < minute*60 + 1,
                "mismatched or late cutoff time")
        xy, tdx = (score_side(teams[s], by_side[s], cutoff, kills[cutoff["tick"]]) for s in ("2", "3"))
        delta = score_delta(xy, tdx)
        scores.append(dict(minute=minute, tick=cutoff["tick"], clock=cutoff["clock"],
                           xy=xy, tdx=tdx, delta=delta))
    return dict(standard=STANDARD, round=brief["round"], matchId=str(brief["matchId"]),
                code=brief["playedCode"], clientBuild=brief["client"]["build"],
                historical=brief["round"] < FIRST_ROUND, cutoffs=scores,
                creepGoldNote="m_iCreepKillGold may include imps. No other gold field is added.",
                numericPass=numeric_pass(scores[-1]["delta"]))


def evaluate_batch(rows):
    """Latest uninterrupted code/build/standard only. Keep disqualified rows
    in the history so gaps cannot silently remove a failed trial. Unresolved
    faults remain blocking even after their match leaves the five-run window.
    """
    window, faults = [], []
    reviewed = True
    if rows:
        last = rows[-1]
        key = last["code"], last["clientBuild"], STANDARD
        settings = last.get("settings")
        expected = last["round"]
        seen = set()
        for row in reversed(rows):
            if row["round"] < FIRST_ROUND or row["round"] != expected:
                break
            if (row["code"], row["clientBuild"], row["standard"]) != key:
                break
            expected -= 1
            require(row["matchId"] not in seen, "duplicate trial")
            seen.add(row["matchId"])
            if isinstance(row.get("unresolvedFaults"), list):
                faults.extend(row["unresolvedFaults"])
            else:
                reviewed = False
            if row.get("qualified") is False:
                continue
            if row.get("qualified") is not True:
                reviewed = False
                continue
            if not settings or row.get("settings") != settings:
                break
            if len(window) < 5:
                if row.get("fullReview") is not True:
                    reviewed = False
                require([c["minute"] for c in row["cutoffs"]] == [5, 10],
                        "missing or misordered mirror cutoffs")
                for cutoff in row["cutoffs"]:
                    delta = score_delta(cutoff["xy"], cutoff["tdx"])
                    require(delta == cutoff["delta"], "inconsistent mirror delta")
                require(numeric_pass(delta) is row["numericPass"], "inconsistent 10-minute result")
                window.append(row)
    stats = summarize_numeric([r["cutoffs"][-1]["delta"] for r in window])
    behavior_ok = len(window) == 5 and reviewed and not faults
    return dict(standard=STANDARD, rounds=[r["round"] for r in reversed(window)],
                qualified=len(window), reviewed=reviewed, unresolvedFaults=faults,
                behaviorPass=behavior_ok, stagePass=stats["numericBatchPass"] and behavior_ok,
                **stats)


def main(args):
    try:
        require(len(args) in (1, 2), "expected TRIAL_DIR [xp/state.tsv]")
        root = Path(args[0])
        brief, ledgers, entry = (json.loads((root / name).read_text(encoding="utf-8-sig"))
                                 for name in ("brief.json", "ledgers.json", "entry-ready.json"))
        default = root.parent / f"review-r{int(brief['round'])}-{int(brief['matchId'])}-analysis" / "xp/state.tsv"
        with (Path(args[1]) if len(args) == 2 else default).open(encoding="utf-8-sig") as stream:
            result = calculate(brief, ledgers, entry, stream)
    except (OSError, ValueError, KeyError, IndexError, TypeError, AttributeError) as exc:
        print(json.dumps({"error": str(exc)}))
        return 1
    print(json.dumps(result, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
