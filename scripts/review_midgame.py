"""Independent midgame review flags. Never used as an acceptance gate."""
import csv
import json
import math
import statistics
import sys
from collections import defaultdict
from pathlib import Path

from calculate_mirror_lane import first_common_tick, require


FIELDS = ("NetWorth", "CreepKillGold", "BuildingGold", "HeroKillGold", "TotalEarnedXP")
FIXED = ("sniper", "dragon_knight", "skeleton_king", "shadow_shaman", "warlock")


def net_series(ledger, minutes=(10,15,20,25), through=None):
    bounds = [first_common_tick(ledger, m*60) for m in minutes]
    require(None not in bounds, "missing common tick")
    data = defaultdict(dict)
    for r in ledger:
        if bounds[0] <= r["tick"] <= (through or bounds[-1]):
            side = str(r["team"])
            require(side not in data[r["tick"]] and len(r["players"]) == 5, "duplicate or short ledger")
            data[r["tick"]][side] = [sum(p["m_i"+k] for p in r["players"]) for k in FIELDS]
    series = {t: [a-b for a,b in zip(teams["2"],teams["3"])]
              for t,teams in sorted(data.items()) if set(teams) == {"2","3"}}
    return series, bounds


def segments(series, bounds):
    return {name: dict(zip(FIELDS, [x-y for x,y in zip(series[b],series[a])]))
            for name,a,b in zip(("10-15","15-20","20-25","10-25"),
                                bounds[:3]+bounds[:1],bounds[1:]+bounds[-1:])}


def medians(reports):
    require(bool(reports) and len(reports) <= 5, "empty or oversized batch")
    require(len({r["round"] for r in reports}) == len(reports) and
            all(all(r[k] == reports[0][k] for k in ("code","build","batchStart","settingsHash"))
                for r in reports), "mixed or duplicate batch")
    return {part:{field:statistics.median(r["segments"][part][field] for r in reports)
                  for field in FIELDS} for part in reports[0]["segments"]}


def declines(series):
    """One deepest drawdown for each overlapping set of qualifying windows."""
    flags = []
    for t, vals in series.items():
        high = max((k for k in series if t-1800 <= k <= t), key=lambda k:series[k][0])
        loss = series[high][0]-vals[0]
        if loss > 2500:
            hit = dict(kind="drawdown", start=high, end=t, loss=loss)
            if flags and high <= flags[-1]["end"]:
                if loss > flags[-1]["loss"]:
                    flags[-1] = hit
            else:
                flags.append(hit)
    return flags


def triggers(series, bounds, deaths, controls, buildings, deep, pickups):
    flags = declines(series)
    start,end = bounds[0],bounds[-1]
    own = sorted(t for t,i in deaths if i < 5 and start < t <= end)
    for a,b in zip(own,own[2:]):
        if b-a <= 900:
            flags.append(dict(kind="threeDeaths", start=a, end=b))
    for (tick,source,ability),targets in controls.items():
        if start < tick <= end and len(targets) >= 3:
            flags.append(dict(kind="areaControl", start=tick, end=tick, source=source,
                              effect=ability, targets=sorted(targets)))
    for a,b in deep:
        flags.append(dict(kind="deepWithoutCarry", start=a, end=b))
    # Two enemy deaths in a 20s exchange and strictly more than own losses.
    # No visible objective is a review prompt, never proof of wasted time.
    for t,i in sorted(deaths):
        if i < 5 or t <= start or t+600 > end:
            continue
        group = [v for k,v in deaths if t <= k <= t+600]
        enemy = sum(v >= 5 for v in group)
        if enemy < 2 or 2*enemy <= len(group):
            continue
        last = max(k for k,v in deaths if t <= k <= t+600 and v >= 5)
        if any(last < k <= min(last+1800, end) and team==3 for k,team in buildings):
            continue
        if any(last < k <= min(last+1800, end) and team==2 for k,team in pickups):
            continue
        flags.append(dict(kind="checkConversion" if last+1800 <= end else "conversionCensored",
                          start=t, end=last, observedUntil=min(end,last+1800)))
    return flags


def group_flags(flags):
    groups = []
    for f in sorted(flags,key=lambda e:e["start"]):
        # Keep the first twenty seconds following a control hit with the
        # resulting casualties, even if the first death is delayed.
        until = max((z["end"] + (600 if z["kind"]=="areaControl" else 150)
                     for z in groups[-1]["flags"]), default=0) if groups else 0
        if not groups or f["start"] > until:
            groups.append(dict(start=f["start"],end=f["end"],flags=[]))
        g = groups[-1]
        g["end"] = max(g["end"], f["end"])
        g["flags"].append(f)
    return groups


