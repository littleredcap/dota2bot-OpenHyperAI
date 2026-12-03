local f = assert(io.open('bots/FunLib/jmz_func.lua','rb'))
local src=f:read('*a');f:close()
local a=assert(src:find('function J.GetSideLaneReturnPoint',1,true))
local b=assert(src:find('function J.GetLaningManaShortfall',a,true))
local noop=function() return false end
local function empty() return {} end
local function toward(a,b,d) return a + (b>=a and d or -d) end
local function entity(x,name)
    return {x=x, GetLocation=function(self) return self.x end,
        GetUnitName=function() return name or 'npc_dota_creep_test_melee' end,
        CanBeSeen=function(self) return not self.hidden end}
end
local bot=entity(200)
local ally=entity(1700)
local tower=entity(0)
local wave=entity(2250)
local cover=entity(2000)
local attacker={}
local state={hp=0.9}
local function distance(a,b) return math.abs(a-b) end
local function hostile(x,r) return state.enemy and distance(x,state.enemy)<r and {attacker} or {} end
bot.DistanceFromFountain=function() return state.fountainDistance or 4500 end
bot.WasRecentlyDamagedByAnyHero=function() return state.hit end
bot.HasModifier,ally.HasModifier=noop,noop
bot.GetTeam=function() return 2 end
bot.GetAttackRange=function() return 150 end
local j={IsInLaningPhase=function() return not state.laneEnded end,IsCore=function(unit) return unit~=bot or not state.support end,IsModeTurbo=noop,
    GetHP=function(unit) return unit==bot and state.hp or state.allyHP or 0.9 end,
    GetMP=function() return state.mp or 1 end,
    IsDisabled=noop, IsValidBuilding=function(x) return x==tower or x~=nil and x==state.rearTower end, IsValid=function(x) return x~=nil end,
    IsKeyWordUnit=function(word, unit) return unit:GetUnitName():find(word,1,true) ~= nil end,
    IsValidHero=function(x) return x==ally end, GetLanePartner=function() return ally end,
    IsRetreating=noop, GetLocationTowardDistanceLocation=function(unit,b,d) return toward(unit:GetLocation(),b,d) end,VectorTowards=toward,
    GetLocationToLocationDistance=distance,GetEnemiesNearLoc=hostile,
    AdjustLocationWithOffsetTowardsFountain=function(x,d) return x-d end,
    IsInRange=function(a,b,r) return distance(a.x,b.x) <= r end,
    GetLastSeenEnemiesNearLoc=hostile}
local env=setmetatable({J=j,GetScriptDirectory=function()return 'bots'end,TEAM_RADIANT=2,LANE_TOP=1,LANE_BOT=2,TOWER_TOP_1=1,TOWER_BOT_1=2,TOWER_TOP_2=3,TOWER_TOP_3=5,
    UNIT_LIST_ENEMY_CREEPS=1,UNIT_LIST_ALLIED_CREEPS=2,DotaTime=function() return state.time or 300 end,
    GetUnitList=function(k) return k==1 and {wave} or {cover} end,
    GetTower=function(team,id)
        if team==2 and id==3 then return state.rearTower end
        if team==2 and (id==1 or id==2) then return tower end
    end,GetOpposingTeam=function() return 3 end,
    GetLaneFrontLocation=function() return wave.x end,GetAmountAlongLane=function(_,point) return {distance=0,amount=point} end,
    GetUnitToUnitDistance=function(a,b) return distance(a.x,b.x) end,
    GetUnitToLocationDistance=function(a,b) return distance(a.x,b) end,
    IsLocationPassable=function() return true end,IsLocationVisible=function() return not state.fog end},
    {__index=_G})
