"""Scoreboard report at first common replay sample at or after each fixed minute. Fail when a required sample is missing."""
from collections import defaultdict
from pathlib import Path
import argparse,csv,re
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("replay",type=Path)
parser.add_argument("--minutes",type=int,choices=(10,15),default=10)
args=parser.parse_args()
root=args.replay
cutoffs=tuple(range(5,args.minutes+1,5))
with (root/"actions.tsv").open(encoding="utf-8") as f:
 start=next(int(a[9]) for a in csv.reader(f,delimiter="\t") if a[1]=="GAME_STATE" and a[7]=="5")
hero={35:"火枪",49:"龙骑",42:"骷髅王",27:"小 Y",37:"术士"}
roster={}
types=("m_iNetWorth","m_iTotalEarnedXP","m_iLastHitCount","m_iDenyCount")
times=defaultdict(dict)
with (root/"xp"/"state.tsv").open(encoding="utf-8") as f:
 for row in csv.reader(f,delimiter="\t"):
  tick=int(row[0])
  if tick>start+1800*cutoffs[-1]+30:break
  if row[1]=="CDOTA_PlayerResource":
   for x in row[5:]:
    if (m:=re.fullmatch(r"m_vecPlayerTeamData\.(\d{4})\.m_nSelectedHeroID=(\d+)",x)) and int(m[2]) in hero:
     roster[int(m[1])]=hero[int(m[2])]
  if row[1] not in ("CDOTA_DataRadiant","CDOTA_DataDire"):continue
  if tick<start+9000:continue
  d={a:b for s in row[5:] if "=" in s for a,b in (s.split("=",1),)}
  vals=[tuple(int(d[f'm_vecDataTeam.{i:04d}.{stat}']) for stat in types) for i in range(5)]
  times[tick][row[1][10:]]=vals
output={}
for minute in cutoffs:
 ticks=[t for t in times if start+1800*minute<=t<=start+1800*minute+30 and len(times[t])==2]
 if not ticks: raise SystemExit(f"missing simultaneous {args.minutes}-minute trial sample at {minute}:00")
 tick=min(ticks); a,b=(times[tick][s] for s in ("Radiant","Dire"))
 fa,fb=tuple(map(sum,zip(*a))),tuple(map(sum,zip(*b)))
 sec=(tick-start)%1800/30
 print(f"| {minute}:00.{round(sec*100):02d} | {fa[0]:,}:{fb[0]:,}（{fa[0]-fb[0]:+,}） | {fa[1]-fb[1]:+,} | {fa[2]}:{fb[2]} | {fa[3]}:{fb[3]} |")
 output[minute]=(a,b)
for h in ("龙骑","术士","骷髅王","小 Y","火枪"):
 x=next(i for i in range(5) if roster.get(i)==h)
 y=next(i-5 for i in range(5,10) if roster.get(i)==h)
 print(h,[(m, output[m][0][x],output[m][1][y]) for m in cutoffs])
