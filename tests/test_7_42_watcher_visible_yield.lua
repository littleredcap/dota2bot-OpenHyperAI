local rule=dofile('bots/FunLib/watcher_visible_yield.lua')
local function option(changes)
    local row={visible=true,passable=true,holdsHeight=true,homeGain=150,enemyGain=185,
        minTravelGain=30,unknownContact=false,control=false,damage=0}
    for k,v in pairs(changes or {}) do row[k]=v end
    return row
end
local okay=option()
assert(rule.Choose({okay},0,950)==okay, 'zero-damage outward route can release a native stall')
assert(not rule.Choose({option({enemyGain=0})},0,950), 'do not pass through or approach a known enemy')
assert(not rule.Choose({option({minTravelGain=-70})},0,950), 'safe endpoint does not excuse a dangerous crossing')
assert(not rule.Choose({option({homeGain=-20})},0,950), 'do not send a recovering hero toward enemy territory')
for _,k in ipairs({'visible','passable','holdsHeight'}) do
    assert(not rule.Choose({option({[k]=false})},0,950))
end
assert(not rule.Choose({option({unknownContact=true}),option({control=true})},0,950))
assert(not rule.Choose({option({damage=9})},14,950), 'remaining exposure needs a meaningful risk reduction')
assert(not rule.Choose({option({damage=64})},90,950), 'do not normalize taking a large hit across the route')
assert(rule.Choose({option({damage=25})},45,950), 'small, measurably lower cost may be safer than anchoring')
print('PASS: stale native Watcher can plan one visible backward route without bypassing threat guards')

local function vec(x,y,z) return {x=x,y=y,z=z or 0} end
local function dist(a,b) return ((a.x-b.x)^2+(a.y-b.y)^2)^0.5 end
-- R147 (1070.07): all three recorded-equivalent fountain probes approached
-- the only visible Sniper. Test a contact-oriented lateral option instead.
local rOrigin, rEnemy, rHome = vec(1110,-4313), vec(602,-4676), vec(-7205,-6666)
local alternatives = {}
for _, point in ipairs(rule.LateralPoints(rOrigin,rEnemy,vec)) do
    local gain = dist(rEnemy,point) - dist(rEnemy,rOrigin)
    local homeGain = dist(rHome,rOrigin) - dist(rHome,point)
    local half = vec((rOrigin.x+point.x)/2,(rOrigin.y+point.y)/2)
    alternatives[#alternatives+1] = option({lateral=true,point=point,enemyGain=gain,homeGain=homeGain,
        minTravelGain=dist(rEnemy,half)-dist(rEnemy,rOrigin)})
end
local lateral=assert(rule.Choose(alternatives,0,1140),'R147 geometry has a lateral separation candidate')
assert(lateral.homeGain < 0 and lateral.homeGain >= -110 and lateral.enemyGain >= 145)
assert(rule.Choose({lateral,okay},0,1140)==okay,'known backward alternative is still preferred')
assert(not rule.Choose({option({lateral=true,homeGain=-111,enemyGain=200})},0,1140))
assert(not rule.Choose({option({lateral=true,homeGain=-75,enemyGain=160,control=true})},0,1140))
assert(not rule.Choose({option({lateral=true,homeGain=-75,enemyGain=160,unknownContact=true})},0,1140))
assert(not rule.Choose({option({lateral=true,homeGain=-75,enemyGain=160,minTravelGain=-21})},0,1140))
print('PASS: contact-relative Watcher route restores a spatial option without dropping danger and sight guards')

-- R149 replay: a short reverse projection of terrain actually traversed can
-- improve separation, but the last point alone cannot and contact moves.
local stuck, anchor, close, far = vec(1081,-4304),vec(1367,-4569),vec(829,-4651),vec(578,-4686)
local quarter = vec(1152.5,-4370.25)
local function inbound(contact)
    return option({inbound=true, point=anchor, homeGain=dist(rHome,stuck)-dist(rHome,anchor),
        enemyGain=dist(contact,anchor)-dist(contact,stuck),
        minTravelGain=dist(contact,quarter)-dist(contact,stuck)})