def team_heals(log, events, horn, bounds, deaths, buildings):
    """Postgame evidence only. One hero heal can have multiple recipients."""
    start, end = bounds[0], bounds[-1]
    heroes = {"npc_dota_hero_" + h for h in FIXED}
    heals = defaultdict(dict)
    for e in events:
        if e[1] != "HEAL" or e[7] not in ("item_mekansm", "item_guardian_greaves"):
            continue
        tick = int(e[0])
        if not start < tick <= end or e[14] == "true" or e[6] not in heroes:
            continue
        if e[3] not in ("2", "3") or e[3] != e[4] or int(e[8]) <= 0:
            continue
        targets = heals[tick, int(e[3]), e[5], e[7]]
        require(e[6] not in targets, "duplicate heal for a real hero in one activation")
        targets[e[6]] = int(e[8])

    orders = []
    malformed = 0
    if log is not None:
        for line in log:
            _, marker, rest = line.partition("[XY mek-submitted]")
            if not marker:
                continue
            fields = dict(x.split("=", 1) for x in rest.split() if "=" in x)
            try:
                tick = horn + round(float(fields["t"]) * 30)
                caster, reason = fields["hero"], fields["reason"]
            except (KeyError, ValueError, OverflowError):
                malformed += 1
                continue
            if start < tick <= end:
                orders.append(dict(tick=tick, caster=caster, reason=reason,
                                   candidateActivations=[]))

    activations = []
    for (tick, team, caster, item), actual in sorted(heals.items()):
        row = dict(tick=tick, team=team, caster=caster, item=item, actual=actual,
                   amount=sum(actual.values()), seconds=round((tick-horn)/30, 3),
                   followupSeconds=round(min(end-tick, 1800)/30, 3),
                   deaths20=[[k, i] for k, i in deaths if tick <= k <= min(tick+600, end)],
                   buildings60=[[k, side] for k, side in buildings if tick <= k <= min(tick+1800, end)])
        if team == 2 and item == "item_mekansm":
            # Immediate cast. One tick of clock rounding, up to 0.5s for observation.
            row["candidateOrders"] = []
            for i, order in enumerate(orders):
                if order["caster"] == caster and -1 <= tick-order["tick"] <= 15:
                    row["candidateOrders"].append(i)
                    order["candidateActivations"].append(len(activations))
        activations.append(row)
    for order in orders:
        hits = order["candidateActivations"]
        if not hits:
            order["status"] = "truncated" if end-order["tick"] < 15 else "noHeroHealObserved"
        elif len(hits) == 1 and len(activations[hits[0]]["candidateOrders"]) == 1:
            order["status"] = "matched"
        else:
            order["status"] = "ambiguous"
    return dict(logPresent=log is not None, malformed=malformed, submissions=orders, activations=activations,
                note="10-25. Positive non-illusion hero healing only. Unmatched does not prove failure. "
                     "Global deaths and buildings are context, not causal attribution.")


