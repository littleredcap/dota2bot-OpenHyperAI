"""Screen replay stop/movement candidates; proximity never proves a safe action.

Only live resources and heroes count toward proximity. Whole actions remain
primary even if the extended event stream is filtered or incomplete.
"""
from bisect import bisect_left, bisect_right
from collections import Counter, defaultdict, deque
from itertools import combinations, groupby
from math import dist
from pathlib import Path
import json
import argparse

NAMES = {'DragonKnight':'龙骑', 'SkeletonKing':'骷髅王', 'ShadowShaman':'小 Y', 'Warlock':'术士', 'Sniper':'火枪', 'Juggernaut':'剑圣'}
HERO_IDS = dict(zip(('dragon_knight','skeleton_king','shadow_shaman','warlock','sniper','juggernaut'), NAMES))
R_TOWERS = {
    (-6336,1856):('上一塔','tower1_top'), (-6501,-872):('上二塔','tower2_top'),(-6592,-3408):('上高地塔','tower3_top'),
    (-1234,-1232):('中一塔','tower1_mid'), (-3008,-2744):('中二塔','tower2_mid'),(-4640,-4144):('中高地塔','tower3_mid'),
    (4860,-6379):('下一塔','tower1_bot'), (-360,-6256):('下二塔','tower2_bot'),(-3952,-6112):('下高地塔','tower3_bot'),
    (-5712,-4864):('门牙塔','tower4'),(-5392,-5192):('门牙塔','tower4'),
}
D_TOWERS = {
    (-5275,6036):('上一塔','tower1_top'),(-128,6016):('上二塔','tower2_top'),(3552,5776):('上高地塔','tower3_top'),
    (832,848):('中一塔','tower1_mid'),(2704,2272):('中二塔','tower2_mid'),(4272,3759):('中高地塔','tower3_mid'),
    (6269,-2240):('下一塔','tower1_bot'),(6400,384):('下二塔','tower2_bot'),(6336,3032):('下高地塔','tower3_bot'),
    (5280,4432):('门牙塔','tower4'),(4944,4776):('门牙塔','tower4'),
}
FOUNTAIN=(-6619,-6336)
DIRE_FOUNTAIN=(6928,6372)

def rows(path):
    with path.open(encoding='utf8') as stream:
        for ln in stream:
            yield ln.rstrip('\n').split('\t')

def stamp(t):
    return f'{int(t)//60}:{t%60:05.2f}'

def action_rows(cache):
    """The full action stream owns presence; detail rows only enrich it.

    Missing/filtered extended events cannot erase a cast from actions.tsv.
    Match duplicate event keys in original order and preserve unknown detail.
    """
    details=defaultdict(deque)
    for r in rows(cache/'events.tsv'):
        details[(r[1],r[2],*r[3:9])].append(r)
    for action in rows(cache/'actions.tsv'):
        key=(action[1],action[0],*action[2:8])
        known=bool(details[key])
        r=list(details[key].popleft()) if known else ['']*27
        r[1:9]=[action[1],action[0],*action[2:8]]
        if not known:
            r[24:27]=['nan']*3
        yield r,known


