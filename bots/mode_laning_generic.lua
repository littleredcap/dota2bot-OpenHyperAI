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
local IssueQualifiedLaneCreepMove
local QueryLaneCreepApproach
local StopOwnedLaneCreepMove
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
    if previous and previous.order ~= nil and J.CurrentActionSubmission(bot)==previous.order
        and now >= previous.at and now-previous.at <= 0.65
        and previous.target == target and bot:GetCurrentActionType() == BOT_ACTION_TYPE_MOVE_TO then
		if not local_mode_laning_generic and J.UsesSideLaneCreepApproach
			and J.UsesSideLaneCreepApproach(bot, lane, 'lane-setup') then
			local order = bot.ohaLaneCreepApproachLastOrder
			if order and order.purpose == 'lane-setup' and order.target == target then
				local decision = QueryLaneCreepApproach(target, order.nativePoint, tower, enemies, 'lane-setup', order)
				if decision and decision.allow then return true end
				StopOwnedLaneCreepMove(tower, enemies)
			end
			return false
		end
		return true
	end
	return IssueQualifiedLaneCreepMove(point, target, tower, enemies, 'lane-setup', function()
		bot.ohaEarlySupportStance={at=now,target=target,order=J.CurrentActionSubmission(bot)}
		if bot.ohaLaneCamp then LaneCamp.Cancel(bot,'screened-support-ready') end
		TraceLaneDecision('early-support-stance',target)
		if cfg.TraceEngineDispatch then
			local c=target:GetLocation()
			require(GetScriptDirectory()..'/FunLib/engine_probe').Emit(cfg,bot,'early-support-stance-order',0,
				target:GetUnitName(),math.floor(target:GetHealth()),math.floor(c.x),math.floor(c.y),
				math.floor(point.x),math.floor(point.y))
		end
	end)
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

local function IssueSideLaneYield(point,avoidControl,reason,tower,enemies)
    local now,lane=DotaTime(),bot:GetAssignedLane()
    local pending=bot.ohaSideLaneYield
    if not pending or pending.expires<=now or pending.point~=point then
        local travel=GetUnitToLocationDistance(bot,point)/math.max(1,bot:GetCurrentMovementSpeed())
        pending={point=point,expires=now+math.min(3,travel+0.6),avoidControl=avoidControl,issuedAt=now}
    end
    TraceLaneDecision(reason)
    TraceSideTowerApproach(reason,point,tower)
    if J.Customize and J.Customize.TraceSideLaneExit then
        require(GetScriptDirectory()..'/FunLib/engine_probe').LaneExit(J.Customize,J,bot,reason,point,enemies)
    end
    local origin=bot:GetLocation()
    local order=J.SubmitLaneMove(bot,point,'support-yield')
    if not order then return false end
    bot.ohaLaneModeAction,pending.order=order,order
    local state=bot.ohaLaneWaveReturn
    if not state or state.lane~=lane or now-state.lastYield>0.7 then
        state={lane=lane,started=now,origin=origin}
        bot.ohaLaneWaveReturn=state
    end
    state.lastYield=now
    if bot.ohaLaneCamp then LaneCamp.Cancel(bot,'short-yield') end
    bot.ohaSideLaneYield=pending
    if J.RecordSideSupportAdvance then J.RecordSideSupportAdvance(bot,'support-yield',origin,point,'exit') end
    return true
end

-- Main Lane creep approach: an explicit purpose opts this caller into one
-- final-point qualification. Other modes and ordinary no-wave navigation
-- retain their legacy executor; a query is never an order or a lease.
local function LaneCreepApproachEnabled(purpose)
	if local_mode_laning_generic or not J.Customize or J.Customize.TestSideLaneCreepApproach ~= true
		or not J.UsesSideLaneCreepApproach then return false end
	return J.UsesSideLaneCreepApproach(bot, botAssignedLane or bot:GetAssignedLane(), purpose) == true
end

