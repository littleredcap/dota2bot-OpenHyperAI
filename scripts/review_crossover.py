"""Exploratory carry crossover evidence, never part of formal tactical scores.

Run after replay export, lane vote review and extraction of raw team ledgers.
The opening order of the players is not an identity key.
"""
import argparse
import csv
import json
from collections import Counter, defaultdict
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path

from calculate_mirror_lane import require


def local_module(name):
    spec = spec_from_file_location(name, Path(__file__).with_name(name + ".py"))
    module = module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


harass = local_module("report-lane-harass")
cutoff = local_module("report-side15-cutoff")
NAMES = {35: ("Sniper", "sniper"), 49: ("DragonKnight", "dragon_knight"),
         42: ("SkeletonKing", "skeleton_king"), 8: ("Juggernaut", "juggernaut"),
         27: ("ShadowShaman", "shadow_shaman"), 37: ("Warlock", "warlock")}
STATS = ("LastHitCount", "DenyCount", "CreepKillGold", "NeutralKillGold", "NetWorth", "TotalEarnedXP")
ROLES = ("carry", "shaman", "mid", "offlane", "warlock")
SIDES = ("xy", "tdx")
ITEMS = {42: ("blink", "armlet", "blade_mail", "black_king_bar", "crimson_guard", "heavens_halberd"),
         8: ("bfury", "yasha", "sange_and_yasha", "black_king_bar", "abyssal_blade"),
         27: ("ultimate_scepter", "force_staff", "urn_of_shadows", "mekansm", "glimmer_cape",
              "ancient_janggo", "boots_of_bearing", "guardian_greaves", "pipe")}
# 0 is an A/A control for checking the exporter. It cannot enter the six trials.
ORDER = (("AA", "2"), ("AB", "2"), ("AB", "3"), ("BA", "2"),
         ("BA", "3"), ("BB", "2"), ("BB", "3"))


def layout(index):
    require(type(index) is int and 0 <= index < len(ORDER), "bad crossover index")
    pair, xy = ORDER[index]
    return {team: dict(side=side, lineup=lineup,
                       heroes=dict(zip(ROLES, (42 if lineup == "A" else 8, 27, 35, 49, 37))))
            for side, lineup, team in zip(SIDES, pair, (xy, "3" if xy == "2" else "2"))}


def expected_lane(team, role):
    if role == "mid":
        return "mid"
    return "bottom" if (team == "2") == (role in ("carry", "shaman")) else "top"


def actor_name(hero_id):
    return "npc_dota_hero_" + NAMES[hero_id][1]


def identities(index, entry, lanes, pr, units, teams, code):
    setup = layout(index)
    require(entry["unassigned"] and entry["state"] == "ready" and not entry["errors"], "bad entry")
    scripts = {k: ["1" if setup[team]["side"] == "xy" else "1627071163"]
               for k, team in (("radiant", "2"), ("dire", "3"))}
    require(entry["scripts"] == scripts, "wrong lobby scripts")
    seen, loaded, actors = set(), [], {}
    require(len(entry["picks"]) == len(lanes) == 10, "ten players required")
    for n in range(10):
        slot = str(n)
        prefix = f"m_vecPlayerTeamData.{n:04d}."
        team = pr[f"m_vecPlayerData.{n:04d}.m_iPlayerTeam"]
        handle = pr[prefix+"m_hSelectedHero"]
        unit = units[handle]
        hero = int(pr[prefix+"m_nSelectedHeroID"])
        side = setup[team]["side"]
        roles = [role for role, h in setup[team]["heroes"].items() if h == hero]
        require(len(roles) == 1 and entry["picks"][slot] == actor_name(hero), "unexpected hero")
        role = roles[0]
        require(unit[1] == team and unit[2] == NAMES[hero][0] and unit[3] == handle, "wrong unit")
        raw = int(unit[11])
        offsets = [i for i, row in enumerate(teams[team]) if row["m_nPlayerID"] == raw]
        require(len(offsets) == 1 and (team, raw) not in seen, "ambiguous ledger owner")
        seen.add((team, raw))
        key = side + "." + role
        require(key not in actors and lanes[slot] == expected_lane(team, role), "wrong roles/lanes")
        actors[key] = dict(slot=slot, team=team, hero=hero, handle=handle, raw=raw,
                           offset=offsets[0], lane=lanes[slot], name=actor_name(hero))
        if side == "xy":
            loaded.append([code, team, slot, actor_name(hero)])
    require(sorted(entry["loaded"]) == sorted(loaded), "wrong loaded script/hero")
    require(len({a["handle"] for a in actors.values()}) == 10, "duplicate main hero")
    return actors


