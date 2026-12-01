#!/usr/bin/env python3
"""Index retained evidence for each numbered offline study round.
A listed replay/log is not equivalent to a successfully scored round.
"""
import argparse
from pathlib import Path
import re
p=argparse.ArgumentParser(description=__doc__)
p.add_argument('--repo',type=Path,default=Path('.'))
p.add_argument('--game-dir',type=Path,help='read exact original match logs and linked replay files without opening Dota')
p.add_argument('--through',type=int,default=157)
p.add_argument('--detail',action='store_true')
p.add_argument('--signals',action='store_true',help='scan one matched archived log per round for literal diagnostics')
args=p.parse_args()
docs=args.repo/'docs'
series=docs/'BOT_LANE_15M_SERIES_7_42.md'
index=docs/'BOT_MATCH_INDEX.md'
rows={}
def lines(path):
 return path.read_text(encoding='utf-8-sig').splitlines()
def add(n,file):
 if 1<=int(n)<=args.through:
  rows.setdefault(int(n),file)
for f in (series,index):
 for line in lines(f):
  if m:=re.search(r'^\| \[(\d{1,3})\]\((BOT_MATCH_REGRESSION_[^)]+)\)',line):add(m[1],m[2])
  if m:=re.search(r'\]\((BOT_MATCH_REGRESSION_[^)]+)\)\s*[（(](\d{1,3})[）)]',line):add(m[2],m[1])
  if m:=re.search(r'^第\s*(\d{1,3})\s*局.{0,60}\]\((BOT_MATCH_DIAGNOSTIC_[^)]+)\)',line):add(m[1],m[2])
for f in sorted(docs.glob('BOT_MATCH_REGRESSION_*.md')):
 for line in lines(f)[:8]:
  if m:=re.search(r'(?:第\s*|(?<![A-Za-z])R)(\d{1,3})\s*(?:局|轮|(?<=\d)\b)',line):
   add(m[1],f.name); break
unmapped = set(range(1,args.through+1))-rows.keys()
abort = {139} & unmapped if any(re.search(r'R139.{0,36}(?:中止.{0,4}(?:建房|开战)前|(?:建房|开战)前.{0,4}中止)',s) for s in lines(series)) else set()
unmapped -= abort
raw=list((args.repo/'temp_build').glob('*'))
def dated_tag(text):
 return re.findall(r'(?:20\d{6})[-_](?:\d{4})(?:-\d{2})?',text)
def matched(names, identifiers, suffix):
 return [r.name for r in raw if r.suffix.lower()==suffix and any(n in r.name for n in names+identifiers)]
signals={
 'farm-tower-withdraw-bid': r'side-farm-tower-radius[^\r\n]* (?:long|short)-(?:primary|secondary) escape ',
 'watcher-origin-danger': r'watcher-lateral-route[^\r\n]* origin-danger ',
 'watcher-inbound-impassable': r'watcher-inbound-route[^\r\n]* inbound:not-passable|watcher-inbound-route[^\r\n]*,inbound:not-passable',
 'bounty-lost-route': r'\[OHA bounty route-stalled\]',
 'mid-rejoin-with-no-safe-wave': r'mid-owned-release[^\r\n]* no-safe-wave ',
 'mid-rejected-before-moving': r'mid-owned-no-resource ',
}
signal_rounds={key:[] for key in signals}
scores={'reports':0,'identified_demo':0,'identified_log':0,'no_confirmed_local_artifact':0}
for n,f in sorted(rows.items()):
 report=docs/f
 ss=lines(report)
 text='\n'.join(ss)
 # Use IDs stated near the report title or encoded in the filename, not
 # every comparison replay ID mentioned in the body.
 ident=list(dict.fromkeys(re.findall(r'(?<!\d)9\d{9}(?!\d)',f)))
 if not ident:
  for line in ss[:14]:
   if re.match(r'^#{1,2} |^\s*(?:[-*]\s*)?(?:录像|比赛\s*ID|对局|Match|原始|记录)',line,re.I):
    found=re.findall(r'(?<!\d)9\d{9}(?!\d)',line)
    if len(set(found))==1: ident.extend(found)
 demos=matched(dated_tag(f)+re.findall(r'(?i)\b[\w.-]+\.dem\b',text),ident,'.dem')
 logs=matched(dated_tag(f)+re.findall(r'(?i)\b[\w.-]+\.log\b',text),ident,'.log')
 direct=re.compile(r'(?<![A-Za-z0-9])r'+str(n)+r'(?!\d)',re.I)
 demos=sorted(set(demos)|{r.name for r in raw if r.suffix.lower()=='.dem' and direct.search(r.name)})
 logs=sorted(set(logs)|{r.name for r in raw if r.suffix.lower()=='.log' and direct.search(r.name)})
 if args.game_dir:
  # Valve names SourceTV replays by start time rather than match ID.
  # Use only the replay name actually cited by an exact ID console log.
  for match_id in ident:
   live=args.game_dir/f'console.{match_id}.log'
   if not live.is_file(): continue
   logs.append('game:'+live.name)
   source=live.read_text(encoding='utf-8-sig',errors='replace')
   pattern=r'(?im)(?:^playdemo\s+|Completed SourceTV demo\s+")replays/([a-z0-9_.-]+\.dem)\b'
   source=source.replace(chr(92),'/')
   for name in set(re.findall(pattern,source)):
    if (args.game_dir/'replays'/name).is_file(): demos.append('game:'+name)
 if args.signals and logs:
  # Prefer a historical archive explicitly numbered for this round
  # over report cross-links or an unnumbered log from the same day.
  log=min(logs,key=lambda name:(not direct.search(name),not name.startswith('console.'),len(name),name))
  log_path=(args.game_dir/log[5:]) if log.startswith('game:') else (args.repo/'temp_build'/log)
  evidence=log_path.read_text(encoding='utf-8-sig',errors='replace')
  for key,pattern in signals.items():
   if re.search(pattern,evidence): signal_rounds[key].append(n)
 scores['reports']+=1; scores['identified_demo']+=bool(demos); scores['identified_log']+=bool(logs)
 scores['no_confirmed_local_artifact']+=not(demos or logs)
 if args.detail: print(f'{n:03d}\t{f}\t{",".join(demos) or "-"}\t{",".join(logs) or "-"}')
print(scores)
print('Cancelled before play (no score):',sorted(abort))
print('Unresolved indices:',sorted(unmapped))

if args.signals:
 for key, ids in signal_rounds.items():
  print(f'{key}: {len(ids)} matching rounds {ids}')
