local X = {}

local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local SideTowerSafety = require(GetScriptDirectory() .. '/FunLib/side_lane_tower_safety')
local Customize = require(GetScriptDirectory()..'/Customize/general')

local bot = GetBot()

local botHP, botMP, botName, botHealth, botHealthRegen, botManaRegen, botLocation, botTarget
local botLevel, botActiveMode
local nAllyHeroes, nEnemyHeroes

local fRetreatFromTormentorTime = 0
local fRetreatFromRoshanTime   = 0

local fCurrentRunTime = 0
local fShouldRunTime  = 0

-- Trace a new forced retreat bid, not a move order. Compare with the
-- next observed mode/action and replay before attributing a lost tower.
local function TraceTowerRetreatBid(reason, seconds, allies, enemies, recent)
    local settings = J.Customize
    if type(settings) ~= 'table' or not settings.TraceEngineDispatch then return end
    local now = DotaTime()
    if now >= 240 and now < 600 and settings.TraceSideLaneExit then
        local lane = bot:GetAssignedLane()
        if lane == LANE_TOP or lane == LANE_BOT then
            local foeTower, gap = nil, 1301
            for _, tower in ipairs(bot:GetNearbyTowers(1300, true)) do
                if J.IsValidBuilding(tower) and tower:CanBeSeen() then
                    local distance = GetUnitToUnitDistance(bot, tower)
                    if distance < gap then foeTower, gap = tower, distance end
                end
            end
            local focus = foeTower and foeTower:GetAttackTarget()
            local target = J.IsValidHero(botTarget) and botTarget:CanBeSeen() and botTarget or nil
            require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(settings, bot, 'side-forced-retreat-start', 0.35,
                reason or 'other-forced-rule', seconds, bot:GetHealth(), bot:GetMaxHealth(),
                bot:WasRecentlyDamagedByAnyHero(2), #bot:GetNearbyHeroes(1000, false, BOT_MODE_NONE),
                foeTower and foeTower:GetUnitName() or '-', math.floor(gap), foeTower and foeTower:GetAttackRange() or '-',
                focus == bot and 'self' or focus and 'other' or '-', target and target:GetPlayerID() or '-')
        end
    end
    if now < 960 or now > 1501 then return end
    local nearest, distance = nil, 1601
    for _, tower in ipairs(bot:GetNearbyTowers(1200, false)) do
        if J.IsValidBuilding(tower) then
            local d = GetUnitToUnitDistance(bot, tower)
            if d < distance then nearest, distance = tower, d end
        end
    end
    require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(settings, bot, 'tower-retreat-bid', 0.75,
        reason or 'other-forced-rule', seconds, nearest and nearest:GetUnitName() or '-',
        nearest and nearest:GetHealth() or '-', nearest and math.floor(distance) or '-',
        bot:GetHealth(), bot:GetMaxHealth(), math.floor(bot:GetMana()), bot:GetMaxMana(),
        allies or '-', enemies or '-', recent or '-')
end

local hTeamAncient, hEnemyAncient

-- === NEW: lightweight world context built once per GetDesireHelper() ===
local C = {
    allyHeroes = {},
    enemyHeroes = {},
    enemyNearbyExtra = 0, -- warlock golem / tombstone / phoenix sun / tower danger within 1200
    allyNearbyExtra  = 0, -- allied phoenix sun within 1200
    focusedUnitDps = 0,
    enemyTowers1200 = nil,
    allyTowers1200  = nil,
    enemyLaneCreeps1200 = nil,
    aegisNearby1200 = false, -- reused by roshan logic branches
}

local function scanDroppedForAegis(radius)
    for _, dropped in pairs(GetDroppedItemList()) do
        if dropped.item ~= nil and not dropped.item:IsNull() and dropped.item:GetName() == 'item_aegis'
           and dropped.location ~= nil and IsLocationVisible(dropped.location)
           and GetUnitToLocationDistance(bot, dropped.location) < radius
        then
            return true
        end
    end
    return false
end

local function buildContext()
	-- local cacheKey = 'buildContext'..tostring(bot:GetPlayerID())
	-- local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.35 * (1 + Customize.ThinkLess))
	-- if cachedVar ~= nil then return cachedVar end

    -- reset
    C.allyHeroes, C.enemyHeroes = {}, {}
    C.enemyNearbyExtra, C.allyNearbyExtra = 0, 0
    C.focusedUnitDps = 0

    -- cache these (used multiple times downstream)
    C.allyTowers1200       = bot:GetNearbyTowers(1200, false)
    C.enemyTowers1200      = bot:GetNearbyTowers(1200, true)
    C.enemyLaneCreeps1200  = bot:GetNearbyLaneCreeps(1200, true)

    local function addFocusedDamage(unit)
        if unit:GetAttackTarget() == bot and not unit:IsDisarmed()
            and J.IsInRange(bot, unit, unit:GetAttackRange() + 80) then
            C.focusedUnitDps = C.focusedUnitDps + bot:GetActualIncomingDamage(unit:GetAttackDamage(), DAMAGE_TYPE_PHYSICAL)
                / math.max(0.25, unit:GetSecondsPerAttack())
        end
    end
    for _, tower in ipairs(C.enemyTowers1200) do
        if J.IsValidBuilding(tower) and tower:CanBeSeen() then addFocusedDamage(tower) end
    end

    -- single pass over ALL units; do 2 distance checks so we can fill both 1600-hero lists and 1200-specials
    local unitList = GetUnitList(UNIT_LIST_ALL)
    for _, u in pairs(unitList) do
        if J.IsValid(u)
           and u:GetTeam() ~= TEAM_NEUTRAL
           and u:GetTeam() ~= TEAM_NONE
           and not string.find(botName, 'lone_druid_bear')
           and not u:HasModifier('modifier_necrolyte_reapers_scythe')
           and not u:HasModifier('modifier_dazzle_nothl_projection_physical_body_debuff')
           and not u:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
           and not u:HasModifier('modifier_item_helm_of_the_undying_active')
           and not u:HasModifier('modifier_teleporting')
        then
            -- fill hero lists within 1600 (original semantics)
            if J.IsValidHero(u)
               and GetUnitToUnitDistance(bot, u) <= 1600
               and ((J.IsSuspiciousIllusion(u) and u:HasModifier('modifier_arc_warden_tempest_double')) or not J.IsSuspiciousIllusion(u))
               and not J.IsMeepoClone(u)
            then
                if GetTeam() == u:GetTeam() then
                    table.insert(C.allyHeroes, u)
                else
                    table.insert(C.enemyHeroes, u)
                end
            end

            -- special nearby adjustments within 1200
            if J.IsInRange(bot, u, 1200) then
                local name = u:GetUnitName()
                if bot:GetTeam() ~= u:GetTeam() then
                    if string.find(name, 'warlock_golem')
                        or string.find(name, 'tombstone')
                        or string.find(name, 'npc_dota_phoenix_sun')
                    then
                        C.enemyNearbyExtra = C.enemyNearbyExtra + 1
                    end
                    -- J.IsValid already requires a live, visible non-building.
                    -- Hero damage is evaluated separately; include every other
                    -- focused attacker here, using the same range/DPS window.
                    if not u:IsHero() then
                        addFocusedDamage(u)
                    end
                else
                    if string.find(name, 'npc_dota_phoenix_sun') then
                        C.allyNearbyExtra = C.allyNearbyExtra + 1
                    end
                end
            end
        end
    end

    -- cache aegis proximity (used twice originally)
    C.aegisNearby1200 = scanDroppedForAegis(1200)

	-- J.Utils.SetCachedVars(cacheKey, C)
	return C
