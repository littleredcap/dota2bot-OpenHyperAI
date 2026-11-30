local M = {}

local STALL_SECONDS = 4
local ACTIVE_GRACE_SECONDS = 2
local MAX_INTERRUPTION_CREDIT = 8

-- Only an explicit handoff pauses the clock. Never refund an order or let
-- mode churn keep an attempt alive indefinitely.
function M.Suspend(s, now)
    if s and now >= s.started and not s.suspendedAt then
        s.suspendedAt = now
    end
end

-- The status transition is evidence that the target disappeared, not proof of
-- which player picked it up. An order or an idle action is not a receipt.
function M.Step(s, now, available, picking, near)
    if s and now < s.started then s = nil end
    if available == false then
        return nil, s and 'status-changed' or 'unavailable'
    end
    if not s then
        if not near then return nil, 'approach' end
        if available ~= true then return nil, 'unavailable' end
        if picking then return {started = now, last = now, orders = 1}, 'pending-engine-action' end
        return {started = now, last = now, orders = 1}, 'submit'
    end
    if s.suspendedAt then
        local credit = s.interruptionCredit or 0
        s.interruptionCredit = math.min(MAX_INTERRUPTION_CREDIT, credit + math.max(0, now - s.suspendedAt))
        s.suspendedAt = nil
    end
    local elapsed = now - s.started - (s.interruptionCredit or 0)
    if elapsed >= STALL_SECONDS then
        if near and picking and elapsed < STALL_SECONDS + ACTIVE_GRACE_SECONDS then
            return s, 'pending-engine-action'
        end
        return nil, 'unconfirmed'
    end
    if not near then return s, 'approach' end
    if available == true and not picking and s.orders == 1 and now - s.last >= 1.35 then
        s.orders, s.last = 2, now
        return s, 'retry'
    end
    return s, picking and 'pending-engine-action' or 'await-receipt'
end

return M
