-- Production resource fallback, production short-yield qualifier and its single
-- executor. Historical geometry is replayed with explicit safety fixtures.
local function read(path)
    local file=assert(io.open(path,'rb'))
    local text=file:read('*a');file:close()
    return text
end
local function optionalSection(text,first,last)
    local a=text:find(first,1,true)
    return a and text:sub(a,assert(text:find(last,a+1,true))-1) or ''
end
local function section(text,first,last)
    local result=optionalSection(text,first,last)
    assert(result~='','missing production section '..first)
    return result
end
local fixtureSource=read('tests/test_lane_creep_approach.lua')
local cut=assert(fixtureSource:find("run('actual old visible-plus-LastSeen",1,true))
local base=assert(loadstring(fixtureSource:sub(1,cut-1)..'\nreturn fixture'))()
local lane=read('bots/mode_laning_generic.lua')
local jsrc=read('bots/FunLib/jmz_func.lua')
local checks=0
local function check(value,reason) checks=checks+1;assert(value,reason) end
local function fixture()
    local s=base()
    s.j.Customize.TestSideLaneResourceStages=true
    s.j.Customize.TestSideLaneBlockedYield=true
    s.bot.loc=s.env.Vector(-6127.483,4368.719,0)
    s.creep.loc=s.env.Vector(-6200,4750,0)
    s.goal=s.env.Vector(-6326.078,2181.064,0)
    s.own=s.unit('own-tower',-6336,1856);s.own.building=true
    s.partner=s.unit('partner',-6290,4135);s.partner.team=2
    s.partner.hp=774;s.partner.maxhp=830
    s.enemies={s.unit(7,-5924,4923),s.unit(8,-6266,5127)}
    s.now=231.36668
    s.j.CanNotUseAction=function() return s.queued or s.bot.using or s.bot.casting or s.bot.channeling end
    s.bot.DistanceFromFountain=function() return 10000 end
    s.bot.WasRecentlyDamagedByTower=function() return false end
    s.j.GetTeamFountain=function() return s.env.Vector(-6619,-6336,0) end
    s.j.GetLastSeenEnemiesNearLoc=function(_,radius)
        if radius==520 then return s.hiddenExit and {9} or {} end
        return s.recentIDs
    end
    s.env.GetTower=function() return s.own end
    s.env.TOWER_TOP_1=0;s.env.TOWER_BOT_1=6
    s.j.GetSideLaneFallbackStep=function() return nil end
    s.env.bot=s.bot;s.env.botAssignedLane=s.lane;s.env.nInRangeEnemy=s.enemies
    s.env.SideTowerSafety={PlanLaneFront=function() return s.goal,'original-candidate' end}
    s.env.TraceSideTowerApproach=function() end
    s.env.TraceLaneDecision=function() end
    local yield=section(jsrc,'function J.GetSideLaneYieldPoint(', '-- Reuse the existing pressure-fallback anchor')
    setfenv(assert(loadstring(yield)),s.env)()
    local code=optionalSection(lane,'local function IssueSideLaneYield(', '-- Main Lane creep approach')
        ..section(lane,'local function LaneCreepApproachEnabled(', 'local function TryBlockedSideLaneReplan(')
        ..section(lane,'local function TryLaneCreepApproachFallback(', 'local laneTierOne =')
        ..'\nreturn TryLaneCreepApproachFallback'
    s.run=setfenv(assert(loadstring(code)),s.env)()
    return s
end
local function run(s)
    return s.run(nil,nil,s.lane,s.creeps,nil,s.enemies,s.goal,nil)
end

do
    local s=fixture()
    s.j.Customize.TraceEngineDispatch=true
    local _,issued,decision=run(s)
    check(issued and #s.orders==1,'R197 homeward fallback must pass the real short-yield qualifier and submit its bounded exit')
    local endpoint=s.orders[1][2]
    check(endpoint~=s.goal and endpoint.y<s.bot.loc.y and endpoint.y>s.goal.y,'dispatch the checked short endpoint, preserving the original long intent')
    check(s.j.GetLocationToLocationDistance(s.bot.loc,endpoint)<=720,'reuse the existing short-yield length')
    check(decision.reason=='full-action-horizon','resource failure remains visible after its recovery handoff')
    local ticket=s.bot.ohaSideLaneYield
    check(ticket and ticket.order==s.j.CurrentActionSubmission(s.bot)
        and ticket.expires-ticket.issuedAt<=3,'the existing yield owner records a real submission and bounded deadline')
    check(s.bot.ohaLaneCreepApproachLastOrder==nil,'an exit cannot inherit a resource approach receipt')
    check(table.concat(s.rows,'\n'):find('blocked-resource-yield-order',1,true),
        'real new submission is observable before the old four-minute diagnostic cutoff')
    check(not s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.creep,s.goal,nil,s.enemies,'lane-fallback').allow,
        'the dangerous/long original resource command remains declined')
