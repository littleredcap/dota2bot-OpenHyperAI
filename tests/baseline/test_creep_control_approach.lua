-- R394 490.133 geometry/health are replay observations. Attack cadence,
-- mitigation and the lack of recent damage are controlled inputs. Do not
-- treat this offline scene as an exact trace of the engine callback.
local shared=dofile('tests/baseline/side_safety_assertions.lua')
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local data=dofile('tests/baseline/patch742_fixture.lua')('dragon_knight')
local function forbidden()error('private or hidden read')end
local function scene()
 local s=opening()
 s.clock,s.game=490.133,639.2
 local e,b=s.env,s.bot.v
 e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT=2,4
 e.BOT_ACTION_TYPE_IDLE,e.BOT_ACTION_TYPE_ATTACK,e.BOT_ACTION_TYPE_NONE=1,4,0
 e.DAMAGE_TYPE_MAGICAL=2
 e.GetHeroLevel=function(pid)return pid==6 and 6 or (pid==2 and 4 or 5) end
 b.name,b.pid,b.level='npc_dota_hero_skeleton_king',2,4
 b.x,b.y,b.hp,b.maxhp,b.regen,b.range,b.damage=5331,-5966,297,1010,13,150,67
 b.point,b.interval,b.speed,b.move,b.last=.46,1.68,1,310,636
 b.mode,b.action,b.activity,b.recentDamage=16,4,1502,false
 function s.bot:GetCurrentActiveAbility()return b.active end
 function s.bot:IsMagicImmune()return b.magicImmune==true end
 function s.bot:GetActualIncomingDamage(d,k)return k==e.DAMAGE_TYPE_MAGICAL and d*.75 or d*.7 end
 function s.bot:WasRecentlyDamagedByTower()return false end
 s.j.GetTeamFountain=function()return {x=-7175,y=-6670}end
 s.j.GetLocationTowardDistanceLocation=function(u,p,distance)
  local pos=u:GetLocation();local k=distance/s.env.GetUnitToLocationDistance(u,p)
  return {x=pos.x+k*(p.x-pos.x),y=pos.y+k*(p.y-pos.y)}
 end
 local function hero(pid,name,x,y,hp,mana,range,damage)
  local u=s.unit{hero=true,team=3,pid=pid,name='npc_dota_hero_'..name,level=5,
   x=x,y=y,hp=hp,maxhp=1160,mana=mana,range=range,damage=damage,move=310,point=.3,interval=1.7}
  function u:GetMana()return self.v.mana end
  function u:GetManaRegen()return 2 end
  function u:IsSilenced()return self.v.silenced==true end
  function u:GetCurrentActiveAbility()return self.v.active end
  function u:GetAbilityTarget()return self.v.abilityTarget end
  return u
 end
 s.dk=hero(6,'dragon_knight',5669,-5507,921,88.625,150,110)
 s.dk.v.level=6
 s.wl=hero(9,'warlock',6081,-5657,840,109.56,600,100)
 s.tail=data.ability('dragon_knight_dragon_tail');s.tail.level=1
 s.tail.GetCooldownTimeRemaining=forbidden
 function s.dk:GetAbilityInSlot(i)if i==1 then return s.tail end end
 s.creep=s.unit{team=3,pid=-1,x=5573,y=-5641,hp=99,maxhp=562,range=150,damage=20}
 s.enemies,s.nearby,b.target={s.dk,s.wl},{s.creep},s.creep
 return s
