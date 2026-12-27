"""Score a 25-minute trial. Usage: python -B scripts/calculate_midgame.py TRIAL_DIR"""
import csv
import json
from pathlib import Path
import re
import runpy
import sys

from calculate_mirror_lane import FIELDS, first_common_tick, identities, require


STANDARD = "team-net-25m-v1"
MINUTES = (5, 10, 15, 20, 25)
LANES = ("top", "mid", "bottom")
MONEY = ("CreepKill", "NeutralKill", "SummonKill", "HeroKill", "Bounty", "Other", "TotalEarned")
PR = re.compile(r"m_vecPlayerTeamData\.(\d{4})\.(m_hSelectedHero|m_i(?:Kills|BountyRunes|WaterRunes|PowerRunes))=(\d+)")


def snapshots(lines, ticks, heroes):
    result = {}
    for line in lines:
        tick, kind, _ = line.split("\t", 2)
        tick = int(tick)
        if kind != "CDOTA_PlayerResource" or tick not in ticks:
            continue
        require(tick not in result, "duplicate PR snapshot")
        fields = {pid: {} for pid in heroes}
        for slot, key, value in PR.findall(line):
            pid = str(int(slot))
            if pid in fields:
                require(key not in fields[pid], "duplicate PR field")
                fields[pid][key] = int(value)
        for pid, hero in heroes.items():
            require(len(fields[pid]) == 5 and
                    fields[pid]["m_hSelectedHero"] == int(hero["hero_handle"]), "bad PR identity or data")
        result[tick] = fields
    require(set(result) == set(ticks), "missing PR snapshot")
    return result


def cutoff(ledger, horn, minute, heroes):
    tick = first_common_tick(ledger, minute * 60)
    require(tick is not None and 0 <= tick - horn - minute * 1800 < 30, "missing or late common cutoff")
    matched = [r for r in ledger if r["tick"] == tick]
    teams = {str(r["team"]): r["players"] for r in matched}
    require(len(matched) == 2 and set(teams) == {"2", "3"}, "bad paired ledger")
    players = {}
    for pid, hero in heroes.items():
        side = teams[hero["side"]]
        require(len(side) == 5, "incomplete team")
        row = side[hero["ledger_slot"]]
        require(row["m_nPlayerID"] == hero["raw_id"], "player identity changed")
        vals = [row[key] for key in FIELDS.values()]
        if minute == 10:
            require(vals[:4] == hero["values"][:4], "opening ledger mismatch")
        players[pid] = dict(values=vals, gold={k: row["m_i" + k + "Gold"] for k in MONEY},
                            lost=row["m_iGoldLostToDeath"])
    return dict(minute=minute, tick=tick, clock=f"{minute}:{(tick-horn-minute*1800)/30:05.2f}", players=players)


def calculate(root, minutes=MINUTES):
    read = lambda name: json.loads((root / (name + ".json")).read_bytes())
    b, entry, ledger = map(read, ("brief", "entry-ready", "ledgers"))
    identities(b, entry)
    mid = str(b["matchId"])
    raw = root.parent / f"review-r{int(b['round'])}-{int(mid)}-analysis"
    meta = json.loads((raw / "parser-complete.json").read_bytes())
    horn = meta["hornTick"]
    require(meta["complete"] and meta["lastTick"] >= horn + minutes[-1] * 1800, "short replay")
    heroes, lanes = b["hero10"], read("lane-map")
    damage = runpy.run_path(str(Path(__file__).with_name("report-lane-harass.py")))
    groups = damage["groups_from_inputs"](entry, lanes, read("lane-summary"))
    with (raw / "events.tsv").open(encoding="utf8") as src:
        harass = damage["collect"](csv.reader(src, delimiter="\t"), horn, groups, minutes[-1])
    periods = [cutoff(ledger, horn, minute, heroes) for minute in minutes]
    with (raw / "state.tsv").open(encoding="utf8") as src:
        pr = snapshots(src, {c["tick"] for c in periods}, heroes)
    for i, c in enumerate(periods):
        scores = c["scores"] = {}
        players = c["players"]
        for pid, player in players.items():
            player["pr"] = pr[c["tick"]][pid]
        for lane in (*LANES, "all"):
            ids = [[k for k in heroes if heroes[k]["side"] == s and (lane == "all" or lanes[k] == lane)]
                   for s in ("2", "3")]
            both = [[sum(players[k]["values"][u] for k in team) for u in range(5)] for team in ids]
            dr = [sum(hit[s] for per in harass["periods"][:i+1] for l, hit in per["damage"].items()
                      if l == lane or lane == "all") for s in ("2", "3")]
            stats = {key: [sum(players[k]["pr"]["m_i" + key] for k in team) for team in ids]
                     for key in ("Kills", "BountyRunes", "WaterRunes", "PowerRunes")}
            scores[lane] = dict(values=both, delta=[x-y for x, y in zip(*both)], damage=dr, **stats)
        if c["minute"] <= 10:
            ref = next(z for z in b["cutoffs"] if z["minute"] == c["minute"])
            require(c["tick"] == ref["tick"] and all(scores[l]["delta"][:4] == ref["lanes"][l]["delta"]
                                                       for l in LANES), "opening check failed")
    return dict(round=b["round"], matchId=mid, code=b["playedCode"], clientBuild=b["client"]["build"],
                observedLanes=lanes, vector=["NW", "earnedXP", "LH", "deny", "creepGold"],
                periods=periods, harass=harass, standard=STANDARD,
                numericPass=(periods[-1]["scores"]["all"]["delta"][0] >= 2500 if minutes == MINUTES else None))


def evaluate_batch(rows):
    """Chronological entries including excluded trials since the current version began."""
    require(bool(rows), "empty batch")
    valid = []
    for j, row in enumerate(rows):
        require(row["round"] == rows[0]["round"] + j, "missing or repeated round")
        require(row["standard"] == STANDARD and all(row[k] == rows[0][k] for k in
                ("code", "clientBuild", "settings")), "mixed batch")
        require(type(row["qualified"]) is bool, "qualification unknown")
        if not row["qualified"]:
            continue
        require(row["settings"]["lanes"] == row["observedLanes"], "wrong lanes")
        require([p["minute"] for p in row["periods"]] == list(MINUTES), "incomplete intervals")
        end = row["periods"][-1]["scores"]["all"]
        delta = end["values"][0][0] - end["values"][1][0]
        require(delta == end["delta"][0] and (delta >= 2500) is row["numericPass"], "bad NW result")
        valid.append(row)
    require(len({r["matchId"] for r in valid}) == len(valid), "duplicate match")
    group = valid[-5:]
    passed = sum(r["numericPass"] for r in group)
    reviewed = all(r.get("fullReview") is True and r.get("unresolvedFaults") == [] for r in group)
    return dict(rounds=[r["round"] for r in group], qualified=len(group), numericPasses=passed,
                reviewed=reviewed, stagePass=passed == 5 and reviewed)


if __name__ == "__main__":
    root = Path(sys.argv[1])
    print(json.dumps(calculate(root), indent=2))
