from pathlib import Path
import sys,csv,math,json
if len(sys.argv)!=3:raise SystemExit('usage: python xingyi-r373-375-route-screen.py <temp_build-input-directory> <output-directory>')
root=Path(sys.argv[1]).resolve();out=Path(sys.argv[2]).resolve();out.mkdir(exist_ok=True,parents=True)
sys.path.insert(0,str(root/'bot-study375'));from dklane.study import Study
rows=list(csv.DictReader((root/'fire385/xingyi-r373-375-linear-fire-audit.csv').open()))
def minimum(r,v,radius,growth,duration):
 a=v[0]*v[0]+v[1]*v[1]-growth*growth
 b=2*(r[0]*v[0]+r[1]*v[1]-radius*growth)
 c=r[0]*r[0]+r[1]*r[1]-radius*radius
 times=[0,duration]
 if a>0:times.append(max(0,min(duration,-b/(2*a))))
 return min(a*t*t+b*t+c for t in times)
def margin(body,proj,pv,r0,growth,life,speed,angle,delay):
 hold=min(delay,life)
 r=(body[0]-proj[0],body[1]-proj[1]);rv=(-pv[0],-pv[1])
 first=minimum(r,rv,r0,growth,hold)
 if first<=0 or hold>=life:return first
 r=(r[0]+rv[0]*hold,r[1]+rv[1]*hold)
 v=(math.cos(angle)*speed-pv[0],math.sin(angle)*speed-pv[1])
 return min(first,minimum(r,v,r0+growth*hold,growth,life-hold))

audit=[]
for n in [373,374,375]:
 g=Study(n);p=root/'fire385'
 units=list(csv.DictReader((p/f'u-{n}.csv').open()))
 for row in [x for x in rows if int(x['round'])==n and x['finiteLifeAtPost']=='0']:
  at=max(float(row['post']),float(row['birth']));tick=g.horn+round(at*30)
  name='npc_dota_hero_'+{'WK':'skeleton_king','SS':'shadow_shaman'}[row['actor']]
  unit=max((x for x in units if x['name']==name and x['team']=='2'and int(x['tick'])<=tick),key=lambda x:int(x['tick']))
  assert tick-int(unit['tick'])<=2
  body=(float(unit['x']),float(unit['y']))
  pv=(float(row['wireVelocityX']),float(row['wireVelocityY']));v=math.hypot(*pv)
  age=max(0,at-float(row['post']))
  proj=(float(row['projectileX'])+pv[0]*age,float(row['projectileY'])+pv[1]*age)
  castage=max(0,at-float(row['birth']));life=max(0,750/v-castage)
  radius=150+100*min(1,castage*v/750)+24;growth=100*v/750
  safe={}
  for speed in [285,310,330,400,550]:
   possible=[(margin(body,proj,pv,radius,growth,life,speed,math.radians(a),.1),a)for a in range(360)]
   safe[speed]=[x for x in possible if x[0]>0]
  z=dict(round=n,match=row['match'],actor=row['actor'],post=row['post'],firstPacket=row['birth'],
   analysisAt=round(at,6),ownFrame=round((int(unit['tick'])-g.horn)/30,6),lagTicks=tick-int(unit['tick']),
   logLine=row['postLine'],impact=row['impact'],actualDamage=row['actualDamage'],hp=unit['hp'],maxHp=unit['maxHp'],
   bodyX=body[0],bodyY=body[1],packetX=proj[0],packetY=proj[1],velocityX=pv[0],velocityY=pv[1],
   remainingFlight=round(life,6),radius=round(radius,6),radiusGrowth=round(growth,6),
   stationaryMargin=round(minimum((body[0]-proj[0],body[1]-proj[1]),(-pv[0],-pv[1]),radius,growth,life),6),
   safeDirections285=len(safe[285]),safeDirections310=len(safe[310]),safeDirections330=len(safe[330]),
   safeDirections400=len(safe[400]),safeDirections550=len(safe[550]),
   best330=max(safe[330])[1]if safe[330]else '')
  audit.append(z)
assert len(audit)==12
assert sum(x['safeDirections330']>0 for x in audit)==4
with(out/'xingyi-r373-375-route-screen.csv').open('w',encoding='utf8',newline='')as f:
 w=csv.DictWriter(f,fieldnames=list(audit[0]));w.writeheader();w.writerows(audit)
for r in audit:print({k:r[k]for k in ['round','actor','analysisAt','impact','stationaryMargin','safeDirections285','safeDirections330','safeDirections550','best330']})
r=next(x for x in audit if x['round']==375 and abs(float(x['post'])-327.233)<.001 and x['actor']=='SS')
g=Study(375);ft,ps=g.frame(float(r['post']))
target=ps[(3,'WL')];b=(r['bodyX'],r['bodyY']);d=(target.x-b[0],target.y-b[1]);length=math.hypot(*d)
print('public target',ft, target.x,target.y,'from',b,'distance',round(length,3))
for speed in [285,330]:
 vel=(speed*d[0]/length,speed*d[1]/length)
 rel=(b[0]-r['packetX'],b[1]-r['packetY'])
 m=minimum(rel,(vel[0]-r['velocityX'],vel[1]-r['velocityY']),r['radius'],r['radiusGrowth'],r['remainingFlight'])
 print('approach',speed,round(m,3),'stationary',r['stationaryMargin'])
assert r['stationaryMargin']>0

sensitivity=[]
expected={(375,'SS','268.933'),(375,'SS','327.233'),(375,'SS','418.4'),(375,'SS','446.6')}
for hull in [16,24,32,48]:
 for delay in [.1,.2]:
  possible=[]
  for r in audit:
   b=(r['bodyX'],r['bodyY']);p=(r['packetX'],r['packetY']);v=(r['velocityX'],r['velocityY'])
   safe=max(margin(b,p,v,r['radius']-24+hull,r['radiusGrowth'],r['remainingFlight'],330,math.radians(a),delay)for a in range(360))>0
   sensitivity.append(dict(round=r['round'],actor=r['actor'],post=r['post'],hull=hull,delay=delay,hasIdealDirection=int(safe)))
   if safe:possible.append((r['round'],r['actor'],r['post']))
  assert set(possible)==expected,(hull,delay,possible)
with(out/'xingyi-r373-375-route-sensitivity.csv').open('w',encoding='utf8',newline='')as f:
 w=csv.DictWriter(f,fieldnames=list(sensitivity[0]));w.writeheader();w.writerows(sensitivity)
print('sensitivity profiles',len(sensitivity),'combinations',8)
