local lines, now = {}, 10
local env = setmetatable({
    DotaTime = function() return now end,
    print = function(line) lines[#lines+1] = line end,
}, {__index = _G})
local probe = setfenv(assert(loadfile('bots/FunLib/engine_probe.lua')), env)()
probe.Emit({}, nil, 'disabled', 1)
assert(#lines == 0, 'disabled probe must not access the bot')
local bot = {
    IsAlive = function() return true end, IsIllusion = function() return false end,
    GetPlayerID = function() return 3 end, GetUnitName = function() return 'npc_dota_hero_dragon_knight' end,
    GetActiveMode = function() return 28 end, GetActiveModeDesire = function() return 0.92 end,
    GetCurrentActionType = function() return 0 end, NumQueuedActions = function() return 1 end,
    GetLocation = function() return {x=3,y=-2} end,
}
local config = {TraceEngineDispatch=true}
probe.Emit(config, bot, 'candidate', 2, 0.86, nil, false)
assert(lines[1]:find('mode=28 desire=0.920 action=0 q=1 pos=3,-2 0.86 nil false', 1, true))
probe.Emit(config, bot, 'candidate', 2)
probe.Emit(config, bot, 'send', 2)
assert(#lines == 2, 'rate limit independently per event')
now = 12
probe.Emit(config, bot, 'candidate', 2)
now = 0
probe.Emit(config, bot, 'candidate', 2)
assert(#lines == 4, 'trace resumes at the boundary and after a clock reset')
print('PASS: opt-in engine probe preserves fields and rate limits per event')
