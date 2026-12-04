local f = assert(io.open('bots/FunLib/jmz_func.lua','rb'))
local source = f:read('*a'); f:close()
local a = assert(source:find('function J.TryClearTowerSiege',1,true))
local b = assert(source:find('function J.GetTowerDefenseTarget',a,true))
local function yes() return true end
local function no() return false end
local function empty() return {} end
local function gap(a,b) return math.abs(a-b) end
local bot = {x=-800, order=nil}
local creep = {x=-75, CanBeSeen=yes, GetUnitName=function() return 'npc_dota_creep_badguys_ranged' end}
local busy, teleport, unsafe, hostileAtHold = false,false,false,false
creep.GetLocation = function() return creep.x end
bot.GetLocation = function() return bot.x end
bot.GetAttackRange = function() return 700 end
bot.GetSecondsPerAttack = function() return 1.2 end
bot.GetNearbyCreeps = empty
bot.GetNearbyLaneCreeps = function(_, range) return gap(bot.x,creep.x)<=range and {creep} or {} end
bot.HasModifier = function(_,name) return teleport and name=='modifier_teleporting' end
bot.WasRecentlyDamagedByAnyHero = no
bot.IsUsingAbility = function() return busy end
bot.IsCastingAbility, bot.IsChanneling, bot.IsRooted, bot.IsDisarmed = no,no,no,no
bot.GetAttackTarget = function() end
local attackSink
bot.Action_AttackUnit = function(_,target)
    if attackSink then return attackSink(target) end
    assert(target==creep); bot.order='attack'
end
bot.Action_MoveToLocation = function(_,point) bot.order=point end
local foe1,foe2={},{}
local now, attacking = 1200, false
local j = {IsValid=function(u) return u==creep end, IsValidHero=no, CanBeAttacked=yes, GetHP=function() return 0.9 end,
    IsValidBuilding=no, GetAssignedOuterTower=function() end,
    IsAttacking=function() return attacking end,
    IsInRange=function(a,b,r) return gap(a.x,b.x)<=r end, GetLastSeenEnemiesNearLoc=empty, GetAlliesNearLoc=empty,
    GetEnemiesNearLoc=function() return hostileAtHold and {foe1,foe2} or {} end,
    AdjustLocationWithOffsetTowardsFountain=function(x,d) return x-d end,
    GetLocationToLocationDistance=gap, GetMidDefensePokeTarget=no,
    VectorTowards=function(a,b,d) return b>a and a+d or a-d end,
    CanCommitToLaneTeleport=function() return not unsafe end}
local e=setmetatable({J=j, DotaTime=function() return now end, GetOuterTowerHoldPoint=function() return -800 end,
    IsLocationPassable=yes, IsLocationVisible=yes,
    GetUnitToLocationDistance=function(a,x) return gap(a.x,x) end,
    GetUnitToUnitDistance=function(a,b) return gap(a.x,b.x) end},{__index=_G})
dofile('tests/helpers/action_owner.lua')(e,j)
setfenv(assert(loadstring(source:sub(a,b-1))),e)()
assert(j.RunOuterTowerHold(bot,0,1200,false,-800) and bot.order==-745,'only take the small step to enable the attack')
bot.x,bot.order=bot.order,nil
assert(j.RunOuterTowerHold(bot,0,1200,false,-800) and bot.order=='attack','next tick attacks instead of ordering a return to the hold point')
do
    local start = assert(source:find('function J.IsSiegeSummon', 1, true))
    local after = assert(source:find('function J.GetOuterTowerThreat', start, true))
    setfenv(assert(loadstring(source:sub(start, after - 1))), e)()
    bot.GetNearbyCreeps = function() return {creep} end
    bot.order = nil
    assert(j.RunOuterTowerHold(bot, 0, 1200, false, -800) and bot.order == 'attack',
        'a normal creep in both scans does not abort the tower defense')
    local name = creep.GetUnitName
    creep.GetUnitName = function() return 'npc_dota_shadow_shaman_ward_1' end
    bot.GetNearbyLaneCreeps, bot.order = empty, nil
    assert(j.RunOuterTowerHold(bot, 0, 1200, false, -800) and bot.order == 'attack',
        'the defender can clear a summoned ward even without a lane creep in range')
    creep.GetUnitName, bot.GetNearbyCreeps = name, empty
    bot.GetNearbyLaneCreeps = function(_, range) return gap(bot.x, creep.x) <= range and {creep} or {} end
