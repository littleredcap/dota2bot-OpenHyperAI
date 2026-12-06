local X = {}
local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Opening = require(GetScriptDirectory()..'/FunLib/opening_rune')
local TeamRune = J.Customize and J.Customize.UnifiedSideLaneController
    and require(GetScriptDirectory()..'/FunLib/team_rune_task') or {}
local Customize = require(GetScriptDirectory()..'/Customize/general')
Customize.ThinkLess = Customize.Enable and Customize.ThinkLess or 1

local bot = GetBot()

local minute = 0
local second = 0

local bBottle = false

local nRuneList = {
	RUNE_BOUNTY_1,
	RUNE_BOUNTY_2,
	RUNE_POWERUP_1,
	RUNE_POWERUP_2,
}

local botHP, botMP, botPos, botActiveMode, botActiveModeDesire, botAssignedLane
local nAllyHeroes, nEnemyHeroes

local nHumanClaimedRuneTime = {}

local function IsHumanClaimingRune(nRune)
	local vRuneLoc = GetRuneSpawnLocation(nRune)
	if nHumanClaimedRuneTime[nRune] and GameTime() - nHumanClaimedRuneTime[nRune] < 5 then
		return true
	end
	for i = 1, #GetTeamPlayers(GetTeam()) do
		local member = GetTeamMember(i)
		if member ~= nil and member:IsAlive() and not member:IsBot() then
			if GetUnitToLocationDistance(member, vRuneLoc) < 2000 then
				nHumanClaimedRuneTime[nRune] = GameTime()
				return true
			end
			local ping = member:GetMostRecentPing()
			if ping ~= nil and ping.normal_ping
			and J.GetDistance(ping.location, vRuneLoc) < 800
			and GameTime() - ping.time < 5 then
				nHumanClaimedRuneTime[nRune] = GameTime()
				return true
			end
		end
	end
	return false
end

-- Wisdom rune state
local radiantWRLocation = Vector(-7948.152344, 768.207825, 256.000000)
local direWRLocation = Vector(8029.234375, -1125.811768, 256.000000)
local wisdomRuneSpots = { [TEAM_RADIANT] = radiantWRLocation, [TEAM_DIRE] = direWRLocation }
local nShrineOfWisdomTime = 0
local nShrineOfWisdomTeam = TEAM_RADIANT
local pursueWisdom, issuedBountySpot = false, nil
local BountyPickup = require(GetScriptDirectory() .. '/FunLib/bounty_pickup')
local bountyPickupState = {}
local bountyApproach
local issuedRiverMove = false
local bountyOrder, riverOrder, wisdomOrder

local function IsBountySpot(rune)
	return type(rune) == 'number' and (rune == RUNE_BOUNTY_1 or rune == RUNE_BOUNTY_2)
end

local bountyInterval = GetGameMode() == GAMEMODE_TURBO and 180 or 240
local bountyPreparationWindow = 25

local function BountySpawnApproaching(now)
	return now >= bountyInterval - bountyPreparationWindow and now % bountyInterval >= bountyInterval - bountyPreparationWindow
end

local function BountyJustSpawned(now)
	return now >= bountyInterval and now % bountyInterval <= 12
end

local function BountyScoutRange(member)
	return math.min(2300, member:GetCurrentMovementSpeed() * 8)
end

local function CanPrepareBounty(member, spot, distance, now)
	if not BountySpawnApproaching(now) or distance > 5200 then return false end
	local remaining = bountyInterval - now % bountyInterval
	local travel = math.max(0, distance - 140) * 1.12 / math.max(1, member:GetCurrentMovementSpeed())
	local trip = member.ohaBountyTask
	return travel <= remaining + 1.25 and (travel + 4.5 >= remaining
		or trip and trip.spot == spot and trip.expires > now)
end

local function CanTakeRuneTrip(member, point, localResource)
	return not J.CanTakePostFightTrip or J.CanTakePostFightTrip(member, point, false, localResource)
end

-- One read-only work boundary for assignment, bidding and final dispatch.
-- A bot that must finish its current creep shot cannot reserve a rune from
-- another collector. Human reservations and the opening have other owners.
local function HasProtectedLaneShot(member)
	if not member:IsBot() then return false end
	if J.HasPendingLaningLastHit(member) then return true end
	if not J.IsInLaningPhase(member) then return false end
	if member.ohaNativeSideLaneHandoff then
		local native=require(GetScriptDirectory() .. '/FunLib/native_side_lane_handoff')
		if native.OwnsShot(member) or native.ProtectsWindup(member) then return true end
	end
	local target=member:GetAttackTarget()
	return J.IsValid(target) and target:IsCreep() and J.IsFinishingLaningAttack(member,target)
end

local function IsMidPowerRuneWindow()
	return DotaTime() >= 6 * 60 - 6 and botPos == 2 and botAssignedLane == LANE_MID and J.IsInLaningPhase(bot)
end

local function IsInIdleRecovery(member, now)
	return (member.ohaIdleRecoveryUntil or 0) > math.max(0, now)
end

local function CannotWalkToBounty(member, distance)
	return distance > 150 and ((member.IsRooted and member:IsRooted()) or member:HasModifier('modifier_teleporting'))
end

local function MustStayForObjective()
	local ancient = GetAncient(GetTeam())
	return IsInIdleRecovery(bot, DotaTime())
		or (J.GetDefenseTeleportDuty and J.GetDefenseTeleportDuty(bot))
		or (bot.ohaOuterTowerHoldUntil or 0) > math.max(0, DotaTime())
		or J.Utils.IsTeamPushingSecondTierOrHighGround(bot)
		or (ancient ~= nil and J.Utils.CountEnemyHeroesNear(ancient:GetLocation(), 3200) > 0)
end

local function CancelBountyMove(keepTrip)
	if issuedBountySpot ~= nil then
		BountyPickup.Suspend(bountyPickupState[issuedBountySpot], DotaTime())
	end
	if issuedBountySpot ~= nil then J.CancelOwnedAction(bot, bountyOrder) end
	bountyOrder = nil
	issuedBountySpot = nil
	bountyApproach = nil
	if keepTrip and bot.ohaBountyTask then
		bot.ohaBountyTask.interrupted = true
	elseif not keepTrip then
		bot.ohaBountyTask = nil
	end
end

-- A live rune is not evidence that the route to it is still working.
local function IsBountyApproachStalled(spot, now)
	local sample = bountyApproach
	if not sample or sample.spot ~= spot or now < sample.last or now - sample.last > 2
		or GetUnitToLocationDistance(bot, sample.origin) >= 100 then
		bountyApproach = {spot=spot, since=now, last=now, origin=bot:GetLocation()}
		return false
	end
	sample.last = now
	if now - sample.since < 4.5 then return false end
	bot.ohaBlockedBountyRoute = {spot=spot, expires=now + 12}
	if J.Customize and J.Customize.TraceLaneDecisions then
		print('[OHA bounty route-stalled]', now, bot:GetPlayerID(), spot, now - sample.since)
	end
	return true
