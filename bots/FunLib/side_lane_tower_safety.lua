local Safety = {}

-- Replace the fixed proximity trigger only for normal side-lane farming
-- outside a visible enemy T1's attack radius, not for dives or other modes.
function Safety.CanKeepLane(J, unit, tower, enemies)
    local lane = unit:GetAssignedLane()
    if unit:GetActiveMode() ~= BOT_MODE_LANING or (lane ~= LANE_TOP and lane ~= LANE_BOT)
        or not J.IsValidBuilding(tower) or not tower:CanBeSeen()
        or J.GetHP(unit) < 0.65 or unit:WasRecentlyDamagedByAnyHero(2)
    then
        return false
    end
    local name = tower:GetUnitName()
    local suffix = lane == LANE_TOP and '_tower1_top' or '_tower1_bot'
    if string.sub(name, -#suffix) ~= suffix then
        return false
    end
    local range = tower:GetAttackRange()
    local focus = tower:GetAttackTarget()
    if not range or range <= 0 or focus == nil or focus == unit or GetUnitToUnitDistance(unit, tower) <= range + 100 then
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

return Safety
