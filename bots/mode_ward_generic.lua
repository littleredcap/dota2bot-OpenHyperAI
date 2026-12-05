if GetBot():IsInvulnerable() or not GetBot():IsHero() or not string.find(GetBot():GetUnitName(), "hero") or  GetBot():IsIllusion() then
	return
end

local X = {}

local bot = GetBot()
local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local W = require(GetScriptDirectory() ..'/FunLib/aba_ward_utility')
local Customize = require(GetScriptDirectory()..'/Customize/general')
Customize.ThinkLess = Customize.Enable and Customize.ThinkLess or 1

local nObserverWardCastRange = 500
local nSentryWardCastRange = 500

local ObserverWard = nil
local SentryWard = nil

local hTargetSpot = nil
local plantingSentry = false
local fLastWardPlantTime = -math.huge

-- The shared action identity owns cancellation. This describes only one
-- actually submitted Ward segment; observations never extend its budget.
local wardWork = nil
local function WardPilot()
	return Customize.TestSideSupportWardWork==true and J.UsesSideSupportAdvance(bot)
		and J.IsInLaningPhase(bot)
end
local function WardHasRequiredDuty()
	local now = math.max(0, DotaTime())
	return (bot.ohaIdleRecoveryUntil or 0) > now or (bot.ohaOuterTowerHoldUntil or 0) > now
		or WardPilot() and J.GetDefenseTeleportDuty and J.GetDefenseTeleportDuty(bot) ~= nil
end
local function TraceWardWork(stage,plan,reason)
	if not Customize.TraceEngineDispatch then return end
	local function xy(point)return point and string.format('%.3f,%.3f',point.x,point.y) or '-' end
	require(GetScriptDirectory()..'/FunLib/engine_probe').Emit(Customize,bot,'ward-work-'..stage,stage=='query' and 0.7 or 0,
		'reason='..tostring(reason or plan and plan.reason),
		'intent='..xy(plan and plan.goal),'point='..xy(plan and plan.point),
		'castPoint='..xy(plan and plan.castPoint),
		'deadline='..tostring(plan and plan.expires),
		'submission='..tostring(plan and plan.order and plan.order.id or wardWork and wardWork.order.id or '-'))
end
local function WardProtected()
	if bot:IsUsingAbility() or bot:IsCastingAbility() or bot:IsChanneling()
		or bot:HasModifier('modifier_teleporting') or bot:NumQueuedActions()>0 then return true end
	local shot=bot.ohaLaningAttackTarget
	if shot and not shot:IsNull() and not shot:CanBeSeen() then
		-- Preserve only our own already issued pending shot, without asking
		-- for the hidden target's location/HP or extending its original window.
		if bot.ohaLaningAttackOrder and J.CurrentActionSubmission(bot)==bot.ohaLaningAttackOrder
			and (bot.ohaLaningAttackUntil or 0)>GameTime() then return true end
	elseif J.HasPendingLaningLastHit(bot) then return true end
	local target=bot:GetAttackTarget()
	return target and not target:IsNull() and target:CanBeSeen() and J.IsFinishingLaningAttack(bot,target)
end
local function CancelWardWork(reason)
	local old=wardWork
	if not old then return end
	if WardProtected() then return end
	if bot:GetCurrentActionType()==BOT_ACTION_TYPE_MOVE_TO then
		local cancelled=J.CancelOwnedAction(bot,old.order)
		if not cancelled and J.CurrentActionSubmission(bot)==old.order and WardProtected() then return end
	end
	if wardWork==old then wardWork=nil end
	TraceWardWork('release',old,reason)