end
local observed = inbound(far)
assert(rule.Choose({observed},0,1120)==observed)
assert(rule.Choose({observed,lateral,okay},0,1120)==okay)
assert(rule.Choose({observed,lateral},0,1120)==lateral, 'usual safe route before a reversed trail')
assert(rule.Rejection(inbound(close),0,1120)=='insufficient-separation')
assert(rule.Rejection(option({inbound=true,homeGain=-246}),0,1120)=='home-drift')
local progress = option({inbound=true,homeGain=-136,enemyGain=78,remaining=220})
assert(rule.Choose({progress},0,1120)==progress)
progress.control=true
assert(not rule.Choose({progress},0,1120),'moving never exempts changed danger')
print('PASS: previously traversed reverse path still needs real separation and safety; continuation scales to remaining distance')
local cliff = vec(1125,-4287)
local seen = vec(1461,-4383)
local function step(a,b,l)
    local z=dist(a,b)
    return vec(a.x+(b.x-a.x)*l/z,a.y+(b.y-a.y)*l/z)
end
local size=rule.ClipInboundLength(cliff,seen,rHome,dist(cliff,seen),dist,step)
local clipped=step(cliff,seen,size)
assert(size>230 and size<dist(cliff,seen) and dist(clipped,rHome)-dist(cliff,rHome)<=245)
local contact=vec(578,-4686)
assert(dist(clipped,contact)-dist(cliff,contact)>=145,
    'R154 actual approach direction can produce enough separation within the existing drift budget')
assert(rule.MayExamineDanger(true,true,1,false))
assert(not rule.MayExamineDanger(false,true,1,false))
assert(not rule.MayExamineDanger(true,false,1,false))
assert(not rule.MayExamineDanger(true,true,2,false))
assert(not rule.MayExamineDanger(true,true,1,true))
assert(not rule.Choose({option({inbound=true,homeGain=-205,enemyGain=166,control=true})},245,940),
    'potential origin danger is not permission to cross current control')
assert(not rule.Choose({option({inbound=true,homeGain=-205,enemyGain=166,damage=80})},245,940),
    'relative gain cannot waive the damage ceiling')
print('PASS: high origin risk can reach route assessment only for an observed short retreat and not real contact')