end

local function FocusedThreatBid(nonhero, hero, budget, bid)
    local settings=J.Customize
    if settings and settings.TraceEngineDispatch and settings.TraceSideLaneExit then
        local now=DotaTime()
        if now>=0 and now<600 then
            require(GetScriptDirectory()..'/FunLib/engine_probe').Emit(settings,bot,
                'retreat-focused-threat-bid',0.7,'nonhero='..tostring(nonhero),
                'hero='..tostring(hero or 'not-evaluated'),'healthBudget='..tostring(budget),
                'bid='..tostring(bid))
        end
    end
    return bid
end

-- === existing functions, now reusing context ===

function GetDesire()
    if type(J.Customize)=='table' and J.Customize.UnifiedSideLaneController then
        local rune=require(GetScriptDirectory()..'/FunLib/team_rune_task')
        if rune.EscapeReason(J,bot) then return .98 end
        local bid=require(GetScriptDirectory()..'/FunLib/side_lane_controller').Bid(J,bot,BOT_MODE_RETREAT)
        if bid~=nil then return bid end
        -- Mid is outside the side-lane controller. Its generic low-body
        -- Retreat must not defeat the same freshly safe Rune assignment.
        if rune.Resolve(J,bot) then return BOT_MODE_DESIRE_NONE end
    end
    local settings = J.Customize
    -- Match preflight checks the effective mode-local value, not the file on disk.
    if type(settings) == 'table' and settings.TraceEngineDispatch and settings.TraceSideLaneExit
        and not bot.ohaSideTowerRadiusConfigSeen and DotaTime() >= -35 and bot:IsAlive() and not bot:IsIllusion()
    then
        bot.ohaSideTowerRadiusConfigSeen = true
        require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(settings, bot, 'side-tower-radius-config', 0,
            'effective=' .. tostring(SideTowerSafety.Enabled(J)))
    end
    if type(settings) == 'table' and settings.TraceEngineDispatch and not bot.ohaRetreatCallbackSeen
        and DotaTime() >= 960 and DotaTime() <= 1501 and bot:IsAlive() then
        bot.ohaRetreatCallbackSeen = true
        require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(settings, bot, 'retreat-callback', 0)
    end
    if type(settings) == 'table' and settings.TraceEngineDispatch and settings.TraceSideLaneExit
        and not bot.ohaSideRecoveryConfigSeen and DotaTime() >= -35 and bot:IsAlive() and not bot:IsIllusion()
    then
        bot.ohaSideRecoveryConfigSeen = true
        require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(settings, bot, 'side-critical-recovery-config', 0,
            'effective=' .. tostring(settings.TestSideRecoveryTransit == true))
    end
    -- local cacheKey = 'GetRetreatDesire'..tostring(bot:GetPlayerID())
    -- local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.35 * (1 + Customize.ThinkLess))
    -- if DotaTime() > 30 and cachedVar ~= nil then return cachedVar end
    local res = GetDesireHelper()
    -- J.Utils.SetCachedVars(cacheKey, res)
    -- Refresh the existing recovery owner first. Both lane recovery deferral
    -- and selected short exits can qualify between 46% and 50% health.
    if type(settings) == 'table' and settings.TestSideRecoveryTransit then
        J.ObserveSideRecoveryTransit(bot)
        local prior = res
        res = J.KeepSideRecoveryDesire(bot, res)
        if prior ~= res and settings.TraceEngineDispatch then
            require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(settings, bot, 'side-critical-recovery-desire', 0.9,
                prior, res, bot:GetHealth(), bot:GetMaxHealth(), math.floor(bot:DistanceFromFountain()))
        end
    end
    if type(settings) == 'table' and settings.TestSelectedSideYield then
        local prior = res
        local keep, reason = J.KeepSelectedSideYield(bot, prior)
        if keep then res = BOT_MODE_DESIRE_NONE end
        if settings.TraceEngineDispatch and bot.ohaSideLaneYield then
            local ticket = bot.ohaSideLaneYield
            require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(settings, bot, 'side-yield-handoff', 0.7,
                keep and 'keep' or 'release', reason, prior, ticket.issuedAt or '-', ticket.expires)
        end
    end
    -- The shared known-unsafe decision delegates to this existing survival
    -- executor only when original Lane has no checked peel/yield/fallback.
    -- Fresh observation each time: no persistent desire floor or ticket renewal.
    if res < BOT_MODE_DESIRE_ABSOLUTE and J.ShouldHandSupportToNativeRetreat then
        local handoff,reason,decision=J.ShouldHandSupportToNativeRetreat(bot,nil,bot:GetNearbyTowers(1200,true)[1])
        if handoff then
            local prior=res
            res=BOT_MODE_DESIRE_ABSOLUTE
            if J.TraceSideSupportBid then J.TraceSideSupportBid(bot,'retreat',res,prior,decision) end
        end
    end
    if type(settings) == 'table' and settings.TraceSideRecoveryHandoff then
        require(GetScriptDirectory() .. '/FunLib/engine_probe').RecoveryBid(settings, bot, 'retreat', res)
    end
    if type(settings) == 'table' and settings.TraceSideLaneExit then
        require(GetScriptDirectory() .. '/FunLib/engine_probe').LaneExit(settings, J, bot, 'retreat-bid', nil, nil, res)
    end
    return res
