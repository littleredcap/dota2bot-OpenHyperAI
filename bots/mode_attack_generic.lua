local bot = GetBot()
if bot == nil then return end
local botName = bot:GetUnitName()

-- Register the pair even when initially in fountain invulnerability. A later
-- GetDesire cannot install a missing callback, and phase exit must retain a
-- real executor. Nonpilots retain their original registration below.
local Customize = require(GetScriptDirectory()..'/FunLib/custom_loader')
if Customize.UnifiedSideLaneController==true then
    local J=require(GetScriptDirectory()..'/FunLib/jmz_func')
    local Combat=require(GetScriptDirectory()..'/FunLib/side_lane_combat')
    if Combat.ShouldInstall(J,bot) then
        local expert=dofile(GetScriptDirectory()..'/FunLib/override_generic/mode_attack_generic')
        local paired=Combat.Bind(J,bot,expert)
        function GetDesire() return paired.GetDesire() end
        function Think() return paired.Think() end
        function OnStart() return paired.OnStart() end
        function OnEnd() return paired.OnEnd() end
        return
    end
end
if bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end

local Utils = require( GetScriptDirectory()..'/FunLib/utils')

local local_mode_attack_generic
if bot:IsInvulnerable() or not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then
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
end