def audit(cache,output,team=2,end_tick=None):
    if team not in (2,3):
        raise ValueError("Unknown side")
    other=5-team
    home=FOUNTAIN if team==2 else DIRE_FOUNTAIN
    tower_prefix='npc_dota_goodguys_' if team==2 else 'npc_dota_badguys_'

    markers = {int(a[7]):int(float(a[9])) for a in rows(cache/'actions.tsv') if a[1]=='GAME_STATE'}
    meta = json.loads((cache/'parser-complete.json').read_text())
    if meta.get('complete') is not True:
        raise ValueError('Incomplete replay export; no idle result may be scored')
    horn, finish = markers[5], meta['lastTick']
    assert horn == meta['hornTick']
    if end_tick is not None:
        if not horn <= end_tick <= finish:
            raise ValueError("Review endpoint outside replay")
        finish=end_tick
    start = meta['hornTimestamp']
    handles = {v.split('=')[-1] for r in rows(cache/'state.tsv') if r[1]=='CDOTA_PlayerResource'
               for v in r if '.m_hSelectedHero=' in v}
    samples, towers = defaultdict(dict), defaultdict(list)
    positions = defaultdict(dict)
    unsupported=set()
    for tick, group in groupby(rows(cache/'units.tsv'), key=lambda r:int(r[0])):
        if not horn <= tick <= finish:
            continue
        units = []
        for r in group:
            side, kind, handle = int(r[1]), r[2], r[3]
            point = int(r[4]), int(r[5])
            hp = int(r[6])
            if handle in handles and kind not in NAMES:
                unsupported.add(kind)
            if kind in NAMES and handle in handles:
                state = (point, hp, int(r[7]), float(r[9]), float(r[10]), round(float(r[13])))
                positions[tick][side, kind] = state
                if side==team and hp>0:
                    samples[kind][tick]=state
            elif kind=='tower':
                catalogue=R_TOWERS if side==2 else D_TOWERS
                label,key = catalogue.get(point, ('塔','?'))
                towers[tick].append((side, label, key, point, hp))
            elif hp>0 and (kind=='camp' and side!=team or side==other and kind=='wave'):
                units.append((kind,point))
        for hero, timeline in samples.items():
            if tick not in timeline:
                continue
            xy=timeline[tick][0]
            near={}
            for tag,p in units:
                distance=dist(xy,p)
                if distance<near.get(tag,10000):
                    near[tag] = distance
            timeline[tick]+= (near,)
    if unsupported:
        raise ValueError('Unsupported canonical heroes; extend the roster map before scoring: '+','.join(sorted(unsupported)))
    ticks=sorted(positions)
    events, statuses, status_start = [], defaultdict(list), {}
    control = ('modifier_stunned','modifier_shadow_shaman_shackles','modifier_shadow_shaman_voodoo',
               'modifier_bashed', 'modifier_eul_cyclone', 'modifier_rooted', 'modifier_sheepstick_debuff',
               'modifier_teleporting','modifier_skeleton_king_reincarnation','modifier_knockback')
    unknown_details=set()
    missing_detail_rows=0
    for r,known in action_rows(cache):
        if end_tick is not None and known and int(r[0])>finish: continue
        t=float(r[2])-start
        if end_tick is not None and not known and t>(finish-horn)/30: continue
        if not 0<=t<=(finish-horn)/30+0.5 or r[13]=='true' or r[14]=='true': continue
        s,d = int(r[3]), int(r[4])
        key = r[7]
        h, target = (HERO_IDS.get(v.removeprefix('npc_dota_hero_'),v) for v in r[5:7])
        events.append((t,r[1],s,d,h,target,key,int(r[8])))
        if not known:
            missing_detail_rows+=1
            unknown_details.add((t,r[1],h,key))
        if d==team and target in NAMES and key in control:
            if r[1]=='MODIFIER_ADD':
                status_start[target,key]=(t, float(r[-3]))
            elif r[1]=='MODIFIER_REMOVE':
                began=status_start.pop((target,key),None)
                if began:
                    statuses[target].append((began[0],t,key))
    for (h,key),(t,duration) in status_start.items():
        if 0<duration<30:
            statuses[h].append((t,t+duration,key))
    events.sort(key=lambda entry:entry[0])
    ev_times=[e[0] for e in events]
    def event_range(a,b):
        return events[bisect_left(ev_times,a):bisect_right(ev_times,b)]
    def event_side(e):
        if e[2] in (2,3): return e[2]
        # A large number of item and ability log entries omit the actor team.
        # A matching, team-attributed effect from exactly one side resolves it.
        sides = {s for _,kind,s,d,h,target,spell,_ in event_range(e[0]-0.2,e[0]+1.35)
                 if s in (2,3) and h==e[4] and kind in ('DAMAGE','MODIFIER_ADD','HEAL')
                 and (spell==e[6] or spell.startswith('modifier_'+e[6]))
                 and (e[5] in ('dota_unknown', target) or e[5].startswith('npc_dota_creep_'))}
        if len(sides)==1: return next(iter(sides))
        if e[6]=='item_tpscroll' or e[6]=='item_tango' or e[6]=='item_flask':
            mod={'item_tpscroll':'modifier_teleporting','item_tango':'modifier_tango_heal','item_flask':'modifier_flask_healing'}[e[6]]
            sides = {s for _,kind,s,d,h,target,spell,_ in event_range(e[0]-0.05,e[0]+0.18)
                     if s in (2,3) and h==e[4] and kind=='MODIFIER_ADD' and spell==mod}
            if len(sides)==1: return next(iter(sides))
        return None
    def seconds(tick):
        return (tick-horn)/30
    def metadata(hero, segment, drift=False):
        a,b=seconds(segment[0][0]),seconds(segment[-1][0])
        x,hp,maxhp,shot,reach,mp,near=segment[0][1]
        dy,ehp,emax,*_=segment[-1][1]
        first=segment[0][0]
        bases=sorted(towers[first],key=lambda u:dist(x,u[3]))
        friendly=next((u for u in bases if u[0]==team),None)
        nearest=bases[0] if bases else None
        andist=lambda u:round(dist(x,u[3]))
        zone='地图野区／河道'
        if dist(x, home) <= 850:
            zone='泉区'
        elif nearest and andist(nearest)<=1900:
            side,label,key,p,h=nearest
            anchor=FOUNTAIN if side==2 else DIRE_FOUNTAIN
            signed=sum((x[i]-p[i])*(anchor[i]-p[i]) for i in (0,1))/max(1,dist(anchor,p))
            zone=('己' if side==team else '敌')+label+('后' if signed>220 else '前' if signed < -220 else '旁')+str(andist(nearest))
        elif min((s[1][-1].get('camp',9999) for s in segment),default=9999) <= 900:
            zone='野区（近营地）'
        close={u[2]:u[1] for u in bases if u[0]==team and andist(u)<=2200}
        spells, uncertain, outputs, damage, building, enemies=set(),set(),Counter(),Counter(),Counter(),set()
        active_sec=0
        keys=set()
        for ta,tb,key in statuses[hero]:
            cover=max(0,min(b,tb)-max(a,ta))
            if cover>=0.4:
                active_sec+=cover
                keys.add(key.replace('modifier_',''))
        for event in event_range(a-0.15,b+0.15):
            t,kind,s,d,h,v,key,n = event
            if h==hero and kind in ('ABILITY','ITEM'):
                side=event_side(event)
                if (t,kind,h,key) in unknown_details: uncertain.add(key)
                elif side==team and hp>0: spells.add(key)
                elif side is None: uncertain.add(key)
            if s==team and h==hero and kind in ('DAMAGE','HEAL') and n>0:
                outputs['治疗' if kind=='HEAL' else '伤害']+=n
            if d==team and v==hero and kind=='DAMAGE' and n>0:
                damage[h]+=n
            if d==team and kind=='DAMAGE' and v.startswith(tower_prefix+'tower') and n>0:
                k=v.removeprefix(tower_prefix)
                for near in close:
                    if near in k: building[close[near]]+=n
        wave_gap=min((r[-1].get('wave',10000) for _,r in segment),default=10000)
        camp_gap=min((r[-1].get('camp',10000) for _,r in segment),default=10000)
        foe_gap=min((dist(r[0],e[0]) for tick,r in segment for (side,_),e in positions[tick].items() if side==other and e[1]>0),default=10000)
        usable=sum(1 for _,r in segment if r[-1].get('wave',10000)<=r[4] or r[-1].get('camp',10000)<=r[4])
        max_gap=max(dist(x,row[0]) for _,row in segment)
        travel=sum(dist(p[1][0],q[1][0]) for p,q in zip(segment,segment[1:]))
        if zone=='泉区': category='泉区（治疗／复活待命）'
        elif active_sec >= (b-a)*0.45: category='控制／读条覆盖'
        elif spells: category='停位但确认用技能／道具'
        elif building: category='塔受压，需复核守位'
        elif usable and max_gap<=180: category='射程内资源，未普攻'
        elif foe_gap<=1050: category='近敌，未普攻'
        elif uncertain: category='疑似施法，归属不明'
        else: category='原地等待／无近目标'
        return dict(hero=NAMES[hero], a=a,b=b,loc=x, zone=zone,hp=f'{hp}/{maxhp}→{ehp}/{emax}', maxGap=round(max_gap), travel=round(travel),
                    building=dict(building), wave=round(wave_gap), camp=round(camp_gap),foe=round(foe_gap), usable=usable,
                    spells=sorted(spells), uncertain=sorted(uncertain), states=sorted(keys), activeSec=round(active_sec,1),
                    outputs=dict(outputs), damage=sum(damage.values()), category=category, moving=drift)
    def segments(timeline, radius, minimum):
        current=[]
        for tick,state in sorted(timeline.items()):
            if current and (tick-current[-1][0]>31 or state[3]!=current[0][1][3] or dist(state[0],current[0][1][0])>radius):
                if current[-1][0]-current[0][0]>=minimum*30:
                    yield current
                current=[]
            current.append((tick,state))
        if current and current[-1][0]-current[0][0]>=minimum*30:
            yield current
    strict=[metadata(h,part) for h,records in samples.items() for part in segments(records,3,10)]
    strict.sort(key=lambda x:(x['a'],x['hero']))
    short=[entry for h,records in samples.items() for part in segments(records,3,5)
           if part[-1][0]-part[0][0]<300 for entry in [metadata(h,part)] if entry['building']]
    short.sort(key=lambda x:x['a'])
    drift=[entry for h,records in samples.items() for part in segments(records,180,10)
           for entry in [metadata(h,part,True)]
           if entry['maxGap']>3 and entry['zone']!='泉区' and not any(
               q['hero']==entry['hero'] and min(q['b'],entry['b'])-max(q['a'],entry['a'])>=10 for q in strict)]
    drift.sort(key=lambda x:(x['a'],x['hero']))
    simultaneous=[]
    for pair in combinations((x for x in strict if x['zone']!='泉区'),2):
        u,v=pair
        if u['hero']==v['hero'] or dist(u['loc'],v['loc'])>1600: continue
        a,b=max(u['a'],v['a']),min(u['b'],v['b'])
        if b-a>=10: simultaneous.append((a,b,u['hero'],v['hero'],round(dist(u['loc'],v['loc']))))
    out=output
    result=dict(strict=strict,short=short,drift=drift,simultaneous=simultaneous,
        provenance=dict(resourceFilter='positive-health resources only',foeFilter='positive-health heroes only',
            actions='full actions.tsv; events.tsv supplies details only',missingDetailRows=missing_detail_rows))
    out.write_text(json.dumps(result,ensure_ascii=False,indent=1),encoding='utf8')
    print(cache.name,stamp((finish-horn)/30),'strict',len(strict),Counter(x['category'] for x in strict),
          'short',len(short),'drift',len(drift),'simultaneous',len(simultaneous))
    for r in strict:
        if r['zone']!='泉区':
            print(stamp(r['a']),stamp(r['b']),r['hero'],r['zone'],r['hp'],r['loc'],r['wave'],r['camp'],r['foe'],r['building'],
                  r['usable'],r['spells'],r['states'],r['outputs'],r['damage'],r['category'])

    return result


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory',type=Path,help='complete ReplayRestore export directory')
    parser.add_argument('--output',type=Path,help='new evidence file; defaults to whole-match-idle-live.json')
    parser.add_argument('--team',type=int,choices=(2,3),default=2)
    parser.add_argument('--end-tick',type=int,help='inclusive last replay tick for this review')
    args=parser.parse_args()
    output=args.output or args.directory/'whole-match-idle-live.json'
    if output.exists():
        raise FileExistsError(f'Preserve previous evidence: {output}')
    audit(args.directory,output,args.team,args.end_tick)


if __name__=='__main__':
    main()