end
bot.GetAttackTarget=function() return creep end
now, bot.order, attacking = now+0.30, nil, true
bot.ohaIdleReplanUntil=now+2
assert(j.IssueTowerDefenseAttack(bot,creep) and bot.order==nil,'idle replan does not reset a fresh shot')
now, bot.ohaIdleReplanUntil = now+1, nil
assert(j.IssueTowerDefenseAttack(bot,creep) and bot.order==nil,'preserve a current attack windup')
bot.ohaIdleReplanUntil=now+1
assert(j.IssueTowerDefenseAttack(bot,creep) and bot.order=='attack','stale attack mode must reissue a safe shot')
bot.GetAttackTarget=function() end
bot.ohaIdleReplanUntil=nil
bot.x,bot.order,unsafe=-800,nil,true
assert(not j.RunOuterTowerHold(bot,0,1200,false,-800) and not bot.order,'do not step into danger')
unsafe=false
assert(not j.RunOuterTowerHold(bot,0,1200,true,-800) and not bot.order,'backup does not leave position for farm')
busy=true
assert(not j.RunOuterTowerHold(bot,0,1200,false,-800) and not bot.order,'the creep is not a reason to interrupt a cast')
busy,teleport,hostileAtHold=false,true,true
assert(not j.RunOuterTowerHold(bot,0,1200,false,-800) and not bot.order,'do not interrupt a teleport')
teleport=false
assert(j.RunOuterTowerHold(bot,0,1200,false,-800) and bot.order==-1000,'once free, an unsafe hold still yields a retreat order')
bot.x, bot.order=-1450,nil
assert(j.RunOuterTowerHold(bot,0,1200,false,-1450) and bot.order==-2050,
    'retreat farther behind a deep stage, not back toward the tower')
hostileAtHold,bot.order,bot.x=false,nil,-800
creep.CanBeSeen=no
assert(not j.RunOuterTowerHold(bot,0,1200,false,-800) and not bot.order,'do not move toward a creep in fog')
print('PASS: staged defender takes a bounded, safe step and shoots without dropping a cast or TP')

do
    local first = assert(source:find('local function GetOuterTowerSpellStep', 1, true))
    local after = assert(source:find('function J.RunOuterTowerContest', first, true))
    local stage = setmetatable({J = setmetatable({GetTeamFountain = function() return -2000 end,
        IsDisabled = no, GetAvailableFightAllies = function() return 1 end,
        GetVisibleThreatAt = function() return 80 end}, {__index = j}),
        GetWaveClearScore = function() return 100, 850, 120, 0.55, 600, 250 end}, {__index = e})
    local step = setfenv(assert(loadstring(source:sub(first, after-1) .. '\nreturn GetOuterTowerSpellStep')), stage)()
    local tower = {x=0, IsTower=yes, GetUnitName=function() return 'npc_dota_goodguys_tower1_top' end}
    local threat = {underAttack=true, waveSize=3, clearAt=180, enemies={}}
    bot.x, bot.IsSilenced, bot.GetHealth = -550, no, function() return 1000 end
    assert(step(bot, tower, threat) == -395, 'step into the real cast range even when the area score predicted contact')
    unsafe = true
    assert(step(bot, tower, threat) == nil, 'a wave at the tower cannot override a dangerous casting route')
    unsafe = false
    threat.clearAt = 520
    assert(step(bot, tower, threat) == nil, 'no extended march from the current hold position')
    local previousScan, previousValid = bot.GetNearbyLaneCreeps, stage.J.IsValid
    local function towerCreep(x)
        return {x=x, GetLocation=function(self) return self.x end, CanBeSeen=yes, GetAttackTarget=function() return tower end,
            GetUnitName=function() return 'npc_dota_creep_badguys_melee' end}
    end
    local front, second = towerCreep(108), towerCreep(170)
    bot.GetNearbyLaneCreeps = function() return {front, second} end
    stage.J.IsValid = function(u) return u == front or u == second end
    threat.clearAt = 777
    local point, target = step(bot, tower, threat)
    assert(point == -467 and target == 108, 'a cart 1327 away does not mask ordinary tower attackers 658 away')
    unsafe = true
    assert(step(bot, tower, threat) == nil, 'a nearby group still needs a safe spell step')
    unsafe = false
    second.CanBeSeen = no
    assert(step(bot, tower, threat) == nil, 'a hidden second creep cannot justify the group spell')
    second.CanBeSeen, second.GetAttackTarget = yes, function() return nil end
    assert(step(bot, tower, threat) == nil, 'a creep passing the tower is not part of the attacking group')
    second.GetAttackTarget = function() return tower end
    bot.x, bot.order = -467, nil
    assert(not stage.J.TryStageTowerWaveCast(bot, tower, threat) and bot.order == nil
        and bot.ohaTowerWaveCast.tower == tower, 'yield to the hero cast once the alternate group is in range')
    -- The same authorization must be available when the live primary wave
    -- is already in reach, without an artificial move or relaxed safety.
    bot.ohaTowerWaveCast = nil
    threat.clearAt = 100
    assert(not stage.J.TryStageTowerWaveCast(bot, tower, threat) and bot.order == nil
        and bot.ohaTowerWaveCast.tower == tower, 'give the hero the already-in-range primary wave')
    bot.ohaTowerWaveCast, unsafe = nil, true
    assert(not stage.J.TryStageTowerWaveCast(bot, tower, threat) and not bot.ohaTowerWaveCast,
        'do not authorize the primary wave from an unsafe position')
    unsafe = false
    threat.clearAt = 777
    bot.x, bot.ohaTowerWaveCast = -550, nil
    bot.GetNearbyLaneCreeps, stage.J.IsValid = previousScan, previousValid
    j.GetOuterTowerThreat = function(building, lane)
        assert(building == tower and lane == 1)
        return threat
    end
    local staged = 0
    j.TryStageTowerWaveCast = function(hero, building, view)
        assert(hero == bot and building == tower and view == threat)
        staged = staged + 1
        return true
    end
    assert(j.RunOuterTowerHold(bot, 0, 850, false, -550, {tower=tower, lane=1}) and staged == 1,
        'the shared tower response can plan the same safe spell step')
    j.RunOuterTowerHold(bot, 0, 850, true, -550, {tower=tower, lane=1})
    assert(staged == 1, 'the cover role keeps its existing position')
