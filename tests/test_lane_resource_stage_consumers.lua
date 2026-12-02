-- Actual main-Lane fallback and qualification, not a permissive Move stub.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a');f:close();return s
end
local function section(s,a,b)
    local first=assert(s:find(a,1,true));local last=assert(s:find(b,first,true));return s:sub(first,last-1)
end
local previous=read('tests/test_lane_creep_approach.lua')
local stop=assert(previous:find("run('actual old visible-plus-LastSeen",1,true))
local base=assert(loadstring(previous:sub(1,stop-1)..'\nreturn fixture'))()
local lane=read('bots/mode_laning_generic.lua')
local executor=section(lane,'local function LaneCreepApproachEnabled(', 'local function TryBlockedSideLaneReplan(')
local fallback=section(lane,'local function TryLaneCreepApproachFallback(', 'local laneTierOne =')
local checks=0
local function check(value,why) checks=checks+1;assert(value,why) end
local function fixture()
    local s=base();s.j.Customize.TestSideLaneResourceStages=true
    s.creep.loc=s.env.Vector(900,0,0);s.goal=s.env.Vector(900,0,0)
    s.env.bot=s.bot;s.env.botAssignedLane=s.lane;s.env.nInRangeEnemy=s.enemies
    s.j.GetSideLaneFallbackStep=function() return nil end
    s.env.SideTowerSafety={PlanLaneFront=function() return s.goal,'original-candidate' end}
    s.env.TraceSideTowerApproach=function() end
    s.env.TraceLaneDecision=function() end
    s.run=setfenv(assert(loadstring(executor..'\n'..fallback..'\nreturn TryLaneCreepApproachFallback')),s.env)()
    return s
end
local function run(s)
    return s.run(nil,nil,s.lane,s.creeps,nil,s.enemies,s.goal,nil)
end

do
    local s=fixture();local consumed,issued=run(s)
    check(consumed and issued and #s.orders==1,'R186-shaped far fallback must produce a requalified actual bounded Move instead of whole-horizon idle')
    local p=s.orders[1][2]
    check(p~=s.goal and p.x>0 and p.x<900 and p.y==0,'only the stage point is sent, never the original unreviewed far goal')
    local order=s.bot.ohaLaneCreepApproachLastOrder
    check(order.nativePoint==p and order.requested.x==s.goal.x and order.requested.y==s.goal.y,
        'the actual native stage and original intent are both retained by the existing order')
    check(order.expires-order.issuedAt<=2.5 and order.waveSnapshot.x==900,'original actual-segment deadline/real resource remain bounded')
    check(s.calls.threat>0 and s.lastSeconds<=2.5,'stage has fresh nonzero visible budgets, not a clipped certificate for the far endpoint')
    local expiry=order.expires
    s.bot.loc=s.env.Vector(p.x/2,0,0)
    local d=s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.creep,p,nil,s.enemies,'lane-fallback',order)
    check(d.allow and order.expires==expiry and #s.orders==1,'safe actual continuation neither renews the old deadline nor creates another order')
    s.harm=500;d=s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.creep,p,nil,s.enemies,'lane-fallback',order)
    check(not d.allow and d.reason=='damage-budget' and #s.orders==1,'same-clock fresh danger revokes stage continuation')
end
do
    local s=fixture();s.j.Customize.TestSideLaneResourceStages=false
    local consumed,issued,d=run(s)
    check(consumed and not issued and #s.orders==0 and d.reason=='full-action-horizon','paired switch off retains the real old whole-point rejection')
end
for _,kind in ipairs({'unknown','damage','paired','cast','hidden-target'}) do
    local s=fixture()
    if kind=='unknown' then s.unknownAt=function() return true end end
    if kind=='damage' then s.harm=500 end
    if kind=='paired' then s.control=true;s.harm=150 end
    if kind=='cast' then s.bot.using=true end
    if kind=='hidden-target' then s.creep.hidden=true end
    local _,issued=run(s)
    check(not issued and #s.orders==0,'a proposed bounded stage cannot bypass '..kind..' qualification')
    check(s.bot.ohaLaneCreepApproachLastOrder==nil,'rejected/protected stage creates no new receipt')
end
do
    local s=fixture();s.goal=s.env.Vector(300,0,0)
    local _,issued=run(s)
    check(issued and #s.orders==1 and s.orders[1][2]==s.goal,'a short original fallback keeps its native endpoint reference')
    s=fixture();s.core=false
    local _,auxIssued=run(s)
    check(not auxIssued and #s.orders==0,'this migration does not silently stage an auxiliary far goal')
    s=fixture();s.goal=s.env.Vector(-900,0,0)
    local _,wrong=run(s)
    check(not wrong and #s.orders==0,'bounded geometry pointing away from the actual resource is not a new movement authority')
end

print('PASS lane resource stage consumers '..checks..' checks')