end
local function QueryWardWork()
	if not WardPilot() then return nil end
	if WardProtected() then return {allow=false,kind='protected',reason='necessary-action'} end
	if WardHasRequiredDuty() then return {allow=false,reason='necessary-duty'} end
	local item=plantingSentry and SentryWard or ObserverWard
	local active=false
	for slot=0,5 do if item and bot:GetItemInSlot(slot)==item then active=true;break end end
	if not hTargetSpot or not hTargetSpot.location or not active or not J.CanCastAbility(item) then
		return {allow=false,reason='ward-task-ended'}
	end
	if plantingSentry and J.HasSentryCoverage(hTargetSpot.location) then return {allow=false,reason='already-covered'} end
	local now,origin,goal=DotaTime(),bot:GetLocation(),hTargetSpot.location
	local distance=GetUnitToLocationDistance(bot,goal)
	local range=plantingSentry and nSentryWardCastRange or nObserverWardCastRange
	if distance>range and now>=-5 and (now<=90 or not J.CanLeaveLane(bot)) then
		return {allow=false,reason='lane-coverage',goal=goal}
	end
	if not X.IsSuitableToWard() or X.IsEnemyCloserToWardLocation(goal) and not J.IsRealInvisible(bot) then
		return {allow=false,reason='ward-eligibility-changed',goal=goal}
	end
	local point=distance<=range and origin or goal
	local old=wardWork
	local keep=distance>range and old and old.item==item and old.sentry==plantingSentry
		and old.goal.x==goal.x and old.goal.y==goal.y and now>=old.started and now<old.expires
		and J.CurrentActionSubmission(bot)==old.order and bot:GetCurrentActionType()==BOT_ACTION_TYPE_MOVE_TO
		and GetUnitToLocationDistance(bot,old.point)>1
	if keep then point=old.point end
	local before=J.CurrentActionSubmission(bot)
	local towers=bot:GetNearbyTowers(1600,true)
	local decision=J.GetSideSupportAdvanceDecision(bot,point,nil,towers and towers[1],distance>range and 'ward-approach' or 'ward-place')
	local result={allow=decision and decision.allow==true,kind=decision and decision.kind,
		reason=decision and decision.reason or 'missing-qualification',goal=goal,
		point=decision and decision.dispatchPoint,item=item,sentry=plantingSentry,now=now,
		origin={x=origin.x,y=origin.y},goalSnapshot={x=goal.x,y=goal.y},before=before,keep=keep and old or nil}
	if result.point then result.pointSnapshot={x=result.point.x,y=result.point.y} end
	local proof=bot.ohaSupportAdvanceLastQualification
	local path=proof and proof.path
	local required=path and path[#path] and path[#path].requiredSeconds
	if type(required)~='number' or required~=required or required<=0 or required>2.5 then
		result.allow=false;result.reason='unknown-ward-budget'
	else result.expires=keep and old.expires or now+required end
	if keep and result.point~=old.point then result.allow=false;result.reason='ward-segment-changed' end
	if J.CurrentActionSubmission(bot)~=before then
		result.allow=false;result.kind='protected';result.reason='submission-changed-during-qualification'
	end
	TraceWardWork('query',result)
	return result
end
local function FreshWardPlan()
	local plan=QueryWardWork()
	if plan and not plan.allow then
		if plan.kind~='protected' then CancelWardWork(plan.reason) end
		return nil
	end
	return plan
end
local function WardPlanFresh(plan)
	if not plan or DotaTime()~=plan.now or WardProtected() or WardHasRequiredDuty() or bot:GetActiveMode()~=BOT_MODE_WARD
		or J.CurrentActionSubmission(bot)~=plan.before or not hTargetSpot then return false end
	local here,goal=bot:GetLocation(),hTargetSpot.location
	return here.x==plan.origin.x and here.y==plan.origin.y
		and goal.x==plan.goalSnapshot.x and goal.y==plan.goalSnapshot.y
		and plan.point.x==plan.pointSnapshot.x and plan.point.y==plan.pointSnapshot.y
		and J.CurrentActionSubmission(bot)==plan.before and bot:GetActiveMode()==BOT_MODE_WARD
end
local function IssueWardMove()
	if not WardPilot() then bot:Action_MoveToLocation(hTargetSpot.location);return end
	local plan=FreshWardPlan()
	if not WardPlanFresh(plan) then return end
	if plan.keep then TraceWardWork('keep',plan);return end
	local order=J.IssueOwnedAction(bot,'ward-approach','Action_MoveToLocation',plan.point)
	if not order then return end
	wardWork={order=order,item=plan.item,sentry=plan.sentry,point=plan.point,
		goal={x=plan.goal.x,y=plan.goal.y},started=plan.now,expires=plan.expires}
	plan.order=order
	TraceWardWork('order',plan)
end
local function IssueWardSpell(method,item,point)
	if not WardPilot() then bot[method](bot,item,point);return true end
	local plan=FreshWardPlan()
	if not WardPlanFresh(plan) or item~=plan.item then return false end
	local range=plantingSentry and nSentryWardCastRange or nObserverWardCastRange
	if GetUnitToLocationDistance(bot,hTargetSpot.location)>range then return false end
	if method=='Action_UseAbilityOnLocation' and GetUnitToLocationDistance(bot,point)>range then return false end
	local order=J.IssueOwnedAction(bot,'ward-place',method,item,point)
	if not order then return false end
	wardWork=nil
	plan.order=order
	if method=='Action_UseAbilityOnLocation' then plan.castPoint=point end
	TraceWardWork('place',plan)
	return true
end

function OnEnd()
	CancelWardWork('mode-ended')
end

function GetDesire()
	if type(J.Customize)=='table' and J.Customize.UnifiedSideLaneController then
		local bid=require(GetScriptDirectory()..'/FunLib/side_lane_controller').OptionalBid(J,bot,BOT_MODE_WARD)
		if bid~=nil then return bid end
	end
	if WardHasRequiredDuty() then return BOT_MODE_DESIRE_NONE end
	if J.GetPosition(bot) <= 3 then return false end
	-- local cacheKey = 'GetWardDesire'..tostring(bot:GetPlayerID())
	-- local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.6 * (1 + Customize.ThinkLess))
	-- if DotaTime() > 30 and cachedVar ~= nil then return cachedVar end
	local res = GetDesireHelper()
	local plan=QueryWardWork()
	if plan and not plan.allow and plan.kind~='protected' then return BOT_MODE_DESIRE_NONE end
	-- J.Utils.SetCachedVars(cacheKey, res)
	return RemapValClamped(J.GetHP(bot) * res, 0, 1, BOT_MODE_DESIRE_NONE, res)
