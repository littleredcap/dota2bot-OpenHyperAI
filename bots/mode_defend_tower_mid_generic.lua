local Defend = require( GetScriptDirectory()..'/FunLib/aba_defend')

local bot = GetBot()
local botName = bot:GetUnitName()

if bot:IsInvulnerable() or not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then
	return
end

local Customize = require(GetScriptDirectory() .. '/FunLib/custom_loader')

local function MidTask(desire)
	local state, localGuard = bot._defend, bot.ohaMidCover
	local outer = state and state.waveClearLane == LANE_MID and (bot.ohaOuterTowerHoldUntil or 0) > DotaTime()
	local guard = localGuard and localGuard.lane == LANE_MID and localGuard.expires > DotaTime()
	if desire <= 0 or not (outer or guard) then return nil end
	local tower
	if outer then tower = state.waveClearRearTower or state.waveClearTower
	else tower = localGuard.tower end
	if not tower or tower:IsNull() or not tower:IsAlive() then return nil, 'no-live-tower' end
	local cover = (outer and state.waveClearCover) or (not outer and localGuard.cover)
	local point = tower:GetLocation()
	local reach = outer and (state.waveClearReach or 0) or localGuard.reach or 0
	local speed = math.max(1, bot:GetCurrentMovementSpeed())
	local eta = math.max(0, GetUnitToLocationDistance(bot, point) - reach) / speed
	-- This adapter is read-only. Do not turn an unstarted TP proposal
	-- into a fictitious arrival and rank it above actual walking coverage.
	if outer and state.waveClearTeleport and bot:HasModifier('modifier_teleporting') then
		local function distance(a, b)
			return math.sqrt((a.x - b.x)^2 + (a.y - b.y)^2)
		end
		for _, tp in ipairs(GetIncomingTeleports() or {}) do
			if tp.playerid == bot:GetPlayerID() and tp.location
				and type(tp.time_remaining) == 'number' and tp.time_remaining >= 0
				and distance(tp.location, state.waveClearTeleport) <= 550 then
				eta = tp.time_remaining + math.max(0, distance(tp.location, point) - reach) / speed
				break
			end
		end
	end
	-- Use one key for the same standing tower on all bot observers.
	local key = 'mid@'..math.floor(point.x)..','..math.floor(point.y)
	return {kind=cover and 'mid-cover' or 'mid-clear', key=key, eta=eta}
end

function GetDesire()
	if Customize.UnifiedSideLaneController then
		local J=require(GetScriptDirectory()..'/FunLib/jmz_func')
		local bid=require(GetScriptDirectory()..'/FunLib/side_lane_controller').Bid(J,bot,BOT_MODE_DEFEND_TOWER_MID)
		if bid~=nil then return bid end
	end
	local desire = Defend.GetDefendDesire(bot, LANE_MID)
	if Customize.TraceTeamTaskShadow then
		require(GetScriptDirectory() .. '/FunLib/team_task_shadow').Capture(Customize, bot, 'mid', MidTask, desire)
	end
	if Customize.TraceEngineDispatch and DotaTime() >= 240 and DotaTime() <= 1500 then
		require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(Customize, bot, 'mid-candidate', 4, desire)
	end
	return desire
end
function Think()
	if Customize.UnifiedSideLaneController then
		local J=require(GetScriptDirectory()..'/FunLib/jmz_func')
		if require(GetScriptDirectory()..'/FunLib/side_lane_controller').Think(J,bot,BOT_MODE_DEFEND_TOWER_MID) then return end
	end
	if Customize.TraceEngineDispatch and DotaTime() >= 240 and DotaTime() <= 1500 then
		local guard, outer = bot.ohaMidCover, bot._defend
		local team = bot:GetTeam()
		local tier, tower = 1, GetTower(team, TOWER_MID_1)
		if not tower or tower:IsNull() or not tower:IsAlive() then
			tier, tower = 2, GetTower(team, TOWER_MID_2)
		end
		if not tower or tower:IsNull() or not tower:IsAlive() then
			tier, tower = 3, GetTower(team, TOWER_MID_3)
		end
		if not tower or tower:IsNull() or not tower:IsAlive() then
			tier, tower = '-', nil
		end
		local creep = bot:GetNearbyLaneCreeps(1200, true)[1]
		require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(Customize, bot, 'mid-think', 2,
			guard and guard.cover and 'cover' or guard and 'clear' or 'none',
			outer and outer.waveClearGather and 'gather' or 'none',
			tower and math.floor(GetUnitToUnitDistance(bot, tower)) or '-',
			creep and creep:CanBeSeen() and math.floor(GetUnitToUnitDistance(bot, creep)) or '-', tier)
	end
	Defend.DefendThink(bot, LANE_MID)
end
function OnEnd() Defend.OnEnd(bot, LANE_MID) end
