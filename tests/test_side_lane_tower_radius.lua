local file = assert(io.open('bots/mode_retreat_generic.lua', 'rb'))
local source = file:read('*a')
file:close()
local start = assert(source:find('local function CanKeepSideLaneOutsideEnemyT1(', 1, true))
local stop = assert(source:find('function X.ShouldRun()', start, true))
local function value(v) return function() return v end end
local bot = {hp = .95, GetAssignedLane = value(3), GetActiveMode = value(1),
    WasRecentlyDamagedByAnyHero = value(false)}
local tower = {CanBeSeen = value(true), GetAttackRange = value(700), GetUnitName = value('npc_dota_badguys_tower1_bot'),
    GetAttackTarget = value({}), distance = 811}
local enemy = {CanBeSeen = value(true), GetAttackTarget = value(nil), distance = 579}
local ctx = {
    BOT_MODE_LANING = 1, LANE_TOP = 1, LANE_BOT = 3,
    J = {IsValidBuilding = function(t) return t == tower end, IsValidHero = function(e) return e == enemy end,
        GetHP = function(u) return u.hp end},
    GetUnitToUnitDistance = function(_, u) return u.distance end,
}
setmetatable(ctx,{__index=_G})
local eligible = setfenv(assert(loadstring(source:sub(start, stop-1) .. 'return CanKeepSideLaneOutsideEnemyT1')), ctx)()
assert(eligible(bot,tower,{enemy}), 'safe R129-like geometry keeps the existing lane choice')
local focus = tower.GetAttackTarget
tower.GetAttackTarget = value(bot)
assert(not eligible(bot,tower,{enemy}), 'existing tower focus on the bot keeps the retreat')
tower.GetAttackTarget = value(nil)
assert(not eligible(bot,tower,{enemy}), 'unknown tower focus does not count as a safe observation')
tower.GetAttackTarget = focus
tower.distance = 800
assert(not eligible(bot,tower,{enemy}), 'tower range plus buffer stays protected')
tower.distance = 811
enemy.distance = 480
assert(not eligible(bot,tower,{enemy}), 'near enemy retains withdrawal')
enemy.distance = 579
enemy.GetAttackTarget = value(bot)
assert(not eligible(bot,tower,{enemy}), 'visible enemy focus retains withdrawal')
enemy.GetAttackTarget = value(nil)
bot.WasRecentlyDamagedByAnyHero = value(true)
assert(not eligible(bot,tower,{enemy}), 'recent hero damage retains withdrawal')
bot.WasRecentlyDamagedByAnyHero = value(false)
bot.hp = .60
assert(not eligible(bot,tower,{enemy}), 'low HP retains existing guard')
bot.hp = .95
tower.CanBeSeen = value(false)
assert(not eligible(bot,tower,{enemy}), 'do not infer safety from fog')
tower.CanBeSeen = value(true)
bot.GetAssignedLane = value(2)
assert(not eligible(bot,tower,{enemy}), 'mid unchanged')
bot.GetAssignedLane = value(1)
assert(not eligible(bot,tower,{enemy}), 'do not relax a tower in another lane')
tower.GetUnitName = value('npc_dota_badguys_tower1_top')
assert(eligible(bot,tower,{enemy}), 'top behaves the same as bottom')
bot.GetActiveMode = value(2)
assert(not eligible(bot,tower,{enemy}), 'no change when chasing or in other modes')
assert(source:find("if not Customize.TestSideLaneTowerRadius",1,true), 'experiment remains opt-in')
print('PASS: side lane may keep a safe position outside a visible T1, preserving danger, fog and non-laning cases')
