local Safety = {}
local LaneBuffer = 100

local function VisibleMatchingSideT1(J, lane, tower)
    if (lane ~= LANE_TOP and lane ~= LANE_BOT) or not J.IsValidBuilding(tower)
        or not tower:CanBeSeen() then return false end
    local suffix = lane == LANE_TOP and '_tower1_top' or '_tower1_bot'
    return string.sub(tower:GetUnitName(), -#suffix) == suffix
end

-- Replace the fixed proximity trigger only for normal side-lane farming
-- outside a visible enemy T1's attack radius, not for dives or other modes.
function Safety.CanKeepLane(J, unit, tower, enemies)
    local lane = unit:GetAssignedLane()
    if unit:GetActiveMode() ~= BOT_MODE_LANING or not VisibleMatchingSideT1(J, lane, tower)
        or J.GetHP(unit) < 0.65 or unit:WasRecentlyDamagedByAnyHero(2)
    then
        return false
    end
    local range = tower:GetAttackRange()
    local focus = tower:GetAttackTarget()
    if type(range) ~= 'number' or range <= 0 or focus == nil or focus == unit or GetUnitToUnitDistance(unit, tower) <= range + LaneBuffer then
        return false
    end
    for _, enemy in ipairs(enemies) do
        if J.IsValidHero(enemy) and enemy:CanBeSeen()
            and (GetUnitToUnitDistance(unit, enemy) <= 500 or enemy:GetAttackTarget() == unit)
        then
            return false
        end
    end
    return true
end

function Safety.Enabled(J)
    return type(J.Customize) == 'table' and J.Customize.TestSideLaneTowerRadius == true
end

function Safety.ShouldEscape(J, unit, tower, enemies)
    return not Safety.Enabled(J) or not Safety.CanKeepLane(J, unit, tower, enemies)
end

-- Parameter of the last safe move on the current segment. Clip against the
-- first circle entry, including a chord whose final endpoint is outside.
-- No new retreat: an already-inside hero can walk straight out.
function Safety.LaneFrontFraction(origin, point, center, radius)
    local x, y = origin.x - center.x, origin.y - center.y
    local dx, dy = point.x - origin.x, point.y - origin.y
    local a = dx * dx + dy * dy
    if a <= 1 then return 1 end
    local b = x * dx + y * dy
    local c = x * x + y * y - radius * radius
    if c <= 0 then
        if b >= 0 then return 1 end
        return nil
    end
    if b >= 0 then return 1 end
    local t = math.min(1, -b / a)
    if c + 2 * b * t + a * t * t >= 0 then return 1 end
    local length = math.sqrt(a)
    local fraction = (-b - math.sqrt(math.max(0, b * b - a * c))) / a - 35 / length
    if fraction * length < 75 then return nil end
    return fraction
end

function Safety.PlanLaneFront(J, unit, tower, point, enemies)
    if not Safety.Enabled(J) or unit:GetActiveMode() ~= BOT_MODE_LANING then return point end
    local lane = unit:GetAssignedLane()
    if not VisibleMatchingSideT1(J, lane, tower) then return point end
    local range = tower:GetAttackRange()
    if type(range) ~= 'number' or range <= 0 then return point end
    local origin = unit:GetLocation()
    local fraction = Safety.LaneFrontFraction(origin, point, tower:GetLocation(), range + LaneBuffer)
    if fraction == 1 then return point end
    if fraction == nil then return nil, 'no-room' end
    local function sample(t)
        return Vector(origin.x + (point.x - origin.x) * t, origin.y + (point.y - origin.y) * t,
            origin.z + (point.z - origin.z) * t)
    end
    local step, middle = sample(fraction), sample(fraction * 0.5)
    if not IsLocationVisible(step) or not IsLocationVisible(middle)
        or not IsLocationPassable(step) or not IsLocationPassable(middle)
        or not J.CanAdvanceSideLaneStep(unit, lane, step, point, enemies, 'fallback')
    then return nil, 'unsafe-step' end
    return step, 'clipped'
end

return Safety