local function TraceLaneCreepApproach(stage, target, point, purpose, decision, requested)
	local cfg = J.Customize
	if not cfg or not cfg.TraceEngineDispatch or not cfg.TraceSideLaneExit then return end
	local probe = require(GetScriptDirectory() .. '/FunLib/engine_probe')
	local now = DotaTime()
	if not bot.ohaLaneCreepApproachConfigReported then
		bot.ohaLaneCreepApproachConfigReported = true
		probe.Emit(cfg, bot, 'lane-creep-approach-config', 0,
			'TestSideLaneCreepApproach=true', 'purpose=' .. purpose, string.format('clock=%.5f', now))
	end
	local function xy(value) return value and string.format('%.3f,%.3f', value.x, value.y) or '-' end
	local reason = decision and decision.reason or 'missing-decision'
	local key = tostring(target) .. ':' .. tostring(reason)
	local bucket = 'ohaLaneCreepApproachTrace-' .. stage .. '-' .. purpose
	local changed = bot[bucket] ~= key
	bot[bucket] = key
	local event = 'lane-creep-approach-' .. stage .. '-' .. purpose
	local interval = stage == 'order' and 0 or changed and 0 or 0.7
	local prior = bot.ohaEngineProbeTimes and bot.ohaEngineProbeTimes[event]
	if prior and now >= prior and now - prior < interval then return end
	local function value(item) return item == nil and '-' or tostring(item) end
	local function ids(items)
		if type(items) ~= 'table' then return '-' end
		local result = {};for _, item in ipairs(items) do result[#result+1] = tostring(item) end
		return #result == 0 and 'none' or table.concat(result, ',')
	end
	local function errorText(item) return item == nil and '-' or tostring(item):gsub('[\r\n]', ' '):sub(1, 96) end
	local evaluated = decision and decision.evaluated or {}
	local segment = evaluated.retainedStage or evaluated.stageSubmission or {}
	local attempts = {}
	for _, attempt in ipairs(decision and decision.attempts or {}) do
		attempts[#attempts+1] = tostring(attempt.source) .. ':' .. tostring(attempt.reason)
	end
	local path, samples = evaluated.path or {}, {}
	for _, index in ipairs(#path > 1 and {1, #path} or {1}) do
		local sample = path[index]
		if sample then
			samples[#samples+1] = table.concat({tostring(index) .. '@' .. xy(sample.point),
				'recentEvaluated=' .. value(sample.recentEvaluated),
				'recent=' .. (sample.recentEvaluated == true and ids(sample.recentIDs) or '-'),
				'unmatched=' .. (sample.recentEvaluated == true and ids(sample.unmatchedIDs) or '-'),
				'pass=' .. value(sample.passable), 'visible=' .. value(sample.visible), 'height=' .. value(sample.sameHeight),
				'tower=' .. value(sample.towerClear), 'seconds=' .. value(sample.seconds),
				'budgetEvaluated=' .. value(sample.heroEvaluated) .. '/' .. value(sample.nonheroEvaluated) .. '/' .. value(sample.projectileEvaluated),
				'hero=' .. value(sample.heroDamage), 'nonhero=' .. value(sample.nonheroDamage),
				'projectile=' .. value(sample.projectileDamage), 'contacts=' .. value(sample.contacts),
				'control=' .. value(sample.control), 'recentError=' .. errorText(sample.recentError),
				'heroError=' .. errorText(sample.heroError), 'nonheroError=' .. errorText(sample.nonheroError),
				'projectileError=' .. errorText(sample.projectileError),
				'projectileCoverage=' .. value(sample.projectileCoverage and sample.projectileCoverage.evaluated)
					.. '/' .. ids(sample.projectileCoverage and sample.projectileCoverage.unknown)
					.. '/' .. errorText(sample.projectileCoverage and sample.projectileCoverage.error)}, ':')
		end
	end
	probe.Emit(cfg, bot, event, interval,
		'TestSideLaneCreepApproach=true', 'purpose=' .. purpose, string.format('clock=%.5f', now),
		'target=' .. tostring(target or '-'), 'point=' .. xy(point), 'requested=' .. xy(requested or point),
		'kind=' .. tostring(decision and decision.kind or '-'), 'reason=' .. tostring(reason),
		'allow=' .. tostring(decision and decision.allow == true), 'origin=' .. xy(decision and decision.origin),
		'candidate=' .. value(decision and decision.candidateSource),
		'attempts=' .. (#attempts>0 and table.concat(attempts, ';') or '-'),
		'resourceStage=' .. tostring(evaluated.resourceStage~=nil),
		'stageIntent=' .. xy(evaluated.resourceStage and evaluated.resourceStage.intentGoal),
		'stageFullSeconds=' .. value(evaluated.resourceStage and evaluated.resourceStage.fullSeconds),
		'stageSeconds=' .. value(evaluated.resourceStage and evaluated.resourceStage.requiredSeconds),
		'moveMethod=' .. value(evaluated.moveMethod),
		'precisionReason=' .. value(evaluated.preciseMove and evaluated.preciseMove.reason),
		'corridorSamples=' .. value(evaluated.preciseMove and evaluated.preciseMove.samples),
		'corridorRadius=' .. value(evaluated.preciseMove and evaluated.preciseMove.radius),
		'stageStart=' .. value(segment.started), 'stageDeadline=' .. value(segment.expires),
		'stageCorrection=' .. value(segment.correction),
		'targetPoint=' .. xy(evaluated.targetPoint), 'visibleIDs=' .. ids(evaluated.visibleIDs),
		'coverage=' .. value(evaluated.coverage), 'path=' .. (#samples > 0 and table.concat(samples, ';') or '-'))
end

QueryLaneCreepApproach = function(target, point, tower, enemies, purpose, continuation)
	if not LaneCreepApproachEnabled(purpose) then return nil end
	local decision = J.QualifyLaneCreepApproach and J.QualifyLaneCreepApproach(bot,
		botAssignedLane or bot:GetAssignedLane(), target, point, tower, enemies, purpose, continuation)
	if type(decision) ~= 'table' then
		decision = {active=true,allow=false,kind='decline',reason='missing-qualification',point=point,target=target}
	end
	TraceLaneCreepApproach('query', target, point, purpose, decision)
	return decision
end

local function ExpectedLaneCreepMoveAction(order)
	if order.moveOwner and order.moveOwner.method=='Action_MoveDirectly' then return BOT_ACTION_TYPE_MOVE_TO_DIRECTLY end
	return BOT_ACTION_TYPE_MOVE_TO
end

StopOwnedLaneCreepMove = function(tower, enemies)
	local order = bot.ohaLaneCreepApproachLastOrder
	if not order then return false end
	if not J.OwnsLaneMove(bot, order.moveOwner) then
		bot.ohaLaneCreepApproachLastOrder = nil
		return false
	end
	local now = DotaTime()
	local currentAction = bot:GetCurrentActionType()
	local expectedAction = ExpectedLaneCreepMoveAction(order)
	local ownMove = expectedAction~=nil and currentAction==expectedAction
	local otherOwner = bot:GetActiveMode() ~= BOT_MODE_LANING
		or not ownMove or bot:NumQueuedActions() > 0
		or bot:IsUsingAbility() or bot:IsCastingAbility() or bot:IsChanneling()
		or bot:HasModifier('modifier_teleporting') or J.HasPendingLaningLastHit(bot)
	if otherOwner or not LaneCreepApproachEnabled(order.purpose) or now < order.clock
		or now - (order.lastObserved or order.clock) > order.expires - order.clock or not order.nativePoint
		or order.nativePoint.x ~= order.point.x or order.nativePoint.y ~= order.point.y then
		-- A stale observation is not authority to cancel another owner's order.
		bot.ohaLaneCreepApproachLastOrder = nil
		return false
	end
	local decision = QueryLaneCreepApproach(order.target, order.nativePoint, tower, enemies, order.purpose, order)
	if decision and decision.kind == 'protected' then
		bot.ohaLaneCreepApproachLastOrder = nil
		return false, decision
	end
	if decision and decision.allow then
		TraceLaneCreepApproach('continuation', order.target, order.nativePoint, order.purpose, decision)
		return false, decision
	end
	bot.ohaLaneCreepApproachLastOrder = nil
	if not J.CancelLaneMove(bot, order.moveOwner) then return false, decision end
	TraceLaneCreepApproach('cancel', order.target, order.nativePoint, order.purpose, decision)
	return true, decision
end

local function GetRootLaneCreepPosition(creeps, tower, enemies, approaching, purpose)
	local scoped = LaneCreepApproachEnabled(purpose) and purpose or nil
	local point, decision = J.GetLaningCreepPosition(bot, botAssignedLane or bot:GetAssignedLane(),
		creeps, tower, enemies, approaching, scoped)
	if scoped then
		if type(decision) ~= 'table' then
			decision = {active=true,allow=false,kind='decline',reason='missing-position-qualification'}
			point = nil
		end
		TraceLaneCreepApproach('query', decision.target or (#creeps == 1 and creeps[1] or nil),
			point, purpose, decision)
	end
	return point, decision
end

local function NearestVisibleLaneCreep(creeps)
	local nearest, distance
	for _, creep in ipairs(creeps or {}) do
		if J.IsValid(creep) and creep:CanBeSeen() and J.CanBeAttacked(creep) then
			local gap = GetUnitToUnitDistance(bot, creep)
			if distance == nil or gap < distance then nearest, distance = creep, gap end
		end
	end
	return nearest
end

local function CurrentLaneResourceStage(order, target, point, now)
	local cfg=J.Customize
	if not cfg or cfg.TestSideLaneResourceStages~=true or not order or not order.resourceStage
		or order~=bot.ohaLaneCreepApproachLastOrder or order.target~=target or order.nativePoint~=point
		or not J.OwnsLaneMove(bot,order.moveOwner) or not LaneCreepApproachEnabled(order.purpose)
		or order.purpose~='lane-setup' and order.purpose~='lane-fallback'
		or bot:GetActiveMode()~=BOT_MODE_LANING or not J.IsCore(bot) or bot:GetAttackRange()>=310 then return false end
	local start=order.stageStartedAt
	if type(start)~='number' or start~=start or math.abs(start)==math.huge
		or type(now)~='number' or now~=now or math.abs(now)==math.huge
		or type(order.issuedAt)~='number' or order.issuedAt~=order.issuedAt or order.clock~=order.issuedAt
		or order.issuedAt<start or order.issuedAt>now
		or type(order.expires)~='number' or order.expires~=order.expires
		or order.expires<=order.issuedAt or order.expires-start<=0 or order.expires-start>2.5
		or now<start or now>=order.expires then return false end
	local model=require(GetScriptDirectory()..'/FunLib/lane_creep_approach')
	return model.IsPoint(order.origin) and model.IsPoint(order.waveSnapshot) and model.IsPoint(order.point)
		and model.IsPoint(order.requested)
		and model.IsPoint(point) and point.x==order.point.x and point.y==order.point.y
		and J.GetLocationToLocationDistance(point,order.waveSnapshot)
			<J.GetLocationToLocationDistance(order.origin,order.waveSnapshot)
end

IssueQualifiedLaneCreepMove = function(point, target, tower, enemies, purpose, onQualified, requested, stageCorrection)
	local active = LaneCreepApproachEnabled(purpose)
	local decision, origin
	if active then
		decision = QueryLaneCreepApproach(target, point, tower, enemies, purpose)
		if not decision or decision.allow ~= true then return false, decision end
		-- The final checker may describe a stage; it may not silently substitute
		-- another endpoint or turn this resource contact into a rolling route.
		if not decision.point or decision.point.x ~= point.x or decision.point.y ~= point.y then
			decision = {active=true,allow=false,kind='decline',reason='qualification-point-changed',point=point,target=target}
			TraceLaneCreepApproach('decline', target, point, purpose, decision, requested)
			return false, decision
		end
		local supportSource = purpose == 'lane-last-hit' and 'last-hit-position'
			or purpose == 'lane-lateral' and 'lateral' or purpose == 'lane-setup' and 'setup' or 'fallback'
		if J.CanSideSupportAdvance then
			local allowed, support = J.CanSideSupportAdvance(bot, point, enemies, tower, supportSource)
			if not allowed or type(support) == 'table' and (support.routeSegment
				or not support.dispatchPoint or support.dispatchPoint.x ~= point.x or support.dispatchPoint.y ~= point.y) then
				decision = {active=true,allow=false,kind=type(support)=='table' and support.kind=='protected' and 'protected' or 'decline',
					reason='support-qualification',point=point,target=target}
				TraceLaneCreepApproach('decline', target, point, purpose, decision, requested)
				return false, decision
			end
		end
		origin = bot:GetLocation()
	end
	local method, precision = 'Action_MoveToLocation', nil
	if active and J.GetLaneCreepMoveMethod then
		method, precision = J.GetLaneCreepMoveMethod(bot, botAssignedLane or bot:GetAssignedLane(),
			target, point, purpose, decision)
	end
	if precision then
		-- Extra corridor observations never borrow the earlier risk permission.
		decision=QueryLaneCreepApproach(target,point,tower,enemies,purpose)
		if not decision or decision.allow~=true then return false,decision end
		if not decision.point or decision.point.x~=point.x or decision.point.y~=point.y then
			return false,{active=true,allow=false,kind='decline',reason='qualification-point-changed',point=point,target=target}
		end
		decision.evaluated.preciseMove=precision
	end
	if stageCorrection then
		local now,speed=DotaTime(),bot:GetCurrentMovementSpeed()
		if not active or not CurrentLaneResourceStage(stageCorrection,target,point,now)
			or stageCorrection.purpose~=purpose or stageCorrection.precisionCorrection
			or method~='Action_MoveDirectly' or bot:GetCurrentActionType()~=BOT_ACTION_TYPE_IDLE
			or bot:NumQueuedActions()~=0 or type(speed)~='number' or speed~=speed or math.abs(speed)==math.huge or speed<=0
			or GetUnitToLocationDistance(bot,point)/speed+0.8>stageCorrection.expires-now then
			return false,{active=true,allow=false,kind='decline',reason='stage-correction-invalid',point=point,target=target}
		end
		decision.evaluated.retainedStage={started=stageCorrection.stageStartedAt,expires=stageCorrection.expires}
	end
	local prior = bot.ohaLaneCreepApproachLastOrder
	if method=='Action_MoveDirectly' and prior and prior.moveOwner
		and prior.moveOwner.method==method and J.OwnsLaneMove(bot,prior.moveOwner)
		and prior.target==target and prior.purpose==purpose and prior.nativePoint
		and prior.nativePoint.x==point.x and prior.nativePoint.y==point.y
		and DotaTime()>=prior.issuedAt and DotaTime()<prior.expires
		and bot:GetCurrentActionType()==BOT_ACTION_TYPE_MOVE_TO_DIRECTLY then
		local continued=QueryLaneCreepApproach(target,prior.nativePoint,tower,enemies,purpose,prior)
		if continued and continued.allow then
			TraceLaneCreepApproach('continuation',target,prior.nativePoint,purpose,continued,requested)
			return true,continued
		end
		return false,continued
	end
	local executionTrace
	if J.Customize and J.Customize.TraceLaneCreepExecution == true
		and J.Customize.TraceEngineDispatch == true and J.Customize.TraceSideLaneExit == true then
		local loaded, probe = pcall(require, GetScriptDirectory() .. '/FunLib/lane_creep_execution_trace')
		if loaded then executionTrace=probe;executionTrace.BeforeMove(J.Customize,bot) end
	end
	if stageCorrection and not CurrentLaneResourceStage(stageCorrection,target,point,DotaTime()) then
		return false,{active=true,allow=false,kind='decline',reason='stage-correction-expired-or-replaced',point=point,target=target}
	end
	local moveOwner = J.SubmitLaneMove(bot, point, 'lane-creep:' .. purpose, method=='Action_MoveDirectly')
    if not moveOwner then return false, decision end
    bot.ohaLaneModeAction = moveOwner
	if onQualified then onQualified() end
	if active then
		decision.evaluated.moveMethod=moveOwner.method
		local now = DotaTime()
		local duration = 0
		for _, sample in ipairs(decision.evaluated and decision.evaluated.path or {}) do
			if type(sample.seconds) == 'number' then duration = math.max(duration, sample.seconds) end
		end
		local wave = decision.evaluated and decision.evaluated.targetPoint
		local resourceStage=J.Customize.TestSideLaneResourceStages==true
			and (purpose=='lane-setup' or purpose=='lane-fallback') and J.IsCore(bot) and bot:GetAttackRange()<310
			and requested and (requested.x~=point.x or requested.y~=point.y)
		local expires=now+math.min(2.5,duration)
		if stageCorrection then expires=math.min(expires,stageCorrection.expires);resourceStage=true end
		bot.ohaLaneCreepApproachLastOrder = {clock=now,issuedAt=now,lastObserved=now,expires=expires,
			purpose=purpose,target=target,nativePoint=point,moveOwner=moveOwner,
			origin={x=origin.x,y=origin.y},point={x=point.x,y=point.y},
			waveSnapshot=wave and {x=wave.x,y=wave.y} or nil,
			requested={x=(requested or point).x,y=(requested or point).y},reason=decision.reason,
			resourceStage=resourceStage==true,precisionCorrection=stageCorrection~=nil,
			stageStartedAt=resourceStage and (stageCorrection and stageCorrection.stageStartedAt or now) or nil}
		decision.evaluated.stageSubmission={started=bot.ohaLaneCreepApproachLastOrder.stageStartedAt,
			expires=expires,correction=stageCorrection~=nil}
		if executionTrace then executionTrace.Register(J.Customize,bot,bot.ohaLaneCreepApproachLastOrder) end
		TraceLaneCreepApproach('order', target, point, purpose, decision, requested)
		if J.RecordSideSupportAdvance then
			J.RecordSideSupportAdvance(bot, purpose == 'lane-last-hit' and 'last-hit-position'
				or purpose == 'lane-lateral' and 'lateral' or purpose == 'lane-setup' and 'setup' or 'fallback',
				origin, point, 'advance', point)
		end
	end
	return true, decision
end

-- Finish one actual segment before proposing a farther segment. Keeping it
-- requires fresh old-point risk, its original owner/target and original expiry.
local function TryContinueLaneResourceStage(target,tower,enemies)
	local order=bot.ohaLaneCreepApproachLastOrder
	if not order or not order.resourceStage or not J.Customize
		or J.Customize.TestSideLaneResourceStages~=true then return false end
	local point,now=order.nativePoint,DotaTime()
	local expected=ExpectedLaneCreepMoveAction(order)
	local function release(reason,decision,stop)
		local observation={active=true,allow=false,kind='stage-release',reason=reason,
			point=point,target=order.target,origin=bot:GetLocation(),evaluated=decision and decision.evaluated or {}}
		if stop and J.OwnsLaneMove(bot,order.moveOwner) and bot:GetActiveMode()==BOT_MODE_LANING
			and expected~=nil and bot:GetCurrentActionType()==expected then
			-- Arrival/target loss may happen during an independent native
			-- windup. Use the same mandatory-work protection before cleanup.
			local fresh=QueryLaneCreepApproach(order.target,point,tower,enemies,order.purpose)
			if fresh and fresh.kind=='protected' then
				if bot.ohaLaneCreepApproachLastOrder==order then bot.ohaLaneCreepApproachLastOrder=nil end
				TraceLaneCreepApproach('stage-release',order.target,point,order.purpose,fresh,order.requested)
				return true,false,fresh
			end
			if bot:NumQueuedActions()>0 then
				observation.kind='protected';observation.reason='stage-release-queued-action'
				TraceLaneCreepApproach('stage-release-wait',order.target,point,order.purpose,observation,order.requested)
				return true,false,observation
			end
			J.CancelLaneMove(bot,order.moveOwner)
		end
		if bot.ohaLaneCreepApproachLastOrder==order then bot.ohaLaneCreepApproachLastOrder=nil end
		TraceLaneCreepApproach('stage-release',order.target,point,order.purpose,observation,order.requested)
		return false,false,observation
	end
	if not J.OwnsLaneMove(bot,order.moveOwner) then return release('stage-owner-changed') end
	if target~=order.target then return release('stage-target-changed',nil,true) end
	if not CurrentLaneResourceStage(order,target,point,now) then return release('stage-window-or-scope-ended',nil,true) end
	local action=bot:GetCurrentActionType()
	local moving=expected~=nil and action==expected
	local idle=BOT_ACTION_TYPE_IDLE~=nil and action==BOT_ACTION_TYPE_IDLE
	if not moving and not idle then return release('stage-native-type-changed') end
	local decision=QueryLaneCreepApproach(target,point,tower,enemies,order.purpose,moving and order or nil)
	if decision and decision.kind=='protected' then
		release('stage-necessary-action',decision)
		return true,false,decision
	end
	if GetUnitToLocationDistance(bot,point)<=1 then return release('stage-arrived',decision,true) end
	if target and target:CanBeSeen() and J.IsValid(target)
		and GetUnitToUnitDistance(bot,target)<=bot:GetAttackRange() then return release('stage-contact',decision,true) end
	if not decision or not decision.allow then return release('stage-'..tostring(decision and decision.reason or 'missing-risk'),decision,true) end
	-- A query or a getter cannot regain an identity replaced while observing.
	if not CurrentLaneResourceStage(order,target,point,DotaTime()) then return release('stage-authority-changed-during-query') end
	if moving then
		if order.moveOwner.method=='Action_MoveDirectly' then
			local method,evidence=J.GetLaneCreepMoveMethod(bot,botAssignedLane or bot:GetAssignedLane(),target,point,order.purpose,decision)
			decision.evaluated.preciseMove=evidence
			if method~='Action_MoveDirectly' then return release('stage-precision-corridor-changed',decision,true) end
			decision=QueryLaneCreepApproach(target,point,tower,enemies,order.purpose,order)
			if not decision or not decision.allow then return release('stage-precision-risk-changed',decision,true) end
		end
		if not CurrentLaneResourceStage(order,target,point,DotaTime()) then return release('stage-authority-changed-during-query') end
		decision.evaluated.retainedStage={started=order.stageStartedAt,expires=order.expires}
		TraceLaneCreepApproach('stage-retained',target,point,order.purpose,decision,order.requested)
		return true,false,decision
	end
	if order.moveOwner.method=='Action_MoveToLocation' and not order.precisionCorrection then
		local issued,correction=IssueQualifiedLaneCreepMove(point,target,tower,enemies,order.purpose,nil,order.requested,order)
		if issued then return true,true,correction end
		if correction and correction.kind=='protected' then return true,false,correction end
	end
	return release('stage-native-idle-not-corrected',decision)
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
				if not c1 and not c2 and math.max(d1,d2)<=bot:GetHealth()*0.08 then
					local decision = QueryLaneCreepApproach(p.target or NearestVisibleLaneCreep(creeps),
						p.point, tower, enemies, 'lane-replan', bot.ohaLaneCreepApproachLastOrder)
					if not decision or decision.allow == true then return true end
				end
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
	return IssueQualifiedLaneCreepMove(choice.point, target, tower, enemies, 'lane-replan', function()
		state.sent={point=choice.point,target=target,
			untilTime=now+math.min(1.8,choice.travel/math.max(1,bot:GetCurrentMovementSpeed())+0.15)}
		TraceLaneDecision('side-replan-move',target)
	end)
end

-- The first return value consumes this bounded resource-approach scope; it is
-- not a claim that an order or a fallback owner actually executed.
local function TryLaneCreepApproachFallback(setup, setupDecision, lane, creeps, tower, enemies, requested, attackTarget)
	if not LaneCreepApproachEnabled('lane-fallback') then return false end
	local target = NearestVisibleLaneCreep(creeps)
	local retained,issued,retainedDecision=TryContinueLaneResourceStage(setupDecision and setupDecision.target or target,tower,enemies)
	if retained then return true,issued,retainedDecision end
	-- No visible resource is ordinary navigation, not an invented creep target.
	if not target then
		TraceLaneCreepApproach('out-of-scope', nil, requested, 'lane-fallback',
			{active=false,allow=false,kind='legacy',reason='no-visible-resource-navigation'})
		return false
	end
	local lastDecision, lastPoint
	local function try(point, resource, purpose, requestedPoint, onQualified)
		if not point then return false end
		if purpose=='lane-fallback' and J.Customize and J.Customize.TestSideLaneResourceStages==true
			and J.GetLaneCreepResourceStage then
			local plan
			point,plan=J.GetLaneCreepResourceStage(bot,lane,resource or target,point,purpose)
			if plan then
				-- A geometry proposal has no permission until the original Issue
				-- freshly reviews this exact native point and its actual budget.
				TraceLaneCreepApproach('stage-proposal',resource or target,point,purpose,
					{active=true,allow=false,kind='stage-proposal',reason='bounded-original-fallback',
						origin=plan.origin,evaluated={resourceStage=plan,targetPoint=plan.target}},plan.intentGoal)
				requestedPoint=plan.intentGoal
			end
		end
		lastPoint = point
		local issued, decision = IssueQualifiedLaneCreepMove(point, resource or target, tower,
			enemies, purpose, onQualified, requestedPoint)
		lastDecision = decision
		return issued or decision and decision.kind == 'protected', issued
	end
	if setup then
		local resource = setupDecision and setupDecision.target or target
		local stage = setupDecision and setupDecision.evaluated and setupDecision.evaluated.resourceStage
		local setupIntent = stage and stage.intentGoal or setup
		if GetUnitToLocationDistance(bot, setup) <= 30 then
			lastDecision = QueryLaneCreepApproach(resource, setup, tower, enemies, 'lane-setup')
			if lastDecision and lastDecision.kind == 'protected' then return true, false, lastDecision end
			if lastDecision and lastDecision.allow then
				-- An admitted step/stage is not arrival. Use the same one-unit
				-- goal precision as the typed model, including a reached rear stage.
				if lastDecision.kind == 'in-range' or GetUnitToLocationDistance(bot, setup) <= 1 then
					bot.ohaLaneCreepApproachLastOrder = nil; J.HoldLaningAttack(bot, attackTarget);return true,false,lastDecision
				end
				local handled, issued = try(setup, resource, 'lane-setup', setupIntent,
					function() TraceSideTowerApproach('creep-setup', setup, tower) end)
				if handled then return true, issued, lastDecision end
			end
		else
			local handled, issued = try(setup, resource, 'lane-setup', setupIntent,
				function() TraceSideTowerApproach('creep-setup', setup, tower) end)
			if handled then return true, issued, lastDecision end
		end
	end
	local point, status = SideTowerSafety.PlanLaneFront(J, bot, tower, requested, enemies)
	if point then
		if GetUnitToLocationDistance(bot, point) <= 100 then
			lastDecision = QueryLaneCreepApproach(target, point, tower, enemies, 'lane-fallback')
			if lastDecision and lastDecision.kind == 'protected' then return true,false,lastDecision end
			if lastDecision and lastDecision.allow then
				if lastDecision.kind == 'in-range' or GetUnitToLocationDistance(bot, point) <= 1 then
					bot.ohaLaneCreepApproachLastOrder = nil; J.HoldLaningAttack(bot, attackTarget);return true,false,lastDecision
				end
				local handled, issued = try(point, target, 'lane-fallback', requested,
					function() TraceSideTowerApproach('lane-front-fallback', point, tower) end)
				if handled then return true, issued, lastDecision end
			end
		else
			local handled, issued = try(point, target, 'lane-fallback', requested,
				function() TraceSideTowerApproach('lane-front-fallback', point, tower) end)
			if handled then return true, issued, lastDecision end
		end
	end
	local lateral, lateralTarget = J.GetSideLaneFallbackStep(bot, lane, creeps, tower, enemies)
	if lateral then
		local handled, issued = try(lateral, lateralTarget or target, 'lane-lateral', lateral, function()
			bot.ohaLaneAdvanceBlockedAt = nil
			TraceLaneDecision('side-fallback-lateral', lateralTarget or target)
			TraceSideTowerApproach('side-fallback-lateral', lateral, tower)
		end)
		if handled then return true, issued, lastDecision end
	end
	if J.IsCore(bot) and bot:GetAttackRange() < 310 and #enemies >= 2
		and J.Customize and J.Customize.TestSideLaneReplan
		and TryBlockedSideLaneReplan(tower, enemies, creeps) then return true, false end
	local cfg, now = J.Customize, DotaTime()
	if not point and status and cfg and cfg.TestSideTowerReposition == true and SideTowerSafety.Enabled(J)
		and bot:NumQueuedActions() == 0 and SideTowerSafety.MayIssueReposition(
			status, bot:GetCurrentActionType(), now, bot.ohaLastTowerReposition) then
		local candidate = SideTowerSafety.ObserveRejectedLaneFront(J, bot, tower, enemies)
		if candidate then
			local handled, issued = try(candidate, target, 'lane-reposition', requested, function()
				bot.ohaLastTowerReposition = now
				TraceSideTowerApproach('side-tower-reposition', candidate, tower)
			end)
			if handled then return true, issued, lastDecision end
		end
	end
	lastDecision = lastDecision or {active=true,allow=false,kind='decline',reason=status or 'no-qualified-candidate'}
    if lastDecision.kind~='protected' and J.GetBlockedLaneResourceYield then
        local exit,avoidControl=J.GetBlockedLaneResourceYield(bot,lane,target,requested,tower,enemies)
        if exit and IssueSideLaneYield(exit,avoidControl,'blocked-resource-yield',tower,enemies) then
            local cfg=J.Customize
            if cfg.TraceEngineDispatch then
                require(GetScriptDirectory()..'/FunLib/engine_probe').Emit(cfg,bot,'blocked-resource-yield-order',0.7,
                    'resourceReason='..lastDecision.reason,
                    string.format('requested=%.3f,%.3f',requested.x,requested.y),
                    string.format('point=%.3f,%.3f',exit.x,exit.y))
            end
            return true,true,lastDecision
        end
    end
	StopOwnedLaneCreepMove(tower, enemies)
	TraceLaneCreepApproach('decline', target, lastPoint, 'lane-fallback', lastDecision, requested)
	return true, false, lastDecision
end

local laneTierOne = {[LANE_TOP] = TOWER_TOP_1, [LANE_MID] = TOWER_MID_1, [LANE_BOT] = TOWER_BOT_1}

local function IssueModeLaneAttack(target, once)
    bot.ohaLaneModeAction = J.IssueOwnedAction(bot, 'lane-mode', 'Action_AttackUnit', target, once)
    return bot.ohaLaneModeAction
end

local function IssueLaneTradeShot(target, clash, reason, fromTower)
	if target ~= bot:GetAttackTarget() or not J.IsFinishingLaningAttack(bot, target) then
		local shot = {target = target, previous = bot:GetLastAttackTime(), clash = clash, fromTower = fromTower}
		shot.order = J.IssueOwnedAction(bot, 'lane-trade', 'Action_AttackUnit', target, true)
        if not shot.order then return false end
		TraceLaneDecision(reason, target)
		bot.ohaLaneCreepApproachLastOrder = nil
        laneShot=shot
	end
	return true
end

local function ShootAtLaneClash(enemies, enemyTower, nearbyTower, towerClash)
	local target, clash
	local covered = nearbyTower ~= nil and towerClash ~= nil
	if covered then
		target, clash = J.GetTowerLaneHarassTarget(bot, enemies, enemyTower, bot:GetAttackRange())
	else
		target, clash = J.GetCoveredRangedLaneShot(bot, enemies, enemyTower)
	end
	if not target then return false end
	return IssueLaneTradeShot(target, clash, covered and 'tower-lane-trade' or 'ranged-lane-trade', covered)
end

local function GetOrdinarySideSupportWork()
    if local_mode_laning_generic or not J.UsesSideSupportAdvance or not J.UsesSideSupportAdvance(bot) then return end
    local lane=bot:GetAssignedLane()
    local defense=require(GetScriptDirectory() .. '/FunLib/aba_defend')
    if not defense.CanHandOrdinarySideDefenseToLane(bot,lane) then return end
    return require(GetScriptDirectory() .. '/FunLib/ordinary_side_support_work').Plan(J,
        {DotaTime=DotaTime,BOT_MODE_NONE=BOT_MODE_NONE},bot,lane)
end

local function RunOrdinarySideSupportWork()
    local work=GetOrdinarySideSupportWork()
    if not work then return false end
    if work.kind=='protected' or work.kind=='keep' then return true end
    local issued,decision
    if work.kind=='shot' then
        issued=J.IssueLaningAttack(bot,work.target,true)
        if issued then bot.ohaLaneCreepApproachLastOrder=nil end
    else
        issued,decision=IssueQualifiedLaneCreepMove(work.point,work.target,work.tower,work.enemies,'lane-last-hit')
    end
    if issued then
        TraceLaneDecision('ordinary-support-resource',work.target)
        return true
    end
    return decision~=nil and decision.kind=='protected'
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
local sideHandoff = J.Customize and J.Customize.NativeSideLaneTaskHandoff == true
if local_mode_laning_generic == nil and J.Customize and (sideHandoff or J.Customize.TestNativeSideLaneCores)
	and (assignedLane == LANE_TOP or assignedLane == LANE_BOT or assignedLane == LANE_NONE or assignedLane == nil) then
	local role = J.GetPosition(bot)
	engineSideCore = role == 1 or role == 3
	if engineSideCore and J.Customize.TraceLaneDecisions and not J.Customize.UnifiedSideLaneController then
		print('[OHA lane controller]', bot:GetPlayerID(), botName, 'native-side-core')
	end
end
bot.ohaNativeSideLaneHandoff = engineSideCore and sideHandoff and not J.Customize.TestNativeSideLaneCores
-- Never query engine mode/action during module initialization. Native creep
-- Think and selected Roam micro are paired through the common mode arbiter.
bot.ohaUnifiedLaneEligible = local_mode_laning_generic == nil
bot.ohaUnifiedSideLaneEnabled = type(J.Customize)=='table' and J.Customize.UnifiedSideLaneController == true
local unifiedRole = bot.ohaUnifiedSideLaneEnabled and J.GetPosition(bot)
local unifiedSide = bot.ohaUnifiedSideLaneEnabled and bot.ohaUnifiedLaneEligible and not engineMid
    and unifiedRole~=2 and (assignedLane==LANE_TOP or assignedLane==LANE_BOT or assignedLane==LANE_NONE or assignedLane==nil)
if bot.ohaUnifiedSideLaneEnabled then bot.ohaUnifiedLaneEligible=unifiedSide==true end
if unifiedSide then
    -- Native Lane supplies complete ordinary navigation and creep timing.
    -- Only selected Roam executes qualified Lua micro; the old native task
    -- stage/rearm executor remains disabled. No Lua Lane Think is registered.
    engineSideCore = true
    bot.ohaNativeSideLaneHandoff = false
    if J.Customize.TraceLaneDecisions then
        print('[OHA lane controller]',bot:GetPlayerID(),botName,
            require(GetScriptDirectory()..'/FunLib/side_lane_controller').Revision)
    end
end
if bot.ohaNativeSideLaneHandoff and J.Customize.TraceNativeSideActions == true then
	require(GetScriptDirectory() .. '/FunLib/native_side_action_probe').Install(bot, J.Customize)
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
		return shot and shot.order ~= nil and J.CurrentActionSubmission(bot)==shot.order
			and shot.target == target and previous == last and J.IsValidHero(target)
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

local function OrdinaryLaneDesire(level, clock)
	if GetGameMode() == GAMEMODE_1V1MID or GetGameMode() == GAMEMODE_MO then return 1 end
	if clock <= 10 then return 0.268 end
	if clock <= 9 * 60 and level <= 7 then return 0.446 end
	if clock <= 12 * 60 and level <= 11 then return 0.369 end
	if level <= 14 and J.GetCoresAverageNetworth() < 7000 then return 0.2 end
	J.Utils.GameStates.passiveLaningTime = true
	return 0.01
end

function GetDesire()
	if type(J.Customize)=='table' and J.Customize.UnifiedSideLaneController then
		local bid=require(GetScriptDirectory()..'/FunLib/side_lane_controller').Bid(J,bot,BOT_MODE_LANING)
		if bid~=nil then return bid end
	end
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
	if bot.ohaNativeSideLaneHandoff then
		if currentTime < 0 or J.GetEnemiesAroundAncient(bot, 3200) > 0 then return BOT_MODE_DESIRE_NONE end
		local tower = bot:GetNearbyTowers(1200, true)[1]
		local handoff = require(GetScriptDirectory() .. '/FunLib/native_side_lane_handoff')
		if handoff.ProtectsWindup(bot, nInRangeEnemy, tower) then
			if handoff.OwnsShot(bot) then return BOT_MODE_DESIRE_NONE end
			return 0.90
		end
		if J.IsLaningUnderPressure(bot, nInRangeEnemy, tower)
			or J.ShouldDeferOrdinaryLaneNavigation(bot, botAssignedLane, nEnemyCreeps, 'bid') then
			return BOT_MODE_DESIRE_NONE
		end
		if J.IsInLaningPhase(bot) then
			local owns,reason=handoff.OwnsLaneWork(bot,nInRangeEnemy,tower)
			if not owns and reason=='other-active-work'
				and handoff.NativeLaneReentry(bot,nInRangeEnemy,tower,'lane-bid') then
				owns,reason=true,'qualified-native-reentry'
			end
			if not owns and reason ~= 'other-active-work' then
				if handoff.Desire(bot,nil,'lane-preview') then
					reason = 'qualified-lua-work'
				elseif #nEnemyCreeps > 0 then
					-- Native Lane also owns ordinary approach/positioning. An
					-- immediate Lua shot is not its whole work contract.
					owns,reason = true,'native-positioning'
				end
			end
			if cfg and cfg.TraceEngineDispatch then
				require(GetScriptDirectory()..'/FunLib/engine_probe').Emit(cfg,bot,'native-side-work-bid',0.7,
					tostring(owns),reason)
			end
			if owns then return 0.74 end
			if #nEnemyCreeps > 0 then return BOT_MODE_DESIRE_NONE end
		end
		if GetGameMode() == 23 then currentTime = currentTime * 1.65 end
		return OrdinaryLaneDesire(botLV, currentTime)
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
	if bot.ohaCreepDrag ~= nil then
		local order, deadline = bot.ohaCreepDragOrder, bot.ohaCreepDragExpires
		if order and deadline and currentTime <= deadline and J.CurrentActionSubmission(bot) == order then return 0.82 end
	end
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

	if GetOrdinarySideSupportWork() then return 0.55 end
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
		if approachStep then
			local decision = QueryLaneCreepApproach(hitCreep, approachStep, enemyTower, nInRangeEnemy, 'lane-last-hit')
			if not decision or decision.allow then return J.IsCore(bot) and 0.72 or 0.55 end
		end
		if reserve and botAssignedLane ~= LANE_MID then return J.IsCore(bot) and 0.78 or 0.55 end
		if urgentApproach and J.IsCore(bot)
			and GetRootLaneCreepPosition({hitCreep}, enemyTower, nInRangeEnemy, true, 'lane-last-hit') ~= nil then return 0.74 end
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
            if target and (not point or not pending or pending.target ~= target
                or currentTime < pending.untilTime and J.OwnsLaneMove(bot, pending.order)) then
                return J.IsCore(bot) and 0.71 or 0.66
            end
        end
		if not local_mode_laning_generic and not deny and not reserveDeny then
			local point = J.GetLaningDenyStep(bot, nAllyCreeps, enemyTower, nInRangeEnemy)
			if point and (not J.CanSideSupportAdvance
				or J.CanSideSupportAdvance(bot, point, nInRangeEnemy, enemyTower, 'deny-step')) then return 0.69 end
		end
		local nearbyTower, towerClash = J.GetTowerCoveredLaneClash(bot)
		if not local_mode_laning_generic and hitCreep == nil and not reserve and not deny and not reserveDeny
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
			if target and (not step or not J.CanSideSupportAdvance
				or J.CanSideSupportAdvance(bot, step, nInRangeEnemy, enemyTower, 'side-duo-step')) then
				return step and 0.68 or 0.71
			end
			local press = J.GetSideLanePressureTarget(bot, nInRangeEnemy, enemyTower, botAttackRange)
			local pressStep = not press and J.GetSideLanePressureStep(bot, nInRangeEnemy, enemyTower)
			if (press or pressStep) and J.CanSpendLaneTradeTime(bot, enemyTower, nInRangeEnemy, bot:GetSecondsPerAttack()) then
				if press then return 0.71 end
				if not J.CanSideSupportAdvance or J.CanSideSupportAdvance(bot, pressStep, nInRangeEnemy, enemyTower, 'side-pressure-step') then
					return 0.68
				end
			end
		end
		if not local_mode_laning_generic and nearbyTower and towerClash then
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
		if not local_mode_laning_generic and not reserve and not reserveDeny and not hitCreep then
			local prepared, resource = J.GetScreenedSideWaveSetup(bot, botAssignedLane, nEnemyCreeps, enemyTower, nInRangeEnemy)
			local decision = prepared and QueryLaneCreepApproach(resource, prepared, enemyTower, nInRangeEnemy, 'lane-setup')
			if prepared and (not decision or decision.allow) then return J.IsCore(bot) and 0.67 or 0.64 end
		end
		if J.IsCore(bot) and (reserve or moveToCreep
			or GetRootLaneCreepPosition(nEnemyCreeps, enemyTower, nInRangeEnemy, nil, 'lane-setup') ~= nil) then
			return 0.57
		end
		if campPlan ~= nil then return 0.63 end
		if not local_mode_laning_generic and not J.IsCore(bot)
			and GetRootLaneCreepPosition(nEnemyCreeps, enemyTower, nInRangeEnemy, nil, 'lane-setup') ~= nil then
			return 0.59
		end
	end
	if local_mode_laning_generic and local_mode_laning_generic.GetDesire ~= nil then return local_mode_laning_generic.GetDesire() end

	-- The default no-wave bid must not reclaim a low-state actor
	-- after the resource qualifier has already refused the same reentry.
	if not local_mode_laning_generic and not engineSideCore and J.ShouldDeferOrdinaryLaneNavigation
		and J.ShouldDeferOrdinaryLaneNavigation(bot,botAssignedLane,nEnemyCreeps,'bid') then
		return BOT_MODE_DESIRE_NONE
	end

	return OrdinaryLaneDesire(botLV, currentTime)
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
        bot.ohaLaneCreepApproachLastOrder = nil
        return J.IssueLaningAttack(bot, target) ~= nil
    end
    local now = DotaTime()
    local pending = bot.ohaResidentTowerStep
    if pending and pending.target == target then
        -- Give one bounded order time to execute; don't reissue a blocked path.
        return J.OwnsLaneMove(bot, pending.order) and now < pending.untilTime
    end
    local order = J.SubmitLaneMove(bot, point, 'tower-resident-step')
    if not order then return false end
    bot.ohaResidentTowerStep = {
        target = target,
        order = order,
        untilTime = now + math.min(1.2, GetUnitToLocationDistance(bot, point) / math.max(1, bot:GetCurrentMovementSpeed()) + 0.25),
    }
    TraceLaneDecision('tower-resident-step', target)
    if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'tower-resident-step') end
    bot.ohaLaneModeAction = order
    return true
end

-- Tower coverage is a positioning certificate, not the whole local resource
-- set. Keep omitted, already reachable creeps on the ordinary last-hit path.
local function TryTowerLocalLastHit(rawWave, towerWave, enemies, enemyTower)
	local covered, localWave = {}, {}
	for _, creep in ipairs(towerWave) do covered[creep] = true end
	for _, creep in ipairs(rawWave) do
		if not covered[creep] and creep:CanBeSeen() and J.IsValid(creep)
			and creep:IsCreep() and J.CanBeAttacked(creep)
			and J.IsInRange(bot, creep, J.GetAttackRangeToTarget(bot, creep)) then
			localWave[#localWave + 1] = creep
		end
	end
	if #localWave == 0 then return false end
	local target, approach = J.GetLaningLastHitTarget(bot, localWave, enemyTower,
		J.GetLaningAttackDamage(bot), enemies, true, nil, true)
	if not target or approach then return false end
	local point = bot:GetLocation()
	local decision = J.QualifyLaneCreepApproach(bot, bot:GetAssignedLane(), target, point,
		enemyTower, enemies, 'lane-last-hit')
	if decision.kind == 'protected' then return true end
	if not decision.allow or decision.target ~= target or decision.point ~= point
		or decision.clock ~= DotaTime() then return false end
	if not J.IssueLaningAttack(bot, target, true) then return false end
	bot.ohaLaneCreepApproachLastOrder = nil
	TraceLaneDecision('tower-local-last-hit', target)
	return true
end

local function IssueTowerWaveMove(scoped, point, target, tower, enemies, source, onOrder)
	if scoped then
		local issued, decision = IssueQualifiedLaneCreepMove(point, target, tower, enemies, 'lane-fallback', onOrder)
		return issued or decision and decision.kind == 'protected'
	end
	local order = J.SubmitLaneMove(bot, point, source)
	if not order then return false end
	bot.ohaLaneModeAction = order
	onOrder()
	return true
end

-- This adapter qualifies the same original point; only this selected Lane issues it.
local function IssueQualifiedSupportMove(point, source, enemyTower, onQualified)
    -- A same-clock pose/goal memo is diagnostic evidence, not a reusable
    -- safety permit. HP, cast cues and observed enemies may have changed.
    local allowed,decision=true,nil
    if J.CanSideSupportAdvance then allowed,decision=J.CanSideSupportAdvance(bot,point,nInRangeEnemy,enemyTower,source) end
    if not allowed then return false,decision end
    local dispatch=decision and decision.dispatchPoint or point
    local origin=bot:GetLocation()
    if J.Customize and J.Customize.TraceEngineDispatch and J.Customize.TraceSideLaneExit
        and (source=='lane-return' or source=='screen-return' or source=='side-pressure-step') then
        require(GetScriptDirectory() .. '/FunLib/engine_probe').SupportAdvance(J.Customize,J,bot,source,dispatch,nInRangeEnemy)
    end
    local order=J.SubmitLaneMove(bot, dispatch, source)
    if not order then return false end
    bot.ohaLaneModeAction = order
    -- Publish existing return/camp state only after an actual submission.
    if type(onQualified)=='function' then onQualified() end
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
    if type(J.Customize)=='table' and J.Customize.UnifiedSideLaneController
        and require(GetScriptDirectory()..'/FunLib/side_lane_controller').Think(J,bot,BOT_MODE_LANING) then return end
    if J.Customize and J.Customize.TraceEngineDispatch and J.Customize.TraceLaneShotTiming then
        require(GetScriptDirectory() .. '/FunLib/lane_shot_timing').Poll(J.Customize, bot)
    end
	local alive=bot:IsAlive()
	local thinkClock=alive and DotaTime() or nil
	local actionBlocked = not alive or J.CanNotUseAction(bot, thinkClock < 0)
		or bot:IsUsingAbility() or bot.IsCastingAbility and bot:IsCastingAbility() or bot:IsChanneling()
	local approachOrder = bot.ohaLaneCreepApproachLastOrder
	if approachOrder then
		if actionBlocked or bot:NumQueuedActions() > 0 or bot:GetActiveMode() ~= BOT_MODE_LANING
			or J.HasPendingLaningLastHit(bot) or not J.OwnsLaneMove(bot, approachOrder.moveOwner) then
			bot.ohaLaneCreepApproachLastOrder = nil
		else
			local action, expected = bot:GetCurrentActionType(), ExpectedLaneCreepMoveAction(approachOrder)
			-- An idle native stage is still eligible for one checked correction at
			-- its original endpoint and deadline. The stage consumer decides it.
			local idleStage = approachOrder.resourceStage and J.Customize
				and J.Customize.TestSideLaneResourceStages == true
				and BOT_ACTION_TYPE_IDLE ~= nil and action == BOT_ACTION_TYPE_IDLE
			if (expected == nil or action ~= expected) and not idleStage then
				bot.ohaLaneCreepApproachLastOrder = nil
			elseif thinkClock >= approachOrder.expires then
				StopOwnedLaneCreepMove(nil, nInRangeEnemy)
			else
				approachOrder.lastObserved = thinkClock
			end
		end
	end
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
	if J.GetDefenseTeleportDuty and J.GetDefenseTeleportDuty(bot) then bot.ohaLaneCreepApproachLastOrder=nil;return end
	if J.Customize and J.Customize.TestSideRecoveryTransit then
		local keep, reason, distance, projected, tower, point = J.KeepSideRecoveryTransit(bot)
		if J.Customize.TraceSideRecoveryHandoff and J.Customize.TraceEngineDispatch then
			require(GetScriptDirectory() .. '/FunLib/engine_probe').RecoveryCheck(J.Customize, bot,
				'lane-think', keep, reason, distance, projected, tower, nil, nil, nil, point)
		end
		if keep then
			bot.ohaLaneCreepApproachLastOrder = nil
			require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot, 'side-recovery-keep-order', 0.7,
				math.floor(bot:DistanceFromFountain()), bot:GetHealth())
			return
		end
	end
	nInRangeEnemy = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
	local nearbyTower, towerClash = J.GetTowerCoveredLaneClash(bot)
	local clash = towerClash
    local supportTower=bot:GetNearbyTowers(1200,true)[1]
    local supportDecision=not local_mode_laning_generic and J.GetSideSupportAdvanceDecision
        and J.GetSideSupportAdvanceDecision(bot,nil,nInRangeEnemy,supportTower,'lane-think-current')
    local supportExit=supportDecision and (supportDecision.kind=='exit' or supportDecision.kind=='handoff')
    if supportExit then laneShot,contactShot=nil,nil;bot.ohaLaneCreepApproachLastOrder=nil end
    if laneShot and (not laneShot.order or J.CurrentActionSubmission(bot)~=laneShot.order) then laneShot=nil end
    if contactShot and (not contactShot.order or J.CurrentActionSubmission(bot)~=contactShot.order) then contactShot=nil end
	if laneShot then
		local target = laneShot.target
		local released = bot:GetLastAttackTime() ~= laneShot.previous
		if not laneShot.fromTower then clash = laneShot.clash end
		if released or not clash or not J.IsValidHero(target) or not J.IsInRange(bot, target, bot:GetAttackRange())
			or GetUnitToLocationDistance(target, clash) > 650 or GetUnitToLocationDistance(bot, clash) > 720 then
			local shotOrder = laneShot.order
			laneShot = nil
			if not released and bot:GetAttackTarget() == target then
				bot.ohaLaneCreepApproachLastOrder = nil
				J.CancelOwnedAction(bot, shotOrder)
				return
			end
		end
	end
	if not supportExit and bot.ohaCreepDrag and J.RunSideLaneCreepDrag(bot, nInRangeEnemy, nil, true) then bot.ohaLaneCreepApproachLastOrder=nil;return end
	local opening, spot, screenGain = GetOpeningLaneDestination(botAssignedLane or bot:GetAssignedLane(), nInRangeEnemy)
	if opening ~= nil and not supportExit then
		if HasUnreleasedOpeningLaneShot() then return end
		if screenGain and J.Customize.TraceEngineDispatch then
			require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot, 'opening-side-screen', 0.5,
				botAssignedLane or bot:GetAssignedLane(), math.floor(opening.x), math.floor(opening.y), math.floor(screenGain))
		end
		if spot ~= nil then bot.ohaLaneCreepApproachLastOrder=nil;OpeningRune.Walk(bot, spot, opening); return end
		if DotaTime() < 0 and bot.ohaOpeningRuneSpot ~= nil and bot.ohaOpeningRuneOrder ~= nil
            and J.CurrentActionSubmission(bot)==bot.ohaOpeningRuneOrder
            and DotaTime() < (bot.ohaOpeningRuneStepAt or -math.huge) then return end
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
				bot.ohaLaneCreepApproachLastOrder = nil
				J.CancelOwnedAction(bot, contactShot.order)
			end
			contactShot = nil
		end
		if laneShot and laneShot.contactUntil then
			if kind == 'focus' and target == laneShot.target then
				if DotaTime() < laneShot.contactUntil then return end
			else
				if not point and bot:GetAttackTarget() == laneShot.target then bot.ohaLaneCreepApproachLastOrder = nil; J.CancelOwnedAction(bot, laneShot.order) end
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
			local shot = {target=target, attack=bot:GetLastAttackTime(), expires=now + release + 0.15}
			TraceLaneDecision('pair-kite', target)
			shot.order = J.IssueOwnedAction(bot, 'lane-contact', 'Action_AttackUnit', target, true)
            if not shot.order then return end
			bot.ohaLaneContact.nextShot = now + math.max(1.10, bot:GetSecondsPerAttack())
            contactShot=shot
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'pair-kite') end
			bot.ohaLaneCreepApproachLastOrder = nil
			return
		end
		if not kind then point, avoidControl = J.GetSideLaneYieldPoint(bot, nInRangeEnemy, enemyTower, underPressure) end
		if point then
            IssueSideLaneYield(point,avoidControl,kind=='yield' and 'pair-yield' or 'short-yield',enemyTower,nInRangeEnemy)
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
		local issued, decision
		if kind == 'hit' then
			issued = J.IssueLaningAttack(bot, creep)
			if issued then bot:SetTarget(creep); TraceLaneDecision('side-rejoin-hit', creep) end
		elseif kind == 'step' then
			issued, decision = IssueQualifiedSupportMove(point, 'after-yield-step', enemyTower, function()
				TraceLaneDecision('side-rejoin-step', creep)
				TraceSideTowerApproach('rejoin', point, enemyTower)
			end)
		end
		if issued then
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'side-rejoin-wave') end
			return
		end
		if decision and decision.kind == 'protected' then return end
	end
	local holdTower, coveredRecovery, holdReason = J.GetLaningHoldTower(bot)
	if TrySideLaneReturn(coveredRecovery, enemyTower) then return end
	if RunOrdinarySideSupportWork() then return end
	if holdTower ~= nil then
		local assignedLane = bot:GetAssignedLane()
		local scopedWork = (assignedLane == LANE_TOP or assignedLane == LANE_BOT)
			and LaneCreepApproachEnabled('lane-fallback')
			and GetTower(bot:GetTeam(), laneTierOne[assignedLane]) == holdTower
		local current = bot:GetAttackTarget()
		if scopedWork and (bot:NumQueuedActions() > 0 or not underPressure
			and J.IsValid(current) and current:IsCreep() and J.IsFinishingLaningAttack(bot, current)) then return end
		local pending = J.HasPendingLaningLastHit(bot) and bot.ohaLaningAttackTarget or nil
		if pending and not underPressure and (scopedWork or pending:GetTeam() == bot:GetTeam()
			and J.IsInRange(pending, holdTower, 875)) then return end
		local towerWave = bot:GetNearbyLaneCreeps(1000, true)
		local findTowerWork = scopedWork and not underPressure and not coveredRecovery
			and holdReason ~= 'supply' and holdReason ~= 'recovery'
		local wave, covered, extended = J.GetTowerCoveredLaneCreeps(bot, holdTower, towerWave, nInRangeEnemy, findTowerWork)
		local hold = J.AdjustLocationWithOffsetTowardsFountain(holdTower:GetLocation(), 300)
		local creep, approach, reserve
		if #wave > 0 then
			if pending or J.IsFinishingLaningAttack(bot, current) then
				for _, creep in ipairs(wave) do if (pending or current) == creep then return end end
			end
			creep, approach, reserve = J.GetLaningLastHitTarget(bot, wave, nil, J.GetLaningAttackDamage(bot), nInRangeEnemy, true)
			TraceLaneThinkResult('tower', creep, approach, reserve)
			if creep ~= nil and not approach and J.IssueLaningAttack(bot, creep) then return end
			local together = not underPressure and J.GetLaningTowerJointHit(bot, holdTower, nInRangeEnemy)
			if together and (approach or together ~= creep) and J.IssueLaningAttack(bot, together) then
				TraceLaneDecision('joint-tower-hit', together)
				return
			end
		end
		if findTowerWork and not pending and not reserve
			and TryTowerLocalLastHit(towerWave, wave, nInRangeEnemy, enemyTower) then return end
		if not underPressure and not pending and not J.IsFinishingLaningAttack(bot, current)
			and J.TryClearTowerSiege(bot, holdTower) then return end
		if not underPressure and not pending and not reserve and not J.IsFinishingLaningAttack(bot, current) then
			if not creep and TrySideTowerResidentShot(holdTower, wave, nInRangeEnemy, enemyTower) then return end
			local point, ranged = J.GetTowerRangedPrepareStep(bot, holdTower, wave, nInRangeEnemy, enemyTower)
			if point and IssueTowerWaveMove(scopedWork, point, ranged, enemyTower, nInRangeEnemy, 'hold-ranged-step', function()
				TraceLaneDecision('tower-ranged-step', ranged)
				TraceSideTowerApproach('hold-ranged-step', point, enemyTower)
			end) then return end
		end
		if #wave > 0 then
			if reserve then bot.ohaLaneCreepApproachLastOrder = nil; J.HoldLaningAttack(bot, current); return end
			if not scopedWork and approach and bot:GetAttackRange() < 310 and not J.IsLaningUnderPressure(bot, nInRangeEnemy, nil)
				and #J.GetEnemiesNearLoc(creep:GetLocation(), 750) == 0 then
				local order = J.SubmitLaneMoveToUnit(bot, creep, 'hold-wave-unit')
				if order then bot.ohaLaneModeAction = order; return end
			end
			if (approach or not covered or extended) and not underPressure and J.GetHP(bot) >= 0.70 and not bot:WasRecentlyDamagedByAnyHero(2)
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
						if IssueTowerWaveMove(scopedWork, point, front, enemyTower, nInRangeEnemy, 'hold-wave-step', function()
							TraceLaneDecision('tower-wave-step', front)
							TraceSideTowerApproach('hold-wave-step', point, enemyTower)
						end) then return end
					end
				end
			end
			if covered and not extended then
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
			if deny and J.IsInRange(deny, holdTower, 875) and J.IssueLaningAttack(bot, deny) then
				TraceLaneDecision('tower-lane-deny', deny)
				return
			end
		end
		local enemyTower = bot:GetNearbyTowers(1500, true)[1]
		local cover = J.GetSideLaneCoverAttack(bot, nInRangeEnemy, enemyTower)
		if cover and not J.IsFinishingLaningAttack(bot, current) then
			TraceLaneDecision('cover-core', cover)
			bot.ohaLaneCreepApproachLastOrder = nil
			IssueModeLaneAttack(cover, true)
			return
		end
		if nearbyTower and ShootAtLaneClash(nInRangeEnemy, enemyTower, nearbyTower, towerClash) then return end
		local press = not nearbyTower and J.GetSideLanePressureTarget(bot, nInRangeEnemy, enemyTower, botAttackRange)
		if press and J.IsInRange(bot, press, botAttackRange) then
			if bot:GetAttackTarget() ~= press then bot.ohaLaneCreepApproachLastOrder = nil; IssueModeLaneAttack(press, true) end
			return
		end
		local towerHoldDistance = GetUnitToLocationDistance(bot, hold)
		if J.Customize and J.Customize.TraceEngineDispatch and J.Customize.TraceSideLaneExit then
			require(GetScriptDirectory() .. '/FunLib/engine_probe').LaneTowerWork(J.Customize, bot, {
				tower=holdTower, hold=hold, rawWave=towerWave, wave=wave, covered=covered,
				coveredRecovery=coveredRecovery, underPressure=underPressure,
				target=creep, approach=approach, reserve=reserve, holdDistance=towerHoldDistance,
			})
		end
		if towerHoldDistance > 90 then
			if coveredRecovery then TraceLaneDecision('covered-tower-recovery', holdTower) end
			if J.Customize and J.Customize.TraceSideRecoveryHandoff and J.Customize.TraceEngineDispatch then
				require(GetScriptDirectory() .. '/FunLib/engine_probe').RecoveryMove(J.Customize, bot, 'hold-tower', hold)
			end
			bot.ohaLaneModeAction = J.SubmitLaneMove(bot, hold, 'hold-tower')
		elseif J.IsValid(current) then
			bot.ohaLaneCreepApproachLastOrder = nil
			J.CancelOwnedAction(bot, bot.ohaLaneModeAction)
		end
		return
	end
	local attackTarget = bot:GetAttackTarget()
	if not underPressure and J.HasPendingLaningLastHit(bot) then return end
	if local_mode_laning_generic then
		if campPlan ~= nil and not underPressure and not J.IsFinishingLaningAttack(bot, attackTarget)
			and LaneCamp.Think(bot, campPlan) then bot.ohaLaneCreepApproachLastOrder=nil;return end
		if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'native-lane-return') end
		bot.ohaLaneCreepApproachLastOrder = nil
		local_mode_laning_generic.Think()
		return
	end
	if underPressure then
		if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'yield-pressure') end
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
		bot.ohaLaneModeAction = J.SubmitLaneMove(bot, fallback, 'pressure-fallback')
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
	if hitCreep ~= nil and not moveToCreep and J.IssueLaningAttack(bot, hitCreep, true) then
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
		return
	end
	local together = J.GetLaningTowerJointHit(bot, bot:GetNearbyTowers(1050, false)[1], nInRangeEnemy)
	if together and (moveToCreep or together ~= hitCreep) and J.IssueLaningAttack(bot, together) then
		TraceLaneDecision('joint-tower-hit', together)
		if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'joint-tower-hit') end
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
		bot.ohaLaneCreepApproachLastOrder = nil
		J.HoldLaningAttack(bot, attackTarget)
		return
	end

	local positionSeqBefore = bot.ohaLaneCreepPositionTraceSeq
	local firingPosition = approachStep or (moveToCreep
		and GetRootLaneCreepPosition({hitCreep}, enemyTower, nInRangeEnemy, true, 'lane-last-hit')) or nil
	local firingApproachDeclined = false
	local positionSeq = bot.ohaLaneCreepPositionTraceSeq ~= positionSeqBefore and bot.ohaLaneCreepPositionTraceSeq or nil
	local positionTrace = J.Customize and J.Customize.TraceEngineDispatch and J.Customize.TraceSideLaneExit
	if positionTrace and (moveToCreep or approachStep) then
		require(GetScriptDirectory()..'/FunLib/engine_probe').LaneCreepSelection(J.Customize,bot,'query',hitCreep,approachStep,firingPosition,positionSeq)
	end
	-- A recovering core should enter last-hit range before an optional deny
	-- can pin it behind the next enemy creep. Never walk without a safe point.
	if firingPosition ~= nil and (urgentApproach or J.IsCore(bot)) then
		local function onQualified()
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'safe-core-last-hit') end
			TraceSideTowerApproach('firing-position', firingPosition, enemyTower)
		end
		local issued, decision
		if LaneCreepApproachEnabled('lane-last-hit') then
			issued, decision = IssueQualifiedLaneCreepMove(firingPosition, hitCreep, enemyTower,
				nInRangeEnemy, 'lane-last-hit', onQualified)
		else
			issued = IssueQualifiedSupportMove(firingPosition, 'last-hit-position', nil, onQualified)
		end
		if positionTrace then
			require(GetScriptDirectory()..'/FunLib/engine_probe').LaneCreepSelection(J.Customize,bot,issued and 'issued' or 'declined',hitCreep,approachStep,firingPosition,positionSeq)
		end
		if issued or not LaneCreepApproachEnabled('lane-last-hit') or decision and decision.kind == 'protected' then return end
		firingApproachDeclined = true
	end

	if not hitCreep and TrySideTowerResidentShot(bot:GetNearbyTowers(850, false)[1], nEnemyCreeps, nInRangeEnemy, enemyTower) then return end

	local rangedPosition, ranged = J.GetTowerRangedPrepareStep(bot, bot:GetNearbyTowers(1100, false)[1],
		nEnemyCreeps, nInRangeEnemy, enemyTower)
	if rangedPosition then
		TraceLaneDecision('tower-ranged-step', ranged)
		if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'tower-ranged-step') end
		TraceSideTowerApproach('ranged-position', rangedPosition, enemyTower)
		bot.ohaLaneModeAction = J.SubmitLaneMove(bot, rangedPosition, 'ranged-position')
		return
	end

	local denyCreep, reserveDeny, urgentDeny = J.GetLaningDenyTarget(bot, nAllyCreeps, enemyTower, nInRangeEnemy)
	if urgentDeny and J.IsValid(denyCreep) then
		if J.IssueLaningAttack(bot, denyCreep) then
			TraceLaneDecision('deny-order',denyCreep)
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'deny-now') end
			bot:SetTarget(denyCreep)
			return
		end
		denyCreep = nil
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
		bot.ohaLaneCreepApproachLastOrder = nil
		IssueModeLaneAttack(cover, true)
		return
	end
	if not hitCreep and not denyCreep and not reserveDeny and not convert
        and TryEarlyScreenedSetup(botAssignedLane,nEnemyCreeps,enemyTower,nInRangeEnemy) then return end
	if approachStep ~= nil and not firingApproachDeclined then
		if supportHandoff and J.Customize and J.Customize.TraceEngineDispatch then
			local pos = hitCreep:GetLocation()
			require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot, 'side-support-handoff', 0.75,
				botAssignedLane, hitCreep:GetUnitName(), math.floor(hitCreep:GetHealth()),
				math.floor(pos.x), math.floor(pos.y), math.floor(approachStep.x), math.floor(approachStep.y), botAttackRange)
		end
		local function onQualified()
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'last-hit-approach') end
			TraceSideTowerApproach('last-hit-step', approachStep, enemyTower)
		end
		local issued, decision
		if LaneCreepApproachEnabled('lane-last-hit') then
			issued, decision = IssueQualifiedLaneCreepMove(approachStep, hitCreep, enemyTower,
				nInRangeEnemy, 'lane-last-hit', onQualified)
		else
			issued = IssueQualifiedSupportMove(approachStep, 'last-hit-step', nil, onQualified)
		end
		if issued or not LaneCreepApproachEnabled('lane-last-hit') or decision and decision.kind == 'protected' then return end
		firingApproachDeclined = true
	end
	if not urgentDeny and denyCreep and J.ShouldSaveSideDenySwing
		and J.ShouldSaveSideDenySwing(bot, denyCreep, nEnemyCreeps, enemyTower, nInRangeEnemy) then
		TraceLaneDecision('reserve-gold-over-optional-deny', denyCreep)
		if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'save-last-hit-swing') end
		bot.ohaLaneCreepApproachLastOrder = nil
		J.HoldLaningAttack(bot, attackTarget)
		return
	end
	local camp = campPlan or bot.ohaLaneCamp
	if camp and not convert and (camp.kind == 'pull' or camp.kind == 'probe') and not J.IsFinishingLaningAttack(bot, attackTarget)
		and LaneCamp.Think(bot, camp) then bot.ohaLaneCreepApproachLastOrder=nil;return end
	if convert and not J.IsFinishingLaningAttack(bot, attackTarget) then
		if denyCreep then
			if J.IssueLaningAttack(bot, denyCreep) then
				if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'convert-safe-deny') end
				TraceLaneDecision('side-convert-deny', denyCreep)
				bot:SetTarget(denyCreep)
				return
			end
			denyCreep = nil
		end
		if reserveDeny then
			bot.ohaLaneCreepApproachLastOrder = nil
			J.HoldLaningAttack(bot, attackTarget)
			return
		elseif conversionScreen and IssueLaneTradeShot(conversionScreen, conversionClash, 'side-convert-screen') then
			if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'convert-screen') end
			return
		end
	end
	if not denyCreep and not reserveDeny and not J.IsFinishingLaningAttack(bot, attackTarget) then
		local point, deny = J.GetLaningDenyStep(bot, nAllyCreeps, enemyTower, nInRangeEnemy)
		if point then
			local issued, decision = IssueQualifiedSupportMove(point, 'deny-step', enemyTower, function()
				TraceLaneDecision('deny-step', deny)
				TraceSideTowerApproach('deny-step', point, enemyTower)
				if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'valuable-deny') end
			end)
			if issued or decision and decision.kind == 'protected' then return end
		end
	end
	if not convert and not J.IsFinishingLaningAttack(bot, attackTarget) then
		local target, step, tradeClash = J.GetSideLaneDuoTrade(bot, nInRangeEnemy, enemyTower, botAttackRange)
		if target then
			local issued, decision
			if step then
				issued, decision = IssueQualifiedSupportMove(step, 'side-duo-step', enemyTower, function()
					TraceLaneDecision('side-duo-step', target)
					TraceSideTowerApproach('side-duo-step', step, enemyTower)
				end)
			else
				issued = IssueLaneTradeShot(target, tradeClash, 'side-duo-shot')
			end
			if issued then
				if bot.ohaLaneCamp then LaneCamp.Cancel(bot, 'side-duo-trade') end
				return
			end
			if decision and decision.kind == 'protected' then return end
		end
	end
	if not convert and campPlan ~= nil and campPlan.kind == 'stack' and not J.IsFinishingLaningAttack(bot, attackTarget)
		and LaneCamp.Think(bot, campPlan) then bot.ohaLaneCreepApproachLastOrder=nil;return end

	if not convert and not J.IsFinishingLaningAttack(bot, attackTarget) then
		local finish = J.GetSideLaneFinishTarget(bot, nInRangeEnemy, enemyTower)
		if finish ~= nil then bot.ohaLaneCreepApproachLastOrder = nil; IssueModeLaneAttack(finish, true); return end
	end

	-- Real last hits remain first. Pressure the returning offlaner before an
	-- optional support deny, and only move a short distance with lane cover.
	local pressureObservation=J.Customize and J.Customize.TraceEngineDispatch and J.Customize.TraceSideLaneExit
		and not local_mode_laning_generic and thinkClock and thinkClock>=0 and thinkClock<300
		and (botAssignedLane==LANE_TOP or botAssignedLane==LANE_BOT)
		and {caller='lane-think-pressure',clock=thinkClock,actor=botName,lane=botAssignedLane} or nil
	if not convert and not J.IsCore(bot) and not J.IsFinishingLaningAttack(bot, attackTarget)
		and J.CanSpendLaneTradeTime(bot, enemyTower, nInRangeEnemy, bot:GetSecondsPerAttack(),pressureObservation) then
		local press = J.GetSideLanePressureTarget(bot, nInRangeEnemy, enemyTower, botAttackRange)
		if press ~= nil and IssueLaneTradeShot(press, J.GetVisibleLaneClash(bot), 'side-pressure-shot') then return end
		local step = J.GetSideLanePressureStep(bot, nInRangeEnemy, enemyTower)
		if step ~= nil then
			local issued, decision = IssueQualifiedSupportMove(step, 'side-pressure-step', enemyTower, function()
				TraceLaneDecision('side-pressure-step')
				TraceSideTowerApproach('side-pressure-step', step, enemyTower)
			end)
			if issued or decision and decision.kind == 'protected' then return end
		end
	end
	-- A rejected forward proposal owns no last-hit work. Without a selected
	-- deny, let the existing drag qualifier check its backward alternative.
	if not denyCreep and not reserveDeny and (firingPosition == nil or firingApproachDeclined)
		and J.RunSideLaneCreepDrag(bot, nInRangeEnemy, enemyTower, false, firingApproachDeclined and 'declined-forward' or 'no-forward') then
		bot.ohaLaneCreepApproachLastOrder = nil
		return
	end
	if J.IsValid(denyCreep) and J.IssueLaningAttack(bot, denyCreep) then
		bot:SetTarget(denyCreep)
		return
	end

	if reserveDeny then
		bot.ohaLaneCreepApproachLastOrder = nil
		J.HoldLaningAttack(bot, attackTarget)
		return
	end

	if firingPosition and not firingApproachDeclined then
		local issued, decision = IssueQualifiedLaneCreepMove(firingPosition, hitCreep, enemyTower,
			nInRangeEnemy, 'lane-last-hit', function() TraceSideTowerApproach('firing-position', firingPosition, enemyTower) end)
		if issued or decision and decision.kind == 'protected' then return end
	end

	if J.IsFinishingLaningAttack(bot, attackTarget) then return end
	if not convert and ShootAtLaneClash(nInRangeEnemy, enemyTower, nearbyTower, towerClash) then return end
	local genericObservation=J.Customize and J.Customize.TraceEngineDispatch and J.Customize.TraceSideLaneExit
		and not local_mode_laning_generic and not convert and not nearbyTower
		and thinkClock and thinkClock>=0 and thinkClock<300 and (botAssignedLane==LANE_TOP or botAssignedLane==LANE_BOT)
		and {caller='lane-think-generic',clock=thinkClock,actor=botName,lane=botAssignedLane} or nil
	local tradeHasTime = botAssignedLane == LANE_MID
		or J.CanSpendLaneTradeTime(bot, enemyTower, nInRangeEnemy, bot:GetSecondsPerAttack(),genericObservation)
	local harassTarget = not convert and not nearbyTower and tradeHasTime
		and J.GetLaningHarassTarget(bot, nInRangeEnemy, enemyTower, #bot:GetNearbyLaneCreeps(600, true))
	if harassTarget then
		bot.ohaLaneCreepApproachLastOrder = nil
		IssueModeLaneAttack(harassTarget, true)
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
		local issued, decision = IssueQualifiedLaneCreepMove(prepared, stageCreep, enemyTower,
			nInRangeEnemy, 'lane-setup', function()
				TraceLaneDecision('side-screened-setup', stageCreep)
				if J.Customize and J.Customize.TraceEngineDispatch then
					local target = stageCreep:GetLocation()
					require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot, 'side-screened-dispatch', 0.75,
						botAssignedLane, stageCreep:GetUnitName(), math.floor(stageCreep:GetHealth()),
						math.floor(target.x), math.floor(target.y), math.floor(prepared.x), math.floor(prepared.y), bot:GetAttackRange())
				end
				TraceSideTowerApproach('screened-setup', prepared, enemyTower)
			end)
		if issued or decision and decision.kind == 'protected' then return end
	end
	local setup, setupDecision = GetRootLaneCreepPosition(nEnemyCreeps, enemyTower, nInRangeEnemy, nil, 'lane-setup')
	local target_loc = setup
		or GetLaneFrontLocation(GetTeam(), botAssignedLane, -nLongestAttackRange)
	if TryLaneCreepApproachFallback(setup, setupDecision, botAssignedLane, nEnemyCreeps,
		enemyTower, nInRangeEnemy, target_loc, attackTarget) then return end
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
			bot.ohaLaneModeAction = J.SubmitLaneMove(bot, lateral, 'side-fallback-lateral')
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
			bot.ohaLaneCreepApproachLastOrder = nil
			if bot.ohaLaneModeAction then
				J.CancelOwnedAction(bot, bot.ohaLaneModeAction)
			elseif not J.CurrentActionSubmission(bot) then
				-- Fresh safety veto for an untracked native move. A later Lua
				-- submission has an identity and cannot be mistaken for this move.
				J.IssueOwnedAction(bot, 'lane-native-risk-stop', 'Action_ClearActions', true)
			end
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
					bot.ohaLaneModeAction = J.SubmitLaneMove(bot, candidate, 'tower-reposition')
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
	-- Recheck at the sole final no-resource navigation submission. A preview
	-- cannot certify a later Think, and a refusal cannot fall into legacy Move.
	if not setup and not local_mode_laning_generic and not engineSideCore and J.ShouldDeferOrdinaryLaneNavigation
		and J.ShouldDeferOrdinaryLaneNavigation(bot,botAssignedLane,nEnemyCreeps,'think') then
		local order=bot.ohaLaneModeAction
		if order and order.source=='lane-front-fallback' then J.CancelOwnedAction(bot,order) end
		return
	end
	if GetUnitToLocationDistance(bot, target_loc) > (setup and 30 or 100) then
		TraceSideTowerApproach(setup and 'creep-setup' or 'lane-front-fallback', target_loc, enemyTower)
		bot.ohaLaneModeAction = J.SubmitLaneMove(bot, target_loc, setup and 'creep-setup' or 'lane-front-fallback')
	else
		bot.ohaLaneCreepApproachLastOrder = nil
		J.HoldLaningAttack(bot, attackTarget)
	end