setfenv(assert(loadstring(src:sub(a,b-1))),env)()
assert(j.GetSideLaneReturnPoint(bot,1)==1750,'walk back to a screened wave before the last-hit scan can see it')
local waveName = wave.GetUnitName
for _, name in ipairs({'npc_dota_badguys_siege', 'npc_dota_goodguys_siege_upgraded'}) do
    wave.GetUnitName = function() return name end
    assert(j.GetSideLaneReturnPoint(bot,1)==1750,'a visible siege creep still anchors the screened return')
    wave.hidden = true
    assert(not j.GetSideLaneReturnPoint(bot,1),'an unseen siege creep cannot anchor a return')
    wave.hidden = false
end
wave.GetUnitName = function() return 'npc_dota_warlock_golem' end
assert(not j.GetSideLaneReturnPoint(bot,1),'an enemy summon is not a lane wave')
wave.GetUnitName = waveName
bot.ohaLaneSupply={proactive=true,item='item_tango',waitUntil=302,deadline=318}
bot.theCourier={IsNull=noop,IsAlive=function()return not state.courierDead end}
assert(j.GetSideLaneReturnPoint(bot,1)==1750,'a proactive courier top-up cannot veto the safe return to the lane')
bot.ohaLaneSupply.proactive=false
assert(not j.GetSideLaneReturnPoint(bot,1),'a current actual recovery hold still protects the paid delivery')
state.courierDead=true
assert(j.GetSideLaneReturnPoint(bot,1)==1750,'a vanished delivery cannot block the same screened return')
state.courierDead=false
bot.ohaLaneSupply=nil
state.fountainDistance, state.hp, state.mp = 200, 0.99, 0.9
assert(j.GetSideLaneReturnPoint(bot,1)==1750,'a healed side core can start the safe return inside the fountain radius')
state.mp=0.5
assert(not j.GetSideLaneReturnPoint(bot,1),'wait for mana before leaving the fountain')
state.mp, state.hp=0.9,0.75
assert(not j.GetSideLaneReturnPoint(bot,1),'wait for health before leaving the fountain')
state.fountainDistance, state.hp=nil,0.9
state.enemy=1750
local fallback=j.GetSideLaneReturnPoint(bot,1)
assert(fallback and fallback<=1125 or fallback==nil,'threat makes the move smaller or aborts it')
state.enemy=nil;state.hit=true
assert(not j.GetSideLaneReturnPoint(bot,1),'cannot override a live retreat')
state.hit=false;wave.hidden=true
assert(not j.GetSideLaneReturnPoint(bot,1),'do not use hidden wave coordinates')
wave.hidden=false
-- Returning from a large detour can take a different but closer path
-- even when the selected staging point is farther from the bot itself.
bot.x=-7500
assert(j.GetSideLaneReturnPoint(bot,1)==1750,'favor progress toward the wave, not proximity to the bot')
bot.x=-1500
ally.x,cover.x=6000,6000
assert(j.GetSideLaneReturnPoint(bot,1)==0,'without a screen only return to the protected tower')
bot.x=200
ally.x,cover.x=1700,2000
state.fog=true
assert(not j.GetSideLaneReturnPoint(bot,1),'no commitment into a blind endpoint')
state.fog, state.time = false, 620
assert(j.GetSideLaneReturnPoint(bot,1)==1750,'a nearby side core reconnects after ten minutes while still laning')
bot.x=-3500
assert(not j.GetSideLaneReturnPoint(bot,1),'the later return cannot recall a core far from the tower')
bot.x, state.laneEnded = 200, true
assert(not j.GetSideLaneReturnPoint(bot,1),'the late return stops when the laning phase ends')
state.time, state.laneEnded = nil, false
print('PASS: side core reconnects to a visible wave, but not through live threat or fog.')

