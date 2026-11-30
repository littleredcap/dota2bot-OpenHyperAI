local file = assert(io.open('bots/FunLib/jmz_func.lua', 'rb'))
local source = file:read('*a')
file:close()
local start = assert(source:find('function J.IsOpeningSideWaveScreened', 1, true))
local finish = assert(source:find('function J.GetOuterTowerThreat', start, true))
local function yes() return true end
local function no() return false end
local function location(x, y) return function() return {x=x, y=y} end end
local function hero(lane)
    return {hp=1, IsBot=yes, IsIllusion=no, IsChanneling=no, HasModifier=no,
        WasRecentlyDamagedByAnyHero=no, GetAssignedLane=function() return lane end}
end
local function creep(x, y, visible)
    return {hp=1, GetUnitName=function() return 'npc_dota_creep_goodguys_melee' end,
        GetLocation=location(x, y), CanBeSeen=visible and yes or no}
end
local tower = {GetUnitName=function() return 'npc_dota_goodguys_tower1_bot' end, GetLocation=location(4860, -6379)}
local players = {hero(3), hero(3)}
local wave = {creep(5678,-5635,true), creep(5808,-5428,true)}
local j = {GetAlliesNearLoc=function() return players end, GetHP=function(unit) return unit.hp end,
    IsValid=yes, IsValidHero=yes, IsRetreating=no, IsDisabled=no}
local env = {J=j, LANE_TOP=1, LANE_BOT=3, UNIT_LIST_ALLIED_CREEPS=1,
    IsLocationVisible=yes, GetUnitList=function() return wave end}
setmetatable(env, {__index=_G})
setfenv(assert(loadstring(source:sub(start, finish-1))), env)()
local data={count=1, near=0, eta=3.81, towerHP=1, damageRate=0, waveSize=4, clearAt={x=6054,y=-5130}}
local function case(extra, when, lane)
    local s={}
    for k,v in pairs(data) do s[k]=v end
    for k,v in pairs(extra or {}) do s[k]=v end
    return j.IsOpeningSideWaveScreened(tower, lane or 3, s, when or 29.43)
end
assert(case(), 'one distant escort, both residents and two local screen creeps can stay on lane')
assert(not case({underAttack=true}), 'real tower attack always passes through to defense')
assert(not case({briefHold=true}), 'recent tower hit must retain defense')
assert(not case({siege=true}), 'do not suppress summons or catapult')
assert(not case({near=1}), 'near hero can dive now')
assert(not case({count=2}), 'do not generalize one escort to two')
assert(not case({eta=0}), 'do not reinterpret unknown or emergency ETA')
assert(not case({damageRate=10}), 'observed tower loss is never speculative')
assert(not case({towerHP=0.80}), 'only an intact opening tower')
assert(not case({waveSize=1}), 'not a confirmed wave')
assert(not case(nil, 45), 'no filtering after opening contact')
assert(not case(nil, 29.43, 2), 'never defer mid here')
env.IsLocationVisible=no
assert(not case(), 'unknown enemy clear point')
env.IsLocationVisible=yes
players[2].IsChanneling=yes
assert(not case(), 'only one available defender')
players[2].IsChanneling=no
players[2].hp=0.55
assert(not case(), 'wounded second resident is not covering')
players[2].hp=1
wave[2]=creep(5808,-5428,false)
assert(not case(), 'a fogged allied unit cannot prove a screen')
wave[2]=creep(5150,-6100,true)
assert(not case(), 'second creep has not reached the intercept zone')
wave[2]=creep(5500,-5000,true)
assert(not case(), 'a second creep in another corridor cannot prove a screen')
assert(source:find('not sight.openingScreened and',1,true), 'shared planner observes the same classification')
local mode=assert(io.open('bots/FunLib/aba_defend.lua','rb'))
assert(mode:read('*a'):find('not threat.openingScreened and score > 0',1,true), 'alternate automated siege observes it too')
mode:close()
print('PASS: opening defense leaves a visible screened side wave in lane, without inhibiting actual or uncertain defense')