end
function GetDesireHelper()
    hTargetSpot, plantingSentry = nil, false
    if not X.IsSuitableToWard() then
        return BOT_MODE_DESIRE_NONE
    end

	-- 如果在打高地 就别撤退去干别的
	if J.Utils.IsTeamPushingSecondTierOrHighGround(bot) then
		return BOT_MODE_DESIRE_NONE
	end
	local enemiesAtAncient = J.Utils.CountEnemyHeroesNear(GetAncient(GetTeam()):GetLocation(), 3200)
    if enemiesAtAncient >= 1 then
        return BOT_MODE_DESIRE_NONE
    end

    local now = DotaTime()
    local stayInLane = now >= -5 and J.IsInLaningPhase(bot) and (now <= 90 or not J.CanLeaveLane(bot))
    ObserverWard = nil
    for i = 0, 5 do
        local hItem = bot:GetItemInSlot(i)
        if hItem then
            local sItemName = hItem:GetName()
            if sItemName == 'item_ward_observer' or sItemName == 'item_ward_dispenser' then
                ObserverWard = hItem
				break
            end
        end
    end

    -- Observer
    if J.CanCastAbility(ObserverWard) then
        local hAvailabeObserverWardSpots = W.GetAvailabeObserverWardSpots(bot)
        hTargetSpot = W.GetClosestObserverWardSpot(bot, hAvailabeObserverWardSpots)
		if hTargetSpot and (not stayInLane or GetUnitToLocationDistance(bot, hTargetSpot.location) <= nObserverWardCastRange)
			and (not X.IsEnemyCloserToWardLocation(hTargetSpot.location) or J.IsRealInvisible(bot)) then
			if DotaTime() < 0 and DotaTime() > (J.IsModeTurbo() and -45 or -60) then
				return BOT_MODE_DESIRE_ABSOLUTE
			end

			if DotaTime() > fLastWardPlantTime + 1.0 then
				if GetUnitToLocationDistance(bot, hTargetSpot.location) <= 3200 then
					return BOT_MODE_DESIRE_VERYHIGH
				end
			end
		end
    end

	SentryWard = nil
	for i = 0, 5 do
        local hItem = bot:GetItemInSlot(i)
        if hItem then
            local sItemName = hItem:GetName()
            if (sItemName == 'item_ward_sentry' or sItemName == 'item_ward_dispenser')
                and J.Item.GetSentryCharges(hItem) > 0 then
                SentryWard = hItem
				break
            end
        end
    end

    -- Sentry
    if J.CanCastAbility(SentryWard) then
        local hPossibleSentryWardSpots = W.GetPossibleSentryWardSpots(bot)
        hTargetSpot = W.GetClosestSentryWardSpot(bot, hPossibleSentryWardSpots)
		if hTargetSpot and (not stayInLane or GetUnitToLocationDistance(bot, hTargetSpot.location) <= nSentryWardCastRange)
			and not J.HasSentryCoverage(hTargetSpot.location)
			and (not X.IsEnemyCloserToWardLocation(hTargetSpot.location) or J.IsRealInvisible(bot)) then
			if DotaTime() > fLastWardPlantTime + 1.0 then
				if GetUnitToLocationDistance(bot, hTargetSpot.location) <= 3200 then
					plantingSentry = true
					return BOT_MODE_DESIRE_VERYHIGH
				end
			end
		end
    end

	hTargetSpot = nil
	return BOT_MODE_DESIRE_NONE
