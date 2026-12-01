-- Exercise the actual production picker and issue entry points with an engine double.
local function segment(source, first, after)
    local a = assert(source:find(first, 1, true))
    local b = assert(source:find(after, a + #first, true))
    return source:sub(a, b - 1)
end
local f = assert(io.open('bots/FunLib/jmz_func.lua'))
local source = f:read('*a'); f:close()
local now, impactHP, wait, seen, allowed = 219, 109, 0, true, true
local records, events = {}, {}
local target, lastAttack, shots, distance = nil, 200, {}, 419
local config = {TraceEngineDispatch=true, TraceLaneShotTiming=false}
LANE_TOP, LANE_BOT = 1, 3
function DotaTime() return now end
function GameTime() return now end
function GetScriptDirectory() return 'bots' end
function GetUnitToUnitDistance() return distance end
local bot = {
    GetAssignedLane=function() return LANE_TOP end,
    GetTeam=function() return 2 end, IsAlive=function() return true end,
    GetAttackRange=function() return 600 end, GetSecondsPerAttack=function() return 1.6 end,
    GetNearbyTowers=function() return {} end, GetNearbyHeroes=function() return {} end,
    GetLastAttackTime=function() return lastAttack end, GetAttackTarget=function() return target end,
    Action_AttackUnit=function(_, creep) records[#records+1]=creep; target=creep end,
}
local creep = {
    GetTeam=function() return 3 end, CanBeSeen=function() return seen end,
    IsAlive=function() return true end, GetUnitName=function() return 'test_flagbearer' end,
    GetLocation=function() assert(seen); return {x=40,y=19} end, GetHealth=function() return 165 end,
    GetIncomingTrackingProjectiles=function() return shots end,
}
local J = {Customize=config, IsCore=function() return false end, GetLanePartner=function() return nil end,
    IsValid=function() return true end, CanBeAttacked=function() return true end,
    CanSupportTakeLaneLastHit=function() return allowed end, GetLaneCreepGoldValue=function() return 70,true end,
    GetAttackProDelayTime=function() return 0.59, 0.32, wait end}
local module = dofile('bots/FunLib/lane_shot_timing.lua')
local originalRequire = require
function require(name)
    if name == 'bots/FunLib/lane_shot_timing' then return module end
    assert(name == 'bots/FunLib/engine_probe', name)
    return {Emit=function(_, _, event, _, ...) events[#events+1] = {event,...} end}
end
local prefix = [[
local J, health = ...
local BOT_MODE_NONE
local function GetLaneAttackers() return {} end
local function LaneAttackDamage() return 58 end
local function GetLaneCreepHealthAt(_, _, _, _, evidence)
    if evidence then evidence.projectile, evidence.creep, evidence.hero = 20, 21, 0 end
    return health()
end
local function CanReserveLaneCreepShot() return false end
]]
local code = segment(source, 'function J.IssueLaningAttack', 'function J.HasPendingLaningLastHit')
    .. segment(source, 'local function HasEarlierLethalLaneSpell', 'function J.GetTowerRangedPrepareStep')
    .. segment(source, 'function J.GetLaningLastHitTarget', '-- Spend at most one already-in-range shot')
assert(loadstring(prefix .. code))(J, function() return impactHP end)
local function pick(active)
    return J.GetLaningLastHitTarget(bot, {creep}, nil, 58, {}, nil, nil, active)
end
local function latest(kind)
    assert(events[#events][1] == 'side-shot-' .. kind, events[#events][1])
end
assert(pick(true)==nil and not bot.ohaSideShotTiming)
config.TraceLaneShotTiming=true
assert(pick(false)==nil and not bot.ohaSideShotTiming, 'a desire-only call cannot create a timing track')
seen=false; pick(true); assert(not bot.ohaSideShotTiming, 'no hidden observation')
seen=true; allowed=false; pick(true); assert(not bot.ohaSideShotTiming, 'no eligible ownership')
allowed=true; pick(true)
now=219.12; impactHP=42; wait=0.25; assert(pick(true)==nil); latest('cooldown')
now=219.29; wait=0; assert(pick(true)==creep); latest('ready')
assert(events[#events][12] == '219.00', 'retain last nonlethal sample')
local breakdown = events[#events-1]
assert(breakdown[1]=='side-shot-forecast-input' and breakdown[6]=='projectile=20.0 creep-windup=21.0 hero-windup=0.0')
J.IssueLaningAttack(bot,creep,true); latest('order')
assert(#records==1)
now=219.54; lastAttack=now; shots={{is_attack=true,caster=bot}}; module.Poll(config,bot); latest('projectile')
assert(#records==1, 'observing never issues orders')
now=220; shots={}; assert(pick(true)==creep); J.IssueLaningAttack(bot,creep,true); latest('order')
now=220.1; seen=false; module.Poll(config,bot); latest('unobserved')
now=221; seen=true; assert(pick(true)==creep); J.IssueLaningAttack(bot,creep,true)
now=221.1; target={}; lastAttack=now; module.Poll(config,bot); latest('different-target')
now=222; assert(pick(true)==creep); J.IssueLaningAttack(bot,creep,true)
now=222.1; J.IssueLaningAttack(bot,{},false); latest('superseded')
now=223; assert(pick(true)==creep); J.IssueLaningAttack(bot,creep,true)
now=223.8; module.Poll(config,bot); latest('unconfirmed')
now=224; bot.ohaSideShotTiming=nil
local beforeOrders=#records
module.Observe(config,bot,creep,79,-0.755,67,0.525,0,212,
    {projectile=80,creep=0,hero=0,regen=3.5,lethalAt=0.07})
latest('too-late')
assert(events[#events-1][1]=='side-shot-forecast-input'
    and events[#events-1][6]:find('regen=3.500 lethal-at=0.070',1,true),
    'record the earlier lethal deadline separately from the projected final health')
assert(#records==beforeOrders and not bot.ohaSideShotTiming.tracks[creep].readyAt,
    'an observed early death never arms or issues a last-hit order')
require=originalRequire
print('PASS: side-lane production picker traces visible timing and distinguishes order from release.')
