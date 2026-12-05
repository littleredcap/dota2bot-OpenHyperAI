local Defend = require( GetScriptDirectory()..'/FunLib/aba_defend')

local bot = GetBot()
local botName = bot:GetUnitName()

if bot:IsInvulnerable() or not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then
	return
end

function GetDesire()
    if bot.ohaUnifiedSideLaneEnabled then
        local J=require(GetScriptDirectory()..'/FunLib/jmz_func')
        local bid=require(GetScriptDirectory()..'/FunLib/side_lane_controller').Bid(J,bot,BOT_MODE_DEFEND_TOWER_BOT)
        if bid~=nil then return bid end
    end
    return Defend.GetDefendDesire(bot, LANE_BOT)
end
function Think()
    if bot.ohaUnifiedSideLaneEnabled then
        local J=require(GetScriptDirectory()..'/FunLib/jmz_func')
        if require(GetScriptDirectory()..'/FunLib/side_lane_controller').Think(J,bot,BOT_MODE_DEFEND_TOWER_BOT) then return end
    end
    Defend.DefendThink(bot, LANE_BOT)
end
function OnEnd() Defend.OnEnd(bot, LANE_BOT) end
