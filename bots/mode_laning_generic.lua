local Utils = require( GetScriptDirectory()..'/FunLib/utils')
local J = require( GetScriptDirectory()..'/FunLib/jmz_func')
local LaneCamp = require(GetScriptDirectory() .. '/FunLib/lane_camp')
local OpeningRune = require(GetScriptDirectory() .. '/FunLib/opening_rune')
local SideTowerSafety = require(GetScriptDirectory() .. '/FunLib/side_lane_tower_safety')

local Version      = require(GetScriptDirectory()..'/FunLib/version')
local Localization = require(GetScriptDirectory()..'/FunLib/localization')


local bot = GetBot()
if bot == nil then return end
local botName = bot:GetUnitName()
local function IsInvulnerableOutsideFountain()
	return bot:IsInvulnerable() and DotaTime() >= 0 and not bot:HasModifier('modifier_fountain_invulnerability')
end
if not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion()
	or IsInvulnerableOutsideFountain() then return end

local local_mode_laning_generic = nil
local nAllyCreeps = nil
local nEnemyCreeps = nil
local nFurthestEnemyAttackRange = 0
local nInRangeEnemy = nil
local botAssignedLane = nil
local botAttackRange = bot:GetAttackRange()
local GetFurthestEnemyAttackRange
local nH, enemyBots = J.Utils.NumHumanBotPlayersInTeam(GetOpposingTeam())
local teamHumans, teamBots = J.Utils.NumHumanBotPlayersInTeam(GetTeam())
local firstWaveReached = false
local campPlan
local laneShot
local contactShot
local nextLaneTrace = {}
local function TraceLaneDecision(kind, target)
	if not J.Customize or not J.Customize.TraceLaneDecisions then return end
	local now = DotaTime()
	if now > 900 or now < (nextLaneTrace[kind] or -math.huge) then return end
	nextLaneTrace[kind] = now + 4
	print('[OHA lane]', now, bot:GetPlayerID(), bot:GetAssignedLane(), kind, bot:GetActiveMode(),
		target and target:GetUnitName() or '-', target and math.floor(GetUnitToUnitDistance(bot, target)) or -1,
		math.floor(J.GetHP(bot) * 100))
end
-- 'side-wave' records an evaluated creep, including evaluations outside Think.
-- Keep the decision that actually reached lane Think independently observable.
local function TraceLaneThinkResult(kind, target, approach, reserve, urgent)
    if not J.Customize or not J.Customize.TraceEngineDispatch then return end
    local now = DotaTime()
    local start = J.Customize.TestSideEarlySupportStance and 75 or 180
    if now < start or now > 620 or bot:GetAssignedLane() == LANE_MID
        or now < (bot.ohaNextSideThinkProbe or 0) then return end
    bot.ohaNextSideThinkProbe = now + 1.5
    local pos = target and target:GetLocation()
    require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot, 'side-think', 0,
        kind, target and target:GetUnitName() or '-', approach == true, reserve == true, urgent == true,
        target and math.floor(target:GetHealth()) or '-', pos and math.floor(pos.x) or '-', pos and math.floor(pos.y) or '-')
end
-- Receipt for an existing lane move into an enemy tower's pressure band.
-- Report the order, never infer arrival or the next mode from this row.
local function TryEarlyScreenedSetup(lane, creeps, tower, enemies)
    local cfg = J.Customize
    if not cfg or cfg.TestSideEarlySupportStance ~= true or DotaTime() < 75 or DotaTime() >= 150
        or J.IsCore(bot) or J.IsTryingtoUseAbility(bot) or J.HasQueuedAction(bot) then return false end
    local point,target = J.GetScreenedSideWaveSetup(bot,lane,creeps,tower,enemies,true)
    if not point then return false end
    local now = DotaTime()
    local previous = bot.ohaEarlySupportStance
    if previous and now >= previous.at and now-previous.at <= 0.65
        and previous.target == target and bot:GetCurrentActionType() == BOT_ACTION_TYPE_MOVE_TO then return true end
    bot.ohaEarlySupportStance={at=now,target=target}
    if bot.ohaLaneCamp then LaneCamp.Cancel(bot,'screened-support-ready') end
    TraceLaneDecision('early-support-stance',target)
    if cfg.TraceEngineDispatch then
        local c=target:GetLocation()
        require(GetScriptDirectory()..'/FunLib/engine_probe').Emit(cfg,bot,'early-support-stance-order',0,
            target:GetUnitName(),math.floor(target:GetHealth()),math.floor(c.x),math.floor(c.y),
            math.floor(point.x),math.floor(point.y))
    end
    bot:Action_MoveToLocation(point)
    return true
end

local function TraceSideTowerApproach(kind, point, tower)
    local cfg = J.Customize
    if cfg and cfg.TraceSideRecoveryHandoff and cfg.TraceEngineDispatch then
        require(GetScriptDirectory() .. '/FunLib/engine_probe').RecoveryMove(cfg, bot, kind, point)
    end
    if type(cfg) ~= 'table' or not cfg.TraceEngineDispatch or not cfg.TraceSideLaneExit
        or point == nil or DotaTime() < 0 or DotaTime() >= 600 or not J.IsValidBuilding(tower)
        or not tower:CanBeSeen()
    then return end
    local lane = bot:GetAssignedLane()
    if lane ~= LANE_TOP and lane ~= LANE_BOT then return end
    local from, to, range = GetUnitToUnitDistance(bot, tower), GetUnitToLocationDistance(tower, point), tower:GetAttackRange()
    if type(range) ~= 'number' or from > 1250 or to > range + 125 or to >= from then return end
    local focus = tower:GetAttackTarget()
    require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(cfg, bot, 'side-tower-lane-approach', 0.65,
        kind, math.floor(from), math.floor(to), range, math.floor(point.x), math.floor(point.y),
        focus == bot and 'self' or focus and 'other' or '-')
end

local function TryBlockedSideLaneReplan(tower, enemies, creeps)
	local config=J.Customize
	if not config or not config.TestSideLaneReplan then return false end
	local now=DotaTime()
	if now<150 or now>=600 or bot:IsCastingAbility() or bot:IsChanneling() or bot:IsUsingAbility()
		or bot:IsRooted() or J.IsDisabled(bot) or J.IsRetreating(bot) or J.GetHP(bot)<0.62
		or bot:WasRecentlyDamagedByAnyHero(1.5) or J.HasPendingLaningLastHit(bot)
	then return false end
	local planner=require(GetScriptDirectory()..'/FunLib/side_lane_replan')
	local state,try=planner.MayTry(bot.ohaSideLaneReplan,now)
	bot.ohaSideLaneReplan=state
	if not try then
		-- A new MoveTo must not be cleared by the same straight-path veto.
		local p=state.sent
		if p and now<p.untilTime and IsLocationVisible(p.point) and IsLocationPassable(p.point) then
			local gap=GetUnitToLocationDistance(bot,p.point)
			local mid=J.VectorTowards(bot:GetLocation(),p.point,gap*0.5)
			if gap>60 and IsLocationVisible(mid) and IsLocationPassable(mid)
				and (not J.IsValidBuilding(tower) or GetUnitToLocationDistance(tower,mid)>900) then
				local d1,c1=J.GetVisibleThreatAt(bot,enemies,mid,0.5,true)
				local d2,c2=J.GetVisibleThreatAt(bot,enemies,p.point,0.5,true)
				if not c1 and not c2 and math.max(d1,d2)<=bot:GetHealth()*0.08 then return true end
			end
		end
		return false
	end
	local origin=bot:GetLocation()
	local target,gap=nil,math.huge
	for _,c in ipairs(creeps) do
		if J.IsValid(c) and J.CanBeAttacked(c) and IsLocationVisible(c:GetLocation()) then
			local dist=GetUnitToUnitDistance(bot,c)
			if dist<gap then target,gap=c,dist end
		end
	end
	if not target or gap<bot:GetAttackRange()+330 or gap>1400 then return false end
	local wave=target:GetLocation()
	local dx,dy=wave.x-origin.x,wave.y-origin.y
	local length=math.sqrt(dx*dx+dy*dy)
	if length<1 then return false end
	local ux,uy=dx/length,dy/length
	local rows={}
	for _,forward in ipairs({150,255,340}) do
		for _,offset in ipairs({145,-145,265,-265}) do
			local point=Vector(origin.x+ux*forward-uy*offset,origin.y+uy*forward+ux*offset,origin.z)
			local travel=J.GetLocationToLocationDistance(origin,point)
			local crossing=J.VectorTowards(origin,point,travel*0.5)
			local visible=IsLocationVisible(point) and IsLocationVisible(crossing)
			local passable=visible and IsLocationPassable(point) and IsLocationPassable(crossing)
			local outsideTower=not J.IsValidBuilding(tower)
				or GetUnitToLocationDistance(tower,point)>900 and GetUnitToLocationDistance(tower,crossing)>900
			if passable and outsideTower then
				local eta=travel/math.max(1,bot:GetCurrentMovementSpeed())
				local d1,c1=J.GetVisibleThreatAt(bot,enemies,crossing,eta*0.5+0.5,true)
				local d2,c2=J.GetVisibleThreatAt(bot,enemies,point,eta+0.5,true)
				rows[#rows+1]={point=point,visible=visible,passable=passable,outsideTower=outsideTower,
					travel=travel,remaining=J.GetLocationToLocationDistance(wave,point),
					damage=math.max(d1,d2),control=c1 or c2}
			end
		end
	end
	local choice=planner.Choose(rows,bot:GetHealth(),gap)
	if not choice then
		TraceLaneDecision('side-replan-no-safe-angle',target)
		return false
	end
	state.sent={point=choice.point,untilTime=now+math.min(1.8,choice.travel/math.max(1,bot:GetCurrentMovementSpeed())+0.15)}
	TraceLaneDecision('side-replan-move',target)
	bot:Action_MoveToLocation(choice.point)
	return true
