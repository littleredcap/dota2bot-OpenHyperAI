local M = {}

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
    if now - s.started >= 4 then return nil, 'unconfirmed' end
    if not near then return s, 'approach' end
    if available == true and not picking and s.orders == 1 and now - s.last >= 1.35 then
        s.orders, s.last = 2, now
        return s, 'retry'
    end
    return s, picking and 'pending-engine-action' or 'await-receipt'
end

return M
