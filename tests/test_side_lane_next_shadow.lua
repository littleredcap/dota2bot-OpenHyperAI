local t, prints, condition, allyGap, health = 220, {}, 'normal', -30, 50
LANE_TOP, LANE_BOT, DAMAGE_TYPE_PHYSICAL = 1, 3, 1
function DotaTime() return t end
function GetScriptDirectory() return 'bots' end
local function u(id)
    return {GetPlayerID=function() return id end, IsAlive=function() return true end,
        GetAttackRange=function() return id == 4 and 600 or 150 end,
        IsCastingAbility=function() return false end, IsUsingAbility=function() return false end,
        IsChanneling=function() return false end, IsDisarmed=function() return false end,
        GetNearbyHeroes=function() return {} end, GetNearbyTowers=function() return {} end, HasModifier=function() return false end,
        GetLocation=function() return {x=2, y=1} end, GetHealth=function() return 870 end}
end
local bot, ally = u(0), u(4)
local creep = {CanBeSeen=function() return condition ~= 'fog' end,
    GetLocation=function() return {x=1100,y=430} end, GetHealth=function() return health end,
    GetUnitName=function() return 'test_ranged' end, GetActualIncomingDamage=function(_, d) return d end}
function GetUnitToUnitDistance(a) return a == bot and 995 or 600 + allyGap end
function IsLocationVisible() return true end
local J = {Customize={TraceEngineDispatch=true,TraceLaneNextShadow=true},
    IsCore=function(b) return b==bot end, IsValidHero=function(b) return b~=nil end,
    IsValid=function() return true end, CanBeAttacked=function() return true end,
    GetLaneCreepGoldValue=function() return 1,true end, GetLanePartner=function() return ally end,
    IsRetreating=function(b) return b == ally and condition == 'retreat' end,
    IsDisabled=function() return false end, GetAttackProDelayTime=function() return 0.63 end,
    GetEnemiesNearLoc=function() return {} end, GetLastSeenEnemiesNearLoc=function() return {} end,
    GetVisibleThreatAt=function() return 15, condition == 'control' end,
    IsValidBuilding=function() return false end, GetLaningAttackDamage=function() return 68 end}
local name='test_ranged'
creep.GetUnitName=function() return name end
ally.IsHero=function() return true end
ally.GetUnitName=function() return 'npc_dota_hero_shadow_shaman' end
ally.GetAttackDamage=function() return 68 end
ally.FindItemSlot=function() return -1 end
ally.GetItemSlotType=function() return 0 end
local estimator=assert(io.open('bots/FunLib/jmz_func.lua'))
local body=assert(estimator:read('*a'):match('(function J.GetLaningAttackDamage%b().-)function J.IsFinishingLaningAttack'))
estimator:close()
local scope=setmetatable({J=J, ITEM_SLOT_TYPE_MAIN=1}, {__index=_G})
setfenv(assert(loadstring(body)),scope)()
local original = require
require=function(name)
    assert(name == 'bots/FunLib/engine_probe')
    return {Emit=function(_config,_bot,event,_interval, ...) prints[#prints+1]={event,...} end}
end
local shadow=dofile('bots/FunLib/lane_next_shadow.lua')
local function status(want)
    assert(prints[#prints][12] == want, tostring(prints[#prints][12])..' not '..want)
end
J.Customize.TraceLaneNextShadow=false
shadow.Observe(J,bot,LANE_TOP,{creep})
assert(#prints==0, 'shadow is not enabled by engine trace alone')
J.Customize.TraceLaneNextShadow=true
shadow.Observe(J,bot,LANE_TOP,{creep})
status('lethal-now')
assert(prints[#prints][7]=='outside' and prints[#prints][13]==-30 and prints[#prints][14]==630)
shadow.Observe(J,bot,LANE_TOP,{creep})
assert(#prints==1, 'same high-value creep is logged only once and repeat is throttled')
t=t+2; health=100; shadow.Observe(J,bot,LANE_TOP,{creep}); status('in-range')
t=t+2; condition='control'; shadow.Observe(J,bot,LANE_TOP,{creep}); status('danger')
t=t+2; condition='retreat'; shadow.Observe(J,bot,LANE_TOP,{creep}); status('busy')
t=t+2; condition='normal'; allyGap=70; shadow.Observe(J,bot,LANE_TOP,{creep}); status('outside')
t=t+2; condition='fog'; shadow.Observe(J,bot,LANE_TOP,{creep})
assert(prints[#prints][1]=='lane-next-shadow-empty', 'fog creep cannot be measured')
local n=#prints
t=300; shadow.Observe(J,bot,2,{creep}); t=720; shadow.Observe(J,bot,LANE_TOP,{creep})
assert(#prints==n, 'no middle or beyond 12 minutes')
t=330; health,condition,allyGap,name=50,'normal',-30,'npc_dota_badguys_siege'
shadow.Observe(J,bot,LANE_TOP,{creep}); status('in-range')
t=t+2; ally.GetAttackCombatProficiency=function() return 0.75 end
shadow.Observe(J,bot,LANE_TOP,{creep}); status('lethal-now')
require=original
print('PASS: LANE-NEXT shadow is read-only and separates position, timing, and unsafe handoffs.')
