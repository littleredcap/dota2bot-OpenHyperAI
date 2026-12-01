local function read(path)
    local f = assert(io.open(path))
    local s = f:read('*a'); f:close()
    return s
end
local source = read('bots/FunLib/jmz_func.lua')
local body = assert(source:match('(function J.GetSideLaneTradeWhileReserved%b().-)-- Apply the same visible'))
local target = {CanBeSeen=function() return true end, GetActualIncomingDamage=function() return 80 end}
local creep = {CanBeSeen=function() return true end}
local hpLater, valuable, deny, danger, committed, reachable, phase, windup, hpNow = 35, false, false, false, false, true, true, 0.28, 120
local bot = {GetAssignedLane=function() return 1 end, IsDisarmed=function() return false end, GetLocation=function() return 0 end,
    GetAttackRange=function() return 600 end, GetNearbyLaneCreeps=function() return {} end, GetNearbyTowers=function() return {} end,
    GetNearbyHeroes=function() return {} end, GetHealth=function() return 500 end, GetSecondsPerAttack=function() return 1.25 end}
local J = {IsInLaningPhase=function() return phase end, IsRetreating=function() return false end,
    HasPendingLaningLastHit=function() return committed end, GetVisibleLaneClash=function() return 50 end,
    GetLastSeenEnemiesNearLoc=function() return {} end, GetLaningHarassTarget=function() return target end,
    GetAttackProDelayTime=function(_,t) if t==target then return 0.48,windup,0 end; return 0.42,0.25 end,
    GetVisibleThreatAt=function() return 10,danger end, GetLaningDenyTarget=function() return nil,deny end,
    GetLaningAttackDamage=function() return 75 end, IsValid=function() return true end, CanBeAttacked=function() return true end,
    IsInRange=function(_,_,range) return reachable or range>600 end, IsCore=function() return true end,
    CanSupportTakeLaneLastHit=function() return true end, GetLaneCreepGoldValue=function() return 40,valuable end}
local scope=setmetatable({J=J,LANE_TOP=1,LANE_BOT=3, BOT_MODE_NONE=0, DAMAGE_TYPE_PHYSICAL=1,
    GetUnitToLocationDistance=function() return 30 end, LaneTradeCreepHarm=function() return 10 end,
    GetLaneAttackers=function() return {} end, LaneAttackDamage=function() return 70 end,
    GetLaneCreepHealthAt=function(_,t) return t<1 and hpNow or hpLater end,
    CanReserveLaneCreepShot=function() return true end}, {__index=_G})
setfenv(assert(loadstring(body)),scope)()
local function choose(list) return J.GetSideLaneTradeWhileReserved(bot,list or {creep},{target}) end
assert(choose()==target)
hpLater=0; assert(not choose()); hpLater=35
valuable=true; assert(not choose()); valuable=false
deny=true; assert(not choose()); deny=false
danger=true; assert(not choose()); danger=false
committed=true; assert(not choose()); committed=false
reachable=false; assert(not choose()); reachable=true
windup=0.8; assert(not choose()); windup=0.28
assert(not choose({creep,creep}))
assert(choose()==target)
local lane=read('bots/mode_laning_generic.lua')
local branch=assert(lane:match('(\tif reserve then\r?\n\t\tlocal poke.-)\r?\n\r?\n\tlocal positionSeqBefore'))
local sent, held=0,0
scope.bot=bot
scope.reserve=true; scope.nEnemyCreeps={creep}; scope.nInRangeEnemy={target}
scope.LaneCamp={}
scope.IssueLaneTradeShot=function(t,c,why) assert(t==target and why=='side-reserve-poke');sent=sent+1 end
J.HoldLaningAttack=function() held=held+1 end
local dispatch=setfenv(assert(loadstring(branch)),scope)
dispatch(); assert(sent==1 and held==0)
hpLater=0; dispatch(); assert(sent==1 and held==1)
-- Exercise the real shared attack estimator at the trade boundary.
local attackDamageBody = assert(source:match('(function J.GetLaningAttackDamage%b().-)local function LaneAttackDamage'))
scope.ITEM_SLOT_TYPE_MAIN=1
local quelling, strikeReady, attackRange, rawCreepDamage, heroDamage, retaliation = true, false, 150, nil, nil, 48
local heroName='npc_dota_hero_dragon_knight'
bot.GetAttackDamage=function() return 70 end
bot.GetHealth=function() return 400 end
bot.GetAttackRange=function() return attackRange end
bot.FindItemSlot=function(_,name) assert(name=='item_quelling_blade'); return quelling and 0 or -1 end
bot.GetItemSlotType=function(_,slot) return slot==0 and 1 or 0 end
bot.GetUnitName=function() return heroName end
bot.GetAbilityByName=function(_,name)
    assert(name=='skeleton_king_mortal_strike')
    return {IsTrained=function() return true end, IsActivated=function() return true end,
        IsCooldownReady=function() return strikeReady end, GetSpecialValueInt=function() return 150 end}
end
target.GetActualIncomingDamage=function(_,damage) heroDamage=damage; return damage end
J.GetVisibleThreatAt=function() return retaliation,false end
scope.LaneTradeCreepHarm=function() return 0 end
scope.LaneAttackDamage=function(_,_,damage) rawCreepDamage=damage; return damage end
hpNow,hpLater=100,75
setfenv(assert(loadstring(attackDamageBody)),scope)()
assert(not choose() and heroDamage==70, 'Quelling Blade must not turn an unsafe hero poke into a safe trade')
retaliation=44
assert(choose()==target and heroDamage==70 and rawCreepDamage==78, 'creep follow-up still includes melee Quell')
attackRange,hpLater=600,73
assert(choose()==target and heroDamage==70 and rawCreepDamage==74, 'ranged Quell belongs only to the creep attack')
quelling=true; hpLater=60; heroName='npc_dota_hero_skeleton_king'; attackRange=150; retaliation=48
assert(not choose() and heroDamage==70, 'cooling-down Mortal Strike is not credited to the poke')
strikeReady=true
assert(choose()==target and heroDamage==105 and rawCreepDamage==113, 'ready Mortal Strike is retained on heroes and creeps')
print('PASS: reserved ordinary last hits allow only a bounded poke with a collectible second swing')
