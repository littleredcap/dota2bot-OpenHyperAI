-- Submission identity for migrated Lane moves, not an engine arrival receipt.
-- Callers retain tactical qualification and protection of casts/queues/TPs.
local M = {}

local function record(bot, source, clock, point, target)
    bot.ohaLaneMoveSequence = (bot.ohaLaneMoveSequence or 0) + 1
    local owner = {id=bot.ohaLaneMoveSequence, source=source, clock=clock,
        point=point, target=target}
    bot.ohaLaneMoveOwner = owner
    bot.ohaLaneCreepApproachLastOrder = nil
    return owner
end

function M.Submit(bot, point, source, clock)
    bot:Action_MoveToLocation(point)
    return record(bot, source, clock, point)
end

function M.SubmitToUnit(bot, target, source, clock)
    bot:Action_MoveToUnit(target)
    return record(bot, source, clock, nil, target)
end

function M.Owns(bot, owner)
    return owner ~= nil and bot.ohaLaneMoveOwner == owner
end

function M.Cancel(bot, owner)
    if not M.Owns(bot, owner) then return false end
    bot:Action_ClearActions(true)
    bot.ohaLaneMoveOwner = nil
    bot.ohaLaneCreepApproachLastOrder = nil
    return true
end

return M
