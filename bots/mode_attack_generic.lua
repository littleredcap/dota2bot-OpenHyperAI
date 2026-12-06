local bot = GetBot()
if bot == nil then return end
local botName = bot:GetUnitName()
if not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end

local Utils = require( GetScriptDirectory()..'/FunLib/utils')
local unifiedConfigured=require(GetScriptDirectory()..'/FunLib/custom_loader').UnifiedSideLaneController==true
    and not Utils.BuggyHeroesDueToValveTooLazy[botName]
if bot:IsInvulnerable() and not (unifiedConfigured and bot:HasModifier('modifier_fountain_invulnerability')) then return end

local local_mode_attack_generic
if not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then
	return
end

if Utils.BuggyHeroesDueToValveTooLazy[botName] then
	local_mode_attack_generic = dofile( GetScriptDirectory().."/FunLib/override_generic/mode_attack_generic" )
end

if local_mode_attack_generic ~= nil then
	function GetDesire() return local_mode_attack_generic.GetDesire() end
	function Think() return local_mode_attack_generic.Think() end
	function OnStart() return local_mode_attack_generic.OnStart() end
	function OnEnd() return local_mode_attack_generic.OnEnd() end
elseif unifiedConfigured then
	-- Keep native Think; only its competing desire enters the common arbiter.
	-- A nil result retains native desire outside qualified unified lane work.
	local J=require(GetScriptDirectory()..'/FunLib/jmz_func')
	function GetDesire()
		local value=require(GetScriptDirectory()..'/FunLib/side_lane_controller').Bid(J,bot,BOT_MODE_ATTACK)
		if J.Customize.TraceEngineDispatch then
			require(GetScriptDirectory()..'/FunLib/engine_probe').Emit(J.Customize,bot,'unified-native-attack-bid',.7,
				'value='..tostring(value),'nativeFallback='..tostring(value==nil))
		end
		return value
	end
end