end

do
    local tower={x=0}
    j.GetAssignedOuterTower=function() return tower end
    j.GetAvailableFightAllies=function() return 1 end
    j.GetVisibleThreatAt=function() return 80 end
    bot.GetHealth=function() return 1000 end
    creep.GetAttackTarget=function() return tower end
    creep.CanBeSeen=yes
    bot.x,bot.order=-450,nil
    assert(j.RunOuterTowerHold(bot,0,1200,false,-1000) and bot.order=='attack',
        'on landing, hit the creep already attacking this tower before walking back to the rally')
    j.GetVisibleThreatAt=function() return 450 end
    bot.order=nil
    assert(j.RunOuterTowerHold(bot,0,1200,false,-1000) and bot.order==-1000,
        'fall back when standing still for the attack is unsafe')
end

do
    local tower = {x=0, IsTower=yes, GetLocation=function() return 0 end}
    j.GetAssignedOuterTower = function() return tower end
    j.IsValidBuilding = function(unit) return unit==tower end
    j.IsKeyWordUnit = function(word, unit) return unit:GetUnitName():find(word, 1, true) ~= nil end
    j.GetVisibleThreatAt = function() return 80, false end
    bot.GetAttackRange = function() return 550 end
    creep.x, creep.CanBeSeen = 740, yes
    creep.GetUnitName = function() return 'npc_dota_badguys_siege' end
    creep.GetAttackTarget = function() return tower end
    bot.x, bot.order = -385, nil
    assert(j.RunOuterTowerHold(bot, 0, 850, false, -385) and bot.order == -85,
        '6:20: clear a firing catapult beyond the normal scan by taking a bounded step')
    bot.x, bot.order = -85, nil
    assert(j.TryClearTowerSiege(bot, tower) and bot.order == 210, 'take the rest of the safe step into range')
    bot.x, bot.order = 210, nil
    assert(j.TryClearTowerSiege(bot, tower) and bot.order == 'attack', 'fire at the catapult even before the last-hit window')
    bot.x, bot.order = -385, nil
    assert(not j.RunOuterTowerHold(bot, 0, 850, true, -385) and not bot.order, 'the cover hero stays in place')
    j.GetVisibleThreatAt = function() return 220, true end
    assert(not j.TryClearTowerSiege(bot, tower) and not bot.order, 'an unsafe approach leaves the hold in control')
    creep.GetAttackTarget = function() end
    assert(not j.TryClearTowerSiege(bot, tower) and not bot.order, 'ignore a siege creep that is not attacking this tower')
end

