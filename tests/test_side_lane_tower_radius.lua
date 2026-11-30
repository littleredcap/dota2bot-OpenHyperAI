local file = assert(io.open('bots/FunLib/side_lane_tower_safety.lua', 'rb'))
local source = file:read('*a')
file:close()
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
local safety = setfenv(assert(loadstring(source)), ctx)()
local function eligible(u, t, e) return safety.CanKeepLane(ctx.J, u, t, e) end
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
bot.GetActiveMode = value(1)
ctx.J.Customize = {TestSideLaneTowerRadius = true}
assert(not safety.ShouldEscape(ctx.J, bot, tower, {enemy}), 'enabled safe position stays with the lane owner')
ctx.J.Customize.TestSideLaneTowerRadius = false
assert(safety.ShouldEscape(ctx.J, bot, tower, {enemy}), 'disabled policy preserves legacy behavior')
ctx.J.Customize = nil
assert(safety.ShouldEscape(ctx.J, bot, tower, {enemy}), 'missing effective settings preserve legacy escape')
ctx.J.Customize = {TestSideLaneTowerRadius = true}
enemy.GetAttackTarget = value(bot)
assert(safety.ShouldEscape(ctx.J, bot, tower, {enemy}), 'enabled trial never suppresses actual adversary focus')

local function read(path)
    local f = assert(io.open(path, 'rb')); local s = f:read('*a'); f:close(); return s
end
local farm = read('bots/mode_farm_generic.lua')
local retreat = read('bots/mode_retreat_generic.lua')
for _, branch in ipairs({'long-primary','short-primary','long-secondary','short-secondary'}) do
    assert(farm:find("hEnemyHeroList, '" .. branch .. "')",1,true), 'all farm fixed-radius copies must defer: ' .. branch)
end
assert(farm:find('SideTowerSafety.ShouldEscape(J, unit, tower, enemies)',1,true), 'farm and retreat share the guard')
assert(retreat:find('SideTowerSafety.ShouldEscape(J, bot, nEnemyTowers[1], hEnemyHeroList)',1,true), 'retreat uses the same guard')
assert(farm:find("'side-farm-tower-radius-config'",1,true) and retreat:find("'side-tower-radius-config'",1,true))
print('PASS: farm and retreat share effective side T1 radius policy and keep live risk and legacy fallback')
