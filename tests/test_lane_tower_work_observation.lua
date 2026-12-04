local function read(path)
 local f=assert(io.open(path));local s=f:read('*a');f:close();return s
end
local mode=read('bots/mode_laning_generic.lua')
local strategy=read('bots/FunLib/jmz_func.lua')
local function part(text,first,nextMarker)
 local a=assert(text:find(first,1,true));return text:sub(a,assert(text:find(nextMarker,a,true))-1)
end
local localStart=mode:find('local function TryTowerLocalLastHit(',1,true)
local localHit=localStart and part(mode,'local function TryTowerLocalLastHit(', 'local function IssueTowerWaveMove(') or ''
local start=assert(mode:find('\t\tlocal towerHoldDistance =',1,true))
local finish=assert(mode:find('\t\treturn\n\tend\n\tlocal attackTarget',start,true))
local fallback=mode:sub(start,finish-1)
local checks=0
local function check(v,message) checks=checks+1;assert(v,message) end
local function fixture(on,travel,current)
 local s={now=163,prints={},orders={},queries=0,private=0}
 local hold={x=4563,y=-6375};local origin={x=4563+travel,y=-6375}
 local tower={GetLocation=function() return {x=4860,y=-6379} end}
 local visible={}
 function visible:CanBeSeen() return true end
 function visible:IsNull() return false end
 function visible:GetLocation() return {x=5400,y=-5770} end
 function visible:GetUnitName() return 'npc_dota_creep_badguys_flagbearer' end
 function visible:GetHealth() return 190 end
 local hidden={CanBeSeen=function() return false end}
 local function private() s.private=s.private+1;error('hidden wave state must not be read') end
 hidden.IsNull,hidden.GetLocation,hidden.GetUnitName,hidden.GetHealth=private,private,private,private
 s.units={visible,hidden}
 local bot={ohaLaneModeAction={}}
 function bot:GetLocation() return origin end
 function bot:GetAssignedLane() return s.lane or 3 end
 function bot:GetNearbyLaneCreeps(radius,enemy)
  check(radius==1600 and enemy==true,'diagnostic uses one explicitly bounded opposing-wave snapshot')
  s.queries=s.queries+1;return s.units
 end
 function bot:IsAlive() return true end
 function bot:IsIllusion() return false end
 function bot:GetPlayerID() return 4 end
 function bot:GetUnitName() return 'npc_dota_hero_fixture' end
 function bot:GetActiveMode() return 1 end
 function bot:GetActiveModeDesire() return .902 end
 function bot:GetCurrentActionType() return 1 end
 function bot:NumQueuedActions() return 0 end
 local cfg={TraceEngineDispatch=on,TraceSideLaneExit=on}
 local env=setmetatable({DotaTime=function() return s.now end,LANE_TOP=1,LANE_BOT=3,
  print=function(line) s.prints[#s.prints+1]=line end}, {__index=_G})
 local probe=setfenv(assert(loadstring(read('bots/FunLib/engine_probe.lua'))),env)()
 local jj={Customize=cfg,IsValid=function(unit) return unit~=nil end}
 jj.SubmitLaneMove=function(_,point,owner) s.orders[#s.orders+1]={'move',point,owner};return 'order' end
 jj.CancelOwnedAction=function(_,order) s.orders[#s.orders+1]={'cancel',order} end
 env.J,env.bot,env.hold,env.holdTower=jj,bot,hold,tower
 env.wave,env.towerWave={},{}
 env.covered,env.coveredRecovery,env.underPressure=false,nil,false
 env.creep,env.approach,env.reserve=nil,false,false
 env.current=current and visible or nil
 env.GetUnitToLocationDistance=function() return travel end
 env.GetScriptDirectory=function() return 'bots' end
 env.require=function(name) check(name=='bots/FunLib/engine_probe','original selected Lane calls only the diagnostics module');return probe end
 env.TraceLaneDecision=function() error('no recovery override expected') end
 s.run=setfenv(assert(loadstring('return function() '..fallback..' end')),env)()
 s.bot,s.probe,s.cfg,s.env,s.hold,s.visible=bot,probe,cfg,env,hold,visible
 return s
end
for _,case in ipairs({{0,false,'idle'},{300,false,'move'},{0,true,'cancel'}}) do
 local off=fixture(false,case[1],case[2]);off.run()
 local on=fixture(true,case[1],case[2]);on.run()
 check(#off.orders==#on.orders,'observation preserves the actual old '..case[3]..' action count')
 if case[3]=='move' then
  check(on.orders[1][1]=='move' and on.orders[1][2]==on.hold and on.orders[1][3]=='hold-tower',
   'original executor and exact hold point remain the only movement authority')
 elseif case[3]=='cancel' then check(on.orders[1][1]=='cancel','original owned cancellation is preserved') end
 check(off.queries==0 and #off.prints==0,'disabled diagnostics have zero extra API reads')
 check(on.queries==1 and on.private==0,'one visible snapshot never reads private hidden state')
 check(#on.prints==1 and on.prints[1]:find('[OHA engine]',1,true)
  and on.prints[1]:find('scope=observed-snapshot-not-planner-or-command',1,true),
  'production prefix records the actual fallback without claiming a new order')
 check(on.prints[1]:find('raw=0 filtered=0',1,true)
  and on.prints[1]:find('visible=1 unobserved=1',1,true)
  and on.prints[1]:find('raw=false,filtered=false',1,true),
  'an observed wave outside the original working set stays distinct from no visible resource')
end
do
 local s=fixture(true,0,false);s.run();s.now=s.now+.2;s.run()
 check(s.queries==1 and #s.prints==1,'steady fallback is sampled at the fixed bounded interval')
 s.now=s.now+1.5;s.run()
 check(s.queries==2 and #s.prints==2,'a later snapshot can show the next wave')
 check(not s.bot.ohaLaneSupply and not s.bot.ohaSupportAdvanceReceipt and #s.orders==0,
  'diagnostic creates no supply task, support admission, move or new work owner')
end
for _,kind in ipairs({'before-horn','after-cutoff','mid','partial-config'}) do
 local s=fixture(true,0,false)
 if kind=='before-horn' then s.now=-1 elseif kind=='after-cutoff' then s.now=600
 elseif kind=='mid' then s.lane=2 else s.cfg.TraceSideLaneExit=false end
 s.run();check(s.queries==0 and #s.prints==0 and #s.orders==0,kind..' does not enter side-lane diagnostics')
end
do
 local s=fixture(true,0,false);s.units={}
 for i=1,12 do s.units[i]=s.visible end
 s.run();check(s.prints[1]:find('visible=8',1,true),'visible output is capped instead of growing with the wave')
end
do
 -- R203 SS at 3:19.97. The final approach risk is a separate fixture.
 local s=fixture(false,5,false)
 local creep, outside, hidden=s.visible,{},s.units[2]
 function creep:GetLocation() return {x=5459.89,y=-5921.37} end
 function outside:CanBeSeen() return true end
 function outside:GetLocation() return {x=5560,y=-5750} end
 function s.env.bot:GetNearbyLaneCreeps(radius,enemy)
  if enemy and radius==1600 then return {outside,hidden,creep} end
  return {}
 end
 local j=s.env.J
 j.IsValid=function(u)return u~=nil end;j.CanBeAttacked=function()return true end
 j.GetHP=function()return .9 end
 j.IsInRange=function(u,v,r)
  local a,b=u:GetLocation(),v:GetLocation();return (a.x-b.x)^2+(a.y-b.y)^2<=r*r
 end
 j.GetEnemiesNearLoc=function()return{}end;j.GetLastSeenEnemiesNearLoc=j.GetEnemiesNearLoc
 setfenv(assert(loadstring(part(strategy,'function J.GetTowerCoveredLaneCreeps(', '-- When one side laner'))),s.env)()
 local wave,_,extended=j.GetTowerCoveredLaneCreeps(s.bot,s.env.holdTower,{}, {}, true)
 check(extended and #wave==1 and wave[1]==creep and s.private==0,
  'a live visible unit in the original tower work radius is considered even outside the actor search')
 local legacy=j.GetTowerCoveredLaneCreeps(s.bot,s.env.holdTower,{}, {}, false)
 check(#legacy==0,'the old working set remains available when the scoped consumer is off')
end
do
 local s=fixture(false,310,false);local bot,j=s.bot,s.env.J
 local shot={GetTeam=function()return 3 end};bot.ohaLaningAttackTarget=shot
 bot.GetTeam=function()return 2 end;bot.GetAttackTarget=function()return nil end
 bot.GetNearbyLaneCreeps=function()return{}end
 j.HasPendingLaningLastHit=function()return true end
 j.GetTowerCoveredLaneCreeps=function()return {},false end
 j.IsInRange=function()return false end;j.GetSideLaneCoverAttack=function()end
 s.env.GetTower=function()return s.env.holdTower end
 s.env.laneTierOne={[3]=3};s.env.LaneCreepApproachEnabled=function()return true end
 j.IsFinishingLaningAttack=function()return false end
 s.env.AdjustedHold={x=0,y=0}
 j.AdjustLocationWithOffsetTowardsFountain=function()return s.env.AdjustedHold end
 bot.GetNearbyTowers=function()return{}end
 local holdBlock=part(mode,'\tif holdTower ~= nil then','\tlocal attackTarget = bot:GetAttackTarget()')
 setfenv(assert(loadstring(holdBlock)),s.env)()
 check(#s.orders==0,'guarding a tower must not replace a still-pending own last hit omitted by the tower wave filter')
end
for _,kind in ipairs({'qualified','blocked','supply','recovery','not-assigned-tower'}) do
 local s=fixture(false,5,false);local bot,j=s.bot,s.env.J
 local creep=s.visible
 local function distance(a,b)return ((a.x-b.x)^2+(a.y-b.y)^2)^0.5 end
 function creep:GetLocation() return {x=5459.89,y=-5921.37} end
 function bot:GetNearbyLaneCreeps(radius,enemy)
  if enemy and radius==1600 then s.queries=s.queries+1;return {creep} end
  return {}
 end
 bot.GetTeam=function()return 2 end;bot.GetAttackTarget=function()return nil end
 bot.GetAttackRange=function()return 400 end;bot.GetHealth=function()return 700 end
 bot.WasRecentlyDamagedByAnyHero=function()return false end;bot.GetNearbyTowers=function()return{}end
 j.IsInRange=function(a,b,r)return distance(a:GetLocation(),b:GetLocation())<=r end
 j.GetHP=function()return .84 end;j.CanBeAttacked=function()return true end
 j.GetLaningAttackDamage=function()return 70 end
 j.VectorTowards=function(a,b,len)
  local scale=len/distance(a,b);return {x=a.x+(b.x-a.x)*scale,y=a.y+(b.y-a.y)*scale}
 end
 j.GetVisibleThreatAt=function()return 0 end
 j.AdjustLocationWithOffsetTowardsFountain=function()return s.hold end
 j.GetEnemiesNearLoc=function()return{}end;j.GetLastSeenEnemiesNearLoc=j.GetEnemiesNearLoc
 for _,func in ipairs({'HasPendingLaningLastHit','GetLaningLastHitTarget','IsFinishingLaningAttack',
  'GetLaningTowerJointHit','TryClearTowerSiege','GetTowerRangedPrepareStep','GetLaningDenyTarget',
  'GetSideLaneCoverAttack','GetSideLanePressureTarget'}) do j[func]=function()end end
 local env=s.env
 env.holdReason=(kind=='supply' or kind=='recovery') and kind or nil
 env.nInRangeEnemy={{}};env.GetTower=function()return kind~='not-assigned-tower' and env.holdTower or {} end
 env.laneTierOne={[3]=3};env.LaneCreepApproachEnabled=function()return true end
 env.IsLocationVisible=function()return true end;env.IsLocationPassable=env.IsLocationVisible
 env.TraceLaneDecision=function()end;env.TraceSideTowerApproach=env.TraceLaneDecision;env.TraceLaneThinkResult=env.TraceLaneDecision
 env.GetUnitToLocationDistance=function(a,b)return distance(a:GetLocation(),b) end
 env.GetUnitToUnitDistance=function(a,b)return distance(a:GetLocation(),b:GetLocation()) end
 env.TrySideTowerResidentShot=function()return false end
 local qualified=0
 env.IssueQualifiedLaneCreepMove=function(actual,target,enemyTower,foes,purpose,onOrder)
  qualified=qualified+1
  check(target==creep and foes==env.nInRangeEnemy and purpose=='lane-fallback',
   'tower work reaches the existing exact-point resource checker')
  check(distance(bot:GetLocation(),actual)<=325.001 and env.GetUnitToLocationDistance(env.holdTower,actual)<=700,
   'the tower job uses the original bounded step, not a move to the distant creep')
  if kind=='blocked' then return false,{kind='decline'} end
  j.SubmitLaneMove(bot,actual,'checked-work');onOrder();return true
 end
 local work=part(strategy,'function J.GetTowerCoveredLaneCreeps(', '-- When one side laner')
 local move=part(mode,'local function IssueTowerWaveMove(', '-- This adapter qualifies')
 local selected=part(mode,'\tif holdTower ~= nil then','\tlocal attackTarget = bot:GetAttackTarget()')
 setfenv(assert(loadstring(work..'\n'..localHit..'\n'..move..'\n'..selected)),env)()
 local permitted=kind=='qualified' or kind=='blocked'
 check(s.queries==(permitted and 1 or 0) and qualified==(permitted and 1 or 0),
  'only optional work for the assigned tower evaluates a new visible candidate: '..kind)
 check(#s.orders==(kind=='qualified' and 1 or 0), 'a declined resource point may not fall through to a raw forward Move: '..kind)
end
print('PASS real tower fallback observation '..checks..' checks')
