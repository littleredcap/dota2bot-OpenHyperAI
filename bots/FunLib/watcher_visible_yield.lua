-- A short defensive relocation is not a general override of the native mode.
local M = {}

-- Rotate away from the closest known contact rather than assuming the route
-- toward our fountain always improves separation. A caller still validates
-- every point, all contacts, and the very small side-step budget.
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