end

local function CancelRiverMove()
	if issuedRiverMove then J.CancelOwnedAction(bot, riverOrder) end
	riverOrder = nil
	issuedRiverMove = false
end

local function CancelWisdomMove()
	if bot.ohaWisdomMoveUntil and not bot:IsChanneling() and not J.CanNotUseAction(bot) then
		J.CancelOwnedAction(bot, wisdomOrder)
	end
	wisdomOrder = nil
	bot.ohaWisdomMoveUntil = nil
end

--------------------------------------------------------------------
-- GetDesire  (reference structure, with local additions)
--------------------------------------------------------------------
function GetDesire()
	pursueWisdom = false
	if TeamRune.Enabled and TeamRune.Enabled(J) then
		local task=TeamRune.Resolve(J,bot,nil,true)
		if DotaTime()<0 then return TeamRune.Bid(task) end
		local bid=require(GetScriptDirectory()..'/FunLib/side_lane_controller').OptionalBid(J,bot,BOT_MODE_RUNE)
		if bid~=nil then return bid end
		if task then return TeamRune.Bid(task) end
		-- Both starting river bounties belong to the opening resolver. The
		-- ordinary power/water fallback must not create a second collector.
		if DotaTime()<=45 then return BOT_MODE_DESIRE_NONE end
	end
	if type(J.Customize)=='table' and J.Customize.UnifiedSideLaneController then
		local bid=require(GetScriptDirectory()..'/FunLib/side_lane_controller').OptionalBid(J,bot,BOT_MODE_RUNE)
		if bid~=nil then return bid end
	end
	X.InitRune()
	pursueWisdom = false

	bBottle = bot:FindItemSlot('item_bottle') >= 0
	botHP = J.GetHP(bot)
	botMP = J.GetMP(bot)
	botPos = J.GetPosition(bot)
	botActiveMode = bot:GetActiveMode()
	botActiveModeDesire = bot:GetActiveModeDesire()
	botAssignedLane = bot:GetAssignedLane()
	nAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
	nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

	-- Drop rune desire when outnumbered or taking damage so attack/retreat can take over.
	-- This prevents bots from walking into 5-man ambushes at rune spots.
	if #nEnemyHeroes > 0 then
		if #nEnemyHeroes > math.max(1, #nAllyHeroes) then
			return BOT_MODE_DESIRE_NONE
		end
		if bot:WasRecentlyDamagedByAnyHero(2.0) and botHP < 0.7 then
			return BOT_MODE_DESIRE_NONE
		end
	end

	if DotaTime() >= 0 and MustStayForObjective() then return BOT_MODE_DESIRE_NONE end
	if Opening.Target(bot) then return 0.93 end
	if DotaTime() < 0 then return BOT_MODE_DESIRE_NONE end
	if HasProtectedLaneShot(bot) then return BOT_MODE_DESIRE_NONE end

	-- Wisdom Rune
	if bot:GetLevel() < 30 then
		nShrineOfWisdomTime = X.GetCurrentWisdomTime()
		X.UpdateWisdom()

		if  DotaTime() >= 7 * 60
		and not J.IsMeepoClone(bot)
		and not bot:HasModifier('modifier_arc_warden_tempest_double')
		and bot.rune and bot.rune.wisdom and bot.rune.wisdom[nShrineOfWisdomTime]
		then
			local wisdom = bot.rune.wisdom[nShrineOfWisdomTime]

			if DotaTime() < wisdom.time + 3.5 and bot.rune.location
				and CanTakeRuneTrip(bot, bot.rune.location) then
				if not bot:WasRecentlyDamagedByAnyHero(3.0) then
					pursueWisdom = true
					return BOT_MODE_DESIRE_ABSOLUTE
				end
			end

			nShrineOfWisdomTeam = X.GetShrineOfWisdomTeam()
			if nShrineOfWisdomTeam then
				local bChecked  = wisdom.spot[nShrineOfWisdomTeam].status
				local vLocation = wisdom.spot[nShrineOfWisdomTeam].location
				if bChecked == false then
					local collector, desire = X.GetWisdomAlly(vLocation)
					if collector == bot then
						pursueWisdom = true
						return desire
					end
				end
			end
		end
	end

	-- All ordinary river/jungle runes belong to the same team resolver in the
	-- pilot. Wisdom's existing expert above remains separate. No second river
	-- collector may bypass a missing or deferred team assignment.
	if TeamRune.Enabled and TeamRune.Enabled(J) and TeamRune.OrdinaryRunes then return BOT_MODE_DESIRE_NONE end

	local midRuneWindow = botPos == 2 and botAssignedLane == LANE_MID and DotaTime() >= 113 and DotaTime() < 6 * 60
	local midPowerRuneWindow = IsMidPowerRuneWindow()

	-- Core rune logic using bot.rune state (reference pattern)
	if bot.rune and bot.rune.normal then
		local nProximityRadius = 1600
		local rune = bot.rune.normal

		rune.location, rune.distance, rune.prepare, rune.quickPickup = X.GetBestRune()

		if rune.location ~= -1 then
			if DotaTime() > -10 and bot:GetCurrentActionType() == BOT_ACTION_TYPE_IDLE
				and not midRuneWindow and not midPowerRuneWindow and not IsBountySpot(rune.location) then return BOT_MODE_DESIRE_NONE end
			rune.type = GetRuneType(rune.location)
			rune.status = GetRuneStatus(rune.location)

			local vRuneLocation = GetRuneSpawnLocation(rune.location)

			-- Defer to human players nearby (local addition)
			if rune.distance < 1200 then
				for _, ally in pairs(nAllyHeroes) do
					if ally ~= nil and not ally:IsBot() and GetUnitToLocationDistance(ally, vRuneLocation) < 2000 then
						return BOT_MODE_DESIRE_NONE
					end
				end
			end

			if IsBountySpot(rune.location) then
				local now = DotaTime()
				local trip = bot.ohaBountyTask
				if rune.quickPickup then return 0.86 end
				if rune.status == RUNE_STATUS_AVAILABLE and rune.distance <= 375 and botHP >= 0.55
					and #nEnemyHeroes == 0 and not HasProtectedLaneShot(bot) then return 0.86 end
				if rune.status == RUNE_STATUS_AVAILABLE and trip and trip.spot == rune.location and trip.expires > now
					and not HasProtectedLaneShot(bot) then return 0.81 end
				if not J.IsCore(bot) and botHP >= 0.68 and #nEnemyHeroes == 0
					and #bot:GetNearbyLaneCreeps(850, true) == 0 then
					-- The roster assignment has already checked the route and
					-- lane obligations. Use a nearby support before the rune is lost.
					if rune.status == RUNE_STATUS_AVAILABLE and rune.distance <= 1050 then return 0.78 end
					if rune.status ~= RUNE_STATUS_AVAILABLE and rune.distance <= BountyScoutRange(bot)
						and (BountySpawnApproaching(now) or BountyJustSpawned(now)) then
						local preparing = rune.prepare and trip and trip.spot == rune.location and trip.expires > now
						return preparing and 0.76 or 0.70
					end
				end
				if rune.prepare and botHP >= 0.68 and not HasProtectedLaneShot(bot) then return 0.76 end
				local priority = rune.status == RUNE_STATUS_AVAILABLE and BOT_MODE_DESIRE_HIGH or BOT_MODE_DESIRE_MODERATE
				return X.GetScaledDesire(priority, rune.distance, 3000)
			else
				-- Power rune / water rune
				if (midRuneWindow or midPowerRuneWindow) and rune.distance > 150
					and (rune.type == RUNE_WATER or rune.status ~= RUNE_STATUS_AVAILABLE or rune.distance > 650) then
					local creeps = bot:GetNearbyLaneCreeps(math.min(1600, bot:GetAttackRange() + 300), true)
					local hit, approach, reserve = J.GetLaningLastHitTarget(bot, creeps,
						bot:GetNearbyTowers(1200, true)[1], J.GetLaningAttackDamage(bot), nEnemyHeroes)
					if reserve or (hit ~= nil and not approach) then return BOT_MODE_DESIRE_NONE end
					if not bBottle and botHP >= 0.75 and botMP >= 0.6 and rune.distance > 650 and #creeps > 0 then
						return BOT_MODE_DESIRE_NONE
					end
				end
				if rune.status == RUNE_STATUS_AVAILABLE then
					if X.IsEnemyPickRune(rune.location) then return BOT_MODE_DESIRE_NONE end
					if midPowerRuneWindow and rune.type ~= RUNE_WATER then
						return X.GetScaledDesire(0.88, rune.distance, 1800)
					end

					local nRuneType = rune.type
					-- Water rune support (local addition)
					if nRuneType == RUNE_WATER and (bBottle or botHP < 0.6 or botMP < 0.5) then
						return X.GetScaledDesire(BOT_MODE_DESIRE_HIGH, rune.distance, 3200)
					elseif nRuneType == RUNE_WATER and not bBottle then
						return X.GetScaledDesire(BOT_MODE_DESIRE_MODERATE, rune.distance, nProximityRadius)
					end

					if bBottle or (not J.IsEarlyGame() and botPos <= 3) then
						return X.GetScaledDesire(BOT_MODE_DESIRE_HIGH, rune.distance, nProximityRadius * 2.5)
					else
						return X.GetScaledDesire(BOT_MODE_DESIRE_MODERATE, rune.distance, nProximityRadius * 2.5)
					end
				elseif rune.status == RUNE_STATUS_UNKNOWN and DotaTime() > 113 then
					if bBottle or (not J.IsEarlyGame() and botPos <= 3) then
						return X.GetScaledDesire(BOT_MODE_DESIRE_HIGH, rune.distance, nProximityRadius * 2.5)
					else
						return X.GetScaledDesire(BOT_MODE_DESIRE_MODERATE, rune.distance, nProximityRadius)
					end
				elseif rune.status == RUNE_STATUS_MISSING and DotaTime() > 60 and (minute % 2 == 1 and second > 53) then
					return X.GetScaledDesire(BOT_MODE_DESIRE_MODERATE, rune.distance, nProximityRadius)
				elseif rune.status == RUNE_STATUS_UNKNOWN and X.IsTeamMustSaveRune(rune.location) and DotaTime() > 113 and rune.distance <= nProximityRadius * 2 then
					return X.GetScaledDesire(BOT_MODE_DESIRE_MODERATE, rune.distance, nProximityRadius * 2)
				end
			end
		end
	end

	return BOT_MODE_DESIRE_NONE