state.support, state.allyHP, state.time = true, 0.55, 568
bot.GetAttackRange=function() return 400 end
bot.x, wave.x, ally.x = -3100, 1200, 100
assert(j.GetSideLaneReturnPoint(bot,1)==0,'a healthy support rejoins its own tower instead of idling when the core is recovering')
state.enemy = -1550
assert(not j.GetSideLaneReturnPoint(bot,1),'the support cannot cross an enemy on the way to the tower')
state.enemy, state.fountainDistance, state.hp = nil, 500, 0.95
bot.x, wave.x, ally.x = -10000, 2500, -9500
local point, recovered = j.GetSideLaneReturnPoint(bot,1)
assert(point == 0 and recovered, 'a recovered support can leave for its protected tower while the core is still away')
state.fountainDistance, bot.ohaSideLaneReturnUntil = 2500, 600
assert(j.GetSideLaneReturnPoint(bot,1)==0,'keep the tower route after the first step out of the fountain')
state.enemy = -500
assert(not j.GetSideLaneReturnPoint(bot,1),'cancel a recovery route when the tower approach becomes unsafe')
state.fountainDistance, bot.ohaSideLaneReturnUntil, state.hp = nil, nil, 0.9
state.enemy, state.support, state.allyHP, state.time = nil, false, nil, nil

state.fountainDistance, state.hp, state.enemy = 300, 1, 500
bot.x, wave.x, ally.x = -10000, 1500, -9500
assert(j.GetSideLaneReturnPoint(bot,1)==-850,'route behind T1 when the enemy controls its front')
state.enemy, state.rearTower, wave.x = 0, entity(-4000), 1000
assert(j.GetSideLaneReturnPoint(bot,1)==-4000,'leave the fountain for T2 when the T1 route is unsafe')
bot.x, state.fountainDistance, bot.ohaSideLaneReturnUntil = -3500, 4500, 400
assert(not j.GetSideLaneReturnPoint(bot,1),'do not send an already advanced hero back to T2')
state.fountainDistance, state.hp, state.enemy, state.rearTower = nil, 0.9, nil, nil
bot.ohaSideLaneReturnUntil = nil
bot.GetAttackRange=function() return 150 end
bot.x, wave.x, ally.x = 200, 2250, 1700

-- Exercise the production choice of a small retreat versus a real retreat.
bot.GetAssignedLane=function() return 1 end
bot.GetCurrentMovementSpeed=function() return 300 end
bot.IsRooted=noop
bot.WasRecentlyDamagedByTower=noop
attacker.x=2100
attacker.GetAttackRange=function() return 300 end
j.IsSuspiciousIllusion=noop
j.IsValidHero=function(x) return x==ally or x==attacker end
state.fog=false
state.hp=0.58
bot.x=1800
bot.GetHealth = function() return state.hp * 1000 end
j.GetVisibleThreatAt = function() return 0, false end
assert(j.GetSideLaneYieldPoint(bot,{attacker})==1440,'break attack contact with one small backward step')
j.GetVisibleThreatAt = function(_, _, point)
    return point == 1440 and 70 or 0, point == 1440
end
assert(j.GetSideLaneYieldPoint(bot, {attacker}) == 1260,
    'step past an affordable stun that still reaches the first endpoint')
j.GetVisibleThreatAt = function() return 80, true end
assert(not j.GetSideLaneYieldPoint(bot, {attacker}),
    'do not replace retreat when every short endpoint still permits control')
state.hp, state.hit = 0.82, true
j.IsInRange = function(u, enemy, range) return distance(u.x, enemy.x) <= range end
j.GetHeroesTargetingUnit = function() return {attacker} end
j.GetVisibleThreatAt = function(_, _, point) return point == bot.x and 110 or 0 end
assert(j.GetSideLaneYieldPoint(bot, {attacker}, nil, false) == 1440,
    'a healthy melee core breaks repeated attack contact before its blood loss triggers retreat')
j.GetVisibleThreatAt = function() return 45 end
assert(not j.GetSideLaneYieldPoint(bot, {attacker}, nil, false), 'a light poke permits the core to keep farming')
bot.ohaSideLaneYield = {point=1440, expires=302}
bot.x = 1700
assert(j.GetSideLaneYieldPoint(bot, {}, nil, false) == 1440, 'complete a safe step after the pursuer briefly leaves sight')
state.enemy = 1440
assert(not j.GetSideLaneYieldPoint(bot, {}, nil, false), 'abandon the committed waypoint if new danger appears')
state.enemy, state.time = nil, 303
assert(not j.GetSideLaneYieldPoint(bot, {}, nil, false), 'do not restore an expired yielding order')
bot.ohaSideLaneYield, bot.x = nil, 1800

