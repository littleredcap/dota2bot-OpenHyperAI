-- Observe engine selection only. Proposal fields, bids and timers are not
-- evidence that their mode has won; this helper owns no task or action.
local M = {}

function M.Matches(bot, lane, E)
    local mode=bot:GetActiveMode()
    if type(mode)~='number' then return nil end
    local complete=true
    for _,pair in ipairs({{E.BOT_MODE_DEFEND_TOWER_TOP,E.LANE_TOP},
        {E.BOT_MODE_DEFEND_TOWER_MID,E.LANE_MID},{E.BOT_MODE_DEFEND_TOWER_BOT,E.LANE_BOT}}) do
        if type(pair[1])~='number' or type(pair[2])~='number' then complete=false
        elseif mode==pair[1] then return lane==nil or lane==pair[2] end
    end
    if complete then return false end
    return nil
end

return M
