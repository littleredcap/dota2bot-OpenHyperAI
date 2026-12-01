-- A short defensive relocation is not a general override of the native mode.
local M = {}

-- Rotate away from the closest known contact rather than assuming the route
-- toward our fountain always improves separation. A caller still validates
-- every point, all contacts, and the very small side-step budget.
-- Origin risk is a projected upper bound, not a command to stay put.
-- Only assess a short, previously traversed reverse route; assessment is
-- never itself permission to issue an order.
function M.MayExamineDanger(enabled, hasTrail, knownContacts, activelyTargeted)
    return enabled == true and hasTrail and knownContacts == 1 and not activelyTargeted
end

function M.ClipInboundLength(origin, point, fountain, limit, distance, towards)
    local home = distance(origin,fountain)
    local low, high = 0, limit
    if distance(towards(origin,point,limit),fountain) <= home+245 then return limit end
    for _=1,7 do
        local mid=(low+high)*0.5
        if distance(towards(origin,point,mid),fountain) <= home+245 then low=mid else high=mid end
    end
    return low
end

function M.LateralPoints(origin, enemy, vector)
    local dx, dy = origin.x - enemy.x, origin.y - enemy.y
    local length = (dx * dx + dy * dy)^0.5
    if length < 100 then return {} end
    dx, dy = dx * 325 / length, dy * 325 / length
    return {
        vector(origin.x + dx * 0.56 - dy * 0.83, origin.y + dy * 0.56 + dx * 0.83, origin.z),
        vector(origin.x + dx * 0.56 + dy * 0.83, origin.y + dy * 0.56 - dx * 0.83, origin.z),
    }
end

-- The same acceptance rule serves selection, revalidation and diagnostics.
function M.Rejection(row, originRisk, health)
    local homeMin = row.inbound and -245 or row.lateral and -110 or 75
    local enemyMin = (row.inbound or row.lateral) and 145 or 110
    -- Once owned and already moving, a shorter remaining step cannot be
    -- required to produce the full initial separation a second time.
    if row.inbound and row.remaining then enemyMin = math.max(20,row.remaining*0.28) end
    if not row.visible then return 'not-visible' end
    if not row.passable then return 'not-passable' end
    if not row.holdsHeight then return 'height-change' end
    if row.unknownContact then return 'untracked-contact-or-tower' end
    if row.control then return 'control' end
    if row.minTravelGain < -20 then return 'crosses-threat' end
    if row.homeGain < homeMin then return 'home-drift' end
    if row.enemyGain < enemyMin then return 'insufficient-separation' end
    if row.damage > math.max(0, math.min(0.06 * health, originRisk - 8)) then return 'damage' end
    return nil
end

-- Measure movement against the contiguous observation clock. The idle
-- anchor can be older than the latest sampled frame and never sets speed.
function M.TrackTrail(previous, trail, now, point, speed, distance)
    local sample = {location=point,at=now}
    if not previous then return sample,{} end
    local elapsed = now - previous.at
    if elapsed < 0 or elapsed > 1.9 then return sample,{} end
    if elapsed < 0.45 then return previous,trail end
    local moved = distance(previous.location,point)
    if moved > math.min(700,speed*elapsed+55) then return sample,{} end
    trail = trail or {}
    for i=#trail,1,-1 do if now-trail[i].at > 13 then table.remove(trail,i) end end
    if moved >= 65 and (#trail == 0 or distance(trail[1].location,previous.location) >= 95) then
        table.insert(trail,1,previous)
        if #trail > 4 then table.remove(trail) end
    end
    return sample,trail
end

function M.Choose(rows, originRisk, health)
    local rank, priority
    for _, row in ipairs(rows) do
        local order = row.inbound and 3 or row.lateral and 2 or 1
        local better = not rank or order < priority
            or order == priority and (row.enemyGain > rank.enemyGain
                or row.enemyGain == rank.enemyGain and row.damage < rank.damage)
        if better and not M.Rejection(row, originRisk, health) then rank, priority = row, order end
    end
    return rank
end

return M