end

function Think()
	if type(J.Customize)=='table' and J.Customize.UnifiedSideLaneController
		and require(GetScriptDirectory()..'/FunLib/side_lane_controller').OptionalThink(J,bot,BOT_MODE_WARD) then return end
	if J.CanNotUseAction(bot) then return end
	if WardPilot() then
		if bot:GetActiveMode()~=BOT_MODE_WARD then CancelWardWork('mode-changed');return end
		local plan=QueryWardWork()
		if not plan or not plan.allow then
			if not plan or plan.kind~='protected' then CancelWardWork(plan and plan.reason or 'ward-task-ended') end
			return
		end
		if wardWork and not plan.keep then CancelWardWork('segment-ended-or-task-changed') end
	end
	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "ward") then return end
	if hTargetSpot then
		if not plantingSentry and ObserverWard and J.CanCastAbility(ObserverWard) then
			if GetUnitToLocationDistance(bot, hTargetSpot.location) <= nObserverWardCastRange then
				if ObserverWard:GetName() == 'item_ward_observer' then
					if not IssueWardSpell('Action_UseAbilityOnLocation',ObserverWard,hTargetSpot.location) then return end
				else
					if ObserverWard:GetToggleState() == false then
						IssueWardSpell('Action_UseAbilityOnEntity',ObserverWard,bot)
						return
					else
						if not IssueWardSpell('Action_UseAbilityOnLocation',ObserverWard,hTargetSpot.location) then return end
					end
				end

				hTargetSpot.plant_time_obs = DotaTime()
				return
			else
                if bot.ohaWardTravelShot and J.HasPendingLaningLastHit(bot) then return end
                if DotaTime() >= (bot.ohaNextWardTravelShot or 0) then
                    local target, impact = J.GetWardTravelLastHit(bot)
                    if target then
                        if not J.IssueLaningAttack(bot, target) then return end
                        bot.ohaWardTravelShot = target
                        bot.ohaNextWardTravelShot = DotaTime() + 5
                        if Customize.TraceEngineDispatch then
                            local point = target:GetLocation()
                            require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(Customize, bot, 'ward-lane-shot', 0,
                                target:GetUnitName(), math.floor(point.x), math.floor(point.y), string.format('%.2f', impact),
                                math.floor(hTargetSpot.location.x), math.floor(hTargetSpot.location.y))
                        end
                        return
                    end
                end
                if bot.ohaWardTravelShot and Customize.TraceEngineDispatch then
                    require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(Customize, bot, 'ward-lane-resume', 0,
                        math.floor(hTargetSpot.location.x), math.floor(hTargetSpot.location.y))
                end
                bot.ohaWardTravelShot = nil
				IssueWardMove()
				return
			end
		end

		if plantingSentry and SentryWard and J.CanCastAbility(SentryWard) then
			if J.HasSentryCoverage(hTargetSpot.location) then
				hTargetSpot = nil
				return
			end
			if GetUnitToLocationDistance(bot, hTargetSpot.location) <= nSentryWardCastRange then
				local fLength = 0
				if W.IsOtherWardClose(hTargetSpot.location, 'npc_dota_observer_wards', 300, true, false) then
					fLength = 30
				end

				if SentryWard:GetName() == 'item_ward_dispenser' and SentryWard:GetToggleState() then
					IssueWardSpell('Action_UseAbilityOnEntity',SentryWard,bot)
					return
				end

				local location = hTargetSpot.location + RandomVector(fLength)
				if not IssueWardSpell('Action_UseAbilityOnLocation',SentryWard,location) then return end
				J.RecordSentryOrder(bot, location)
				hTargetSpot.plant_time_sentry = DotaTime()
				return
			else
				IssueWardMove()
				return
			end
		end
	end
