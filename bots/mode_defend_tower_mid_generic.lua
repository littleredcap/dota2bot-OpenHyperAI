local Defend = require( GetScriptDirectory()..'/FunLib/aba_defend')

local bot = GetBot()
local botName = bot:GetUnitName()

if bot:IsInvulnerable() or not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then
	return
end

local Customize = require(GetScriptDirectory() .. '/FunLib/custom_loader')

function GetDesire()
	local desire = Defend.GetDefendDesire(bot, LANE_MID)
	if Customize.TraceEngineDispatch and DotaTime() >= 240 and DotaTime() <= 960 then
		require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(Customize, bot, 'mid-candidate', 4, desire)
	end
	return desire
end
function Think()
	if Customize.TraceEngineDispatch and DotaTime() >= 240 and DotaTime() <= 960 then
		local guard, outer = bot.ohaMidCover, bot._defend
		local tower = GetTower(bot:GetTeam(), TOWER_MID_1)
		local creep = bot:GetNearbyLaneCreeps(1200, true)[1]
		require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(Customize, bot, 'mid-think', 2,
			guard and guard.cover and 'cover' or guard and 'clear' or 'none',
			outer and outer.waveClearGather and 'gather' or 'none',
			tower and math.floor(GetUnitToUnitDistance(bot, tower)) or '-',
			creep and creep:CanBeSeen() and math.floor(GetUnitToUnitDistance(bot, creep)) or '-')
	end
	Defend.DefendThink(bot, LANE_MID)
end
function OnEnd() Defend.OnEnd(bot, LANE_MID) end
