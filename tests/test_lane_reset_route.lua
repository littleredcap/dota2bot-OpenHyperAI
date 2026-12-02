local route = dofile('bots/FunLib/lane_reset_route.lua')
local policy = dofile('bots/FunLib/combat_recovery_choice.lua')
local tower = {GetLocation=function() return 680 end,GetHealth=function() return 900 end,GetMaxHealth=function() return 1000 end}
local hp, hidden, wall, seen, control, harm, ruptured, stun = 0.51, nil, nil, false, false, 2, false
local bot = {
    IsRooted=function() return false end, GetLocation=function() return 0 end, GetCurrentMovementSpeed=function() return 300 end,
    GetHealth=function() return 510 end, IsMagicImmune=function() return false end, GetNearbyTowers=function() return {tower} end,
    HasModifier=function(_, name) return name == 'modifier_bloodseeker_rupture' and ruptured end,
}
local J = {
    IsInLaningPhase=function() return true end, GetHP=function() return hp end,IsValidBuilding=function() return true end,
    AdjustLocationWithOffsetTowardsFountain=function(loc, offset) return loc-offset end,
    GetLastSeenEnemiesNearLoc=function() return seen and {1} or {} end,
    IsStunProjectileIncoming=function() return stun end,
    GetCreepAttackProjectileWillRealDamage=function() return 7 end,
    VectorTowards=function(a,b,d) return a+d end, GetEnemiesNearLoc=function() return {} end,
    GetVisibleThreatAt=function() return harm, control end,
}
local function get()
    return route.Find(J,policy,bot,function(p) return p~=hidden end,function(p) return p~=wall end,
        function(a,b) return math.abs(b-a) end)
end
local point, reason, damage = get()
assert(point==360 and reason=='verified-local-exit' and damage==17)
hp=0.16; assert(not get()); hp=0.51
hidden=180; assert(not get()); hidden=nil
wall=90; assert(not get()); wall=nil
seen=true; assert(not get()); seen=false
control=true; assert(not get()); control=false
harm=30; assert(not get()); harm=2
ruptured=true; assert(not get()); ruptured=false
stun=true; assert(not get()); stun=false
assert(get()==360)

-- Execute the actual item-dispatch function: it must submit the walk rather
-- than just dropping TP, while uncertainty/other reasons keep the old order.
local f=assert(io.open('bots/ability_item_usage_generic.lua'))
local source=f:read('*a');f:close()
assert(source:find('return BOT_ACTION_DESIRE_HIGH, tpLoc, sCastType, sCastMotive, nil, nil, nil, true',1,true))
local body=assert(source:match('(local function UseConsideredItem%b().-)local function ItemUsageComplement'))
local walked, tps, permitted = nil,0,true
local receive = {Action_MoveToLocation=function(_,loc) walked=loc end,
    Action_UseAbilityOnLocation=function()tps=tps+1 end}
local env=setmetatable({bot=receive, J={Customize={}, TraceLaneTeleport=function() end},
    X={},concealmentFade={},
    WalkInsteadOfPursuitReset=function() if permitted then receive:Action_MoveToLocation(360); return true end end}, {__index=_G})
dofile('tests/helpers/action_owner.lua')(env,env.J)
local from=assert(source:find('function X.SetUseItem(',1,true))
local to=assert(source:find('function X.IsWithoutSpellShield(',from,true))
setfenv(assert(loadstring(source:sub(from,to-1))),env)()
local fn=setfenv(assert(loadstring(body .. '\nreturn UseConsideredItem')),env)()
local choice={name='item_tpscroll',pursuitReset=true,slot=15,item={},target=360,castType='ground'}
assert(fn(choice)==16 and walked==360 and tps==0)
permitted=false; walked=nil; assert(fn(choice)==16 and walked==nil and tps==1)
permitted=true; choice.pursuitReset=false; assert(fn(choice)==16 and walked==nil and tps==2)
print('PASS: a verified local exit replaces selected pursuit TP, while emergency and unknown cases preserve all existing escapes')
