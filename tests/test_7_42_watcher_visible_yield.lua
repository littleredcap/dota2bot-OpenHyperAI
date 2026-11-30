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

local file=assert(io.open('bots/FunLib/jmz_func.lua','rb'))
local source=file:read('*a'); file:close()
local first=assert(source:find('function J.CheckBotIdleState()',1,true))
local last=assert(source:find('function J.AreTreesBetween',first,true))
local now, threat, concealed, blocked, route = 108, true, false, false, nil
local point, origin = {x=-240,y=0,z=0},{x=0,y=0,z=0}
local b={}
local yes,no=function() return true end,function() return false end
b.IsAlive=yes; b.IsRooted=no; b.HasModifier=no; b.WasRecentlyDamagedByAnyHero=no
b.DistanceFromFountain=function()return 3500 end
b.GetLocation=function()return origin end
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
    GetVisibleWatcherYield=function(_, requested) return route and (requested or route),0,0 end,
}
local env=setmetatable({J=J,DotaTime=function()return now end,GetBot=function()return b end,
    GetUnitToLocationDistance=function(_,p)return math.abs(p.x-origin.x) end,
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
print('PASS: Watcher armed handoff revalidates and shares the existing single-send mode')
