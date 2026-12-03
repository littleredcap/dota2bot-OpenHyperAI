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
local actionEnv = setmetatable({J=J}, {__index=_G})
dofile('tests/helpers/action_owner.lua')(actionEnv, J)
local module = dofile('bots/FunLib/lane_shot_timing.lua')
local originalRequire = require
function require(name)
    if name == 'bots/FunLib/attack_timing' then return dofile('bots/FunLib/attack_timing.lua') end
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
now=223.7; module.Poll(config,bot)
assert(bot.ohaSideShotTiming.pending, 'a ranged shot stays observed through its full impact horizon')
now=223.9; module.Poll(config,bot); latest('unconfirmed')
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

-- R175 lacked the previous nonlethal delay and input snapshot. A later
-- too-late estimate cannot supply the earlier attack's timing retroactively.
now=225; bot.ohaSideShotTiming=nil
local priorInput={projectile=20,creep=21,hero=80,regen=3.5,lethalAt=.7,
    heroSources='npc_dota_goodguys_tower1_top@impact=.6/release=.2/winding'}
module.Observe(config,bot,creep,190,78,69,.95,.15,494,priorInput)
now=225.27
module.Observe(config,bot,creep,185,76,69,.81,.08,490,priorInput)
priorInput.projectile=999;priorInput.heroSources='changed-after-observation'
now=225.37
module.Observe(config,bot,creep,120,40,69,.74,.25,488)
latest('cooldown')
now=225.50
module.Observe(config,bot,creep,110,35,69,.73,0,486,
    {projectile=44,creep=10,hero=0,heroSources='current-source'})
latest('ready')
local readyReceipt=assert(events[#events][15],'missing prior timing and admitted-picker cadence receipt')
assert(readyReceipt:find('prior-delay=0.81000 prior-wait=0.08000 prior-distance=490.000',1,true),
    'retain the previous admitted estimate timing, not the later ready timing')
now=225.53
local sameReadyCount=#events
module.Observe(config,bot,creep,105,30,69,.72,0,485)
assert(#events==sameReadyCount,'repeated admitted observations do not add per-frame prints')
now=225.70
module.Observe(config,bot,creep,103,-30,69,.734,.08,494,
    {projectile=113,creep=21,hero=0,regen=2,lethalAt=.622,heroSources='latest-source'})
latest('too-late')
local receipt=events[#events][15]
assert(receipt:find('picker-samples=6 last-gap=0.17000 max-gap=0.27000 since-nonlethal=4 dt=0.43000',1,true),
    'count every admitted tracked-picker sample, including suppressed repeat statuses')
assert(receipt:find('prior-input={projectile=20.0 creep-windup=21.0 hero-windup=80.0 regen=3.500 lethal-at=0.700}',1,true)
    and receipt:find('prior-sources={npc_dota_goodguys_tower1_top@impact=.6/release=.2/winding}',1,true),
    'previous scalar inputs and source string are copied rather than retained by reference')
assert(receipt:find('current-sources={latest-source}',1,true)
    and receipt:find('scope=admitted-picker',1,true),'sample scope and optional current sources are explicit')
assert(events[#events-1][1]=='side-shot-forecast-input','existing forecast-input stays adjacent to status')
assert(#records==beforeOrders,'extra receipts never dispatch or cancel an attack')
module.Observe({TraceEngineDispatch=false,TraceLaneShotTiming=true},{},{},190,78,69,.81,0,490)
assert(#records==beforeOrders and events[#events][15]==receipt,'disabled tracing reads no bot or creep state')

-- Follow the first real API submission after a selected last hit. The probe
-- neither protects it nor calls a replacement; the production observer owns IDs.
local mode=1
bot.GetActiveMode=function() return mode end
bot.GetCurrentActionType=function() return 4 end
bot.NumQueuedActions=function() return 0 end
bot.IsUsingAbility=function() return false end
bot.IsCastingAbility=function() return false end
bot.IsChanneling=function() return false end
local function arm(at)
    now=at;seen=true;target=creep;shots={};bot.ohaSideShotTiming=nil
    module.Observe(config,bot,creep,65,40,69,.59,0,490)
    local order=J.IssueLaningAttack(bot,creep,true)
    latest('order')
    assert(events[#events][7]:find('impact=0.590',1,true), 'impact and windup are distinct in the order receipt')
    return order
end
local original=arm(300)
local oldSource=original.source
original.source='mutated-after-capture'
local other={CanBeSeen=function() return true end,GetUnitName=function() return 'visible-enemy' end}
local replacement=J.IssueOwnedAction(bot,'actual-foreign','Action_AttackUnit',other,true)
local issued=#records
now=300.02;module.Poll(config,bot);latest('submission-change')
local change=events[#events][7]
assert(change:find('original='..original.id..'/'..oldSource..'/Action_AttackUnit',1,true)
    and change:find('current='..replacement.id..'/actual-foreign/Action_AttackUnit',1,true),
    'same-method submissions retain different IDs and the original captured source')
assert(change:find('using=false casting=false channel=false',1,true), 'false is observed, not missing')
local count=#events
now=300.05;module.Poll(config,bot);assert(#events==count,'unchanged replacement does not print per frame')
now=300.2;module.Poll(config,bot);latest('target-change')
assert(events[#events][7]:find('target=different:visible-enemy',1,true))
assert(#records==issued and bot.ohaLaningAttackOrder==original,
    'observing a replacement does not retry, clear or alter tactical attack ownership')
now=300.9;module.Poll(config,bot);latest('unconfirmed')
assert(events[#events][7]:find('different-lua-submission',1,true), 'terminal outcome retains actual submission evidence')

original=arm(302)
bot.ohaActionSubmission=nil
now=302.02;module.Poll(config,bot);latest('submission-change')
assert(events[#events][7]:find('no-current-submission',1,true), 'missing identity does not invent a Clear or its caller')

original=arm(304);mode=4
target={CanBeSeen=function() return false end,GetUnitName=function() error('hidden target name read') end}
count=#events;issued=#records
now=304.2;module.Poll(config,bot);latest('target-change')
local native=events[#events][7]
assert(#events==count+1 and native:find('same-lua-submission',1,true)
    and native:find('original-mode=1 mode=4',1,true)
    and native:find('target=different-unobserved',1,true),
    'mode/target can change without a new Lua submission; do not blame a fabricated script command')
assert(#records==issued and bot.ohaActionSubmission==original, 'native observation does not seize the order')
bot.GetActiveMode=function() error('getter unavailable') end
now=304.3;module.Poll(config,bot)
assert(#records==issued, 'a diagnostic getter failure does not alter orders')
module.Poll({TraceEngineDispatch=false,TraceLaneShotTiming=true},
    {ohaSideShotTiming={pending={}},IsAlive=function() error('disabled read') end})
require=originalRequire
print('PASS: side-lane production picker traces visible timing and distinguishes order from release.')
