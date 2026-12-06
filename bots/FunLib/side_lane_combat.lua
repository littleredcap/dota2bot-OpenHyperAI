-- A paired, fixed-at-load Attack callback for unified side-lane pilots.
-- The full existing Lua combat expert owns fallback, including after laning;
-- neither nil desires nor runtime callback replacement stand in for C++.
local Controller=require(GetScriptDirectory()..'/FunLib/side_lane_controller')
local M={}

function M.ShouldInstall(J,bot)
    if not J.Customize or J.Customize.UnifiedSideLaneController~=true
        or not bot:IsHero() or bot:IsIllusion() or bot.ohaUnifiedLaneEligible==false
        or bot.ohaEngineMid==true or bot:GetAssignedLane()==LANE_MID then return false end
    if GetGameMode()==GAMEMODE_MO or GetGameMode()==GAMEMODE_1V1MID then return false end
    local special=J.Utils and J.Utils.BuggyHeroesDueToValveTooLazy
    if type(special)~='table' or special[bot:GetUnitName()] then return false end
    local role=J.GetPosition(bot)
    return role==1 or role==3 or role==4 or role==5
end

local function desire(value)
    if type(value)~='number' or value~=value or value<0 or value==math.huge then return 0 end
    return value
end

function M.Bind(J,bot,expert)
    assert(type(expert.GetDesire)=='function' and type(expert.Think)=='function',
        'unified Attack requires a complete desire/Think successor')
    local bound={}
    local evaluatedAt,evaluatedBid
    function bound.GetDesire()
        evaluatedAt=DotaTime()
        if not bot:IsAlive() or bot:IsInvulnerable() then evaluatedBid=0
        else
            evaluatedBid=desire(Controller.CombatBid(J,bot,function()
                return desire(expert.GetDesire())
            end))
        end
        if J.Customize.TraceEngineDispatch then
            require(GetScriptDirectory()..'/FunLib/engine_probe').Emit(J.Customize,bot,'unified-combat-bid',.7,
                Controller.Revision,'paired=true','bid='..tostring(evaluatedBid))
        end
        return evaluatedBid
    end
    function bound.Think()
        -- A bid is never permission across a changed frame. CombatThink also
        -- reobserves after the score in case a creep/cast/receipt changed.
        if evaluatedAt~=DotaTime() then bound.GetDesire() end
        if not evaluatedBid or evaluatedBid<=0 then return end
        return Controller.CombatThink(J,bot,expert.Think)
    end
    function bound.OnStart() if expert.OnStart then return expert.OnStart() end end
    function bound.OnEnd()
        evaluatedAt,evaluatedBid=nil,nil
        if expert.OnEnd then return expert.OnEnd() end
    end
    bot.ohaUnifiedCombatReady=true
    if J.Customize.TraceEngineDispatch then
        print('[OHA side combat]',bot:GetPlayerID(),bot:GetUnitName(),Controller.Revision,'paired')
    end
    return bound
end

return M
