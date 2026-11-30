-- Compare independently evaluated recovery options. This module does not issue orders.
-- Each option's damage upper bound covers its entire commitment and safe exit.
local M = {}

local function finiteNonNegative(n)
    return type(n) == 'number' and n == n and n >= 0 and n < math.huge
end

local function safe(option, hp)
    return type(option) == 'table'
        and option.reachable == true and option.visibleEvidence == true
        and option.interruptible == false
        and finiteNonNegative(option.damageUpper)
        and finiteNonNegative(option.margin)
        and option.damageUpper + option.margin < hp
end

function M.Choose(state)
    if type(state) ~= 'table' or not finiteNonNegative(state.health) or state.health == 0 then
        return nil, 'unknown-health'
    end
    local options = state.options
    if type(options) ~= 'table' then return nil, 'unknown-options' end
    local hp = state.health
    -- Categorical results, not a score that can trade away the survival margin.
    if state.immediateEscape ~= true then
        if safe(options.contribute, hp) and options.contribute.useful == true then
            return 'contribute', 'safe-useful-action'
        end
        if safe(options.recover, hp) and options.recover.usableSupply == true then
            return 'recover', 'safe-local-recovery'
        end
    end
    local walk = options.walk
    local tp = options.teleport
    local walkSafe = safe(walk, hp) and walk.protectedEndpoint == true
    local tpSafe = safe(tp, hp) and tp.channelReady == true
    if walkSafe then
        if state.immediateEscape ~= true or not tpSafe or walk.damageUpper + walk.margin <= tp.damageUpper + tp.margin then
            return 'walk', 'verified-local-exit'
        end
    end
    if tpSafe then
        if state.immediateEscape == true then return 'teleport', 'verified-emergency-channel' end
        -- Missing knowledge of a route is not evidence that it is blocked.
        if state.walkInfeasible == true then return 'teleport', 'verified-channel-no-local-exit' end
    end
    -- The adapter must leave existing critical escape available on unknown
    -- inputs. No new movement, spell or TP order is authorized by this result.
    return nil, 'no-verified-option'
end

return M