end

local laneTierOne = {[LANE_TOP] = TOWER_TOP_1, [LANE_MID] = TOWER_MID_1, [LANE_BOT] = TOWER_BOT_1}

local function IssueLaneTradeShot(target, clash, reason, fromTower)
	if target ~= bot:GetAttackTarget() or not J.IsFinishingLaningAttack(bot, target) then
		TraceLaneDecision(reason, target)
		laneShot = {target = target, previous = bot:GetLastAttackTime(), clash = clash, fromTower = fromTower}
		bot:Action_AttackUnit(target, true)
	end
	return true
end

local function ShootAtLaneClash(enemies, enemyTower, nearbyTower)
	local target, clash
	if nearbyTower then
		target, clash = J.GetTowerLaneHarassTarget(bot, enemies, enemyTower, bot:GetAttackRange())
	else
		target, clash = J.GetCoveredRangedLaneShot(bot, enemies, enemyTower)
	end
	if not target then return false end
	return IssueLaneTradeShot(target, clash, nearbyTower and 'tower-lane-trade' or 'ranged-lane-trade', nearbyTower ~= nil)
end

-- Announcer state
local hasPickedOneAnnouncer      = false
local lastAnnouncePrintedTime    = 0
local numberAnnouncePrinted      = 1
local announcementGapSeconds     = 6
local isChangePosMessageDone     = false

if Utils.BuggyHeroesDueToValveTooLazy[botName] then local_mode_laning_generic = dofile( GetScriptDirectory().."/FunLib/override_generic/mode_laning_generic" ) end
local assignedLane = bot:GetAssignedLane()
local engineMid = local_mode_laning_generic == nil and botAttackRange >= 400
	and (assignedLane == LANE_MID or ((assignedLane == LANE_NONE or assignedLane == nil) and J.GetPosition(bot) == 2))
bot.ohaEngineMid = engineMid
local engineSideCore = false
if local_mode_laning_generic == nil and J.Customize and J.Customize.TestNativeSideLaneCores
	and (assignedLane == LANE_TOP or assignedLane == LANE_BOT or assignedLane == LANE_NONE or assignedLane == nil) then
	local role = J.GetPosition(bot)
	engineSideCore = role == 1 or role == 3
	if engineSideCore and J.Customize.TraceLaneDecisions then
		print('[OHA lane controller]', bot:GetPlayerID(), botName, 'native-side-core')
	end
end

local function HasUnreleasedOpeningLaneShot()
	-- Only the new post-horn support navigation yields to these existing shots.
	-- Tracked release and current-target evidence identify this necessary shot;
	-- after release the existing attack animation must not alone forbid moving.
	if local_mode_laning_generic or not J.UsesSideSupportAdvance or not J.UsesSideSupportAdvance(bot) then return false end
	if J.HasPendingLaningLastHit(bot) then return true end
	local target = bot:GetAttackTarget()
	local last = bot:GetLastAttackTime()
	local function unreleased(shot, previous)
		return shot and shot.target == target and previous == last and J.IsValidHero(target)
			and J.IsAttacking(bot) and J.IsInRange(bot, target, bot:GetAttackRange())
	end
	return unreleased(laneShot, laneShot and laneShot.previous)
		or unreleased(contactShot, contactShot and contactShot.attack)
end

local function GetOpeningLaneDestination(lane, enemies)
	local now = DotaTime()
	if firstWaveReached or now < -90 or now > 100
		or GetGameMode() == GAMEMODE_MO or GetGameMode() == GAMEMODE_1V1MID then return nil end
	if now < 0 then
		local spot, location = OpeningRune.Target(bot)
		if spot ~= nil then return location, spot end
	end
	local towerId = laneTierOne[lane]
	local tower = towerId ~= nil and GetTower(GetTeam(), towerId) or nil
	if not J.IsValidBuilding(tower) then return nil end
	if J.IsInRange(bot, tower, 850) then
		if now >= 0 and now < 30 and (lane == LANE_TOP or lane == LANE_BOT)
			and #enemies == 0 and #bot:GetNearbyLaneCreeps(800, true) == 0 then
			local anchor = tower:GetLocation()
			local front = GetLaneFrontLocation(GetTeam(), lane, 0)
			if now >= 20 and J.Customize and J.Customize.TestOpeningSideWaveScreen then
				local point, gain = J.GetOpeningSideWaveScreen(bot, tower, front)
				if point then return point, nil, gain end
			end
			for _, ally in ipairs(bot:GetNearbyLaneCreeps(850, false)) do
				if J.IsValid(ally) and GetUnitToLocationDistance(ally, front) < J.GetLocationToLocationDistance(anchor, front)
					and GetUnitToLocationDistance(ally, anchor) > 320 then
					local point = J.VectorTowards(anchor, ally:GetLocation(), 320)
					if GetUnitToLocationDistance(bot, point) > 95 and IsLocationPassable(point)
						and #J.GetLastSeenEnemiesNearLoc(point, 950) == 0 then return point end
					break
				end
			end
		elseif now >= 30 or #bot:GetNearbyLaneCreeps(800, true) > 0 then
			firstWaveReached = true
		end
		return nil
	end
	if J.IsLaningUnderPressure(bot, enemies, nil) then return nil end
	return tower:GetLocation()
end