def review(q):
    import hashlib
    read = lambda key:json.loads((q/(key+".json")).read_bytes())
    b,score,plan = read("brief"),read("midgame"),read("plan")
    raw = q.parent/f"review-r{b['round']}-{b['matchId']}-analysis"
    horn = read("replay-review")["horn"]
    minutes = [p["minute"] for p in score["periods"][1:]]
    if score.get("endTick") is None:
        require(minutes == [10,15,20,25], "incomplete midgame periods")
    series,bounds = net_series(read("ledgers"), minutes, score.get("endTick"))
    require(bounds == [p["tick"] for p in score["periods"][1:]], "cutoff mismatch")
    cuts = list(bounds)
    if score.get("endTick", bounds[-1]) > bounds[-1]:
        bounds = [*bounds, score["endTick"]]
    def tick(s):return horn+round(s*30)
    def time(t):return round((t-horn)/30,3)
    slot = {(str(2+i//5),"npc_dota_hero_"+FIXED[i%5]):i for i in range(10)}
    deaths = [(tick(x["seconds"]),slot[x["targetTeam"],x["target"]]) for x in b["deaths"]]
    buildings = [(tick(x["seconds"]),int(x["team"])) for x in read("replay-review")["buildingDeaths"]]
    pickups = [(x["tick"],x["team"]) for x in (score.get("aegisEvidence") or {}).get("pickups",[])]
    controls = defaultdict(set)
    heal_events = []
    waves,dmg = [],[]
    with (raw/"events.tsv").open(encoding="utf8") as src:
        for e in csv.reader(src,delimiter="\t"):
            t = int(e[0])
            if not bounds[0] < t <= bounds[-1] or e[14]=="true":
                continue
            if e[1] == "HEAL" and e[7] in ("item_mekansm", "item_guardian_greaves"):
                heal_events.append(e)
            a,v = slot.get((e[3],e[5])),slot.get((e[4],e[6]))
            if e[1]=="MODIFIER_ADD" and e[3]=="3" and v is not None and v<5 and any(
                    token in e[7] for token in ("stunned","shackles","voodoo","rooted","silence","fear","taunt")):
                controls[t,e[5],e[7]].add(v)
            if e[1]=="DEATH" and e[6].startswith(("npc_dota_creep_badguys_", "npc_dota_badguys_siege")):
                waves.append((t,a is not None and a<5))
            if e[1]=="DAMAGE" and e[3]=="2" and v is not None and v>=5 and a is not None:
                dmg.append((t,a,v,int(e[8])))
    # Fixed lineup only. Tower-front geometry is a screen, not a vision claim.
    frames = read("hero-frames")
    points = defaultdict(dict)
    for i in range(5):
        for w in frames[str(i)]:
            t = tick(w["t"])
            if bounds[0] < t <= bounds[-1] and w["hp"]>0:
                points[t][i] = (w["x"],w["y"])
    # Also screen contested first-tower dives. Proximity alone during
    # an uncontested lane push is too weak a signal at that tier.
    fighting = {(k//30 + offset, i) for k,i,_,_ in dmg for offset in (-1,0,1)}
    first = ((6269,-2240), (832,848), (-5275,6036))
    deep = []
    for t,players in sorted(points.items()):
        for tower in ((6400,384),(2704,2272),(-128,6016),(4944,4776)) + first:
            close = [i for i in players if math.dist(players[i],tower) <= 1200]
            if tower in first and not any((t//30,i) in fighting and math.dist(players[i],tower)<=700 for i in close):
                continue
            if len(close)>=2 and (0 not in players or math.dist(players[0],tower)>2400):
                if deep and t-deep[-1][1] <= 60:
                    deep[-1][1]=t
                else:
                    deep.append([t,t])
                break
    flags = triggers(series,bounds,deaths,controls,buildings,deep,pickups)
    grouped = group_flags(flags)
    for g in grouped:
        t = min((f["start"] for f in g["flags"] if f["kind"]=="areaControl"),default=g["start"])
        end = min(bounds[-1],t+1800)
        g.update(anchor=time(t), span=[time(g["start"]),time(g["end"])],
                 deaths20=[[time(k),i] for k,i in deaths if t<=k<=min(end,t+600)],
                 buildings60=[[time(k),team] for k,team in buildings if t<=k<=end],
                 availableSeconds=round((end-t)/30,2),
                 directDamage20=[sum(n for k,x,_,n in dmg if t<=k<=min(end,t+600) and x==i) for i in range(5)],
                 enemyCreeps60=sum(t<=k<=end for k,_ in waves),
                 withoutDirectHeroLastHit60=sum(t<=k<=end and not hit for k,hit in waves))
        for f in g["flags"]:
            f["seconds"]=[time(f["start"]),time(f["end"])]
    log = q / f"console.{b['matchId']}.log"
    if log.is_file():
        with log.open(encoding="utf8", errors="replace") as src:
            healing = team_heals(src, heal_events, horn, bounds, deaths, buildings)
    else:
        healing = team_heals(None, heal_events, horn, bounds, deaths, buildings)
    if score.get("endTick"):
        healing["note"] = healing["note"].replace("10-25.", "From 10 minutes through review end.")
    changes = {f"{a}-{b}": dict(zip(FIELDS, [x-y for x,y in zip(series[v],series[u])]))
               for a,b,u,v in zip(minutes,minutes[1:],cuts,cuts[1:])}
    if len(cuts) >= 4:
        changes.update(segments(series, cuts[:4]))
    settings={k:plan[k] for k in ("opponentRuntime","opponentMirror","speed","human","heroes","steamAppBuild")}
    settings.update(lanes=b["laneMap"])
    return dict(round=b["round"],matchId=b["matchId"],code=b["playedCode"],build=b["client"]["build"],
                batchStart=plan.get("batchStart",b["round"]),
                settingsHash=hashlib.sha256(json.dumps(settings,sort_keys=True).encode()).hexdigest(),
                horn=horn, cutoffs=bounds,teamHeals=healing,segments=changes,groups=grouped,
                note="Postgame only. Fixed Sniper carry proxy. Creep deaths without direct hero credit include summons and denies. Verify visibility and opportunity manually.")


if __name__=="__main__":
    reports = [review(Path(arg)) for arg in sys.argv[1:]]
    print(json.dumps(dict(reports=reports,medians=medians(reports)),indent=2))