def snapshot(actors, teams):
    result = {}
    for key, a in actors.items():
        row = teams[a["team"]][a["offset"]]
        require(row["m_nPlayerID"] == a["raw"], "ledger identity changed")
        result[key] = {field: row["m_i"+field] for field in STATS}
    return result


def exchange(left, right):
    rows = {key: {k: value - left[key][k] for k, value in fields.items()}
            for key, fields in right.items()}
    shares = {}
    for side in SIDES:
        pair = [rows[side+"."+r] for r in ("carry", "shaman")]
        rows[side+".pair"] = {k: sum(r[k] for r in pair) for k in STATS}
        total = rows[side+".pair"]["CreepKillGold"]
        shares[side] = pair[0]["CreepKillGold"] / total if total else None
    delta = {role: {k: rows["xy."+role][k]-rows["tdx."+role][k] for k in STATS}
             for role in (*ROLES, "pair")}
    return dict(gains=rows, carryLaneGoldShare=shares, xyMinusTdx=delta)


def rows(path):
    with path.open(encoding="utf-8-sig") as stream:
        yield from csv.reader(stream, delimiter="\t")


def items(actors, inventory, horn, end):
    handles = {a["handle"]: k for k, a in actors.items() if a["hero"] in ITEMS}
    result = {k: {"item_"+name: dict(firstSeen=None, mainSlots=None)
                  for name in ITEMS[actors[k]["hero"]]} for k in handles.values()}
    for row in inventory:
        tick = int(row[0])
        key = handles.get(row[3])
        if tick > end or key is None or row[7] not in result[key]:
            continue
        item = result[key][row[7]]
        require(actors[key]["team"] == row[1] and int(row[4]) == actors[key]["raw"], "wrong item owner")
        for column in ("firstSeen", "mainSlots"):
            if column == "mainSlots" and not 0 <= int(row[5]) < 6:
                continue
            if item[column] is None or tick < item[column]["tick"]:
                item[column] = dict(tick=tick, seconds=(tick-horn)/30, slot=int(row[5]), handle=row[6])
    return result


def lives(actors, events, health, pr, horn, end):
    names = {(a["team"], a["name"]): k for k, a in actors.items()}
    deaths, triggers, revived, real = [], set(), [], []
    for row in events:
        tick = int(row[0])
        if tick > end:
            continue
        if row[1] == "ABILITY_TRIGGER" and row[7] == "skeleton_king_reincarnation":
            triggers.add(tick)
        if row[1] == "DEATH" and row[23] == "true" and row[14] == "false":
            deaths.append((tick, names[row[4], row[6]]))
    for tick, key in deaths:
        actor = actors[key]
        samples = [hp for t, hp in health[actor["handle"]] if tick < t <= tick+150]
        returns = (actor["hero"] == 42 and tick in triggers and 0 in samples[:2]
                   and any(h > 0 for h in samples[2:])
                   and not any(k == key and tick < t < tick+150 for t, k in deaths))
        record = dict(tick=tick, seconds=(tick-horn)/30, actor=key)
        if returns:
            record["returnTick"] = min(t for t, hp in health[actor["handle"]]
                                       if tick < t <= tick+150 and hp > 0)
            record["postEndpointConfirmation"] = record["returnTick"] > end
        (revived if returns else real).append(record)
    counts = Counter(d["actor"] for d in real)
    for k, a in actors.items():
        require(counts[k] == int(pr[f"m_vecPlayerTeamData.{int(a['slot']):04d}.m_iDeaths"]),
                "unresolved death vs reincarnation for "+k)
    return dict(deaths=real, reincarnations=revived)


