local f = assert(io.open('bots/FunLib/jmz_func.lua', 'rb'))
local source = f:read('*a')
f:close()
local J = {}
local active, owned, visible, equipped, impact, quellingCasterTeam, creepTeam = true, true, true, true, 0.30, 2, 3
local creep = {
    GetTeam=function() return creepTeam end, GetHealth=function() return 76 end,
    GetHealthRegen=function() return 0 end,
    GetActualIncomingDamage=function(_, damage) return damage end,
}
local caster = {
    ohaLaningAttackTarget=creep,
    GetTeam=function() return quellingCasterTeam end, GetAttackTarget=function() return creep end,
    CanBeSeen=function() return visible end, GetAttackDamage=function() return 70 end,
    GetItemSlotType=function() return equipped and 1 or 0 end, FindItemSlot=function() return 0 end,
    GetAttackRange=function() return 150 end, GetUnitName=function() return 'npc_dota_hero_dragon_knight' end,
    GetAttackCombatProficiency=function() return 1 end,
}
J.GetTotalAttackWillRealDamage=function() return 0 end
J.IsAttacking=function() return active end
J.HasPendingLaningLastHit=function() return owned end
J.GetAttackProDelayTime=function() return impact, impact end
local env=setmetatable({J=J,ITEM_SLOT_TYPE_MAIN=1,DAMAGE_TYPE_PHYSICAL=1,
    GetBot=function() return {GetTeam=function() return 2 end} end}, {__index=_G})
local damage = assert(source:match('(function J.GetLaningAttackDamage%b().-)function J.IsFinishingLaningAttack'))
local forecast = assert(source:match('(local function GetLaneCreepHealthAt%b().-)local function CanReserveLaneCreepShot'))
local forecastHealth=setfenv(assert(loadstring(damage..forecast..'return GetLaneCreepHealthAt')),env)()
local function health() return forecastHealth(creep, 0.5, {caster}) end
assert(health()==-2, 'the owned, visible, timely windup includes Quell on an enemy creep')
equipped=false; assert(health()==6); equipped=true
impact=0.48; assert(health()==-2, 'a hit before our .50 impact still counts inside the final tick')
impact=0.52; assert(health()==76, 'a genuinely later hit cannot erase the earlier opportunity'); impact=0.30
creepTeam=2; assert(health()==6); creepTeam=3
owned=false; assert(health()==6); owned=true
active=false; assert(health()==6); active=true
visible=false; assert(health()==6); visible=true
quellingCasterTeam=3; creepTeam=2; assert(health()==6)
assert(forecastHealth(creep,0.5,{caster},caster)==76)
local tower = {GetAttackTarget=function() return creep end, GetTeam=function() return 2 end,
    GetAttackDamage=function() return 80 end, GetUnitName=function() return 'npc_dota_goodguys_tower1_top' end}
local evidence={}
assert(forecastHealth(creep,0.5,{tower},nil,evidence)==forecastHealth(creep,0.5,{tower}),
    'observing the counted source must not change the forecast')
assert(evidence.heroSources and evidence.heroSources:find('npc_dota_goodguys_tower1_top@2:0.300/0.300:true,false',1,true),
    'the historical hero-windup bucket includes towers: retain the actual counted source')
print('PASS: confirmed allied last-hit windups use enemy-creep Quell without changing late or unknown-hit forecasts')
