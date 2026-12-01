"""Side trial: observed recipient-position gold (not scoreboard net worth).
Where possible join each ordinary gold receipt to a unique same-side creep
death and classify the source. The lane is a receipt-location proxy; ambiguous
mirror/geometry/source is kept separate rather than assigned to a lane.
"""
from bisect import bisect_left, bisect_right
from collections import Counter, defaultdict
from pathlib import Path
from math import hypot
import argparse
import csv
import json
names = dict(zip(("sniper","dragon_knight","warlock","skeleton_king","shadow_shaman"),
                 ("Sniper","DragonKnight","Warlock","SkeletonKing","ShadowShaman")))
def rows(folder, name):
    with (folder / name).open(encoding="utf-8") as src:
        yield from csv.reader(src, delimiter="\t")
def lane(x,y):
    if x < -3500 and y >= 900: return "top"
    if x >= 2800 and y < -3500: return "bottom"
    return "other"
def kind(name):
    if name in ("npc_dota_goodguys_siege", "npc_dota_badguys_siege"): return "siege"
    if name.startswith(("npc_dota_creep_badguys_", "npc_dota_creep_goodguys_")):
        return name.rsplit("_",1)[1]
def run(folder, minutes=10):
    horn=next(r for r in rows(folder,"actions.tsv") if r[1]=="GAME_STATE" and r[7]=="5")
    start=int(horn[9])
    track=defaultdict(list)
    for r in rows(folder,"units.tsv"):
        if r[1] in ("2","3") and r[2] in names.values():
            track[r[1],r[2]].append((int(r[0]), float(r[4]),float(r[5])))
    ticks={k:[r[0] for r in v] for k,v in track.items()}
    def gap(side,hero,tick,x,y):
        k=side,hero
        i=bisect_left(ticks.get(k,[]),tick)
        return min((hypot(xx-x,yy-y) for t,xx,yy in track[k][max(0,i-2):i+2]
                    if abs(t-tick)<=34),default=1e6)
    def sorted_counter(d):
        return {"/".join(map(str,k)):v for k,v in sorted(d.items())}
    death=defaultdict(list)
    for r in rows(folder,"events.tsv"):
        if r[1]=="DEATH" and r[3] in ("2","3") and r[4] in ("2","3") and r[3]!=r[4] and kind(r[6]):
            death[r[3]].append((int(r[0]),r[5],r[17],kind(r[6])))
    dt={s:[a[0] for a in seq] for s,seq in death.items()}
    total, sourced, bins, reason, missing=Counter(),Counter(),Counter(),Counter(),Counter()
    for r in rows(folder,"events.tsv"):
        tick=int(r[0]); rel=tick-start
        if r[1]!="GOLD" or not 0<=rel<1800*minutes or not r[10] or not r[11]: continue
        hero=names.get(r[6].removeprefix("npc_dota_hero_"))
        if not hero: continue
        x,y=map(float,r[10:12]); a,b=(gap(side,hero,tick,x,y) for side in ("2","3"))
        period=int(rel//9000)
        side="?" if min(a,b)>390 or abs(a-b)<100 else "2" if a<b else "3"
        gold=int(r[8])
        reason[period,side,r[15]]+=gold
        if r[15]!="13": continue
        loc=lane(x,y)
        total[period,side,loc]+=gold
        bins[period,side,hero]+=gold
        sat=dt.get(side,[])
        i,j=bisect_left(sat,tick-12),bisect_right(sat,tick+12)
        choices=[(direct, typ) for _,direct,owner,typ in death[side][i:j]
                 if r[6] in (direct,owner)]
        if side=="?" or len(choices)!=1:
            missing[period,side,loc]+=gold
        else:
            direct, typ=choices[0]
            source="hero" if direct==r[6] else "summon"
            sourced[period,side,loc,typ,source,hero]+=gold
    return {"periods":[f"{m-5}-{m}" for m in range(5,minutes+1,5)],"ordinary_receipt_location":sorted_counter(total),
            "ordinary_recipient":sorted_counter(bins),"unique_source":sorted_counter(sourced),
            "unjoined_source":sorted_counter(missing),"reasons":sorted_counter(reason)}
if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("replay",type=Path)
    p.add_argument("--minutes",type=int,choices=(10,15),default=10)
    args=p.parse_args()
    print(json.dumps(run(args.replay,args.minutes),indent=2))
