-- A short defensive relocation is not a general override of the native mode.
local M = {}

function M.Choose(rows, originRisk, health)
    local rank
    for _, row in ipairs(rows) do
        if row.visible and row.passable and row.holdsHeight and row.homeGain >= 75
            and row.enemyGain >= 110 and row.minTravelGain >= -20
            and not row.unknownContact and not row.control
            and row.damage <= math.max(0, math.min(0.06 * health, originRisk - 8))
            and (not rank or row.enemyGain > rank.enemyGain
                or (row.enemyGain == rank.enemyGain and row.damage < rank.damage)) then
            rank = row
        end
    end
    return rank
end

return M
