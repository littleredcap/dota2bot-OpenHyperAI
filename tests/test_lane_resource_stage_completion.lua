-- Multiple real planner/consumer ticks. Explicit danger fixtures reproduce
-- the structural replacement, not R203's unrecorded old-endpoint danger map.
local function read(p)local f=assert(io.open(p,'rb'));local s=f:read('*a');f:close();return s end
local function part(s,a,b)local i=assert(s:find(a,1,true));return s:sub(i,assert(s:find(b,i,true))-1)end
local src=read('tests/test_lane_creep_approach.lua')
local base=assert(loadstring(src:sub(1,assert(src:find("run('actual old visible-plus-LastSeen",1,true))-1)..'\nreturn fixture'))()
local mode=read('bots/mode_laning_generic.lua')
local executor=part(mode,'local function LaneCreepApproachEnabled(', 'local function TryBlockedSideLaneReplan(')
local fallback=part(mode,'local function TryLaneCreepApproachFallback(', 'local laneTierOne =')
local entry=part(mode,'local function ThinkLane()', '\t-- A selected-mode Think may lag arbitration.')
local hold=part(read('bots/FunLib/jmz_func.lua'),'function J.HoldLaningAttack(', 'local function GetLaneAttackers(')
local valid=part(read('bots/FunLib/jmz_func.lua'),'function J.IsValid( nTarget )', 'function J.IsValidTarget(')
local checks=0;local function check(v,m)checks=checks+1;assert(v,m)end
local function fixture()
 local s=base();s.now=33;s.j.Customize.TestSideLaneResourceStages=true
 s.j.Customize.TestSideLanePreciseResourceMove=true
 s.bot.loc=s.env.Vector(0,0,128);s.creep.loc=s.env.Vector(900,0,128)
 s.allied[1].loc=s.env.Vector(600,20,128);s.allied[2].loc=s.env.Vector(700,-20,128)
 s.enemies[1].loc=s.env.Vector(800,150,128);s.enemies[2].loc=s.env.Vector(800,-150,128)
 s.enemies[2].range=600;s.control=true
 s.harmAt=function(at)return at.x>600 and 500 or 20 end
 s.bot.GetCurrentMovementSpeed=function()return 310 end
 s.bot.GetBoundingRadius=function()return 24 end
 s.bot.NumQueuedActions=function()return s.queue or 0 end
 s.bot.Action_MoveDirectly=function(_,p)s.bot.action=3;s.orders[#s.orders+1]={'direct',p}end
 s.bot.Action_ClearActions=function()s.bot.action=1;s.orders[#s.orders+1]={'clear'}end
 local function validity(u)
  u.IsNull=function(self)return self.invalid==true end
  u.IsBuilding=function(self)return self.building==true end
  return u
 end
 validity(s.bot);validity(s.creep)
 for _,u in ipairs(s.allied)do validity(u)end;for _,u in ipairs(s.enemies)do validity(u)end
 local create=s.unit;s.unit=function(...)return validity(create(...))end
 s.env.BOT_ACTION_TYPE_IDLE=1;s.env.BOT_ACTION_TYPE_MOVE_TO_DIRECTLY=3
 s.env.bot=s.bot;s.env.botAssignedLane=s.lane;s.env.nInRangeEnemy=s.enemies
 s.j.GetSideLaneFallbackStep=function()return nil end
 s.env.SideTowerSafety={PlanLaneFront=function()return nil,'no-alternative'end}
 s.env.TraceSideTowerApproach=function()end;s.env.TraceLaneDecision=function()end
 s.bot.IsAlive=function()return true end
 s.j.CanNotUseAction=function()return false end
 s.run,s.retain,s.enter=setfenv(assert(loadstring(valid..'\n'..hold..'\n'..executor..'\n'..fallback..'\n'
  ..entry..'\nend\nreturn TryLaneCreepApproachFallback,TryContinueLaneResourceStage,ThinkLane')),s.env)()
 function s:plan()return self.j.GetLaneCreepApproach(self.bot,self.lane,self.creeps,nil,self.enemies,false,'lane-setup')end
 function s:consume(point,d)return self.run(point,d,self.lane,self.creeps,nil,self.enemies,point or self.env.Vector(785,0,128),nil)end
 function s:begin()
  local point,d=self:plan();local handled,issued=self:consume(point,d)
  check(handled and issued and #self.orders==1 and point.x>526 and point.x<527,'first real bounded setup is dispatched')
  self.old=self.bot.ohaLaneCreepApproachLastOrder;self.now=34;self.bot.loc=self.env.Vector(300,0,128)
  return self.old
 end
 return s
end
do
 local s=fixture();local old=s:begin();local expiry=old.expires
 local point,d=s:plan();check(d.candidateSource=='pressure-rear' and point.x<300,'real next planner rejects the farther hold and chooses a rear point')
 local before=s.calls.threat;local handled,issued=s:consume(point,d)
 check(handled and not issued and #s.orders==1 and s.bot.ohaLaneCreepApproachLastOrder==old,
  'a still-safe unfinished actual segment wins over replanning into pressure-rear')
 check(s.calls.threat>before and old.expires==expiry,'retention freshly evaluates risk without changing the original deadline')
 s.now=34.1;s.bot.loc=s.env.Vector(350,0,128);local point,d=s:plan();s:consume(point,d)
 check(#s.orders==1 and old.expires==expiry,'several real consumer ticks neither move the endpoint nor resubmit the order')
end
do
 local s=fixture();local old=s:begin();s.bot.loc=s.env.Vector(430,0,128);s.bot.action=1
 s:enter()
 check(s.bot.ohaLaneCreepApproachLastOrder==old,
  'the real Think entry must preserve an owned idle stage for the bounded correction consumer')
 local point,d=s:plan();local handled,issued=s:consume(point,d)
 local nextOrder=s.bot.ohaLaneCreepApproachLastOrder
 check(handled and issued and #s.orders==2 and s.orders[2][1]=='direct'and s.orders[2][2]==old.nativePoint,
  'an owned native idle gets only the freshly qualified original endpoint correction')
 check(nextOrder~=old and nextOrder.expires==old.expires and nextOrder.stageStartedAt==old.stageStartedAt,
  'the real correction acquires its own API identity but never renews the original stage deadline')
 s.now=34.1;s.bot.loc=s.env.Vector(465,0,128);s:enter()
 check(s.bot.ohaLaneCreepApproachLastOrder==nextOrder,'the real Think entry recognizes its own direct movement')
 local point,d=s:plan();s:consume(point,d)
 check(#s.orders==2 and s.bot.ohaLaneCreepApproachLastOrder==nextOrder,
  'a freshly safe direct correction completes its original segment without replanning or another command')
end
do
 local s=fixture();local old=s:begin();s.bot.action=1;s.queue=1;s:enter()
 check(not s.bot.ohaLaneCreepApproachLastOrder and #s.orders==1,
  'an owned idle stage cannot take the entry back from necessary queued work')
 s=fixture();old=s:begin();s.bot.action=3;s:enter()
 check(not s.bot.ohaLaneCreepApproachLastOrder and #s.orders==1,
  'an unrelated direct movement does not inherit the old MoveToLocation stage')
end
for _,why in ipairs({'unsafe-old-point','unknown-old-path','new-target','arrived','contact','expired','off','cast','teleport','windup','new-target-windup','hidden','dead','new-owner','native-type-change','mode-changed','insufficient-time'})do
 local s=fixture();local old=s:begin()
 if why=='unsafe-old-point'then s.harmAt=function(at)return at.x>400 and 500 or 20 end end
 if why=='unknown-old-path'then s.unknownAt=function(at)return at.x>400 and at.x<550 end end
 if why=='new-target'then
  local u=s.unit('new-wave-creep',800,0);u.creep=true;u.name=s.creep.name;s.creeps={u};s.creep=u
 end
 if why=='arrived'then s.bot.loc=old.nativePoint end
 if why=='contact'then s.bot.loc=s.env.Vector(780,0,128);s.harmAt=function()return 20 end end
 if why=='expired'then s.now=old.expires+.01 end
 if why=='off'then s.j.Customize.TestSideLaneResourceStages=false end
 if why=='cast'then s.bot.using=true end
 if why=='teleport'then s.bot.mods.modifier_teleporting=true end
 if why=='windup'or why=='new-target-windup'then
  local attack=s.creep
  if why=='new-target-windup'then
   attack=s.unit('native-attack-creep',800,0);attack.creep=true;attack.name=s.creep.name
   s.creep.dead=true;s.creeps={attack}
  end
  s.bot.loc=s.env.Vector(800,0,128);s.bot.target=attack;s.bot.attacking=true
  s.bot.ohaLaningAttackTarget=attack;s.bot.ohaLaningAttackPreviousShot=s.bot:GetLastAttackTime()
 end
 if why=='hidden'then s.creep.hidden=true;s.creep.GetLocation=function()error('hidden creep position must not be read')end end
 if why=='dead'then s.creep.dead=true end
 if why=='new-owner'then
  s.j.IssueOwnedAction(s.bot,'new-owner','Action_MoveToLocation',s.env.Vector(0,100,128));s.bot.ohaLaneCreepApproachLastOrder=old
 end
 if why=='native-type-change'then s.bot.action=3 end
 if why=='mode-changed'then s.bot.mode=4 end
 if why=='insufficient-time'then s.now=old.expires-.1;s.bot.loc=s.env.Vector(430,0,128);s.bot.action=1 end
 if why=='off'or why=='new-owner'or why=='native-type-change'or why=='mode-changed'then
  local count=#s.orders;local consumed=s.retain(s.creep,nil,s.enemies)
  check(not consumed and #s.orders==count,why..' cannot preserve or cancel a different stage/authority')
 else
  local point,d=s:plan();s:consume(point,d)
  check(s.bot.ohaLaneCreepApproachLastOrder~=old,why..' must release the unfinished old stage')
  if why=='cast'or why=='teleport'or why=='windup'or why=='new-target-windup'then
   check(#s.orders==1,why..' receives no resource move/clear')
  elseif why=='unsafe-old-point'or why=='unknown-old-path'then
   check(s.orders[#s.orders][2]~=old.nativePoint,'invalid old endpoint is not kept while the new rear can be evaluated')
  elseif why=='insufficient-time'then
   check(not s.bot.ohaLaneCreepApproachLastOrder or s.bot.ohaLaneCreepApproachLastOrder.nativePoint~=old.nativePoint,
    'a late native correction cannot expand the original action budget')
  end
 end
end
do
 local s=fixture();local old=s:begin();s.creep.hidden=true;s.queue=1
 local point,d=s:plan();local handled,issued=s:consume(point,d)
 check(handled and not issued and #s.orders==1 and s.bot.ohaLaneCreepApproachLastOrder==old,
  'queued necessary action is preserved while invalid stage cancellation waits without renewing its deadline')
 s.queue=0;local point,d=s:plan();s:consume(point,d)
 check(#s.orders==2 and s.orders[2][1]=='clear' and not s.bot.ohaLaneCreepApproachLastOrder,
  'the exact obsolete move can be cancelled after its queue is released')
end
do
 local s=fixture();local old=s:begin();s.bot.loc=s.env.Vector(430,0,128);s.bot.action=1
 local point,d=s:plan();s:consume(point,d)
 local corrected=s.bot.ohaLaneCreepApproachLastOrder;s.now=34.1;s.bot.action=1
 local point,d=s:plan();s:consume(point,d)
 local direct=0;for _,x in ipairs(s.orders)do if x[1]=='direct'then direct=direct+1 end end
 check(direct==1 and s.bot.ohaLaneCreepApproachLastOrder~=corrected,
  'an idle precise correction is released rather than retried as a fresh lease')
end
do
 local s=fixture();s:begin();local replaced=false
 s.harmAt=function()
  if not replaced then replaced=true;s.j.IssueOwnedAction(s.bot,'during-query','Action_MoveToLocation',s.env.Vector(0,100,128))end
  return 20
 end
 local kept=s.retain(s.creep,nil,s.enemies)
 check(not kept and #s.orders==2 and s.orders[2][2].y==100,
  'same-clock ownership change during fresh risk cannot regain the old stage or cancel the new owner')
end
do
 local s=fixture();s:begin();s.bot.GetCurrentMovementSpeed=function()return 0/0 end
 local kept=s.retain(s.creep,nil,s.enemies)
 check(not kept and #s.orders==2 and s.orders[2][1]=='clear',
  'unknown movement speed cannot be converted by the minimum-window floor into a valid old-stage budget')
end
print('PASS real lane resource stage completion '..checks..' checks')