end

--------------------------------------------------------------------
-- OnStart / OnEnd
--------------------------------------------------------------------
local Bottle = nil
function OnStart()
	local nSlot = bot:FindItemSlot('item_bottle')
	if bot:GetItemSlotType(nSlot) == ITEM_SLOT_TYPE_MAIN then
		Bottle = bot:GetItemInSlot(nSlot)
	end
end

function OnEnd()
	Bottle = nil
	if TeamRune.Enabled and TeamRune.Enabled(J) then TeamRune.Release(J,bot) end
	CancelBountyMove(true)
	CancelRiverMove()
	CancelWisdomMove()
end

--------------------------------------------------------------------
-- Think  (reference structure)
--------------------------------------------------------------------
function Think()
	if type(J.Customize)=='table' and J.Customize.UnifiedSideLaneController
		and require(GetScriptDirectory()..'/FunLib/side_lane_controller').OptionalThink(J,bot,BOT_MODE_RUNE) then return end
	if TeamRune.Enabled and TeamRune.Enabled(J) then
		if TeamRune.Think(J,bot) then return end
		if TeamRune.OrdinaryRunes and not pursueWisdom then return end
	end
	local now = DotaTime()
	if J.CanNotUseAction(bot, now < 0) then return end
	if now>=0 and HasProtectedLaneShot(bot) then return end
	if DotaTime() >= 0 and MustStayForObjective() then
		CancelBountyMove()
		CancelRiverMove()
		CancelWisdomMove()
		return
	end
	local openingBefore = J.CurrentActionSubmission(bot)
	local openingRune, openingLocation = Opening.Target(bot)
	if openingRune then
		if now >= 0 then
			if bot:GetCurrentActionType() ~= BOT_ACTION_TYPE_PICK_UP_RUNE or issuedBountySpot ~= openingRune then
				bountyOrder = J.IssueOwnedAction(bot, 'bounty', 'Action_PickUpRune', openingRune)
			end
			issuedBountySpot = openingRune
		elseif Opening.Walk(bot, openingRune, openingLocation) then
            local current = J.CurrentActionSubmission(bot)
            if current ~= openingBefore then bountyOrder = current end
			issuedBountySpot = openingRune
		end
		return
	end
	if now < 0 then
		CancelBountyMove()
		return
	end
	local picking = bot:GetCurrentActionType() == BOT_ACTION_TYPE_PICK_UP_RUNE
	if pursueWisdom or not (bot.rune and bot.rune.normal and IsBountySpot(bot.rune.normal.location)) then
		if issuedBountySpot ~= nil then CancelBountyMove(); picking = false end
	end
	if pursueWisdom or (bot.rune and bot.rune.normal and IsBountySpot(bot.rune.normal.location)) then
		CancelRiverMove()
	end
	if picking and issuedBountySpot == nil
		and not (bot.rune and bot.rune.normal and IsBountySpot(bot.rune.normal.location)) then return end

	-- Wisdom Rune
	if pursueWisdom and nShrineOfWisdomTeam and DotaTime() >= 7 * 60
	and bot.rune and bot.rune.wisdom and bot.rune.wisdom[nShrineOfWisdomTime]
	then
		local wisdom = bot.rune.wisdom[nShrineOfWisdomTime]
		if wisdom then
			local vLocation = wisdom.spot[nShrineOfWisdomTeam].location
			if not CanTakeRuneTrip(bot, vLocation)
				or (bot.ohaIdleReplanUntil or 0) > now and GetUnitToLocationDistance(bot, vLocation) > 250 then
				CancelWisdomMove()
				return
			end
			local nInRangeEnemy = J.GetEnemiesNearLoc(vLocation, 1600)

			if wisdom.spot[nShrineOfWisdomTeam].status == false then
				if X.GetWisdomAlly(vLocation) ~= bot then
					CancelWisdomMove()
					return
				end
				for _, enemyHero in pairs(nInRangeEnemy) do
					if J.IsValidHero(enemyHero)
					and ((not enemyHero:IsBot())
						or (GetUnitToLocationDistance(enemyHero, vLocation) + 400 < GetUnitToLocationDistance(bot, vLocation)))
					then
						CancelWisdomMove()
						return
					end
				end

				if GetUnitToLocationDistance(bot, vLocation) < 250 then
					if wisdom.spot[nShrineOfWisdomTeam].status == false then
						wisdom.time = DotaTime()
					end
					wisdom.spot[nShrineOfWisdomTeam].status = true
				end

				wisdomOrder = J.IssueOwnedAction(bot, 'wisdom', 'Action_MoveToLocation', vLocation)
                if not wisdomOrder then return end
				bot.rune.location = vLocation
				bot.ohaWisdomMoveUntil = DotaTime() + 2
				return
			else
				nInRangeEnemy = J.GetEnemiesNearLoc(vLocation, 300)
				if GetUnitToLocationDistance(bot, vLocation) < 300 and #nInRangeEnemy > 0 then
					wisdom.spot[nShrineOfWisdomTeam].status = false
					wisdom.time = DotaTime()
				end
			end

			if DotaTime() < wisdom.time + 3.5 then
				J.CancelOwnedAction(bot, wisdomOrder, false)
				return
			end
		end
	end

	-- Post-horn rune pickup (reference pattern using bot.rune state)
	if bot.rune and bot.rune.normal then
		local rune = bot.rune.normal
		if IsBountySpot(rune.location) then
			local assigned, distance, prepare, quickPickup = X.GetBountyAssignment()
			if not assigned then CancelBountyMove(); return end
			if issuedBountySpot ~= nil and issuedBountySpot ~= assigned then CancelBountyMove(); picking = false end
			rune.location, rune.distance = assigned, distance
			local location = GetRuneSpawnLocation(assigned)
			local status = GetRuneStatus(assigned)
			if J.Customize and J.Customize.TraceLaneDecisions and (issuedBountySpot ~= assigned
				or bot.ohaLastBountyStatus ~= status) then
				print('[OHA bounty]', now, bot:GetPlayerID(), assigned, status, math.floor(distance), location.x, location.y,
					quickPickup and 'local-collect' or status == RUNE_STATUS_AVAILABLE and 'collect'
						or prepare and 'prepare' or 'scout')
				bot.ohaLastBountyStatus = status
			end
			local trip = bot.ohaBountyTask
			if trip == nil or trip.spot ~= assigned or trip.expires <= now then
				trip = {spot=assigned, expires=now + 3 + distance / math.max(1, bot:GetCurrentMovementSpeed()) * 1.35}
				bot.ohaBountyTask = trip
			end
			if status ~= RUNE_STATUS_AVAILABLE and BountySpawnApproaching(now) then
				-- An early scout may reach the spot before its rune exists.
				trip.expires = math.max(trip.expires, now - now % bountyInterval + bountyInterval + 3)
			end
			local result, knownAvailable
			if status == RUNE_STATUS_AVAILABLE then knownAvailable = true
			elseif status == RUNE_STATUS_MISSING then knownAvailable = false end
			bountyPickupState[assigned], result = BountyPickup.Step(bountyPickupState[assigned], now,
				knownAvailable, picking, distance <= 150)
			if result == 'status-changed' or result == 'unconfirmed' then
				if J.Customize and J.Customize.TraceLaneDecisions then
					print('[OHA bounty pickup]', now, bot:GetPlayerID(), assigned, math.floor(distance), result)
				end
				if result == 'unconfirmed' then
					bot.ohaBountyPickupBackoff = bot.ohaBountyPickupBackoff or {}
					bot.ohaBountyPickupBackoff[assigned] = now + 6
					CancelBountyMove()
					return
				end
			end
			if distance > 150 then
				if CannotWalkToBounty(bot, distance) then
					bountyApproach = nil
					return
				end
				if IsBountyApproachStalled(assigned, now) then CancelBountyMove(); return end
				trip.interrupted = nil
				bountyOrder = J.IssueOwnedAction(bot, 'bounty', 'Action_MoveToLocation', location)
				if J.Customize and J.Customize.TraceEngineDispatch then
					require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot,
						'bounty-move', 2, assigned, status, math.floor(distance))
				end
			elseif status == RUNE_STATUS_AVAILABLE then
				bountyApproach = nil
				if result == 'submit' or result == 'retry' then
					trip.interrupted = nil
					bountyOrder = J.IssueOwnedAction(bot, 'bounty', 'Action_PickUpRune', assigned)
					if J.Customize and J.Customize.TraceLaneDecisions then
						print('[OHA bounty pickup]', now, bot:GetPlayerID(), assigned, math.floor(distance), result)
					end
				end
			elseif BountySpawnApproaching(now)
				or status == RUNE_STATUS_UNKNOWN and prepare and BountyJustSpawned(now) then
				bountyApproach = nil
				issuedBountySpot = assigned
				return
			else
				bot.ohaBountyChecked = {spot = assigned, time = DotaTime()}
				CancelBountyMove()
				return
			end
			issuedBountySpot = assigned
			return
		end
		if type(rune.location) ~= 'number' or rune.location < 0 then
			CancelRiverMove()
			return
		end

		local vRuneLocation = GetRuneSpawnLocation(rune.location)
		local distance = GetUnitToLocationDistance(bot, vRuneLocation)
		local status = GetRuneStatus(rune.location)
		if X.IsEnemyPickRune(rune.location) or (status == RUNE_STATUS_MISSING and X.IsMissing(rune.location)) then
			CancelRiverMove()
			return
		end
		if status == RUNE_STATUS_AVAILABLE and distance <= 100 then
			bot:Action_PickUpRune(rune.location)
			issuedRiverMove = false
			return
		end
		if status == RUNE_STATUS_AVAILABLE and distance < 1200 and Bottle and J.CanCastAbility(Bottle)
			and Bottle:GetCurrentCharges() > 0 and (botHP < 0.9 or botMP < 0.9)
			and #J.GetEnemiesNearLoc(vRuneLocation, 1400) == 0 then
			bot:Action_UseAbility(Bottle)
			issuedRiverMove = false
			return
		end
		if distance > 100 then
			riverOrder = J.IssueOwnedAction(bot, 'river', 'Action_MoveToLocation', vRuneLocation)
			issuedRiverMove = true
		end
		bot.rune.location = vRuneLocation
	end