state.support = true
local function hasLink(_, modifier) return modifier == 'modifier_warlock_fatal_bonds' end
bot.HasModifier, bot.GetAttackRange = hasLink, function() return 400 end
j.GetVisibleThreatAt = function(_, _, point) return point == bot.x and 110 or 0 end
assert(not j.GetSideLaneYieldPoint(bot, {attacker}, nil, false), 'a solo support keeps normal lane behavior')
ally.HasModifier = hasLink
assert(j.GetSideLaneYieldPoint(bot, {attacker}, nil, false) == 1440,
    'a linked support can also take the covered retreat step when both laners are taking pressure')
bot.HasModifier, ally.HasModifier, bot.GetAttackRange = noop, noop, function() return 150 end
state.support = false
state.hp=0.35
assert(not j.GetSideLaneYieldPoint(bot,{attacker}),'a low core still commits to the real escape')
state.hp=0.59
state.fog=true
assert(not j.GetSideLaneYieldPoint(bot,{attacker}),'do not select a short retreat into fog')

do
    local caster = entity(2540)
    caster.GetAttackRange = function() return 500 end
    j.IsValidHero = function(x) return x==ally or x==attacker or x==caster end
    state.hp, state.hit, state.fog = 0.60, false, false
    j.GetHeroesTargetingUnit = empty
    local reaches, control, safe = 2, true, true
    j.GetVisibleThreatAt = function(_, _, point)
        if point == bot.x then return 180, control, reaches end
        return safe and 0 or 100, not safe, 0
    end
    local point, avoidControl = j.GetSideLaneYieldPoint(bot, {attacker, caster}, nil, false)
    assert(point == 1440 and avoidControl,
        'yield briefly before the first hit when two visible threats can close with control')
    reaches = 1
    assert(not j.GetSideLaneYieldPoint(bot, {attacker, caster}, nil, false),
        'do not infer a second threat from a raw nearby handle')
    reaches, control = 2, false
    assert(not j.GetSideLaneYieldPoint(bot, {attacker, caster}, nil, false),
        'do not leave before damage for two opponents without imminent control')
    control,safe = true,false
    assert(not j.GetSideLaneYieldPoint(bot, {attacker, caster}, nil, false),
        'let normal retreat handle an unsafe escape corridor')
    state.hp, bot.ohaSideLaneYield = 0.68, {point=1440, expires=302, avoidControl=avoidControl}
    j.GetVisibleThreatAt = function() return 10, true, 0 end
    assert(not j.GetSideLaneYieldPoint(bot, {}, nil, false),
        'do not continue the early short step if the destination gains a hard disable')
    bot.ohaSideLaneYield = nil
    safe,state.hp = true,0.40
    assert(not j.GetSideLaneYieldPoint(bot, {attacker, caster}, nil, false),
        'do not replace a real escape when the core is low')
end

