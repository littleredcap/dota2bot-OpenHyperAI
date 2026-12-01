-- One retry window for ordinary side-lane cargo. This never decides
-- whether a route is safe: the existing live route and recall gates still win.
local M = {}
local maximumHistory = 8

function M.NoteDispatch(state, trip, accepted)
    if accepted ~= true or not trip then return state end
    state = state or {returns={}}
    state.active = trip
    return state
end

function M.NoteRecall(state, now, reason, accepted)
    if not state or not state.active or accepted ~= true then return end
    local active = state.active
    state.active = nil
    local seconds = now - active.at
    if reason ~= 'delivery-route' or seconds < 0 or seconds > 6 then return end
    active.returnedAt = now
    local returns = state.returns
    returns[#returns+1] = active
    if #returns > maximumHistory then table.remove(returns, 1) end
end

function M.GetHoldUntil(state, proposal, distance)
    if not state or proposal.value <= 0 or distance(proposal.from, proposal.to) < 3200 then return nil end
    local hits, latest = 0, 0
    for _, past in ipairs(state.returns) do
        local age = proposal.at - past.returnedAt
        if age >= 0 and age <= 40 and proposal.value == past.value
            and distance(proposal.from, past.from) <= 1200 and distance(proposal.to, past.to) <= 800 then
            hits = hits + 1
            latest = math.max(latest, past.returnedAt)
        end
    end
    if hits >= 2 and proposal.at < latest + 10 then return latest + 10 end
end

return M