end

--------------------------------------------------------------------
-- InitRune  (from reference — stores rune state on bot handle)
--------------------------------------------------------------------
function X.InitRune()
	if bot.rune == nil then
		bot.rune = {
			normal = {
				time = 0,
				type = nil,
				location = -1,
				distance = 0,
				status = RUNE_STATUS_MISSING,
			},
			wisdom = {},
			location = nil,
		}
	elseif bot.rune.wisdom == nil then
		bot.rune.wisdom = {}
	end
end

--------------------------------------------------------------------
-- IsSuitableToPickRune  (reference version — no last-seen check)
--------------------------------------------------------------------
function X.IsSuitableToPickRune()
	if X.IsNearRune(bot, 550) then return true end

	local vRuneLocation = GetRuneSpawnLocation(bot.rune.normal.location)

	if (J.IsRetreating(bot) and botActiveModeDesire > BOT_MODE_DESIRE_HIGH)
	or (#nEnemyHeroes >= 1 and #J.GetHeroesTargetingUnit(nEnemyHeroes, bot) > 0)
	or (bot:WasRecentlyDamagedByAnyHero(5.0) and J.IsRetreating(bot))
	or (GetUnitToUnitDistance(bot, GetAncient(GetTeam())) < 2500 and DotaTime() > 0)
	or GetUnitToUnitDistance(bot, GetAncient(GetOpposingTeam())) < 4000
	or bot:HasModifier('modifier_item_shadow_amulet_fade')
	then
		return false
	end

	return true
end

function X.IsNearRune(hUnit, nRadius)
	nRadius = nRadius or 600
	for _, rune in pairs(nRuneList) do
		local vRuneLocation = GetRuneSpawnLocation(rune)
		if GetUnitToLocationDistance(hUnit, vRuneLocation) <= nRadius then
			return true
		end
	end
	return false
end

--------------------------------------------------------------------
-- Assign bounty spots from the same allied roster in every bot's VM.
--------------------------------------------------------------------
local function CanFinishLocalBounty(member, location, distance, foes)
	if distance > 625 or J.GetHP(member) < 0.68 or HasProtectedLaneShot(member)
		or not IsLocationVisible(location) or not IsLocationPassable(location) then return false end
	local midpoint = distance > 0 and J.GetLocationTowardDistanceLocation(member, location, distance * 0.5)
		or member:GetLocation()
	if not IsLocationVisible(midpoint) or not IsLocationPassable(midpoint) then return false end
	local rival = foes[1]
	for _, id in ipairs(J.GetLastSeenEnemiesNearLoc(location, 1650)) do
		if id ~= rival:GetPlayerID() then return false end
	end
	local eta = math.max(0, distance - 125) / math.max(1, member:GetCurrentMovementSpeed())
	local rivalETA = math.max(0, GetUnitToLocationDistance(rival, location) - 125)
		/ math.max(1, rival:GetCurrentMovementSpeed())
	if eta + 0.65 >= rivalETA then return false end
	-- Check the point of contact and the direct approach before spending the walk.
	for _, point in ipairs({midpoint, location}) do
		local damage, control = J.GetVisibleThreatAt(member, foes, point, eta + 0.8, true)
		if control or damage >= member:GetHealth() * 0.18 then return false end
	end
	return true
end

local function BountyTravelCost(member, spot, location, distance, quickPickup)
	local now = DotaTime()
	-- Do not give a reservation to an ally whose rune mode cannot act on it.
	if IsInIdleRecovery(member, now) or CannotWalkToBounty(member, distance) then return nil end
	local blocked = member.ohaBlockedBountyRoute
	if blocked and blocked.spot == spot and blocked.expires > now and distance > 150 then return nil end
	if not member:IsBot() or J.GetHP(member) < 0.5 or member:IsChanneling()
		or J.IsRetreating(member) or J.IsGoingOnSomeone(member) or member:WasRecentlyDamagedByAnyHero(3)
		or J.IsDoingRoshan(member) or J.IsDoingTormentor(member)
		or (member.ohaWisdomMoveUntil or 0) > DotaTime()
		or (member.ohaOuterTowerHoldUntil or 0) > DotaTime()
		or (J.IsDefending(member) and member:GetActiveModeDesire() >= BOT_MODE_DESIRE_HIGH)
		or not quickPickup and #member:GetNearbyHeroes(1000, true, BOT_MODE_NONE) > 0
		or not CanTakeRuneTrip(member, location, true) then return nil end
	local core = J.IsCore(member)
	if core or member:FindItemSlot('item_bottle') >= 0 then
		for _, power in ipairs({RUNE_POWERUP_1, RUNE_POWERUP_2}) do
			local river = GetRuneSpawnLocation(power)
			if GetRuneStatus(power) == RUNE_STATUS_AVAILABLE
				and GetUnitToLocationDistance(member, river) < math.min(900, distance)
				and X.IsTheClosestAlly(member, river) and not IsHumanClaimingRune(power) then return nil end
		end
	end
	if distance > 350 then
		if core and #member:GetNearbyLaneCreeps(850, true) > 0 then return nil end
		if J.IsInLaningPhase(member) then
			if J.GetLaningHoldTower(member) then return nil end
			local partner = J.GetLanePartner(member)
			if partner and partner:WasRecentlyDamagedByAnyHero(4) and J.IsInRange(member, partner, 1600)
				and #partner:GetNearbyHeroes(1200, true, BOT_MODE_NONE) > 0 then return nil end
		end
		if J.IsPushing(member) and J.IsValidBuilding(member:GetNearbyTowers(1600, true)[1]) then return nil end
		if distance > 1000 then
			for _, fraction in ipairs(distance > 2400 and {0.25, 0.5, 0.75} or {0.5}) do
				local point = J.GetLocationTowardDistanceLocation(member, location, distance * fraction)
				if not IsLocationPassable(point) or #J.GetLastSeenEnemiesNearLoc(point, 850) > 0
					or #J.GetEnemiesNearLoc(point, 850) > 0 then return nil end
			end
		end
	end
	local trip = member.ohaBountyTask
	-- Keep a still-valid plan eligible for resumption, but it cannot outbid a
	-- faster teammate until this bot actually resumes issuing rune orders.
	local kept = trip and not trip.interrupted and trip.spot == spot and trip.expires > now and 4 or 0
	return distance / math.max(1, member:GetCurrentMovementSpeed()) + (core and 2 or 0) - kept
end

local function CanLeaveBountyWave(member, creeps)
	if #creeps == 0 then return true end
	if J.IsCore(member) or not J.IsInLaningPhase(member) then return false end
	local partner = J.GetLanePartner(member)
	if not J.IsValidHero(partner) or not J.IsCore(partner) or partner:GetAssignedLane() ~= member:GetAssignedLane()
		or J.GetHP(partner) < 0.78 or J.IsRetreating(partner) or partner:IsChanneling()
		or partner:WasRecentlyDamagedByAnyHero(3) or not J.IsInRange(member, partner, 950) then return false end
	for _, creep in ipairs(creeps) do
		if J.IsValid(creep) and not J.IsInRange(partner, creep, partner:GetAttackRange() + 125) then return false end
	end
	return true
end

-- All candidate paths share this gate. A confirmed in-range pickup is
-- not a walking trip; unknown or pre-spawn spots still require lane cover.
local function CanAssignBountyTrip(member, creeps, distance, available, quickPickup)
	if HasProtectedLaneShot(member) then return false end
	if not J.IsInLaningPhase(member) then return true end
	-- Routine lane-time collection belongs to supports. A core may collect
	-- an available local rune or the existing verified short contested pickup.
	if J.IsCore(member) then return available and (distance <= 375 or quickPickup == true) end
	if available and distance <= 150 then return true end
	return (not member.ohaWaveClaim or member.ohaWaveClaim.expires <= DotaTime())
		and J.CanLeaveLane(member) and CanLeaveBountyWave(member, creeps)
end

function X.GetBountyAssignment()
	if TeamRune.Enabled and TeamRune.Enabled(J) then return end
	-- Observe disappearance even when the resolver will not select that rune.
	for spot in pairs(bountyPickupState) do
		if GetRuneStatus(spot) == RUNE_STATUS_MISSING then
			bountyPickupState[spot] = nil
			if J.Customize and J.Customize.TraceLaneDecisions then
				print('[OHA bounty pickup]', DotaTime(), bot:GetPlayerID(), spot, '-', 'status-changed')
			end
		end
	end
	local choices = {}
	local now = DotaTime()
	local lastSpawn = now - now % bountyInterval
	local ancient = GetAncient(GetTeam())
	if not ancient then return end
	local ownSpot = GetUnitToLocationDistance(ancient, GetRuneSpawnLocation(RUNE_BOUNTY_1))
		<= GetUnitToLocationDistance(ancient, GetRuneSpawnLocation(RUNE_BOUNTY_2)) and RUNE_BOUNTY_1 or RUNE_BOUNTY_2
	for _, spot in ipairs({RUNE_BOUNTY_1, RUNE_BOUNTY_2}) do
		local candidates = {false}
		choices[spot] = candidates
		local status, location = GetRuneStatus(spot), GetRuneSpawnLocation(spot)
		local available = status == RUNE_STATUS_AVAILABLE
		local awaitingSpawn = status == RUNE_STATUS_MISSING and BountySpawnApproaching(now)
		if (available or (spot == ownSpot and (status == RUNE_STATUS_UNKNOWN or awaitingSpawn)))
			and not IsHumanClaimingRune(spot) and not X.IsPingedByHumanPlayer(location, math.huge) then
			local clear = #J.GetLastSeenEnemiesNearLoc(location, 1000) == 0 and #J.GetEnemiesNearLoc(location, 1000) == 0
			local rivals = available and spot == ownSpot and J.GetEnemiesNearLoc(location, 1650)
			for slot = 1, #GetTeamPlayers(GetTeam()) do
				local member = GetTeamMember(slot)
				if J.IsValidHero(member) then
					local distance = GetUnitToLocationDistance(member, location)
					local checked = member.ohaBountyChecked
					if not available and not BountySpawnApproaching(now) and checked and checked.spot == spot
						and checked.time >= lastSpawn and now - checked.time < 30 then
						choices[spot] = {false}
						break
					end
					local scoutRange = 900
					local support = not J.IsCore(member)
						and (not member.ohaWaveClaim or member.ohaWaveClaim.expires <= DotaTime())
					local creeps = member:GetNearbyLaneCreeps(850, true)
					local trip = member.ohaBountyTask
					local continuing = status == RUNE_STATUS_UNKNOWN and BountyJustSpawned(now)
						and trip and trip.spot == spot and trip.expires > now and distance <= BountyScoutRange(member)
					local localTrip = spot == ownSpot and (available and distance <= 3600
						or not available and (continuing or CanPrepareBounty(member, spot, distance, now)))
						and J.GetHP(member) >= 0.68 and not HasProtectedLaneShot(member)
						and (J.IsCore(member) or support and J.CanLeaveLane(member))
						and CanLeaveBountyWave(member, creeps)
					local freeSupport = support and #creeps == 0
					if not available and freeSupport and (BountySpawnApproaching(now) or BountyJustSpawned(now)) then
						scoutRange = BountyScoutRange(member)
					elseif not available and freeSupport and now >= 14 * 60 then
						scoutRange = math.min(1700, member:GetCurrentMovementSpeed() * 5)
					end
					local quickPickup = rivals and #rivals == 1 and CanFinishLocalBounty(member, location, distance, rivals)
					local unavailableUntil = member.ohaBountyPickupBackoff and member.ohaBountyPickupBackoff[spot] or -1
					if now >= unavailableUntil and CanAssignBountyTrip(member, creeps, distance, available, quickPickup)
					and (quickPickup or clear and (localTrip
						or (not awaitingSpawn or freeSupport) and distance <= (available and 2400 or scoutRange))) then
						local cost = BountyTravelCost(member, spot, location, distance, quickPickup)
						if cost then candidates[#candidates + 1] = {member = member, spot = spot, distance = distance,
							cost = cost, available = available, prepare = localTrip, quickPickup = quickPickup} end
					end
				end
			end
		end
	end
	-- Only two spots: examine the small set of pairs so a flexible collector
	-- leaves the other hero's only reachable spot free. Team slot order breaks ties.
	local bestConfirmed, bestCount, bestCost = -1, -1, math.huge
	local mine
	for _, a in ipairs(choices[RUNE_BOUNTY_1]) do
		for _, b in ipairs(choices[RUNE_BOUNTY_2]) do
			if not a or not b or a.member ~= b.member then
				local confirmed = (a and a.available and 1 or 0) + (b and b.available and 1 or 0)
				local count = (a and 1 or 0) + (b and 1 or 0)
				local cost = (a and a.cost or 0) + (b and b.cost or 0)
				if confirmed > bestConfirmed or (confirmed == bestConfirmed and
					(count > bestCount or (count == bestCount and cost < bestCost))) then
					bestConfirmed, bestCount, bestCost = confirmed, count, cost
					mine = a and a.member == bot and a or (b and b.member == bot and b)
				end
			end
		end
	end
	if mine then return mine.spot, mine.distance, mine.prepare, mine.quickPickup end
end

function X.GetBestRune()
	minute = math.floor(DotaTime() / 60)
	second = DotaTime() % 60
	local bounty, distance, prepare, quickPickup
	if DotaTime() >= 0 then
		bounty, distance, prepare, quickPickup = X.GetBountyAssignment()
		local trip = bot.ohaBountyTask
		if bounty and trip and trip.spot == bounty and trip.expires > DotaTime() then
			return bounty, distance, prepare, quickPickup
		end
	end
	if IsMidPowerRuneWindow() then
		local confirmed, nearest = -1, 1800
		for _, rune in ipairs({RUNE_POWERUP_1, RUNE_POWERUP_2}) do
			local location = GetRuneSpawnLocation(rune)
			local distance = GetUnitToLocationDistance(bot, location)
			if distance < nearest and GetRuneStatus(rune) == RUNE_STATUS_AVAILABLE
				and X.IsTheClosestAlly(bot, location) and not IsHumanClaimingRune(rune)
				and not X.IsEnemyPickRune(rune) then
				confirmed, nearest = rune, distance
			end
		end
		if confirmed ~= -1 then return confirmed, nearest end
	end
	if bounty then return bounty, distance, prepare, quickPickup end

	local targetRune = -1
	local targetRuneDistance = math.huge
	for _, rune in pairs(nRuneList) do
		local vRuneLocation = GetRuneSpawnLocation(rune)

		if (DotaTime() < 0 or not IsBountySpot(rune)) and X.IsTheClosestAlly(bot, vRuneLocation)
		and not X.IsPingedByHumanPlayer(vRuneLocation, math.huge)
		and not IsHumanClaimingRune(rune)
		and not X.IsMissing(rune)
		then
			if (rune == RUNE_BOUNTY_1 or rune == RUNE_BOUNTY_2)
			or (J.IsCore(bot) or not J.IsThereCoreNearby(1200))
			then
				local dist = GetUnitToLocationDistance(bot, vRuneLocation)
				if dist < targetRuneDistance then
					targetRune = rune
					targetRuneDistance = dist
				end
			end
		end
	end

	return targetRune, targetRuneDistance
end

--------------------------------------------------------------------
-- Nearest eligible collector; protected bots cannot hold another bot's rune.
--------------------------------------------------------------------
function X.IsTheClosestAlly(hUnit, vLocation)
	if hUnit:IsBot() and HasProtectedLaneShot(hUnit) then return false end
	local targetAlly = hUnit
	local targetAllyDistance = GetUnitToLocationDistance(hUnit, vLocation)
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if J.IsValidHero(member) and not HasProtectedLaneShot(member) then
			local memberDistance = GetUnitToLocationDistance(member, vLocation)
			if memberDistance < targetAllyDistance
				or (memberDistance == targetAllyDistance and member:GetPlayerID() < targetAlly:GetPlayerID()) then
				targetAlly = member
				targetAllyDistance = memberDistance
			end
		end
	end
	return targetAlly == hUnit
end

function X.IsThereAllyWithBottle(vLocation, nRadius)
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if J.IsValidHero(member)
		and member ~= bot
		and GetUnitToLocationDistance(member, vLocation) <= nRadius
		and member:FindItemSlot('item_bottle') >= 0
		then
			return true
		end
	end
	return false
end

function X.IsTherePosition(nPos, nRuneLoc, nRadius)
	local vRuneLocation = GetRuneSpawnLocation(nRuneLoc)
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if J.IsValidHero(member) and J.GetPosition(member) == nPos and bot ~= member then
			local dist1 = GetUnitToLocationDistance(bot, vRuneLocation)
			local dist2 = GetUnitToLocationDistance(member, vRuneLocation)
			if dist1 <= nRadius and dist2 <= nRadius then
				return true
			end
		end
	end
	return false
end

--------------------------------------------------------------------
-- Utility functions
--------------------------------------------------------------------
local pingTimeDelta = 30
function X.IsPingedByHumanPlayer(vLocation, nRadius)
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if J.IsValidHero(member)
		and not member:IsBot()
		and GetUnitToLocationDistance(member, vLocation) <= nRadius
		then
			local ping = member:GetMostRecentPing()
			if ping then
				if not ping.normal_ping
				and J.GetDistance(ping.location, vLocation) <= 800
				and GameTime() - ping.time < pingTimeDelta
				then
					return true
				end
			end
		end
	end
	return false
end

function X.IsPowerRune(nRuneLoc)
	local nRuneType = GetRuneType(nRuneLoc)
	if nRuneType == RUNE_DOUBLEDAMAGE
	or nRuneType == RUNE_HASTE
	or nRuneType == RUNE_ILLUSION
	or nRuneType == RUNE_INVISIBILITY
	or nRuneType == RUNE_REGENERATION
	or nRuneType == RUNE_ARCANE
	or nRuneType == RUNE_SHIELD
	then
		return true
	end
	return false
end

function X.IsMissing(nRune)
	if second < 52 and GetRuneStatus(nRune) == RUNE_STATUS_MISSING then
		return true
	end
	return false
end

function X.IsEnemyPickRune(nRune)
	local vRuneLocation = GetRuneSpawnLocation(nRune)

	if GetUnitToLocationDistance(bot, vRuneLocation) <= 100 then return false end

	for _, enemy in ipairs(J.GetEnemiesNearLoc(vRuneLocation, 1400)) do
		if J.IsValidHero(enemy)
		and not J.IsSuspiciousIllusion(enemy)
		and (enemy:IsFacingLocation(vRuneLocation, 30) or GetUnitToLocationDistance(enemy, vRuneLocation) < 600)
		and (GetUnitToLocationDistance(enemy, vRuneLocation) < GetUnitToLocationDistance(bot, vRuneLocation) + 300)
		then
			return true
		end
	end

	return false
end

function X.IsUnitAroundLocation(vLoc, nRadius)
	for _, id in pairs(GetTeamPlayers(GetOpposingTeam())) do
		if IsHeroAlive(id) then
			local info = GetHeroLastSeenInfo(id)
			if info ~= nil then
				local dInfo = info[1]
				if dInfo ~= nil and J.GetDistance(vLoc, dInfo.location) <= nRadius and dInfo.time_since_seen < 1.0 then
					return true
				end
			end
		end
	end
	return false
end

function X.GetScaledDesire(nBase, nCurrDist, nMaxDist)
	-- Local enhancement: cap desire for distant runes in late game
	local maxDesire = 0.92
	if nCurrDist > 2000 and (J.IsLateGame() or J.GetDistanceFromEnemyFountain(bot) < 5500) then
		maxDesire = 0.55
	elseif nCurrDist > 1200 then
		maxDesire = 0.85
	end
	local hp = J.GetHP(bot)
	local resDesire = Clamp(nBase * RemapValClamped(nCurrDist, 0, nMaxDist, 1, 0.5), 0, maxDesire)
	if hp < 0.6 then
		resDesire = RemapValClamped(hp, 0, 0.8, 0, resDesire)
	end
	return resDesire
end

function X.CouldBlink(vLocation)
	local blinkSlot = bot:FindItemSlot("item_blink")
	if bot:GetItemSlotType(blinkSlot) == ITEM_SLOT_TYPE_MAIN
	or (bot:GetUnitName() == "npc_dota_hero_antimage" or bot:GetUnitName() == "npc_dota_hero_queenofpain")
	then
		local blink = bot:GetItemInSlot(blinkSlot)
		if bot:GetUnitName() == "npc_dota_hero_antimage" then
			blink = bot:GetAbilityByName("antimage_blink")
		end
		if bot:GetUnitName() == "npc_dota_hero_queenofpain" then
			blink = bot:GetAbilityByName("queenofpain_blink")
		end
		if J.CanCastAbility(blink) then
			local bDist = GetUnitToLocationDistance(bot, vLocation)
			local maxBlinkLoc = J.Site.GetXUnitsTowardsLocation(bot, vLocation, 1199)
			if bDist <= 500 then
				return false
			elseif bDist < 1200 then
				bot:Action_UseAbilityOnLocation(blink, vLocation)
				return true
			elseif IsLocationPassable(maxBlinkLoc) then
				bot:Action_UseAbilityOnLocation(blink, maxBlinkLoc)
				return true
			end
		end
	end
	return false
end

function X.IsTeamMustSaveRune(nRune)
	if GetTeam() == TEAM_DIRE then
		return nRune == RUNE_BOUNTY_1
			or nRune == RUNE_POWERUP_2
			or (DotaTime() > 1 * 60 + 45 and nRune == RUNE_POWERUP_1)
			or (DotaTime() > 10 * 60 + 45 and nRune == RUNE_BOUNTY_2)
	else
		return nRune == RUNE_BOUNTY_2
			or nRune == RUNE_POWERUP_1
			or (DotaTime() > 1 * 60 + 45 and nRune == RUNE_POWERUP_2)
			or (DotaTime() > 10 * 60 + 45 and nRune == RUNE_BOUNTY_1)
	end
end

--------------------------------------------------------------------
-- Wisdom Rune helpers
--------------------------------------------------------------------
function X.UpdateWisdom()
	if nShrineOfWisdomTime >= 7 and nShrineOfWisdomTime % 7 == 0 and bot.rune then
		for i = 1, 5 do
			local member = GetTeamMember(i)
			if member and member == bot then
				if bot.rune.wisdom[nShrineOfWisdomTime] == nil then
					bot.rune.wisdom[nShrineOfWisdomTime] = {
						spot = {
							[TEAM_RADIANT] = { status = false, location = radiantWRLocation },
							[TEAM_DIRE] = { status = false, location = direWRLocation },
						},
						time = 0,
					}
				end
				if member.rune then member.rune.wisdom = bot.rune.wisdom end
			end

			if member and member.rune and member.rune.wisdom
			and member.rune.wisdom[nShrineOfWisdomTime]
			and bot.rune and bot.rune.wisdom
			and bot.rune.wisdom[nShrineOfWisdomTime]
			then
				for _, team in pairs({TEAM_RADIANT, TEAM_DIRE}) do
					if member.rune.wisdom[nShrineOfWisdomTime].spot[team].status == true then
						bot.rune.wisdom[nShrineOfWisdomTime].spot[team].status = true
					end
				end
			end
		end
	end
end

function X.GetCurrentWisdomTime()
	-- Eligibility can skip a whole spawn minute. The current seven-minute
	-- cycle belongs to the clock, not to the last successful bidding callback.
	return math.max(0,math.floor(DotaTime() / (7 * 60)) * 7)
end

-- Evaluate eligibility for the candidate, not for whichever bot is
-- running GetDesire. An unavailable nearest ally cannot reserve the rune.
function X.GetWisdomDesire(vLocation, member)
    if not J.IsValidHero(member) or not member:IsBot() or member:GetLevel() >= 30
        or HasProtectedLaneShot(member)
        or J.IsMeepoClone(member) or member:HasModifier('modifier_arc_warden_tempest_double')
        or member:HasModifier('modifier_teleporting') or member:IsChanneling()
        or (member.IsRooted and member:IsRooted()) or J.CanNotUseAction(member)
        or J.GetHP(member) < 0.55 or J.IsRetreating(member)
        or J.IsDoingTormentor(member) or J.IsDoingRoshan(member)
        or (J.IsDefending(member) and member:GetActiveModeDesire() > 0.7)
        or (member.ohaOuterTowerHoldUntil or 0) > DotaTime()
        or J.IsInTeamFight(member, 1600) or #J.GetEnemiesNearLoc(vLocation, 850) > 0
        or not J.CanLeaveLane(member) or not CanTakeRuneTrip(member, vLocation) then return 0 end
    local distance = GetUnitToLocationDistance(member, vLocation)
    if (member.ohaIdleReplanUntil or 0) > DotaTime() and distance > 250 then return 0 end
    if #J.GetEnemiesNearLoc(member:GetLocation(), 1200) > 0 and not J.IsRealInvisible(member) then return 0 end
    local ownLocation = wisdomRuneSpots[GetTeam()]
    local timeBudget = vLocation == ownLocation and 12 or 9
    if distance / math.max(1, member:GetCurrentMovementSpeed()) > timeBudget then return 0 end
    local level = member:GetLevel()
    if level < 12 then return RemapValClamped(distance, 6400, 3200, 0.75, 0.95) end
    if level < 18 then return RemapValClamped(distance, 6400, 3200, 0.65, 0.95) end
    if level < 25 then return RemapValClamped(distance, 6400, 2400, 0.55, 0.95) end
    return RemapValClamped(distance, 6400, 2400, 0.45, 0.95)
end

function X.GetWisdomAlly(vLocation)
    local target, targetDesire, targetDistance = nil, 0, math.huge
    for i = 1, #GetTeamPlayers(GetTeam()) do
        local member = GetTeamMember(i)
        if J.IsValidHero(member) then
            local distance = GetUnitToLocationDistance(member, vLocation)
            local human = not member:IsBot() and not J.IsDoingTormentor(member)
                and not J.IsRetreating(member) and J.GetHP(member) >= 0.55
            local desire = not human and X.GetWisdomDesire(vLocation, member) or 0
            if (human or desire > 0) and distance < targetDistance then
                target, targetDesire, targetDistance = member, desire, distance
            end
        end
    end
    return target, targetDesire
end

function X.GetShrineOfWisdomTeam()
	local dist1 = GetUnitToLocationDistance(bot, radiantWRLocation)
	local dist2 = GetUnitToLocationDistance(bot, direWRLocation)

	if GetTeam() == TEAM_RADIANT then
		if dist1 < dist2 then
			return TEAM_RADIANT
		else
			local hTower = GetTower(GetOpposingTeam(), TOWER_BOT_1)
			if hTower == nil or not hTower:IsAlive() or dist2 <= 1600 then
				return TEAM_DIRE
			end
		end
	elseif GetTeam() == TEAM_DIRE then
		if dist1 > dist2 then
			return TEAM_DIRE
		else
			local hTower = GetTower(GetOpposingTeam(), TOWER_TOP_1)
			if hTower == nil or not hTower:IsAlive() or dist1 <= 1600 then
				return TEAM_RADIANT
			end
		end
	end

	return nil
end
