-- R404 recorded HP/3-second totals, isolated original-function contrast.
-- Geometry, the damage split and counterfactual movement acknowledgement
-- are synthetic. These checks do not reconstruct or promise either rescue.
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local passed,failed=0,{}
local function test(name,fn)
 local ok,err=pcall(fn)
 if ok then passed=passed+1 else failed[#failed+1]=name..': '..tostring(err) end
end
local function scene(t,hp,maxhp,damage,name,lane)
 local s=opening();local b,e=s.bot.v,s.env
 s.clock=t or 345.8
 e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT=2,4
 e.BOT_ACTION_TYPE_NONE,e.BOT_ACTION_TYPE_IDLE,e.BOT_ACTION_TYPE_ATTACK=0,1,4
 e.BOT_MODE_PUSH_TOWER_TOP,e.BOT_MODE_PUSH_TOWER_MID,e.BOT_MODE_PUSH_TOWER_BOT=19,20,22
 b.name,b.range,b.mode,b.action,b.activity=name or 'npc_dota_hero_warlock',600,1,2,1502
 b.hp,b.maxhp,b.recentDamage=hp or 431,maxhp or 820,true
 b.target,b.attackTarget=nil,nil
 function s.bot:GetAssignedLane()return lane or e.LANE_TOP end
 function s.bot:GetCurrentActiveAbility()return b.active end
 s.enemies={s.unit{hero=true,team=3,pid=8,name='npc_dota_hero_shadow_shaman',x=300,range=400,damage=74}}
 s.nearby={}
 local r=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
 r.damage,r.heroDamage,r.lethal,r.disengage,r.unsafe=damage or 400,damage or 400,false,false,false
 s.j.GetVisibleThreatBudget=function()return r end
 s.risk=r
 return s
end
local function start(s,urgent)
 local desire=urgent and 1.25 or 1.1
 assert(s.roam.GetDesire()==desire,'no candidate')
 assert(#s.actions==0 and not s.bot.publicLaneRetreat,'bid created an order')
 local origin=s.bot:GetLocation()
 s.bot.v.mode,s.bot.v.action=16,0
 s.roam.OnStart()
 s.clock=s.clock+.133333
 assert(s.roam.GetDesire()==desire,'received first Think lost the selected exit')
 s.roam.Think()
 local p=assert(s.movements()[1],'no native movement submission')
 local leg=assert(s.bot.publicLaneRetreat,'movement not owned')
 assert(leg.sideSafety and leg.lane==s.bot:GetAssignedLane())
 assert(leg.destination==p and s.env.GetUnitToLocationDistance(s.bot,p)<=600.001)
 local deadline=leg.deadline
 s.bot.v.action=2
 s.roam.Think();assert(#s.movements()==1 and leg.deadline==deadline)
 -- Explicit engine acknowledgement and simulated progress, not a claim
 -- that a Lua call proved native path execution in an actual match.
 s.clock=s.clock+.2
 s.bot.v.x,s.bot.v.y=origin.x+(p.x-origin.x)*.2,origin.y+(p.y-origin.y)*.2
 assert(s.env.GetUnitToLocationDistance(s.bot,p)<s.j.GetLocationToLocationDistance(origin,p))
 return leg
end
local function noMove(s)
 assert(s.roam.GetDesire()==0 and #s.actions==0 and not s.bot.publicLaneRetreat)
 s.roam.Think();assert(#s.movements()==0)
end
for _,q in ipairs({{345.8,431,820,400},{596.067,703,880,538}}) do
 test('R404 safety selection to received firstThink '..q[1],function()
  local s=scene(unpack(q));s.bot.v.hexed=q[1]>590
  local leg=start(s)
  for i=1,3 do
   s.clock=s.clock+1/30
   assert(s.roam.GetDesire()==1.1);s.roam.Think()
   assert(#s.movements()==1 and s.bot.publicLaneRetreat==leg)
  end
  s.clock=s.clock+.1;s.bot.v.x,s.bot.v.y=leg.destination.x,leg.destination.y
  s.bot.v.hp=s.bot.v.maxhp;s.risk.damage,s.risk.heroDamage=0,0
  s.risk.heroObservations,s.risk.heroThreatSources={},{ }
  assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat,'safe arrival not released')
 end)
end
for _,name in ipairs({'warlock','dragon_knight','sniper','skeleton_king','shadow_shaman'}) do
 for _,lane in ipairs({1,3}) do
  test('same ordinary safety actor '..name..' lane '..lane,function()
   local s=scene(nil,nil,nil,nil,'npc_dota_hero_'..name,lane)
   start(s)
   assert(s.bot.publicLaneThreat.risk.sideLaneRetreatRouting==(name=='skeleton_king' or name=='shadow_shaman'),
     'ordinary safety expanded proactive eligibility')
  end)
 end
end
for _,flag in ipairs({'casting','using','channel','stunned','nightmared','rooted','queued','active'}) do
 test('protected commitment '..flag,function()
  local s=scene();s.bot.v[flag]=flag=='queued' and 1 or (flag=='active' and {IsInAbilityPhase=function()return true end} or true)
  noMove(s)
 end)
end
for _,flag in ipairs({'hexed','disarmed'}) do
 test('movement remains legal while '..flag,function()local s=scene();s.bot.v[flag]=true;start(s)end)
end
test('started tail windup remains with native action',function()
 local s=scene();s.bot.v.activity=1503
 s.bot.v.attackTarget=s.unit{pid=-1,hp=25,x=160}
 noMove(s)
end)
test('ready in range last hit may finish in a survivable exchange',function()
 local s=scene();s.nearby={s.unit{pid=-1,team=3,hp=25,x=160}}
 noMove(s)
end)
test('ready in range deny may finish in a survivable exchange',function()
 local s=scene();s.friendly={s.unit{pid=-1,team=2,hp=25,x=160}}
 noMove(s)
end)
test('stale attackTarget outside windup is not an infinite movement lock',function()
 local s=scene();s.enemies[1].v.hp=500;s.bot.v.attackTarget=s.enemies[1];start(s)
end)
test('ordinary push tower safety has no wave prerequisite',function()
 local s=scene();s.bot.v.mode=19;start(s)
end)
test('unrelated rune arbitration is preserved',function()
 local s=scene();s.env.BOT_MODE_RUNE=25;s.bot.v.mode=25;noMove(s)
end)
test('cold TeamRoam does not borrow an ordinary lane intent',function()
 local s=scene();s.bot.v.mode=16;noMove(s)
end)
test('native mid lane keeps its existing independent boundary',function()
 local s=scene(nil,nil,nil,nil,nil,2);noMove(s)
end)
test('unpassable planner cannot fall back to an unchecked move',function()
 local s=scene();s.env.IsLocationPassable=function()return false end;noMove(s)
end)
test('restored reserve keeps normal lane ownership',function()
 local s=scene();s.bot.v.hp=820;noMove(s)
end)
test('no recent exchange cannot manufacture an ordinary admission',function()
 local s=scene();s.bot.v.recentDamage=false;noMove(s)
end)
test('emergency to nonlethal keeps one shared actor-independent leg',function()
 local s=scene();s.risk.disengage,s.risk.lethal=true,true
 local leg=start(s,true);local deadline=leg.deadline
 s.risk.disengage,s.risk.lethal=false,false
 assert(s.roam.GetDesire()==1.1);s.roam.Think()
 assert(#s.movements()==1 and leg==s.bot.publicLaneRetreat and leg.deadline==deadline)
end)
test('received choice still checks a newly started cast',function()
 local s=scene();assert(s.roam.GetDesire()==1.1)
 s.bot.v.mode,s.bot.v.action=16,0;s.roam.OnStart();s.clock=s.clock+.133333;s.bot.v.casting=true
 s.roam.Think();assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
end)
test('a receipt consumed by blocked firstThink cannot mint another one',function()
 local s=scene();assert(s.roam.GetDesire()==1.1)
 s.bot.v.mode,s.bot.v.action=16,0;s.roam.OnStart();s.clock=s.clock+.133333;s.bot.v.queued=1
 s.roam.Think();s.bot.v.queued=0;s.clock=s.clock+.033333
 assert(s.roam.GetDesire()==0);s.roam.Think();assert(#s.movements()==0)
end)
test('an actual fixed leg crosses 600 without renewal then releases',function()
 local s=scene(599.8);local leg=start(s);local deadline=leg.deadline
 assert(s.clock>600 and s.roam.GetDesire()==1.1)
 s.roam.Think();assert(#s.movements()==1 and leg.deadline==deadline)
 s.clock=deadline+.01
 assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
 assert(not s.j.RequiresLaneRetreatRoute(s.bot))
end)
test('clock rollback releases old ownership',function()
 local s=scene();local leg=start(s);s.clock=leg.started-1
 assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
end)
test('death releases old ownership',function()
 local s=scene();start(s);s.bot.v.dead=true;s.j.ShouldDisengageLane(s.bot)
 assert(not s.bot.publicLaneRetreat)
end)
test('recovery can release an unfinished route without another order',function()
 local s=scene();start(s);s.bot.v.hp=820
 assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat and #s.movements()==1)
end)
test('fresh side-lane observation uses no hidden source state',function()
 local s=opening();s.bot.v.name,s.bot.v.range='npc_dota_hero_warlock',600;s.nearby={}
 local u=s.enemies[1];u.v.hidden=true
 u.GetLocation=function()error('fog position')end;u.GetMana=function()error('fog mana')end
 u.GetAttackDamage=function()error('fog damage')end
 noMove(s)
end)
test('arrived but unsafe re-entry gets a different screened point only from Think',function()
 local s=scene();local leg=start(s);local deadline=leg.deadline
 s.bot.v.x,s.bot.v.y=leg.destination.x,leg.destination.y
 assert(s.roam.GetDesire()==1.1 and leg.completed and leg.deadline==deadline)
 local point=s.bot.publicLaneThreat.risk.laneExit.destination
 assert(s.j.GetLocationToLocationDistance(point,leg.destination)>96 and #s.movements()==1)
 s.roam.Think();assert(#s.movements()==2 and s.bot.publicLaneRetreat~=leg)
 local nextLeg=s.bot.publicLaneRetreat;s.bot.v.action=2;s.roam.Think()
 assert(#s.movements()==2 and nextLeg==s.bot.publicLaneRetreat)
end)
test('a ready creep releases a safe short attack despite unsafe long re-entry',function()
 local s=scene();start(s);s.bot.v.hp=750
 s.nearby={s.unit{pid=-1,team=3,hp=25,x=s.bot.v.x+80,y=s.bot.v.y}}
 local original=s.j.GetVisibleThreatBudget
 s.j.GetVisibleThreatBudget=function(_,horizon)
  local r=original();r.damage=horizon>3 and 700 or 400;return r
 end
 assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat and #s.movements()==1)
end)
test('route change preserves the lease and clears an obsolete cover anchor',function()
 local s=scene();local leg=start(s);local started,deadline=leg.started,leg.deadline
 local old=leg.destination;leg.anchorTower=s.unit{tower=true,building=true,dead=true}
 s.env.IsLocationPassable=function(p)return p~=old end
 assert(s.roam.GetDesire()==1.1)
 s.roam.Think()
 assert(#s.movements()==2 and leg==s.bot.publicLaneRetreat and leg.destination~=old)
 assert(leg.started==started and leg.deadline==deadline and leg.anchorTower==nil)
 s.roam.Think();assert(#s.movements()==2)
end)
test('temporary invulnerability does not erase an issued contact or renew the lease',function()
 local s=scene();local leg=start(s);local deadline=leg.deadline
 local contacts=leg.contacts;s.bot.v.invulnerable=true;s.risk.damage,s.risk.heroDamage=0,0
 assert(s.roam.GetDesire()==0 and s.bot.publicLaneRetreat==leg and leg.contacts==contacts)
 s.roam.Think();assert(#s.movements()==1 and leg.deadline==deadline)
 s.bot.v.invulnerable=false;s.clock=s.clock+.1;s.risk.damage,s.risk.heroDamage=400,400
 assert(s.roam.GetDesire()==1.1);s.roam.Think();assert(#s.movements()==1)
end)
test('temporary invulnerability cannot preserve an expired lease',function()
 local s=scene();local leg=start(s);s.bot.v.invulnerable=true;s.clock=leg.deadline+.01
 assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat and #s.movements()==1)
end)
test('active ability before native cast flags cannot bid for another safety mode',function()
 local s=scene();local leg=start(s);local deadline=leg.deadline
 s.bot.v.mode,s.bot.v.action,s.bot.v.active=1,0,{IsInAbilityPhase=function()return true end}
 assert(not s.bot:IsCastingAbility() and not s.bot:IsUsingAbility())
 assert(s.roam.GetDesire()==0,'pending ability admitted safety mode')
 s.roam.Think();assert(#s.movements()==1 and s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
 s.bot.v.active=nil;s.clock=s.clock+.033333;s.bot.v.action=2
 assert(s.roam.GetDesire()==1.1);s.bot.v.mode=16;s.roam.Think()
 assert(#s.movements()==1 and s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
end)
test('a known released ability handle cannot veto a new ordinary safety exit',function()
 local s=scene();s.bot.v.active={IsInAbilityPhase=function()return false end};start(s)
end)
test('a known released ability handle cannot stall an issued safety leg',function()
 local s=scene();local leg=start(s);local deadline=leg.deadline
 s.bot.v.mode,s.bot.v.action=1,0;s.bot.v.active={IsInAbilityPhase=function()return false end}
 assert(s.roam.GetDesire()==1.1,'released handle held the safety mode')
 s.bot.v.mode=16;s.roam.Think()
 assert(#s.movements()==2 and s.movements()[2]==leg.destination and leg.deadline==deadline)
end)
test('a true own ability phase is protected before aggregate cast flags',function()
 local s=scene();s.bot.v.active={IsInAbilityPhase=function()return true end};noMove(s)
end)
for _,flag in ipairs({'casting','using','channel'}) do
 test('native '..flag..' owns the action despite a false phase result',function()
  local s=scene();s.bot.v[flag]=true;s.bot.v.active={IsInAbilityPhase=function()return false end};noMove(s)
 end)
end
test('a missing phase observation cannot invent a permanent movement lock',function()
 local s=scene();s.bot.v.active={};start(s)
end)
test('a phase query error cannot invent a permanent movement lock',function()
 local s=scene();s.bot.v.active={IsInAbilityPhase=function()error('unavailable own phase')end};start(s)
end)
-- R416 585.033: a landed tower shot no longer appears in the forecast.
-- No future wards or unseen spell information are supplied to this fixture.
local function hexScene(lane)
 local s=scene(585.033,611,1040,285,'npc_dota_hero_dragon_knight',lane)
 local b=s.bot.v
 b.towerAge,b.hexed,b.recentDamage,b.range=.366,true,false,150
 s.risk.towerDamage,s.risk.projectileDamage=0,0
 return s,b
end
for _,lane in ipairs({1,3}) do
 test('hex after tower impact uses one received move '..lane,function()
  local s=hexScene(lane)
  s.nearby={s.unit{pid=-1,team=3,hp=25,x=90}}
  local leg=start(s)
  assert(leg.hexTower and not leg.requiresClearance)
  assert(s.roam.GetDesire()==1.1)
  s.roam.Think();assert(#s.movements()==1)
  s.bot.v.hexed=false;s.nearby={};s.clock=s.clock+.1
  assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
 end)
end
test('an attack mode cannot keep a hexed actor in a tower trade',function()
 local s,b=hexScene();b.mode=2;start(s)
end)
for _,flag in ipairs({'stunned','channel','rooted','casting','using','queued'}) do
 test('hex respects '..flag,function()
  local s,b=hexScene();b[flag]=flag=='queued' and 1 or true;noMove(s)
 end)
end
test('native retreat keeps its safe movement',function()local s,b=hexScene();b.mode=4;noMove(s)end)
test('expired tower hit does not displace a healthy hero',function()local s,b=hexScene();b.towerAge=2.01;noMove(s)end)
test('disarm alone does not admit hex escape',function()local s,b=hexScene();b.hexed=false;b.disarmed=true;noMove(s)end)
test('no hostile hero budget does not admit hex escape',function()local s=hexScene();s.risk.heroDamage=0;noMove(s)end)
test('mid lane keeps native authority',function()local s=hexScene(2);noMove(s)end)
test('hex ending before first Think drops admission',function()
 local s,b=hexScene();assert(s.roam.GetDesire()==1.1)
 b.mode,b.action=16,0;s.roam.OnStart();s.clock=s.clock+.1;b.hexed=false
 s.roam.Think();assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
end)
test('visible clearance ends protection before arrival',function()
 local s=hexScene();start(s)
 s.risk.heroDamage,s.risk.damage=0,0
 s.risk.heroObservations,s.risk.heroThreatSources={},{}
 s.clock=s.clock+.1
 assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
end)
test('arrival does not extend a safe hex leg',function()
 local s,b=hexScene();local leg=start(s)
 b.x,b.y=leg.destination.x,leg.destination.y;s.clock=s.clock+.1
 assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
 assert(#s.movements()==1)
end)
test('recent tower evidence expires during the walk',function()
 local s,b=hexScene();start(s);b.towerAge=2.01;s.clock=s.clock+.1
 assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
end)
for _,err in ipairs(failed)do print(err)end
print(string.format('Shared side lane safety: %d passed, %d failed',passed,#failed))
assert(#failed==0,table.concat(failed,' / '))
