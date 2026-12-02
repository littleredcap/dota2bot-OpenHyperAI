-- Real selected setup planner, original fallback consumer and final qualifier.
-- R201's 650/115/310 geometry is replay-derived; risk/terrain are explicit
-- fixtures, never a reconstruction of the unrecorded historical danger map.
local function read(path) local f=assert(io.open(path,'rb'));local s=f:read('*a');f:close();return s end
local function section(s,a,b) local i=assert(s:find(a,1,true));return s:sub(i,assert(s:find(b,i,true))-1) end
local previous=read('tests/test_lane_creep_approach.lua')
local stop=assert(previous:find("run('actual old visible-plus-LastSeen",1,true))
local base=assert(loadstring(previous:sub(1,stop-1)..'\nreturn fixture'))()
local lane=read('bots/mode_laning_generic.lua')
local executor=section(lane,'local function LaneCreepApproachEnabled(', 'local function TryBlockedSideLaneReplan(')
local fallback=section(lane,'local function TryLaneCreepApproachFallback(', 'local laneTierOne =')
local hold=section(read('bots/FunLib/jmz_func.lua'),'function J.HoldLaningAttack(', 'local function GetLaneAttackers(')
local checks=0
local function check(v,why) checks=checks+1;assert(v,why) end
local function fixture()
 local s=base();s.now=36.1;s.j.Customize.TestSideLaneResourceStages=true
 s.creep.loc=s.env.Vector(650.6,0,128);s.bot.loc=s.env.Vector(0,0,128)
 s.rear=s.env.Vector(-1000,0,128);s.bot.GetCurrentMovementSpeed=function() return 310 end
 s.env.bot=s.bot;s.env.botAssignedLane=s.lane;s.env.nInRangeEnemy=s.enemies
 s.j.GetSideLaneFallbackStep=function() return nil end
 s.env.SideTowerSafety={PlanLaneFront=function() return nil,'no-alternative' end}
 s.env.TraceSideTowerApproach=function() end;s.env.TraceLaneDecision=function() end
 setfenv(assert(loadstring(hold)),s.env)()
 s.run=setfenv(assert(loadstring(executor..'\n'..fallback..'\nreturn TryLaneCreepApproachFallback')),s.env)()
 function s:plan() return self.j.GetLaneCreepApproach(self.bot,self.lane,self.creeps,nil,self.enemies,false,'lane-setup') end
 function s:consume(point,d) return self.run(point,d,self.lane,self.creeps,nil,self.enemies,point,nil) end
 return s
end
do
 local s=fixture();local point,d=s:plan()
 check(#s.orders==0 and not s.bot.ohaLaneCreepApproachLastOrder,'a setup query creates no order or lease')
 local handled,issued=s:consume(point,d)
 check(handled and issued and #s.orders==1,
  'reached pressure stage must lead to one freshly qualified bounded setup Move, not repeated sub-unit Hold')
 local actual=s.orders[1][2]
 check(actual==point and actual.x>526.9 and actual.x<527 and actual.y==0,
  'only the existing1.7s actual segment is sent to the original resource')
 local order=s.bot.ohaLaneCreepApproachLastOrder
 check(order.requested.x>535.5 and order.requested.x<535.7 and order.nativePoint==actual,
  'the original ordinary hold remains distinct from the exact actual native Move')
 check(order.expires-order.issuedAt<=2.5 and s.lastSeconds<=2.5 and s.calls.threat>0,
  'every actual segment retains fresh complete nonzero threat qualification and its original deadline')
 s.bot.loc=actual;s.now=s.now+1.7
 local arrived,nextDecision=s:plan()
 check(nextDecision.kind=='in-range' and arrived==s.bot.loc,
  'next fresh query recognizes actual attack reach instead of returning to the650 rear stage')
 check(#s.orders==1,'arrival query does not auto-chain another Move or claim a last hit')
end
do
 local s=fixture();s.j.Customize.TestSideLaneResourceStages=false
 local point,d=s:plan();local handled,issued=s:consume(point,d)
 check(point and point.x<1 and handled and not issued and #s.orders==0,
  'paired switch-off reproduces the real old stage-Hold deadlock')
 check(d.attempts[1].reason=='full-action-horizon','old ordinary hold fails the unchanged complete action budget')
end
for _,kind in ipairs({'damage','paired','unknown','recent-unseen','projectile','cast','hidden-target'}) do
 local s=fixture()
 if kind=='damage' then s.harmAt=function(at) return at.x>100 and 500 or 20 end end
 if kind=='paired' then s.control=true;s.harmAt=function(at) return at.x>100 and 150 or 20 end end
 if kind=='unknown' then s.unknownAt=function(at) return at.x>100 end end
 if kind=='recent-unseen' then s.recentIDs={99} end
 if kind=='projectile' then s.bot.projectiles={{caster=s.enemies[1],is_attack=false}} end
 if kind=='cast' then s.bot.using=true end
 if kind=='hidden-target' then s.creep.hidden=true end
 local point,d=s:plan();s:consume(point,d)
 check(#s.orders==0,kind..' prevents a new unsafe or protected setup move')
 check(not s.bot.ohaLaneCreepApproachLastOrder,kind..' cannot create a navigation lease')
 if kind=='damage' then
  check(d.candidateSource=='pressure-rear' and point.x<1 and not d.evaluated.resourceStage,
   'a dangerous ordinary forward stage leaves the original qualified pressure-rear stance intact')
 end
end
do
 local s=fixture();local point,d=s:plan();s.harm=500
 s:consume(point,d)
 check(#s.orders==0,'same-clock newly dangerous input is rechecked by the original actual dispatcher')
 s=fixture();local point,d=s:plan();s.creep.hidden=true;s:consume(point,d)
 check(#s.orders==0,'same-clock target visibility loss cannot borrow the planner result')
end
do
 local s=fixture();s.creep.loc=s.env.Vector(500,0,128)
 local point,d=s:plan();s:consume(point,d)
 check(point.x==385 and #s.orders==1 and s.orders[1][2]==point and not d.evaluated.resourceStage,
  'an ordinary short hold keeps its exact original endpoint and old path')
 s=fixture();s.core=false
 local point=s:plan();check(point==nil and #s.orders==0,'this migration does not stage unsupported ranged or melee supports')
 s=fixture()
 local point,d=s.j.GetLaneCreepApproach(s.bot,s.lane,s.creeps,nil,s.enemies,true,'lane-last-hit')
 check(point and point.x<1 and not d.evaluated.resourceStage
  and d.attempts[1].reason=='full-action-horizon' and #s.orders==0,
  'actual last-hit approach keeps its complete horizon and receives no setup route substitution')
 s=fixture();s.bot.range=600
 local goal=s.env.Vector(2000,0,128)
 local point,stage=s.j.GetLaneCreepResourceStage(s.bot,s.lane,s.creep,goal,'lane-setup')
 check(point==goal and stage==nil,'ranged cores keep their existing setup scope')
end
print('PASS real setup resource stages '..checks..' checks')