end
local passed,failed=0,{}
local function test(name,fn)local ok,why=pcall(fn);if ok then passed=passed+1 else failed[#failed+1]=name..': '..tostring(why)end end
test('ordinary creep approach has an early selected exit',function()
 local s=scene();local emergency,r=s.j.ShouldDisengageLane(s.bot)
 assert(not emergency and r.damage==262 and not r.lethal)
 assert(r.laneExit and r.laneExit.reason=='creep-control-exposure')
 assert(r.controlDamage==409 and r.controlWindow==4.68)
 assert(r.channelControl=='dragon_knight_dragon_tail' and r.channelArrival>0)
 assert(s.roam.GetDesire()==1.1 and #s.actions==0)
end)
local function step(s,d)s.clock,s.game=s.clock+d,s.game+d end
local function pick(s)
 local panic,r=s.j.ShouldDisengageLane(s.bot)
 assert(not panic and r.laneExit and r.laneExit.reason=='creep-control-exposure','missing resource exit')
 assert(s.roam.GetDesire()==1.1 and #s.actions==0 and not s.bot.publicLaneRetreat)
 return r
end
local function fog(u)
 u.v.hidden=true;u.GetMana,u.GetLocation,u.GetAbilityInSlot=forbidden,forbidden,forbidden
end
for _,name in ipairs({'skeleton_king','shadow_shaman','dragon_knight','warlock'})do
 test('shared admission and single writer '..name,function()
  local s=scene();s.bot.v.name='npc_dota_hero_'..name
  pick(s);s.roam.Think()
  local leg=assert(s.bot.publicLaneRetreat);local deadline=leg.deadline
  assert(#s.movements()==1 and not s.bot:GetTarget())
  for _,u in ipairs(s.enemies)do
   assert(s.env.GetUnitToLocationDistance(u,leg.destination)>s.env.GetUnitToUnitDistance(u,s.bot))
  end
  for i=1,3 do
   step(s,1/30);s.bot.v.action=2
   assert(s.roam.GetDesire()==1.1);s.roam.Think()
   assert(#s.movements()==1 and s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
  end
 end)
end
for _,action in ipairs({0,1,4})do
 test('native mode handoff protects selected target with action '..action,function()
  local s=scene();s.bot.v.mode=1;pick(s)
  step(s,1/30);s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,action,nil
  s.roam.OnStart();step(s,.133333)
  s.roam.Think()
  assert(#s.movements()==1 and s.bot.publicLaneRetreat)
  s.roam.Think();assert(#s.movements()==1)
 end)
end
test('already selected mode can receive a late first Think',function()
 local s=scene();pick(s);step(s,.133333);s.roam.Think()
 assert(#s.movements()==1 and s.bot.publicLaneRetreat)
end)
test('expired proposal cannot receive a new lease at mode entry',function()
 local s=scene();s.bot.v.mode=1;pick(s)
 step(s,.15);s.bot.v.mode=16;s.roam.OnStart();s.roam.Think()
 assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
end)
test('current visible mana below cost cannot be a future-ready control',function()
 local s=scene();s.dk.v.mana=69
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(not r.laneExit and #s.actions==0)
end)
test('observed cooldown is not bypassed by future contact geometry',function()
 local s=scene();s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
 local history=s.bot.publicInterruptCasts.sources[s.j.GetObservedSourceKey(s.bot,s.dk)]
 history.untilReady.dragon_knight_dragon_tail={at=s.clock+12,level=1}
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(not r.laneExit and #s.actions==0)
end)
test('control can meet the approach but not the stationary origin before the hit',function()
 local s=scene();local r=pick(s)
 local distance=s.env.GetUnitToUnitDistance(s.bot,s.creep)-s.bot:GetAttackRange()-50
 local earliest=distance/s.bot:GetCurrentMovementSpeed()+s.bot:GetAttackPoint()
 local stationary=(s.env.GetUnitToUnitDistance(s.bot,s.dk)-s.tail:GetCastRange()-32)/s.dk:GetCurrentMovementSpeed()+s.tail:GetCastPoint()
 assert(r.channelArrival<earliest and stationary>earliest)
end)
local guards={
 {'healthy',function(s)s.bot.v.hp=950 end},
 {'survives longer exposure',function(s)s.dk.v.damage,s.wl.v.damage=40,25 end},
 {'one visible opponent',function(s)s.enemies={s.dk}end},
 {'one opponent hidden',function(s)fog(s.dk)end},
 {'control untrained',function(s)s.tail.level=0 end},
 {'control hidden',function(s)s.tail.hidden=true end},
 {'control silenced',function(s)s.dk.v.silenced=true end},
 {'control for another target',function(s)s.dk.v.active=s.tail;s.dk.v.abilityTarget=s.wl end},
 {'control arrives after our hit',function(s)s.dk.v.x,s.dk.v.y=5900,-5420 end},
 {'our approach moves away from control',function(s)s.creep.v.x,s.creep.v.y=4900,-6300 end},
 {'attack windup',function(s)s.bot.v.activity=1503 end},
 {'attack target committed',function(s)s.bot.v.attackTarget=s.creep end},
 {'active spell',function(s)s.bot.v.active={IsInAbilityPhase=function()return true end} end},
 {'using spell',function(s)s.bot.v.using=true end},
 {'casting spell',function(s)s.bot.v.casting=true end},
 {'channeling',function(s)s.bot.v.channel=true end},
 {'queued action',function(s)s.bot.v.queued=1 end},
 {'stunned',function(s)s.bot.v.stunned=true end},
 {'rooted',function(s)s.bot.v.rooted=true end},
 {'magic immune',function(s)s.bot.v.magicImmune=true end},
 {'in melee contact',function(s)s.creep.v.x,s.creep.v.y=s.bot.v.x+190,s.bot.v.y end},
 {'hidden target',function(s)fog(s.creep)end},
 {'dead target',function(s)s.creep.v.dead=true end},
 {'owned summon',function(s)s.creep.v.pid=6 end},
 {'neutral target',function(s)s.creep.v.team=4 end},
 {'healthy friendly creep',function(s)s.creep.v.team=2;s.creep.v.hp=500 end},
 {'not an attack approach',function(s)s.bot.v.action=2 end},
 {'mid lane',function(s)s.bot.GetAssignedLane=function()return s.env.LANE_MID end end},
 {'after opening window',function(s)s.clock=600 end},
 {'no screened route',function(s)s.env.IsLocationPassable=function()return false end end},
 {'an immediately protected lane shot',function(s)s.j.HasLaningCreepShot=function()return true end end},
}
for _,row in ipairs(guards)do
 test('release without a move: '..row[1],function()
  local s=scene();row[2](s)
  local _,r=s.j.ShouldDisengageLane(s.bot)
  assert(not r.laneExit and #s.actions==0,'unqualified exit '..tostring(r.laneExit and r.laneExit.reason))
 end)
end
for _,row in ipairs({
 {'new spell',function(s)s.bot.v.active={IsInAbilityPhase=function()return true end} end},
 {'new committed hit',function(s)s.bot.v.attackTarget=s.creep end},
 {'mana spent',function(s)s.dk.v.mana=0 end},
 {'target changed',function(s)s.bot.v.target=s.wl end},
 {'enemy hidden',function(s)fog(s.dk)end},
 {'danger cleared',function(s)s.enemies={}end},
 {'target dead',function(s)s.creep.v.dead=true end},
})do
 test('writer rechecks '..row[1],function()
  local s=scene();pick(s);step(s,1/30);row[2](s);s.roam.Think()
  assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
 end)
end
test('an extra query keeps an active receipt original',function()
 local s=scene();pick(s);step(s,.09);assert(s.roam.GetDesire()==1.1)
 step(s,.133);s.roam.Think();assert(#s.movements()==1)
end)
test('actual observed control release prevents a later resource exit',function()
 local s=scene();s.tail.phase=true;s.dk.v.active=s.tail
 s.j.GetVisibleThreatBudget(s.bot,3,nil,true);step(s,.1)
 s.tail.phase=false;s.dk.v.using=true;s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
 s.dk.v.using=false;s.dk.v.active=nil;step(s,.1)
 local h=s.bot.publicInterruptCasts.sources[s.j.GetObservedSourceKey(s.bot,s.dk)]
 assert(h.untilReady.dragon_knight_dragon_tail and h.untilReady.dragon_knight_dragon_tail.at>s.clock)
 local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit and #s.actions==0)
end)
test('a source disappearance is rechecked by common safety',function()
 local s=scene();pick(s);s.roam.Think();local count=#s.movements()
 step(s,.2);s.bot.v.action=2;s.enemies={s.wl}
 local leg=s.bot.publicLaneRetreat;shared.pending(s,leg)
 s.roam.Think();assert(#s.movements()==count and s.bot.publicLaneRetreat==leg)
end)
test('single leg does not renew on expiry',function()
 local s=scene();pick(s);s.roam.Think();local leg=assert(s.bot.publicLaneRetreat)
 step(s,leg.deadline-s.clock+.01);s.bot.v.action=2;s.bot.v.hp=950
 s.roam.Think();assert(#s.movements()==1 and not s.bot.publicLaneRetreat)
end)
test('arrival rechecks common survival before returning to resource approach',function()
 local s=scene();pick(s);s.roam.Think();local leg=assert(s.bot.publicLaneRetreat)
 step(s,.2);s.bot.v.action=2;s.bot.v.x,s.bot.v.y=leg.destination.x,leg.destination.y
 local r=shared.pending(s,leg)
 assert(r.laneExit and r.reentryDamage and leg.completed)
 s.roam.Think();assert(#s.movements()==2 and s.bot.publicLaneRetreat~=leg)
end)
test('death consumes a pending actual-mode receipt',function()
 local s=scene();pick(s);s.bot.v.dead=true;s.roam.Think()
 assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
end)
test('mode end discards the old selected target',function()
 local s=scene();s.bot.v.mode=1;pick(s);s.roam.OnEnd()
 step(s,.15);s.enemies={};s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil
 local count=#s.movements();s.roam.Think()
 assert(#s.movements()==count and not s.bot.publicLaneRetreat)
end)
test('ranged approach uses the same contract before release',function()
 local s=scene();s.bot.v.name='npc_dota_hero_shadow_shaman';s.bot.v.range=400
 s.creep.v.x,s.creep.v.y=5800,-5500;s.tail.GetCastRange=function()return 400 end
 -- The range is a controlled alternative public control, not R394 Tail rank.
 pick(s);s.roam.Think();assert(#s.movements()==1)
end)
test('a normal no-target trade still belongs to its existing admission',function()
 local s=scene();s.bot.v.target=nil
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(r.laneExit and not r.laneExit.creepApproach and #s.actions==0)
end)
-- R414 417.4-418.033 sampled geometry and action. The simultaneous
-- threat budget is controlled; it is not a reconstruction of one tick.
local function emptyAttack(full)
 local s=scene();local b=s.bot.v
 s.clock=417.533;b.mode,b.action,b.target=1,4,nil
 b.x,b.y,b.hp,b.maxhp,b.regen,b.point,b.speed=6067,-4234,552,1010,12,.56,1.255
 b.boundRadius=24
 s.dk.v.x,s.dk.v.y,s.dk.v.move,s.dk.v.boundRadius=6067,-3933,355,24
 s.wl.v.x,s.wl.v.y=6067,-3419
 s.nearby={};s.tail.level=0
 if full then return s end
 local budget=s.j.GetVisibleThreatBudget
 s.j.GetVisibleThreatBudget=function(...)
  local r=budget(...)
  r.damage,r.heroDamage,r.disengage,r.lethal=290.9,290.9,false,false
  return r
 end
 return s
end
local function emptyPick(s)
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(r.laneExit and r.laneExit.emptyAttack and r.laneExit.reason=='empty-attack-crossfire','missing early withdrawal')
 assert(s.roam.GetDesire()==1.1 and #s.movements()==0)
end
for _,action in ipairs({0,1,4})do
 test('R414 native attack lost both targets, handoff '..action,function()
  local s=emptyAttack();emptyPick(s)
  step(s,1/30);s.bot.v.mode,s.bot.v.action=16,action;s.roam.OnStart()
  step(s,1/30);s.roam.Think()
  assert(#s.movements()==1 and s.bot.publicLaneRetreat)
  s.roam.Think();assert(#s.movements()==1)
 end)
end
local protections={
 {'changed farm target',function(s)s.bot.v.target=s.creep end},
 {'actual attack',function(s)s.bot.v.attackTarget=s.creep end},
 {'windup',function(s)s.bot.v.activity=1503 end},
 {'queue',function(s)s.bot.v.queued=1 end},
 {'cast',function(s)s.bot.v.casting=true end},
 {'channel',function(s)s.bot.v.channel=true end},
 {'only one opponent',function(s)s.enemies={s.dk}end},
 {'far melee',function(s)s.dk.v.y=-3600 end},
 {'disarmed melee',function(s)s.dk.v.disarmed=true end},
 {'rooted beyond reach',function(s)s.dk.v.rooted=true end},
 {'one melee hit kills',function(s)s.dk.v.y=-4134;s.dk.v.hp=1 end},
 {'safe after regen',function(s)s.bot.v.regen=18 end},
 {'ready creep',function(s)s.j.HasLaningCreepShot=function()return true end end},
 {'no path',function(s)s.env.IsLocationPassable=function()return false end end},
}
for _,row in ipairs(protections)do
 test('empty attack protects '..row[1],function()
  local s=emptyAttack();row[2](s)
  local _,r=s.j.ShouldDisengageLane(s.bot)
  assert(not r.laneExit and #s.movements()==0)
 end)
 test('empty attack rechecks '..row[1],function()
  local s=emptyAttack();emptyPick(s)
  step(s,1/30);s.bot.v.mode=16;s.roam.OnStart()
  row[2](s);step(s,1/30);s.roam.Think()
  assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
 end)
end
for _,action in ipairs({0,1,2})do
 test('no fresh admission from ordinary action '..action,function()
  local s=emptyAttack();s.bot.v.action=action
  local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
 end)
end
test('two public attackers, full forecast with no override',function()
 local s=emptyAttack(true)
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(not r.disengage and r.damage>285 and r.damage<552,'budget '..r.damage)
 emptyPick(s);s.roam.Think();assert(#s.movements()==1)
end)
test('hidden attacker cannot authorize a fresh empty attack withdrawal',function()
 local s=emptyAttack();fog(s.dk)
 local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
end)
test('unknown contact geometry is not permission',function()
 local s=emptyAttack();s.dk.GetBoundingRadius=nil
 local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
end)
test('expired selection with no replacement gets no movement',function()
 local s=emptyAttack();emptyPick(s);step(s,.15)
 s.bot.v.mode,s.bot.v.action=16,1;s.roam.OnStart();s.roam.Think()
 assert(#s.movements()==0)
end)
test('lost target on mid stays native',function()
 local s=emptyAttack();s.bot.GetAssignedLane=function()return s.env.LANE_MID end
 local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
end)
-- R429 404.700. Distances, current health and the 3s total come from
-- public input logs. Use a controlled straight lane, not replay omniscience.
local function rangedWalk(full)
 local s=emptyAttack(true)
 local b=s.bot.v
 s.clock,s.game=404.7,560.967
 b.name,b.pid,b.mode,b.range,b.move='npc_dota_hero_shadow_shaman',3,2,400,285
 b.x,b.y,b.hp,b.maxhp,b.regen,b.point,b.speed=6472,-3525,494,760,11,.3,1.23
 b.last,b.interval,b.damage,b.target=559.367,1.38,70,s.wl
 s.dk.v.x,s.dk.v.y,s.dk.v.mana=b.x,b.y+297,57
 s.wl.v.x,s.wl.v.y,s.wl.v.hp=b.x,b.y+666,237
 s.allies={s.unit{hero=true,pid=2,team=2,x=b.x-120,y=b.y+90,hp=816,range=150}}
 if full then return s end
 local budget=s.j.GetVisibleThreatBudget
 s.j.GetVisibleThreatBudget=function(...)
  local r=budget(...)
  r.damage,r.heroDamage,r.minionDamage,r.disengage,r.lethal=378,235,143,false,false
  return r
 end
 return s
end
local function walkPick(s)
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(r.laneExit and r.laneExit.reason=='ranged-crossfire' and r.laneExit.crossfireTarget==s.wl,'missing ranged intercept')
 assert(s.roam.GetDesire()==1.1 and #s.movements()==0)
end
local function receive(s,action)
 step(s,1/30);s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,action,nil
 s.roam.OnStart();step(s,1/30)
end
for _,action in ipairs({0,1,4})do
 test('R429 threat before firing position '..action,function()
  local s=rangedWalk();walkPick(s);receive(s,action)
  s.roam.Think();assert(#s.movements()==1 and s.bot.publicLaneRetreat)
  s.roam.Think();assert(#s.movements()==1)
 end)
end
local guards={
 {'melee left behind',function(s)s.dk.v.y=-3822 end},
 {'stunned',function(s)s.dk.v.stunned=true end},
 {'switch to melee',function(s)s.bot.v.target=s.dk end},
 {'frontliner out of reach',function(s)s.dk.v.y=-2900 end},
 {'disarmed',function(s)s.dk.v.disarmed=true end},
 {'rooted outside contact',function(s)s.dk.v.rooted=true end},
 {'foe lost',function(s)fog(s.dk)end},
 {'victim lost',function(s)fog(s.wl)end},
 {'victim now close',function(s)s.wl.v.y=-3090 end},
 {'short walk',function(s)s.wl.v.y=-3050 end},
 {'already swinging',function(s)s.bot.v.activity=1503 end},
 {'locked',function(s)s.bot.v.attackTarget=s.wl end},
 {'queued',function(s)s.bot.v.queued=1 end},
 {'cast',function(s)s.bot.v.casting=true end},
 {'channel',function(s)s.bot.v.channel=true end},
 {'creep available',function(s)s.j.HasLaningCreepShot=function()return true end end},
 {'front kill',function(s)s.dk.v.hp=1 end},
 {'two hits',function(s)s.wl.v.hp=130 end},
 {'incoming ally shot',function(s)s.j.GetVisibleLaneAttackDamage=function()return 100 end end},
 {'only victim',function(s)s.enemies={s.wl}end},
 {'comfortable reserve',function(s)s.bot.v.hp=720 end},
 {'changed to creep',function(s)s.bot.v.target=s.creep end},
 {'impassable',function(s)s.env.IsLocationPassable=function()return false end end},
 {'no projectile',function(s)s.bot.v.projectileSpeed=0 end},
 {'no contact estimate',function(s)s.dk.GetBoundingRadius=nil end},
}
for _,row in ipairs(guards)do
 test('R429 protects '..row[1],function()
  local s=rangedWalk();row[2](s)
  local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
 end)
 test('R429 rechecks '..row[1],function()
  local s=rangedWalk();walkPick(s);receive(s,1);row[2](s)
  s.roam.Think();assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
 end)
end
test('R429 with live threat calculation and a nearby ally',function()
 local s=rangedWalk(true)
 s.creep.v.x,s.creep.v.y,s.creep.v.attackTarget=6472,-3425,s.bot
 s.attackers={s.creep}
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(not r.disengage and r.damage>299 and r.damage<494,'live budget '..r.damage)
 walkPick(s);s.roam.Think();assert(#s.movements()==1)
end)
test('R429 an expired bid cannot move',function()
 local s=rangedWalk();walkPick(s);step(s,.15);receive(s,1);s.roam.Think()
 assert(#s.movements()==0)
end)
-- R432 258.033/258.067. Two adjacent public observations, not one
-- engine tick. The hidden handle may only be checked for visibility.
local function lostChase(full)
 local s=emptyAttack(true)
 s.clock,s.game=258.067,408.567
 local b=s.bot.v
 b.name,b.pid,b.mode,b.action,b.target='npc_dota_hero_warlock',4,2,2,s.wl
 b.x,b.y,b.hp,b.maxhp,b.range,b.damage,b.regen=-6017,3921,559,760,600,56,4
 s.dk.v.x,s.dk.v.y,s.dk.v.range=b.x,b.y+510,400
 s.enemies={s.dk}
 fog(s.wl)
 if full then return s end
 s.minion,s.hero=166,265
 local budget=s.j.GetVisibleThreatBudget
 s.j.GetVisibleThreatBudget=function(...)
  local r=budget(...)
  r.damage,r.minionDamage,r.heroDamage=s.minion+s.hero,s.minion,s.hero
  r.disengage,r.lethal=false,false
  return r
 end
 return s
end
local function lostPick(s)
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(r.laneExit and r.laneExit.reason=='lost-pursuit','no lost pursuit exit')
 assert(s.roam.GetDesire()==1.1 and #s.movements()==0)
end
for _,action in ipairs({0,1,2})do
 test('R432 fresh handoff '..action,function()
  local s=lostChase();lostPick(s);receive(s,action)
  s.roam.Think();assert(#s.movements()==1 and s.bot.publicLaneRetreat)
  s.roam.Think();assert(#s.movements()==1)
 end)
end
test('R432 attack alone stays native',function()
 local s=lostChase();s.bot.v.action=4
 local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
end)
test('R432 fresh attack supersedes walk',function()
 local s=lostChase();lostPick(s);receive(s,4);s.roam.Think()
 assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
end)
test('R432 direct walk',function()
 local s=lostChase();lostPick(s)
 s.roam.Think();assert(#s.movements()==1 and not s.bot:GetTarget())
end)
local lostGuards={
 {'lock',function(s)s.bot.v.attackTarget=s.dk end},
 {'swing',function(s)s.bot.v.activity=1503 end},
 {'queue',function(s)s.bot.v.queued=1 end},
 {'casting',function(s)s.bot.v.casting=true end},
 {'channel',function(s)s.bot.v.channel=true end},
 {'safe',function(s)s.bot.v.hp=720 end},
 {'regen',function(s)s.bot.v.regen=40 end},
 {'no hero',function(s)s.hero=0 end},
 {'no visible source',function(s)s.enemies={}end},
 {'no minions',function(s)s.minion=0;s.hero=431 end},
 {'no route',function(s)s.env.IsLocationPassable=function()return false end end},
 {'root',function(s)s.bot.v.rooted=true end},
 {'nearby kill',function(s)s.dk.v.hp=1 end},
 {'economic shot',function(s)s.j.HasLaningCreepShot=function()return true end end},
 {'changed target',function(s)s.bot.v.target=s.dk end},
 {'other fog target',function(s)local u=s.unit{team=3};fog(u);s.bot.v.target=u end,true},
 {'target returns',function(s)s.wl.v.hidden=false end,true},
 {'retreat',function(s)s.bot.v.mode=4 end},
 {'mid',function(s)s.bot.GetAssignedLane=function()return s.env.LANE_MID end end},
}
for _,row in ipairs(lostGuards)do
 if not row[3] then
  test('R432 protects '..row[1],function()
   local s=lostChase();row[2](s)
   local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
  end)
 end
 test('R432 rechecks '..row[1],function()
  local s=lostChase();lostPick(s);receive(s,1);row[2](s)
  s.roam.Think();assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
 end)
end
test('R432 no raw intent stays native',function()
 local s=lostChase();s.bot.v.target=nil
 local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
end)
test('R432 live hero and creep pressure',function()
 local s=lostChase(true)
 s.creep.v.x,s.creep.v.y,s.creep.v.attackTarget=-6000,4010,s.bot
 local other=s.unit{team=3,pid=-1,x=-6100,y=3930,hp=400,maxhp=562,range=150,damage=65,attackTarget=s.bot}
 s.dk.v.interval=1.38
 s.creep.v.damage=65;s.attackers={s.creep,other}
 local _,r=s.j.ShouldDisengageLane(s.bot)
 -- This controlled pair deals less than the replay pair. At 559 HP
 -- keep the walk, then re-evaluate the same pressure at lower health.
 assert(r.damage==336 and r.minionDamage>0 and r.heroDamage>0 and not r.laneExit)
 step(s,.1);s.bot.v.hp=520
 lostPick(s);s.roam.Think();assert(#s.movements()==1)
end)
test('R432 stale selection',function()
 local s=lostChase();lostPick(s);step(s,.15);receive(s,1);s.roam.Think()
 assert(#s.movements()==0)
end)
-- R442 378.000 and R444 590.033: reproduce the public action, not the
-- hidden opponent's position. Nearby samples supply approximate budgets.
local function lostPressure(tower,live)
 local s=lostChase(true)
 local b=s.bot.v
 s.clock=tower and 378 or 590.033
 b.hp,b.maxhp,b.x,b.y=715,800,-5261,5514
 if tower then
  s.enemies={}
  s.tower=s.unit{team=3,pid=-1,x=-5275,y=6036,range=700,damage=100,point=.3,interval=.8,attackTarget=s.bot}
  s.towers={s.tower}
 else
  b.hp,b.maxhp,b.x,b.y=683,880,-4652,5224
  s.dk.v.x,s.dk.v.y,s.dk.v.range=b.x,b.y+341,150
  s.other=s.unit{hero=true,level=5,team=3,pid=7,name='npc_dota_hero_skeleton_king',x=b.x+507,y=b.y,
    hp=800,maxhp=970,damage=60,range=600,point=.3,interval=1.6,move=310,boundRadius=24}
  s.enemies={s.dk,s.other}
 end
 if not live then
  local budget=s.j.GetVisibleThreatBudget
  s.j.GetVisibleThreatBudget=function(...)
   local r=budget(...)
   r.towerDamage=tower and s.tower.v.attackTarget and 225 or 0
   r.minionDamage=tower and 38 or 0
   r.heroDamage=tower and 0 or 339
   r.damage=r.towerDamage+r.minionDamage+r.heroDamage
   r.disengage,r.lethal=false,false
   return r
  end
 end
 return s
end
for _,tower in ipairs({true,false})do
 local case=tower and 'R442 focused tower' or 'R444 two opponents'
 for _,action in ipairs({0,1,2})do
  test(case..' fresh handoff '..action,function()
   local s=lostPressure(tower);lostPick(s);receive(s,action);s.roam.Think()
   assert(#s.movements()==1 and s.bot.publicLaneRetreat)
   s.roam.Think();assert(#s.movements()==1)
  end)
 end
 test(case..' live sources, no budget substitution',function()
  local s=lostPressure(tower,true);lostPick(s);s.roam.Think()
  assert(#s.movements()==1)
 end)
 test(case..' contact clears before dispatch',function()
  local s=lostPressure(tower);lostPick(s);receive(s,1)
  if tower then s.tower.v.attackTarget=nil else s.enemies={s.dk} end
  s.roam.Think();assert(#s.movements()==0)
 end)
 test(case..' target returns before dispatch',function()
  local s=lostPressure(tower);lostPick(s);receive(s,1)
  s.wl.v.hidden=false;s.roam.Think();assert(#s.movements()==0)
 end)
 for _,row in ipairs({
  {'windup',function(s)s.bot.v.activity=1503 end},
  {'visible target',function(s)s.bot.v.target=s.dk end},
  {'ordinary travel',function(s)s.bot.v.mode=1 end},
  {'queue',function(s)s.bot.v.queued=1 end},
  {'channel',function(s)s.bot.v.channel=true end},
  {'economic shot',function(s)s.j.HasLaningCreepShot=function()return true end end},
  {'no route',function(s)s.env.IsLocationPassable=function()return false end end},
 })do
  test(case..' protect '..row[1],function()
   local s=lostPressure(tower);row[2](s)
   local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
  end)
 end
end
test('R444 one distant contact',function()
 local s=lostPressure(false);s.other.v.x=s.bot.v.x+1200
 local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
end)
test('R444 nearby finisher',function()
 local s=lostPressure(false);s.dk.v.hp=1
 local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
end)
test('R444 duplicate contact is not crossfire',function()
 local s=lostPressure(false);s.enemies={s.dk,s.dk}
 local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
end)
test('R444 a lower-level decoy does not count as a second opponent',function()
 local s=lostPressure(false);s.other.v.level=3
 local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
end)
test('R444 both threats can reach a melee actor',function()
 local s=lostPressure(false);s.bot.v.range=150;s.dk.v.range=400
 lostPick(s);s.roam.Think();assert(#s.movements()==1)
end)
test('R444 changed focus during handoff',function()
 local s=lostPressure(false);lostPick(s);receive(s,1);s.bot.v.target=s.dk
 s.roam.Think();assert(#s.movements()==0)
end)
test('R442 tower shooting another unit',function()
 local s=lostPressure(true,true);s.tower.v.attackTarget=s.creep
 local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
end)
test('R442 stale walk is not reissued',function()
 local s=lostPressure(true);lostPick(s);step(s,.15);receive(s,1);s.roam.Think()
 assert(#s.movements()==0)
end)
-- R446. Positions come from the trace. Hull radii, attack rolls, facing
-- and updates to tower focus are controlled, not additional replay facts.
local function towerFarm()
 local s=lostPressure(true,true)
 s.clock,s.game=437.367,599.433
 local b=s.bot.v
 b.x,b.y,b.hp,b.maxhp,b.range,b.damage,b.regen=-5150,5528,645,1160,150,75,40
 b.name,b.interval,b.point,b.speed,b.move='npc_dota_hero_dragon_knight',1.28,.5,1.25,355
 b.boundRadius,b.last=24,597
 s.tower.v.tower,s.tower.v.building,s.tower.v.boundRadius,s.tower.v.damage=true,true,64,84.5
 s.tower.v.interval=.95
 s.tower.v.name='npc_dota_badguys_tower1_top'
 s.env.ACTIVITY_RUN=1502
 s.flag=s.unit{team=2,name='npc_dota_creep_goodguys_flagbearer',pid=-1,x=-4950,y=5429,
   hp=109,maxhp=550,regen=20,boundRadius=16}
 return s
end
local function retreat(s)
 lostPick(s);s.roam.Think();assert(#s.movements()==1)
 local leg=assert(s.bot.publicLaneRetreat)
 step(s,.2)
 local b=s.bot.v;b.mode,b.action,b.x,b.y,b.hp=16,2,-5139,5483,647
 return leg
end
test('R446 437.567 reserve alone cannot cancel retreat',function()
 local s=towerFarm();local leg=retreat(s)
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(r.towerDamage>176 and r.towerDamage<178)
 assert(r.laneExit and s.bot.publicLaneRetreat==leg)
 assert(s.roam.GetDesire()==1.1);s.roam.Think();assert(#s.movements()==1)
end)
test('R446 empty attack timer cannot cancel movement',function()
 local s=towerFarm();local leg=retreat(s)
 s.bot.v.last=s.game;s.flag.v.x,s.flag.v.hp=-5070,10;s.friendly={s.flag}
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(r.laneExit and s.bot.publicLaneRetreat==leg)
end)
test('R446 visible tower retarget releases on recovery',function()
 local s=towerFarm();retreat(s);s.tower.v.attackTarget=s.flag
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(not r.laneExit and not s.bot.publicLaneRetreat)
end)
test('R446 deadline remains bounded despite focus',function()
 local s=towerFarm();local leg=retreat(s);step(s,leg.deadline-s.clock+.01)
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(not r.laneExit and not s.bot.publicLaneRetreat)
end)
local function chase()
 local s=towerFarm();local b=s.bot.v
 b.mode,b.action,b.target,b.x,b.y,b.hp=16,4,s.flag,-5145,5288,665
 s.friendly={s.flag}
 return s
end
local function leave(s)
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(r.laneExit and r.laneExit.reason=='tower-farm-exit','missing farm exit')
 assert(s.roam.GetDesire()==1.1)
end
test('R446 438.133 walking deny in active TeamRoam',function()
 local s=chase();leave(s);s.roam.Think()
 assert(#s.movements()==1 and not s.bot:GetTarget())
end)
test('R446 468.033 after releasing flag do not chase ranged',function()
 local s=chase();local b=s.bot.v;b.x,b.y,b.action,b.hp,b.last=-5710,5428,1,780,s.game-.36
 b.target=s.unit{team=3,pid=-1,x=-5271,y=5633,hp=19,maxhp=300,name='npc_dota_creep_badguys_ranged'}
 b.activity,b.cycle,b.attackTarget=1503,.94,s.unit{dead=true}
 leave(s);s.roam.Think();assert(#s.movements()==1)
end)
test('R446 adverse regen on a deny',function()
 local s=chase();s.flag.v.x,s.flag.v.hp=-5080,74;leave(s)
end)
test('R446 ready deny no walk',function()
 local s=chase();s.flag.v.x,s.flag.v.hp=-5080,31
 local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
end)
test('R446 contact while on cooldown',function()
 local s=chase();s.flag.v.x,s.flag.v.hp,s.bot.v.last=-5080,31,s.game;leave(s)
end)
for _,row in ipairs({
 {'tower switches',function(s)s.tower.v.attackTarget=s.flag end},
 {'new hero',function(s)s.bot.v.target=s.dk end},
 {'new creep',function(s)s.bot.v.target=s.creep end},
 {'target gone',function(s)fog(s.flag)end},
 {'cast',function(s)s.bot.v.casting=true end},
 {'queue',function(s)s.bot.v.queued=1 end},
 {'windup',function(s)s.bot.v.activity=1503 end},
 {'timely hit',function(s)s.flag.v.x,s.flag.v.hp=-5080,31 end},
 {'blocked route',function(s)s.env.IsLocationPassable=function()return false end end},

}) do
 test('R446 recheck '..row[1],function()
  local s=chase();leave(s);step(s,.033);row[2](s);s.roam.Think()
  assert(#s.movements()==0)
 end)
end
test('R446 stale selection before entering TeamRoam',function()
 local s=chase();s.bot.v.mode=1;leave(s);step(s,.2);receive(s,1)
 s.roam.Think();assert(#s.movements()==0)
end)
test('R446 already received still rechecks late first Think',function()
 local s=chase();leave(s);step(s,.2);s.roam.Think()
 assert(#s.movements()==1)
end)
local function approach()
 local s=chase();local b=s.bot.v
 b.x,b.y,b.hp=-5776,5344,768
 s.clock,s.game=466.9,628.967
 s.tower.v.attackTarget=nil
 local c=s.flag.v
 c.team,c.name,c.x,c.y,c.hp,c.regen=3,'npc_dota_creep_badguys_flagbearer',-5535,5648,72,4
 c.activity,c.move,c.approaching=1502,355,true
 function s.flag:IsFacingLocation()return c.approaching end
 s.nearby,s.friendly={s.flag},{}
 return s
end
test('R446 incoming flag capped step then in-place hit',function()
 local s=approach()
 s.x.SubmitSelectedAttack(s.flag,'selected')
 local p=assert(s.movements()[1],'unbounded attack walk')
 assert(s.env.GetUnitToLocationDistance(s.tower,p)>788)
 assert(s.env.GetUnitToLocationDistance(s.bot,p)<70)
 step(s,.033);s.x.SubmitSelectedAttack(s.flag,'selected');assert(#s.movements()==1)
 s.bot.v.x,s.bot.v.y=p.x,p.y
 step(s,.58);s.flag.v.x,s.flag.v.y=-5629,5529
 assert(s.x.SubmitSelectedAttack(s.flag,'selected'))
 assert(#s.movements()==1 and s.actions[#s.actions][1]=='attack')
end)
for _,row in ipairs({
 {'stationary',function(s)s.flag.v.activity=0 end},
 {'fleeing',function(s)s.flag.v.approaching=false end},
 {'too slow',function(s)s.flag.v.move=20 end},
 {'rooted',function(s)s.flag.v.rooted=true end},
 {'blocked',function(s)s.env.IsLocationPassable=function()return false end end},
})do
 test('R446 skip uncovered walk '..row[1],function()
  local s=approach();row[2](s)
  assert(not s.x.CanBeAttacked(s.flag));assert(not s.x.SubmitSelectedAttack(s.flag,'selected'))
  assert(#s.movements()==0)
 end)
end
test('R446 tower occupied by visible ally',function()
 local s=approach();s.tower.v.attackTarget=s.unit{team=2,pid=-1}
 assert(s.x.SubmitSelectedAttack(s.flag,'selected'))
end)
test('R446 covered in-place attack with blade',function()
 local s=approach();s.bot.v.items={item_quelling_blade=1}
 s.tower.v.attackTarget=s.bot;s.flag.v.x,s.flag.v.y,s.flag.v.hp=-5690,5450,79
 local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
end)
test('R446 467.467 ongoing windup survives tower focus',function()
 local s=approach();s.tower.v.attackTarget=s.bot
 s.bot.v.activity,s.bot.v.attackTarget,s.bot.v.cycle=1503,s.flag,.27
 local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
end)
test('R446 hidden tower not consulted',function()
 local s=approach();fog(s.tower);assert(s.x.SubmitSelectedAttack(s.flag,'selected'))
end)
test('R446 no mid takeover',function()
 local s=approach();s.bot.GetAssignedLane=function()return 2 end
 assert(s.x.SubmitSelectedAttack(s.flag,'selected'))
end)
test('R446 no indefinite edge reservation',function()
 local s=approach();s.x.SubmitSelectedAttack(s.flag,'selected')
 step(s,1.4);assert(not s.x.CanBeAttacked(s.flag))
 s.flag.v.x,s.flag.v.y=-5700,5400
 assert(s.x.CanBeAttacked(s.flag))
end)
test('R446 edge does not interrupt active attack',function()
 local s=approach();s.bot.v.activity,s.bot.v.attackTarget=1503,s.flag
 s.x.SubmitSelectedAttack(s.flag,'selected');assert(#s.movements()==0)
end)
-- R450 286.033. The two contact distances, input labels, HP and total
-- damage are observed. Coordinates interpolate nearby replay samples.
-- The controlled budget isolates the handoff from changing spell levels.
local function repeatAttack(full)
 local s=scene();local b=s.bot.v
 s.clock=286.033
 s.env.ACTIVITY_IDLE=1500
 b.name,b.pid,b.level='npc_dota_hero_warlock',4,4
 b.x,b.y,b.hp,b.maxhp,b.regen,b.range,b.damage=-6410,3901,722,760,3,600,65
 b.point,b.interval,b.speed,b.move,b.boundRadius=.3,1.56,1.09,345,24
 b.mode,b.action,b.activity,b.target,b.attackTarget=1,4,1500,nil,s.dk
 s.bot.GetAssignedLane=function()return s.env.LANE_TOP end
 local a,d=s.dk.v,s.wl.v
 a.name,a.pid,a.x,a.y,a.hp,a.range,a.move,a.boundRadius='npc_dota_hero_skeleton_king',7,-6197,4014,888,150,310,24
 d.name,d.pid,d.x,d.y,d.hp,d.range,d.move,d.boundRadius='npc_dota_hero_shadow_shaman',8,-6150,4221,604,400,285,24
 s.tail.level=0;s.nearby={}
 if full then return s end
 local base=s.j.GetVisibleThreatBudget
 s.j.GetVisibleThreatBudget=function(...)
  local r=base(...)
  r.damage,r.heroDamage,r.disengage,r.lethal=517,517,false,false
  return r
 end
 return s
end
local function repeatPick(s)
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(r.laneExit and r.laneExit.reason=='repeat-attack-crossfire','native hero lock blocked exit')
 assert(s.roam.GetDesire()==1.1 and #s.actions==0)
end
local function repeatHandoff(s,act,clear)
 step(s,1/30);s.bot.v.mode,s.bot.v.action=16,act
 if clear then s.bot.v.attackTarget=nil end
 s.roam.OnStart();step(s,1/30);s.roam.Think()
end
for _,act in ipairs({0,1,4})do
 for _,clear in ipairs({false,true})do
  test('R450 between attacks '..act..' clear '..tostring(clear),function()
   local s=repeatAttack();repeatPick(s);repeatHandoff(s,act,clear)
   local p=assert(s.movements()[1],'no movement')
   assert(p.y<s.bot.v.y and s.bot.publicLaneRetreat,'expected retreat away from both heroes')
   s.roam.Think();assert(#s.movements()==1)
  end)
 end
end
local guards={
 {'R453 active shot',function(s)s.bot.v.activity=1503 end},
 {'second attack animation',function(s)s.bot.v.activity=1504 end},
 {'walking',function(s)s.bot.v.activity=1502 end},
 {'other target',function(s)s.bot.v.target=s.creep end},
 {'lock on lane creep',function(s)s.bot.v.attackTarget=s.creep end},
 {'spell queued',function(s)s.bot.v.queued=1 end},
 {'casting',function(s)s.bot.v.casting=true end},
 {'R452 other source far',function(s)s.wl.v.y=4750 end},
 {'only one opponent',function(s)s.enemies={s.dk}end},
 {'R454 melee not reaching',function(s)s.dk.v.y=4390 end},
 {'preserve kill on other hero',function(s)s.wl.v.hp=1 end},
 {'preserve kill on victim',function(s)s.dk.v.hp=1 end},
 {'shot at creep',function(s)s.j.HasLaningCreepShot=function()return true end end},
 {'regen covers reserve',function(s)s.bot.v.regen=12 end},
 {'no path',function(s)s.env.IsLocationPassable=function()return false end end},
 {'no second reach data',function(s)s.wl.GetBoundingRadius=nil end},
 {'lost sight of victim',function(s)fog(s.dk)end},
 {'not on side',function(s)s.bot.GetAssignedLane=function()return s.env.LANE_MID end end},
}
for _,g in ipairs(guards)do
 test('repeat attack protects '..g[1],function()
  local s=repeatAttack();g[2](s)
  local _,r=s.j.ShouldDisengageLane(s.bot)
  assert(not r.laneExit and #s.movements()==0)
 end)
 test('repeat attack rechecks '..g[1],function()
  local s=repeatAttack();repeatPick(s);g[2](s);repeatHandoff(s,4,false)
  assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
 end)
end
test('no inherited exit against switched victim',function()
 local s=repeatAttack();repeatPick(s);s.bot.v.attackTarget=s.wl;repeatHandoff(s,4,false)
 assert(#s.movements()==0)
end)
test('empty attack selection cannot consume a later target',function()
 local s=repeatAttack();s.bot.v.attackTarget=nil;emptyPick(s)
 s.bot.v.attackTarget=s.dk;repeatHandoff(s,4,false)
 assert(#s.movements()==0)
end)
test('native repeat with real budget',function()
 local s=repeatAttack(true)
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(r.heroDamage>0 and r.damage>0)
 s.bot.v.hp=math.floor(r.damage+200)
 step(s,.2);repeatPick(s);repeatHandoff(s,4,false)
 assert(#s.movements()==1)
end)
test('no stale receipt',function()
 local s=repeatAttack();repeatPick(s)
 step(s,.2);repeatHandoff(s,4,true);assert(#s.movements()==0)
end)
test('original target out of sight during handoff',function()
 local s=repeatAttack();repeatPick(s);fog(s.dk);repeatHandoff(s,0,true)
 assert(#s.movements()==0)
end)
test('newly ready coordinated control cannot be interrupted',function()
 local s=repeatAttack();repeatPick(s)
 s.bot.v.active={IsInAbilityPhase=function()return true end}
 repeatHandoff(s,1,true);assert(#s.movements()==0)
end)
-- R472 503.367. Public HP, range and budget from the pursuit log.
-- Controlled straight approach and learned hex. The stale target traps
-- hidden reads. Only the visible interceptor contributes control data.
local function blindWalk(full)
 local s=lostChase(full)
 local b,u=s.bot.v,s.dk.v
 b.x,b.y,b.hp,b.maxhp,b.move,b.interval,b.regen=-4043,5350,458,860,345,1.5,11
 u.name,u.pid,u.x,u.y,u.mana,u.range,u.move='npc_dota_hero_shadow_shaman',8,b.x+491,b.y,491,400,345
 s.tail=dofile('tests/baseline/patch742_fixture.lua')('shadow_shaman').ability('shadow_shaman_voodoo')
 s.tail.level=1;s.tail.GetCooldownTimeRemaining=forbidden
 s.minion,s.hero=0,267
 s.clock,s.game=503.167,653.667
 b.x=b.x-65
 s.j.ShouldDisengageLane(s.bot)
 b.x=b.x+65;step(s,.2)
 return s
end
local function blindPick(s)
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(r.laneExit and r.laneExit.reason=='lost-control-intercept',
  'expected intercept '..tostring(r.damage)..' '..tostring(r.laneExit and r.laneExit.reason))
 assert(r.channelControl=='shadow_shaman_voodoo' and r.channelArrival>=0)
 assert(s.roam.GetDesire()==1.1 and #s.movements()==0)
end
for _,action in ipairs({0,1,2})do
 test('R472 hidden pursuit handoff '..action,function()
  local s=blindWalk();blindPick(s);receive(s,action)
  s.roam.Think();assert(#s.movements()==1 and s.bot.publicLaneRetreat)
  s.roam.Think();assert(#s.movements()==1)
 end)
end
local blindGuards={
 {'comfortable',function(s)s.bot.v.hp=720 end},
 {'regen',function(s)s.bot.v.regen=45 end},
 {'moving away',function(s)s.dk.v.x=s.bot.v.x-491 end},
 {'no mana',function(s)s.dk.v.mana=0 end},
 {'active cooldown',function(s)
   s.bot.publicInterruptCasts.sources[s.j.GetObservedSourceKey(s.bot,s.dk)].untilReady.shadow_shaman_voodoo={at=s.clock+10,level=1}
 end},
 {'silenced',function(s)s.dk.v.silenced=true end},
 {'not learned',function(s)s.tail.level=0 end},
 {'out of reach',function(s)s.dk.v.x=s.bot.v.x+1800 end},
 {'controller lost',function(s)s.enemies={} end},
 {'attack',function(s)s.bot.v.attackTarget=s.dk end},
 {'cast',function(s)s.bot.v.casting=true end},
 {'queued',function(s)s.bot.v.queued=1 end},
 {'channel',function(s)s.bot.v.channel=true end},
 {'one hit kill',function(s)s.dk.v.hp=1 end},
 {'last hit',function(s)s.j.HasLaningCreepShot=function()return true end end},
 {'retarget',function(s)s.bot.v.target=s.dk end},
 {'stale',function(s)step(s,.6)end},
}
for _,g in ipairs(blindGuards)do
 test('R472 preserves '..g[1],function()
  local s=blindWalk();g[2](s)
  local _,r=s.j.ShouldDisengageLane(s.bot)
  assert(not r.laneExit)
 end)
 test('R472 rechecks '..g[1],function()
  local s=blindWalk();blindPick(s);receive(s,1);g[2](s)
  s.roam.Think();assert(#s.movements()==0)
 end)
end
test('R472 full visible budget',function()
 local s=blindWalk(true)
 s.dk.v.damage=190
 blindPick(s);s.roam.Think();assert(#s.movements()==1)
end)
test('R472 lost intercept does not apply after reappearance',function()
 local s=blindWalk();blindPick(s);receive(s,1);s.wl.v.hidden=false
 s.roam.Think();assert(#s.movements()==0)
end)
test('R472 no movement sample',function()
 local s=blindWalk();s.bot.publicLaneThreat=nil
 local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
end)
test('R472 late move reversal',function()
 local s=blindWalk();blindPick(s);receive(s,2);s.bot.v.x=s.bot.v.x-80
 s.roam.Think();assert(#s.movements()==0)
end)
test('R472 real budget with light attacks stays native',function()
 local s=blindWalk(true)
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(not r.laneExit and r.heroDamage>0)
end)
test('R472 direct victim regained and can be hit',function()
 local s=blindWalk();s.bot.v.target=s.dk;s.bot.v.action=4
 local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit)
end)
test('R472 expired control admission cannot issue',function()
 local s=blindWalk();blindPick(s);step(s,.15);receive(s,1)
 s.roam.Think();assert(#s.movements()==0)
end)
test('R472 distant incoming control projected along our step',function()
 local s=blindWalk();s.dk.v.x=s.bot.v.x+1075;s.hero=314;s.bot.v.hp=445
 blindPick(s)
end)
if #failed>0 then print(passed..' passed, '..#failed..' failed')end
if #failed>0 then error(table.concat(failed,'\n'))end
print('PASS creep control approach '..passed)