def collect(trial, index):
    read = lambda n: json.loads((trial / (n+".json")).read_bytes())
    plan, archive, entry, lanes = map(read, ("plan", "archive", "entry-ready", "lane-map"))
    mid = plan["matchId"]
    require(mid == entry["matchId"] == archive["matchId"], "wrong replay")
    require(archive["loaded"] == entry["loaded"] and archive["speedProof"]["actualSpeed"] == 4,
            "archive and live observations differ")
    if index:
        require(plan["crossoverIndex"] == index and plan["code"] == "ca9687c1575d574cf95349e907eeeec36a56ef50"
                and str(plan["observedClientBuild"]) == "7052", "wrong trial plan")
    raw = trial.parent / f"review-r{plan['round']}-{mid}-analysis"
    meta = json.loads((raw/"parser-complete.json").read_bytes())
    require(meta["complete"] and cutoff.bot_status(raw) == ("ConfirmedTenBots", []), "unverified match")
    horn = meta["hornTick"]
    common = defaultdict(dict)
    for row in read("ledgers"):
        pair = common[row["tick"]]
        require(row["team"] not in pair and len(row["players"]) == 5, "invalid ledger")
        pair[row["team"]] = row["players"]
    ticks = sorted(t for t, pair in common.items() if set(pair) == {"2", "3"})
    from calculate_tactical import boundary
    events = list(rows(raw/"events.tsv"))
    final, reason = boundary(events, horn, meta["lastTick"], archive["cutoff"])
    if final is None:
        final = next((t for t in ticks if horn+72000 <= t < horn+72030), None)
    require(final is not None, "no common endpoint")
    anchors = {}
    for m in range(0, 41, 5):
        at = horn + m*1800
        if at > final:
            break
        tick = next((t for t in ticks if at <= t <= final and t < at+30), None)
        require(tick is not None, "missing common ledger at minute "+str(m))
        anchors[m] = tick
    require(10 in anchors, "no ten-minute sample")
    end = max(t for t in ticks if t <= final)
    require(0 <= final-end < 30, "terminal ledger gap")
    targets = set(anchors.values()) | {end}
    pr = {}
    for row in rows(raw/"xp"/"state.tsv"):
        if row[1] == "CDOTA_PlayerResource" and int(row[0]) in targets:
            pr[int(row[0])] = dict(x.split("=", 1) for x in row[5:] if "=" in x)
    require(set(pr) == targets, "missing player resources")
    handles = {pr[end][f"m_vecPlayerTeamData.{i:04d}.m_hSelectedHero"] for i in range(10)}
    health, units = defaultdict(list), defaultdict(dict)
    for row in rows(raw/"units.tsv"):
        if row[3] not in handles:
            continue
        tick = int(row[0])
        if tick in targets:
            units[tick][row[3]] = row
        if tick <= final+150:
            # The lookahead checks pre-end reincarnations only. No later orders or gains count.
            health[row[3]].append((tick, int(row[6])))
    actors = identities(index, entry, lanes, pr[end], units[end], common[end], plan["code"])
    for tick in targets:
        require(actors == identities(index, entry, lanes, pr[tick], units[tick], common[tick], plan["code"]),
                "hero mapping changed")
    stats = {m: snapshot(actors, common[t]) for m, t in anchors.items()}
    intervals = {f"{a}-{b}": exchange(stats[a], stats[b])
                 for a, b in ((0, 10), (10, 25), (25, 40)) if b in anchors}
    by_lanes = {(a["team"], a["name"]): a["lane"] for a in actors.values()}
    damage = harass.collect(events, horn, by_lanes, max(anchors))
    terminal = snapshot(actors, common[end])
    cumulative = {}
    for tick in sorted(targets):
        cumulative[tick] = {}
        for key, actor in actors.items():
            prefix = f"m_vecPlayerTeamData.{int(actor['slot']):04d}.m_i"
            cumulative[tick][key] = {k: int(pr[tick][prefix+k]) if prefix+k in pr[tick] else None
                                     for k in ("Kills", "Deaths", "Assists", "BountyRunes", "WaterRunes", "PowerRunes")}
    return dict(round=plan["round"], matchId=mid, code=plan["code"], replaySha256=archive["replaySha256"],
                crossoverIndex=index, formal=False, teams=layout(index), actors=actors, horn=horn,
                endTick=final, endReason=reason, lastLedgerTick=end, terminal=terminal,
                playerResources=cumulative, ticks=anchors, snapshots=stats, intervals=intervals,
                inventories=items(actors, rows(raw/"inventory.tsv"), horn, final),
                inventoryNote="First observed hero inventory and slots 0-5 only. No exact synthesis, delivery or readiness inferred.",
                lives=lives(actors, events, health, pr[end], horn, final), damage=damage)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("trial", type=Path)
    cli.add_argument("index", type=int, choices=range(7))
    args = cli.parse_args()
    print(json.dumps(collect(args.trial, args.index), indent=2))
