-- Real production fixture and original Lane dispatcher: the near known route
-- must not be stranded by an unknown destination several seconds away.
local function read(path) local f=assert(io.open(path,'rb'));local x=f:read('*a');f:close();return x end
local source=read('tests/test_side_support_advance.lua')
local boundary=assert(source:find('-- Whole production adapter',1,true))
local fixture=assert(loadstring(source:sub(1,boundary-1)..'\nreturn fixture'))()
local lane=read('bots/mode_laning_generic.lua')
local from=assert(lane:find('local function IssueQualifiedSupportMove(',1,true))
local to=assert(lane:find('-- Returning to the lane is movement',from,true))
local moveCode=lane:sub(from,to-1)..'\nreturn IssueQualifiedSupportMove'
local count=0
local function check(x,why) count=count+1;assert(x,why) end
local function case()
 local s=fixture();s:sample();s.control=false;s.harm=0;s.enemies={}
 s.bot.loc=s.vector(1104.790,-4323.104)
 s.goal=s.vector(4859.866,-6379.263)
 local origin=s.bot.loc
 s.env.IsLocationVisible=function(point) return s.j.GetLocationToLocationDistance(origin,point)<=600 end
 s.env.bot=s.bot;s.env.nInRangeEnemy=s.enemies
 local jsrc=read('bots/FunLib/jmz_func.lua')
 local a=assert(jsrc:find('function J.HasPendingLaningLastHit(',1,true))
 local z=assert(jsrc:find('function J.HoldLaningAttack(',a,true))
 s.j.IsValid=function(u) return u~=nil end
 s.j.IsInRange=function(u,v,d) return s.j.GetLocationToLocationDistance(u.loc,v.loc)<=d end
 setfenv(assert(loadstring(jsrc:sub(a,z-1))),s.env)()
 a=lane:find('local function HasUnreleasedOpeningLaneShot(',1,true)
 if a then
  z=assert(lane:find('local function GetOpeningLaneDestination(',a,true))
  s.env.HasUnreleasedOpeningLaneShot=setfenv(assert(loadstring(lane:sub(a,z-1)..'\nreturn HasUnreleasedOpeningLaneShot')),s.env)()
 end
 s.orders={};s.bot.Action_MoveToLocation=function(_,point) s.orders[#s.orders+1]=point end
 s.move=setfenv(assert(loadstring(moveCode)),s.env)()
 return s
end
do
 local s=case()
 local d=s.j.GetSideSupportAdvanceDecision(s.bot,s.goal,s.enemies,nil,'opening-step')
 local issued=s.move(s.goal,'opening-step')
 print('real route decision='..tostring(d.kind)..' reason='..tostring(d.reason)..' issued='..tostring(issued)..' moves='..#s.orders)
 check(d.allow and d.dispatchPoint and d.intentGoal==s.goal,'R182 old whole-route rejection must become an explicit qualified near segment')
 check(s.j.GetLocationToLocationDistance(s.bot.loc,d.dispatchPoint)<=300*(2.5-.8),'real segment fits existing temporal budget')
 check(issued and #s.orders==1 and s.orders[1]~=s.goal,'original Lane must actually dispatch only the vetted segment')
 check(s.j.GetLocationToLocationDistance(s.bot.loc,s.orders[1])<=510,'cannot validate prefix then issue the far original goal')
 local receipt=s.bot.ohaSupportAdvanceReceipt
 check(receipt and receipt.point.x==s.orders[1].x and receipt.intentGoal.x==s.goal.x and receipt.intentGoal.y==s.goal.y,
  'post-order receipt distinguishes actual endpoint from intended goal')
end
print('PASS shared support route '..count..' checks')

-- Every explicit navigation purpose uses the same intent/dispatch distinction.
for _,name in ipairs({'opening-step','lane-return','return-bid','retreat-return','screen-return'}) do
 local s=case();local d=s.j.GetSideSupportAdvanceDecision(s.bot,s.goal,s.enemies,nil,name)
 check(d.allow and d.routeSegment and d.dispatchPoint~=s.goal and d.intentGoal==s.goal,'route purpose '..name..' qualifies its actual segment')
 check(s.bot.ohaSupportAdvanceReceipt==nil,'planning '..name..' never mints a dispatched receipt')
end
for _,name in ipairs({'side-pressure-step','ranged-trade-step','after-yield-step','side-duo-step','last-hit-position','deny-step','other'}) do
 local s=case();local d=s.j.GetSideSupportAdvanceDecision(s.bot,s.goal,s.enemies,nil,name)
 check(not d.allow and d.dispatchPoint==s.goal and not d.routeSegment,'distance cannot turn '..name..' into a route bypass')
end
-- Prefix unknown/blocked is a decline, not whole-goal impossibility or ABS.
do
 local s=case();s.env.IsLocationVisible=function() return false end
 local d=s.j.GetSideSupportAdvanceDecision(s.bot,s.goal,s.enemies,nil,'opening-step')
 check(not d.allow and d.reason=='route-segment-declined' and d.declineReason=='unobserved-or-blocked-route'
   and not d.knownUnsafe and d.fallback=='caller-fallback-not-yet-observed','unknown prefix reports an honest navigation decline')
 check(not s.move(s.goal,'opening-step') and #s.orders==0 and not s.bot.ohaSupportAdvanceReceipt,'unknown prefix cannot issue/fake receipt')
 local v=0;s=case();s.env.IsLocationPassable=function() return false end
 s.env.IsLocationVisible=function() v=v+1;return true end
 d=s.j.GetSideSupportAdvanceDecision(s.bot,s.goal,s.enemies,nil,'lane-return')
 local facts=s.bot.ohaSupportAdvanceLastQualification.path[1].routeChecks
 check(not d.allow and facts.passable==false and facts.visible==nil and v==0,'route subgate preserves original short circuit; no visibility query for logging')
 check(d.reason=='route-segment-declined','near obstacle is not a claim that the original goal has no lateral path')
end
-- Real recovered-return consumer must qualify before Until50/camp mutation.
do
 local s=case();s.env.IsLocationVisible=function() return false end
 s.j.HasPendingLaningLastHit=function() return false end
 s.j.GetSideLaneReturnPoint=function() return s.goal,true end
 local cancelled=0;s.env.LaneCamp={Cancel=function() cancelled=cancelled+1 end}
 s.env.TraceLaneDecision=function() end;s.env.TraceSideTowerApproach=function() end
 s.bot.ohaLaneCamp={kind='pull'}
 local a=assert(lane:find('local function TrySideLaneReturn(',1,true))
 local z=assert(lane:find('local function ThinkLane()',a,true))
 local code=lane:sub(from,to-1)..lane:sub(a,z-1)..'\nreturn TrySideLaneReturn'
 local run=setfenv(assert(loadstring(code)),s.env)()
 local ok,why=run(false,nil)
 check(not ok and why=='support-qualification' and not s.bot.ohaSideLaneReturnUntil and cancelled==0
   and #s.orders==0 and s.bot.ohaLaneCamp,'rejected recovered return cannot claim 50sec or cancel its old owner')
 s.env.IsLocationVisible=function(point) return s.j.GetLocationToLocationDistance(s.bot.loc,point)<=600 end
 check(run(false,nil) and #s.orders==1 and cancelled==1 and s.bot.ohaSideLaneReturnUntil,
   'qualified recovered return retains the original effects and actual single segment Move')
end
-- The original disarmed distant return keeps the same goal while dispatching
-- a real short segment. Core/pre-horn/disabled-pilot keep their legacy order.
do
 local s=case();s.bot.disarmed=true;s.goal=s.vector(s.bot.loc.x+11429,s.bot.loc.y)
 check(s.move(s.goal,'lane-return') and #s.orders==1 and s.orders[1]~=s.goal,'11429 disarmed navigation remains executable through a short actual Move')
 for _,kind in ipairs({'off','core','pre-horn'}) do
  s=case()
  if kind=='off' then s.j.Customize.TestSideSupportAdvance=false
  elseif kind=='pre-horn' then s.now=-20
  else local isCore=s.j.IsCore;s.j.IsCore=function(u) return u==s.bot or isCore(u) end end
  check(s.move(s.goal,'opening-step') and #s.orders==1 and s.orders[1]==s.goal
    and not s.bot.ohaSupportAdvanceReceipt,'legacy '..kind..' path stays paired and unchanged')
 end
end
-- Necessary cast plus a malformed native endpoint cannot be overwritten by a
-- route failure or a still-live exit receipt.
do
 local s=case();s.j.RecordSideSupportAdvance(s.bot,'support-yield',s.bot.loc,s.vector(s.bot.loc.x-200,s.bot.loc.y),'exit')
 local old=s.bot.ohaSupportAdvanceReceipt;s.bot.channel=true
 s.j.VectorTowards=function() return s.goal end
 local d=s.j.GetSideSupportAdvanceDecision(s.bot,s.goal,s.enemies,nil,'lane-return')
 check(d.kind=='protected' and s.bot.ohaSupportAdvanceReceipt==old,'native budget failure cannot override necessary channel protection')
 check(not s.move(s.goal,'lane-return') and #s.orders==0 and old.deadline==s.bot.ohaSupportAdvanceReceipt.deadline,'protected live exit keeps fixed point/deadline and emits no new order')
end
-- Approval cannot be used to dispatch a new goal/origin/clock without recheck.
do
 local s=case();local d=s.j.GetSideSupportAdvanceDecision(s.bot,s.goal,s.enemies,nil,'lane-return')
 s.env.IsLocationVisible=function() return false end;s.now=s.now+.1
 check(not s.move(s.goal,'lane-return',nil,d) and #s.orders==0,'stale clock qualification cannot authorize a new segment')
 s=case();d=s.j.GetSideSupportAdvanceDecision(s.bot,s.goal,s.enemies,nil,'lane-return')
 s.bot.loc=s.vector(s.bot.loc.x+20,s.bot.loc.y);s.env.IsLocationVisible=function() return false end
 check(not s.move(s.goal,'lane-return',nil,d) and #s.orders==0,'changed origin forces the actual route recheck')
 s=case();d=s.j.GetSideSupportAdvanceDecision(s.bot,s.goal,s.enemies,nil,'lane-return')
 s.goal=s.vector(s.goal.x+300,s.goal.y);s.env.IsLocationVisible=function() return false end
 check(not s.move(s.goal,'lane-return',nil,d) and #s.orders==0,'a changed goal cannot borrow the old approval')
end
print('PASS shared support route full boundaries '..count..' checks')

-- Real opening bid and selected Think consume the same shared interface. The
-- sentinel only proves control-flow fallthrough, not an actual fallback owner.
do
 local s=case();s.env.currentTime=s.now;s.env.botAssignedLane=3
 s.env.GetOpeningLaneDestination=function() return s.goal end
 local a=assert(lane:find('\tlocal opening, openingRune = GetOpeningLaneDestination',1,true))
 local z=assert(lane:find('\tif GetGameMode() == 23 then',a,true))
 local bid=setfenv(assert(loadstring('return function() '..lane:sub(a,z-1)..' return 7 end')),s.env)()
 check(bid()==.72 and #s.orders==0 and not s.bot.ohaSupportAdvanceReceipt,'actual GetDesire returns its old route bid without issuing or owning navigation')
 a=assert(lane:find('\tlocal opening, spot, screenGain = GetOpeningLaneDestination',1,true))
 z=assert(lane:find('\tlocal underPressure = J.IsLaningUnderPressure(bot, nInRangeEnemy, enemyTower)',a,true))
 s.env.supportExit=false;s.env.IssueQualifiedSupportMove=s.move
 local think=setfenv(assert(loadstring('return function() '..lane:sub(a,z-1)..' return 7 end')),s.env)()
 check(think()==nil and #s.orders==1 and s.orders[1]~=s.goal,'actual selected opening Think sends the same qualified near segment through the sole Move adapter')
 local originalGoal=s.bot.ohaSupportAdvanceReceipt.intentGoal.x
 getmetatable(s.goal).__index.x=s.goal.x+100
 check(s.bot.ohaSupportAdvanceReceipt.intentGoal.x==originalGoal,'later mutable proposal cannot rewrite the original intent receipt')
 local deadline=s.bot.ohaSupportAdvanceReceipt.deadline
 s.now=s.now+.1;s.j.GetSideSupportAdvanceDecision(s.bot,s.goal,s.enemies,nil,'opening-step')
 check(s.bot.ohaSupportAdvanceReceipt.deadline==deadline,'planning or a changed goal cannot renew the already-issued segment deadline')
 -- A first-segment decline keeps the old dispatcher fallthrough, honestly.
 s.env.IsLocationVisible=function() return false end
 local before=#s.orders
 check(bid()==7 and think()==7 and #s.orders==before,'decline falls through without a Move; sentinel does not certify fallback execution')
end
-- A dangerous candidate does not certify the current body as known unsafe.
do
 local s=case();local estimate=s.j.GetVisibleThreatAt;local origin=s.bot.loc
 s.j.GetVisibleThreatAt=function(bot,enemies,point,seconds,checkCC,burst,detail)
  local damage=s.j.GetLocationToLocationDistance(origin,point)>0 and 400 or 0
  return damage,false,0
 end
 local d=s.j.GetSideSupportAdvanceDecision(s.bot,s.goal,s.enemies,nil,'lane-return')
 check(not d.allow and not d.knownUnsafe and d.declineReason=='actor-damage-budget','unsafe prefix rejects that navigation without manufacturing mandatory current danger')
 check(not s.move(s.goal,'lane-return') and #s.orders==0 and not s.bot.ohaSupportAdvanceReceipt,'real prefix risk cannot issue movement or claim a trip')
end
-- The actual native endpoint must fit after coordinate rounding; this models
-- finite precision only, without assuming the game's navigation path is straight.
do
 local s=case();local towards=s.j.VectorTowards
 s.j.VectorTowards=function(origin,goal,distance)
  local point=towards(origin,goal,distance)
  return s.vector(tonumber(string.format('%.3f',point.x)),tonumber(string.format('%.3f',point.y)))
 end
 local d=s.j.GetSideSupportAdvanceDecision(s.bot,s.goal,s.enemies,nil,'opening-step')
 check(d.allow and s.j.GetLocationToLocationDistance(s.bot.loc,d.dispatchPoint)/300+.8<=2.5,
  'single-precision-style endpoint rounding cannot turn the exact budget into an infinite decline')
end
print('PASS shared support route consumer and numeric boundaries '..count..' checks')

-- Same-clock scalar pose matching is not a sufficient fresh safety approval.
-- Actual HP or a newly visible cast cue must be checked by the same planner.
do
 local s=case();s.enemies={s.foe};s.env.nInRangeEnemy=s.enemies;s.harm=50
 local old=s.j.GetSideSupportAdvanceDecision(s.bot,s.goal,s.enemies,nil,'lane-return')
 check(old.allow,'fresh-state fixture starts with a qualified route')
 s.bot.hp=100
 check(not s.move(s.goal,'lane-return',nil,old) and #s.orders==0,'same-clock HP drop cannot inherit the old route permit')
 s=case();s.enemies={s.foe};s.env.nInRangeEnemy=s.enemies;local old=s.j.GetSideSupportAdvanceDecision(s.bot,s.goal,s.enemies,nil,'lane-return')
 check(old.allow,'cue fixture starts with a qualified route')
 s.cue='windup'
 check(not s.move(s.goal,'lane-return',nil,old) and #s.orders==0,'same-clock newly visible control windup must veto the actual final order')
end
print('PASS shared support route final freshness '..count..' checks')

-- Opening navigation must not cancel a real, unreleased lane order. Extract
-- the original pending helper and actual opening dispatcher, not a pass stub.
do
 local function openingCase()
  local s=case();s.env.botAssignedLane=3;s.env.supportExit=false
  s.env.GetOpeningLaneDestination=function() return s.goal end
  s.env.IssueQualifiedSupportMove=s.move
  local jsrc=read('bots/FunLib/jmz_func.lua')
  local a=assert(jsrc:find('function J.HasPendingLaningLastHit(',1,true))
  local z=assert(jsrc:find('function J.HoldLaningAttack(',a,true))
  s.j.IsValid=function(u) return u~=nil end
  s.j.IsInRange=function(u,v,d) return s.j.GetLocationToLocationDistance(u.loc,v.loc)<=d end
  s.attacking=true;s.j.IsAttacking=function() return s.attacking end
  s.last=-10;s.bot.GetLastAttackTime=function() return s.last end
  setfenv(assert(loadstring(jsrc:sub(a,z-1))),s.env)()
  a=lane:find('local function HasUnreleasedOpeningLaneShot(',1,true)
  local helper=''
  if a then z=assert(lane:find('local function GetOpeningLaneDestination(',a,true));helper=lane:sub(a,z-1) end
  a=assert(lane:find('\tlocal opening, spot, screenGain = GetOpeningLaneDestination',1,true))
  z=assert(lane:find('\tlocal underPressure = J.IsLaningUnderPressure(bot, nInRangeEnemy, enemyTower)',a,true))
  s.think=setfenv(assert(loadstring(helper..'\nreturn function() '..lane:sub(a,z-1)..' return 7 end')),s.env)()
  local creep=s.unit(s.bot.loc.x+100,s.bot.loc.y);creep.IsCreep=function() return true end
  s.creep=creep;s.bot.target=creep;s.bot.ohaLaningAttackTarget=creep
  s.bot.ohaLaningAttackUntil=s.now+.5;s.bot.ohaLaningAttackPreviousShot=s.last;s.bot.ohaLaningAttackOrderedAt=s.now
  s.bot.Action_AttackUnit=function()end
  dofile('tests/helpers/action_owner.lua')(s.env,s.j)
  s.bot.ohaLaningAttackOrder=s.j.IssueOwnedAction(s.bot,'fixture-last-hit','Action_AttackUnit',creep,true)
  return s
 end
 local s=openingCase();s.think()
 check(#s.orders==0 and not s.bot.ohaSupportAdvanceReceipt,'actual opening cannot cancel a real pending last hit before its release')
 s.last=s.last+.1;s.think()
 check(#s.orders==1,'a released pending last hit permits the original opening move')
 for _,kind in ipairs({'laneShot','contactShot'}) do
  s=openingCase();s.bot.ohaLaningAttackTarget=nil;s.foe.loc=s.vector(s.bot.loc.x+100,s.bot.loc.y);s.bot.target=s.foe
  local order=s.j.IssueOwnedAction(s.bot,'fixture-trade','Action_AttackUnit',s.foe,true)
  s.env[kind]=kind=='laneShot' and {target=s.foe,previous=s.last,order=order} or {target=s.foe,attack=s.last,expires=s.now+.5,order=order}
  s.think();check(#s.orders==0,'unreleased active tracked '..kind..' retains its necessary shot')
  s.last=s.last+.1;s.think();check(#s.orders==1,'released '..kind..' is free to navigate even while still attacking')
  s=openingCase();s.bot.ohaLaningAttackTarget=nil;s.env[kind]=kind=='laneShot' and {target=s.foe,previous=s.last} or {target=s.foe,attack=s.last,expires=s.now+.5}
  s.think();check(#s.orders==1,'stale '..kind..' with a different actual target cannot stop navigation')
 end
 for _,mode in ipairs({'core','off','pre-horn','local'}) do
  s=openingCase()
  if mode=='core' then local core=s.j.IsCore;s.j.IsCore=function(u) return u==s.bot or core(u) end
  elseif mode=='off' then s.j.Customize.TestSideSupportAdvance=false
  elseif mode=='pre-horn' then s.now=-1
  else s.env.local_mode_laning_generic={} end
  s.think();check(#s.orders==1,'opening pending safeguard preserves legacy '..mode..' ordering')
 end
end
print('PASS shared support route opening release boundaries '..count..' checks')
