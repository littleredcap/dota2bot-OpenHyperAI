-- Production qualifier/Issue/ownership; no offline test claims native movement.
local function read(p)local f=assert(io.open(p,'rb'));local s=f:read('*a');f:close();return s end
local function part(s,a,b)local i=assert(s:find(a,1,true));return s:sub(i,assert(s:find(b,i,true))-1)end
local old=read('tests/test_lane_creep_approach.lua')
local base=assert(loadstring(old:sub(1,assert(old:find("run('actual old visible-plus-LastSeen",1,true))-1)..'\nreturn fixture'))()
local executor=part(read('bots/mode_laning_generic.lua'),'local function LaneCreepApproachEnabled(', 'local function TryBlockedSideLaneReplan(')
local checks=0;local function check(v,m)checks=checks+1;assert(v,m)end
local function fixture()
 local s=base();s.now=55;s.goal=s.env.Vector(142,0,128);s.bot.loc=s.env.Vector(0,0,128)
 s.env.bot=s.bot;s.env.botAssignedLane=s.lane;s.env.nInRangeEnemy=s.enemies
 s.env.BOT_ACTION_TYPE_MOVE_TO_DIRECTLY=3
 s.j.Customize.TestSideLanePreciseResourceMove=true
 s.bot.GetBoundingRadius=function()return s.radius or 24 end
 s.bot.Action_MoveToLocation=function(_,point)s.orders[#s.orders+1]={'location',point};s.bot.action=1 end
 s.bot.Action_MoveDirectly=function(_,point)s.orders[#s.orders+1]={'direct',point};s.bot.action=3 end
 s.bot.Action_ClearActions=function()s.orders[#s.orders+1]={'clear'};s.bot.action=1 end
 s.issue,s.stop=setfenv(assert(loadstring(executor..'\nreturn IssueQualifiedLaneCreepMove,StopOwnedLaneCreepMove')),s.env)()
 return s
end
do
 local s=fixture();local ok=s.issue(s.goal,s.creep,nil,s.enemies,'lane-fallback')
 check(ok and #s.orders==1 and s.orders[1][1]=='direct' and s.orders[1][2]==s.goal,
  'qualified original short endpoint uses one precise API through the actual Lane owner')
 local receipt=s.bot.ohaLaneCreepApproachLastOrder;local expires=receipt.expires
 check(receipt.nativePoint==s.goal and receipt.moveOwner.method=='Action_MoveDirectly','original native point and real method are retained')
 s.now=s.now+.1;s.issue(s.goal,s.creep,nil,s.enemies,'lane-fallback')
 check(#s.orders==1 and s.bot.ohaLaneCreepApproachLastOrder==receipt and receipt.expires==expires,
  'fresh same-point direct continuation does not resubmit or renew the deadline')
 s.harm=500;s.stop(nil,s.enemies)
 check(#s.orders==2 and s.orders[2][1]=='clear' and not s.bot.ohaLaneCreepApproachLastOrder,
  'new danger can cancel the exact owned precise move')
end
for _,why in ipairs({'off','mid','support','last-hit','long','unknown-radius','side-blocked','middle-blocked','side-hidden','side-height','getter-error','unknown-action-enum','missing-precise-api'})do
 local s=fixture()
 if why=='off'then s.j.Customize.TestSideLanePreciseResourceMove=false end
 if why=='mid'then s.lane=s.env.LANE_MID;s.env.botAssignedLane=s.lane end
 if why=='support'then s.core=false;s.bot.range=600 end
 if why=='long'then s.goal=s.env.Vector(300,0,128)end
 if why=='unknown-radius'then s.radius=0 end
 if why=='side-blocked'then s.blockedAt=function(p)return p.y~=0 end end
 if why=='middle-blocked'then s.blockedAt=function(p)return p.y>0 and p.x>35 and p.x<60 end end
 if why=='side-hidden'then s.unknownAt=function(p)return p.y~=0 end end
 if why=='side-height'then s.env.GetHeightLevel=function(p)return p.y~=0 and 1 or 0 end end
 if why=='getter-error'then s.bot.GetBoundingRadius=function()error('fixture radius unavailable')end end
 if why=='unknown-action-enum'then s.env.BOT_ACTION_TYPE_MOVE_TO_DIRECTLY=nil end
 if why=='missing-precise-api'then s.bot.Action_MoveDirectly=nil end
 local purpose=why=='last-hit'and'lane-last-hit'or'lane-fallback'
 local before=#s.orders;s.issue(s.goal,s.creep,nil,s.enemies,purpose)
 check(#s.orders==before+1 and s.orders[#s.orders][1]=='location',why..' keeps the original execution method')
end
for _,why in ipairs({'damage','recent','cast','hidden'})do
 local s=fixture()
 if why=='damage'then s.harm=500 end
 if why=='recent'then s.recentIDs={99}end
 if why=='cast'then s.bot.using=true end
 if why=='hidden'then s.creep.hidden=true end
 s.issue(s.goal,s.creep,nil,s.enemies,'lane-fallback')
 check(#s.orders==0,why..' still rejects the actual move before a precise method can be selected')
end
for _,why in ipairs({'risk-during-corridor','visibility-during-corridor'})do
 local s=fixture()
 if why=='risk-during-corridor'then
  s.bot.GetBoundingRadius=function()s.harm=500;return 24 end
 else
  local original=s.env.IsLocationVisible
  s.env.IsLocationVisible=function(at)if at.y~=0 then s.creep.hidden=true end;return original(at)end
 end
 s.issue(s.goal,s.creep,nil,s.enemies,'lane-fallback')
 check(#s.orders==0,why..' must pass a final fresh risk and target check after added observations')
end
do
 local s=fixture();s.issue(s.goal,s.creep,nil,s.enemies,'lane-fallback');local old=s.bot.ohaLaneCreepApproachLastOrder
 s.j.IssueOwnedAction(s.bot,'new-owner','Action_MoveDirectly',s.env.Vector(0,100,128));s.bot.ohaLaneCreepApproachLastOrder=old
 s.harm=500;s.stop(nil,s.enemies)
 check(#s.orders==2 and s.orders[2][1]=='direct','old resource authority cannot cancel another owner precise movement')
end
do
 local s=fixture();s.issue(s.goal,s.creep,nil,s.enemies,'lane-fallback')
 local first=s.bot.ohaLaneCreepApproachLastOrder;s.now=s.now+.1;s.goal=s.env.Vector(146,0,128)
 s.issue(s.goal,s.creep,nil,s.enemies,'lane-fallback')
 check(#s.orders==2 and s.bot.ohaLaneCreepApproachLastOrder~=first
  and s.bot.ohaLaneCreepApproachLastOrder.nativePoint==s.goal,'a changed actual endpoint needs its own fresh submission')
 s=fixture();s.issue(s.goal,s.creep,nil,s.enemies,'lane-fallback');s.bot.action=2;s.harm=500
 s.stop(nil,s.enemies)
 check(#s.orders==1,'a different native movement type cannot be cancelled using the old precise receipt')
end
do
 local model=assert(loadfile('bots/FunLib/lane_creep_approach.lua'))()
 for _,radius in ipairs({8,16,24,48})do
  local origin,goal={x=7000,y=-5000,z=128},{x=7000+radius*6,y=-5000+radius*2,z=0}
  local points=model.PreciseCorridor(origin,goal,radius)
  check(points and #points<=30 and points[#points-2].x==goal.x and points[#points-2].y==goal.y,
   'bounded corridor checks the actual endpoint and its sides without enlarging the resource goal')
 end
 for _,radius in ipairs({0,-1,math.huge,0/0,'24'})do
  check(model.PreciseCorridor({x=0,y=0},{x=142,y=0},radius)==nil,'unknown hull never permits a precision route')
 end
 check(model.PreciseCorridor({x=0,y=0},{x=1000,y=0},24)==nil,'a long path does not expand the bounded query budget')
end
print('PASS lane precise resource move '..checks..' checks; native execution remains a client acceptance')