function GetDesire()
	campPlan = nil
	J.ObserveSideLaneCreepDrag(bot)
	PickOneAnnouncer()
	AnnounceMessages()

	if not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion()
		or IsInvulnerableOutsideFountain() then return BOT_MODE_DESIRE_NONE end
	if J.GetDefenseTeleportDuty and J.GetDefenseTeleportDuty(bot) then return BOT_MODE_DESIRE_NONE end
	local cfg = J.Customize
	if type(cfg) == 'table' and cfg.TraceEngineDispatch and cfg.TraceSideLaneExit
		and not bot.ohaSideTowerRepositionConfigSeen and DotaTime() >= -35 then
		bot.ohaSideTowerRepositionConfigSeen = true
		require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(cfg, bot, 'side-tower-reposition-config', 0,
			'effective=' .. tostring(cfg.TraceSideTowerReposition == true and SideTowerSafety.Enabled(J)),
			'pilot=' .. tostring(cfg.TestSideTowerReposition == true and SideTowerSafety.Enabled(J)))
	end
	if J.Customize and J.Customize.TestSideRecoveryTransit then
		local keep, reason, distance, projected, tower, point = J.KeepSideRecoveryTransit(bot)
		if J.Customize.TraceSideRecoveryHandoff and J.Customize.TraceEngineDispatch then
			require(GetScriptDirectory() .. '/FunLib/engine_probe').RecoveryCheck(J.Customize, bot,
				'lane-bid', keep, reason, distance, projected, tower, nil, nil, nil, point)
		end
		if keep then
			require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot, 'side-recovery-defer-lane', 0.7,
				math.floor(bot:DistanceFromFountain()), bot:GetHealth())
			return BOT_MODE_DESIRE_NONE
		end
	end
	local botLV = bot:GetLevel()
	local currentTime = DotaTime()
    if J.Customize and J.Customize.TestSideEarlySupportStance and J.Customize.TraceEngineDispatch
        and not bot.ohaEarlySupportStanceConfig and not J.IsCore(bot) and bot:GetAttackRange() >= 400 then
        bot.ohaEarlySupportStanceConfig = true
        require(GetScriptDirectory()..'/FunLib/engine_probe').Emit(J.Customize,bot,'early-support-stance-config',0,'effective=true')
    end

	botAttackRange = bot:GetAttackRange()
	nAllyCreeps = bot:GetNearbyLaneCreeps(1200, false)
	nEnemyCreeps = bot:GetNearbyLaneCreeps(botAttackRange < 310 and 1200 or math.min(1600, math.max(800, botAttackRange + 300)), true)
	nInRangeEnemy = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
	nFurthestEnemyAttackRange = GetFurthestEnemyAttackRange(nInRangeEnemy)
	if local_mode_laning_generic then
		botAssignedLane = local_mode_laning_generic.GetBotTargetLane()
	else
		botAssignedLane = bot:GetAssignedLane()
	end
	local opening, openingRune = GetOpeningLaneDestination(botAssignedLane, nInRangeEnemy)
    local openingTower=bot:GetNearbyTowers(1200,true)[1]
    local openingSupport=not local_mode_laning_generic and currentTime>=0 and J.GetSideSupportAdvanceDecision
        and J.GetSideSupportAdvanceDecision(bot,nil,nInRangeEnemy,openingTower,'opening-bid-current')
    local openingExit=openingSupport and (openingSupport.kind=='exit' or openingSupport.kind=='handoff')
    if opening~=nil and openingSupport and not openingExit and J.CanSideSupportAdvance then
        openingExit=not J.CanSideSupportAdvance(bot,opening,nInRangeEnemy,openingTower,'opening-step')
    end
	if opening ~= nil and not openingExit then return openingRune ~= nil and 0.93 or 0.72 end
	if GetGameMode() == 23 then currentTime = currentTime * 1.65 end
	if currentTime < 0 then return BOT_ACTION_DESIRE_NONE end
	local enemyTower = openingTower
	local underPressure = J.IsLaningUnderPressure(bot, nInRangeEnemy, enemyTower)

	-- if DotaTime() > 20 and DotaTime() - skipLaningState.lastCheckTime < skipLaningState.checkGap then
	-- 	if skipLaningState.count > 6 then
	-- 		print('[WARN] Bot ' ..botName.. ' switching modes too often, now stop it for laning to avoid conflicts.')
	-- 		return 0
	-- 	end
	-- else
	-- 	skipLaningState.lastCheckTime = DotaTime()
	-- 	skipLaningState.count = 0
	-- end

	if J.GetEnemiesAroundAncient(bot, 3200) > 0 then
		return BOT_MODE_DESIRE_NONE
	end
    if not local_mode_laning_generic and J.GetSideSupportAdvanceDecision then
        local support=J.GetSideSupportAdvanceDecision(bot,nil,nInRangeEnemy,enemyTower,'lane-bid-current')
        if support and (support.kind=='exit' or support.kind=='handoff') then
            if not support.noExit and ((J.GetSideSupportPeel and J.GetSideSupportPeel(bot,nInRangeEnemy,enemyTower))
                or J.GetSideLaneYieldPoint(bot,nInRangeEnemy,enemyTower,underPressure,nil,support)
                or J.GetSideSupportSurvivalPoint(bot,nInRangeEnemy,enemyTower,support)) then
                local bid=support.knownUnsafe and BOT_MODE_DESIRE_ABSOLUTE or 0.88
                return J.TraceSideSupportBid and J.TraceSideSupportBid(bot,'lane',bid,nil,support) or bid
            end
            return J.TraceSideSupportBid and J.TraceSideSupportBid(bot,'lane',BOT_MODE_DESIRE_NONE,nil,support) or BOT_MODE_DESIRE_NONE
        end
    end
	if bot.ohaCreepDrag ~= nil then return 0.82 end
	if not local_mode_laning_generic and J.GetRecoveredMidReturnPoint
		and not (J.UsesOwnedNativeMidReconnect and J.UsesOwnedNativeMidReconnect(bot)) then
		local point, tower = J.GetRecoveredMidReturnPoint(bot, botAssignedLane)
		if point then
			if J.Customize and J.Customize.TraceEngineDispatch then
				require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot, 'mid-recovery-eligible', 2,
					math.floor(GetUnitToUnitDistance(bot, tower)), math.floor(GetUnitToLocationDistance(bot, point)))
			end
			return 0.86
		end
	end
	if not local_mode_laning_generic and J.GetSideLaneYieldPoint
		and J.GetSideLaneYieldPoint(bot, nInRangeEnemy, enemyTower, underPressure) then return 0.88 end
	-- A safe side-lane return also helps ranged supports rejoin their core.
	if not local_mode_laning_generic and J.GetSideLaneReturnPoint then
        local point=J.GetSideLaneReturnPoint(bot,botAssignedLane)
        if point and (not J.CanSideSupportAdvance or J.CanSideSupportAdvance(bot,point,nInRangeEnemy,enemyTower,'return-bid')) then
            return J.IsCore(bot) and 0.84 or 0.68
        end
    end
	if not local_mode_laning_generic and not underPressure and J.GetSideLaneReturnScreen
		and J.GetSideLaneReturnScreen(bot) then return 0.79 end
	if J.GetLaningHoldTower(bot) ~= nil then return 0.82 end

	-- if J.GetDistanceFromAncient( bot, true ) < 6900 then
	-- 	return BOT_MODE_DESIRE_NONE
	-- end

	if underPressure and bot:WasRecentlyDamagedByAnyHero(5)
	and #J.Utils.GetLastSeenEnemyIdsNearLocation(bot:GetLocation(), 800) > 0 then
		local nLaneFrontLocation = GetLaneFrontLocation(GetTeam(), bot:GetAssignedLane(), 0)
		local nDistFromLane = GetUnitToLocationDistance(bot, nLaneFrontLocation)
		if not J.WeAreStronger(bot, 1200) or (nDistFromLane > 700 and J.GetHP(bot) < 0.7) then
			return BOT_MODE_DESIRE_NONE
		end
	end

	-- 如果在打高地 就别撤退去干别的
	if J.Utils.IsTeamPushingSecondTierOrHighGround(bot) then
		return BOT_MODE_DESIRE_NONE
	end
	-- if J.ShouldGoFarmDuringLaning(bot) then
	-- 	return 0.2
	-- end

	if J.IsInLaningPhase() and not underPressure then
		if engineMid and botAssignedLane == LANE_MID and #nEnemyCreeps > 0
			and GetUnitToLocationDistance(bot, GetLaneFrontLocation(GetTeam(), LANE_MID, 0)) < 1500 then
			return 0.74
		end
		if J.HasPendingLaningLastHit(bot) then return J.IsCore(bot) and 0.9 or 0.55 end
		local hitCreep, moveToCreep, reserve, urgentApproach, approachStep = J.GetLaningLastHitTarget(bot, nEnemyCreeps, enemyTower,
			J.GetLaningAttackDamage(bot), nInRangeEnemy)
		if J.IsValid(hitCreep) and not moveToCreep and J.IsInRange(bot, hitCreep, botAttackRange + 100) then
			if J.GetPosition(bot) <= 3 then return 0.9 end
			if GetUnitToUnitDistance(bot, hitCreep) <= botAttackRange then return 0.55 end
		end
		if not engineMid and not local_mode_laning_generic and J.GetLaningTowerJointHit(bot,
			bot:GetNearbyTowers(1050, false)[1], nInRangeEnemy) then return J.IsCore(bot) and 0.88 or 0.75 end
		if approachStep then return J.IsCore(bot) and 0.72 or 0.55 end
		if reserve and botAssignedLane ~= LANE_MID then return J.IsCore(bot) and 0.78 or 0.55 end
		if urgentApproach and J.IsCore(bot)
			and J.GetLaningCreepPosition(bot, botAssignedLane, {hitCreep}, enemyTower, nInRangeEnemy, true) ~= nil then return 0.74 end
		if not local_mode_laning_generic and not reserve and J.GetTowerRangedPrepareStep(bot,
			bot:GetNearbyTowers(1100, false)[1], nEnemyCreeps, nInRangeEnemy, enemyTower) then
			return J.IsCore(bot) and 0.76 or 0.68
		end
		local deny, reserveDeny, urgentDeny = J.GetLaningDenyTarget(bot, nAllyCreeps, enemyTower, nInRangeEnemy)
		if urgentDeny and not local_mode_laning_generic then return 0.76 end
        if not local_mode_laning_generic and not hitCreep and not reserve and not deny and not reserveDeny then
            local target, point = J.GetSideTowerResidentShot(bot, bot:GetNearbyTowers(850, false)[1],
                nEnemyCreeps, nInRangeEnemy, enemyTower)
            local pending = bot.ohaResidentTowerStep
            if target and (not point or not pending or pending.target ~= target or currentTime < pending.untilTime) then
                return J.IsCore(bot) and 0.71 or 0.66
            end
        end
		if not local_mode_laning_generic and not deny and not reserveDeny
			and J.GetLaningDenyStep(bot, nAllyCreeps, enemyTower, nInRangeEnemy) then return 0.69 end
		local nearbyTower = J.GetTowerCoveredLaneClash(bot)
		if not local_mode_laning_generic and hitCreep == nil and not reserve
			and J.GetSideLaneCreepDrag(bot, nInRangeEnemy, enemyTower) then return 0.73 end
		if not local_mode_laning_generic
			and J.GetSideLaneCoverAttack(bot, nInRangeEnemy, enemyTower) ~= nil then return 0.75 end
		if not local_mode_laning_generic
			and J.GetSideLaneFinishTarget(bot, nInRangeEnemy, enemyTower) ~= nil then return 0.75 end
		campPlan = LaneCamp.Plan(bot, botAssignedLane)
		if campPlan and campPlan.kind == 'pull' then return bot.ohaLaneCamp and 0.74 or 0.68 end
		if campPlan and campPlan.kind == 'probe' then return bot.ohaLaneCamp and 0.72 or 0.68 end
		if not local_mode_laning_generic then
			local target, step = J.GetSideLaneDuoTrade(bot, nInRangeEnemy, enemyTower, botAttackRange)
			if target then return step and 0.68 or 0.71 end
			if J.GetSideLanePressureTarget(bot, nInRangeEnemy, enemyTower, botAttackRange) ~= nil then return 0.71 end
			if J.GetSideLanePressureStep(bot, nInRangeEnemy, enemyTower) ~= nil then return 0.68 end
		end
		if not local_mode_laning_generic and nearbyTower then
			if not deny and not reserveDeny and J.GetTowerLaneHarassTarget(bot, nInRangeEnemy, enemyTower, botAttackRange) then
				return 0.71
			end
		elseif not local_mode_laning_generic then
			if not deny and not reserveDeny and J.GetCoveredRangedLaneShot(bot, nInRangeEnemy, enemyTower) then return 0.66 end
		end
		if deny ~= nil or reserveDeny then return 0.7 end
		if botAssignedLane == LANE_MID and J.IsCore(bot) and (reserve or moveToCreep) then
			return 0.7
		end
		if not local_mode_laning_generic and not reserve and not reserveDeny and not hitCreep
			and J.GetScreenedSideWaveSetup(bot, botAssignedLane, nEnemyCreeps, enemyTower, nInRangeEnemy) then
			return J.IsCore(bot) and 0.67 or 0.64
		end
		if J.IsCore(bot) and (reserve or moveToCreep
			or J.GetLaningCreepPosition(bot, botAssignedLane, nEnemyCreeps, enemyTower, nInRangeEnemy) ~= nil) then
			return 0.57
		end
		if campPlan ~= nil then return 0.63 end
		if not local_mode_laning_generic and not J.IsCore(bot)
			and J.GetLaningCreepPosition(bot, botAssignedLane, nEnemyCreeps, enemyTower, nInRangeEnemy) ~= nil then
			return 0.59
		end
	end
	if local_mode_laning_generic and local_mode_laning_generic.GetDesire ~= nil then return local_mode_laning_generic.GetDesire() end

	if GetGameMode() == GAMEMODE_1V1MID or GetGameMode() == GAMEMODE_MO then
		return 1
	end

	if currentTime <= 10 then return 0.268 end
	if currentTime <= 9 * 60 and botLV <= 7 then return 0.446 end
	if currentTime <= 12 * 60 and botLV <= 11 then return 0.369 end
	if botLV <= 14 and J.GetCoresAverageNetworth() < 7000 then return 0.2 end

	J.Utils.GameStates.passiveLaningTime = true
	return 0.01
