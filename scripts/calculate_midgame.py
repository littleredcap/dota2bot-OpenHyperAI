"""Score a 25-minute trial. Usage: python -B scripts/calculate_midgame.py TRIAL_DIR"""
import csv
import json
from pathlib import Path
import re
import runpy
import sys

from calculate_mirror_lane import FIELDS, first_common_tick, identities, require


LEGACY = "team-net-25m-v1"
STANDARD = "team-net-conversion-25m-v2"
ACCEPTANCE = ("First five consecutive valid games under frozen conditions. At least four G25 >= 2500, "
              "including at least three with G25 >= G10 and (net towers >= 1 or net Aegis pickups >= 1) "
              "in (T10,T25]. All five full-team 0-25 reviews complete, no confirmed serious faults. "
              "Freeze and advance to 40 minutes on success. No rolling window.")


def tower_evidence(raw, meta, start, end):
    """Match each team鈥檚 actual lost tower handles to combat deaths, including denies."""
    if not meta.get("complete") or meta["lastTick"] < end:
        return None
    frames = {}
    with (raw / "units.tsv").open(encoding="utf8") as src:
        for e in csv.reader(src, delimiter="\t"):
            if e[2] == "tower" and int(e[6]) > 0 and int(e[7]) >= 1800:
                frames.setdefault(int(e[0]), {})[e[3]] = int(e[1])
    ticks = sorted(frames)
    if not ticks or ticks[0] > start or ticks[-1] < end:
        return None
    seen, deaths, count = set(), [], 0
    with (raw / "events.tsv").open(encoding="utf8") as src:
        for e in csv.reader(src, delimiter="\t"):
            count += 1
            if e[1] != "DEATH" or not e[6].startswith(("npc_dota_goodguys_tower", "npc_dota_badguys_tower")):
                continue
            tick, owner, name = int(e[0]), int(e[4]), e[6]
            if owner != (2 if "goodguys" in name else 3):
                return None
            if (tick, owner, name) not in seen:
                seen.add((tick, owner, name))
                deaths.append((tick, owner, name))
    if count != meta.get("events"):
        return None
    # Event ticks choose the interval, never a rounded 1-second sample.
    left = max(t for t in ticks if t <= start)
    right = min(t for t in ticks if t >= end)
    # Reject an incomplete unit feed, including a missing faction or an
    # unobserved tower death before the first cutoff (11 towers per side).
    for side in (2, 3):
        if (sum(owner == side for owner in frames[left].values())
                + sum(t <= left and owner == side for t, owner, _ in deaths) != 11):
            return None
    changes = []
    for a, b in zip(ticks, ticks[1:]):
        if a < left or b > right:
            continue
        if b-a > 30 or not frames[b].items() <= frames[a].items():
            return None
        for side in (2, 3):
            gone = sorted(k for k, s in frames[a].items() if s == side and k not in frames[b])
            hits = sorted((t, name) for t, s, name in deaths if s == side and a < t <= b)
            if len(gone) != len(hits):
                return None
            if gone:
                changes.append(dict(handles=gone, owner=side, deaths=hits))
    return changes


def objectives(start, end, towers=None, aegis=None):
    """Unknown coverage is not a draw. Only audited pickup records count."""
    net_towers = net_aegis = None
    if towers is not None:
        seen = set()
        net_towers = 0
        for change in towers:
            owner, handles, events = change["owner"], change["handles"], change["deaths"]
            require(owner in (2, 3) and len(handles) == len(events), "unmatched tower death")
            for handle in handles:
                require(handle not in seen, "duplicate tower handle")
                seen.add(handle)
            net_towers += (1 if owner == 3 else -1) * sum(start < t <= end for t, _ in events)
    if aegis is not None and aegis.get("complete") is True:
        require(aegis.get("source") and aegis["fromTick"] <= start and aegis["throughTick"] >= end,
                "unverified Aegis coverage")
        ids = set()
        net_aegis = 0
        for item in aegis["pickups"]:
            require(item["kind"] == "pickup" and item["team"] in (2, 3) and item["id"]
                    and item["id"] not in ids, "invalid or repeated Aegis pickup")
            ids.add(item["id"])
            if start < item["tick"] <= end:
                net_aegis += 1 if item["team"] == 2 else -1
    success = any(v is not None and v >= 1 for v in (net_towers, net_aegis))
    return net_towers, net_aegis, True if success else (None if None in (net_towers, net_aegis) else False)