local file=assert(io.open('bots/FunLib/jmz_func.lua','rb'))
local source=file:read('*a'); file:close()
local first=assert(source:find('function J.CheckBotIdleState()',1,true))
local last=assert(source:find('function J.AreTreesBetween',first,true))
local now, threat, concealed, blocked, route = 108, true, false, false, nil
-- R152 moved in sub-180 increments as Watcher took the first route over.
local s,t=rule.TrackTrail(nil,nil,959.23,vec(1377,-4712),325,dist)
s,t=rule.TrackTrail(s,t,959.87,vec(1260,-4530),325,dist)
s,t=rule.TrackTrail(s,t,960.50,vec(1160,-4370),325,dist)
s,t=rule.TrackTrail(s,t,961.13,vec(1093,-4302),325,dist)
assert(#t==3 and t[3].location.x==1377 and t[1].location.x==1160)
for i=1,8 do s,t=rule.TrackTrail(s,t,961.13+i,vec(1093,-4302),325,dist) end
assert(#t==3, 'the useful path is available at the 7-second idle check')
s,t=rule.TrackTrail(s,t,969.7,vec(-2450,2540),325,dist)
assert(#t==0, 'a displacement a real walk cannot cover invalidates the old trail')
print('PASS: travel uses the contiguous position clock and retains small observed steps, not the stale idle anchor')
local seenInbound, choseInbound
local point, origin = {x=-240,y=0,z=0},{x=0,y=0,z=0}
local b={}
local yes,no=function() return true end,function() return false end
b.IsAlive=yes; b.IsRooted=no; b.HasModifier=no; b.WasRecentlyDamagedByAnyHero=no
b.DistanceFromFountain=function()return 3500 end
b.GetLocation=function()return origin end
b.GetCurrentMovementSpeed=function() return 325 end
b.GetCurrentActionType=function()return 1 end
b.GetActiveMode=function()return 28 end
b.GetLastAttackTime=function()return 1 end
local J={
    Customize={TestVisibleWatcherYield=true},
    CanNotUseAction=no, IsTryingtoUseAbility=function() return concealed end,
    GetHP=function()return 1 end, GetMP=function()return 1 end,
    IsDefending=function()return blocked end, IsDoingRoshan=no, IsDoingTormentor=no,
    IsRetreating=no, HasQueuedAction=no,
    GetEnemiesNearLoc=function()return threat and {9} or {} end, GetLastSeenEnemiesNearLoc=function()return {} end,
    GetLocationToLocationDistance=dist,
    GetVisibleWatcherYield=function(_, requested, _, fromInbound)
        seenInbound=fromInbound
        return route and (requested or route),0,0,nil,choseInbound
    end,
}
local env=setmetatable({J=J,DotaTime=function()return now end,GetBot=function()return b end,
    GetUnitToLocationDistance=function(_,p)return math.abs(p.x-origin.x) end,
    GetScriptDirectory=function()return 'bots' end,
    require=function()return rule end,
    BOT_ACTION_TYPE_IDLE=1,BOT_MODE_WATCHER=28}, {__index=_G})
b.Action_MoveToLocation=function()end
dofile('tests/helpers/action_owner.lua')(env,J)
setfenv(assert(loadstring(source:sub(first,last-1))),env)()
local function reset()
    b.ohaMoveSample={sampled=100,time=100,attack=1,mode=28,location=origin}
    b.ohaWatcherDefensiveNextAt=nil; b.ohaWatcherDefensiveSample=nil
    b.ohaWatcherDefensiveExit=nil; b.ohaWatcherRecoveryUntil=nil; b.ohaIdleRecoveryUntil=nil
    now=101
end
reset()
assert(not J.CheckBotIdleState(), 'no safe route does not acquire the mode')
reset(); route=point; blocked=true
assert(not J.CheckBotIdleState(), 'defense keeps its own task')
reset(); blocked=false; concealed=true
assert(not J.CheckBotIdleState(), 'leave any live cast untouched')
reset(); concealed=false; J.Customize.TestVisibleWatcherYield=false
assert(not J.CheckBotIdleState(), 'old logic remains intact without the experiment')
reset(); J.Customize.TestVisibleWatcherYield=true; b.ohaMoveSample.time=93
assert(J.CheckBotIdleState() and b.ohaWatcherDefensiveExit.point==point)
assert(J.GetStalledWatcherExit(b)==point and J.CanSendStalledWatcherMove(b))
J.IssueOwnedAction(b,'fixture-watcher','Action_MoveToLocation',point)
J.RecordStalledWatcherMove(b,point)
now=102.5
assert(not J.CanSendStalledWatcherMove(b),'the same defensive lease cannot queue another move')
route=nil
assert(not J.GetStalledWatcherExit(b), 'a changed scene cannot use an old safe destination')
reset(); J.Customize.TestWatcherInboundEgress=true; route=point; choseInbound=true
b.ohaMoveSample.location=vec(240,0)
b.ohaWatcherTrailSample={location=vec(240,0),at=100}
assert(not J.CheckBotIdleState() and b.ohaWatcherInboundTrail[1].location.x==240,
    'watcher movement samples actual previously traversed ground even inside the native mode')
now=109
for t=102,109 do now=t; J.CheckBotIdleState() end
assert(b.ohaWatcherDefensiveExit and b.ohaWatcherDefensiveExit.inbound)
assert(J.GetStalledWatcherExit(b)==point and seenInbound,
    'the same route type must be revalidated before the sole move')
concealed=true; now=110
assert(not J.CheckBotIdleState() and not b.ohaWatcherInboundTrail,'a cast or transport invalidates old trail')
concealed=false
print('PASS: Watcher armed handoff revalidates and shares the existing single-send mode')


-- Actual candidate enumeration, including a swept route and a changed threat.
-- Health, terrain, and legal visibility are fixtures, not replay facts.
local origin=vec(0,0,1)
local attacker=vec(520,0,1)
local trackedPoint=vec(-330,0,1)
local enemy={CanBeSeen=yes,GetPlayerID=function()return 7 end,GetLocation=function()return attacker end}
local targeted,actualStop,pointBudget,count=false,false,0,1
local subject={ohaWatcherInboundTrail={{location=trackedPoint,at=199}},
    IsRooted=no,HasModifier=no,IsInvisible=no,WasRecentlyDamagedByAnyHero=no,GetLocation=function()return origin end,
    GetNearbyTowers=function()return {}end,GetCurrentMovementSpeed=function()return 325 end,GetHealth=function()return 940 end}
enemy.GetAttackTarget=function()return targeted and subject or nil end
local cfg={TestVisibleWatcherYield=true,TestWatcherInboundEgress=true,TestWatcherLateralEgress=true}
local J2={Customize=cfg,CanNotUseAction=no,IsTryingtoUseAbility=no,IsDefending=no,IsDoingRoshan=no,IsDoingTormentor=no,
    GetHP=function()return 1 end,GetTeamFountain=function()return vec(-4200,0,1)end,IsValidHero=yes,IsSuspiciousIllusion=no,
    GetLastSeenEnemiesNearLoc=function()return {}end,IsValidBuilding=no,
    GetLocationToLocationDistance=dist,
    VectorTowards=step,GetVisibleThreatAt=function(_,_,point,horizon)
        if point==origin then return 245,true end
        return pointBudget,actualStop or (point.x> -100 and horizon>=1.5)
    end}
local e2=setmetatable({J=J2,DotaTime=function()return 201 end,GetScriptDirectory=function()return 'bots'end,
    GetUnitList=function()return count==1 and {enemy} or {enemy,enemy} end,
    GetUnitToUnitDistance=function(a,b)return dist(a:GetLocation(),b:GetLocation())end,
    GetUnitToLocationDistance=function(a,p)return dist(a:GetLocation(),p)end,
    IsLocationVisible=yes,IsLocationPassable=yes,GetHeightLevel=function()return 1 end,Vector=vec,
    require=function(p)return p:find('visible_threat',1,true) and {ControlCue=function()return targeted and 'windup' end} or rule end},
    {__index=_G})
local lo=assert(source:find('function J.GetVisibleWatcherYield(',1,true))
local hi=assert(source:find('function J.CheckBotIdleState()',lo,true))
setfenv(assert(loadstring(source:sub(lo,hi-1))),e2)()
assert(not J2.GetVisibleWatcherYield(subject),'old behavior rejects origin danger at the first gate')
cfg.TestWatcherRelativeDangerEgress=true
local point,_,_,synthetic,real=J2.GetVisibleWatcherYield(subject)
assert(point and point.x< -320 and real and not synthetic,'only the genuine short reverse route is selected')
assert(J2.GetVisibleWatcherYield(subject,point,false,true),'same route can be rechecked when Roam takes over')
targeted=true
assert(not J2.GetVisibleWatcherYield(subject,point,false,true),'actual enemy focus preempts revalidation')
targeted=false;actualStop=true
assert(not J2.GetVisibleWatcherYield(subject),'control on a route segment is a hard veto')
actualStop=false;pointBudget=80
assert(not J2.GetVisibleWatcherYield(subject),'upper-bound certainty never overrides the original harm limit')
pointBudget=0;count=2
assert(not J2.GetVisibleWatcherYield(subject),'multiple contacts use the older conservative guard')
count=1;subject.ohaWatcherInboundTrail[1].at=185
assert(not J2.GetVisibleWatcherYield(subject),'do not trust an expired route')
print('PASS: high origin Watcher projection still requires a short visible route free of current contact and harmful crossing')

-- Round 157: test the original two visible contact positions separately.
-- Replayed positions provide geometry only; no assumption about pathfinding,
-- damage, or the engine accepting a movement is made here.
local r157Origin=vec(1104,-4278)
local r157Inbound=vec(1421,-4356) -- 14:59.60, observed on the way in
local r157Step=rule.ClipInboundLength(r157Origin,r157Inbound,rHome,dist(r157Origin,r157Inbound),dist,step)
local r157Clipped=step(r157Origin,r157Inbound,r157Step)
assert(dist(r157Clipped,rHome)-dist(r157Origin,rHome)<=245)
local setup = {inbound=true,point=r157Clipped,homeGain=dist(r157Origin,rHome)-dist(r157Clipped,rHome)}
local function r157Route(enemy)
    setup.enemyGain=dist(enemy,r157Clipped)-dist(enemy,r157Origin)
    setup.minTravelGain=dist(enemy,step(r157Origin,r157Clipped,r157Step*0.25))-dist(enemy,r157Origin)
    return option(setup)
end
assert(rule.Rejection(r157Route(vec(956,-4643)),242,990)=='insufficient-separation',
    '15:07.80 close dragon knight cannot be bypassed by going farther than the permitted return')
local later=r157Route(vec(647,-4660))
assert(later.enemyGain>=145 and rule.Choose({later},166,990)==later,
    '15:11.80 real approach still has a geometric option if, and only if, runtime safety accepts it')
later.passable=false
assert(not rule.Choose({later},166,990),'R156 terrain veto cannot be solved by a relative threat bypass')
print('PASS: Watcher replay geometry separates short unsafe and potentially actionable return windows')
