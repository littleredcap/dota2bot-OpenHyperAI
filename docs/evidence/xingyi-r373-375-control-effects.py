
import csv,json,math,sys
from pathlib import Path
if len(sys.argv)!=3:raise SystemExit('usage: python control-effects.py <temp_build-input-directory> <output-directory>')
root=Path(sys.argv[1]).resolve();out=Path(sys.argv[2]).resolve();out.mkdir(exist_ok=True,parents=True)
sys.path.insert(0,str(root/'bot-study375'));from dklane.study import Study
rows=[]
for n in [373,374,375]:
 g=Study(n)
 for e in g.ev:
  if e.typ!='MODIFIER_ADD' or e.src!='SS' or e.side not in [2,3] or e.key not in ['modifier_shadow_shaman_voodoo','modifier_shadow_shaman_shackles']:continue
  ends=[x.t for x in g.ev if x.typ=='MODIFIER_REMOVE'and x.key==e.key and x.dst==e.dst and x.victim==e.victim and e.t<x.t<=e.t+8]
  end=min(ends)if ends else None
  ft,p=g.frame(e.t);b=p[(e.side,'SS')];target=p.get((e.victim,e.dst));partner=p.get((e.side,'WK'))
  until=min(e.t+3,end)if end is not None else e.t+3
  dmg=[x for x in g.ev if x.typ=='DAMAGE'and e.t<=x.t<=e.t+3]
  inside=[x for x in dmg if x.t<=until]
  stop=[x for x in g.ev if end is not None and abs(x.t-end)<.068 and x.typ=='MODIFIER_ADD'and x.dst=='SS'and x.victim==e.side and x.side!=e.side and x.key in ['modifier_stunned','modifier_shadow_shaman_voodoo','modifier_shadow_shaman_shackles']]
  rows.append(dict(round=n,team=e.side,control=e.key.removeprefix('modifier_shadow_shaman_'),target=e.dst,
   start=e.t,end=end if end is not None else '',duration=round(end-e.t,3)if end is not None else '',
   ownFrame=ft,ownHP=b.hp,targetHP=target.hp if target else '',targetDistance=round(b.dist(target),3)if target else '',
   partnerDistance=round(partner.dist(target),3)if partner and target else '',
   partnerNormalAttackDuringControl=sum(x.v for x in inside if x.side==e.side and x.src=='WK'and x.victim==e.victim and x.dst==e.dst and x.key=='dota_unknown'),
   partnerAllDamageWithin3s=sum(x.v for x in dmg if x.side==e.side and x.src=='WK'and x.victim==e.victim and x.dst==e.dst),
   ownDamageDuringControl=sum(x.v for x in inside if x.side==e.side and x.src=='SS'and x.victim==e.victim and x.dst==e.dst),
   receivedWithin3s=sum(x.v for x in dmg if x.victim==e.side and x.dst=='SS'),
   ownHealDuringControl=sum(x.v for x in g.ev if x.typ=='HEAL'and x.dst=='SS'and x.victim==e.side and e.t<=x.t<=until),
   targetHealDuringControl=sum(x.v for x in g.ev if x.typ=='HEAL'and x.dst==e.dst and x.victim==e.victim and e.t<=x.t<=until),
   externalControlAtEnd=';'.join(sorted(set(x.key for x in stop)))))
with(out/'xingyi-r373-375-control-effects.csv').open('w',encoding='utf8',newline='')as f:
 w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)
for team in [2,3]:
 a=[r for r in rows if r['team']==team]
 for kind in ['voodoo','shackles']:
  b=[r for r in a if r['control']==kind]
  print('team',team,kind,'count',len(b),'partnerAAwindows',sum(r['partnerNormalAttackDuringControl']>0 for r in b),
   'externalControlsAtEnd',sum(bool(r['externalControlAtEnd'])for r in b),
   'received3s',sum(r['receivedWithin3s']for r in b))
print('rows',len(rows))