def score(row):
    periods = row["periods"]
    require([p["minute"] for p in periods] == list(MINUTES), "incomplete intervals")
    def nw(p):
        a = p["scores"]["all"]
        delta = a["values"][0][0] - a["values"][1][0]
        require(delta == a["delta"][0], "bad NW result")
        return delta
    g10, g25 = nw(periods[1]), nw(periods[-1])
    start, end = periods[1]["tick"], periods[-1]["tick"]
    require(0 < end-start and abs(end-start-27000) < 30, "wrong interval")
    tower, aegis, converted = objectives(start, end, row.get("towerEvidence"), row.get("aegisEvidence"))
    return dict(G10=g10, G25=g25, change=g25-g10, netTowers=tower, netAegis=aegis,
                numericPass=g25 >= 2500, conversionPass=g25 >= 2500 and g25 >= g10 and converted)


def evaluate_batch(rows):
    """Supply the complete chronological ledger, beginning at the frozen batch start."""
    require(bool(rows), "empty batch")
    if rows[0]["standard"] == LEGACY:
        return evaluate_legacy(rows)
    valid, ids = [], set()
    for j, r in enumerate(rows):
        require(r["round"] == rows[0]["round"] + j and r["batchStart"] == rows[0]["round"],
                "missing round or shifted batch")
        require(r["standard"] == STANDARD and all(r[k] == rows[0][k] for k in
                ("code", "clientBuild", "settings")), "mixed batch")
        require(type(r["qualified"]) is bool, "qualification pending")
        if not r["qualified"]:
            require(r.get("exclusion"), "missing exclusion reason")
            continue
        require(len(valid) < 5, "batch frozen at five valid games")
        require(r["matchId"] and r["matchId"] not in ids, "duplicate or missing match")
        ids.add(r["matchId"])
        require(r["settings"]["lanes"] == r["observedLanes"], "wrong lanes")
        if r.get("aegisEvidence") is not None:
            require(r["aegisEvidence"]["matchId"] == r["matchId"], "wrong pickup review")
        checks = score(r)
        require(all(r[k] == v and type(r[k]) is type(v) for k, v in checks.items()), "stale score")
        valid.append(r)
    passed = sum(r["numericPass"] for r in valid)
    converted = sum(r["conversionPass"] is True for r in valid)
    reviewed = sum(r.get("fullReview") is True and isinstance(r.get("unresolvedFaults"), list)
                   and isinstance(r.get("seriousFaults"), list) and r.get("pendingReview") == []
                   for r in valid)
    clean = reviewed == 5 and all(not r["unresolvedFaults"] and not r["seriousFaults"] for r in valid)
    return dict(rounds=[r["round"] for r in valid], qualified=len(valid), numericPasses=passed,
                conversions=converted, conversionPending=[r["round"] for r in valid if r["conversionPass"] is None],
                reviewedCount=reviewed, behaviorPass=clean, stagePass=passed >= 4 and converted >= 3 and clean)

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


def calculate(root, minutes=MINUTES, *, diagnostic_only=False):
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
    result = dict(round=b["round"], matchId=mid, code=b["playedCode"], clientBuild=b["client"]["build"],
                observedLanes=lanes, vector=["NW", "earnedXP", "LH", "deny", "creepGold"],
                periods=periods, harass=harass, standard=STANDARD,
                numericPass=(periods[-1]["scores"]["all"]["delta"][0] >= 2500 if minutes == MINUTES and not diagnostic_only else None))

    if minutes == MINUTES and not diagnostic_only:
        result["towerEvidence"] = tower_evidence(raw, meta, periods[1]["tick"], periods[-1]["tick"])
        if (root / "aegis-review.json").exists():
            evidence = read("aegis-review")
            require(evidence["matchId"] == mid, "wrong pickup review")
            result["aegisEvidence"] = evidence
        result.update(score(result))
    return result


def evaluate_legacy(rows):
    """Chronological entries including excluded trials since the current version began."""
    require(bool(rows), "empty batch")
    valid = []
    for j, row in enumerate(rows):
        require(row["round"] == rows[0]["round"] + j, "missing or repeated round")
        require(row["standard"] == LEGACY and all(row[k] == rows[0][k] for k in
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
