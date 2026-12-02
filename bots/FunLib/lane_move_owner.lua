-- Submission identity for migrated Lane moves, not an engine arrival receipt.
-- Callers retain tactical qualification and protection of casts/queues/TPs.
local M = {}
local ActionOwner = require(GetScriptDirectory() .. '/FunLib/action_owner')

local function record(bot, source, clock, point, target, precise)
    local method = target and 'Action_MoveToUnit' or precise==true and 'Action_MoveDirectly' or 'Action_MoveToLocation'
    local owner = ActionOwner.Issue(bot,source,method,target or point)
    if not owner then return nil end
    owner.clock, owner.point, owner.target = clock,point,target
    bot.ohaLaneMoveOwner = owner
    bot.ohaLaneCreepApproachLastOrder = nil
    return owner
end

function M.Submit(bot, point, source, clock, precise)
    return record(bot, source, clock, point, nil, precise)
end

function M.SubmitToUnit(bot, target, source, clock)
    return record(bot, source, clock, nil, target)
end

function M.Owns(bot, owner)
    return ActionOwner.Owns(bot,owner) and bot.ohaLaneMoveOwner == owner
end

function M.Cancel(bot, owner)
    if not M.Owns(bot, owner) then return false end
    if not ActionOwner.Cancel(bot,owner) then return false end
    bot.ohaLaneMoveOwner = nil
    bot.ohaLaneCreepApproachLastOrder = nil
    return true
end

return M
