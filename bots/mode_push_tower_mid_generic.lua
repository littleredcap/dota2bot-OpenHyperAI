local Push = require( GetScriptDirectory()..'/FunLib/aba_push')
local bot = GetBot()
if bot == nil then return end
local botName = bot:GetUnitName()
if bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end
if bot.PushLaneDesire == nil then bot.PushLaneDesire = {0, 0, 0} end

function GetDesire()
    if bot.ohaUnifiedSideLaneEnabled then
        local J=require(GetScriptDirectory()..'/FunLib/jmz_func')
        local bid=require(GetScriptDirectory()..'/FunLib/side_lane_controller').OptionalBid(J,bot,BOT_MODE_PUSH_TOWER_MID)
        if bid~=nil then return bid end
    end
    bot.PushLaneDesire[LANE_MID] = Push.GetPushDesire(bot, LANE_MID)
    return bot.PushLaneDesire[LANE_MID]
end
function Think()
    if bot.ohaUnifiedSideLaneEnabled then
        local J=require(GetScriptDirectory()..'/FunLib/jmz_func')
        if require(GetScriptDirectory()..'/FunLib/side_lane_controller').OptionalThink(J,bot,BOT_MODE_PUSH_TOWER_MID) then return end
    end
    Push.PushThink(bot, LANE_MID)
end
function OnEnd() Push.CancelPushOrder(bot, LANE_MID) end