do
    local yes = function() return true end
    local function value(v) return function() return v end end
    local function point(x,y) return {x=x,y=y} end
    local function dist(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
    local origin, rear = point(0,0), point(-900,0)
    local hero = {
        GetAssignedLane=value(2), GetTeam=value(2), GetLocation=value(origin), GetCurrentMovementSpeed=value(300),
        DistanceFromFountain=value(5000), GetHealth=value(600), GetAttackRange=value(150), HasModifier=noop,
        WasRecentlyDamagedByAnyHero=noop, WasRecentlyDamagedByTower=noop, IsRooted=noop, IsMagicImmune=noop,
        GetActualIncomingDamage=function(_,n) return n end,
    }
    local spell = {
        IsNull=noop, IsTrained=yes, IsHidden=noop, IsPassive=noop,
        GetName=value('dragon_knight_dragon_tail'), GetManaCost=value(70), GetBehavior=value(8),
        GetTargetTeam=value(2), GetTargetFlags=value(0), GetCastRange=value(610), GetCastPoint=value(0.2),
        GetAOERadius=value(0), GetDamageType=value(2), GetSpecialValueFloat=value(0),
    }
    local caster, second = {p=point(-180,600),mana=69}, {p=point(1000,0),mana=0}
    for _, foe in ipairs({caster,second}) do
        foe.CanBeSeen=function(self) return not self.hidden end
        foe.IsRooted, foe.IsSilenced, foe.IsDisarmed = yes, noop, noop
        foe.GetCurrentMovementSpeed, foe.GetAttackRange, foe.GetAttackPoint = value(300), value(150), value(0.5)
        foe.GetAttackSpeed = value(1)
        foe.GetStunDuration, foe.NumModifiers, foe.GetModifierName = value(0), value(1), value('modifier_rooted')
        foe.GetModifierRemainingDuration, foe.GetEstimatedDamageToTarget = value(4), value(50)
        foe.GetMana=function(self) return self.mana end
        foe.GetAbilityInSlot=function(_,slot) if slot==0 then return spell end end
    end
    local fraction = 0.60
    local shared = {
        IsCore=yes, IsInLaningPhase=yes, IsValidHero=function(u) return u==caster or u==second end,
        IsDisabled=noop, IsSuspiciousIllusion=noop, GetLanePartner=noop, GetHP=function() return fraction end,
        GetHeroesTargetingUnit=empty, GetLastSeenEnemiesNearLoc=empty, GetFightHardControlRemaining=value(0),
        IsStunProjectileSpell=yes, IsValidBuilding=function(t) return t and t.GetLocation~=nil end,
        GetLocationToLocationDistance=dist,
        VectorTowards=function(from,to,len)
            local d=dist(from,to)
            return point(from.x+(to.x-from.x)*len/d,from.y+(to.y-from.y)*len/d)
        end,
        Utils={AbilityBehaviorHasFlag=function(n,flag) return n==flag end},
    }
    local geo=setmetatable({
        GetUnitToLocationDistance=function(e,p) return dist(e.p or e.GetLocation(),p) end,
        GetUnitToUnitDistance=function(e,b) return dist(e.p,b.GetLocation()) end,
        GetLaneFrontLocation=value(origin), GetTower=value({GetLocation=value(rear)}),
        IsLocationPassable=function(p) return p.x>=-361 end, IsLocationVisible=yes,
        LANE_TOP=1,LANE_BOT=2,TOWER_TOP_1=1,TOWER_BOT_1=2, DotaTime=value(300),
        ABILITY_BEHAVIOR_UNIT_TARGET=8,ABILITY_BEHAVIOR_POINT=16,ABILITY_TARGET_TEAM_ENEMY=2,
        DAMAGE_TYPE_PHYSICAL=1,DAMAGE_TYPE_MAGICAL=2,DAMAGE_TYPE_PURE=4,
        J=shared, GetScriptDirectory=function() return 'bots' end,
    },{__index=_G})
    local threat=setfenv(assert(loadfile('bots/FunLib/visible_threat.lua')),geo)()
    shared.GetVisibleThreatAt=function(bot,enemies,p,seconds,check)
        if p==origin then return 180,true,2 end -- Independent origin pressure fixture.
        return threat.Evaluate(shared,bot,enemies,p,seconds,check)
    end
    local start=assert(src:find('function J.GetSideLaneYieldPoint',1,true))
    local stop=assert(src:find('function J.GetSideLaneReturnScreen',start,true))
    setfenv(assert(loadstring(src:sub(start,stop-1))),geo)()
    local foes={caster,second}
    local order,avoid=shared.GetSideLaneYieldPoint(hero,foes,nil,false)
    assert(order and order.x==-360 and avoid,'take the short step when the caster cannot afford the disable')
    hero.ohaSideLaneYield={point=order,expires=302,avoidControl=true}
    caster.mana=100
    local _,atEnd=threat.Evaluate(shared,hero,foes,order,1.8,true)
    local _,inTransit=threat.Evaluate(shared,hero,foes,point(-180,0),0.9,true)
    assert(not atEnd and inTransit,'the rooted caster can cast mid-route without threatening the destination')
    fraction=0.71
    assert(not shared.GetSideLaneYieldPoint(hero,foes,nil,false),
        'cancel the pending order if a visible disable becomes possible in the corridor')
    hero.ohaSideLaneYield,fraction=nil,0.6
    assert(not shared.GetSideLaneYieldPoint(hero,foes,nil,false),
        'withhold a new short step whose destination is safe but whose corridor is castable')
    caster.hidden=true
    assert(shared.GetSideLaneYieldPoint(hero,foes,nil,false),'do not use the hidden caster to reject the corridor')
end

do
    local health, enemiesAtWave, availableAllies, recentHit = 178, 2, 0, 13
    local expectedDamage = 250
    local position, waveFront, attackRange, lane = 0, 3082, 150, 3
    local function yes() return true end
    local function none() end
    local function constant(value) return function() return value end end
    local hero = {
        GetTeam=constant(2), GetAssignedLane=function() return lane end, GetActiveMode=constant(5), IsAlive=yes,
        GetUnitName=constant('npc_dota_hero_skeleton_king'), GetLevel=constant(4),
        GetHealth=function() return health end, GetMaxHealth=constant(980), GetHealthRegen=constant(5),
        GetMana=constant(205), GetMaxMana=constant(300), GetManaRegen=constant(1),
        GetLocation=function() return position end, DistanceFromFountain=constant(6000),
        GetNearbyTowers=empty, GetNearbyLaneCreeps=empty, GetNearbyCreeps=empty, GetNearbyBarracks=empty,
        GetAttackRange=function() return attackRange end, GetAttackDamage=constant(80),
        HasModifier=noop, IsChanneling=noop, IsUsingAbility=noop, IsCastingAbility=noop,
        WasRecentlyDamagedByAnyHero=function(_,seconds) return recentHit <= seconds end,
    }
    local j=setmetatable({
        Utils={HasModifierContainsName=noop}, IsCore=yes, IsInLaningPhase=yes,
        GetHP=function() return health/980 end, GetMP=constant(205/300),
        GetModifierTime=constant(0), GetEnemyList=empty, GetAllyList=empty, GetHeroesTargetingUnit=empty,
        GetNumOfAliveHeroes=constant(5), GetDistanceFromEnemyFountain=constant(15000),
        GetLaningHoldTower=none, GetSideLaneReturnPoint=none, GetSideLaneYieldPoint=none,
        GetLastSeenEnemiesNearLoc=function(point)
            assert(point==waveFront)
            local ids={}; for i=1,enemiesAtWave do ids[i]=i end; return ids
        end,
        GetAvailableFightAllies=function(_,point) assert(point==waveFront); return availableAllies end,
        GetEnemiesNearLoc=function() return enemiesAtWave > 0 and {attacker,attacker} or {} end,
        GetVisibleThreatAt=function() return expectedDamage, false, enemiesAtWave end,
    },{__index=function() return noop end})
    local env=setmetatable({ GetBot=constant(hero),GetTeam=constant(2),GetOpposingTeam=constant(3),
        GetAncient=none, GetUnitList=empty, GetTeamPlayers=empty, GetDroppedItemList=empty,
        GetLaneFrontLocation=function(team,ln) assert(team==2 and ln==lane); return waveFront end,
        GetUnitToLocationDistance=function(u,point) return math.abs(u:GetLocation()-point) end,
        GetUnitToUnitDistance=constant(15000), Min=math.min, DotaTime=constant(242),
        GetScriptDirectory=constant('bots'), require=function(name) if name == 'bots/FunLib/side_lane_tower_safety' then return dofile(name .. '.lua') end; return name:find('jmz_func') and j or {} end,
        LANE_TOP=1, LANE_MID=2, LANE_BOT=3, BOT_MODE_LANING=5,
        BOT_MODE_DESIRE_NONE=0, BOT_MODE_DESIRE_MODERATE=0.5,BOT_MODE_DESIRE_VERYHIGH=0.9,BOT_MODE_DESIRE_ABSOLUTE=1,
    },{__index=_G})
    local retreat=setfenv(assert(loadfile('bots/mode_retreat_generic.lua')),env)()
    local foes={{x=1248},{x=1295},{x=1534}}
    local tower={x=434,GetHealth=constant(831),GetMaxHealth=constant(2500)}
    local originalHealth, originalThreat, originalTowers=health,j.GetVisibleThreatAt,hero.GetNearbyTowers
    env.BOT_MODE_DEFEND_TOWER_MID=12
    env.BOT_MODE_DEFEND_TOWER_TOP=11
    env.BOT_MODE_DEFEND_TOWER_BOT=13
    hero.GetNearbyTowers=function() return {tower} end
    local originalValidBuilding,originalInRange=j.IsValidBuilding,j.IsInRange
    j.IsValidBuilding=yes
    j.IsInRange=function(_,unit,range) return unit.x<=range end
    local threat, blocked = 0, false
    j.GetVisibleThreatAt=function() return threat,blocked end
    health=980
    assert(retreat.GetIsolatedThreeDuration(hero,12,foes,0)==0.8,'R111: healthy defender takes a short step and reassesses')
    blocked=true
    assert(retreat.GetIsolatedThreeDuration(hero,12,foes,0)==3,'reachable control keeps the original retreat')
    threat,blocked=100,false
    assert(retreat.GetIsolatedThreeDuration(hero,12,foes,0)==3,'projected damage keeps the original retreat')
    threat=0
    assert(retreat.GetIsolatedThreeDuration(hero,12,foes,1)==3,'recent enemies near hero retain the full exit')
    foes[1].x=900
    assert(retreat.GetIsolatedThreeDuration(hero,12,foes,0)==3,'a close enemy retains the full exit')
    foes[1].x=1248
    assert(retreat.GetIsolatedThreeDuration(hero,5,foes,0)==3,'only active tower defense can shorten this run')
    health=700
    assert(retreat.GetIsolatedThreeDuration(hero,12,foes,0)==3,'injured defenders retain the full exit')
    health,j.GetVisibleThreatAt,hero.GetNearbyTowers=originalHealth,originalThreat,originalTowers
    j.IsValidBuilding,j.IsInRange=originalValidBuilding,originalInRange
    assert(env.GetDesire()>=0.9,'continue recovery after leaving two opponents at the next wave with only 178/980 health')
    position,health=2600,257
    assert(env.GetDesire()>=0.9,'stay out of the same defended wave at 257/980')
    health=355
    assert(env.GetDesire()>=0.9,'recently critical core at 36% will not reenter two affordable threats alone')
    enemiesAtWave=0
    assert(env.GetDesire()<0.9,'a previously unsafe wave that has cleared does not force a retreat')
    enemiesAtWave,availableAllies=2,2
    assert(env.GetDesire()<0.9,'available allies already screening that wave allow ordinary lane decisions')
    expectedDamage=410
    assert(env.GetDesire()>=0.9,'having nearby allies cannot excuse a lethal cast already in reach at the wave')
    expectedDamage=250
    availableAllies,health=0,500
    assert(env.GetDesire()<0.9,'a recovered core can return to normal lane selection')
    health,position=178,-2000
    assert(env.GetDesire()<0.9,'remote pressure in the assigned lane does not dictate movement across the map')
    position,lane=0,2
    assert(env.GetDesire()<0.9,'keep the usual mid-lane retreat decision')
    lane,attackRange=3,600
    assert(env.GetDesire()<0.9,'a ranged hero can use its ordinary spacing')
    attackRange,hero.IsChanneling=150,yes
    assert(env.GetDesire()<0.9,'do not replace an existing channel with the lane recovery decision')
end
