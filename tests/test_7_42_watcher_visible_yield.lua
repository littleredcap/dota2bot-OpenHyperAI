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
