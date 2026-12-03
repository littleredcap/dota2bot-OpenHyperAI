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

local function nonnegative(value)
    return type(value)=='number' and value==value and value>=0 and value<math.huge
end

-- Unit distance is center based in the calibrated Bot engine. An attack's
-- contact adds both public hulls; absent evidence retains the base range.
function M.ContactRange(base, own, target)
    if not nonnegative(base) then return 0 end
    if not nonnegative(own) or not nonnegative(target) then return base end
    return base+own+target
end

local function publicRadius(unit)
    if not unit or type(unit.CanBeSeen)~='function' or not unit:CanBeSeen()
        or type(unit.GetBoundingRadius)~='function' then return nil end
    local ok,value=pcall(unit.GetBoundingRadius,unit)
    if ok and nonnegative(value) then return value end
end

function M.Reach(attacker,target)
    if not attacker or attacker.CanBeSeen and not attacker:CanBeSeen() then return 0 end
    return M.ContactRange(attacker:GetAttackRange(),publicRadius(attacker),publicRadius(target))
end

-- A committed release and a second windup cannot occupy the same attack.
function M.AfterCommittedSwing(impact, release, committedRelease, interval)
    if committedRelease <= 0 then return impact end
    local flight = math.max(0, impact - release)
    return math.max(impact, committedRelease + interval + flight)
end

return M