do
    local hero = {x=0, GetActiveMode=function() return 0 end, IsAlive=yes, HasModifier=no,
        GetUnitName=function() return 'npc_dota_hero_test' end, GetTeam=function() return 2 end,
        GetHealth=function() return 500 end, GetHealthRegen=function() return 0 end,
        GetManaRegen=function() return 0 end, GetLevel=function() return 12 end,
        GetLocation=function() return 0 end, GetNearbyLaneCreeps=empty,
        GetActualIncomingDamage=function(_, damage) return damage end}
    local function attacker(name, damage)
        return {visible=true, target=hero, x=300, GetUnitName=function() return name end,
            GetAttackTarget=function(self) return self.target end, IsDisarmed=no, IsHero=no, HasModifier=no,
            GetTeam=function() return 3 end, GetAttackRange=function() return 700 end,
            GetAttackDamage=function() return damage end, GetSecondsPerAttack=function() return 1 end,
            CanBeSeen=function(self) return self.visible end}
    end
    local ward, tower = attacker('npc_dota_shadow_shaman_ward_1', 60), attacker('enemy_tower', 50)
    hero.GetNearbyTowers=function(_, _, enemy) return enemy and {tower} or {} end
    local j={ShouldRetreatFromEnemyReinforcements=no, GetModifierTime=function() return 0 end,
        GetHP=function() return 0.65 end, GetMP=function() return 1 end, GetProperTarget=no,
        IsValid=function(u) return u==ward and u.visible end, IsValidHero=no, IsValidBuilding=function(u) return u==tower end,
        IsInRange=function(u,v,r) return math.abs(u.x-v.x)<=r end, GetSideLaneYieldPoint=nil,
        ShouldPreserveCoreFightTrade=yes}
    local env=setmetatable({GetBot=function() return hero end, GetTeam=hero.GetTeam,
        GetOpposingTeam=function() return 3 end, GetAncient=no, GetDroppedItemList=empty,
        GetUnitList=function() return {ward,tower} end, GetScriptDirectory=function() return 'bots' end,
        require=function(name) if name == 'bots/FunLib/side_lane_tower_safety' then return dofile(name .. '.lua') end; return name:find('jmz_func') and j or {} end,
        BOT_MODE_DESIRE_ABSOLUTE=1, BOT_MODE_DESIRE_VERYHIGH=0.9, BOT_MODE_DESIRE_NONE=0}, {__index=_G})
    setfenv(assert(loadfile('bots/mode_retreat_generic.lua')),env)()
    assert(env.GetDesire()==1, 'focused ward and tower damage overrides the 0.96 high-ground hold')
    tower.target=ward
    assert(env.GetDesire()==0, 'a tower shooting another unit does not add damage')
    tower.target, ward.visible = hero, false
    assert(env.GetDesire()==0, 'a ward in fog does not add damage')
end