end

-- Diagnostic wrapper covers every early return, without reevaluating any
-- candidate. Disabled configurations retain the original callback itself.
if J.Customize and J.Customize.TraceSideRecoveryHandoff then
	local laneGetDesire = GetDesire
	function GetDesire()
		local value = laneGetDesire()
		require(GetScriptDirectory() .. '/FunLib/engine_probe').RecoveryBid(J.Customize, bot, 'lane', value)
		return value
	end
end

function GetFurthestEnemyAttackRange(enemyList)
	local attackRange = 0
	for _, enemy in pairs(enemyList) do
		if J.IsValidHero(enemy) and not J.IsSuspiciousIllusion(enemy) then
			local enemyAttackRange = enemy:GetAttackRange()
			if enemyAttackRange > attackRange then
				attackRange = enemyAttackRange
			end
		end
	end

	return attackRange
end

local function TrySideTowerResidentShot(tower, wave, enemies, enemyTower)
    local target, point = J.GetSideTowerResidentShot(bot, tower, wave, enemies, enemyTower)
    if not target then return false end
    local deny, reserve = J.GetLaningDenyTarget(bot, bot:GetNearbyLaneCreeps(bot:GetAttackRange(), false), enemyTower, enemies)
    if deny or reserve then return false end
    if not point then
        bot.ohaResidentTowerStep = nil
        TraceLaneDecision('tower-resident-shot', target)
        if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'tower-resident-shot') end
        J.IssueLaningAttack(bot, target)
        return true
    end
    local now = DotaTime()
    local pending = bot.ohaResidentTowerStep
    if pending and pending.target == target then
        -- Give one bounded order time to execute; don't reissue a blocked path.
        return now < pending.untilTime
    end
    bot.ohaResidentTowerStep = {
        target = target,
        untilTime = now + math.min(1.2, GetUnitToLocationDistance(bot, point) / math.max(1, bot:GetCurrentMovementSpeed()) + 0.25),
    }
    TraceLaneDecision('tower-resident-step', target)
    if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'tower-resident-step') end
    bot:Action_MoveToLocation(point)
    return true
end

-- This adapter qualifies the same original point; only this selected Lane issues it.
local function IssueQualifiedSupportMove(point, source, enemyTower, onQualified)
    -- A same-clock pose/goal memo is diagnostic evidence, not a reusable
    -- safety permit. HP, cast cues and observed enemies may have changed.
    local allowed,decision=true,nil
    if J.CanSideSupportAdvance then allowed,decision=J.CanSideSupportAdvance(bot,point,nInRangeEnemy,enemyTower,source) end
    if not allowed then return false end
    local dispatch=decision and decision.dispatchPoint or point
    local origin=bot:GetLocation()
    -- Only the existing return-state/camp effects live here. Nothing is
    -- claimed or cancelled before the final shared qualification succeeds.
    if type(onQualified)=='function' then onQualified() end
    if J.Customize and J.Customize.TraceEngineDispatch and J.Customize.TraceSideLaneExit
        and (source=='lane-return' or source=='screen-return' or source=='side-pressure-step') then
        require(GetScriptDirectory() .. '/FunLib/engine_probe').SupportAdvance(J.Customize,J,bot,source,dispatch,nInRangeEnemy)
    end
    bot:Action_MoveToLocation(dispatch)
    if J.RecordSideSupportAdvance then J.RecordSideSupportAdvance(bot,source,origin,dispatch,'advance',point) end
    return true
end

-- Returning to the lane is movement, including while disarmed. Keep one
-- executor for the existing safe planner and its original ownership checks.
local function TrySideLaneReturn(coveredRecovery, enemyTower)
	-- Preserve the original short-circuit order without reading later gates
	-- when an existing recovery, local controller or shot still owns the tick.
	if coveredRecovery then return false, 'covered-recovery' end
	if local_mode_laning_generic then return false, 'local-controller' end
	if J.HasPendingLaningLastHit(bot) then return false, 'pending-shot' end
	if not J.GetSideLaneReturnPoint then return false, 'no-return-planner' end
	local point, recovered, anchor = J.GetSideLaneReturnPoint(bot, botAssignedLane or bot:GetAssignedLane())
	if not point then return false, 'no-safe-return' end
    local function onQualified()
        if recovered then bot.ohaSideLaneReturnUntil = DotaTime() + 50 end
        TraceLaneDecision(anchor and 'side-rear-tower-reentry' or 'side-wave-reentry', anchor)
        TraceSideTowerApproach(anchor and 'side-rear-tower-reentry' or 'side-wave-reentry', point, enemyTower)
        if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'side-wave-reentry') end
    end
    if not IssueQualifiedSupportMove(point,'lane-return',enemyTower,onQualified) then return false,'support-qualification' end
    return true
end

