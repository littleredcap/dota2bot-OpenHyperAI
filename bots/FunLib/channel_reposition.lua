-- Budget a stationary defensive channel against actual incoming commitment.
-- Percentage of maximum health alone never decides it.
local M = {}
function M.ShouldReposition(f)
    if not f.confirmed or not f.route then return false end
    local urgency = f.windup or f.damage >= f.health * 0.46
        or f.recentLoss >= math.min(f.maxHealth * 0.18, f.health * 0.26)
    if f.elapsed < 1.35 then return urgency end
    if urgency then return true end
    if f.cover then return false end
    return f.damage >= f.health * 0.22
        or f.recentLoss >= math.min(f.maxHealth * 0.10, f.health * 0.16)
end
function M.SafeRoute(route, danger, health)
    return route.visible and route.passable and not route.control and not route.unknown
        and route.enemyGain >= 85 and route.crossGain >= -25
        and route.damage <= math.min(math.max(0,danger*0.65),health*0.19)
end
return M