do
    local f=assert(io.open('bots/ability_item_usage_generic.lua','rb'))
    local src=f:read('*a'); f:close()
    local first=assert(src:find('function X.TraceDefenseMovement',1,true))
    local last=assert(src:find('function AbilityUsageThink()',first,true))
    local state={mode=1, attack=0, x=0}
    local logs={}
    local unit={GetLocation=function() return state.x end, GetLastAttackTime=function() return state.attack end,
        GetActiveMode=function() return state.mode end, GetCurrentActionType=function() return 0 end,
        GetAttackTarget=function() end, GetNearbyLaneCreeps=empty, IsChanneling=no}
    local env=setmetatable({bot=unit, botName='test', X={}, J={IsDefending=yes, GetLocationToLocationDistance=gap},
        print=function(line) logs[#logs+1]=line end}, {__index=_G})
    setfenv(assert(loadstring(src:sub(first,last-1))),env)()
    for t=0,20 do
        state.x=t%2*100
        if t==7 then state.mode=2 end
        env.X.TraceDefenseMovement(t)
    end
    assert(#logs==2 and logs[2]:find('since=0.00',1,true) and logs[2]:find('travel=2000 net=0',1,true))
    state.attack=21
    env.X.TraceDefenseMovement(21)
    assert(#logs==3 and logs[3]:find('auto-resumed',1,true))
    unit.NumQueuedActions = function() return 2 end
    unit.IsRooted, unit.HasModifier = no, no
    env.J.CanNotUseAction = no
    env.J.GetEnemiesNearLoc = function() return {{}} end
    env.J.GetLastSeenEnemiesNearLoc = function() return {{}, {}} end
    unit.ohaBountyTask = {spot=1, expires=99}
    unit.ohaBlockedBountyRoute = {spot=0, expires=49}
    unit.ohaIdleReplanUntil = 53
    for t=22,51 do env.X.TraceDefenseMovement(t) end
    assert(logs[#logs]:find('mode=2 a=0 q=2 vis/seen=1/2 rune=1/- idle=1/0 locked=0',1,true),
        'the actual long-stop trace separates the live bounty task from an expired rejection and reports threat, mode and queue')

    env.BOT_MODE_FARM = 2
    unit.ohaFarmCampClaim = {location={x=1200,y=-4000}, expires=90}
    unit.farmLocation = {x=1100,y=-4300}
    unit.GetNearbyNeutralCreeps = empty
    unit.GetTarget = function() return {IsNull=no,CanBeSeen=no} end
    unit.GetCurrentActiveAbility = function() return {GetName=function() return 'active_test' end} end
    for t=52,61 do env.X.TraceDefenseMovement(t) end
    assert(logs[#logs-1]:find('move=1100,-4300 camp=1200,-4000 neutral=- target=- action=0 q=2 cast=active_test',1,true),
        'trace records the farm destination and unexpired claim, never the hidden target')
end

do

    local f=assert(io.open('bots/FunLib/aba_global_overrides.lua','rb'))
    local src=f:read('*a'); f:close()
    local first=assert(src:find('local orig_print = print',1,true))
    local last=assert(src:find('local original_GetUnitToUnitDistance',first,true))
    local logs={}
    local env=setmetatable({Utils={DebugMode=false}, print=function(line) logs[#logs+1]=line end}, {__index=_G})
    setfenv(assert(loadstring(src:sub(first,last-1))),env)()
    for _, marker in ipairs({'[OHA stall]', '[OHA stall-context]', '[OHA tower-wave-cast]', '[OHA tower siege]', '[OHA bounty pickup]', '[OHA bounty route-stalled]'}) do
        env.print(marker, 47)
        assert(logs[#logs]==marker..'\t47', 'an opt-in trace must survive normal console routing: '..marker)
    end
    env.print('[OHA unrelated spam]', 1)
    assert(#logs==6, 'do not enable arbitrary debug output')
end

do
    local a = assert(source:find('function J.TraceEarlySideDefense(', 1, true))
    local b = assert(source:find('function J.TryStageTowerWaveCast(', a, true))
    local seen, time, damage, canStop, hidden = {}, 345, 34, false, false
    local unit = {x = 0, y = 0, GetAssignedLane = function() return 1 end,
        GetLocation = function() return {x=0,y=0} end, GetAttackRange = function() return 600 end,
        GetCurrentMovementSpeed = function() return 300 end, GetHealth = function() return 800 end}
    local laneCreep = {x=690, CanBeSeen=function() return not hidden end, GetHealth=function() return 120 end,
        GetLocation=function(self) return {x=self.x,y=0} end, GetUnitName=function() return 'npc_dota_creep_badguys_ranged' end}
    local tower = {x=260, GetLocation=function(self) return {x=self.x,y=0} end,
        GetUnitName=function() return 'npc_dota_goodguys_tower1_top' end, GetHealth=function() return 1800 end}
    unit.GetNearbyLaneCreeps = function() return {laneCreep} end
    local jz = {
        Customize={TraceEngineDispatch=true}, IsValidBuilding=function(t) return t==tower end,
        IsValid=function(v) return v==laneCreep end, CanBeAttacked=function()
            assert(not hidden, 'hidden creeps never enter attack evaluation'); return true
        end,
        GetHP=function() return 0.8 end, GetTeamFountain=function() return {x=-1000,y=0} end,
        IsInRange=function(a,b,d) return math.abs(a.x-b.x)<=d end,
        VectorTowards=function(a,b,d) return {x=a.x+d,y=0} end,
        GetLocationToLocationDistance=function(a,b) return math.abs(a.x-b.x) end,
        GetEnemiesNearLoc=empty, GetLastSeenEnemiesNearLoc=empty,
        GetVisibleThreatAt=function() return damage,canStop end,
    }
    local te = setmetatable({J=jz, DotaTime=function() return time end, LANE_TOP=1, LANE_MID=2, LANE_BOT=3,
        GetScriptDirectory=function() return 'bots' end,
        IsLocationVisible=yes, IsLocationPassable=yes,
        GetUnitToUnitDistance=function(a,b) return math.abs(a.x-b.x) end,
        GetUnitToLocationDistance=function(a,b) return math.abs(a.x-b.x) end,
        require=function() return {Emit=function(_,_,event,_,...) seen[#seen+1]={event,...} end} end,
    }, {__index = _G})
    setfenv(assert(loadstring(source:sub(a,b-1))),te)()
    jz.TraceEarlySideDefense(unit,1,tower,'two-hostile-rear',2)
    assert(seen[1][1]=='early-side-defense' and seen[1][2]=='two-hostile-rear'
        and seen[1][15]=='screened-geometry' and seen[1][16]==34, 'record the branch and measured geometry, not an order')
    jz.TraceEarlySideDefense(unit,1,tower,'assigned-rear',2)
    assert(#seen==1, 'the same hero only emits one sample per interval')
    time,canStop=time+2,true
    jz.TraceEarlySideDefense(unit,1,tower,'assigned-rear',2)
    assert(seen[2][15]=='route-threat' and seen[2][17]==true, 'log a visible route interrupt separately')
    time,hidden=time+2,true
    jz.TraceEarlySideDefense(unit,1,tower,'assigned-cover',2)
    assert(seen[3][15]=='no-visible-wave', 'never read hidden target health and range')
    time=time+2; jz.Customize.TraceEngineDispatch=false
    jz.TraceEarlySideDefense(unit,1,tower,'assigned-cover',2)
    assert(#seen==3, 'trace cannot affect normal games')
end
print('PASS: early side-defense dispatch traces only the opted-in observed branch and visible geometry')

do
    local function laneCreep(type, hp)
        return {x=-220,hp=hp,CanBeSeen=yes,GetUnitName=function() return 'npc_dota_creep_badguys_'..type end}
    end
    local tower = {x=0, GetUnitName=function() return 'npc_dota_goodguys_tower1_top' end}
    local melee, ranged, flag, siege = laneCreep('melee',350), laneCreep('ranged',40),
        laneCreep('flagbearer',55), laneCreep('siege',300)
    siege.GetAttackTarget = function() return tower end
    for _, unit in ipairs({melee,ranged,flag}) do unit.GetAttackTarget = no end
    local wave, selected, committed, reserved
    local function run(expected)
        selected,bot.ohaTowerAttack=nil,nil
        assert(j.RunOuterTowerHold(bot,0,850,false,nil,{tower=tower,lane=1}))
        assert(selected==expected, 'early T1 shot uses predicted last hit, respects core reservation and preserves active siege priority')
    end
    now,bot.x,e.LANE_TOP,e.LANE_BOT=410,-250,1,3
    j.IsValid=yes
    j.TryStageTowerWaveCast,j.TryClearTowerSiege=no,no
    j.GetOuterTowerThreat=function() return {} end
    bot.GetNearbyHeroes=empty
    bot.GetNearbyLaneCreeps=function() return wave end
    bot.GetAttackTarget=function() return committed end
    attackSink=function(unit) selected=unit end
    j.IsFinishingLaningAttack=function(_,unit) return unit ~= nil and unit==committed end
    j.GetAttackProDelayTime=function() return 0.63 end
    j.GetLaningAttackDamage=function() return 65 end
    e.GetLaneAttackers=empty
    e.LaneAttackDamage=function(_,_,damage) return damage end
    e.GetLaneCreepHealthAt=function(unit, impact)
        assert(impact==0.63)
        return unit.hp
    end
    j.CanSupportTakeLaneLastHit=function(_,unit) return unit~=reserved end
    j.GetLaneCreepGoldValue=function(_,unit) return unit==flag and 74 or unit==ranged and 47 or 37 end
    wave={melee,ranged}; run(ranged)
    wave={ranged,melee}; run(ranged)
    wave={melee,ranged,flag}; run(flag)
    reserved=flag; run(ranged)
    reserved=nil; ranged.hp=0; run(flag)
    committed=melee; run(nil) -- no replacement order while the attack is already winding up
    committed=nil; wave={flag,melee,siege}; run(siege)

    -- A backline shooter already has a safe shot even before reaching formation.
    bot.x=-740
    j.GetAssignedOuterTower=function() return tower end
    j.GetAvailableFightAllies=function() return 1 end
    j.GetVisibleThreatAt=function() return 0, false end
    bot.GetHealth=function() return 900 end
    j.GetMidDefensePokeTarget=no
    j.GetTowerHoldFormationPoint=function() return -250 end
    for _, unit in ipairs({melee,ranged,flag}) do unit.GetAttackTarget=function() return tower end end
    bot.GetNearbyLaneCreeps=function() return wave end
    ranged.hp=40
    local function shotBeforeFormation(expected)
        selected,bot.ohaTowerAttack=nil,nil
        assert(j.RunOuterTowerHold(bot,0,1200,false,nil,{tower=tower,lane=1}))
        assert(selected==expected, 'safe shooter before formation uses the same creep priorities')
    end
    wave={melee,ranged}; shotBeforeFormation(ranged)
    wave={ranged,melee}; shotBeforeFormation(ranged)
    wave={flag,melee,siege}; shotBeforeFormation(siege)

    local probes={}
    e.GetScriptDirectory=function() return 'bots' end
    e.require=function() return {Emit=function(_, _, event, _, ...)
        assert(event=='side-tower-attack-order')
        probes[#probes+1]={...}
    end} end
    dofile('tests/helpers/action_owner.lua')(e,j)
    for _, creep in ipairs({melee,ranged,flag,siege}) do
        creep.GetHealth=function(self) return self.hp end
        creep.GetLocation=function(self) return {x=self.x,y=0} end
    end
    j.Customize={TraceEngineDispatch=true}
    wave={melee,ranged}
    shotBeforeFormation(ranged)
    assert(probes[1][1]=='before-formation' and probes[1][2]=='last-hit'
        and probes[1][8]==40 and probes[1][11]==40 and probes[1][12]==65 and probes[1][13]=='0.63')
    bot.GetAttackTarget=function() return ranged end
    j.RunOuterTowerHold(bot,0,1200,false,nil,{tower=tower,lane=1})
    assert(#probes==1, 'do not record an order when one was already committed')
    bot.GetAttackTarget=function() end
    wave={siege}; shotBeforeFormation(siege)
    assert(probes[2][2]=='siege-on-tower' and probes[2][11]=='-')
    wave={ranged}; reserved=ranged; shotBeforeFormation(ranged)
    assert(probes[3][2]=='clear-core-reserved', 'do not misreport clearing as a successful support handoff')
    j.Customize.TraceEngineDispatch=false
    shotBeforeFormation(ranged)
    assert(#probes==3, 'ranked order trace is opt-in')

    -- A short, safe step to a predicted lethal ranged creep can beat
    -- a nonlethal auto, but never a secured last hit or live tower siege.
    bot.x, bot.order, selected, reserved = -250, nil, nil, nil
    bot.ohaTowerAttack = nil
    j.GetTowerHoldFormationPoint = nil
    j.GetEnemiesNearLoc = function() return {foe1} end
    j.GetVisibleThreatAt = function() return 0, false end
    melee.hp, ranged.hp, ranged.x = 220, 35, 370
    j.GetLaneCreepGoldValue=function(_,unit) return unit==ranged and 47 or 37, unit==ranged end
    e.GetLaneCreepHealthAt=function(unit) return unit.hp end
    for _, u in ipairs({melee,ranged,flag,siege}) do
        u.GetLocation=function(self) return self.x end
    end
    j.HasPendingLaningLastHit=no
    wave={melee,ranged}
    local function hold()
        return j.RunOuterTowerHold(bot,0,850,false,-250,{tower=tower,lane=1})
    end
    assert(hold() and bot.order==-150 and not selected,
        'safe predicted ranged kill beats merely chipping a melee creep')
    melee.hp, bot.order, selected = 20, nil, nil
    assert(hold() and selected==melee and not bot.order)
    melee.hp, bot.order, selected = 220, nil, nil
    j.GetVisibleThreatAt=function() return 0, true end
    assert(hold() and selected==melee and not bot.order)

    selected, bot.order = nil, nil
    j.GetVisibleThreatAt=function() return 0, false end
    wave={melee,ranged,siege}
    assert(hold() and selected==siege and not bot.order, 'active siege remains first')
    selected, bot.order = nil, nil
    wave={melee,ranged}
    j.HasPendingLaningLastHit=yes
    assert(hold() and not selected and not bot.order, 'never cancel an already committed shot')
end
print('PASS: early side tower prefers an actionable last hit without abandoning an active siege target')

do
    local f = assert(io.open('bots/FunLib/aba_defend.lua','rb'))
    local defend = f:read('*a'); f:close()
    local first = assert(defend:find('    local enemiesAtHub = jmz.GetEnemiesNearLoc(hub, SEARCH_RANGE_DEFAULT)', 1, true))
    local last = assert(defend:find('    local nEnemyHeroes = bot:GetNearbyHeroes(SEARCH_RANGE_DEFAULT, true, BotMode.None)', first, true))
    local distant, close, hidden = {x=700}, {x=130}, {x=20, hidden=true}
    local enemies, order
    local bot = {x=0, Action_AttackUnit=function(_, target) order=target end,
        Action_MoveToLocation=function() order='rear' end}
    local jmz = {GetEnemiesNearLoc=function() return enemies end,
        IsValidHero=function(u) return u and not u.hidden end,
        IsInRange=function(a,b,r) return math.abs(a.x-b.x)<=r end,
        AdjustLocationWithOffsetTowardsFountain=function() return -250 end}
    local env = setmetatable({bot=bot, jmz=jmz, attackRange=150, nSearchRange=500, ds={weAreStronger=false},
        GetUnitToUnitDistance=function(a,b) return math.abs(a.x-b.x) end,
        IsValidBuildingTarget=function() return false end},{__index=_G})
    dofile('tests/helpers/action_owner.lua')(env, jmz)
    local helperStart = assert(defend:find('local function IssueDefendAction(',1,true))
    local helperEnd = assert(defend:find('local function RunDefendStep(',helperStart,true))
    local fallback = setfenv(assert(loadstring(defend:sub(helperStart,helperEnd-1) .. defend:sub(first,last-1))),env)
    enemies={distant,close}; fallback()
    assert(order==close,'defense cannot retreat merely because an out-of-reach enemy is listed first')
    enemies={close,distant}; order=nil; fallback()
    assert(order==close,'same positions with reversed listing must produce the same order')
    enemies={distant,hidden}; order=nil; fallback()
    assert(order=='rear','preserve rear hold without a visible in-range target')
    env.ds.weAreStronger=true
    enemies={distant,{x=300},close}; order=nil; fallback()
    assert(order==close,'winning defense chooses the nearest valid target within its original search range')
    print('PASS: fallback tower target selection is independent of hero list order')
end

do
    local first = assert(source:find('function J.TraceSideDefenseDispatch(', 1, true))
    local last = assert(source:find('function J.TraceEarlySideDefense(', first, true))
    local time, home, records = 445, 1, {}
    local bot = {GetAssignedLane=function() return home end}
    local j = {Customize={TraceEngineDispatch=false}}
    local env = setmetatable({J=j, DotaTime=function() return time end, LANE_TOP=1, LANE_MID=2, LANE_BOT=3,
        GetScriptDirectory=function() return 'bots' end, require=function()
            return {Emit=function(_, unit, event, interval, ...)
                assert(unit==bot and interval==1.5)
                records[#records+1]={event, ...}
            end}
        end}, {__index=_G})
    setfenv(assert(loadstring(source:sub(first,last-1))),env)()
    j.TraceSideDefenseDispatch(bot,1,'entered')
    j.Customize.TraceEngineDispatch=true
    j.TraceSideDefenseDispatch(bot,2,'entered')
    j.TraceSideDefenseDispatch(bot,3,'entered')
    time=600; j.TraceSideDefenseDispatch(bot,1,'entered')
    assert(#records==0,'dispatch trace is opt-in and limited to assigned side lane and early windows')
    time=445
    j.TraceSideDefenseDispatch(bot,1,'assignment-invalid',3,444)
    assert(records[1][1]=='side-defense-dispatch-assignment-invalid' and records[1][2]==1
        and records[1][3]==3 and records[1][4]==444)
    records={}
    local f=assert(io.open('bots/FunLib/aba_defend.lua','rb'))
    local defend=f:read('*a'); f:close()
    local a=assert(defend:find('function ____exports.DefendThink(',1,true))
    local b=assert(defend:find('function ____exports.OnEnd(',a,true))
    env.____exports, env.jmz, env.Customize={},j,{}
    j.CanNotUseAction=yes
    j.Utils={IsBotThinkingMeaningfulAction=yes}
    setfenv(assert(loadstring(defend:sub(a,b-1))),env)()
    env.____exports.DefendThink(bot,1)
    assert(records[1][1]=='side-defense-dispatch-entered' and records[2][1]=='side-defense-dispatch-cannot-act')
    j.CanNotUseAction=no
    env.____exports.DefendThink(bot,1)
    assert(records[3][1]=='side-defense-dispatch-entered' and records[4][1]=='side-defense-dispatch-busy')
    print('PASS: early side defense dispatch distinguishes blocked ticks from missing Think calls')
end
