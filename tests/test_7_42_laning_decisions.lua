local function yes() return true end
local function no() return false end
local function empty() return {} end
local NONE = 0

local file = assert(io.open('bots/FunLib/jmz_func.lua', 'rb'))
local source = file:read('*a')
file:close()
local first = assert(source:find('function J.GetHeroesTargetingUnit(', 1, true))
local last = assert(source:find('function J.GetSameUnitType(', first, true))
local laneSafety = assert(loadstring(source:sub(first, last - 1)))

local function fixture(core, overridden, startMid, nativeSideTrial)
    local state = {time = 180, creepHP = 30, orders = {}, hp = 0.9, mid = startMid}
    local heroName = 'npc_dota_hero_test'
    local creep = {x = 200, GetHealth = function() return state.creepHP end,
        GetTeam = function() return 3 end, GetUnitName = function() return 'npc_dota_creep_badguys_melee' end,
        GetLocation = function() return 200 end, GetHealthRegen = function() return state.creepRegen or 0 end, GetIncomingTrackingProjectiles = empty,
        GetActualIncomingDamage = function(_, damage) return damage end, IsCreep = yes,
        GetAttackTarget = function() return nil end, GetAttackDamage = function() return state.creepAttackDamage or 0 end}
    local partner = {x = 260, GetLocation = function(self) return self.x end, IsAlive = function() return not state.partnerDead end,
        DistanceFromFountain = function() return state.partnerAtBase and 0 or 6000 end,
        HasModifier = function(_, m) return m == 'modifier_teleporting' and state.partnerTP end,
        WasRecentlyDamagedByAnyHero = function() return state.partnerHit end,
        GetPlayerID = function() return 2 end,
        IsDisarmed = function() return state.partnerDisarmed end, IsChanneling = no,
        GetAttackRange = function() return 150 end, GetAttackTarget = function() end,
        GetAttackDamage = function() return state.partnerDamage or 50 end, GetAttackCombatProficiency = function() return 1 end,
        GetItemSlotType = function() return 0 end, FindItemSlot = function() return -1 end,
        GetUnitName = function() return 'npc_dota_hero_partner' end, GetSecondsPerAttack = function() return 1.5 end}
    local bot = {x = 0}
    local enemy = {x = 260, IsCreep = no, GetTeam = function() return 3 end, GetAttackRange = function() return 500 end,
        GetLocation = function(self) return self.x end,
        GetAttackTarget = function()
            return state.pressure and not state.betweenAttacks and bot or state.enemyCreep
        end,
        GetAttackCombatProficiency = function() return 1 end,
        GetAttackDamage = function() return state.enemyDamage or 50 end,
        GetLastAttackTime = function() return state.enemyLastAttackTime or state.time - 1 end}
    enemy.IsInvulnerable, enemy.HasModifier, enemy.CanBeSeen = no, no, yes
    enemy.GetItemInSlot = function() return nil end
    enemy.GetHealth = function() return state.enemyHealth or 1000 end
    local tower = {x = 700, GetAttackTarget = function() return state.tower and bot or nil end}
    local openingTower = {x = 1600, IsAlive = yes, GetAttackTarget = no, GetLocation = function(self) return self.x end}
    bot.GetPlayerID = function() return state.playerID or 1 end
    bot.GetUnitName = function() return heroName end
    bot.GetLevel = function() return 5 end
    bot.GetTeam = function() return 2 end
    bot.GetAssignedLane = function() return state.mid and 2 or 3 end
    bot.GetLocation = function() return bot.x end
    bot.GetAttackRange = function() return 450 end
    bot.GetAttackDamage = function() return 50 end
    bot.GetCurrentMovementSpeed = function() return 300 end
    bot.GetActualIncomingDamage = function(_, damage) return damage end
    bot.GetHealth = function() return state.hp * 1000 end
    bot.GetAttackCombatProficiency = function() return state.proficiency or 1 end
    bot.GetSecondsPerAttack = function() return 1.5 end
    bot.GetLastAttackTime = function() return state.previousShot or 0 end
    bot.GetIncomingTrackingProjectiles = empty
    bot.GetAttackTarget = function() return state.attackTarget end
    bot.GetCurrentActionType = function() return state.attackTarget and 4 or 1 end
    bot.NumQueuedActions = function() return state.queued or 0 end
    bot.IsInvulnerable, bot.IsIllusion, bot.IsDisarmed, bot.IsRooted = no, no, no, no
    bot.IsCreep = no
    bot.IsAlive, bot.IsHero, bot.IsBot, bot.IsUsingAbility, bot.IsChanneling = yes, yes, yes, no, no
    bot.HasModifier = function(_, name) return name == 'modifier_tango_heal' end
    bot.WasRecentlyDamagedByAnyHero = function() return state.pressure or state.wasHit end
    bot.WasRecentlyDamagedByCreep = function() return state.creepAggro end
    bot.WasRecentlyDamagedByTower = no
    bot.GetNearbyHeroes = function(_, _, hostile)
        if not hostile then return state.partner and {partner} or {} end
        return state.enemies or (state.enemy and {enemy} or {})
    end
    bot.GetNearbyTowers = function() return (state.tower or state.towerIdle) and {tower} or {} end
    bot.GetNearbyLaneCreeps = function(_, _, hostile)
        if not hostile then return state.allies or (state.allyWave and {creep} or {}) end
        if state.creeps then return state.creeps end
        if state.noCreeps then return {} end
        return state.manyCreeps and {creep, creep, creep} or {creep}
    end
    bot.GetItemSlotType = function() return 0 end
    bot.FindItemSlot = function() return -1 end
    bot.SetTarget = function() end
    bot.Action_MoveToLocation = function(_, point) state.orders[#state.orders + 1] = {'move', point} end
    bot.Action_MoveToUnit = function(_, target) state.orders[#state.orders + 1] = {'approach', target} end
    bot.Action_AttackUnit = function(_, target) state.orders[#state.orders + 1] = {'attack', target} end
    bot.Action_ClearActions = function(_, stop) state.orders[#state.orders + 1] = {'hold', stop} end

    local utils = {BuggyHeroesDueToValveTooLazy = {[heroName] = overridden}, GameStates = {},
        NumHumanBotPlayersInTeam = function() return 0, 5 end, IsTeamPushingSecondTierOrHighGround = no,
        GetLastSeenEnemyIdsNearLocation = empty}
    local j = {
        Utils = utils, GetPosition = function() return core and (state.mid and 2 or 1) or 5 end,
        Customize = nativeSideTrial and {TestNativeSideLaneCores = nativeSideTrial == true,
            NativeSideLaneTaskHandoff = nativeSideTrial == 'handoff'} or nil,
        IsPosxHuman = no, IsInLaningPhase = yes, IsModeTurbo = no,
        GetEnemiesAroundAncient = function() return 0 end,
        IsValid = function(unit) return unit ~= nil end,
        IsValidHero = function(unit) return unit ~= nil and (unit == enemy or unit == partner or unit == state.secondEnemy) end,
        IsValidBuilding = function(unit) return unit ~= nil and (unit == tower or unit == openingTower or unit == state.fallbackTower) end,
        IsSuspiciousIllusion = no, IsChasingTarget = no, IsThereNonSelfCoreNearby = no,
        GetHP = function(unit) return unit == bot and state.hp or (unit == partner and state.partnerHP)
            or (unit.IsCreep and state.deniable and 0.4 or 0.75) end,
        CanNotUseAction = no, CanBeAttacked = yes, TryClearTowerSiege = no, CannotBeKilled = function() return state.enemyProtected end,
        CanKillTarget = function(unit, damage) return unit:GetHealth() <= damage end,
        IsAttacking = function(unit) return unit == bot and state.attacking or unit == enemy and state.enemyWindup end,
        GetAttackProDelayTime = function(unit) return unit == enemy and state.enemyEta or state.attackDelay or 0.3,
            unit == enemy and state.enemyRelease or state.attackRelease or 0.18, unit == bot and state.attackWait or 0 end,
        GetFightHardControlRemaining = function(unit) return unit.control or 0 end,
        GetTotalAttackWillRealDamage = function(unit, eta, _, _, impacts)
            local total = 0
            local function include(at, damage)
                if at <= eta then
                    total = total + damage
                    if impacts then impacts[#impacts + 1] = {time = at, damage = damage} end
                end
            end
            if state.incomingHits then
                for _, hit in ipairs(state.incomingHits) do include(hit.time, hit.damage) end
            elseif state.finishingDamageAt ~= nil and eta >= state.finishingDamageAt then
                include(state.finishingDamageAt, state.creepHP)
            elseif state.incomingDamage then
                include(state.incomingDamageAt or 0, state.incomingDamage)
            end
            return total
        end,
        WillKillTarget = function(unit, damage) return unit:GetHealth() <= damage + (state.incomingDamage or 0) end,
        IsCore = function(unit) return unit == partner and not state.partnerSupport or unit == bot and core end,
        GetAlliesNearLoc = function() return state.partner and {bot, partner} or {bot} end,
        IsDisabled = no, IsRetreating = function(unit) return unit == partner and state.partnerRetreat end,
        AdjustLocationWithOffsetTowardsFountain = function(point, offset) return point - offset end,
        GetLastSeenEnemiesNearLoc = function(location)
            return state.towerDive and (state.threatSpot == nil or state.threatSpot == location) and {6, 7} or {}
        end,
        GetEnemiesNearLoc = empty,
        GetTeamFountain = function() return -7000 end,
        GetLocationToLocationDistance = function(a, b) return math.abs(a - b) end,
        VectorTowards = function(a, b, d) return a + (b > a and d or -d) end,
        GetLanePartner = function() return state.partner and partner or nil end,
        CanFollowLaneFight = function() return state.partner and not state.partnerRetreat end,
        IsInRange = function(a, b, range) return math.abs(a.x - b.x) <= range end,
        IsKeyWordUnit = function(word, unit) return unit:GetUnitName():find(word, 1, true) ~= nil end,
        GetLocationTowardDistanceLocation = function(unit, _, distance) return unit.x - distance end,
    }
    local modules = {['bots/FunLib/utils'] = utils, ['bots/FunLib/jmz_func'] = j,
        ['bots/FunLib/version'] = {}, ['bots/FunLib/localization'] = {Get = empty},
        ['bots/FunLib/attack_timing'] = dofile('bots/FunLib/attack_timing.lua'),
        ['bots/FunLib/lane_camp'] = {
            Plan = function() return state.campPlan end,
            Cancel = function(unit, reason) unit.ohaLaneCamp=nil; state.cancelCamp=reason end,
            Think = function(_, plan) state.orders[#state.orders + 1] = {'camp', plan}; return true end,
        },
        ['game/botsinit'] = {CreateGeneric = empty}}
    local env = setmetatable({
        J = j, GetScriptDirectory = function() return 'bots' end, GetBot = function() return bot end,
        require = function(name) return assert(modules[name], name) end,
        GetTeam = function() return 2 end, GetOpposingTeam = function() return 3 end,
        GetTeamPlayers = empty, GetGameMode = function() return 0 end,
        GetGameState = function() return 0 end, GAME_STATE_PRE_GAME = 1,
        GetTower = function(_, id) if id == 13 or id == 15 then return state.fallbackTower end; return openingTower end,
        TOWER_TOP_1 = 10, TOWER_MID_1 = 11, TOWER_BOT_1 = 12,
        TOWER_TOP_2 = 13, TOWER_BOT_2 = 15,
        GetLaneFrontLocation = function(_, _, offset) return offset end,
        GetLaneFrontAmount = function() return 0.5 end,
        GetAmountAlongLane = function(_, point) return {amount = (point + 7000) / 14000} end,
        GetUnitToUnitDistance = function(a, b) return math.abs(a.x - b.x) end,
        GetUnitToLocationDistance = function(unit, point) return math.abs(unit.x - point) end,
        GetHeightLevel = function(point) return state.uphill and point > bot.x and 2 or 1 end,
        IsLocationPassable = yes, IsLocationVisible = yes,
        PointToLineDistance = function() return {within = false, distance = 2000} end,
        RandomVector = function() return 0 end, RandomFloat = function() return 0.1 end,
        DotaTime = function() return state.time end, GameTime = function() return state.time end,
        TEAM_RADIANT = 2, LANE_TOP = 1, LANE_MID = 2, LANE_BOT = 3,
        ITEM_SLOT_TYPE_MAIN = 1, BOT_MODE_NONE = 0, BOT_ACTION_TYPE_IDLE = 1, BOT_ACTION_TYPE_ATTACK = 4,
        BOT_MODE_LANING = 1, BOT_MODE_ROAM = 6, GAMEMODE_1V1MID = 1, GAMEMODE_MO = 2,
        DAMAGE_TYPE_PHYSICAL = 1,
        BOT_ACTION_DESIRE_NONE = NONE, BOT_MODE_DESIRE_NONE = NONE, BOT_MODE_DESIRE_VERYLOW = 0.1,
    }, {__index = _G})
    env.dofile = function(path) return setfenv(assert(loadfile(path .. '.lua')), env)() end
    modules['bots/FunLib/opening_rune'] = env.dofile('bots/FunLib/opening_rune')
    modules['bots/FunLib/side_lane_return'] = dofile('bots/FunLib/side_lane_return.lua')
    modules['bots/FunLib/native_side_resource'] = dofile('bots/FunLib/native_side_resource.lua')
    modules['bots/FunLib/side_lane_tower_safety'] = env.dofile('bots/FunLib/side_lane_tower_safety')
    modules['bots/FunLib/native_side_lane_handoff'] = env.dofile('bots/FunLib/native_side_lane_handoff')
    setfenv(laneSafety, env)()
    -- This fixture uses one-dimensional positions; the production lateral route has its own two-dimensional fixture.
    j.GetSideLaneFallbackStep = no
    j.GetVisibleThreatAt = function() return state.incomingDamage or 0 end
    j.GetCreepAttackProjectileWillRealDamage = function() return state.creepProjectiles or 0 end
    dofile('tests/helpers/lane_move_owner.lua')(env)
    setfenv(assert(loadfile('bots/mode_laning_generic.lua')), env)()
    return state, env, creep, enemy, bot, tower
end

local function expect(state, mode, kind, target)
    state.orders = {}
    mode.Think()
    if kind == nil then assert(#state.orders == 0); return end
    assert(#state.orders == 1, 'there must be one lane order per tick')
    local order = state.orders[1]
    assert(order[1] == kind and order[2] == target,
        ('expected %s %s, got %s %s'):format(kind, tostring(target), order[1], tostring(order[2])))
    -- The next decision scenario starts after any pending order's windup.
    state.time = math.max(state.time, mode.GetBot().ohaLaningAttackUntil or state.time)
end

-- R170 3:44.63: a flagbearer was called ready immediately before the
-- tower killed it. The exact replay regen is not claimed here: these
-- inputs isolate the production forecast's damage/regen ordering contract.
do
    local state, env, creep, enemy, bot = fixture(true, false)
    local j = env.J
    state.creepHP, state.creepRegen = 79, 3.5
    state.attackDelay, state.attackRelease = 0.525, 0.328
    state.incomingDamage, state.incomingDamageAt = 80, 0.07
    assert(not j.GetLaningLastHitTarget(bot, {creep}, nil, 67, {}),
        'regen after an earlier lethal projectile must not resurrect a lane last-hit window')

    state.incomingDamageAt = 0.48
    assert(j.GetLaningLastHitTarget(bot, {creep}, nil, 67, {}) == creep,
        'regen before a later projectile can genuinely keep the creep alive for the last hit')

    state.incomingDamage, state.incomingHits = nil, {{time = 0.09, damage = 40}, {time = 0.07, damage = 40}}
    assert(not j.GetLaningLastHitTarget(bot, {creep}, nil, 67, {}),
        'separate incoming hits must be ordered before testing whether the creep survives')

    state.incomingHits, state.enemyCreep, state.enemyWindup = nil, creep, true
    state.enemyDamage, state.enemyEta, state.enemyRelease = 80, 0.07, 0.04
    assert(not j.GetLaningLastHitTarget(bot, {creep}, nil, 67, {enemy}),
        'an earlier committed hero windup also closes the window before later regen')
    state.enemyEta, state.enemyRelease = 0.48, 0.30
    assert(j.GetLaningLastHitTarget(bot, {creep}, nil, 67, {enemy}) == creep,
        'preserve a real window when the same windup lands only after sufficient regen')
    state.creepHP = 80
    creep.GetMaxHealth = function() return 80 end
    assert(not j.GetLaningLastHitTarget(bot, {creep}, nil, 67, {enemy}),
        'a full-health creep cannot bank regen above its maximum before a lethal hit')
end
print('PASS: lane forecasts stop at an earlier lethal impact and preserve real pre-impact regen')

do
    local state, env, creep, _, bot = fixture(true, false)
    local startDamage = assert(source:find('local function LaneAttackDamage(', 1, true))
    local endDamage = assert(source:find('function J.IsFinishingLaningAttack(', startDamage, true))
    local startImpacts = assert(source:find('function J.GetCreepAttackActivityWillRealDamage(', 1, true))
    local endImpacts = assert(source:find('function J.GetAttackProjectileDamageByRange(', startImpacts, true))
    local collectors = assert(loadstring(source:sub(startDamage, endDamage - 1)
        .. source:sub(startImpacts, endImpacts - 1)))
    setfenv(collectors, env)()
    local caster = {CanBeSeen = yes, GetAttackProjectileSpeed = function() return 100 end,
        GetAttackDamage = function() return 40 end, GetAttackCombatProficiency = function() return 1 end,
        IsTower = no}
    local winding = {CanBeSeen = yes, GetAttackTarget = function() return creep end,
        GetAttackDamage = function() return 40 end, GetAttackCombatProficiency = function() return 1 end}
    state.allies = {winding}
    creep.GetIncomingTrackingProjectiles = function()
        return {{is_attack = true, caster = caster, location = 191},
            {is_attack = true, caster = caster, location = 193}}
    end
    env.J.IsAttacking = function(unit) return unit == winding end
    env.J.GetAttackProDelayTime = function() return 0.11, 0.06, 0 end
    local impacts, evidence = {}, {}
    assert(env.J.GetTotalAttackWillRealDamage(creep, 0.525, true, evidence, impacts) == 120
        and #impacts == 3 and evidence.projectile == 80 and evidence.creep == 40,
        'production collectors retain each projectile and creep-windup time with the existing damage totals')
    assert(evidence.creepSources=='source-detail-unavailable',
        'missing optional attacker diagnostics do not change forecast totals')
    winding.GetLocation=function()return {x=1,y=2}end
    winding.GetUnitName=function()return 'npc_dota_creep_goodguys_ranged'end
    winding.GetAnimCycle=function()return .4 end;winding.GetAttackPoint=function()return .5 end
    winding.GetAttackSpeed=function()return 1 end;winding.GetLastAttackTime=function()return 10 end
    winding.GetAttackProjectileSpeed=function()return 900 end
    assert(env.J.GetTotalAttackWillRealDamage(creep,.525,true,evidence)==120
        and evidence.creepSources:find('eta=0.110,release=0.060',1,true)
        and evidence.creepSources:find('admit=true',1,true),
        'visible source details preserve actual predicted arrival without changing damage')
    winding.CanBeSeen=no;winding.GetLocation=function()error('hidden windup source')end
    assert(env.J.GetTotalAttackWillRealDamage(creep,.525,true,evidence)==80 and evidence.creepSources==nil,
        'a hidden attacker is not read or retained as a current visible forecast source')
    winding.CanBeSeen=yes;winding.GetLocation=nil
    table.sort(impacts, function(a, b) return a.time < b.time end)
    assert(math.abs(impacts[1].time - 0.07) < 0.0001 and math.abs(impacts[2].time - 0.09) < 0.0001
        and math.abs(impacts[3].time - 0.11) < 0.0001, 'the collected times are real impact ETAs')

    state.creepHP, state.creepRegen = 79, 3.5
    env.J.GetAttackProDelayTime = function(unit)
        if unit == winding then return 0.11, 0.06, 0 end
        return 0.525, 0.328, 0
    end
    assert(not env.J.GetLaningLastHitTarget(bot, {creep}, nil, 67, {}),
        'the live picker consumes the actual production projectile timeline')

    caster.CanBeSeen, winding.CanBeSeen = no, no
    impacts = {}
    assert(env.J.GetTotalAttackWillRealDamage(creep, 0.525, true, nil, impacts) == 0 and #impacts == 0,
        'unseen attackers cannot provide lane timing inputs')
    assert(env.J.GetTotalAttackWillRealDamage(creep, 0.525, false) == 80,
        'the non-laning projectile damage contract is unchanged')
end
print('PASS: production lane impact collection preserves timing, visibility, and legacy damage')

do
    local state, mode, creep, enemy, bot = fixture(true, false)
    local j = mode.J
    state.enemy, state.partner, state.partnerSupport = true, true, true
    state.partnerHP, state.creepHP, state.allies = 0.86, 300, {creep, creep}
    bot.GetAttackRange = function() return 150 end
    enemy.x = 355
    local target, step = j.GetSideLaneDuoTrade(bot, {enemy}, nil, 150)
    assert(target == enemy and step == 225, 'healthy lane duo closes a short gap to an idle, isolated opponent')
    assert(mode.GetDesire() == 0.68, 'a safe two-on-one competes for the active lane mode')
    expect(state, mode, 'move', step)
    bot.x = step
    expect(state, mode, 'attack', enemy)
    state.creepHP = 30
    assert(not j.GetSideLaneDuoTrade(bot, {enemy}, nil, 150), 'save the next attack for a core last hit')
    expect(state, mode, 'attack', creep)

    state.creepHP, bot.ohaLaningAttackTarget = 300, nil
    local second = setmetatable({x = 490}, {__index = enemy})
    state.secondEnemy = second
    assert(not j.GetSideLaneDuoTrade(bot, {enemy, second}, nil, 150), 'a second enemy cancels the ordinary opening')
    local partner = j.GetLanePartner(bot)
    partner.ActionQueue_UseAbilityOnEntity=function()end
    partner.Action_UseAbilityOnLocation=function()end
    partner.ohaFightControlOrder=j.IssueOwnedAction(partner,'test-shackles','ActionQueue_UseAbilityOnEntity',{},enemy)
    partner.IsChanneling, partner.ohaFightControlTarget = yes, enemy
    enemy.control = 0.10
    assert(not j.GetSideLaneDuoTrade(bot, {enemy, second}, nil, 150), 'the control must last through attack windup')
    enemy.control = 1.0
    assert(j.GetSideLaneDuoTrade(bot, {enemy, second}, nil, 150) == enemy,
        'take the protected attack during a confirmed partner channel')
    j.IssueOwnedAction(partner,'test-tp','Action_UseAbilityOnLocation',{},0)
    assert(not j.GetSideLaneDuoTrade(bot,{enemy,second},nil,150),
        'a later unrelated channel cannot reuse the old Shackles target to authorize a trade')
    partner.IsChanneling, partner.ohaFightControlTarget, enemy.control = no, nil, nil
    enemy.HasModifier = function(_, name) return name == 'modifier_warlock_fatal_bonds' end
    second.HasModifier = no
    assert(j.GetSideLaneDuoTrade(bot, {enemy, second}, nil, 150) == enemy, 'a safe follow-up targets the linked hero')
    assert(j.GetSideLaneDuoTrade(bot, {enemy, second}, nil, 150, 0.2, 145, true) == enemy,
        'the spell approach stays tied to an active link')
    assert(not j.GetSideLaneDuoTrade(bot, {second}, nil, 150, 0.2, 145, true),
        'do not spend the follow-up movement on an unlinked target')
    state.incomingDamage = 500
    assert(not j.GetSideLaneDuoTrade(bot, {enemy, second}, nil, 150), 'linked enemies can still punish an unsafe trade')
    state.incomingDamage, bot.x, enemy.x = 0, 0, 680
    assert(not j.GetSideLaneDuoTrade(bot, {enemy}, nil, 150), 'no long walk to get a melee hit')
    target, step = j.GetSideLaneDuoTrade(bot, {enemy}, nil, 600, 0.3, 145)
    assert(target == enemy and step == 100, 'a ready spell may use a shorter step when both are near the wave')
    assert(not j.GetSideLaneDuoTrade(bot, {enemy}, nil, 600, 0.3), 'a request for an immediate cast cannot make the hero walk')
    state.towerDive = true
    assert(not j.GetSideLaneDuoTrade(bot, {enemy}, nil, 600, 0.3, 145), 'known enemy reinforcements cancel a short spell step')
end

do
    local state, mode, creep, _, bot = fixture(true, false, true)
    assert(mode.Think == nil and bot.ohaEngineMid, 'supported ranged mids let the engine issue creep attacks')
    assert(mode.GetDesire() == 0.74 and #state.orders == 0, 'evaluating a contested mid wave issues no orders')
    local _, override = fixture(true, true, true)
    assert(type(override.Think) == 'function', 'heroes without engine lane control keep their scripted attacks')

    local j = mode.J
    j.IsLaning = yes
    j.GetNearbyHeroes = function(unit, radius, hostile, active) return unit:GetNearbyHeroes(radius, hostile, active) end
    state.previousShot = state.time - 1.5
    assert(not j.TrySecureNativeMidLastHit(bot), 'give the engine time to take its next shot')
    state.previousShot = state.time - 4
    state.attacking, state.attackTarget = true, creep
    assert(not j.TrySecureNativeMidLastHit(bot), 'preserve a committed native windup')
    state.attacking, state.attackTarget, state.tower = false, nil, true
    assert(not j.TrySecureNativeMidLastHit(bot), 'do not take a last hit while the enemy tower is firing')
    state.tower, creep.x = false, 520
    assert(not j.TrySecureNativeMidLastHit(bot), 'the fallback never walks out for a creep')
    creep.x = 200
    assert(j.TrySecureNativeMidLastHit(bot) and #state.orders == 1 and state.orders[1][2] == creep,
        'a safe lethal shot can replace a stalled native lane order')
    assert(not j.TrySecureNativeMidLastHit(bot), 'do not reissue a pending fallback shot')
end

do
    local _, scripted = fixture(true, false, false)
    local _, native, _, _, bot = fixture(true, false, false, true)
    local _, support = fixture(false, false, false, true)
    local _, overridden = fixture(true, true, false, true)
    assert(type(scripted.Think) == 'function' and native.Think == nil and not bot.ohaEngineMid,
        'the local trial changes supported side-core lane actions without enabling the mid fallback')
    assert(type(support.Think) == 'function' and type(overridden.Think) == 'function',
        'the trial preserves support lane actions and required hero overrides')
end

do
    local state, mode, creep, _, bot = fixture(true, false, false, 'handoff')
    local _, support = fixture(false, false, false, 'handoff')
    local _, override = fixture(true, true, false, 'handoff')
    assert(mode.Think == nil and bot.ohaNativeSideLaneHandoff and not bot.ohaEngineMid)
    assert(type(support.Think) == 'function' and type(override.Think) == 'function',
        'neutral pull execution and required hero overrides keep their original Lane callback')
    bot.GetActiveMode = function() return mode.BOT_MODE_LANING end
    bot.GetAttackPoint = function() return 0.3 end
    mode.BOT_MODE_LANING, mode.BOT_MODE_ROAM = 1, 6
    state.attackTarget, state.attacking = creep, true
    assert(mode.GetDesire() == 0.90 and #state.orders == 0,
        'the native windup keeps a higher Lane bid using the real production callback')
    state.attacking = false
    assert(mode.GetDesire() == 0.74 and #state.orders == 0,
        'ordinary native laning bids without assigning a Lua last hit, deny or camp')
    state.time = -10
    assert(mode.GetDesire() == 0, 'opening rune can win without a competing native Lane bid')
end

do
    local state, env, _, _, bot = fixture(false, false)
    local firstIdle = assert(source:find('function J.CheckBotIdleState()', 1, true))
    local lastIdle = assert(source:find('function J.AreTreesBetween', firstIdle, true))
    setfenv(assert(loadstring(source:sub(firstIdle, lastIdle - 1))), env)()
    env.BOT_ACTION_TYPE_MOVE_TO, env.BOT_ACTION_TYPE_IDLE, env.BOT_ACTION_TYPE_PICK_UP_RUNE = 1, 2, 3
    bot.GetCurrentActionType = function() return 1 end
    bot.GetActiveMode, bot.DistanceFromFountain = function() return 8 end, function() return 4000 end
    bot.IsRooted = no
    env.J.IsTryingtoUseAbility, env.J.IsDefending, env.J.IsDoingRoshan, env.J.IsDoingTormentor = no, no, no, no
    env.J.HasQueuedAction = no
    for t = 0, 11 do
        state.time, bot.x = 1260 + t, t % 2 == 0 and 0 or 105
        env.J.CheckBotIdleState()
    end
    assert(bot.ohaIdleRecoveryUntil > state.time and #state.orders == 0, 'wandering on passable ground recovers without issuing orders from desire')
    bot.ohaIdleRecoveryUntil = nil
    for t = 0, 12 do state.time, bot.x = 1300 + t, t * 100; env.J.CheckBotIdleState() end
    assert(not bot.ohaIdleRecoveryUntil, 'continued travel refreshes the distance sample')
    assert(bot.ohaWatcherExitBreadcrumb and bot.ohaWatcherExitBreadcrumb.location == 1000,
        'retain the previous actually occupied step, not the destination or current position')
    env.J.IsTryingtoUseAbility = yes
    for t = 0, 12 do state.time = 1320 + t; env.J.CheckBotIdleState() end
    assert(not bot.ohaIdleRecoveryUntil, 'channeling and casting do not trigger recovery')
    env.J.IsTryingtoUseAbility=no
    env.BOT_ACTION_TYPE_ATTACK=4
    bot.GetCurrentActionType=function() return 4 end
    for t=0,12 do state.time,state.previousShot=1350+t,1350+t; env.J.CheckBotIdleState() end
    assert(not bot.ohaIdleRecoveryUntil,'stationary farming with effective attacks is productive')
    for t=0,12 do state.time=1370+t; env.J.CheckBotIdleState() end
    assert(bot.ohaIdleRecoveryUntil>state.time,'a stuck attack order with no further shots can yield to recovery')
    bot.x, state.time = 330, 1383
    env.J.CheckBotIdleState()
    assert(bot.ohaIdleRecoveryUntil>state.time and not bot.ohaIdleReplanUntil,
        'meaningful travel removes the stale-order flag, keeping the approved recovery route active')
    state.time, state.previousShot = 1384, 1384
    env.J.CheckBotIdleState()
    assert(not bot.ohaIdleRecoveryUntil, 'a real attack ends the recovery override')
    env.J.IsDefending=yes
    bot.x = 400
    for t=0,10 do state.time=40+t; env.J.CheckBotIdleState() end
    assert(bot.ohaIdleReplanUntil>state.time and not bot.ohaIdleRecoveryUntil,
        'stationary early defenders can replace a stale order without leaving for farm')
    bot.x, state.time = 700, 51
    env.J.CheckBotIdleState()
    assert(not bot.ohaIdleReplanUntil,'new progress clears the stale-order override')
    env.J.IsDefending, env.J.HasQueuedAction = no, yes
    bot.GetAttackTarget = function() return nil end
    for t=0,10 do state.time=60+t; env.J.CheckBotIdleState() end
    assert(bot.ohaIdleRecoveryUntil>state.time and state.orders[#state.orders][1]=='hold'
        and state.orders[#state.orders][2]==false,
        'release a stationary empty queue before replanning')
    bot.GetActiveMode = function() return 28 end
    env.J.HasQueuedAction = no
    for t=0,3 do state.time=80+t; env.J.CheckBotIdleState() end
    assert(not bot.ohaWatcherRecoveryUntil, 'leave time for the first Watcher interaction')
    -- Between the old start radius (1200) and the exit radius (1300).
    env.J.GetLastSeenEnemiesNearLoc = function(_, range) return range >= 1250 and {6} or {} end
    state.time = 84
    assert(not env.J.CheckBotIdleState() and not bot.ohaWatcherRecoveryUntil,
        'a Watcher exit blocked by recent contact must not reserve the idle recovery window')
    env.J.GetLastSeenEnemiesNearLoc = function() return {} end
    state.time = 84.5
    env.J.CheckBotIdleState()
    assert(bot.ohaWatcherRecoveryUntil > state.time, 'retry as soon as the last-seen contact clears')
    local untilTime = bot.ohaWatcherRecoveryUntil
    bot.ohaMoveSample.mode, state.time = env.BOT_MODE_NONE, 85.1
    env.J.CheckBotIdleState()
    assert(bot.ohaWatcherRecoveryUntil == untilTime, 'reentering Watcher does not clear a live escape')
    env.J.IsTryingtoUseAbility = yes
    state.time = 85.7
    env.J.CheckBotIdleState()
    assert(not bot.ohaWatcherRecoveryUntil, 'an actual channel stops the Watcher recovery')

    local j = env.J
    local function point(x, y, z) return {x=x, y=y or 0, z=z or 0} end
    env.Vector = point
    bot.GetLocation, j.GetTeamFountain = function() return point(0) end, function() return point(-2000) end
    j.GetClosestAlly = function() return nil end
    j.GetLocationToLocationDistance = function(a, b) return math.sqrt((a.x - b.x)^2 + (a.y - b.y)^2) end
    j.VectorTowards = function(a, b, travel)
        local length = j.GetLocationToLocationDistance(a, b)
        return point(a.x + (b.x - a.x) * travel / length, a.y + (b.y - a.y) * travel / length)
    end
    j.CanTakePostFightTrip = yes
    env.LaneTower = function() return nil end
    bot.ohaWatcherRecoveryUntil, bot.ohaIdleRecoveryOrigin, state.orders = 95, point(0), {}
    assert(not j.GetStalledWatcherExit(bot), 'never replace a real cast with a Watcher recovery move')
    j.IsTryingtoUseAbility, env.IsLocationVisible = no, no
    assert(not j.GetStalledWatcherExit(bot), 'a recovery step requires visible ground')
    env.IsLocationVisible, state.time = yes, 86
    local exit = j.GetStalledWatcherExit(bot)
    assert(exit and exit.x == -700 and #state.orders == 0, 'find a short safe exit without issuing orders from desire')
    env.IsLocationPassable = function(p) return p.x >= -400 end
    local shorter = j.GetStalledWatcherExit(bot, exit)
    assert(shorter and shorter.x == -365, 'replace a blocked route with a nearer visible waypoint')
    env.IsLocationPassable = function(p) return math.abs(p.y) >= math.abs(p.x) end
    local lateral = j.GetStalledWatcherExit(bot, shorter)
    assert(lateral and math.abs(lateral.y) > 300 and math.abs(lateral.x) < 150,
        'use visible ground beside the original route when the forward exits are blocked')
    -- The generated fan cannot reach this known side of the obstacle.
    local breadcrumb = point(42, 515)
    env.IsLocationVisible = function(p)
        return math.abs(p.x) < 55 and p.y >= 0 and p.y <= 550
    end
    env.IsLocationPassable = env.IsLocationVisible
    bot.ohaWatcherExitBreadcrumb = {location=breadcrumb, expires=93}
    assert(j.GetStalledWatcherExit(bot) == breadcrumb,
        'when the exit fan is blocked, take a still-visible safe recently traveled waypoint')
    env.IsLocationPassable = function(p) return p.y ~= 257.5 and env.IsLocationVisible(p) end
    assert(not j.GetStalledWatcherExit(bot), 'a safe endpoint is not enough if the breadcrumb midpoint is blocked')
    env.IsLocationPassable = env.IsLocationVisible
    j.GetLastSeenEnemiesNearLoc = function(p) return p == breadcrumb and {6} or {} end
    assert(not j.GetStalledWatcherExit(bot), 'recent threat forbids breadcrumb fallback')
    j.GetLastSeenEnemiesNearLoc = function() return {} end
    bot.ohaWatcherExitBreadcrumb.expires = state.time
    assert(not j.GetStalledWatcherExit(bot), 'do not reuse an expired route')
    bot.ohaWatcherExitBreadcrumb = nil
    env.IsLocationVisible = yes

    env.IsLocationPassable = yes
    bot.GetActiveMode = function() return 8 end
    bot.GetLocation = function() return point(-300) end
    assert(j.GetStalledWatcherExit(bot, exit) == exit, 'maintain the destination when another mode takes over')
    assert(j.GetStalledWatcherExit(bot).x == -1000, 'reselect a waypoint after an interruption without an old target')
    j.IsDefending = yes
    assert(not j.GetStalledWatcherExit(bot, exit), 'yield to an active defense assignment')
    j.IsDefending = no
    bot.GetLocation = function() return point(-620) end
    local farther = j.GetStalledWatcherExit(bot, exit)
    assert(farther and farther.x < -1100, 'arriving at the first waypoint can continue away from the original stall')
    bot.GetLocation = function() return point(-1160) end
    assert(not j.GetStalledWatcherExit(bot, farther), 'release the recovery after leaving the Watcher area')

    local rallyTower = {GetLocation=function() return point(-1850) end}
    env.LaneTower = function(_, _, tier) return tier == 1 and rallyTower or nil end
    j.IsValidBuilding = function(unit) return unit == rallyTower end
    j.AdjustLocationWithOffsetTowardsFountain = function(location, offset) return point(location.x - offset) end
    local towardTower = j.GetStalledWatcherExit(bot, point(-1220))
    assert(towardTower and towardTower.x == -1860, 'continue to the safe tower after passing the first escape distance')
    bot.GetLocation = function() return point(-1900) end
    assert(not j.GetStalledWatcherExit(bot, towardTower), 'end recovery at the safe tower')

    local events = {}
    env.require = function(name)
        assert(name == 'bots/FunLib/engine_probe')
        return {Emit=function(_, _, event, _, evidence) events[#events + 1] = {event, evidence} end}
    end
    j.Customize = {TraceEngineDispatch=true}
    bot.GetLocation, env.LaneTower = function() return point(0) end, function() return nil end
    env.GetUnitToLocationDistance = function(unit, dest) return j.GetLocationToLocationDistance(unit:GetLocation(), dest) end
    env.IsLocationVisible = no
    assert(not j.GetStalledWatcherExit(bot) and events[1][1] == 'watcher-route-veto'
        and events[1][2] == 'point-fog=8', 'record route failures without issuing a move')
    env.IsLocationVisible, j.CanTakePostFightTrip = yes, no
    assert(not j.GetStalledWatcherExit(bot) and events[2][2] == 'coverage=8',
        'distinguish an active coverage budget from map geometry')
    j.GetEnemiesNearLoc = function() return {6} end
    assert(not j.GetStalledWatcherExit(bot) and events[3][1] == 'watcher-exit-veto'
        and events[3][2] == 'origin-visible-enemy', 'distinguish the live origin veto from a route rejection')
    bot.ohaIdleRecoveryUntil, bot.ohaWatcherRecoveryUntil = nil, nil
    bot.GetActiveMode = function() return 28 end
    bot.ohaMoveSample = {sampled=state.time-1, time=state.time-7, attack=bot:GetLastAttackTime(), location=point(0), mode=28}
    assert(not j.CheckBotIdleState() and not bot.ohaWatcherRecoveryUntil and events[4][1] == 'watcher-arm-veto'
        and events[4][2] == 'origin-visible-enemy', 'trace the pre-arm veto without opening a recovery window')
    j.GetEnemiesNearLoc, j.CanTakePostFightTrip = empty, yes
    state.time = state.time + 1
    assert(j.CheckBotIdleState() and j.GetStalledWatcherExit(bot).x == -700 and #events == 4,
        'instrumentation never changes the successful quiet route')

    -- R85: an accepted short waypoint was reissued to almost the same spot
    -- even though the observed displacement stayed below 46 units.
    j.Customize = nil
    local originalOrigin = point(0)
    local failedPoint = point(-365, 0)
    local current = originalOrigin
    bot.GetLocation = function() return current end
    j.GetTeamFountain = function() return point(-2200, 0) end
    state.time = 90
    bot.ohaIdleRecoveryOrigin, bot.ohaWatcherRecoveryUntil = originalOrigin, 102
    assert(j.CanSendStalledWatcherMove and j.RecordStalledWatcherMove, 'Watcher route execution must retain attempted movement')
    assert(j.GetStalledWatcherExit(bot, failedPoint) == failedPoint)
    dofile('tests/helpers/action_owner.lua')(env,j)
    j.IssueOwnedAction(bot,'fixture-watcher','Action_MoveToLocation',failedPoint)
    j.RecordStalledWatcherMove(bot, failedPoint)
    state.time = 90.67
    assert(not j.CanSendStalledWatcherMove(bot), 'brief Roam interruption does not reset the send cooldown')
    assert(j.GetStalledWatcherExit(bot, failedPoint) == failedPoint, 'give a freshly issued order time to move')
    state.time, current = 91.11, point(-23, 2)
    local almostSame = point(-420, 10)
    local alternative = j.GetStalledWatcherExit(bot, almostSame)
    assert(alternative and j.GetLocationToLocationDistance(alternative, failedPoint) >= 125,
        'a stuck hero must not retry an accepted coordinate or nearby variants')
    assert(math.abs(alternative.y) > 150, 'a farther waypoint with the same blocked heading is no alternative')
    j.GetLastSeenEnemiesNearLoc = function() return {6} end
    assert(j.GetStalledWatcherExit(bot, alternative) == nil, 'route retry never relaxes origin threat')
    j.GetLastSeenEnemiesNearLoc, j.CanTakePostFightTrip = empty, no
    assert(j.GetStalledWatcherExit(bot, alternative) == nil, 'route retry never bypasses coverage or uses an unsafe alternate')
    j.CanTakePostFightTrip = yes

    bot.ohaWatcherMove, bot.ohaWatcherBadSteps = nil, nil
    state.time, current = 93, point(0)
    j.IssueOwnedAction(bot,'fixture-watcher','Action_MoveToLocation',failedPoint)
    j.RecordStalledWatcherMove(bot, failedPoint)
    state.time, current = 94.11, point(-190)
    assert(j.GetStalledWatcherExit(bot, failedPoint) == failedPoint and not bot.ohaWatcherBadSteps,
        'a genuinely progressing step remains valid across scheduler interruptions')
    bot.ohaWatcherMove, bot.ohaWatcherBadSteps = nil, nil
    state.time, current = 95, point(0)
    j.IssueOwnedAction(bot,'fixture-watcher','Action_MoveToLocation',failedPoint)
    j.RecordStalledWatcherMove(bot, failedPoint)
    state.time, current = 96.11, point(0, 90)
    assert(j.GetStalledWatcherExit(bot, failedPoint) == failedPoint and not bot.ohaWatcherBadSteps,
        'a lateral visible detour with real displacement is not a failed step')
end

do
    local state, mode, creep, _, bot, tower = fixture(true, false)
    local j = mode.J
    state.partner, state.creepHP, state.towerIdle = true, 83, true
    local partner = j.GetLanePartner(bot)
    partner.IsBot = yes
    tower.GetAttackTarget = function() return creep end
    tower.GetAttackDamage = function() return 125 end
    local towerImpact = 0.76
    local delay = j.GetAttackProDelayTime
    j.GetAttackProDelayTime = function(unit, target)
        if unit == tower then return towerImpact, 0.15, 0 end
        return delay(unit, target)
    end
    assert(j.GetLaningTowerJointHit(bot, tower, {})==creep, 'two timely hits can recover a creep the tower would kill')
    assert(mode.GetDesire()==0.88, 'the joint hit can win normal lane mode arbitration')
    expect(state, mode, 'attack', creep)
    towerImpact = 0.23
    assert(j.GetLaningTowerJointHit(bot,tower,{})==nil, 'do not attempt a combined hit after the lethal tower shot')
    towerImpact, state.creepHP = 0.76, 39
    assert(j.GetLaningTowerJointHit(bot,tower,{})==nil, 'a solo last hit needs no second swing')
end

do
    local state, mode, creep, enemy, bot = fixture(true, false)
    state.mid = true
    assert(mode.GetDesire() == 0.9)
    mode.Think()
    assert(#state.orders == 1 and state.orders[1][2] == creep)
    state.time = state.time + 0.1
    state.creepHP = 150
    assert(mode.GetDesire() == 0.9, 'retain the lane until the ordered shot has time to start')
    expect(state, mode, nil)
    state.enemy, state.hp = true, 0.26
    enemy.x = 710
    assert(mode.J.IsLaningUnderPressure(bot, {enemy}), 'do not reenter melee control range at critical health')
    mode.GetDesire()
    expect(state, mode, 'move', -7000)
    mode.GetTower().x = -600
    expect(state, mode, 'move', -600)
end

do
    local state, mode = fixture(false, false)
    state.time = 60
    assert(mode.GetDesire() == 0.72, 'an off-lane support still needs to reach its assigned first tower')
    expect(state, mode, 'move', mode.GetTower():GetLocation())
end

do
    local state, mode, creep, _, bot = fixture(true, false)
    state.mid, state.enemy, state.pressure, state.hp = true, true, true, 0.61
    mode.GetTower().x = -450
    assert(mode.J.GetLaningHoldTower(bot) == mode.GetTower(), 'a ranged mid can stay under a safe tower after a trade')
    assert(mode.GetDesire() == 0.82)
    expect(state, mode, 'attack', creep)
    state.towerDive = true
    assert(not mode.J.GetLaningHoldTower(bot), 'lose the assignment when enemies can dive the hold position')
end

do
    local state, mode, creep, enemy = fixture(true, false)
    state.enemy, state.enemyCreep, state.enemyWindup, state.enemyEta, state.enemyRelease = true, creep, true, 0.16, 0
    state.creepHP, state.enemyDamage, state.incomingDamage = 70, 40, 30
    mode.GetDesire()
    expect(state, mode, 'attack', creep)
end

do
    local state, env, creep, enemy, bot = fixture(true, false)
    state.partner, state.partnerHP, state.hp, state.enemy, state.pressure = true, 0.92, 0.54, true, true
    bot.GetAttackRange = function() return 150 end
    bot.x, enemy.x, env.GetTower().x = 100, 350, -450
    assert(env.GetDesire() == 0.82, 'can hold a safe tower wave after a bad trade even with a healthy partner online')
    expect(state, env, 'attack', creep)
    local j = env.J
    local validHero = j.IsValidHero
    j.IsValidHero = function(unit) return unit == bot or validHero(unit) end
    j.CanCastOnNonMagicImmune, j.CanCastOnTargetAdvanced = yes, yes
    enemy.IsDisarmed, enemy.GetSecondsPerAttack = no, function() return 1.4 end
    assert(j.GetLaningPeelTarget(bot, bot, {enemy}, 300) == enemy, 'peel a current attacker without moving into cast range')
    assert(j.GetLaningPeelTarget(bot, bot, {enemy}, 225) == nil, 'do not chase the attacker for a peel')
    j.IsDisabled = yes
    assert(j.GetLaningPeelTarget(bot, bot, {enemy}, 300) == nil, 'preserve the existing disable')
    state.towerDive = true
    assert(j.GetLaningHoldTower(bot) == nil, 'cede the tower anchor if the enemy can reach it')
end

do
    local state, mode, creep, _, bot = fixture(true, false)
    state.partner, state.partnerHP, state.hp, state.enemy, state.pressure = true, 0.92, 0.54, true, true
    bot.x, mode.GetTower().x = 100, -450
    state.creepHP, state.incomingDamage, state.incomingDamageAt = 70, 30, 0.45
    assert(mode.GetDesire() == 0.82)
    local hit, _, reserve = mode.J.GetLaningLastHitTarget(bot, {creep}, nil, mode.J.GetLaningAttackDamage(bot), {}, true)
    assert(not hit and reserve, 'the covered creep will enter last-hit range after the next projectile')
    expect(state, mode, nil)
    state.incomingDamageAt = 0.2
    expect(state, mode, 'attack', creep)
end

do
    local state, mode, creep, enemy, bot = fixture(true, false)
    state.partner, state.partnerAtBase, state.creepHP = true, true, 300
    state.enemy = true
    mode.GetTower().x, bot.x, creep.x, enemy.x = 0, -650, 170, 1450
    creep.GetLocation = function(self) return self.x end
    bot.GetAttackRange = function() return 150 end
    assert(mode.GetDesire() == 0.82, 'a solo core covers the tower while the lane partner resets')
    expect(state, mode, 'move', -325)
    state.incomingDamage = 260
    expect(state, mode, 'move', -300)
end

do
    local state, mode, creep, _, bot = fixture(false, false)
    state.partner, state.partnerAtBase, state.creepHP = true, true, 35
    mode.GetTower().x, bot.x, creep.x = 0, -330, 200
    mode.J.GetLanePartner(bot).x = -8000
    creep.GetLocation = function(self) return self.x end
    assert(mode.GetDesire() == 0.82)
    expect(state, mode, 'move', -226)
    bot.x = -226
    expect(state, mode, 'attack', creep)
end

do
    local state, mode, creep = fixture(true, false)
    local deny = setmetatable({x = 170, GetHealth = function() return 25 end, GetTeam = function() return 2 end}, {__index = creep})
    state.mid, state.allies, state.deniable, state.attackTarget = true, {deny}, true, creep
    state.creepHP, state.incomingDamage, state.incomingDamageAt = 70, 28, 0.45
    mode.GetDesire()
    expect(state, mode, 'hold', true)
end

do
    local state, mode, creep = fixture(false, false)
    local deny = setmetatable({x = 170, GetHealth = function() return 25 end, GetTeam = function() return 2 end}, {__index = creep})
    state.partner, state.noCreeps, state.allies, state.deniable = true, true, {deny}, true
    assert(mode.GetDesire() == 0.7, 'a side-lane support stays for an available deny')
    expect(state, mode, 'attack', deny)
end

do
    local state, mode, _, _, bot = fixture(false, false)
    mode.GetTower().x = 300
    state.partner, state.partnerDead, state.towerDive, state.threatSpot = true, true, true, 0
    state.fallbackTower = {x = -1300, GetLocation = function(self) return self.x end}
    assert(mode.J.GetSideLaneHoldTower(bot) == state.fallbackTower, 'fall back to T2 while the lane partner respawns')
end

do
    local state, mode, creep, _, support = fixture(false, false)
    state.partner, state.creepHP, state.partnerDamage = true, 60, 25
    state.finishingDamageAt = 0.55
    assert(mode.J.CanSupportTakeLaneLastHit(support, creep), 'secure the creep if core damage cannot beat the deny')
    state.partnerDamage = 70
    assert(not mode.J.CanSupportTakeLaneLastHit(support, creep), 'leave the kill to a core that can finish it')
    creep.GetUnitName = function() return 'npc_dota_badguys_siege_upgraded' end
    assert(not mode.J.CanSupportTakeLaneLastHit(support, creep), 'apply the same rule to upgraded siege creeps')
end

do
    local state, mode = fixture(false, true)
    state.partner, state.campPlan = true, {}
    assert(mode.GetDesire() == 0.63)
    expect(state, mode, 'camp', state.campPlan)
end

for _, overridden in ipairs({false, true}) do
    local state, mode, creep, enemy, bot = fixture(false, overridden)
    local tower = mode.GetTower()
    tower.x = 300
    state.partner, state.partnerHP, state.partnerHit = true, 0.36, true
    state.hp, state.partnerRetreat = 0.68, true
    assert(mode.GetDesire() == 0.82, 'the healthier side laner takes over the protected wave')
    expect(state, mode, 'attack', creep)
    state.partnerTP, state.partnerRetreat = true, false
    expect(state, mode, 'attack', creep)
    bot.GetAttackRange = function() return 150 end
    expect(state, mode, 'approach', creep)
    state.partnerTP = false
    state.partnerHP, state.partnerAtBase, state.partnerRetreat = 1, true, false
    assert(mode.J.GetSideLaneHoldTower(bot) == tower, 'continue coverage while the partner heals at fountain')
    state.partnerAtBase, state.partnerHP, state.partnerHit = false, 1, false
    assert(not mode.J.GetSideLaneHoldTower(bot), 'hand the wave back when the partner returns')
    state.partnerHP, state.partnerHit, state.hp = 0.68, true, 0.49
    assert(not mode.J.GetSideLaneHoldTower(bot), 'the more injured partner remains free to reset')
    state.hp, state.partnerDead, state.towerDive = 0.7, true, true
    assert(not mode.J.GetSideLaneHoldTower(bot), 'an enemy dive cancels the assignment even with a dead partner')
    state.towerDive, state.hp = false, 0.22
    assert(not mode.J.GetSideLaneHoldTower(bot), 'both laners can leave when neither can safely hold')
end

do
    local state, mode, _, enemy, bot = fixture(true, false)
    local j = mode.J
    j.IsDoingRoshan, j.IsDoingTormentor, j.IsInTeamFight = no, no, no
    bot.DistanceFromFountain, bot.GetActiveMode = function() return 5900 end, function() return 0 end
    local tower = mode.GetTower()
    tower.x = 300
    state.partner, state.partnerSupport, state.partnerHP, state.hp = true, true, 0.8, 0.42
    state.enemy, enemy.x = true, 1450
    assert(j.GetSafeLaneSupplyTower(bot) == tower, 'wait for real supply behind a covered T1 even when the lane is contested')
    state.partnerRetreat = true
    assert(not j.GetSafeLaneSupplyTower(bot), 'without the support a low core may reset')
    state.partnerRetreat = false
    bot.x = 550
    assert(not j.GetSafeLaneSupplyTower(bot), 'standing in front of the tower is not shelter')
    bot.x, enemy.x, state.pressure = 0, 400, true
    assert(not j.GetSafeLaneSupplyTower(bot), 'actual pursuit cannot be masked by the nearby support')

    state.time, state.hp, state.partnerHP, state.pressure, state.wasHit = 523, 0.55, 0.39, false, true
    state.partner, enemy.x = false, 1250
    j.IsRetreating = function(unit) return unit == bot end
    mode.GetAmountAlongLane = function() return {distance=100} end
    assert(j.GetLaningHoldTower(bot) == tower, 'already sheltered with a reachable wave, stay for it after a nonlethal trade')
    state.noCreeps = true
    assert(not j.GetLaningHoldTower(bot), 'release the hold when there is no approaching wave')
    state.noCreeps, state.incomingDamage = false, 130
    assert(not j.GetLaningHoldTower(bot), 'do not keep a core in a position where committed damage is high')
    state.incomingDamage, state.creepProjectiles = nil, 130
    assert(not j.GetLaningHoldTower(bot), 'check the projectiles already travelling toward the core')
    state.incomingDamage, state.hp = nil, 0.34
    assert(not j.GetLaningHoldTower(bot), 'a badly injured core can still reset')

    state.time, state.hp, state.creepProjectiles = 545, 0.58, 0
    state.partner, state.partnerHP, bot.x, enemy.x = true, 0.72, 610, 2300
    local partner = j.GetLanePartner(bot)
    partner.x = 140
    j.IsRetreating = function(unit) return unit == bot or unit == partner and state.partnerRetreat end
    local wave = bot:GetNearbyLaneCreeps(1600, true)[1]
    wave.x = 1830
    wave.GetLocation = function() return wave.x end
    mode.GetUnitList = function() return state.noCreeps and {} or {wave} end
    assert(j.GetLaningHoldTower(bot) == tower, '9:05: recover behind a nearby tower with cover instead of spending a TP')
    expect(state, mode, 'move', 0)
    state.partnerRetreat = true
    assert(not j.GetLaningHoldTower(bot), 'a retreating partner cannot cover the approach')
    state.partnerRetreat = false
    mode.IsLocationPassable = function(point) return point ~= 305 end
    assert(not j.GetLaningHoldTower(bot), 'check the approach as well as the covered destination')
    mode.IsLocationPassable = yes
    j.GetVisibleThreatAt = function(_, _, point) return 0, point == 305 end
    assert(not j.GetLaningHoldTower(bot), 'reachable control on the way still permits resetting')
    j.GetVisibleThreatAt = function() return 0, false end
    bot.x = 0
    assert(j.GetLaningHoldTower(bot) == tower, 'keep the same covered wave when the core reaches the tower')
    state.noCreeps = true
    assert(not j.GetLaningHoldTower(bot), 'do not wait at the tower with no visible lane resources')
end
print('PASS: low carry can receive real lane supply from a sheltered tower, never through a dive')

do
    local carryState, carryMode, _, _, carry = fixture(true, false)
    local supportState, supportMode, _, _, support = fixture(false, false)
    local function afterTrade(state, hp, otherHP)
        state.partner, state.wasHit, state.partnerHit = true, true, true
        state.hp, state.partnerHP = hp, otherHP
    end
    carryMode.GetTower().x, supportMode.GetTower().x = 300, 300
    carryState.partnerSupport, supportState.playerID = true, 3
    afterTrade(carryState, 0.63, 0.65)
    afterTrade(supportState, 0.65, 0.63)
    assert(not carryMode.J.GetSideLaneHoldTower(carry) and not supportMode.J.GetSideLaneHoldTower(support),
        'ordinary chip damage does not send either active laner back to cover an empty tower')
    afterTrade(carryState, 0.38, 0.69)
    afterTrade(supportState, 0.69, 0.38)
    assert(not carryMode.J.GetSideLaneHoldTower(carry) and supportMode.J.GetSideLaneHoldTower(support),
        'the support takes over when the core is in worse shape')
end

do
    local state, mode, creep = fixture(false, false)
    local ranged = setmetatable({x=120, GetTeam=function() return 2 end,
        GetUnitName=function() return 'npc_dota_creep_goodguys_ranged' end}, {__index=creep})
    mode.GetTower().x = 300
    state.partner, state.partnerRetreat, state.partnerHP = true, true, 0.32
    state.noCreeps, state.deniable, state.allies = true, true, {ranged}
    assert(mode.GetDesire() == 0.82, 'take over when the lane partner really resets')
    expect(state, mode, 'attack', ranged)
    state.noCreeps = false
    expect(state, mode, 'attack', creep)
end

do
    local state, mode, creep, _, bot = fixture(true, false)
    local ranged = setmetatable({x=-245, GetTeam=function() return 2 end,
        GetUnitName=function() return 'npc_dota_creep_goodguys_ranged' end,
        GetLocation=function(self) return self.x end, GetHealth=function() return 30 end}, {__index=creep})
    local tower = mode.GetTower()
    tower.x = -450
    mode.GetTower = function(team) return team == 2 and tower or nil end
    bot.GetAttackRange = function() return 150 end
    state.creepHP, state.deniable, state.allies = 300, true, {ranged}
    assert(mode.GetDesire() == 0.69, 'a one-step contested ranged deny is an active lane opportunity')
    expect(state, mode, 'move', -115)
    bot.x = -115
    expect(state, mode, 'attack', ranged)
    bot.x, creep.x, state.creepHP = 0, 100, 30
    assert(not mode.J.GetLaningDenyStep(bot, {ranged}, nil, {}), 'do not delay the immediately available last hit')
    expect(state, mode, 'attack', creep)
end

do
    local state, mode, creep = fixture(true, true)
    assert(mode.GetDesire() == 0.9, 'override lane assignment and last-hit desire must load')
    expect(state, mode, 'attack', creep)
    state.enemy, state.pressure = true, true
    expect(state, mode, 'attack', creep)
    state.hp = 0.6
    expect(state, mode, 'move', -1200)
    state.betweenAttacks, state.hp = true, 0.4
    expect(state, mode, 'move', -1200)
    state.enemy, state.pressure, state.hp = false, false, 0.9
    expect(state, mode, 'attack', creep)
end

do
    local state, mode, creep, enemy = fixture(false, true)
    state.partner, state.enemy = true, true
    state.allies = {creep, creep, creep}
    enemy.GetAttackRange = function() return 150 end
    mode.GetDesire()
    expect(state, mode, 'attack', enemy)
    state.manyCreeps = true
    expect(state, mode, 'attack', enemy)
    state.time = state.time + 0.2
    state.creepAggro = true
    expect(state, mode, 'move', -1200)
    state.creepAggro = false
    expect(state, mode, 'attack', enemy)
end

do
    local state, mode, creep = fixture(true, false)
    assert(mode.GetDesire() == 0.9, 'a carry with a bot support still prioritizes a reachable last hit')
    mode.GetDesire()
    state.creepHP = 65
    expect(state, mode, 'move', -450)
    state.creepHP = 30
    expect(state, mode, 'attack', creep)
    state.tower = true
    expect(state, mode, 'move', -7000)
end

do
    local state, mode, creep, enemy = fixture(false, false)
    state.partner, state.enemy = true, true
    state.allies = {creep, creep, creep}
    enemy.GetAttackRange = function() return 150 end
    mode.GetDesire()
    expect(state, mode, 'attack', enemy)
    state.partnerDisarmed = true
    expect(state, mode, 'attack', creep)
    state.partnerDisarmed, state.incomingDamage = false, state.creepHP
    expect(state, mode, 'attack', enemy)
    state.incomingDamage = 0
    expect(state, mode, 'attack', enemy)
    state.manyCreeps = true
    expect(state, mode, 'attack', enemy)
    state.creepAggro = true
    expect(state, mode, 'move', -450)
    state.creepAggro = false
    state.towerIdle = true
    expect(state, mode, 'move', -450)
end
print('PASS: lane last hits resume after pressure, support yields farm, and unsafe harass does not replace positioning')

for _, overridden in ipairs({false, true}) do
    local state, mode, creep, enemy, bot, tower = fixture(true, overridden)
    bot.GetAssignedLane = function() return 2 end
    state.enemy, state.mid = true, true
    mode.GetDesire()
    expect(state, mode, 'attack', creep)
    state.creepHP = 100
    expect(state, mode, 'attack', enemy)
    tower.x, state.towerIdle = 825, true
    expect(state, mode, nil)
end
print('PASS: ranged mid takes the last hit first and harasses only within a safe opening')

do
    local state, mode, melee, _, bot = fixture(true, false)
    local j = mode.J
    local flagHP = 46
    local flag = setmetatable({
        x=420, GetHealth=function() return flagHP end,
        GetUnitName=function() return 'npc_dota_creep_badguys_flagbearer' end,
        GetBountyGoldMin=function() return 35 end, GetBountyGoldMax=function() return 39 end,
    }, {__index=melee})
    local ranged = setmetatable({
        x=300, GetUnitName=function() return 'npc_dota_creep_badguys_ranged' end,
        GetBountyGoldMin=function() return 47 end, GetBountyGoldMax=function() return 51 end,
    }, {__index=melee})
    assert(j.GetLaneCreepGoldValue(bot, flag) == 74, 'include the flagbearer bonus in the last hitter’s income')
    state.partner = true
    assert(j.GetLaneCreepGoldValue(bot, flag) == 111, 'account for a nearby teammate’s share')
    assert(j.GetLaningLastHitTarget(bot, {melee, ranged, flag}, nil, 50, {}) == flag,
        'take the richer shot when both windows will stay open')

    local expires = {[ranged]=0.7}
    local starts
    j.GetTotalAttackWillRealDamage = function(creep, time)
        if expires[creep] and time >= expires[creep] then return 100 end
        if creep == flag and starts and time >= starts then return 35 end
        return 0
    end
    assert(j.GetLaningLastHitTarget(bot, {flag, ranged}, nil, 50, {}) == ranged,
        'take the ranged creep first when it will die before the next shot and the flagbearer can wait')
    expires[flag] = 1.1
    assert(j.GetLaningLastHitTarget(bot, {ranged, flag}, nil, 50, {}) == flag,
        'take the flagbearer when the same shot must choose between two expiring kills')
    flagHP, starts = 75, 0.65
    local hit, approach, reserve = j.GetLaningLastHitTarget(bot, {ranged, flag}, nil, 50, {})
    assert(hit == nil and not approach and reserve,
        'hold briefly for a much richer creep that will become lethal and die during normal attack recovery')
    expires[flag] = 2.1
    assert(j.GetLaningLastHitTarget(bot, {ranged, flag}, nil, 50, {}) == ranged,
        'take the available creep when the next swing can still reach the upcoming flagbearer')
end

do
    local s, env, creep, _, bot = fixture(false, false)
    local j=env.J
    s.time=310
    local deny=setmetatable({GetUnitName=function() return 'npc_dota_creep_goodguys_melee' end}, {__index=creep})
    local ranged=setmetatable({x=300,CanBeSeen=yes,GetUnitName=function() return 'npc_dota_creep_badguys_ranged' end}, {__index=creep})
    local expires=1.05
    s.creepHP=90
    j.CanSupportTakeLaneLastHit=yes
    j.GetTotalAttackWillRealDamage=function(_, eta) return eta>=expires and 90 or eta>=0.95 and 45 or 0 end
    local function reserve() return j.ShouldSaveSideDenySwing(bot,deny,{ranged},nil,{}) end
    assert(reserve(), 'save the only swing reaching an expiring ranged creep')
    expires=3
    assert(not reserve(), 'take the deny if the next swing can still hit the valuable creep')
    expires=1.05; ranged.x=1000
    assert(not reserve(), 'do not give up a deny for an out-of-range target')
    ranged.x=300; j.CanSupportTakeLaneLastHit=no
    assert(not reserve(), 'do not reserve a creep already collectible by the core')
end

for _, overridden in ipairs({false, true}) do
    local state, mode, creep, enemy, bot, tower = fixture(true, overridden)
    local ranged = setmetatable({x = 380, GetUnitName = function() return 'npc_dota_creep_badguys_ranged' end}, {__index = creep})
    local distant = setmetatable({x = 630}, {__index = creep})
    state.creeps = {distant, creep, ranged}
    mode.GetDesire()
    expect(state, mode, 'attack', ranged)
    state.attacking, state.attackTarget = true, creep
    expect(state, mode, nil)
    state.tower = true
    expect(state, mode, 'move', overridden and -1200 or -7000)
    state.tower, state.attacking, state.incomingDamage = false, false, 40
    expect(state, mode, 'move', -450)
    state.incomingDamage, state.creeps = 0, {distant}
    expect(state, mode, 'move', distant.x - (bot:GetAttackRange() - 105))
    tower.x, state.towerIdle = 825, true
    expect(state, mode, 'move', -450)
    state.towerIdle, state.creeps = false, {creep}
    state.enemy, state.pressure, state.secondEnemy = true, true, {x = 270, GetAttackRange = enemy.GetAttackRange,
        GetAttackTarget = function() return bot end}
    state.enemies = {enemy, state.secondEnemy}
    expect(state, mode, 'move', overridden and -1200 or -7000)
end
do
    local state, mode, creep = fixture(true, false)
    local j = mode.J
    j.GetLaningLastHitTarget = function() return creep, true, false, false end
    local point = -250
    j.GetLaningCreepPosition = function() return point end
    local deny = {x = 110}
    j.GetLaningDenyTarget = function() return deny, false end
    mode.GetDesire()
    expect(state, mode, 'move', point)
    point = nil
    mode.GetDesire()
    expect(state, mode, 'attack', deny)
end
do
    local state, mode, creep, enemy, bot, tower = fixture(false, false)
    state.partner, state.partnerHP, state.enemy = true, 0.9, true
    state.creepHP, state.allies = 250, {creep, creep}
    enemy.GetAttackRange = function() return 150 end
    local j, hp = mode.J, mode.J.GetHP
    j.GetHP = function(unit) if unit == enemy then return 0.45 end; return hp(unit) end
    assert(mode.GetDesire() == 0.71, 'stay in lane for pressure with friendly creeps and local core')
    expect(state, mode, 'attack', enemy)
    state.partnerRetreat = true
    assert(not j.GetSideLanePressureTarget(bot, {enemy}, nil, 450), 'do not pressure alone')
    state.partnerRetreat = false
    tower.x = enemy.x + 560
    assert(not j.GetSideLanePressureTarget(bot, {enemy}, tower, 450), 'do not pressure within enemy tower range')
    enemy.x = 640
    assert(not j.GetSideLanePressureTarget(bot, {enemy}, nil, 450), 'do not submit a long attack order')
    local allyCreep = {x = 420}
    state.allies = {allyCreep, allyCreep}
    j.VectorTowards = function(origin, _, step) return origin + step end
    enemy.x = 550
    local step = j.GetSideLanePressureStep(bot, {enemy}, nil)
    assert(step == 125, 'step into range while the opponent contests a covered wave')
    state.partnerRetreat = true
    assert(not j.GetSideLanePressureStep(bot, {enemy}, nil), 'do not advance when the core leaves')
    state.partnerRetreat = false
    enemy.x = 760
    assert(not j.GetSideLanePressureStep(bot, {enemy}, nil), 'do not chase after the opponent leaves the wave')
    enemy.x = 260
    state.allies = {creep}
    assert(not j.GetSideLanePressureTarget(bot, {enemy}, nil, 450), 'no pressure without a friendly wave')

    local friendly = setmetatable({GetTeam=function() return 2 end, GetHealth=function() return 30 end}, {__index=creep})
    state.allies, state.enemyCreep = {friendly, friendly}, friendly
    j.GetHP = function(unit) if unit == enemy then return 0.97 end; return hp(unit) end
    assert(j.GetSideLanePressureTarget(bot, {enemy}, nil, 450) == enemy,
        'support can use a covered range advantage outside the enemy last-hit animation')
    state.incomingDamage = 310
    assert(not j.GetSideLanePressureTarget(bot, {enemy}, nil, 450), 'heavy retaliation cancels the optional shot')
    state.incomingDamage = 0
    enemy.IsFacingLocation = yes
    local canFollow = j.CanFollowLaneFight
    j.CanFollowLaneFight = no
    assert(j.GetSideLanePressureTarget(bot, {enemy}, nil, 450) == enemy,
        'use a covered angle before enemy attack windup without interrupting the allied core')
    local second = setmetatable({x = 425, GetAttackRange = function() return 500 end}, {__index = enemy})
    local valid = j.IsValidHero
    j.IsValidHero = function(unit) return unit == second or valid(unit) end
    assert(not j.GetSideLanePressureTarget(bot, {enemy, second}, nil, 450),
        'do not pre-pressure into the second enemy')
    j.IsValidHero = valid
    enemy.IsFacingLocation = nil
    j.CanFollowLaneFight = canFollow
    state.enemyWindup = true
    assert(j.GetSideLanePressureTarget(bot, {enemy}, nil, 450) == enemy, 'contest the exposed enemy before a low-HP threshold')
    expect(state, mode, 'attack', enemy)
    local lastHit = j.GetLaningLastHitTarget
    j.GetLaningLastHitTarget = function() return creep end
    expect(state, mode, 'attack', creep)
    j.GetLaningLastHitTarget = lastHit
    state.allyWave, state.allies = false, {friendly}
    assert(not j.GetSideLanePressureTarget(bot, {enemy}, nil, 450), 'no healthy-target trade without a covered wave')
end

do
    local state, mode, _, enemy, bot = fixture(false, false)
    local j = mode.J
    state.partner, state.partnerHP, state.enemy, state.creepHP = true, 0.54, true, 250
    local partner = j.GetLanePartner(bot)
    enemy.GetSecondsPerAttack, enemy.IsDisarmed = function() return 1.5 end, no
    j.CanCastOnNonMagicImmune, j.CanCastOnTargetAdvanced = yes, yes
    enemy.GetAttackTarget = function() return partner end
    assert(not j.GetSideLaneCoverAttack(bot, {enemy}), 'a target pointer alone is not an imminent hit')
    state.enemyWindup = true
    assert(j.GetLaningPeelTarget(bot, partner, {enemy}, 450, true) == enemy, 'stop a verified windup before the weak core takes damage')
    assert(mode.GetDesire() == 0.75)
    expect(state, mode, 'attack', enemy)
    state.enemyWindup, state.partnerHit = false, false
    assert(not j.GetSideLaneCoverAttack(bot, {enemy}), 'release the peel after the threat ends')
    state.enemyWindup, state.secondEnemy = true, {x=270, GetAttackRange=enemy.GetAttackRange, GetAttackTarget=function() return bot end}
    state.enemies = {enemy, state.secondEnemy, state.secondEnemy}
    assert(not j.GetSideLaneCoverAttack(bot, state.enemies), 'do not take an unsafe support trade against a rotation')
end
print('PASS: both lane modes prefer reachable ranged creeps, preserve attack windups and respect tower pressure')

for _, overridden in ipairs({false, true}) do
    local state, mode, creep, enemy, bot = fixture(true, overridden)
    state.enemy, state.attacking, state.attackTarget = true, true, enemy
    mode.GetDesire()
    expect(state, mode, 'attack', creep)
    state.attacking, state.attackTarget, state.attackWait = false, creep, 0.36
    mode.GetDesire()
    expect(state, mode, 'hold', true)
    state.attackWait, state.attackTarget = nil, nil
    mode.Think()
    state.time = state.time + 0.15
    assert(not mode.J.HasPendingLaningLastHit(bot), 'a superseded order may immediately be reconsidered')

    state.enemy, state.allyWave, state.creepHP = false, true, 100
    bot.GetAttackRange = function() return 150 end
    creep.x = 310
    mode.GetDesire()
    expect(state, mode, 'move', 195)
end

do
    local state, mode, creep, _, bot = fixture(true, false)
    local ready = true
    bot.GetUnitName = function() return 'npc_dota_hero_skeleton_king' end
    bot.GetAbilityByName = function(_, name)
        assert(name == 'skeleton_king_mortal_strike')
        return {IsTrained = yes, IsActivated = yes, IsCooldownReady = function() return ready end,
            GetSpecialValueInt = function(_, key) assert(key == 'crit_mult'); return 160 end}
    end
    state.creepHP = 75
    assert(mode.GetDesire() == 0.9, 'a ready Mortal Strike makes this creep a last hit')
    expect(state, mode, 'attack', creep)
    ready = false
    assert(mode.GetDesire() ~= 0.9, 'do not predict bonus damage while Mortal Strike is on cooldown')
    expect(state, mode, 'move', -450)
end

for _, overridden in ipairs({false, true}) do
    local state, mode, _, _, bot = fixture(true, overridden)
    state.time, state.noCreeps = -50, true
    assert(mode.GetDesire() == 0.72, 'prepare for the first wave when no opening rune order owns the movement')
    expect(state, mode, 'move', 1600)
    bot.x, state.time = 1500, 25
    assert(mode.GetDesire() ~= 0.72, 'reaching the lane ends the rally order')
    bot.x, state.time, state.allyWave, state.enemy = 0, 180, true, true
    mode.GetDesire()
    expect(state, mode, 'move', -450)
end
print('PASS: first-wave commitment reaches the assigned lane and cores position behind their wave')

do
    local state, mode, _, _, bot = fixture(false)
    state.time, state.noCreeps = -50, true
    mode.RUNE_BOUNTY_2 = 0
    mode.GetRuneSpawnLocation = function() return 5300 end
    assert(mode.GetDesire() == 0.93, 'laning and rune modes can both protect the same opening route')
    expect(state, mode, 'move', 5300)
    bot.x = 5240
    local orders = #state.orders
    mode.Think()
    assert(#state.orders == orders, 'laning mode holds the opening rune instead of moving back to the tower')
end

do
    local s, lane, creep, _, bot = fixture(false)
    local j = lane.J
    s.time, s.partner, s.partnerHP = 418, true, 0.85
    local own = lane.GetTower(2, lane.TOWER_BOT_1)
    bot.x, own.x, creep.x = -850, 0, 1100
    lane.GetTower = function(team) return team == 2 and own or nil end
    creep.GetLocation, creep.CanBeSeen = function(self) return self.x end, yes
    local partner = j.GetLanePartner(bot)
    partner.x = 920
    partner.GetTeam = bot.GetTeam
    partner.GetLocation = function(self) return self.x end
    bot.DistanceFromFountain = function() return 4000 end
    lane.UNIT_LIST_ENEMY_CREEPS, lane.UNIT_LIST_ALLIED_CREEPS = 2, 3
    lane.GetUnitList = function(which) return which == 2 and {creep} or {} end
    lane.GetAmountAlongLane = function(_, point) return {distance=0,amount=point} end
    lane.IsLocationVisible = yes
    assert(lane.GetDesire() == 0.68, 'a ranged support far from a real wave can rejoin its lane core')
    expect(s, lane, 'move', 530)
    assert(not j.GetSideLaneReturnPoint(partner, lane.LANE_BOT), 'an already arrived core needs no reentry')
    s.partnerRetreat = true
    assert(not j.GetSideLaneReturnPoint(bot, lane.LANE_BOT), 'no solo trip into a contested lane')
    s.partnerRetreat, s.towerDive = false, true
    assert(not j.GetSideLaneReturnPoint(bot, lane.LANE_BOT), 'no route through recently observed opponents')
    s.towerDive, s.hp = false, 1
    bot.x, partner.x = -10000, 1000
    bot.DistanceFromFountain = function() return 700 end
    j.GetMP = function() return 0.95 end
    assert(j.GetSideLaneReturnPoint(bot, lane.LANE_BOT) == own.x,
        'a recovered support can walk from the fountain to tower cover when the defending partner is present')
    bot.IsInvulnerable = yes
    bot.HasModifier = function(_, name) return name == 'modifier_fountain_invulnerability' end
    assert(lane.GetDesire() == 0.68, 'fountain protection allows an eligible reentry to win mode selection')
    expect(s, lane, 'move', own.x)
    bot.HasModifier = no
    assert(lane.GetDesire() == 0, 'another invulnerability does not allow a reentry order')
    bot.IsInvulnerable = no
    j.GetMP = function() return 0.65 end
    assert(not j.GetSideLaneReturnPoint(bot, lane.LANE_BOT), 'finish healing mana before leaving the fountain')
end

do
    local s, lane, creep, _, bot = fixture(false)
    local j = lane.J
    creep.x, s.creepHP = 670, 70
    creep.GetLocation = function(self) return self.x end
    creep.GetUnitName = function() return 'npc_dota_creep_badguys_ranged' end
    s.allies = {{x=630}}
    local target, approach, _, urgent, point = j.GetLaningLastHitTarget(bot, {creep}, nil, 50, {})
    assert(target == creep and approach and not urgent and point == 240,
        'cross 220 units early for a ranged creep that is still one hit away from becoming a last hit')
    s.towerDive = true
    assert(not j.GetLaningLastHitTarget(bot, {creep}, nil, 50, {}), 'refuse the same step into recent enemy contact')

    -- Verify rejection categories on the actual path helper, without
    -- requiring tracing to be enabled or changing the selected route.
    local start = assert(source:find('local function GetLaningLastHitStep(', 1, true))
    local stop = assert(source:find('-- The laner is already', start, true))
    local step = setfenv(assert(loadstring(source:sub(start, stop - 1) ..
        'return GetLaningLastHitStep')), getfenv(lane.GetDesire))()
    local point, why = step(bot, creep, 670, nil, {})
    assert(not point and why == 'recent-enemy', 'distinguish a path veto from an absent last-hit window')
    s.towerDive, s.allies = false, {}
    point, why = step(bot, creep, 670, nil, {})
    assert(not point and why == 'no-friendly-screen', 'identify a missing creep screen separately')
    s.allies = {{x=630}}
    point, why = step(bot, creep, 670, nil, {})
    assert(point == 240 and not why, 'a permitted route still returns the original destination')
end

do
    local s, lane, creep, _, bot = fixture(false)
    local j = lane.J
    -- Replay-style gap: a ranged support is within one short step; the
    -- melee core just vetoed entry and cannot reach this creep.
    s.time, s.partner, s.partnerHP = 344, true, 0.9
    local core = j.GetLanePartner(bot)
    core.x, core.ohaLaneAdvanceBlockedAt = -330, s.time - 0.5
    bot.GetAttackRange = function() return 600 end
    creep.x, s.creepHP, s.incomingDamage, s.incomingDamageAt = 643, 105, 63, 0.74
    creep.GetLocation, creep.CanBeSeen = function(self) return self.x end, yes
    s.allies = {{x=540}}
    j.GetVisibleThreatAt = function() return 0, false end
    local function get()
        return j.GetLaningLastHitTarget(bot, {creep}, nil, 50, {})
    end
    local picked, approaching, _, urgent, point, handoff = get()
    assert(picked == creep and approaching and not urgent and point == 63 and handoff,
        'prepare one short support step after the core refused a different, dangerous route')
    expect(s, lane, 'move', 63)
    s.incomingDamageAt, bot.x = 0.2, 63
    expect(s, lane, 'attack', creep)
    bot.x, s.incomingDamageAt = 0, 0.74
    core.ohaLaneAdvanceBlockedAt = s.time - 3
    assert(not get(), 'expired core veto cannot order the support forward')
    core.ohaLaneAdvanceBlockedAt = s.time - 0.5
    creep.CanBeSeen = no
    assert(not get(), 'do not preposition for a hidden creep')
    creep.CanBeSeen = yes
    j.GetVisibleThreatAt = function(_, _, at) return 0, at == 31.5 end
    assert(not get(), 'refuse hard control on the crossing')
    j.GetVisibleThreatAt = function() return 0, false end
    s.allies = {}
    assert(not get(), 'do not step without a friendly wave')
    s.allies = {{x=540}}
    core.x = 510
    assert(not get(), 'do not take a creep the newly arrived core can reach')
    core.x, creep.x = -330, 701
    assert(not get(), 'do not widen the last-hit walk for a long exposed route')
end


for _, core in ipairs({false, true}) do
    local state, mode, creep, _, bot = fixture(core)
    local j = mode.J
    creep.x = 550
    creep.GetLocation = function(self) return self.x end
    creep.GetUnitName = function() return 'npc_dota_creep_badguys_flagbearer' end
    state.creepHP, state.incomingDamage, state.incomingDamageAt = 135, 90, 0.75
    state.allies = {{x = 460}}
    local target, approach, _, urgent, point = j.GetLaningLastHitTarget(bot, {creep}, nil, 50, {})
    assert(target == creep and approach and not urgent and point == 120,
        'enter range early when tracked damage is about to open a valuable last-hit window')
    assert(mode.GetDesire() == (core and 0.72 or 0.55))
    expect(state, mode, 'move', 120)

    local melee = setmetatable({x=200, GetHealth=function() return 40 end,
        GetUnitName=function() return 'npc_dota_creep_badguys_melee' end}, {__index=creep})
    local immediate, move = j.GetLaningLastHitTarget(bot, {creep, melee}, nil, 50, {})
    assert(immediate == melee and not move, 'take a free last hit before staging for a future one')
    state.wasHit = true
    assert(not j.GetLaningLastHitTarget(bot, {creep}, nil, 50, {}), 'never stage into recent enemy pressure')
    state.wasHit, state.incomingDamageAt = false, 2
    assert(not j.GetLaningLastHitTarget(bot, {creep}, nil, 50, {}), 'wait for a credible incoming last-hit window')
end

do
    local state, lane, creep, _, bot, tower = fixture(false)
    local j = lane.J
    creep.x, state.creepHP = 620, 180
    bot.GetNearbyTowers = function(_, _, hostile) return hostile and {} or {tower} end
    creep.GetUnitName = function() return 'npc_dota_creep_badguys_ranged' end
    creep.GetLocation = function(self) return self.x end
    creep.CanBeSeen = yes
    tower.GetAttackTarget = function() return creep end
    local point, target = j.GetTowerRangedPrepareStep(bot, tower, {creep}, {})
    assert(point == 190 and target == creep, '5:26: stage in tower cover before the ranged creep enters a last-hit window')
    assert(lane.GetDesire() == 0.68)
    expect(state, lane, 'move', point)
    state.allies = {{x=500}}
    j.GetVisibleThreatAt = function() return 0, true end
    assert(not j.GetTowerRangedPrepareStep(bot, tower, {creep}, {}), 'reachable control keeps the defender behind the tower')
    j.GetVisibleThreatAt = function() return 0, false end
    creep.CanBeSeen = no
    assert(not j.GetTowerRangedPrepareStep(bot, tower, {creep}, {}), 'the setup requires a visible creep')
    creep.CanBeSeen, j.HasPendingLaningLastHit = yes, yes
    local count = #state.orders
    lane.Think()
    assert(#state.orders == count, 'a pending attack finishes before the setup move')
end


do
    local state, lane, creep, enemy, bot, tower = fixture(true)
    local j = lane.J
    tower.GetUnitName = function() return 'npc_dota_goodguys_tower1_bot' end
    tower.GetTeam = function() return bot:GetTeam() end
    tower.x, bot.x, creep.x = 500, 200, 805
    bot.GetAttackRange = function() return 150 end
    bot.GetCurrentMovementSpeed = function() return 330 end
    bot.IsCastingAbility, bot.IsUsingAbility = no, no
    creep.GetLocation = function(self) return self.x end
    creep.GetUnitName = function() return 'npc_dota_creep_badguys_ranged' end
    creep.CanBeSeen = yes
    state.time, state.creepHP = 553, 312
    local point, picked = j.GetTowerRangedPrepareStep(bot, tower, {creep}, {})
    assert(point == 675 and picked == creep, 'R109: healthy solo melee core can stage for a visible ranged creep inside its own T1 cover')
    local spellDamage = 90
    local projectile = {caster=bot, location=470, ability={
        GetName=function() return 'skeleton_king_hellfire_blast' end,
        GetSpecialValueInt=function(_, k) return k == 'blast_speed' and 1000 or spellDamage end}}
    creep.GetIncomingTrackingProjectiles = function() return {projectile} end
    state.creepHP = 72
    assert(not j.GetTowerRangedPrepareStep(bot, tower, {creep}, {}),
        'R110: an already launched lethal spell lands before the melee approach')
    spellDamage = 40
    assert(j.GetTowerRangedPrepareStep(bot, tower, {creep}, {}) == point,
        'a nonlethal projectile does not own the creep')
    spellDamage, projectile.location = 90, -1000
    assert(j.GetTowerRangedPrepareStep(bot, tower, {creep}, {}) == point,
        'a late projectile does not own the early walk-in window')
    creep.GetIncomingTrackingProjectiles = function() return {} end
    assert(not j.GetTowerRangedPrepareStep(bot, tower, {creep}, {enemy}), 'do not use solo staging against visible opponents')
    state.towerDive = true
    assert(not j.GetTowerRangedPrepareStep(bot, tower, {creep}, {}), 'do not stage into last-seen threats')
    state.towerDive, state.hp = false, 0.79
    assert(not j.GetTowerRangedPrepareStep(bot, tower, {creep}, {}), 'an injured melee core keeps the safer posture')
    state.hp, creep.x = 0.99, 840
    assert(not j.GetTowerRangedPrepareStep(bot, tower, {creep}, {}), 'do not walk past the small approach budget')
end

-- R158 4:58.47: Shaman ordered a 333-range attack; the allied blast
-- killed the same ranged creep 0.06 s later, before the physical windup.
do
    local state, lane, creep, _, bot = fixture(false)
    local j = lane.J
    state.time, state.creepHP, bot.x, creep.x = 298.47, 59, 0, 333
    creep.GetUnitName = function() return 'npc_dota_creep_badguys_ranged' end
    creep.GetLocation = function(self) return self.x end
    creep.CanBeSeen = yes
    local canUsePicker = function()
        return j.GetLaningLastHitTarget(bot, {creep}, nil, 76, {})
    end
    assert(canUsePicker() == creep, 'ordinary ranged last hit stays valid')
    local damage, team = 90, bot:GetTeam()
    local caster = {GetTeam=function() return team end}
    local oldValid = j.IsValidHero
    j.IsValidHero = function(unit) return unit == caster or oldValid(unit) end
    local shot = {caster=caster, location=273, ability={
        GetName=function() return 'skeleton_king_hellfire_blast' end,
        GetSpecialValueInt=function(_,key) return key == 'blast_speed' and 1000 or damage end}}
    creep.GetIncomingTrackingProjectiles = function() return {shot} end
    assert(not canUsePicker(), 'an observed lethal allied spell already owns this last hit')
    damage=40
    assert(canUsePicker() == creep, 'nonlethal magic cannot reserve the creep')
    damage, shot.location=90,-1000
    assert(canUsePicker() == creep, 'a later allied spell cannot reserve the earlier hit')
    shot.location, team=273,3
    assert(canUsePicker() == creep, 'an enemy spell cannot claim an allied slot')
    team, shot.ability=2,nil
    assert(canUsePicker() == creep, 'unknown spell metadata must not guess ownership')
end

do
    local state, lane, creep, _, bot, tower = fixture(true)
    local j = lane.J
    tower.GetUnitName = function() return 'npc_dota_goodguys_tower1_bot' end
    tower.GetTeam = function() return 2 end
    bot.x, creep.x = 460, 700
    bot.GetAttackRange = function() return 150 end
    bot.GetNearbyTowers = function(_, _, hostile) return hostile and {} or {tower} end
    creep.GetUnitName = function() return 'npc_dota_creep_badguys_ranged' end
    creep.GetLocation = function(self) return self.x end
    creep.GetAttackTarget = function() return tower end
    creep.CanBeSeen = yes
    state.time, state.creepHP = 488, 85
    expect(state, lane, 'move', 570)
    local count = #state.orders
    lane.Think()
    assert(#state.orders == count, 'do not restart in-flight tower preparation each think')
    bot.x, state.time = 570, 488.4
    lane.Think()
    assert(#state.orders == count + 1 and state.orders[#state.orders][1] == 'attack'
        and state.orders[#state.orders][2] == creep, 'enter range then send exactly one attack')
    state.attackTarget = creep
    assert(j.HasPendingLaningLastHit(bot), 'a committed attack keeps its windup')
    state.time, state.previousShot, state.creepHP = 490, 488.6, 35
    expect(state, lane, 'attack', creep)
    assert(bot.ohaLaningAttackTarget == creep, 'normal last-hit policy collects the follow-up without a new prep order')
    bot.ohaLaningAttackTarget, bot.ohaResidentTowerStep = nil, nil
    state.towerDive = true
    assert(not j.GetSideTowerResidentShot(bot, tower, {creep}, {}), 'do not step into last seen enemies')
    state.towerDive = false
    j.GetVisibleThreatAt = function() return 0, true end
    assert(not j.GetSideTowerResidentShot(bot, tower, {creep}, {}), 'no reachable hard control even in range')
    j.GetVisibleThreatAt = function() return 0, false end
    creep.CanBeSeen = no
    assert(not j.GetSideTowerResidentShot(bot, tower, {creep}, {}), 'do not use fogged lane units')
    creep.CanBeSeen, creep.GetAttackTarget = yes, no
    assert(not j.GetSideTowerResidentShot(bot, tower, {creep}, {}), 'no speculative shove when the creep is not attacking the tower')
    creep.GetAttackTarget = function() return tower end
    state.incomingDamageAt, state.incomingDamage = 1.1, 40
    assert(not j.GetSideTowerResidentShot(bot, tower, {creep}, {}), 'do not pre-hit a pending natural one-swing window')
    state.incomingDamageAt, state.incomingDamage = nil, nil
    creep.GetUnitName = function() return 'npc_dota_badguys_siege' end
    creep.x = 1440
    assert(not j.GetSideTowerResidentShot(bot, tower, {creep}, {}), 'no long approach to a cart')
end
do
    local state, mode, _, enemy, bot = fixture(true)
    local j = mode.J
    state.hp, state.wasHit, state.incomingDamage = 0.73, true, 160
    local linked = true
    bot.HasModifier = function(_, name) return linked and name == 'modifier_warlock_fatal_bonds' end
    assert(j.IsLaningUnderPressure(bot, {enemy}), '4:21: do not return for a deny while still exposed after a linked trade')
    state.incomingDamage = 60
    assert(not j.IsLaningUnderPressure(bot, {enemy}), 'a linked laner may continue when the visible threat is minor')
    linked, state.incomingDamage = false, 160
    assert(not j.IsLaningUnderPressure(bot, {enemy}), 'a prior hit without the link does not trip this pressure rule')
end

do
    -- R206 1:20.93 was a direct Shock at 72 HP with the native core 171
    -- away in the preceding sample. Test a feasible arrival separately
    -- from a creep which would die before the core's first impact.
    local s, lane, creep, _, bot = fixture(false)
    local j = lane.J
    s.time, s.partner, s.partnerHP, s.partnerDamage, s.creepHP, s.attackDelay = 80.67, true, 0.99, 80, 72, 0.42
    local core = j.GetLanePartner(bot)
    core.ohaNativeSideLaneHandoff = true
    lane.BOT_MODE_LANING, lane.BOT_ACTION_TYPE_MOVE_TO = 1, 2
    local facing, side, action = true, lane.LANE_BOT, lane.BOT_ACTION_TYPE_MOVE_TO
    core.GetAssignedLane, bot.GetAssignedLane = function() return side end, function() return side end
    core.GetActiveMode = function() return lane.BOT_MODE_LANING end
    core.GetCurrentActionType = function() return action end
    core.GetCurrentMovementSpeed = function() return 300 end
    core.IsFacingLocation, core.IsRooted = function() return facing end, no
    creep.x, core.x = 220, 49
    creep.GetLocation, creep.CanBeSeen = function(self) return self.x end, yes
    for _, assigned in ipairs({lane.LANE_TOP, lane.LANE_BOT}) do
        side = assigned
        assert(not j.CanSupportTakeLaneLastHit(bot, creep), 'a closing native core can reach and finish the creep next')
        assert(not j.CanSecureLaneCreepWithSpell(bot, creep, 125, 2, 0.2, {}), 'the support spell yields the same creep')
    end
    s.finishingDamageAt = 0.3
    assert(j.CanSecureLaneCreepWithSpell(bot, creep, 125, 2, 0.2, {}), 'save a creep whose death beats the core to impact')
    s.finishingDamageAt, facing = nil, false
    assert(j.CanSupportTakeLaneLastHit(bot, creep), 'a core moving away does not reserve the creep')
    facing, action = true, lane.BOT_ACTION_TYPE_ATTACK
    assert(j.CanSupportTakeLaneLastHit(bot, creep), 'facing alone does not prove an approach')
    action, core.x = lane.BOT_ACTION_TYPE_MOVE_TO, -200
    assert(j.CanSupportTakeLaneLastHit(bot, creep), 'preserve the support fallback if the core is several steps away')
    core.x, s.creepHP = 49, 100
    s.incomingHits = {{time=0.8, damage=35}}
    assert(j.CanSupportTakeLaneLastHit(bot, creep), 'an uncommitted approach does not reserve a second attack window')
end

do
    local s, lane, creep, enemy, bot = fixture(false)
    s.time, s.noCreeps, s.partner = 14, true, true
    creep.x, creep.GetLocation = 1050, function(self) return self.x end
    bot.x, s.allies = 1650, {creep}
    assert(lane.GetDesire() == 0.72)
    expect(s, lane, 'move', 1280)

    bot.x, creep.x, s.partnerHP, s.allies = 0, 550, 0.8, {creep, creep}
    local j = lane.J
    assert(j.GetLaningCreepPosition(bot, lane.LANE_BOT, {creep}, nil, {}) == 205)
    s.creepAggro = true
    assert(not j.GetLaningCreepPosition(bot, lane.LANE_BOT, {creep}, nil, {}), 'yield when creeps already switched aggro')
    s.creepAggro, s.towerDive = false, true
    assert(not j.GetLaningCreepPosition(bot, lane.LANE_BOT, {creep}, nil, {}), 'do not stage into recently seen opponents')

    creep.x, s.creepHP, s.towerDive = 220, 28, false
    local core = j.GetLanePartner(bot)
    assert(not j.CanSupportTakeLaneLastHit(bot, creep), 'in-range core gets its uncommitted last hit while ready')
    core.IsChanneling = yes
    assert(j.CanSupportTakeLaneLastHit(bot, creep), 'a channeling core cannot reserve its next attack')
    assert(j.CanSecureLaneCreepWithSpell(bot, creep, 140, 2, 0.35, {}), 'the support may collect a living creep during the channel')
    core.IsChanneling = no
    assert(not j.CanSecureLaneCreepWithSpell(bot, creep, 140, 2, 0.35, {}), 'save the shot for a core that can still take it')
    core.IsChanneling, s.finishingDamageAt = yes, 0.25
    assert(not j.CanSecureLaneCreepWithSpell(bot, creep, 140, 2, 0.35, {}), 'do not spend the spell on a creep killed before impact')
    s.finishingDamageAt = nil

    s.hp, s.incomingDamage, s.creepProjectiles = 0.50, 450, 60
    assert(j.IsLaningUnderPressure(bot, {enemy}), 'already launched attacks can make a safe-looking exchange lethal')
    s.creepProjectiles = 0
    assert(not j.IsLaningUnderPressure(bot, {enemy}), 'evaluate only actual incoming projectiles')
end

for _, overridden in ipairs({false, true}) do
    local state, mode, creep, enemy, bot = fixture(true, overridden)
    state.mid, state.enemy = true, true
    bot.GetAssignedLane = function() return 2 end
    mode.GetDesire()
    state.creepHP, state.incomingDamage, state.incomingDamageAt = 70, 28, 0.45
    assert(mode.GetDesire() == 0.7, 'keep lane control when a shot will become available soon')
    expect(state, mode, nil)
    state.finishingDamageAt = 0.82
    expect(state, mode, nil)
    state.finishingDamageAt, state.incomingDamageAt = nil, 0.95
    expect(state, mode, 'attack', enemy)
    state.incomingDamageAt = nil
    state.incomingDamage = 0
    expect(state, mode, 'attack', enemy)
    state.finishingDamageAt, state.incomingDamage = nil, 28
    state.incomingDamageAt = 0.2
    expect(state, mode, 'attack', creep)
    state.creepHP, state.incomingDamageAt = 30, nil
    state.incomingDamage = 0
    state.enemyCreep, state.enemyWindup, state.enemyEta = creep, true, 0.16
    expect(state, mode, 'attack', enemy)
    state.enemyCreep, state.enemyWindup, state.proficiency, state.creepHP = nil, false, 0.5, 25
    expect(state, mode, 'attack', creep)
    state.proficiency, state.creepHP, state.manyCreeps = 1, 100, true
    expect(state, mode, nil)
    state.creepHP, state.allies, state.enemyCreep, state.enemyWindup, state.enemyEta = 135, {creep, creep, creep}, creep, true, 0.25
    expect(state, mode, 'attack', enemy)
    state.uphill = true
    expect(state, mode, nil)
    state.allyWave, state.allies, state.enemy, state.uphill = false, nil, false, false
    local far = setmetatable({x = 700}, {__index = creep})
    state.creeps = {far}
    expect(state, mode, 'move', 355)
    state.creepHP = 30
    expect(state, mode, 'move', 355)
end
print('PASS: reserve a shot for the next last-hit window, respect incoming denies, and trade with lane cover')

for _, overridden in ipairs({false, true}) do
    local state, mode, creep, enemy, bot = fixture(true, overridden)
    state.mid = true
    bot.GetAssignedLane = function() return mode.LANE_MID end
    bot.GetAttackCombatProficiency, enemy.GetAttackCombatProficiency = nil, nil
    assert(mode.GetDesire() == 0.9, 'the client without attack-type proficiency can still select a last hit')
    expect(state, mode, 'attack', creep)
    state.creepHP, state.attacking, state.attackTarget = 120, true, creep
    expect(state, mode, nil)
    state.previousShot = 1
    expect(state, mode, 'hold', true)
    state.creepHP = 30
    expect(state, mode, nil)
    state.enemy = true
    state.enemyCreep, state.enemyWindup, state.enemyEta, state.attacking = creep, true, 0.16, false
    expect(state, mode, 'attack', enemy)
end
print('PASS: missing combat proficiency falls back to physical damage and a finished order does not renew an auto-attack')

do
    local state, env, creep, _, bot = fixture(true, false)
    bot.GetAttackDamage = function() return 86 end
    bot.GetAttackCombatProficiency = nil
    local name = 'npc_dota_badguys_siege'
    creep.GetUnitName = function() return name end
    local function hasLastHit(hp)
        state.creepHP = hp
        return env.J.GetLaningLastHitTarget(bot, {creep}, nil, 86, {}) == creep
    end
    assert(not hasLastHit(60), 'R160: missing combat proficiency must not count 86 when the siege creep takes 43')
    assert(hasLastHit(43), 'the corrected siege hit must still be allowed at the lethal threshold')
    bot.GetAttackCombatProficiency = function() return 0.5 end
    assert(hasLastHit(43), 'a valid native multiplier must not be halved a second time')
    bot.GetAttackCombatProficiency = function() return 0 end
    assert(not hasLastHit(60), 'an unusable native value must take the siege-specific fallback')
    bot.GetAttackCombatProficiency = nil
    name = 'npc_dota_goodguys_siege'
    assert(not hasLastHit(60), 'either team siege creep uses the fallback')
    name = 'npc_dota_creep_badguys_ranged'
    assert(hasLastHit(60), 'the siege fallback must not change ordinary ranged creeps')
end
print('PASS: hero siege last hits use a dedicated fallback without double-counting native proficiency')

do
    local timingStart = assert(source:find('local function GetAttackSpeedMultiplier(', 1, true))
    local timingEnd = assert(source:find('function J.GetCreepAttackActivityWillRealDamage(', timingStart, true))
    local j = {IsAttacking = function(bot) return bot.windup end}
    local env = setmetatable({J = j, GameTime = function() return 100 end, GetScriptDirectory=function() return 'bots' end,
        GetUnitToUnitDistance = function(a, b) return math.abs(a.x - b.x) end}, {__index = _G})
    setfenv(assert(loadstring(source:sub(timingStart, timingEnd - 1))), env)()
    local target = {x=670}
    local sniper = {x=0, GetAttackSpeed = function() return 120 end, GetAttackPoint = function() return 0.24 end,
        GetAttackRange = function() return 550 end, GetCurrentMovementSpeed = function() return 300 end,
        GetLastAttackTime = function() return 99 end, GetSecondsPerAttack = function() return 1.35 end,
        GetAttackTarget = function() return target end, GetAnimCycle = function() return 0.12 end,
        GetAttackProjectileSpeed = function() return 3000 end}
    local impact, release = j.GetAttackProDelayTime(sniper, target)
    assert(math.abs(release - 0.6) < 0.0001 and math.abs(impact - (0.6 + 515 / 3000)) < 0.0001)
    target.x, sniper.windup = 400, true
    impact, release = j.GetAttackProDelayTime(sniper, target)
    assert(math.abs(release - 0.1) < 0.0001 and impact > release, 'finish the current shot without adding a second windup')
    sniper.GetAnimCycle = function() return 0.40 end
    sniper.GetLastAttackTime = function() return 99.8 end
    local _, nextRelease, nextWait = j.GetAttackProDelayTime(sniper, target)
    assert(nextWait > 0.9 and nextRelease > 1.1, 'a shot in backswing still has attack recovery')
    assert(j.GetAttackProDelayTime(sniper, target, true) == 0, 'the same released shot is already in the projectile pass')

    -- R159 3:56.30: the flags still look like a windup even though we
    -- observed the projectile from our previous order on this very creep.
    sniper.ohaLaningAttackTarget, sniper.ohaLaningAttackPreviousShot = target, 98.5
    sniper.GetAnimCycle = function() return 0.1824 end
    sniper.GetLastAttackTime = function() return 99.95 end
    target.CanBeSeen = yes
    target.GetIncomingTrackingProjectiles = function() return {{caster=sniper, is_attack=true}} end
    local _, recoveredRelease, recovery = j.GetAttackProDelayTime(sniper, target)
    assert(recovery > 1 and recoveredRelease > 1.2, 'a confirmed released shot cannot justify a second immediate order')
    assert(j.GetAttackProDelayTime(sniper, target, true) == 0, 'do not count a released attack again in the windup pass')

    -- Animation alone still describes a real first windup; do not gate it
    -- on seeing a projectile that does not exist yet.
    for _, projectiles in ipairs({{}, {{caster={}, is_attack=true}}, {{caster=sniper, is_attack=false}}}) do
        target.GetIncomingTrackingProjectiles = function() return projectiles end
        local _, currentRelease, currentWait = j.GetAttackProDelayTime(sniper, target)
        assert(math.abs(currentRelease - 0.048) < 0.0001 and currentWait == 0)
    end
    target.GetIncomingTrackingProjectiles = function() return {{caster=sniper, is_attack=true}} end
    sniper.GetLastAttackTime = function() return 98.5 end
    local _, realWindup, realWait = j.GetAttackProDelayTime(sniper, target, true)
    assert(math.abs(realWindup - 0.048) < 0.0001 and realWait == 0, 'the next actual windup still counts')
    sniper.ohaLaningAttackPreviousShot = 97.0
    local _, recoveredWindup = j.GetAttackProDelayTime(sniper, target, true)
    assert(math.abs(recoveredWindup - 0.048) < 0.0001, 'an old, slow projectile cannot block a recovered swing')
end

do
    local state, env, _, _, bot = fixture(true, false)
    state.mid, state.enemy, state.time = true, true, 120
    bot.GetAssignedLane = function() return env.LANE_MID end
    bot.GetActiveMode, bot.GetActiveModeDesire = function() return 0 end, function() return 0 end
    env.BOT_ACTION_TYPE_IDLE, env.BOT_ACTION_TYPE_PICK_UP_RUNE = 1, 2
    bot.GetCurrentActionType = function() return env.BOT_ACTION_TYPE_IDLE end
    bot.GetNearbyCreeps = empty
    bot.Action_PickUpRune = function(_, rune) state.picked = rune end
    env.J.GetEnemiesNearLoc, env.J.Utils.CountEnemyHeroesNear = empty, function() return 0 end
    env.J.GetMP = function() return 0.9 end
    env.GetAncient = function() return {GetLocation = function() return -3000 end} end
    env.Vector, env.TEAM_DIRE = function(x) return x end, 3
    env.RUNE_POWERUP_1, env.RUNE_POWERUP_2, env.RUNE_BOUNTY_1, env.RUNE_BOUNTY_2 = 1, 2, 3, 4
    env.RUNE_STATUS_AVAILABLE, env.RUNE_STATUS_UNKNOWN, env.RUNE_STATUS_MISSING, env.RUNE_WATER = 1, 2, 3, 4
    env.BOT_MODE_DESIRE_HIGH, env.BOT_MODE_DESIRE_MODERATE = 0.75, 0.5
    local runeId, runeDistance, runeStatus = env.RUNE_POWERUP_1, 60, env.RUNE_STATUS_AVAILABLE
    env.GetRuneType = function() return env.RUNE_WATER end
    env.GetRuneStatus = function() return runeStatus end
    env.GetRuneSpawnLocation = function() return runeDistance end
    local requireFixture = env.require
    env.require = function(name)
        if name == 'bots/Customize/general' then return {} end
        if name == 'bots/FunLib/opening_rune' or name == 'bots/FunLib/bounty_pickup' then return setfenv(assert(loadfile(name .. '.lua')), env)() end
        return requireFixture(name)
    end
    local runeFile = assert(io.open('bots/mode_rune_generic.lua', 'rb'))
    local runeSource = runeFile:read('*a')
    runeFile:close()
    local runeMode = setfenv(assert(loadstring(runeSource .. '\nreturn X')), env)()
    runeMode.UpdateWisdom = function() end
    local getBestRune = runeMode.GetBestRune
    runeMode.GetBestRune = function() return runeId, runeDistance end
    runeMode.GetScaledDesire = function(desire) return desire end
    for _, id in ipairs({env.RUNE_POWERUP_1, env.RUNE_POWERUP_2}) do
        runeId = id
        assert(env.GetDesire() > 0, 'an idle mid laner in a 1v1 can take either nearby water rune')
        env.Think()
        assert(state.picked == id)
    end
    runeDistance = 480
    assert(env.GetDesire() == 0, 'keep a reachable last hit instead of leaving for water')
    runeStatus = env.RUNE_STATUS_UNKNOWN
    assert(env.GetDesire() == 0, 'do not leave a last hit to check a rune with unknown status')
    runeId = -1
    assert(env.GetDesire() == 0)
    env.Think()

    state.time, runeDistance, runeStatus = 366, 480, env.RUNE_STATUS_AVAILABLE
    env.GetTeamMember = function() return bot end
    env.GetRuneType = function() return 5 end
    env.GetRuneStatus = function(id)
        return id == env.RUNE_POWERUP_1 and runeStatus or env.RUNE_STATUS_MISSING
    end
    env.GetRuneSpawnLocation = function(id) return id == env.RUNE_POWERUP_1 and runeDistance or 3000 end
    runeMode.GetBestRune = getBestRune
    runeMode.GetBountyAssignment = function() return env.RUNE_BOUNTY_1, 300 end
    local distractions = {GetActualIncomingDamage = function(_, damage) return damage end, GetHealth = function() return 30 end}
    bot.GetNearbyCreeps = function() return {distractions} end
    assert(env.GetDesire() == 0.88, 'an available nearby power rune takes precedence over a closer bounty')
    env.Think()
    local order = state.orders[#state.orders]
    assert(order[1] == 'move' and order[2] == runeDistance, 'move to the rune without detouring to hit a creep')
    runeStatus = env.RUNE_STATUS_MISSING
    env.Think()
    assert(state.orders[#state.orders][1] == 'hold', 'cancel the move when the rune is taken before arrival')
    runeDistance, runeStatus = 50, env.RUNE_STATUS_AVAILABLE
    assert(env.GetDesire() == 0.88)
    env.Think()
    assert(state.picked == env.RUNE_POWERUP_1, 'claim the rune as soon as it is in reach')
end
print('PASS: stay for a reachable last hit, collect water and power runes, and cancel a lost rune move')

do
    local state, env, creep, _, bot = fixture(false, false)
    local j = env.J
    local file = assert(io.open('bots/ability_item_usage_generic.lua', 'rb'))
    local source = file:read('*a')
    file:close()
    local tpStart = assert(source:find('X.ConsiderItemDesire["item_tpscroll"] = function', 1, true))
    local tpEnd = assert(source:find('X.ConsiderItemDesire["item_urn_of_shadows"]', tpStart, true))
    local laneStart = assert(source:find('function X.GetLaningTPLocation(', 1, true))
    local laneEnd = assert(source:find('function X.GetPushTPLocation(', laneStart, true))
    env.X = {ConsiderItemDesire={}, GetNumHeroWithinRange=function() return 0 end,
        IsInvFull=function() return state.buy end, GetNumStashItem=function() return 1 end,
        IsThereRecipeInStash=yes, IsFarmingAlways=no, CanJuke=yes}
    env.bot, env.botName, env.team = bot, bot:GetUnitName(), 2
    env.BOT_MODE_RETREAT, env.BOT_MODE_LANING = 7, 8
    env.BOT_MODE_DESIRE_MODERATE, env.BOT_ACTION_DESIRE_HIGH, env.BOT_ACTION_DESIRE_NONE = 0.5, 0.75, 0
    j.GetShrapnelEscapeLocation, j.IsItemAvailable = function() end, function() end
    j.IsDefending, j.IsPushing, j.IsGoingOnSomeone, j.IsInTeamFight, j.IsDoingRoshan, j.IsStuck = no, no, no, no, no, no
    j.GetAllyCount, j.GetAttackProjectileDamageByRange = function() return 1 end, function() return 0 end
    j.GetTeamFountain, j.GetMP = function() return -7000 end, function() return 0.5 end
    j.ShouldKeepLaningWave = function() return state.sourceWave end
    j.GetNearbyHeroes, j.Role, j.GetModifierTime = empty, {ShouldTpToDefend=no}, function() return 4 end
    bot.GetHealth = function() return state.hp * 1000 end
    bot.IsRooted = no
    bot.HasModifier = function(_, m) return state.rupture and m == 'modifier_bloodseeker_rupture' end
    bot.GetActiveMode, bot.GetActiveModeDesire = function() return state.mode or 7 end, function() return 0.8 end
    bot.DistanceFromFountain = function() return state.atBase and 0 or 6500 end
    bot.GetActualIncomingDamage = function(_, damage) return damage end
    env.GetLaneFrontAmount = function() return 0.5 end
    env.GetAmountAlongLane = function(lane) state.destinationLane = lane; return {amount=0, distance=6000} end
    j.CanCommitToLaneTeleport = function(_, at, requireClear)
        return not state.unsafe and (not requireClear or #j.GetLastSeenEnemiesNearLoc(at, 1100) == 0)
    end
    local utilFile = assert(io.open('bots/FunLib/jmz_func.lua', 'rb'))
    local util = utilFile:read('*a')
    utilFile:close()
    local a = assert(util:find('function J.GetTeleportHomeLane(', 1, true))
    local b = assert(util:find('function J.TraceLaneTeleport(', a, true))
    env.LaneTeleportPolicy = dofile('bots/FunLib/lane_teleport_policy.lua')
    env.GetUnitToLocationDistance = function(_, at) return state.atBase and 6000 or math.abs(bot.x-at) end
    setfenv(assert(loadstring(util:sub(a, b-1))), env)()
    setfenv(assert(loadstring(source:sub(laneStart, laneEnd-1) .. source:sub(tpStart, tpEnd-1))), env)()
    local teleport = env.X.ConsiderItemDesire.item_tpscroll
    env.GetTower().x = 300
    state.partner, state.partnerHP, state.partnerHit, state.hp, state.buy = true, 0.28, true, 0.66, true
    assert(teleport() == 0, 'the healthy cover does not recall for an item while its partner resets')
    state.buy, state.rupture = false, true
    local desire, destination = teleport()
    assert(desire > 0 and destination == j.GetTeamFountain(), 'immediate escape from Rupture retains priority')
    state.rupture, state.partner, state.hp, state.pressure = false, false, 0.17, true
    desire, destination = teleport()
    assert(desire > 0 and destination == j.GetTeamFountain(), 'a critically wounded laner can recall')
    state.atBase, state.mode, state.hp, state.pressure = true, 8, 1, false
    bot.GetAssignedLane = function() return env.LANE_TOP end
    desire, destination = teleport()
    assert(desire > 0 and destination == 50,
        'return to the actual side lane behind the T1 even when the default role lane differs')
    state.fallbackTower = {GetLocation = function() return -3200 end}
    j.GetLastSeenEnemiesNearLoc = function(at) return at == 50 and {6, 7} or {} end
    desire, destination = teleport()
    assert(desire > 0 and destination == -3450, 'return behind a safe T2 when the surviving side T1 is contested')
    state.fallbackTower = nil
    bot.ohaCarryLaneRecoveryUntil = state.time + 20
    j.GetLastSeenEnemiesNearLoc = function() return {6, 7} end
    assert(teleport() == 0, 'the same contested lane is unsafe immediately after a forced reset')
    state.partner, state.partnerHP = true, 0.9
    local front = env.GetLaneFrontLocation()
    j.GetLastSeenEnemiesNearLoc = function(at) return at == front and {6, 7} or {} end
    assert(teleport() > 0, 'a clear protected landing with a healthy support is usable despite a contested front')
    state.partner = false
    state.mode, state.hp = 7, 0.83
    assert(teleport() > 0, 'return from a reset into a clear rear landing even if the front is contested and support is away')
    j.GetLastSeenEnemiesNearLoc = empty
    assert(teleport() > 0, 'return on a clear lane even during the recovery window')
    state.unsafe = true
    assert(teleport() == 0, 'do not teleport back into a dangerous landing')

    state.atBase, state.unsafe, state.buy, state.sourceWave = false, false, true, true
    env.GetAmountAlongLane = function() return {amount=0.5, distance=0} end
    assert(teleport() == 0, 'keep a safe wave even if a recipe is still in the stash')
    state.sourceWave = false
    assert(teleport() == 0, 'stash upgrade cannot spend a scroll during the lane phase')
    j.IsInLaningPhase = no
    desire, destination = teleport()
    assert(desire > 0 and destination == j.GetTeamFountain(), 'can complete the item after the safe wave is gone')

    state.atBase, state.mode, state.hp, state.buy = true, 8, 1, false
    bot.GetAssignedLane = function() return env.LANE_MID end
    env.GetAmountAlongLane = function() return {amount=0, distance=6000} end
    local contested = true
    local checkLanding = j.CanCommitToLaneTeleport
    j.CanCommitToLaneTeleport = function(_, _, requireClear) return not requireClear or not contested end
    assert(teleport() == 0, 'a lingering laning mode cannot send a farm teleport onto a contested mid front')
    contested = false
    assert(teleport() > 0, 'a clear front is still usable after the lane phase')
    j.CanTakePostFightTrip = no
    assert(teleport() == 0, 'a normal lane return respects the shared defense timing')
    j.CanTakePostFightTrip, j.CanCommitToLaneTeleport = nil, checkLanding
    state.atBase = false

    local front = env.GetTower(nil, env.TOWER_TOP_1)
    state.fallbackTower = {GetLocation = function() return 1700 end}
    front.x, state.unsafe = 6000, false
    local defend = env.X.GetDefendTPLocation
    assert(defend(env.LANE_TOP) == 5700, 'defensive teleports choose a landing beside a living tower')
    j.CanCommitToLaneTeleport = function(_, point) return point ~= 5700 end
    assert(defend(env.LANE_TOP) == 1400, 'use the rear tower if the forward landing is dangerous')

    env.IsLocationVisible = yes
    local second = setmetatable({}, {__index = creep})
    env.GetUnitList = function() return state.wave or {} end
    assert(not env.X.CanTeleportToFarm(200, 150), 'no teleport for an empty visible lane')
    state.wave = {creep, second}
    assert(env.X.CanTeleportToFarm(200, 150), 'a safe landing and a real wave can justify the farm teleport')
    j.CanCommitToLaneTeleport = function(_, point) return point ~= 200 end
    assert(not env.X.CanTeleportToFarm(200, 150), 'a safe landing alone does not justify walking into a dangerous wave')
end
print('PASS: stagger fountain resets and choose safe teleport destinations for lanes, towers, and visible waves')

do
    local s, env, creep, enemy, bot = fixture(true)
    local j = env.J
    s.time, s.hp, s.creepHP, s.allyWave = 362.60, 0.84, 850, true
    bot.GetAttackRange = function() return 150 end
    creep.x, enemy.x = 500, 920
    creep.GetLocation = function() return creep.x end
    local rival = setmetatable({x=1020}, {__index=enemy})
    s.secondEnemy, s.enemies = rival, {enemy, rival}
    env.GetLaneFrontLocation = function(_, _, offset) return 550 + offset end
    env.BOT_ACTION_TYPE_MOVE_TO = 2
    bot.GetCurrentActionType = function() return 2 end
    j.GetLastSeenEnemiesNearLoc = empty
    j.GetVisibleThreatAt = function(_, _, point)
        if point >= 100 then return 163, true, 2 end
        return 0, false, 0
    end
    assert(not j.GetLaningCreepPosition(bot, env.LANE_BOT, {creep}, nil, s.enemies),
        'the primary setup detects the two-hero risk')
    env.GetDesire()
    expect(s, env, 'hold', true)
    j.SubmitLaneMove(bot, 120, 'ability-approach')
    expect(s, env, nil)
    j.GetVisibleThreatAt = function(_, _, point)
        if point > 300 then return 163, true, 2 end
        return 0, false, 0
    end
    expect(s, env, 'move', 270)
    j.GetVisibleThreatAt = function() return 163, true, 2 end
    bot.x = 410
    s.creepHP = 30
    expect(s, env, 'attack', creep)
end

do
    local s, env, creep, enemy, bot = fixture(true)
    local j = env.J
    bot.GetAttackRange = function() return 150 end
    creep.x, enemy.x = 500, 920
    creep.GetLocation = function() return creep.x end
    local rival = setmetatable({x=1020}, {__index=enemy})
    s.allies = {{x=360}, {x=440}}
    j.GetLastSeenEnemiesNearLoc = empty
    local oldThreat = j.GetVisibleThreatAt
    j.GetVisibleThreatAt = function(_, _, point)
        if point > 100 and point < 330 then return bot:GetHealth() * 0.30, false, 2 end
        return 0, false, 0
    end
    assert(not j.GetLaningCreepPosition(bot, env.LANE_BOT, {creep}, nil, {enemy,rival}, true),
        'do not walk through the two-hero trade corridor just because the final point is clear')
    assert(j.GetLaningCreepPosition(bot, env.LANE_BOT, {creep}, nil, {enemy}, true),
        'do not make a safe single-opponent last hit more passive')
    j.GetVisibleThreatAt = function() return 0, false, 0 end
    assert(j.GetLaningCreepPosition(bot, env.LANE_BOT, {creep}, nil, {enemy,rival}, true),
        'two visible enemies alone are not a veto if neither can punish the path')
    j.GetVisibleThreatAt = oldThreat
end

do
    local s, env, creep, enemy, bot = fixture(true)
    bot.GetAttackRange = function() return 150 end
    creep.x = 950
    creep.GetLocation = function() return creep.x end
    s.allies = {{x=850}, {x=910}}
    local function position()
        return env.J.GetLaningCreepPosition(bot, env.LANE_BOT, {creep}, nil, {})
    end
    assert(position() == 835, 'the melee core rejoins a visible wave with two allied creeps covering its approach')
    s.allies = {{x=850}}
    assert(position() == nil, 'a single covering creep cannot justify the longer approach')
    s.allies, s.towerDive = {{x=850}, {x=910}}, true
    assert(position() == nil, 'do not walk into recently seen opponents to catch a wave')
    creep.x, enemy.x, s.towerDive = 250, 275, false
    local rival = setmetatable({x=350}, {__index=enemy})
    s.secondEnemy = rival
    local safe = env.J.GetLaningCreepPosition(bot, env.LANE_BOT, {creep}, nil, {enemy,rival})
    assert(safe and safe < bot.x, 'a zoned melee hero waits behind the wave instead of walking back into both opponents')
end

do
    local state, mode, creep, enemy, bot = fixture(true, false)
    state.enemy, state.enemyHealth, state.creepHP = true, 30, 250
    assert(mode.J.GetSideLaneFinishTarget(bot, {enemy}) == enemy)
    mode.GetDesire()
    expect(state, mode, 'attack', enemy)
    state.creepHP = 30
    expect(state, mode, 'attack', creep)
    state.creepHP, state.enemyProtected = 250, true
    assert(mode.J.GetSideLaneFinishTarget(bot, {enemy}) == nil, 'do not gamble into protection')
    state.enemyProtected, enemy.x = false, 500
    assert(mode.J.GetSideLaneFinishTarget(bot, {enemy}) == nil, 'do not chase a low enemy out of reach')
end
print('PASS: take an immediate safe finishing hit without dropping a real last hit')

do
    local state, mode, creep, _, bot = fixture(true, false)
    state.campPlan, bot.ohaLaneCamp = {kind='pull'}, {kind='pull'}
    assert(mode.GetDesire() == 0.9, 'an active pull does not hide an immediate core last hit')
    mode.Think()
    assert(state.orders[1][1] == 'attack' and state.orders[1][2] == creep
        and state.cancelCamp == 'last-hit-now', 'issue the last hit, not the camp order')
end

for _, covered in ipairs({false, true}) do
    local state, lane, creep, _, bot = fixture(true, false)
    state.deniable = true
    local deny = setmetatable({
        x=170, GetTeam=function() return 2 end,
        GetUnitName=function() return 'npc_dota_creep_goodguys_ranged' end
    }, {__index=creep})
    state.allies = {deny}
    if covered then
        local tower = lane.GetTower()
        tower.x = 0
        lane.J.GetLaningHoldTower = function() return tower end
    end
    local owner = lane.require('bots/FunLib/action_owner')
    owner.Install(bot)
    local attempt, attack = 0, bot.Action_AttackUnit
    bot.Action_AttackUnit = function(self, target, once)
        if target == creep then attempt = attempt + 1; return end
        return attack(self, target, once)
    end
    lane.GetDesire()
    expect(state, lane, 'attack', deny)
    assert(attempt == 1 and bot.ohaLaningAttackTarget == deny,
        'a rejected last-hit order consumes neither the tick nor the deny opportunity')
end

do
    local state, mode, creep, _, bot = fixture(false, false)
    state.noCreeps, state.deniable = true, true
    local ranged = setmetatable({x=170, GetTeam=function() return 2 end,
        GetUnitName=function() return 'npc_dota_creep_goodguys_ranged' end}, {__index=creep})
    state.allies = {ranged}
    state.campPlan, bot.ohaLaneCamp = {kind='pull'}, {kind='pull'}
    mode.J.GetSideLanePressureTarget = function() return {x=350} end
    assert(mode.GetDesire() == 0.76, 'make a reachable ranged deny compete correctly')
    mode.Think()
    assert(state.orders[1][1] == 'attack' and state.orders[1][2] == ranged
        and state.cancelCamp == 'deny-now', 'deny the ranged creep before an optional pull or poke')
end

do
    local state, mode, creep, _, bot = fixture(false, false)
    local j = mode.J
    state.partner = true
    local partner = j.GetLanePartner(bot)
    partner.x = creep.x + 176
    assert(j.CanSupportTakeLaneLastHit(bot, creep), 'secure a lethal hit if the uncommitted core is just outside range')
    partner.x = creep.x + 400
    partner.GetTeam = function() return 2 end
    partner.GetAttackProjectileSpeed = function() return 1000 end
    assert(j.CanSupportTakeLaneLastHit(bot, creep), 'do not reserve the last hit for a distant uncommitted core')
    partner.GetAttackTarget = function() return creep end
    assert(not j.CanSupportTakeLaneLastHit(bot, creep), 'respect a committed core order when the timing still works')
    local passable = mode.IsLocationPassable
    mode.IsLocationPassable = function(point) return point < creep.x + 200 end
    assert(j.CanSupportTakeLaneLastHit(bot, creep),
        'a stale attack target beyond a blocked approach cannot reserve the last hit')
    assert(mode.GetDesire() > 0)
    expect(state, mode, 'attack', creep)
    mode.IsLocationPassable = passable
    creep.GetUnitName = function() return 'npc_dota_creep_badguys_ranged' end
    creep.CanBeSeen = yes
    partner.ohaLaneAdvanceBlockedAt = state.time - 0.5
    assert(j.CanSupportTakeLaneLastHit(bot, creep), 'fresh route veto releases only an in-range safe support shot')
    assert(mode.GetDesire() > 0)
    expect(state, mode, 'attack', creep)
    j.GetVisibleThreatAt = function() return 0, true end
    assert(not j.CanSupportTakeLaneLastHit(bot, creep), 'support must not replace the core while threatened by control')
    j.GetVisibleThreatAt = function() return 0, false end
    partner.ohaLaneAdvanceBlockedAt = state.time - 3
    assert(not j.CanSupportTakeLaneLastHit(bot, creep), 'expired route veto does not release the core reservation')
    partner.ohaLaneAdvanceBlockedAt = state.time - 0.5
    partner.x = creep.x + 100
    assert(not j.CanSupportTakeLaneLastHit(bot, creep), 'core back in range owns the last hit')
    partner.x = creep.x + 180
    partner.ohaLaningAttackTarget, partner.ohaLaningAttackUntil = creep, state.time + 0.3
    partner.Action_AttackUnit=function()end
    partner.ohaLaningAttackOrder=j.IssueOwnedAction(partner,'test-last-hit','Action_AttackUnit',creep,true)
    partner.GetLastAttackTime = function() return 0 end
    partner.ohaLaningAttackPreviousShot = 0
    assert(not j.CanSupportTakeLaneLastHit(bot, creep), 'preserve a pending core swing even just outside normal range')
    partner.ohaLaningAttackTarget, partner.ohaLaningAttackUntil = nil, nil
    partner.x = creep.x + 400
    state.partnerRetreat = true
    assert(j.CanSupportTakeLaneLastHit(bot, creep), 'release a retreating core reservation')
    creep.GetIncomingTrackingProjectiles = function() return {{caster=partner, is_attack=true, location=100}} end
    assert(not j.CanSupportTakeLaneLastHit(bot, creep), 'do not steal a lethal projectile already fired by the retreating core')
end
print('PASS: 9107324797 lane arbitration: queued pull, ranged deny, and last-hit ownership')

do
    local state, mode, creep, _, bot = fixture(false, false)
    local j = mode.J
    state.noCreeps, state.deniable, state.partner = true, true, true
    local partner = j.GetLanePartner(bot)
    local ranged = setmetatable({x=165, GetTeam=function() return 2 end,
        GetUnitName=function() return 'npc_dota_creep_goodguys_ranged' end}, {__index=creep})
    local melee = setmetatable({x=175, GetTeam=function() return 2 end}, {__index=creep})
    state.allies = {ranged, melee}
    local winding = true
    local previousDelay = j.GetAttackProDelayTime
    partner.GetAttackTarget = function() return winding and ranged or nil end
    j.GetAttackProDelayTime = function(unit, target)
        if unit == partner then return 0.15, 0.10, 0 end
        return previousDelay(unit, target)
    end
    j.IsAttacking = function(unit) return unit == partner and winding end
    expect(state, mode, 'attack', melee)
    winding = false
    expect(state, mode, 'attack', ranged)
end
print('PASS: duo deny divides targets only while an earlier allied lethal swing is committed')

for _, overridden in ipairs({false, true}) do
    local state, mode, creep, enemy, bot = fixture(false, overridden)
    local j = mode.J
    creep.x, creep.GetLocation = 520, function(self) return self.x end
    state.allies = {setmetatable({x = 420, GetTeam = function() return 2 end}, {__index = creep})}
    j.VectorTowards = function(origin, dest, distance) return origin + (dest > origin and distance or -distance) end
    local function step(tower, enemies)
        return select(5, j.GetLaningLastHitTarget(bot, {creep}, tower, 50, enemies or {}))
    end
    assert(step() == 90, 'close only the shortfall behind an allied creep')
    assert(mode.GetDesire() == 0.55)
    expect(state, mode, 'move', 90)
    bot.x = 90
    expect(state, mode, 'attack', creep)
    bot.x = 0
    state.partner = true
    j.GetLanePartner(bot).x = 510
    assert(not step(), 'leave a reachable lethal shot to the core')
    state.partner = false
    assert(not step(nil, {enemy}), 'no forward step into a defender')
    state.towerIdle = true
    assert(not step(bot:GetNearbyTowers(1200, true)[1]), 'no enemy tower approach')
    state.towerIdle, state.towerDive = false, true
    assert(not step(), 'respect last seen danger')
    state.towerDive, state.wasHit = false, true
    assert(not step(), 'do not reenter after taking hero damage')
    state.wasHit, state.allies = false, {}
    assert(not step(), 'keep the wave in front')
    state.allies = {creep}
    creep.x = 600
    assert(not step(), 'do not chase a distant creep')
end
print('PASS: side supports finish an unclaimed creep after a short covered step')

do
    local state, mode, creep, enemy, bot = fixture(false, false)
    local j = mode.J
    bot.GetAttackRange = function() return 600 end
    enemy.GetAttackRange = function() return 400 end
    enemy.x = 525
    state.creepHP, state.enemy, state.enemyWindup = 320, true, true
    state.enemyCreep = setmetatable({GetHealth=function() return 35 end}, {__index=creep})
    state.deniable, state.allies = true, {creep, creep}
    assert(mode.GetDesire() == 0.71, 'contest a ranged deny while the allied core is away')
    expect(state, mode, 'attack', enemy)
    state.enemyWindup = false
    assert(not j.GetSideLanePressureTarget(bot, {enemy}, nil, 600), 'wait for a real creep attack')
    state.enemyWindup, state.towerDive = true, true
    assert(not j.GetSideLanePressureTarget(bot, {enemy}, nil, 600), 'respect a second last-seen opponent')
    state.towerDive, enemy.x = false, 420
    assert(not j.GetSideLanePressureTarget(bot, {enemy}, nil, 600), 'avoid an even-range trade alone')
    enemy.x, state.creepHP = 525, 30
    expect(state, mode, 'attack', creep)
end
print('PASS: punish a ranged creep attack from a covered range advantage and still take the immediate last hit')

do
    local state, mode, creep, enemy, bot = fixture(false, false)
    local j = mode.J
    state.partner, state.enemy, state.enemyWindup = true, true, true
    local partner = j.GetLanePartner(bot)
    partner.x, partner.IsCreep = 380, no
    partner.GetLocation = function(self) return self.x end
    enemy.x = 778
    mode.GetTower().x = 2100
    enemy.GetAttackRange, bot.GetAttackRange = function() return 400 end, function() return 600 end
    enemy.IsFacingLocation = yes
    enemy.GetAttackTarget = function() return partner end
    state.creepHP, state.allies = 320, {creep, creep, creep}
    j.VectorTowards = function(origin, _, distance) return origin + distance end
    assert(mode.GetDesire() == 0.68)
    expect(state, mode, 'move', 198)
    enemy.x = 948
    assert(not j.GetSideLanePressureStep(bot, {enemy}), 'do not follow an opponent off the wave')
    enemy.x, enemy.IsFacingLocation = 778, no
    assert(not j.GetSideLanePressureStep(bot, {enemy}), 'cancel a step after the opponent turns away')
    enemy.IsFacingLocation, state.allies, state.creeps = yes, {creep}, {creep, creep, creep}
    assert(not j.GetSideLanePressureStep(bot, {enemy}), 'do not take a one-against-three creep trade')
end
print('PASS: a covered support can contest a ranged attack on its core from a short step away')

do
    local state, mode, creep, enemy, bot = fixture(false, false)
    state.partner, state.enemyWindup, state.allies = true, true, {creep,creep}
    state.enemyCreep = setmetatable({GetTeam=function() return 2 end, GetHealth=function() return 35 end}, {__index=creep})
    state.creepHP = 300
    enemy.x, creep.x = 515, 485
    enemy.GetAttackRange, bot.GetAttackRange = function() return 150 end, function() return 600 end
    local other=setmetatable({x=1250}, {__index=enemy})
    state.secondEnemy=other
    assert(mode.J.GetSideLanePressureTarget(bot,{enemy,other},nil,600)==enemy,
        'covered ranged support can hit a farming melee hero while a second defender is out of reach')
    other.x=440
    assert(not mode.J.GetSideLanePressureTarget(bot,{enemy,other},nil,600),
        'a second defender in contact makes that same shot unsafe')
end

do
    local state, mode, creep, enemy, bot = fixture(true, false)
    local j = mode.J
    state.partner, state.partnerHP, state.enemy, state.enemyWindup = true, 0.90, true, true
    state.creepHP, state.allies = 80, {creep, creep}
    bot.x, enemy.x, creep.x = 0, 560, 280
    enemy.GetAttackRange = function() return 400 end
    local creepHealth = 85
    state.enemyCreep = setmetatable({GetTeam=function() return 2 end, GetHealth=function() return creepHealth end}, {__index=creep})
    state.enemyEta, state.enemyRelease = 0.55, 0.45
    assert(not j.GetSideLaneSpellTradeTarget(bot, {enemy}, nil, 600), 'do not spend mana on a nonlethal prep hit')
    creepHealth = 41
    assert(j.GetSideLaneSpellTradeTarget(bot, {enemy}, nil, 600) == enemy, 'cast from our position against a real enemy last hit')
    assert(j.GetSideLaneSpellTradeTarget(bot, {enemy}, nil, 600, 0.15) == enemy, 'an instant stun can interrupt before release')
    assert(not j.GetSideLaneSpellTradeTarget(bot, {enemy}, nil, 600, 0.15, 1600),
        'flight makes the same stun arrive after release')
    state.enemyRelease = 0
    assert(not j.GetSideLaneSpellTradeTarget(bot, {enemy}, nil, 600, 0.15), 'never mistake a projectile in flight for an interrupt')
    state.enemyRelease, state.partnerHP = 0.45, 0.48
    assert(not j.GetSideLaneSpellTradeTarget(bot, {enemy}, nil, 600), 'a wounded lane partner needs cover, not optional pressure')
    state.partnerHP, state.incomingDamage, state.incomingDamageAt = 0.9, 35, 0.93
    assert(j.CanSpendLaneTradeTime(bot, nil, {enemy}, 0.20), 'a short spell fits before the next creep becomes lethal')
    assert(not j.CanSpendLaneTradeTime(bot, nil, {enemy}, 0.65), 'a longer cast would consume the next last-hit window')
    state.creepHP, state.incomingDamage = 30, 0
    assert(not j.CanSpendLaneTradeTime(bot, nil, {enemy}, 0.20), 'keep an available last hit for the core')
    state.attackWait = 0.60
    assert(j.CanSpendLaneTradeTime(bot, nil, {enemy}, 0.20), 'a short cast can fit inside attack recovery')
    assert(not j.CanSpendLaneTradeTime(bot, nil, {enemy}, 0.65), 'a long cast cannot postpone the attack after recovery')
    state.attackWait = 0
    bot.GetAttackRange = function() return 150 end
    local ranged = setmetatable({x=260, GetHealth=function() return 65 end,
        GetUnitName=function() return 'npc_dota_creep_badguys_ranged' end}, {__index=creep})
    local hit, approach, _, urgent = j.GetLaningLastHitTarget(bot, {ranged, creep}, nil, 50, {})
    assert(hit == creep and approach and urgent, 'walk for the real last hit before a healthier priority creep')
end
print('PASS: side-lane spells distinguish setup, lethal windups, released shots and competing farm windows')

do
    local state, mode, creep, enemy, bot = fixture(true, false)
    local j = mode.J
    local own = mode.GetTower()
    own.x = -600
    creep.x, creep.GetLocation = 220, function(self) return self.x end
    creep.GetAttackDamage, creep.GetAttackTarget = function() return 30 end, function() return bot end
    state.creepHP, state.enemy, state.allies = 300, true, {creep}
    enemy.x = 400
    enemy.GetAttackRange = function() return 150 end
    assert(mode.GetDesire() == 0.71, 'near our tower, stay for the safe free hit during the clash')
    expect(state, mode, 'attack', enemy)
    state.attackTarget = enemy
    enemy.x = 510
    expect(state, mode, 'hold', true)
    state.attackTarget = nil
    enemy.x = 400
    state.creepHP = 30
    expect(state, mode, 'attack', creep)
    state.creepHP, state.creepProjectiles = 300, 350
    assert(not j.GetTowerLaneHarassTarget(bot, {enemy}, nil, 450), 'in-flight creep damage can erase the trade budget')
    state.creepProjectiles, state.incomingDamage = 0, 950
    assert(not j.GetTowerLaneHarassTarget(bot, {enemy}, nil, 450, 0.3), 'refuse a spell when retaliation is lethal')
    state.incomingDamage, state.allies = 0, {}
    assert(not j.GetTowerLaneHarassTarget(bot, {enemy}, nil, 450), 'an isolated enemy wave is not a clash')
    state.allies, own.x = {creep}, -1500
    assert(not j.GetTowerLaneHarassTarget(bot, {enemy}, nil, 450), 'the extra trade is tied to a close living tower')
end
print('PASS: take a safe tower-side hit, preserve the farm shot, and cancel the attack outside the tether')

do
    local state, mode, creep, enemy, bot = fixture(false, false)
    local j = mode.J
    mode.GetTower().x = -720
    state.creepHP, state.allies, state.enemy, state.hp = 320, {creep, creep}, true, 0.73
    enemy.x, enemy.GetAttackRange = 415, function() return 150 end
    creep.GetAttackDamage, creep.GetAttackTarget = function() return 0 end, function() return bot end
    state.creepProjectiles = 170
    bot.CanBeSeen, enemy.CanBeSeen = yes, yes
    local us, them = nil, nil
    bot.GetItemInSlot = function(_, slot) return slot == 0 and us or nil end
    enemy.GetItemInSlot = function(_, slot) return slot == 0 and them or nil end
    local function supplies(name, charges)
        return {IsNull=no, IsFullyCastable=yes, GetName=function() return name end,
            GetCurrentCharges=function() return charges end, GetSpecialValueInt=function() return 15 end}
    end
    assert(j.GetTowerLaneHarassTarget(bot, {enemy}, nil, 450) == enemy, 'safe shot while low on supplies')
    state.creepProjectiles = 202
    assert(not j.GetTowerLaneHarassTarget(bot, {enemy}, nil, 450), 'reduce the exchange budget when low HP and empty')
    us = supplies('item_tango', 1)
    assert(j.GetTowerLaneHarassTarget(bot, {enemy}, nil, 450) == enemy, 'on-hand regen can support the same nonlethal trade')
    state.creepProjectiles, us, them = 0, nil, supplies('item_magic_wand', 12)
    assert(not j.GetTowerLaneHarassTarget(bot, {enemy}, nil, 450, 0.2), 'save optional mana against visibly stocked sustain')
    enemy.HasModifier = function(_, name) return name == 'modifier_flask_healing' end
    assert(j.GetTowerLaneHarassTarget(bot, {enemy}, nil, 450, 0.2) == enemy, 'a safe hit can interrupt active recovery')
    mode.GetTower().x = -1700
    assert(j.GetCoveredRangedLaneShot(bot, {enemy}, nil) == enemy, 'a free ranged hit at a real clash also works outside tower cover')
    enemy.x = 490
    assert(not j.GetCoveredRangedLaneShot(bot, {enemy}, nil), 'do not walk into range for the optional hit')
    enemy.x = 415
    creep.GetAttackDamage, state.creepProjectiles = function() return 80 end, 55
    assert(not j.GetCoveredRangedLaneShot(bot, {enemy}, nil), 'account for creeps that could attack after the new order')
end

do
    local state, mode, creep, _, bot = fixture(false, false)
    local ranged = setmetatable({x=320, GetHealth=function() return 30 end,
        GetTeam=function() return 2 end, GetUnitName=function() return 'npc_dota_creep_goodguys_ranged' end}, {__index=creep})
    state.creepHP, state.allies, state.deniable = 240, {ranged}, true
    assert(not mode.J.CanSpendLaneTradeTime(bot, nil, {}, 0.3), 'do not spend a free cast over a valuable deny')
    ranged.GetHealth = function() return 100 end
    assert(mode.J.CanSpendLaneTradeTime(bot, nil, {}, 0.3), 'still allow the cast when no deny is opening')
end

do
    local state, mode, creep, _, bot = fixture(false, false)
    local j = mode.J
    state.partner, state.finishingDamageAt = true, 0.85
    local partner = j.GetLanePartner(bot)
    local other = setmetatable({x=230}, {__index=creep})
    local previousShot = state.time - 2
    partner.GetLastAttackTime = function() return previousShot end
    assert(not j.CanSupportTakeLaneLastHit(bot, creep),
        'a free core owns its collectible last hit')
    partner.ohaLaningAttackTarget = other
    partner.ohaLaningAttackPreviousShot = partner:GetLastAttackTime()
    partner.ohaLaningAttackOrderedAt = state.time - 0.04
    partner.ohaLaningAttackUntil = state.time + 0.31
    partner.GetAttackTarget = function() return other end
    partner.Action_AttackUnit=function()end
    partner.ohaLaningAttackOrder=j.IssueOwnedAction(partner,'test-last-hit','Action_AttackUnit',other,true)
    assert(j.HasPendingLaningLastHit(partner), 'the core is winding up on another creep')
    assert(j.CanSupportTakeLaneLastHit(bot, creep),
        'the support can secure an expiring second last hit while the core is committed elsewhere')
    mode.GetDesire()
    expect(state, mode, 'attack', creep)
    state.finishingDamageAt = 2.5
    partner.ohaLaningAttackUntil = state.time + 0.31
    assert(j.HasPendingLaningLastHit(partner), 'the first shot remains committed')
    assert(not j.CanSupportTakeLaneLastHit(bot, creep),
        'leave the second last hit when the core recovers before it dies')
end
print('PASS: support covers a simultaneous last-hit window without stealing the core follow-up')

do
    local state, lane, creep, _, bot = fixture(false)
    local j = lane.J
    state.partner = true
    local core = j.GetLanePartner(bot)
    core.GetAttackTarget = function() return creep end
    core.IsCastingAbility = yes
    assert(j.CanSupportTakeLaneLastHit(bot, creep),
        'a stale attack target during a cast cannot reserve an unlaunched swing')
    lane.GetDesire()
    expect(state, lane, 'attack', creep)

    core.GetTeam = bot.GetTeam
    core.GetAttackProjectileSpeed = function() return 1000 end
    creep.GetIncomingTrackingProjectiles = function()
        return {{caster=core, is_attack=true, location=100}}
    end
    assert(not j.CanSupportTakeLaneLastHit(bot, creep),
        'a lethal released projectile still owns the creep when its caster starts a spell')
    creep.GetIncomingTrackingProjectiles, core.IsCastingAbility = empty, no
    assert(not j.CanSupportTakeLaneLastHit(bot, creep), 'the core owns the shot when free to attack again')
end

do
    local state, lane, creep, _, bot = fixture(false)
    local j = lane.J
    creep.x, creep.GetLocation, creep.CanBeSeen = 610, function(self) return self.x end, yes
    state.allies = {{x=530, GetUnitName=function() return 'npc_dota_creep_goodguys_melee' end}}
    creep.GetUnitName = function() return 'npc_dota_creep_badguys_flagbearer' end
    bot.GetNearbyLaneCreeps = function(_, radius, hostile)
        if not hostile then return state.allies end
        return creep.x - bot.x <= radius and {creep} or {}
    end
    local hit, move, _, urgent, step = j.GetLaningLastHitTarget(bot, {creep}, nil, 50, {})
    assert(hit == creep and move and urgent and step, 'the actual picker sees a short, safe flagbearer step')
    assert(not j.CanSpendLaneTradeTime(bot, nil, {}, 0.45),
        'a trade must protect the same ready flagbearer just beyond the ordinary support scan')

    creep.GetUnitName = function() return 'npc_dota_creep_badguys_melee' end
    assert(j.CanSpendLaneTradeTime(bot, nil, {}, 0.45),
        'the wider scan must not widen the ordinary melee-creep step')
    creep.GetUnitName = function() return 'npc_dota_creep_badguys_flagbearer' end
    lane.IsLocationVisible = no
    assert(j.CanSpendLaneTradeTime(bot, nil, {}, 0.45), 'an unsafe flagbearer step cannot block the trade')
end

do
    local state, mode, creep, _, bot = fixture(false, false)
    local j = mode.J
    state.partner, state.finishingDamageAt = true, 0.85
    local partner = j.GetLanePartner(bot)
    local other = setmetatable({x=230, CanBeSeen=yes}, {__index=creep})
    local active, release = other, 0.20
    partner.GetAttackTarget = function() return active end
    partner.GetLastAttackTime = function() return state.time - 2 end
    local delay = j.GetAttackProDelayTime
    j.GetAttackProDelayTime = function(unit, target, currentOnly)
        if unit == partner and currentOnly then
            local t = target == active and release or 0
            return t, t, 0
        end
        return delay(unit, target, currentOnly)
    end
    local valid = j.IsValid
    j.IsValid = function(unit)
        return valid(unit) and (not unit.CanBeSeen or unit:CanBeSeen())
    end
    assert(j.CanSupportTakeLaneLastHit(bot, creep),
        'a confirmed engine-only windup on another creep makes this expiring second hit free')
    mode.GetDesire()
    expect(state, mode, 'attack', creep)
    release = 0
    assert(not j.CanSupportTakeLaneLastHit(bot, creep),
        'a stale or already-released engine target must not free a core last hit')
    active, release = creep, 0.20
    assert(not j.CanSupportTakeLaneLastHit(bot, creep),
        'preserve the core windup already aimed at this creep')
    active, other.CanBeSeen = other, no
    assert(not j.CanSupportTakeLaneLastHit(bot, creep),
        'an unseen prior target cannot be used as a current commitment')
end
print('PASS: confirm the engine windup before covering a second core last-hit window')

do
    local st, env, creep, enemy, bot, own = fixture(false)
    local j = env.J
    st.time, st.creepHP = 561.87, 128
    creep.GetUnitName = function() return 'npc_dota_creep_badguys_ranged' end
    creep.CanBeSeen = function() return not st.hidden end
    env.GetTower = function() return own end
    j.GetOuterTowerThreat = function()
        return {heroAttacking=st.heroAttack, siegeAttacking=st.siegeAttack,
            underAttack=st.towerHit, towerHP=st.towerHP or 1}
    end
    j.GetEnemiesNearLoc = function() return st.visibleEnemy and {enemy} or {} end
    j.GetAttackProDelayTime = function(_, _, _) return st.eta or 0.54, 0.22, st.attackWait or 0.08 end
    st.incomingDamage, st.incomingDamageAt = 89, 0.52
    assert(j.GetWardTravelLastHit(bot) == creep, 'take the observed, forecast lethal ranged creep under the side tower')
    st.creepHP = 200
    assert(not j.GetWardTravelLastHit(bot), 'do not attack a healthy creep to postpone warding')
    st.creepHP = 128
    st.incomingDamage = 140
    assert(not j.GetWardTravelLastHit(bot), 'a creep dying before impact is not available farm')
    st.incomingDamage = 89
    st.hidden = true
    assert(not j.GetWardTravelLastHit(bot), 'do not forecast a creep whose state is hidden')
    st.hidden, st.visibleEnemy = false, true
    assert(not j.GetWardTravelLastHit(bot), 'nearby visible opponents preempt the optional shot')
    st.visibleEnemy, st.towerDive = false, true
    assert(not j.GetWardTravelLastHit(bot), 'respect recent nearby threat even without a live handle')
    st.towerDive, st.siegeAttack = false, true
    assert(not j.GetWardTravelLastHit(bot), 'do not supersede a siege response')
    st.siegeAttack, st.eta = false, 0.80
    assert(not j.GetWardTravelLastHit(bot), 'only take a shot with a short impact time')
    st.eta, st.attackWait = 0.54, 0.20
    assert(not j.GetWardTravelLastHit(bot), 'do not wait for the next attack cycle')
    st.attackWait = 0.08
    local ownership = j.CanSupportTakeLaneLastHit
    j.CanSupportTakeLaneLastHit = no
    assert(not j.GetWardTravelLastHit(bot), 'a reserved core last hit still wins')
    j.CanSupportTakeLaneLastHit = ownership
    creep.x = 451
    assert(not j.GetWardTravelLastHit(bot), 'ward travel cannot detour for farm')
    creep.x, st.time = 200, 600
    assert(not j.GetWardTravelLastHit(bot), 'leave the post-laning program unchanged')
end

do
    local s, env, target, enemy, bot = fixture(false, false)
    local j = env.J
    s.partner = true
    s.partnerHP = 0.85
    bot.x = 100
    target.x = 700
    target.GetLocation = function(self) return self.x end
    target.GetUnitName = function() return 'npc_dota_creep_badguys_ranged' end
    target.CanBeSeen = yes
    s.creepHP = 250
    s.allies = {{x=450},{x=500}}
    assert(j.GetScreenedSideWaveSetup(bot, env.LANE_BOT, {target}, nil, {}) == 295,
        'prepare a reachable side-lane firing position before the target reaches last-hit health')
    s.creepHP = 80
    assert(not j.GetScreenedSideWaveSetup(bot, env.LANE_BOT, {target}, nil, {}),
        'existing last-hit logic owns an already-expiring target')
    s.creepHP = 250
    s.partnerHit = true
    assert(not j.GetScreenedSideWaveSetup(bot, env.LANE_BOT, {target}, nil, {}),
        'do not step forward when the partner is taking damage')
    s.partnerHit = false
    s.allies[2].x = 1000
    assert(not j.GetScreenedSideWaveSetup(bot, env.LANE_BOT, {target}, nil, {}),
        'one screened creep is insufficient')
    s.allies[2].x = 500
    s.incomingDamage = 130
    assert(not j.GetScreenedSideWaveSetup(bot, env.LANE_BOT, {target}, nil, {}),
        'a prospective stance cannot trade substantial health for positioning')
    s.incomingDamage = 0
    env.IsLocationVisible = function(point) return point ~= 197.5 end
    assert(not j.GetScreenedSideWaveSetup(bot, env.LANE_BOT, {target}, nil, {}),
        'cannot prepare through an unseen crossing')
    env.IsLocationVisible = yes
    assert(not j.GetScreenedSideWaveSetup(bot, env.LANE_BOT, {target}, nil, {enemy, enemy}),
        'keep both-enemy danger veto')
    assert(not j.GetScreenedSideWaveSetup(bot, env.LANE_MID, {target}, nil, {}),
        'do not change mid strategy')
    s.creeps = {target}
    j.CanSpendLaneTradeTime = no
    assert(env.GetDesire() == 0.64, 'the production lane mode elects the prepared stance')
    expect(s, env, 'move', 295)
    bot.x, s.creepHP = 295, 40
    env.GetDesire()
    expect(s, env, 'attack', target)
end

do
    local s, env, creep, enemy, bot = fixture(true, false)
    local j = env.J
    s.partner, s.partnerHP = true, 0.9
    bot.GetAttackRange = function() return 150 end
    creep.x, bot.x, s.creepHP = 450, 0, 300
    creep.GetLocation = function(self) return self.x end
    creep.GetUnitName = function() return 'npc_dota_creep_badguys_ranged' end
    creep.CanBeSeen = yes
    s.allies = {{x=310},{x=360}}
    enemy.x = 1400
    local other = setmetatable({x=1550}, {__index=enemy})
    s.secondEnemy = other
    local observed = {enemy, other}
    j.GetEnemiesNearLoc = function() return observed end
    local function setup() return j.GetScreenedSideWaveSetup(bot, env.LANE_BOT, {creep}, nil, observed) end
    assert(setup() == 318, 'safe short approach before low health even when two distant enemies are visible')
    other.x = 720
    assert(not setup(), 'one nearby opponent is enough to veto a two-enemy setup')
    other.x = 1550
    j.GetVisibleThreatAt = function(_, _, at) return 0, at == 159 end
    assert(not setup(), 'projected control on the crossing still vetoes the approach')
    j.GetVisibleThreatAt = function() return 0, false end
    other.x = 1000
    j.GetEnemiesNearLoc = function(at) return at == bot.x and {enemy} or {other} end
    assert(not j.GetScreenedSideWaveSetup(bot, env.LANE_BOT, {creep}, nil, {enemy}),
        'opponents from distinct visibility queries are counted together')
    other.x = 1550
    j.GetEnemiesNearLoc = function() return observed end
    creep.x, s.creepHP = 962, 32
    assert(not setup(), 'R106-like late long reach cannot trigger an early setup')
    creep.x, s.creepHP = 450, 300
    s.partner = false
    assert(not setup(), 'unsupported core does not advance when opponents are visible')

    s.partner, creep.x = true, 660
    s.allies = {{x=580},{x=610}}
    j.GetEnemiesNearLoc = empty
    local forecast = 500
    local occupied
    creep.GetExtrapolatedLocation=function(_,time) assert(time==0.65); return forecast end
    creep.GetAttackTarget=function() return occupied end
    local function intercept() return j.GetScreenedSideWaveSetup(bot, env.LANE_BOT, {creep}, nil, {}) end
    assert(intercept()==368, 'approaching wave opens a short screened setup before it enters the static scan window')
    forecast=660
    assert(not intercept(), 'no movement does not extend the window')
    forecast=850
    assert(not intercept(), 'never stretch access for a wave moving away')
    forecast, occupied=500,enemy
    assert(not intercept(), 'do not extrapolate a creep currently engaged in combat')
    occupied=nil
    j.GetLastSeenEnemiesNearLoc=function() return {enemy} end
    assert(not intercept(), 'an approach must still respect recent enemy information')
end

do
    local s, env, creep, _, bot = fixture(true, false)
    local j = env.J
    bot.GetAttackRange=function() return 150 end
    bot.CanBeSeen,bot.GetBoundingRadius=yes,function() return 24 end
    creep.x,s.creepHP=181.3,30
    creep.GetLocation=function(self) return self.x end
    creep.CanBeSeen,creep.GetBoundingRadius=yes,function() return 16 end
    local target,approach=j.GetLaningLastHitTarget(bot,{creep},nil,50,{})
    assert(target==creep and not approach,
        'the production last-hit picker agrees with native contact instead of inventing a 51-unit walk')
    creep.GetTeam=function() return 2 end
    target,approach=j.GetLaningLastHitTarget(bot,{creep},nil,50,{})
    assert(target==creep and not approach,'friendly denies use the same calibrated contact without moving first')
    creep.GetTeam=function() return 3 end
    creep.x,s.creepHP=395,70
    s.allies={{x=310}}
    assert(j.GetLaningResourceStep(bot,creep,nil,{})==225,
        'a genuinely distant target keeps the qualified approach but its endpoint uses the same public contact reach')
end

do
    local s, env, creep, _, bot = fixture(true, false)
    local j = env.J
    bot.GetAttackRange=function() return 150 end
    creep.x, s.creepHP = 395, 70
    creep.GetLocation=function(self) return self.x end
    creep.CanBeSeen=yes
    s.allies={{x=310}}
    local target, approach, _, _, point=j.GetLaningLastHitTarget(bot,{creep},nil,50,{})
    assert(target==creep and approach and point==nil,
        'the real core picker defers the near-lethal approach position to the core route')
    local resource=dofile('bots/FunLib/native_side_resource.lua')
    local proposal=resource.Plan(j,{BOT_ACTION_TYPE_IDLE=1},bot,env.LANE_BOT,{},nil)
    assert(proposal and proposal.point==265 and proposal.target==creep,
        'native handoff qualifies a real deferred core route through the shared production safety checks')
    bot.ohaNativeSideLaneHandoff=true
    bot.GetActiveMode=function() return env.BOT_MODE_ROAM end
    bot.NumQueuedActions=function() return 0 end
    j.Customize={}
    j.GetNearbyHeroes=empty
    j.GetDefenseTeleportDuty=no
    j.GetSideLaneYieldPoint=no
    j.GetSideLaneReturnPoint=no
    j.IsLaningUnderPressure=no
    local handoff=env.dofile('bots/FunLib/native_side_lane_handoff')
    assert(handoff.Desire(bot)>0 and #s.orders==0)
    handoff.Think(bot)
    assert(#s.orders==1 and s.orders[1][1]=='move' and s.orders[1][2]==265,
        'the real picker and qualifier reach the selected production executor through the real order adapter')
    bot.x=200
    proposal=resource.Plan(j,{BOT_ACTION_TYPE_IDLE=1},bot,env.LANE_BOT,{},nil,proposal)
    assert(proposal and proposal.point==265 and not proposal.finish,
        'an owned resource endpoint continues through the last 65 units without a new acquisition window')
    j.GetLastSeenEnemiesNearLoc=function() return {6} end
    proposal=resource.Plan(j,{BOT_ACTION_TYPE_IDLE=1},bot,env.LANE_BOT,{},nil,proposal)
    assert(proposal and proposal.finish,
        'fresh production route danger ends the resource move instead of extending its endpoint')
end

do
    local s, env, creep, _, bot = fixture(true, false)
    local j=env.J
    s.partner,s.partnerHP,s.creepHP=true,0.9,300
    bot.GetAttackRange=function() return 150 end
    creep.x=450
    creep.GetLocation=function(self) return self.x end
    creep.GetUnitName=function() return 'npc_dota_creep_badguys_ranged' end
    creep.CanBeSeen=yes
    s.allies={{x=310},{x=360}}
    local point=j.GetScreenedSideWaveSetup(bot,env.LANE_BOT,{creep},nil,{})
    assert(point==318)
    local held={target=creep,point=point}
    bot.x,s.creepHP=250,80
    assert(j.GetScreenedSideWaveSetup(bot,env.LANE_BOT,{creep},nil,{},nil,held)==318,
        'shrinking distance and health cannot revoke the original safe screened endpoint')
    j.GetVisibleThreatAt=function() return 0,true end
    assert(not j.GetScreenedSideWaveSetup(bot,env.LANE_BOT,{creep},nil,{},nil,held),
        'continuation still rechecks fresh projected control')
end