local function ThinkLane()
    if J.Customize and J.Customize.TraceEngineDispatch and J.Customize.TraceLaneShotTiming then
        require(GetScriptDirectory() .. '/FunLib/lane_shot_timing').Poll(J.Customize, bot)
    end
	local actionBlocked = not bot:IsAlive() or J.CanNotUseAction(bot, DotaTime() < 0)
		or bot:IsUsingAbility() or bot.IsCastingAbility and bot:IsCastingAbility() or bot:IsChanneling()
	if J.Customize and J.Customize.TraceEngineDispatch and bot:IsAlive()
		and DotaTime() >= 0 and DotaTime() < 600 and bot:DistanceFromFountain() < 1400 then
		local scroll = bot:GetItemInSlot(15)
		require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot, 'lane-fountain-entry', 2,
			actionBlocked, bot:IsDisarmed(), bot:IsStunned(), bot:IsNightmared(),
			bot:IsUsingAbility(), bot:IsCastingAbility(), bot:IsChanneling(), bot:IsInvulnerable(),
			bot:HasModifier('modifier_fountain_invulnerability'), bot:GetHealth(), bot:GetMaxHealth(),
			bot:GetMana(), bot:GetMaxMana(), scroll and scroll:GetCooldownTimeRemaining() or '-')
	end
	if actionBlocked then return end
	-- A selected-mode Think may lag arbitration. It must not send a home-lane
	-- move while the same committed defense task still belongs to Defend.
	if J.GetDefenseTeleportDuty and J.GetDefenseTeleportDuty(bot) then return end
	if J.Customize and J.Customize.TestSideRecoveryTransit then
		local keep, reason, distance, projected, tower, point = J.KeepSideRecoveryTransit(bot)
		if J.Customize.TraceSideRecoveryHandoff and J.Customize.TraceEngineDispatch then
			require(GetScriptDirectory() .. '/FunLib/engine_probe').RecoveryCheck(J.Customize, bot,
				'lane-think', keep, reason, distance, projected, tower, nil, nil, nil, point)
		end
		if keep then
			require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot, 'side-recovery-keep-order', 0.7,
				math.floor(bot:DistanceFromFountain()), bot:GetHealth())
			return
		end
	end
	nInRangeEnemy = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
	local nearbyTower, clash = J.GetTowerCoveredLaneClash(bot)
    local supportTower=bot:GetNearbyTowers(1200,true)[1]
    local supportDecision=not local_mode_laning_generic and J.GetSideSupportAdvanceDecision
        and J.GetSideSupportAdvanceDecision(bot,nil,nInRangeEnemy,supportTower,'lane-think-current')
    local supportExit=supportDecision and (supportDecision.kind=='exit' or supportDecision.kind=='handoff')
    if supportExit then laneShot,contactShot=nil,nil end
	if laneShot then
		local target = laneShot.target
		local released = bot:GetLastAttackTime() ~= laneShot.previous
		if not laneShot.fromTower then clash = laneShot.clash end
		if released or not clash or not J.IsValidHero(target) or not J.IsInRange(bot, target, bot:GetAttackRange())
			or GetUnitToLocationDistance(target, clash) > 650 or GetUnitToLocationDistance(bot, clash) > 720 then
			laneShot = nil
			if not released and bot:GetAttackTarget() == target then
				bot:Action_ClearActions(true)
				return
			end
		end
	end
	if not supportExit and bot.ohaCreepDrag and J.RunSideLaneCreepDrag(bot, nInRangeEnemy, nil, true) then return end
	local opening, spot, screenGain = GetOpeningLaneDestination(botAssignedLane or bot:GetAssignedLane(), nInRangeEnemy)
	if opening ~= nil and not supportExit then
		if HasUnreleasedOpeningLaneShot() then return end
		if screenGain and J.Customize.TraceEngineDispatch then
			require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot, 'opening-side-screen', 0.5,
				botAssignedLane or bot:GetAssignedLane(), math.floor(opening.x), math.floor(opening.y), math.floor(screenGain))
		end
		if spot ~= nil then OpeningRune.Walk(bot, spot, opening); return end
		if DotaTime() < 0 and bot.ohaOpeningRuneSpot ~= nil and DotaTime() < (bot.ohaOpeningRuneStepAt or -math.huge) then return end
		if IssueQualifiedSupportMove(opening,'opening-step',supportTower) then return end
	end
	local enemyTower = supportTower
	local underPressure = J.IsLaningUnderPressure(bot, nInRangeEnemy, enemyTower)
	if not local_mode_laning_generic and J.GetSideLaneYieldPoint then
		local kind, point, target, release, avoidControl, focusClash
		if type(J.GetSideLaneContactResponse) == 'function' then
			kind, point, target, release, avoidControl, focusClash =
				J.GetSideLaneContactResponse(bot, nInRangeEnemy, enemyTower, underPressure, supportDecision)
		end
		if supportExit and not kind then kind='support-handoff' end
		if kind=='support-handoff' then
            if bot.ohaLaneCamp then LaneCamp.Cancel(bot,'support-safety-handoff') end
            bot.ohaCreepDrag=nil
            TraceLaneDecision('support-safety-handoff')
            return
        end
		if contactShot then
			local released = bot:GetLastAttackTime() ~= contactShot.attack
			if not released and kind == 'yield' and point and DotaTime() < contactShot.expires
				and J.IsValidHero(contactShot.target) and contactShot.target:CanBeSeen()
				and J.IsInRange(bot, contactShot.target, bot:GetAttackRange()) then
				local damage, stun = J.GetVisibleThreatAt(bot, nInRangeEnemy, bot:GetLocation(), 0.35, true)
				if not stun and damage < bot:GetHealth() * 0.09 then return end
			end
			if not released and bot:GetAttackTarget() == contactShot.target and not point then
				bot:Action_ClearActions(true)
			end
			contactShot = nil
		end
		if laneShot and laneShot.contactUntil then
			if kind == 'focus' and target == laneShot.target then
				if DotaTime() < laneShot.contactUntil then return end
			else
				if not point and bot:GetAttackTarget() == laneShot.target then bot:Action_ClearActions(true) end
				laneShot = nil
			end
		end
		if kind == 'peel-cast' or kind == 'peel-shot' then
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, kind) end
			if kind == 'peel-cast' then
				local now = DotaTime()
				if now < (bot.ohaLaneContact.nextPeelCast or -math.huge) then return end
				bot.ohaLaneContact.nextPeelCast = now + 0.35
				TraceLaneDecision(kind, target)
				bot:Action_UseAbilityOnEntity(focusClash, target)
			else
				IssueLaneTradeShot(target, J.GetVisibleLaneClash(bot) or bot:GetLocation(), kind)
			end
			return
		end
		if kind == 'focus' then
			bot.ohaSideLaneYield = nil
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'pair-focus') end
			local prior = laneShot
			IssueLaneTradeShot(target, focusClash, 'pair-focus')
			if laneShot and laneShot ~= prior then
				local _, windup = J.GetAttackProDelayTime(bot, target)
				laneShot.contactUntil = DotaTime() + math.min(0.7, (windup or 0.35) + 0.16)
			end
			return
		end
		if kind == 'kite' then
			local now = DotaTime()
			bot.ohaLaneContact.nextShot = now + math.max(1.10, bot:GetSecondsPerAttack())
			contactShot = {target=target, attack=bot:GetLastAttackTime(), expires=now + release + 0.15}
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'pair-kite') end
			TraceLaneDecision('pair-kite', target)
			bot:Action_AttackUnit(target, true)
			return
		end
		if not kind then point, avoidControl = J.GetSideLaneYieldPoint(bot, nInRangeEnemy, enemyTower, underPressure) end
		if point then
			local pending = bot.ohaSideLaneYield
			if not pending or pending.expires <= DotaTime() or pending.point ~= point then
				local travel = GetUnitToLocationDistance(bot, point) / math.max(1, bot:GetCurrentMovementSpeed())
                pending = {point=point, expires=DotaTime() + math.min(3, travel + 0.6),
					avoidControl=avoidControl, issuedAt=DotaTime()}
			end
			local now, lane = DotaTime(), bot:GetAssignedLane()
			local state = bot.ohaLaneWaveReturn
			if not state or state.lane ~= lane or now - state.lastYield > 0.7 then
				state = {lane=lane,started=now,origin=bot:GetLocation()}
				bot.ohaLaneWaveReturn = state
			end
			state.lastYield = now
			TraceLaneDecision(kind == 'yield' and 'pair-yield' or 'short-yield')
			TraceSideTowerApproach(kind == 'yield' and 'pair-yield' or 'short-yield', point, enemyTower)
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'short-yield') end
			if J.Customize and J.Customize.TraceSideLaneExit then
				require(GetScriptDirectory() .. '/FunLib/engine_probe').LaneExit(J.Customize, J, bot,
					kind == 'yield' and 'pair-yield' or 'short-yield', point, nInRangeEnemy)
			end
            local origin=bot:GetLocation()
			bot:Action_MoveToLocation(point)
            bot.ohaSideLaneYield=pending
            if J.RecordSideSupportAdvance then J.RecordSideSupportAdvance(bot,'support-yield',origin,point,'exit') end
			return
		end
		bot.ohaSideLaneYield = nil
	end
	if bot:IsDisarmed() then
		local _, coveredRecovery = J.GetLaningHoldTower(bot)
		local moved, why = TrySideLaneReturn(coveredRecovery, enemyTower)
		if moved then return end
		if J.Customize and J.Customize.TraceEngineDispatch and bot:DistanceFromFountain() < 1400 then
			require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot, 'lane-fountain-blocked', 2, 'disarmed', why)
		end
		return
	end
	if not local_mode_laning_generic and J.RunRecoveredMidReturn
		and J.RunRecoveredMidReturn(bot, botAssignedLane or bot:GetAssignedLane()) then return end
	if not underPressure and type(J.GetSideLaneRejoinAfterYield) == 'function' then
		local kind, creep, point = J.GetSideLaneRejoinAfterYield(bot, bot:GetAssignedLane(), nInRangeEnemy, enemyTower, DotaTime())
		if kind and (kind=='hit' or not J.CanSideSupportAdvance or J.CanSideSupportAdvance(bot,point,nInRangeEnemy,enemyTower,'after-yield-step')) then
			TraceLaneDecision(kind == 'hit' and 'side-rejoin-hit' or 'side-rejoin-step', creep)
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'side-rejoin-wave') end
			if kind == 'hit' then bot:SetTarget(creep); J.IssueLaningAttack(bot, creep)
			else TraceSideTowerApproach('rejoin', point, enemyTower); IssueQualifiedSupportMove(point,'after-yield-step') end
			return
		end
	end
	local holdTower, coveredRecovery = J.GetLaningHoldTower(bot)
	if TrySideLaneReturn(coveredRecovery, enemyTower) then return end
	if holdTower ~= nil then
		local wave, covered = J.GetTowerCoveredLaneCreeps(bot, holdTower, bot:GetNearbyLaneCreeps(1000, true), nInRangeEnemy)
		local current = bot:GetAttackTarget()
		local hold = J.AdjustLocationWithOffsetTowardsFountain(holdTower:GetLocation(), 300)
		local pending = J.HasPendingLaningLastHit(bot) and bot.ohaLaningAttackTarget or nil
		if pending and not underPressure and pending:GetTeam() == bot:GetTeam()
			and J.IsInRange(pending, holdTower, 875) then return end
		local creep, approach, reserve
		if #wave > 0 then
			if pending or J.IsFinishingLaningAttack(bot, current) then
				for _, creep in ipairs(wave) do if (pending or current) == creep then return end end
			end
			creep, approach, reserve = J.GetLaningLastHitTarget(bot, wave, nil, J.GetLaningAttackDamage(bot), nInRangeEnemy, true)
			TraceLaneThinkResult('tower', creep, approach, reserve)
			if creep ~= nil and not approach then J.IssueLaningAttack(bot, creep); return end
			local together = not underPressure and J.GetLaningTowerJointHit(bot, holdTower, nInRangeEnemy)
			if together then TraceLaneDecision('joint-tower-hit', together); J.IssueLaningAttack(bot, together); return end
		end
		if not underPressure and not pending and not J.IsFinishingLaningAttack(bot, current)
			and J.TryClearTowerSiege(bot, holdTower) then return end
		if not underPressure and not pending and not reserve and not J.IsFinishingLaningAttack(bot, current) then
			if not creep and TrySideTowerResidentShot(holdTower, wave, nInRangeEnemy, enemyTower) then return end
			local point, ranged = J.GetTowerRangedPrepareStep(bot, holdTower, wave, nInRangeEnemy, enemyTower)
			if point then
				TraceLaneDecision('tower-ranged-step', ranged)
				TraceSideTowerApproach('hold-ranged-step', point, enemyTower)
				bot:Action_MoveToLocation(point)
				return
			end
		end
		if #wave > 0 then
			if reserve then J.HoldLaningAttack(bot, current); return end
			if approach and bot:GetAttackRange() < 310 and not J.IsLaningUnderPressure(bot, nInRangeEnemy, nil)
				and #J.GetEnemiesNearLoc(creep:GetLocation(), 750) == 0 then
				bot:Action_MoveToUnit(creep)
				return
			end
			if (approach or not covered) and not underPressure and J.GetHP(bot) >= 0.70 and not bot:WasRecentlyDamagedByAnyHero(2)
				and not J.IsFinishingLaningAttack(bot, current) then
				local front = approach and creep or wave[1]
				local gap = GetUnitToUnitDistance(bot, front) - bot:GetAttackRange()
				if (gap > 90 or approach and gap > 0) and J.IsInRange(front, holdTower, 780) then
					local here = bot:GetLocation()
					local stride = math.min(gap + (approach and 24 or -45), 325)
					local point = J.VectorTowards(here, front:GetLocation(), stride)
					local midpoint = J.VectorTowards(here, point, stride * 0.5)
					if GetUnitToLocationDistance(holdTower, point) <= 700 and IsLocationVisible(point)
						and IsLocationPassable(point) and IsLocationPassable(midpoint)
						and #J.GetLastSeenEnemiesNearLoc(point, 850) == 0
						and #J.GetEnemiesNearLoc(midpoint, 750) == 0
						and J.GetVisibleThreatAt(bot, nInRangeEnemy, point, 1.5) < bot:GetHealth() * 0.20 then
						TraceLaneDecision('tower-wave-step', front)
						TraceSideTowerApproach('hold-wave-step', point, enemyTower)
						bot:Action_MoveToLocation(point)
						return
					end
				end
			end
			if covered then
				local point = J.AdjustLocationWithOffsetTowardsFountain(wave[1]:GetLocation(), math.max(240, bot:GetAttackRange() - 50))
				if IsLocationPassable(point) and #J.GetLastSeenEnemiesNearLoc(point, 900) == 0 then hold = point end
			end
		elseif botAssignedLane ~= LANE_MID and #nInRangeEnemy == 0 and not underPressure and J.GetHP(bot) >= 0.80 then
			local lane = botAssignedLane or bot:GetAssignedLane()
			local front = GetLaneFrontLocation(bot:GetTeam(), lane, 0)
			local anchor = holdTower:GetLocation()
			local direction = bot:GetTeam() == TEAM_RADIANT and 1 or -1
			local ahead = (GetAmountAlongLane(lane, front).amount - GetAmountAlongLane(lane, anchor).amount) * direction
			if ahead > 0.02 then
				local point = J.VectorTowards(anchor, front, 460)
				if IsLocationPassable(point) and IsLocationVisible(point)
					and #J.GetEnemiesNearLoc(point, 1050) == 0 and #J.GetLastSeenEnemiesNearLoc(point, 1050) == 0 then
					hold = point
					if GetUnitToLocationDistance(bot, hold) > 90 then TraceLaneDecision('tower-face-wave', holdTower) end
				end
			end
		end
		-- On a real reset, the laner covering the tower can still deny from safety.
		if not underPressure and J.IsInRange(bot, holdTower, 900) then
			local deny = J.GetLaningDenyTarget(bot, bot:GetNearbyLaneCreeps(bot:GetAttackRange(), false), enemyTower, nInRangeEnemy)
			if deny and J.IsInRange(deny, holdTower, 875) then
				TraceLaneDecision('tower-lane-deny', deny)
				J.IssueLaningAttack(bot, deny)
				return
			end
		end
		local enemyTower = bot:GetNearbyTowers(1500, true)[1]
		local cover = J.GetSideLaneCoverAttack(bot, nInRangeEnemy, enemyTower)
		if cover and not J.IsFinishingLaningAttack(bot, current) then
			TraceLaneDecision('cover-core', cover)
			bot:Action_AttackUnit(cover, true)
			return
		end
		if nearbyTower and ShootAtLaneClash(nInRangeEnemy, enemyTower, nearbyTower) then return end
		local press = not nearbyTower and J.GetSideLanePressureTarget(bot, nInRangeEnemy, enemyTower, botAttackRange)
		if press and J.IsInRange(bot, press, botAttackRange) then
			if bot:GetAttackTarget() ~= press then bot:Action_AttackUnit(press, true) end
			return
		end
		if GetUnitToLocationDistance(bot, hold) > 90 then
			if coveredRecovery then TraceLaneDecision('covered-tower-recovery', holdTower) end
			if J.Customize and J.Customize.TraceSideRecoveryHandoff and J.Customize.TraceEngineDispatch then
				require(GetScriptDirectory() .. '/FunLib/engine_probe').RecoveryMove(J.Customize, bot, 'hold-tower', hold)
			end
			bot:Action_MoveToLocation(hold)
		elseif J.IsValid(current) then
			bot:Action_ClearActions(true)
		end
		return
	end
	local attackTarget = bot:GetAttackTarget()
	if not underPressure and J.HasPendingLaningLastHit(bot) then return end
	if local_mode_laning_generic then
		if campPlan ~= nil and not underPressure and not J.IsFinishingLaningAttack(bot, attackTarget)
			and LaneCamp.Think(bot, campPlan) then return end
		local_mode_laning_generic.Think()
		return
	end
	if underPressure then
		TraceLaneDecision('yield-pressure')
		local lane = botAssignedLane or bot:GetAssignedLane()
		local team = bot:GetTeam()
		local tower = laneTierOne[lane] and GetTower(team, laneTierOne[lane])
		local fallback = J.GetTeamFountain()
		if J.IsValidBuilding(tower) then
			local direction = team == TEAM_RADIANT and 1 or -1
			local here = GetAmountAlongLane(lane, bot:GetLocation()).amount
			local shelter = GetAmountAlongLane(lane, tower:GetLocation()).amount
			if (here - shelter) * direction > 0 and not J.IsInRange(bot, tower, 450) then
				fallback = tower:GetLocation()
			end
		end
		if J.Customize and J.Customize.TraceSideLaneExit then
			require(GetScriptDirectory() .. '/FunLib/engine_probe').LaneExit(J.Customize, J, bot,
				'pressure-fallback', fallback, nInRangeEnemy)
		end
		bot:Action_MoveToLocation(fallback)
		return
	end

	if J.IsValid(attackTarget) and attackTarget:IsCreep() and J.IsFinishingLaningAttack(bot, attackTarget) then return end
	nFurthestEnemyAttackRange = GetFurthestEnemyAttackRange(nInRangeEnemy)
	nEnemyCreeps = bot:GetNearbyLaneCreeps(botAttackRange < 310 and 1200 or math.min(1600, math.max(800, botAttackRange + 300)), true)
	nAllyCreeps = bot:GetNearbyLaneCreeps(1200, false)
	botAssignedLane = bot:GetAssignedLane()
	local hitCreep, moveToCreep, reserve, urgentApproach, approachStep, supportHandoff = J.GetLaningLastHitTarget(bot, nEnemyCreeps, enemyTower,
		J.GetLaningAttackDamage(bot), nInRangeEnemy, nil, nil, true)
	TraceLaneThinkResult('lane', hitCreep, moveToCreep, reserve, urgentApproach)
	-- Trace inputs as decision evidence, not as a claim that a creep was missed.
	if J.IsCore(bot) and #nEnemyCreeps == 0 then TraceLaneDecision('no-near-wave')
	elseif moveToCreep then TraceLaneDecision(approachStep and not urgentApproach and 'stage-last-hit' or 'approach-window', hitCreep)
	elseif reserve then TraceLaneDecision('hold-for-shot')
	elseif hitCreep == nil then TraceLaneDecision('no-lethal-window') end
	if hitCreep ~= nil and not moveToCreep then
		TraceLaneDecision('last-hit-order', hitCreep)
        local stance = bot.ohaEarlySupportStance
        if stance and stance.target == hitCreep and DotaTime()-stance.at <= 3.0
            and J.Customize and J.Customize.TraceEngineDispatch then
            local c=hitCreep:GetLocation()
            require(GetScriptDirectory()..'/FunLib/engine_probe').Emit(J.Customize,bot,'early-support-stance-hit-order',0,
                hitCreep:GetUnitName(),math.floor(c.x),math.floor(c.y))
        end
		if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'last-hit-now') end
		bot:SetTarget(hitCreep)
		J.IssueLaningAttack(bot, hitCreep, true)
		return
	end
	local together = J.GetLaningTowerJointHit(bot, bot:GetNearbyTowers(1050, false)[1], nInRangeEnemy)
	if together then
		TraceLaneDecision('joint-tower-hit', together)
		if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'joint-tower-hit') end
		J.IssueLaningAttack(bot, together)
		return
	end
	local convert, conversionScreen, conversionClash
	if type(J.GetSideLaneWaveConversion) == 'function' then
		convert, conversionScreen, conversionClash = J.GetSideLaneWaveConversion(bot, nInRangeEnemy, enemyTower)
	end
	if reserve then
		local poke, clash
		if not convert then poke, clash = J.GetSideLaneTradeWhileReserved(bot, nEnemyCreeps, nInRangeEnemy, enemyTower) end
		if poke then
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'reserve-safe-poke') end
			IssueLaneTradeShot(poke, clash, 'side-reserve-poke')
			return
		end
		if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'last-hit-window') end
		J.HoldLaningAttack(bot, attackTarget)
		return
	end

	local positionSeqBefore = bot.ohaLaneCreepPositionTraceSeq
	local firingPosition = approachStep or (moveToCreep
		and J.GetLaningCreepPosition(bot, botAssignedLane, {hitCreep}, enemyTower, nInRangeEnemy, true)) or nil
	local positionSeq = bot.ohaLaneCreepPositionTraceSeq ~= positionSeqBefore and bot.ohaLaneCreepPositionTraceSeq or nil
	local positionTrace = J.Customize and J.Customize.TraceEngineDispatch and J.Customize.TraceSideLaneExit
	if positionTrace and (moveToCreep or approachStep) then
		require(GetScriptDirectory()..'/FunLib/engine_probe').LaneCreepSelection(J.Customize,bot,'query',hitCreep,approachStep,firingPosition,positionSeq)
	end
	-- A recovering core should enter last-hit range before an optional deny
	-- can pin it behind the next enemy creep. Never walk without a safe point.
	if firingPosition ~= nil and (urgentApproach or J.IsCore(bot)) then
		if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'safe-core-last-hit') end
		TraceSideTowerApproach('firing-position', firingPosition, enemyTower)
		local issued=IssueQualifiedSupportMove(firingPosition,'last-hit-position')
		if positionTrace then
			require(GetScriptDirectory()..'/FunLib/engine_probe').LaneCreepSelection(J.Customize,bot,issued and 'issued' or 'declined',hitCreep,approachStep,firingPosition,positionSeq)
		end
		return
	end

	if not hitCreep and TrySideTowerResidentShot(bot:GetNearbyTowers(850, false)[1], nEnemyCreeps, nInRangeEnemy, enemyTower) then return end

	local rangedPosition, ranged = J.GetTowerRangedPrepareStep(bot, bot:GetNearbyTowers(1100, false)[1],
		nEnemyCreeps, nInRangeEnemy, enemyTower)
	if rangedPosition then
		TraceLaneDecision('tower-ranged-step', ranged)
		if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'tower-ranged-step') end
		TraceSideTowerApproach('ranged-position', rangedPosition, enemyTower)
		bot:Action_MoveToLocation(rangedPosition)
		return
	end

	local denyCreep, reserveDeny, urgentDeny = J.GetLaningDenyTarget(bot, nAllyCreeps, enemyTower, nInRangeEnemy)
	if urgentDeny and J.IsValid(denyCreep) then
		TraceLaneDecision('deny-order',denyCreep)
		if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'deny-now') end
		bot:SetTarget(denyCreep)
		J.IssueLaningAttack(bot, denyCreep)
		return
	end
	if J.GetSideLaneReturnScreen and not J.IsFinishingLaningAttack(bot, attackTarget) then
		local screen = J.GetSideLaneReturnScreen(bot)
		if screen then
			TraceLaneDecision('screen-return')
			TraceSideTowerApproach('screen-return', screen, enemyTower)
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'screen-return') end
			if IssueQualifiedSupportMove(screen,'screen-return',enemyTower) then return end
		end
	end
	local cover = J.GetSideLaneCoverAttack(bot, nInRangeEnemy, enemyTower)
	if cover and not J.IsFinishingLaningAttack(bot, attackTarget) then
		TraceLaneDecision('cover-core',cover)
		if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'protect-core-now') end
		bot:Action_AttackUnit(cover, true)
		return
	end
	if not hitCreep and not denyCreep and not reserveDeny and not convert
        and TryEarlyScreenedSetup(botAssignedLane,nEnemyCreeps,enemyTower,nInRangeEnemy) then return end
	if approachStep ~= nil then
		if supportHandoff and J.Customize and J.Customize.TraceEngineDispatch then
			local pos = hitCreep:GetLocation()
			require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot, 'side-support-handoff', 0.75,
				botAssignedLane, hitCreep:GetUnitName(), math.floor(hitCreep:GetHealth()),
				math.floor(pos.x), math.floor(pos.y), math.floor(approachStep.x), math.floor(approachStep.y), botAttackRange)
		end
		if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'last-hit-approach') end
		TraceSideTowerApproach('last-hit-step', approachStep, enemyTower)
		IssueQualifiedSupportMove(approachStep,'last-hit-step')
		return
	end
	if not urgentDeny and denyCreep and J.ShouldSaveSideDenySwing
		and J.ShouldSaveSideDenySwing(bot, denyCreep, nEnemyCreeps, enemyTower, nInRangeEnemy) then
		TraceLaneDecision('reserve-gold-over-optional-deny', denyCreep)
		if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'save-last-hit-swing') end
		J.HoldLaningAttack(bot, attackTarget)
		return
	end
	local camp = campPlan or bot.ohaLaneCamp
	if camp and not convert and (camp.kind == 'pull' or camp.kind == 'probe') and not J.IsFinishingLaningAttack(bot, attackTarget)
		and LaneCamp.Think(bot, camp) then return end
	if convert and not J.IsFinishingLaningAttack(bot, attackTarget) then
		if denyCreep then
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'convert-safe-deny') end
			TraceLaneDecision('side-convert-deny', denyCreep)
			bot:SetTarget(denyCreep)
			J.IssueLaningAttack(bot, denyCreep)
			return
		elseif reserveDeny then
			J.HoldLaningAttack(bot, attackTarget)
			return
		elseif conversionScreen then
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'convert-screen') end
			IssueLaneTradeShot(conversionScreen, conversionClash, 'side-convert-screen')
			return
		end
	end
	if not denyCreep and not reserveDeny and not J.IsFinishingLaningAttack(bot, attackTarget) then
		local point, deny = J.GetLaningDenyStep(bot, nAllyCreeps, enemyTower, nInRangeEnemy)
		if point then
			TraceLaneDecision('deny-step', deny)
			TraceSideTowerApproach('deny-step', point, enemyTower)
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'valuable-deny') end
			IssueQualifiedSupportMove(point,'deny-step')
			return
		end
	end
	if not convert and not J.IsFinishingLaningAttack(bot, attackTarget) then
		local target, step, tradeClash = J.GetSideLaneDuoTrade(bot, nInRangeEnemy, enemyTower, botAttackRange)
		if target then
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'side-duo-trade') end
			if step then
				TraceLaneDecision('side-duo-step', target)
				TraceSideTowerApproach('side-duo-step', step, enemyTower)
				IssueQualifiedSupportMove(step,'side-duo-step')
			else
				IssueLaneTradeShot(target, tradeClash, 'side-duo-shot')
			end
			return
		end
	end
	if not convert and campPlan ~= nil and campPlan.kind == 'stack' and not J.IsFinishingLaningAttack(bot, attackTarget)
		and LaneCamp.Think(bot, campPlan) then return end

	if not convert and not J.IsFinishingLaningAttack(bot, attackTarget) then
		local finish = J.GetSideLaneFinishTarget(bot, nInRangeEnemy, enemyTower)
		if finish ~= nil then bot:Action_AttackUnit(finish, true); return end
	end

	-- Real last hits remain first. Pressure the returning offlaner before an
	-- optional support deny, and only move a short distance with lane cover.
	if not convert and not J.IsCore(bot) and not J.IsFinishingLaningAttack(bot, attackTarget)
		and J.CanSpendLaneTradeTime(bot, enemyTower, nInRangeEnemy, bot:GetSecondsPerAttack()) then
		local press = J.GetSideLanePressureTarget(bot, nInRangeEnemy, enemyTower, botAttackRange)
		if press ~= nil then
			IssueLaneTradeShot(press, J.GetVisibleLaneClash(bot), 'side-pressure-shot')
			return
		end
		local step = J.GetSideLanePressureStep(bot, nInRangeEnemy, enemyTower)
		if step ~= nil then
			TraceLaneDecision('side-pressure-step')
			TraceSideTowerApproach('side-pressure-step', step, enemyTower)
			if IssueQualifiedSupportMove(step,'side-pressure-step') then return end
		end
	end
	if firingPosition == nil and J.RunSideLaneCreepDrag(bot, nInRangeEnemy, enemyTower, false) then return end
	if J.IsValid(denyCreep) then
		bot:SetTarget(denyCreep)
		J.IssueLaningAttack(bot, denyCreep)
		return
	end

	if reserveDeny then
		J.HoldLaningAttack(bot, attackTarget)
		return
	end

	if firingPosition then
		TraceSideTowerApproach('firing-position', firingPosition, enemyTower)
		bot:Action_MoveToLocation(firingPosition)
		return
	end

	if J.IsFinishingLaningAttack(bot, attackTarget) then return end
	if not convert and ShootAtLaneClash(nInRangeEnemy, enemyTower, nearbyTower) then return end
	local tradeHasTime = botAssignedLane == LANE_MID
		or J.CanSpendLaneTradeTime(bot, enemyTower, nInRangeEnemy, bot:GetSecondsPerAttack())
	local harassTarget = not convert and not nearbyTower and tradeHasTime
		and J.GetLaningHarassTarget(bot, nInRangeEnemy, enemyTower, #bot:GetNearbyLaneCreeps(600, true))
	if harassTarget then
		bot:Action_AttackUnit(harassTarget, true)
		return
	end

	local nLongestAttackRange = math.max(botAttackRange, 250, nFurthestEnemyAttackRange)
	if J.IsCore(bot) and #nAllyCreeps > 0 then
		nLongestAttackRange = math.max(botAttackRange, 280)
	end
	local prepared, stageCreep
	if not reserve and not hitCreep then
		prepared, stageCreep = J.GetScreenedSideWaveSetup(bot, botAssignedLane, nEnemyCreeps, enemyTower, nInRangeEnemy)
	end
	if prepared then
		TraceLaneDecision('side-screened-setup', stageCreep)
		if J.Customize and J.Customize.TraceEngineDispatch then
			local target = stageCreep:GetLocation()
			require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot, 'side-screened-dispatch', 0.75,
				botAssignedLane, stageCreep:GetUnitName(), math.floor(stageCreep:GetHealth()),
				math.floor(target.x), math.floor(target.y), math.floor(prepared.x), math.floor(prepared.y), bot:GetAttackRange())
		end
		TraceSideTowerApproach('screened-setup', prepared, enemyTower)
		bot:Action_MoveToLocation(prepared)
		return
	end
	local setup = J.GetLaningCreepPosition(bot, botAssignedLane, nEnemyCreeps, enemyTower, nInRangeEnemy)
	local target_loc = setup
		or GetLaneFrontLocation(GetTeam(), botAssignedLane, -nLongestAttackRange)
	if setup == nil and #nInRangeEnemy >= 2 and botAttackRange < 310 and J.IsCore(bot)
		and botAssignedLane ~= LANE_MID
		and not J.CanAdvanceSideLaneStep(bot, botAssignedLane, target_loc,
			GetLaneFrontLocation(GetTeam(), botAssignedLane, 0), nInRangeEnemy, "fallback")
	then
		TraceLaneDecision('side-fallback-danger')
		local lateral, creep = J.GetSideLaneFallbackStep(bot, botAssignedLane, nEnemyCreeps, enemyTower, nInRangeEnemy)
		if lateral then
			bot.ohaLaneAdvanceBlockedAt = nil
			TraceLaneDecision('side-fallback-lateral', creep)
			TraceSideTowerApproach('side-fallback-lateral', lateral, enemyTower)
			bot:Action_MoveToLocation(lateral)
			return
		end
		bot.ohaLaneAdvanceBlockedAt = DotaTime()
		if J.Customize and J.Customize.TestSideLaneReplan
			and TryBlockedSideLaneReplan(enemyTower, nInRangeEnemy, nEnemyCreeps) then return end
		if J.Customize and J.Customize.TraceEngineDispatch and J.Customize.TraceLaneNextShadow then
			require(GetScriptDirectory() .. '/FunLib/lane_next_shadow').Observe(J, bot, botAssignedLane, nEnemyCreeps)
		end
		-- An earlier move can continue even when no attack target exists.
		if bot:GetCurrentActionType() == BOT_ACTION_TYPE_MOVE_TO then
			bot:Action_ClearActions(true)
		end
		return
	end
	if not setup then
		local requested = target_loc
		local status
		target_loc, status = SideTowerSafety.PlanLaneFront(J, bot, enemyTower, requested, nInRangeEnemy)
		if status and J.Customize and J.Customize.TraceEngineDispatch and J.Customize.TraceSideLaneExit then
			require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot, 'side-tower-front-plan', 1.2,
				status, math.floor(GetUnitToLocationDistance(enemyTower, requested)),
				target_loc and math.floor(GetUnitToLocationDistance(enemyTower, target_loc)) or '-')
		end
		if not target_loc then
			local cfg, now = J.Customize, DotaTime()
			local enabled = cfg and cfg.TestSideTowerReposition == true and SideTowerSafety.Enabled(J)
			local canIssue = enabled and bot:NumQueuedActions() == 0 and SideTowerSafety.MayIssueReposition(
				status, bot:GetCurrentActionType(), now, bot.ohaLastTowerReposition)
			local shadowDue = cfg and cfg.TraceEngineDispatch and cfg.TraceSideTowerReposition == true and status
				and now >= 25 and now < 600 and now >= (bot.ohaNextTowerRepositionProbe or -math.huge)
			if canIssue or shadowDue then
				local candidate, why, gap, remaining, harm, count =
					SideTowerSafety.ObserveRejectedLaneFront(J, bot, enemyTower, nInRangeEnemy)
				if shadowDue then
					bot.ohaNextTowerRepositionProbe = now + 2
					require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(cfg, bot, 'side-tower-reposition-shadow', 0,
						status, why, gap and math.floor(gap) or '-', remaining and math.floor(remaining) or '-',
						harm and math.floor(harm) or '-', count or 0,
						candidate and math.floor(candidate.x) or '-', candidate and math.floor(candidate.y) or '-')
				end
				if canIssue and candidate then
					bot.ohaLastTowerReposition = now
					bot:Action_MoveToLocation(candidate)
					if cfg.TraceEngineDispatch then
						require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(cfg, bot, 'side-tower-reposition-order', 0,
							status, math.floor(gap), math.floor(remaining), math.floor(harm), count,
							math.floor(candidate.x), math.floor(candidate.y))
					end
				end
			end
			return
		end
	end
	if GetUnitToLocationDistance(bot, target_loc) > (setup and 30 or 100) then
		TraceSideTowerApproach(setup and 'creep-setup' or 'lane-front-fallback', target_loc, enemyTower)
		bot:Action_MoveToLocation(target_loc)
	else
		J.HoldLaningAttack(bot, attackTarget)
	end