end

-- Omitting this callback lets the engine time lane attacks and denies.
if not engineMid and not engineSideCore then Think = ThinkLane end

function OnEnd()
	if type(J.Customize)=='table' and J.Customize.UnifiedSideLaneController
		and require(GetScriptDirectory()..'/FunLib/side_lane_controller').InScope(J,bot) then return end
	bot.ohaLaneCreepApproachLastOrder = nil
	-- This short-lived wave receipt is not a queued action. Retreat can own
	-- movement briefly; only a newly screened Laning tick may use the receipt.
	bot.ohaLaneContact, bot.ohaLaneFocusOffer, bot.ohaSideLaneYield = nil, nil, nil
	contactShot = nil
	bot.ohaSideLaneReplan = nil
	bot.ohaLaneAdvanceBlockedAt = nil
	laneShot = nil
	if not bot.ohaNativeSideLaneHandoff and bot.ohaCreepDrag then
		bot.ohaCreepDrag = nil
		J.CancelOwnedAction(bot, bot.ohaCreepDragOrder)
        bot.ohaCreepDragOrder = nil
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

-- Lane creep execution callback boundary: observe final callbacks, never add a
-- Think callback to modes that deliberately leave attack timing to the engine.
if J.Customize and J.Customize.TraceLaneCreepExecution == true
	and J.Customize.TraceEngineDispatch == true and J.Customize.TraceSideLaneExit == true then
	local loaded, probe = pcall(require, GetScriptDirectory() .. '/FunLib/lane_creep_execution_trace')
	if loaded then
		local actor = function() return bot end
		GetDesire = probe.Wrap(J.Customize,actor,'Lane.GetDesire',GetDesire)
		Think = probe.Wrap(J.Customize,actor,'Lane.Think',Think)
		OnEnd = probe.Wrap(J.Customize,actor,'Lane.OnEnd',OnEnd)
	end
end