end

function X.IsSuitableToWard()
	local nEnemyHeroes = bot:GetNearbyHeroes(1200, true, BOT_MODE_NONE)

	local botActiveMode = bot:GetActiveMode()
    local botActiveModeDesire = bot:GetActiveModeDesire()

	if (J.IsRetreating(bot) and botActiveModeDesire > 0.75)
	or (botActiveMode == BOT_MODE_RUNE and DotaTime() > 0)
	or (botActiveMode == BOT_MODE_DEFEND_ALLY)
	or (nEnemyHeroes ~= nil and #nEnemyHeroes >= 1 and X.IsIBecameTheTarget(nEnemyHeroes))
    or J.IsDefending(bot)
	or J.IsGoingOnSomeone(bot)
	or bot:WasRecentlyDamagedByAnyHero(5.0)
	then
		return false
	end

	return true
end

function X.IsIBecameTheTarget(unitList)
	for _, unit in pairs(unitList) do
		if J.IsValid(unit)
        and not J.IsSuspiciousIllusion(unit)
		and unit:GetAttackTarget() == bot
		then
			return true
		end
	end

	return false
end

function X.IsEnemyCloserToWardLocation(vLocation)
	for _, id in pairs(GetTeamPlayers(GetOpposingTeam())) do
		if IsHeroAlive(id) then
			local info = GetHeroLastSeenInfo(id)
			if info ~= nil then
				local dInfo = info[1]
				if  dInfo ~= nil
				and dInfo.time_since_seen < 3.0
				and J.GetDistance(dInfo.location, vLocation) < GetUnitToLocationDistance(bot, vLocation)
				then
					local nAllyHeroes = J.GetAlliesNearLoc(vLocation, 1200)
					local nEnemyHeroes = J.GetEnemiesNearLoc(vLocation, 1200)
					if #nEnemyHeroes > #nAllyHeroes then
						return true
					end
				end
			end
		end
	end

	return false
end