end

for _,veto in ipairs({'off','forward','support','mid','end','cast','queued','last-hit','dead-resource','hidden-resource','hidden-enemy','unsafe','fog','recent-unseen','defense'}) do
    local s=fixture()
    if veto=='off' then s.j.Customize.TestSideLaneBlockedYield=false end
    if veto=='forward' then s.goal=s.env.Vector(-6200,5200,0);s.harm=500 end
    if veto=='support' then s.core=false;s.bot.range=600 end
    if veto=='mid' then s.lane=2 end
    if veto=='end' then s.now=600 end
    if veto=='cast' then s.bot.using=true end
    if veto=='queued' then s.queued=true end
    if veto=='last-hit' then s.j.HasPendingLaningLastHit=function() return true end end
    if veto=='dead-resource' then s.creep.invalid=true end
    if veto=='hidden-resource' then s.creep.hidden=true end
    if veto=='hidden-enemy' then s.enemies[1].hidden=true end
    if veto=='unsafe' then s.harm=500;s.control=true end
    if veto=='fog' then s.unknownAt=function() return true end end
    if veto=='recent-unseen' then s.hiddenExit=true end
    if veto=='defense' then s.j.GetDefenseTeleportDuty=function() return 'cover',{} end end
    local _,issued=run(s)
    check(not issued and #s.orders==0,'no exit order for '..veto)
    check(s.bot.ohaSideLaneYield==nil,'no speculative yield owner for '..veto)
end

do
    local s=fixture();s.goal=s.env.Vector(-6170,4580,0)
    local _,issued=run(s)
    check(issued and #s.orders==1 and s.orders[1][2]==s.goal,'a normal qualified short resource move retains priority')
    check(s.bot.ohaSideLaneYield==nil,'normal work does not acquire exit ownership')
end

for _,case in ipairs({
    {-6317.0,3550.0,-6273.199,3494.216},
    {-6289.0,3515.0,-6273.199,3494.216},
}) do
    local s=fixture()
    s.bot.loc=s.env.Vector(case[1],case[2],0)
    s.goal=s.env.Vector(case[3],case[4],0)
    local _,issued=run(s)
    check(not issued and #s.orders==0,'R198 a 26-to-71-unit homeward adjustment must not become an independent 360-unit retreat')
    s.bot.ohaSideLaneYield={point=s.env.Vector(case[1],case[2]-360,0),expires=s.now+1,issuedAt=s.now-1}
    local _,reissued=run(s)
    check(not reissued and #s.orders==0,'a previous yield destination cannot expand a new short homeward intent')
end
do
    local s=fixture()
    s.goal=s.env.Vector(-6227.483,3968.719,0)
    local _,issued=run(s)
    check(issued and #s.orders==1 and s.orders[1][2].x==s.goal.x and s.orders[1][2].y==s.goal.y,
        'a short qualified homeward goal retains its original endpoint and direction')
    s=fixture()
    local _,longIssued=run(s)
    local actual=s.orders[1] and s.orders[1][2]
    check(longIssued and actual and s.j.GetLocationToLocationDistance(s.bot.loc,actual)<=540.01,
        'the existing survival segment bounds a long original homeward goal')
    local expectedX=s.bot.loc.x+(s.goal.x-s.bot.loc.x)*540/s.j.GetLocationToLocationDistance(s.bot.loc,s.goal)
    local expectedY=s.bot.loc.y+(s.goal.y-s.bot.loc.y)*540/s.j.GetLocationToLocationDistance(s.bot.loc,s.goal)
    check(math.abs(actual.x-expectedX)<0.01 and math.abs(actual.y-expectedY)<0.01,
        'the long goal segment follows the original intent instead of inventing a towerward angle')
end
print('PASS blocked lane resource handoff '..checks..' checks')
