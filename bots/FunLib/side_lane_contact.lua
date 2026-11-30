local M = {}

-- Contact is not intent. Closing must persist on the same visible pair, or
-- be backed by an immediate attack/cast. Range alone never charges this meter.
function M.Observe(s, now, key, pressure, instant)
    if not key or not pressure then
        s.key, s.since, s.confirmed = nil, nil, false
        return false
    end
    if key ~= s.key or not s.updated or now < s.updated or now - s.updated > 0.4 then
        s.key, s.since, s.confirmed = key, now, false
    end
    s.updated = now
    s.confirmed = instant or s.confirmed or now - s.since >= 0.32
    return s.confirmed
end

function M.Choose(r)
    if r.emergency then return r.point and 'yield' or 'escape' end
    if r.focus and r.mutual and not r.lastHit then return 'focus' end
    if not r.confirmed then return 'lane' end
    if r.lastHit and r.canWaitForHit then return 'lane' end
    if r.point then return r.shot and 'kite' or 'yield' end
    return 'escape'
end

return M
