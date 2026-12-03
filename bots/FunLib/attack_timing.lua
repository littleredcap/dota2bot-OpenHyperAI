-- Shared conversion of the public base attack point and attack speed.
-- Keep the existing multiplier/percent compatibility used by lane forecasts.
local M = {}

function M.Speed(value)
    if value > 10 then value = value / 100 end
    return math.max(0.1, value)
end

function M.Windup(basePoint, attackSpeed)
    return basePoint / M.Speed(attackSpeed)
end

return M
