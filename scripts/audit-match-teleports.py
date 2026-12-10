"""Audit every observed TP channel to the actual replay end, including censored starts."""
from pathlib import Path
from bisect import bisect_left,bisect_right
from collections import defaultdict
import argparse,csv,json,math

def read(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))

def audit(folder,preflight):
    replay=read(preflight/'replay-review.json');roster=read(preflight/'entry-ready.json')['roster']
    meta=read(folder/'parser-complete.json');end=(meta['lastTick']-meta['hornTick'])/30
    identity={('2'if int(s)<5 else'3',name):s for s,name in roster.items()}
    handles={str(h):s for s,h in replay['roster_handles'].items()};positions=defaultdict(list)
    with (folder/'units.tsv').open(encoding='utf-8-sig',newline='')as stream:
        for row in csv.reader(stream,delimiter='\t'):
            if row[3]in handles:
                positions[handles[row[3]]].append(dict(t=(int(row[0])-replay['horn'])/30,
                    x=int(row[4]),y=int(row[5]),hp=int(row[6])))
    times={s:[v['t']for v in series]for s,series in positions.items()}
    pending={};channels=[];unmatched=[];duplicates=[]
    def finish(key,a,b,censored):
        slot=identity[key];series=positions[slot];ts=times.get(slot,[])
        beforeIndex=bisect_right(ts,a)-1
        afterIndex=bisect_left(ts,b+.5)
        before=series[beforeIndex] if beforeIndex>=0 else None
        after=series[min(len(series)-1,afterIndex)] if series else None
        rawDistance=(round(math.dist((before['x'],before['y']),(after['x'],after['y'])),1)
            if before is not None and after is not None else None)
        reason=('missing-before' if before is None else 'missing-after' if after is None or after['t']<b
            else 'dead-before' if before['hp']<=0 else 'dead-after' if after['hp']<=0
            else 'censored-channel' if censored else 'alive-snapshot-pair')
        # R314's first WK TP started just after respawn, between snapshots.
        # Its last pre-start snapshot was the corpse at the previous death.
        # Keep those raw anchors, but never call corpse-to-landing distance TP movement.
        channels.append(dict(slot=slot,side=key[0],hero=key[1],a=round(a,3),b=round(b,3),
            duration=round(b-a,3),before=before,after=after,
            snapshotDisplacement=rawDistance,
            observedDisplacement=rawDistance if reason=='alive-snapshot-pair' else None,
            positionEvidence=reason,
            beforeAgeSeconds=round(a-before['t'],3) if before is not None else None,
            afterDelaySeconds=round(after['t']-b,3) if after is not None else None,
            censored=censored,channelEnded=not censored))
    with (folder/'actions.tsv').open(encoding='utf-8-sig',newline='')as stream:
        for row in csv.reader(stream,delimiter='\t'):
            if row[1]not in ('MODIFIER_ADD','MODIFIER_REMOVE')or row[6]!='modifier_teleporting':continue
            key=(row[3],row[5]);t=float(row[0])-replay['horn_time']
            if key not in identity or t<0:continue
            if row[1]=='MODIFIER_ADD':
                if key in pending:duplicates.append(dict(slot=identity[key],t=t,originalStart=pending[key]))
                else:pending[key]=t
            elif key in pending:finish(key,pending.pop(key),t,False)
            else:unmatched.append(dict(slot=identity[key],t=t))
    for key,a in pending.items():finish(key,a,end,True)
    channels.sort(key=lambda v:(v['a'],int(v['slot'])))
    return channels,dict(actualEndSeconds=end,unmatchedEnds=unmatched,duplicateStarts=duplicates,
        boundary='Full actions.tsv and actual replay endpoint. Channel end is not automatically a successful TP. '
        'Missing REMOVE at EOF is censored, not canceled/failed. Positions are sampled evidence; no synthetic arrival. '
        'Dead/missing anchors or censored channels do not qualify as observed TP displacement; raw snapshot distance is retained separately.')

def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('analysis',type=Path)
    parser.add_argument('preflight',type=Path);args=parser.parse_args()
    channels,boundary=audit(args.analysis,args.preflight)
    for name,value in [('tp-review.json',channels),('tp-review-boundary.json',boundary)]:
        (args.preflight/name).write_text(json.dumps(value,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    print(json.dumps(dict(channels=len(channels),censored=sum(v['censored']for v in channels),
        unmatched=len(boundary['unmatchedEnds']),actualEndSeconds=boundary['actualEndSeconds'])))

if __name__=='__main__':main()
