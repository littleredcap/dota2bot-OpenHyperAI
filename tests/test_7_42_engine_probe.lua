local lines, now = {}, 10
local cfg = {TraceEngineDispatch=true}
local bundled = {TraceEngineDispatch=false}
local bot, thinkCount
local env = setmetatable({
    DotaTime = function() return now end,
    CDOTA_Bot_Script = {}, package = false,
    LANE_MID = 2, TOWER_MID_1 = 1, TOWER_MID_2 = 2, TOWER_MID_3 = 3,
    GetBot = function() return bot end,
    GetTower = function() return nil end,
    GetScriptDirectory = function() return 'bots' end,
    print = function(line) lines[#lines+1] = line end,
}, {__index = _G})
local probe = setfenv(assert(loadfile('bots/FunLib/engine_probe.lua')), env)()
env.require = function(path)
    if path == 'bots/FunLib/action_owner' then return assert(loadfile(path .. '.lua'))() end
    if path == 'bots/FunLib/utils' then return {DebugMode=false} end
    if path == 'game/Customize/general' then return cfg end
    if path == 'bots/FunLib/custom_loader' then
        return setfenv(assert(loadfile(path .. '.lua')), env)()
    end
    if path == 'bots/Customize/general' or path == 'bots.Customize.general' then return bundled end
    if path == 'bots/FunLib/engine_probe' then return probe end
    if path == 'bots/FunLib/aba_defend' then
        return {GetDefendDesire=function() return 0.37 end,
                DefendThink=function() thinkCount=thinkCount+1 end}
    end
    error(path)
end
setfenv(assert(loadfile('bots/FunLib/aba_global_overrides.lua')), env)()
env.print('unrelated log')
assert(#lines == 0, 'normal debug lines must stay suppressed')
probe.Emit({}, nil, 'disabled', 1)
assert(#lines == 0, 'disabled probe must not access the bot')
bot = {
    IsInvulnerable = function() return false end, IsHero = function() return true end,
    GetTeam = function() return 2 end, GetNearbyLaneCreeps = function() return {} end,
    IsAlive = function() return true end, IsIllusion = function() return false end,
    GetPlayerID = function() return 3 end, GetUnitName = function() return 'npc_dota_hero_dragon_knight' end,
    GetActiveMode = function() return 28 end, GetActiveModeDesire = function() return 0.92 end,
    GetCurrentActionType = function() return 0 end, NumQueuedActions = function() return 1 end,
    GetLocation = function() return {x=3,y=-2} end,
}
local config = cfg
probe.Emit(config, bot, 'candidate', 2, 0.86, nil, false)
assert(lines[1], 'opt-in engine trace must pass the production print filter')
assert(lines[1]:find('mode=28 desire=0.920 action=0 q=1 pos=3,-2 0.86 nil false', 1, true))
probe.Emit(config, bot, 'candidate', 2)
probe.Emit(config, bot, 'send', 2)
assert(#lines == 2, 'rate limit independently per event')
now = 12
probe.Emit(config, bot, 'candidate', 2)
now = 0
probe.Emit(config, bot, 'candidate', 2)
assert(#lines == 4, 'trace resumes at the boundary and after a clock reset')
now, thinkCount = 600, 0
setfenv(assert(loadfile('bots/mode_defend_tower_mid_generic.lua')), env)()
assert(env.GetDesire() == 0.37, 'trace does not change selection score')
env.Think()
assert(thinkCount == 1, 'trace does not replace dispatch')
assert(lines[5] and lines[5]:find('mid-candidate', 1, true), 'external settings must enable the production mode probe')
assert(lines[6] and lines[6]:find('mid-think', 1, true))
local deadTower = {IsNull=function() return false end, IsAlive=function() return false end}
local secondTower = {IsNull=function() return false end, IsAlive=function() return true end}
env.GetTower = function(_, id)
    if id == env.TOWER_MID_1 then return deadTower end
    if id == env.TOWER_MID_2 then return secondTower end
end
env.GetUnitToUnitDistance = function(_, target)
    assert(target == secondTower)
    return 649.9
end
now = 1160
assert(env.GetDesire() == 0.37)
env.Think()
assert(lines[7] and lines[7]:find('mid-candidate', 1, true))
assert(lines[8] and lines[8]:find('none none 649 - 2', 1, true), 'after T1 falls, report range and tier of the standing T2')
now = 1500
env.GetDesire()
env.Think()
assert(#lines == 10, 'trace includes the 25-minute cutoff')
now = 1510
env.GetDesire()
env.Think()
assert(#lines == 10 and thinkCount == 4, 'trace stops after cutoff without stopping execution')
cfg.TraceEngineDispatch = false
now = 1180
assert(env.GetDesire() == 0.37)
env.Think()
assert(#lines == 10 and thinkCount == 5, 'disabled trace leaves mode behavior unchanged')
-- Exercise the production mid adapter with shadow actually on. The score and
-- Think remain the legacy results, and an expired assignment is not reused.
local oldRequire, offered = env.require, {}
env.require = function(name)
    if name == 'bots/FunLib/team_task_shadow' then
        return {Capture=function(settings, hero, source, build, desire)
            assert(settings.TraceTeamTaskShadow and hero == bot and source == 'mid')
            offered[#offered+1] = build(desire) or false
        end}
    end
    return oldRequire(name)
end
cfg.TraceTeamTaskShadow = true
secondTower.GetLocation = function() return {x=30,y=40} end
bot.GetCurrentMovementSpeed = function() return 300 end
bot.HasModifier = function() return false end
env.GetUnitToLocationDistance = function() return 2400 end
bot._defend = {waveClearLane=2, waveClearTower=secondTower, waveClearCover=true, waveClearTeleport={x=30,y=40}}
bot.ohaOuterTowerHoldUntil = now + 1
assert(env.GetDesire() == 0.37)
env.Think()
assert(thinkCount == 6)
assert(offered[1].kind == 'mid-cover' and offered[1].key == 'mid@30,40' and offered[1].eta == 8)
now = now + 2
assert(env.GetDesire() == 0.37 and offered[2] == false)
print('PASS: engine probe uses external settings and passes the production console filter')

-- Trace records the selected point and branch, even for a repeated order.
local beforeBreath = #lines
probe.BreathOrder({}, nil)
assert(#lines == beforeBreath, 'disabled Breath trace must not read arguments')
local aim = {x=130.25, y=-98.25}
probe.BreathOrder({TraceEngineDispatch=true}, bot, 'held-wave', aim, 800, 779, 2, 'tower1_top', true)
probe.BreathOrder({TraceEngineDispatch=true}, bot, 'generic-creep', aim, 800, 831, 0, nil, false)
assert(lines[beforeBreath+1]:find('held-wave 130 -99 800 779 2 tower1_top true', 1, true))
assert(lines[beforeBreath+2]:find('generic-creep 130 -99 800 831 0 - false', 1, true))

-- The match cutoff must survive the production quiet-console filter.
env.TEAM_RADIANT = 2
env.GetTeamMember = function() return bot end
bot.GetAssignedLane = function() return 1 end
local beforeClock = #lines
now = 894
local clock15 = {TraceSideTrialClock=true, SideTrialMinutes=15}
probe.SideTrialClock({}, nil)
assert(#lines == beforeClock)
probe.SideTrialClock(clock15, bot)
assert(#lines == beforeClock + 1 and string.find(lines[#lines], '[OHA side15 clock] 894.000 p=3 lane=1', 1, true))
now = 899.6
env.GetTeamMember = function() return nil end
probe.SideTrialClock(clock15, bot)
assert(#lines == beforeClock + 2, 'alternate Radiant hero emits near cutoff')
now = 899.7
probe.SideTrialClock(clock15, bot)
assert(#lines == beforeClock + 2, 'subsecond cap applies')
now = 900.2
probe.SideTrialClock(clock15, bot)
assert(string.find(lines[#lines], '[OHA side15 clock] 900.200', 1, true))

local screen = {TraceSideTrialClock=true}
local beforeScreen = #lines
now = 599.8
probe.SideTrialClock(screen, bot)
assert(#lines == beforeScreen + 1 and lines[#lines]:find('599.800', 1, true))
now = 600.3
probe.SideTrialClock(screen, bot)
assert(#lines == beforeScreen + 2 and lines[#lines]:find('600.300', 1, true))
now = 631
probe.SideTrialClock(screen, bot)
assert(#lines == beforeScreen + 2, 'the ten-minute screen clock expires')