end

function GetDesireHelper()
    botActiveMode = bot:GetActiveMode()

    if J.ShouldRetreatFromEnemyReinforcements(bot) then
        return BOT_MODE_DESIRE_ABSOLUTE * 1.15
    end

    if not bot:IsAlive()
    or bot:HasModifier('modifier_dazzle_nothl_projection_soul_clone')
    or bot:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
    or bot:HasModifier('modifier_item_helm_of_the_undying_active')
    or (botActiveMode == BOT_MODE_EVASIVE_MANEUVERS)
    or (bot:GetUnitName() == 'npc_dota_hero_lone_druid' and bot:HasModifier('modifier_fountain_aura_buff') and DotaTime() < 0)
    or bot:HasModifier('modifier_item_satanic_unholy')
    or J.GetModifierTime(bot, "modifier_abaddon_borrowed_time") > 2
    or J.GetModifierTime(bot, "modifier_muerta_pierce_the_veil_buff") > 2
    or J.GetModifierTime(bot, 'modifier_dazzle_shallow_grave') > 3
    or J.GetModifierTime(bot, 'modifier_oracle_false_promise_timer') > 3
    then
        return BOT_MODE_DESIRE_NONE
    end

    -- cache bot state
    botHP          = J.GetHP(bot)
    botMP          = J.GetMP(bot)
    botName        = bot:GetUnitName()
    botHealth      = bot:GetHealth()
    botHealthRegen = bot:GetHealthRegen()
    botManaRegen   = bot:GetManaRegen()
    botLocation    = bot:GetLocation()
    botTarget      = J.GetProperTarget(bot)
    botLevel       = bot:GetLevel()
    hTeamAncient   = GetAncient(GetTeam())
    hEnemyAncient  = GetAncient(GetOpposingTeam())

    -- build world once
    buildContext()
    nAllyHeroes  = C.allyHeroes
    nEnemyHeroes = C.enemyHeroes

    local nAllyTowers      = C.allyTowers1200
    local nEnemyTowers     = C.enemyTowers1200
    local nEnemyLaneCreeps = C.enemyLaneCreeps1200

    if botHP < 0.30 then
        bot.ohaRecoveringFromCriticalHP = true
    elseif botHP >= 0.50 then
        bot.ohaRecoveringFromCriticalHP = nil
    end
    local structureDamage = C.focusedUnitDps * 3
    if botTarget and not bot:IsChanneling() and J.IsLethalChaseStep(bot, botTarget) then
        bot.ohaReinforcementRetreatAt = DotaTime()
        return BOT_MODE_DESIRE_ABSOLUTE * 1.15
    end
    if #nEnemyHeroes > 0 and not bot:IsChanneling() and not bot:HasModifier('modifier_teleporting')
        and (botHP <= 0.60 or structureDamage > 0
            or #nEnemyHeroes >= 2 and #nAllyHeroes <= 1) then
        local damage = J.GetVisibleThreatAt(bot, nEnemyHeroes, botLocation, 3)
        if damage + structureDamage >= botHealth + botHealthRegen * 3 then
            return FocusedThreatBid(structureDamage,damage,botHealth+botHealthRegen*3,
                BOT_MODE_DESIRE_ABSOLUTE * 1.15)
        end
    end
    if structureDamage - botHealthRegen * 3 >= botHealth * 0.55 then
        return FocusedThreatBid(structureDamage,nil,botHealth+botHealthRegen*3,BOT_MODE_DESIRE_ABSOLUTE)
    end

    if botHP < 0.50 and bot:GetAttackRange() < 310 and J.IsCore(bot) and J.IsInLaningPhase()
        and not bot:IsChanneling() and not bot:IsUsingAbility() and not bot:IsCastingAbility()
        and not bot:HasModifier('modifier_teleporting') and not J.IsInTeamFight(bot, 1200) then
        local lane = bot:GetAssignedLane()
        if lane == LANE_TOP or lane == LANE_BOT then
            local front = GetLaneFrontLocation(bot:GetTeam(), lane, 0)
            if GetUnitToLocationDistance(bot, front) <= 4000 then
                local threats = #J.GetLastSeenEnemiesNearLoc(front, 1200)
                -- Check the place the core would enter, even if the opponents
                -- are outside its local scan. Nearby allies do not absorb a lethal spell.
                local visible = J.GetEnemiesNearLoc(front, 1400)
                if threats > 0 or #visible > 0 then
                    local exposed = math.max(threats, #visible) > J.GetAvailableFightAllies(bot, front, 850)
                    if exposed and botHP < 0.30 then return BOT_MODE_DESIRE_ABSOLUTE end
                    local damage, _, contacts = J.GetVisibleThreatAt(bot, visible, front, 4)
                    if damage >= botHealth + 4 * botHealthRegen or (exposed and bot.ohaRecoveringFromCriticalHP and contacts >= 2
                        and damage >= botHealth * 0.65) then return BOT_MODE_DESIRE_ABSOLUTE end
                end
            end
        end
    end

    local support = J.GetSideSupportAdvanceDecision and J.GetSideSupportAdvanceDecision(bot,nil,nEnemyHeroes,nEnemyTowers[1],'retreat-current')
    local supportExit = support and (support.kind=='exit' or support.kind=='handoff')
    local supportConstrained=support and support.strictSafe==false
    local shortYield = not supportExit and not supportConstrained and botHP >= 0.46 and botHP <= 0.62 and J.GetSideLaneYieldPoint
        and J.IsLaningUnderPressure(bot, nEnemyHeroes, nEnemyTowers[1])
        and J.GetSideLaneYieldPoint(bot, nEnemyHeroes, nEnemyTowers[1])
    if shortYield then return BOT_MODE_DESIRE_MODERATE end
    if not supportExit and not supportConstrained and J.GetSideLaneReturnPoint and botHP >= 0.58 then
        local point=J.GetSideLaneReturnPoint(bot,bot:GetAssignedLane())
        if point and (not J.CanSideSupportAdvance or J.CanSideSupportAdvance(bot,point,nEnemyHeroes,nEnemyTowers[1],'retreat-return'))
            and not J.IsLaningUnderPressure(bot,nEnemyHeroes,nEnemyTowers[1]) then return BOT_MODE_DESIRE_NONE end
    end

    if botHP <= 0.62 and J.IsInLaningPhase(bot) and not bot:IsChanneling()
        and J.IsLaningUnderPressure(bot, nEnemyHeroes, nEnemyTowers[1])
        and J.GetLaningHoldTower(bot) == nil
    then
        return BOT_MODE_DESIRE_ABSOLUTE
    end

    if J.ShouldPreserveCoreFightTrade(bot, nEnemyHeroes) then return BOT_MODE_DESIRE_NONE end

    local bWeAreStronger = J.WeAreStronger(bot, 1600)
    local bTeamFight     = J.IsInTeamFight(bot, 1200)

    -- Reincarnation is insurance, not a reason to ignore the emergency exit.

    if DotaTime() < 0 and botHP < 1 then
        for _, enemy in pairs(nEnemyHeroes) do
            if J.IsValidHero(enemy) and not enemy:IsBot() then
                return RemapValClamped(botHP, 1, 0.1, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_ABSOLUTE)
            end
        end
    end

    if botHP < 0.3 and #nEnemyHeroes >= 2 and bot:WasRecentlyDamagedByAnyHero(1) then
        return RemapValClamped(botHP, 0.5, 0, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_ABSOLUTE)
    end
    if not J.IsCore(bot) and X.LowChanceToRun() then
        return BOT_MODE_DESIRE_MODERATE
    end

    -- Not part of actual retreat
    if (botName == 'npc_dota_hero_lone_druid' and DotaTime() > 25 and DotaTime() < fRetreatFromRoshanTime + 6.5) then
        return 3.33
    end

    local vRoshanLocation = J.GetCurrentRoshanLocation()

    if botName == 'npc_dota_hero_lone_druid'
        and botActiveMode == BOT_MODE_ITEM
        and GetUnitToLocationDistance(bot, vRoshanLocation)
        and IsLocationVisible(vRoshanLocation)
    then
        if C.aegisNearby1200 then
            fRetreatFromRoshanTime = DotaTime()
            return 3.33
        end
    end

    -- when roshan dies, every desire sometimes drops to 0 somehow and it lingers in Roshan mode (which is also 0)
    if botActiveMode == BOT_MODE_ROSHAN
        and not J.IsRoshanAlive()
        and GetUnitToLocationDistance(bot, vRoshanLocation)
        and IsLocationVisible(vRoshanLocation)
    then
        if not C.aegisNearby1200 then
            return BOT_MODE_DESIRE_MODERATE
        end
    end

    if bot:HasModifier('modifier_fountain_fury_swipes_damage_increase')
        or (not bTeamFight and J.IsTargetedByEnemyWithModifier(nEnemyHeroes, 'modifier_skeleton_king_reincarnation_scepter_active'))
        or (not bTeamFight and J.IsTargetedByEnemyWithModifier(nEnemyHeroes, 'modifier_item_helm_of_the_undying_active'))
    then
        return RemapValClamped(botHP, 0.9, 0.5, BOT_MODE_DESIRE_VERYLOW, BOT_MODE_DESIRE_ABSOLUTE)
    end

    if (bot:HasModifier('modifier_doom_bringer_doom_aura_enemy') and (#nEnemyHeroes > 0 or #nEnemyHeroes > #nAllyHeroes + 1))
        or (bot:HasModifier('modifier_razor_static_link_debuff') and J.IsUnitNearby(bot ,nEnemyHeroes, 700, 'npc_dota_hero_razor', true) and #nEnemyHeroes >= #nAllyHeroes)
        or (bot:HasModifier('modifier_ursa_fury_swipes_damage_increase') and not bTeamFight and J.IsUnitNearby(bot, nEnemyHeroes, 700, 'npc_dota_hero_ursa', true))
        or (bot:HasModifier('modifier_ice_blast') and not bTeamFight and #nEnemyHeroes > #nAllyHeroes)
    then
        return RemapValClamped(botHP, 0.9, 0.6, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_ABSOLUTE)
    end

    if botName == 'npc_dota_hero_huskar' and not bot:HasModifier('modifier_item_spirit_vessel_damage') then
        local hAbility = bot:GetAbilityByName('huskar_berserkers_blood')
        if hAbility and hAbility:IsTrained() and hAbility:GetLevel() >= 3 then
            if botHP > 0.2 and botHealthRegen > 30 then botHP = 1 end
            if botHP < 0.3 and (#nEnemyHeroes == 0 and J.HasItem(bot, 'item_armlet')) then botHP = 1 end
        end
    end

    if botMP < 0.4 and bot:DistanceFromFountain() <= 4000 and not bTeamFight and J.GetLaningHoldTower(bot) == nil then
        return RemapValClamped(botHP, 0.9, 0.2, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_VERYHIGH)
    end

    if bot:HasModifier('modifier_fountain_aura_buff') then
        if botHP <= 0.9 or (botMP <= 0.8 and botName ~= 'npc_dota_hero_huskar') then
            return RemapValClamped(botHP, 0.9, 0.5, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_ABSOLUTE)
        end

        if (#nEnemyHeroes > #nAllyHeroes) and not bWeAreStronger and not J.CanBeAttacked(hTeamAncient)
        then
            return RemapValClamped(botHP, 0.9, 0.5, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_HIGH)
        end
    end

    if J.IsInLaningPhase() or botHP < 0.35 then
        local creepDamage = 0
        local nEnemyCreeps = bot:GetNearbyCreeps(1200, true)
        for _, creep in pairs(nEnemyCreeps) do
            if J.IsValid(creep)
                and not J.IsRoshan(creep)
                and not J.IsTormentor(creep)
                and creep:GetAttackTarget() == bot
            then
                creepDamage = creepDamage + bot:GetActualIncomingDamage(creep:GetAttackDamage() * creep:GetAttackSpeed() * 3.0, DAMAGE_TYPE_PHYSICAL)
            end
        end

        if creepDamage / (botHealth + botHealthRegen * 3.0) > 0.15 then
            return RemapValClamped(botHP, 0.9, 0.5, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_VERYHIGH)
        end
    end

    -- should directly run
    if bot:IsAlive() then
        if fCurrentRunTime ~= 0 and DotaTime() < fCurrentRunTime + fShouldRunTime then
            return BOT_MODE_DESIRE_ABSOLUTE * 1.1
        else
            fCurrentRunTime = 0
        end

        local seconds, reason, allies, enemies, recent = X.ShouldRun()
        fShouldRunTime = seconds
        if fShouldRunTime ~= 0 then
            if fCurrentRunTime == 0 then
                fCurrentRunTime = DotaTime()
                TraceTowerRetreatBid(reason, seconds, allies, enemies, recent)
            end
            return BOT_MODE_DESIRE_ABSOLUTE * 1.1
        end
    end

    -- A safe mid rejoin vetoes only routine shopping/imbalance. Lethal,
    -- forced retreat, fountain recovery and targeted damage still win above.
    if J.GetRecoveredMidReturnPoint and not (J.UsesOwnedNativeMidReconnect and J.UsesOwnedNativeMidReconnect(bot))
        and J.GetRecoveredMidReturnPoint(bot, bot:GetAssignedLane()) then
        return BOT_MODE_DESIRE_NONE
    end

    -- try complete items
    local nCompletItemDesire = X.ConsiderCompleteItem()
    if nCompletItemDesire > 0 and J.GetLaningHoldTower(bot) == nil and not J.ShouldKeepLaningWave(bot) then
        return nCompletItemDesire
    end

    -- ==== nearby counts (reusing context + last-seen augmentation) ====
    local nEnemyNearbyCount = #nEnemyHeroes
    local nAllyNearbyCount  = #nAllyHeroes

    local unseenCount = 0
    for _, id in pairs(GetTeamPlayers(GetOpposingTeam())) do
        if IsHeroAlive(id) then
            local info = GetHeroLastSeenInfo(id)
            if info ~= nil then
                local dInfo = info[1]
                if dInfo ~= nil and GetUnitToLocationDistance(bot, dInfo.location) <= 3200 and dInfo.time_since_seen <= 5.0 then
                    unseenCount = unseenCount + 1
                end
            end
        end
    end
    if unseenCount > #nEnemyHeroes then nEnemyNearbyCount = unseenCount end

    -- apply single-pass extras (golem/tombstone/sun/tower danger; ally sun)
    nEnemyNearbyCount = nEnemyNearbyCount + C.enemyNearbyExtra
    nAllyNearbyCount  = nAllyNearbyCount  + C.allyNearbyExtra

    if J.IsInLaningPhase()
        and J.IsValidBuilding(nAllyTowers[1])
        and bot:HasModifier('modifier_tower_aura_bonus')
        and #nEnemyLaneCreeps <= 1
    then
        nAllyNearbyCount = nAllyNearbyCount + 1
    end

    -- regen over 5s lookahead (unchanged)
    botHP = botHP + (botHealthRegen * 5.0 / bot:GetMaxHealth())
    botMP = botMP + (botManaRegen * 5.0 / bot:GetMaxMana())

    local nHealth = 0
    if botName == 'npc_dota_hero_medusa' then
        local unitHealth    = botHealth - bot:GetMana()
        local unitMaxHealth = bot:GetMaxHealth() - bot:GetMaxMana()
        nHealth = (unitHealth / unitMaxHealth) * 0.2 + botMP * 0.8
    elseif botName == 'npc_dota_hero_huskar' then
        nHealth = botHP
    else
        nHealth = botHP * 0.8 + botMP * 0.2
    end

    local nDesire = 1 - ((nHealth + 1 - (1 - nHealth) ^ 4) / 2)

    if nEnemyNearbyCount > 0 then
        if nEnemyNearbyCount - nAllyNearbyCount > 0 then
            nDesire = nDesire + (nEnemyNearbyCount - nAllyNearbyCount) * (0.75 / 4)
            if J.IsInLaningPhase() then
                nDesire = nDesire + (#J.GetHeroesTargetingUnit(nEnemyHeroes, bot)) * (0.75 / 4)
            end
        end

        if not bWeAreStronger and nEnemyNearbyCount >= nAllyNearbyCount then nDesire = nDesire + 0.25 end
        if nAllyNearbyCount >= nEnemyNearbyCount or bWeAreStronger then
            if bot:HasModifier('modifier_oracle_false_promise_timer') and J.GetModifierTime(bot, 'modifier_oracle_false_promise_timer') > 2.0 and J.IsUnitNearby(bot, nAllyHeroes, 1200, 'npc_dota_hero_oracle', true) then
                nDesire = nDesire - 0.25
            end
            if bot:HasModifier('modifier_dazzle_shallow_grave') and J.GetModifierTime(bot, 'modifier_dazzle_shallow_grave') >= 2.0 and J.IsUnitNearby(bot, nAllyHeroes, 1200, 'npc_dota_hero_dazzle', true) then
                nDesire = nDesire - 0.2
            end
            if bot:HasModifier('modifier_item_satanic_unholy') then
                nDesire = nDesire - 0.3
            end

            local hAbility = bot:GetAbilityByName('slark_shadow_dance')
            if J.CanCastAbility(hAbility)
                or (hAbility ~= nil and hAbility:IsTrained() and hAbility:GetCooldownTimeRemaining() <= 3 and bot:GetMana() >= 150)
                or (bot:HasModifier('modifier_slark_shadow_dance') and J.GetModifierTime(bot, 'modifier_slark_shadow_dance') > 1.5)
            then
                nDesire = nDesire - 0.3
            end
        end
    end

    if bot:DistanceFromFountain() > 4000 then
        if (nEnemyNearbyCount == 0 and unseenCount == 0) and #nEnemyTowers == 0 then nDesire = nDesire - 0.25 end
    end

    if J.IsInLaningPhase() then
        if not bot:WasRecentlyDamagedByAnyHero(3.0)
            and botHP > 0.25
            and bot:DistanceFromFountain() > 4000
            and (#J.GetHeroesTargetingUnit(nEnemyHeroes, bot) == 0)
        then
            nDesire = nDesire - 0.75
        end
    end

    -- nDesire = nDesire + X.GetUnitDesire(1200) -- (left commented as original)
    nDesire = nDesire + X.RetreatWhenTowerTargetedDesire()

    if J.GetLaningHoldTower(bot) ~= nil then return math.min(nDesire, BOT_MODE_DESIRE_MODERATE) end
    return Min(nDesire, 1.0)
end

function X.LowChanceToRun()
    local nEnemysHeroes = J.GetNearbyHeroes(bot, 900, true, BOT_MODE_NONE)
    if #nEnemysHeroes >= 3 and #nEnemysHeroes >= #nAllyHeroes and botHP < 0.4
        and bot:WasRecentlyDamagedByAnyHero(1) and bot:GetCurrentMovementSpeed() < 330
    then
        if J.IsValidHero(botTarget) and J.CanKillTarget(botTarget, bot:GetAttackDamage() * 2.5, DAMAGE_TYPE_PHYSICAL) then
            return true
        end
        for _, enemy in pairs(nEnemysHeroes) do
            if J.IsValidHero(enemy) and J.CanKillTarget(enemy, bot:GetAttackDamage() * 2.5, DAMAGE_TYPE_PHYSICAL) then
                if not J.IsValidHero(botTarget) then
                    bot:SetTarget(enemy)
                end
                return true
            end
        end
    end
    return false
end

function X.GetUnitDesire(nRadius)
    local unitList = GetUnitList(UNIT_LIST_ENEMIES)
    for _, unit in pairs(unitList) do
        if J.IsValid(unit)
            and not unit:IsBuilding()
            and J.IsInRange(bot, unit, nRadius)
        then
            local sUnitName = unit:GetUnitName()
            local unitDamage = 0
            local bIsTargetingThisBot = J.IsChasingTarget(unit, bot) or unit:GetAttackTarget() == bot

            if not unit:HasModifier('modifier_arc_warden_tempest_double') and J.IsSuspiciousIllusion(unit) then
                local tIllusions = J.GetSameUnitType(bot, 1600, sUnitName, false)
                unitDamage = J.GetUnitListTotalAttackDamage(bot, tIllusions, 5.0)
                local illusionDamage = bot:GetActualIncomingDamage(unitDamage, DAMAGE_TYPE_PHYSICAL) - botHealthRegen * 5.0
                if illusionDamage / botHealth > 0.5 then
                    if illusionDamage / botHealth > 0.65 then return 0.9 else return 0.75 end
                end
            elseif string.find(sUnitName, 'warlock_golem') and bIsTargetingThisBot then
                local tWarlockGolems = J.GetSameUnitType(bot, 1600, sUnitName, false)
                unitDamage = J.GetUnitListTotalAttackDamage(bot, tWarlockGolems, 5.0)
                local golemsDamage = bot:GetActualIncomingDamage(unitDamage, DAMAGE_TYPE_PHYSICAL) - botHealthRegen * 5.0
                if golemsDamage / botHealth > 0.45 then return 0.9 end
            elseif string.find(sUnitName, 'spiderlings') and bIsTargetingThisBot and not J.IsInTeamFight(bot, 1600) then
                local tSpiderlings = J.GetSameUnitType(bot, 1600, sUnitName, true)
                unitDamage = J.GetUnitListTotalAttackDamage(bot, tSpiderlings, 5.0)
                local spiderlingsDamage = bot:GetActualIncomingDamage(unitDamage, DAMAGE_TYPE_PHYSICAL) - botHealthRegen * 5.0
                if spiderlingsDamage / botHealth > 0.25 then return 0.75 end
            elseif string.find(sUnitName, 'eidolon') and bIsTargetingThisBot and not J.IsInTeamFight(bot, 1600) then
                local tEidolons = J.GetSameUnitType(bot, 1600, sUnitName, true)
                unitDamage = J.GetUnitListTotalAttackDamage(bot, tEidolons, 5.0)
                local eidolonDamage = bot:GetActualIncomingDamage(unitDamage, DAMAGE_TYPE_PHYSICAL) - botHealthRegen * 5.0
                if eidolonDamage / botHealth > 0.25 then return 0.9 end
            end
        end
    end
    return 0
end

function X.RetreatWhenTowerTargetedDesire()
    if DotaTime() > 10 * 60 or J.IsInTeamFight(bot, 1600) then
        return 0
    end

    local nEnemyTowers = bot:GetNearbyTowers(800, true)

    if J.IsValidBuilding(nEnemyTowers[1]) and not J.IsPushing(bot) then
        if J.IsGoingOnSomeone(bot) then
            if J.IsValidHero(botTarget)
                and not J.IsSuspiciousIllusion(botTarget)
                and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
                and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nDamage = bot:GetEstimatedDamageToTarget(true, botTarget, 5.0, DAMAGE_TYPE_ALL) * 1.2
                nDamage = botTarget:GetActualIncomingDamage(nDamage, DAMAGE_TYPE_ALL)
                if nDamage / botTarget:GetHealth() < 0.88 then
                    return 0.9
                end
            end
        end

        if nEnemyTowers[1]:GetAttackTarget() == bot then
            return 0.9
        end
    end

    return 0
end

local enemyPids = nil;
-- Numbers alone still trigger a step back, but a healthy defender
-- under an intact friendly tower can reassess sooner than three seconds.
function X.GetIsolatedThreeDuration(hero, mode, enemies, recent)
    if (mode ~= BOT_MODE_DEFEND_TOWER_TOP and mode ~= BOT_MODE_DEFEND_TOWER_MID
        and mode ~= BOT_MODE_DEFEND_TOWER_BOT) or recent ~= 0 or #enemies ~= 3
        or J.GetHP(hero) < 0.85 or hero:WasRecentlyDamagedByAnyHero(1.5) then return 3 end
    local covered = false
    for _, tower in ipairs(hero:GetNearbyTowers(600, false)) do
        if J.IsValidBuilding(tower) and tower:GetHealth() / tower:GetMaxHealth() >= 0.25
            and J.IsInRange(hero, tower, 550) then
            covered = true
            break
        end
    end
    if not covered then return 3 end
    for _, enemy in ipairs(enemies) do
        if J.IsInRange(hero, enemy, 1050) then return 3 end
    end
    local damage, control = J.GetVisibleThreatAt(hero, enemies, hero:GetLocation(), 1.0, true)
    if control or damage >= hero:GetHealth() * 0.10 then return 3 end
    return 0.8
end

function X.ShouldRun()
    if bot:HasModifier('modifier_medusa_stone_gaze_facing') 
	then
		AttackTarget=bot:GetAttackTarget()
		if AttackTarget~=nil and AttackTarget:GetUnitName() == "npc_dota_hero_medusa"  
		and J.IsOtherAllyCanKillTarget( bot, AttackTarget )
		then
			
		else  
			return 3.33
		end
	end
    
		
	if bot:IsChanneling() 
    or not bot:IsAlive()
    then
        return 0
    end	   
    
    local botMode     = bot:GetActiveMode();
    local hEnemyHeroList = J.GetEnemyList(bot,1600);
    local hAllyHeroList  = J.GetAllyList(bot,1600);
    local enemyFountainDistance = J.GetDistanceFromEnemyFountain(bot);
    local enemyAncient = GetAncient(GetOpposingTeam());
    local enemyAncientDistance = GetUnitToUnitDistance(bot,enemyAncient);
    local aliveEnemyCount = J.GetNumOfAliveHeroes(true)
    local rushEnemyTowerDistance = 250;

    if enemyFountainDistance < 1000
    then
        return 2;
    end

    if bot:DistanceFromFountain() < 200
		and botMode ~= BOT_MODE_RETREAT
		and ( J.GetHP(bot) + J.GetMP(bot) < 1.7 )
	then
		return 3;
	end

    if botLevel < 6
		and DotaTime() > 30
		and DotaTime() < 8 * 60
		and enemyFountainDistance < 8111
	then
		if botTarget ~= nil and botTarget:IsHero()
		   and J.GetHP(botTarget) > 0.35
		   and (  not J.IsInRange(bot,botTarget,bot:GetAttackRange() + 150) 
				  or not J.CanKillTarget(botTarget, bot:GetAttackDamage() * 2.33, DAMAGE_TYPE_PHYSICAL) )
		then
			return 2.88, 'early-chase-without-kill';
		end
	end

    for _, enemyHero in pairs(nEnemyHeroes) do
        if J.IsValidHero(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            local enemyHeroAttackRange = enemyHero:GetAttackRange()
            if (enemyHero:HasModifier('modifier_muerta_pierce_the_veil_buff') and J.IsInRange(bot, enemyHero, enemyHeroAttackRange) and botHP < 0.5) then
                local fModifierTime = J.GetModifierTime(enemyHero, 'modifier_muerta_pierce_the_veil_buff')
                if enemyHero:GetEstimatedDamageToTarget(false, bot, fModifierTime, DAMAGE_TYPE_MAGICAL) >= (botHealth + botHealthRegen * fModifierTime) then
                    return fModifierTime
                end
            elseif (enemyHero:HasModifier('modifier_bristleback_active_conical_quill_spray') and J.IsInRange(bot, enemyHero, 400) and not enemyHero:IsFacingLocation(botLocation, 70)) then
                return 3
            end
        end
    end

    local nEnemyTowers = bot:GetNearbyTowers(898, true);
	local nEnemyBrracks = bot:GetNearbyBarracks(800,true);
	
	if #nEnemyBrracks >= 1 and aliveEnemyCount >= 2 and #hEnemyHeroList >= #hAllyHeroList
	then
		if #nEnemyTowers >= 2
		   or enemyAncientDistance <= 1314
		   or enemyFountainDistance <= 2828
		then
			return 2;
		end
	end
    if nEnemyTowers[1] ~= nil and botLevel < 16
	then
		if nEnemyTowers[1]:HasModifier("modifier_invulnerable") and aliveEnemyCount > 1
		then
			return 2.5, 'enemy-tower-invulnerable';
		end
		
		if  enemyAncientDistance > 2100
			and enemyAncientDistance < GetUnitToUnitDistance(nEnemyTowers[1],enemyAncient) - rushEnemyTowerDistance
		then
			local nTarget = J.GetProperTarget(bot);
			if nTarget == nil
			then
				return 3.9, 'behind-tower-no-target';
			end
			
			if J.IsValidHero(nTarget) and aliveEnemyCount > 2
			then
				
				local assistAlly = false;
				
				for _,ally in pairs(hAllyHeroList)
				do
					if GetUnitToUnitDistance(ally,nTarget) <= ally:GetAttackRange() + 100
						and (ally:GetAttackTarget() == nTarget or ally:GetTarget() == nTarget)
					then
						assistAlly = true;
						break;
					end
				end
				
				if not assistAlly 
				then
					return 2.5, 'behind-tower-unsupported';
				end
				
			end
		end
    end
        
	-- 前期谨慎冲塔
	local towerBid, towerReason, towerDistance, towerBoundary = SideTowerSafety.SharedEarlyTowerBid(J, bot)
    if towerBid ~= nil then
        local cfg = J.Customize
        if cfg.TraceEngineDispatch and cfg.TraceSideLaneExit then
            require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(cfg, bot, 'shared-side-tower-bid-retreat', 1.5,
                towerReason, math.floor(towerDistance), math.floor(towerBoundary))
        end
        if towerBid > 0 then return towerBid, towerReason end
    else
        if botLevel <= 10 and DotaTime() > 0
    and (#hEnemyHeroList > 0 or bot:GetHealth() < 800)
    then
        local nLongEnemyTowers = bot:GetNearbyTowers(1200, true);
        if bot:GetAssignedLane() == LANE_MID
        then
            nLongEnemyTowers = bot:GetNearbyTowers(1100, true);
            nEnemyTowers     = bot:GetNearbyTowers(980, true);
        end
        if ( botLevel <= 5 or DotaTime() < 5 * 60 )
            and nEnemyTowers[1] ~= nil
        then
            local settings = J.Customize
            if SideTowerSafety.ShouldEscape(J, bot, nEnemyTowers[1], hEnemyHeroList)
            then
                return 2, 'early-enemy-tower-radius';
            end
            if settings.TraceEngineDispatch and settings.TraceSideLaneExit then
                require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(settings, bot, 'side-early-tower-radius-yield', 1.5,
                    math.floor(GetUnitToUnitDistance(bot, nEnemyTowers[1])), nEnemyTowers[1]:GetAttackRange())
            end
        end
        if botLevel <= 9
            and nEnemyTowers[1] ~= nil
            and nEnemyTowers[1]:CanBeSeen()
            and nEnemyTowers[1]:GetAttackTarget() == bot
            and #hAllyHeroList <= 1
        then
            return 2, 'enemy-tower-attacking-self';
        end
    end
    end

    if #hAllyHeroList <= 1 
    and botMode ~= BOT_MODE_TEAM_ROAM
    and botMode ~= BOT_MODE_LANING
    and botMode ~= BOT_MODE_RETREAT
    and ( botLevel <= 1 or botLevel > 5 ) 
    and bot:DistanceFromFountain() > 1400
    then
        if enemyPids == nil then
            enemyPids = GetTeamPlayers(GetOpposingTeam())
        end	
        local enemyCount = 0
        for i = 1, #enemyPids do
            local info = GetHeroLastSeenInfo(enemyPids[i])
            if info ~= nil then
                local dInfo = info[1]; 
                if dInfo ~= nil and dInfo.time_since_seen < 2.0  
                    and GetUnitToLocationDistance(bot,dInfo.location) < 1000 
                then
                    enemyCount = enemyCount +1;
                end
            end	
        end
        if (enemyCount >= 4 or #hEnemyHeroList >= 4) 
            and botMode ~= BOT_MODE_ATTACK
            and botMode ~= BOT_MODE_TEAM_ROAM
            and bot:GetCurrentMovementSpeed() > 300
        then
            local nNearByHeroes = bot:GetNearbyHeroes(700,true,BOT_MODE_NONE);
            if #nNearByHeroes < 2
            then
                return 4, 'isolated-four', #hAllyHeroList, #hEnemyHeroList, enemyCount
            end
        end	
        if  botLevel >= 9 and botLevel <= 17  
            and (enemyCount >= 3 or #hEnemyHeroList >= 3) 
            and botMode ~= BOT_MODE_LANING
            and bot:GetCurrentMovementSpeed() > 300
        then
            local nNearByHeroes = bot:GetNearbyHeroes(700,true,BOT_MODE_NONE);
            if #nNearByHeroes < 2
            then
                local seconds = X.GetIsolatedThreeDuration(bot, botMode, hEnemyHeroList, enemyCount)
                local reason = seconds < 3 and 'isolated-three-covered-recheck' or 'isolated-three'
                return seconds, reason, #hAllyHeroList, #hEnemyHeroList, enemyCount
            end
        end
        local nEnemy = bot:GetNearbyHeroes(800,true,BOT_MODE_NONE);
        for _,enemy in pairs(nEnemy) do
            if J.IsValid(enemy)
                and enemy:GetUnitName() == "npc_dota_hero_necrolyte"
                and enemy:GetMana() >= 200
                and J.GetHP(bot) < 0.45
                and enemy:IsFacingLocation(bot:GetLocation(),20)
            then
                return 3;
            end
        end
	end

    if J.Utils.HasModifierContainsName(bot, "warlock_golem") then
        local nUnits = GetUnitList(UNIT_LIST_ENEMIES)
        for _, unit in pairs(nUnits) do
            if J.IsValid(unit)
                and J.IsInRange(bot, unit, unit:GetAttackRange() + 400)
            then
                if ((J.GetHP(bot) < J.GetHP(unit) and J.GetHP(bot) < 0.75) or J.GetHP(bot) < 0.5) then
                    return 3
                end
            end
        end
    end

    if botLevel < 10
        and bot:GetAttackDamage() < 133
        and J.IsValid(botTarget)
        and botTarget:IsAncientCreep()
        and #nAllyHeroes <= 1
        and bot:DistanceFromFountain() > 3000
    then
        return 6.21
    end

    if J.IsRealInvisible(bot)
        and not J.IsEarlyGame()
        and J.IsRetreating(bot)
        and bot:GetActiveModeDesire() > 0.4
        and #nAllyHeroes <= 1
        and J.IsValidHero(nEnemyHeroes[1])
        and botName ~= "npc_dota_hero_riki"
        and botName ~= "npc_dota_hero_bounty_hunter"
        and botName ~= "npc_dota_hero_slark"
        and J.GetDistanceFromAncient(bot, false) < J.GetDistanceFromAncient(nEnemyHeroes[1], false)
    then
        return 5
    end

    return 0
end

function X.ConsiderCompleteItem()
    local nTeamFightLocation = J.GetTeamFightLocation(bot)
    if nTeamFightLocation == nil and #nEnemyHeroes == 0 and bot:DistanceFromFountain() < 4400 and not bot:HasModifier('modifier_fountain_aura_buff') then
        if J.Item.GetEmptyInventoryAmount(bot) == 0 then
            -- check if stash has recipe
            local bRecipeInStash = false
            local sItemRecipe = ''
            for i = 9, 14 do
                local hStashItem = bot:GetItemInSlot(i)
                if hStashItem then
                    if string.find(hStashItem:GetName(), 'item_recipe') then
                        sItemRecipe = hStashItem:GetName()
                        bRecipeInStash = true
                        break
                    end
                end
            end

            if bRecipeInStash then
                local sItemName = string.gsub(sItemRecipe, '_recipe', '')
                local tItemComponents = GetItemComponents(sItemName)[1]
                local count = 0
                for i = 0, 14 do
                    local hItem = bot:GetItemInSlot(i)
                    if hItem and not hItem:IsCombineLocked() then
                        local sItemName_ = hItem:GetName()
                        if i <= 8 and string.find(sItemName_, 'recipe') then
                            return 0
                        end
                        for j = 1, #tItemComponents do
                            if sItemName_ == tItemComponents[j] then
                                count = count + 1
                            end
                        end
                    end
                end

                if count > 0 and count == #tItemComponents then
                    return BOT_MODE_DESIRE_ABSOLUTE * 1.5
                end
            end
        end
    end
    return 0
end

return X
