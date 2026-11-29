local lines, now = {}, 10
local cfg = {TraceEngineDispatch=true}
local bundled = {TraceEngineDispatch=false}
local bot, thinkCount
local env = setmetatable({
    DotaTime = function() return now end,
    CDOTA_Bot_Script = {}, package = false,
    LANE_MID = 2, TOWER_MID_1 = 1,
    GetBot = function() return bot end,
    GetTower = function() return nil end,
    GetScriptDirectory = function() return 'bots' end,
    print = function(line) lines[#lines+1] = line end,
}, {__index = _G})
local probe = setfenv(assert(loadfile('bots/FunLib/engine_probe.lua')), env)()
env.require = function(path)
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
cfg.TraceEngineDispatch = false
now = 605
assert(env.GetDesire() == 0.37)
env.Think()
assert(#lines == 6 and thinkCount == 2, 'disabled trace leaves mode behavior unchanged')
print('PASS: engine probe uses external settings and passes the production console filter')