end

-- Omitting this callback lets the engine time lane attacks and denies.
if not engineMid and not engineSideCore then Think = ThinkLane end

function OnEnd()
	-- This short-lived wave receipt is not a queued action. Retreat can own
	-- movement briefly; only a newly screened Laning tick may use the receipt.
	bot.ohaLaneContact, bot.ohaLaneFocusOffer, bot.ohaSideLaneYield = nil, nil, nil
	contactShot = nil
	bot.ohaSideLaneReplan = nil
	bot.ohaLaneAdvanceBlockedAt = nil
	laneShot = nil
	if bot.ohaCreepDrag then
		bot.ohaCreepDrag = nil
		if not bot:IsUsingAbility() and not bot:IsChanneling() then bot:Action_ClearActions(true) end
	end
	campPlan = nil
	LaneCamp.Cancel(bot)
end


function PickOneAnnouncer()
	if not hasPickedOneAnnouncer then
		for i, _ in pairs(GetTeamPlayers(GetTeam())) do
			local member = GetTeamMember(i)
			if member ~= nil and member.isAnnouncer then return end
		end
		bot.isAnnouncer = true
		hasPickedOneAnnouncer = true
	end
end

function AnnounceMessages()
	-- Only pre-game chatter
	if DotaTime() > 60 then return end

	local welcomeMessages = Localization.Get('welcome_msgs')
	local inTurbo         = J.IsModeTurbo()

	-- Staggered lines during negative DotaTime pre-game
	if ((inTurbo and DotaTime() > -50 + GetTeam() * 2) or (not inTurbo and DotaTime() > -75 + GetTeam() * 2))
	   and numberAnnouncePrinted < #welcomeMessages + 1
	   and bot.isAnnouncer
	   and DotaTime() < 0
	then
		if GameTime() - lastAnnouncePrintedTime >= announcementGapSeconds then
			local message      = welcomeMessages[numberAnnouncePrinted]
			local isFirstLine  = (numberAnnouncePrinted == 1)
			if message then
				-- Match original behavior: first line (or if no enemy bots) can be global
				bot:ActionImmediate_Chat(isFirstLine and (message .. Version.number) or message, enemyBots == 0 or isFirstLine)
			end
			numberAnnouncePrinted   = numberAnnouncePrinted + 1
			lastAnnouncePrintedTime = GameTime()
		end
	end

	-- Announce role during pre-game
	if GetGameMode() ~= GAMEMODE_1V1MID
	   and GetGameState() == GAME_STATE_PRE_GAME
	   and (bot.announcedRole == nil or bot.announcedRole ~= J.GetPosition(bot))
	then
		bot.announcedRole = J.GetPosition(bot)
		bot:ActionImmediate_Chat(Localization.Get('say_play_pos') .. J.GetPosition(bot), false)
	end

	-- Close position selection after horn if humans and bots mixed
	if GetGameMode() ~= GAMEMODE_1V1MID and not isChangePosMessageDone then
		if DotaTime() >= 0 and teamHumans > 0 and teamBots > 0 then
			bot:ActionImmediate_Chat(Localization.Get('pos_select_closed'), true)
			isChangePosMessageDone = true
		end
	end
end
