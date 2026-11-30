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

function M.Choose(rows, originRisk, health)
    local rank
    for _, row in ipairs(rows) do
        local lateral = row.lateral == true
        local away = lateral and row.homeGain >= -110 and row.enemyGain >= 145
            or not lateral and row.homeGain >= 75 and row.enemyGain >= 110
        local better = not rank or (rank.lateral == true and not lateral)
            or (rank.lateral == true) == lateral and (row.enemyGain > rank.enemyGain
                or row.enemyGain == rank.enemyGain and row.damage < rank.damage)
        if row.visible and row.passable and row.holdsHeight and away and row.minTravelGain >= -20
            and not row.unknownContact and not row.control
            and row.damage <= math.max(0, math.min(0.06 * health, originRisk - 8))
            and better then rank = row end
    end
    return rank
end

return M
