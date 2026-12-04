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
function Safety.TowerBoundary(tower)
    local attack = tower:GetAttackRange()
    if type(attack) == 'number' and attack > 0 then return attack + LaneBuffer, attack end
end

-- Both mode bids read this same observation. The search distance is only
-- discovery; it is never a reason to abandon a stationary on-lane attack.
-- Nil means the trial cannot classify this context and legacy still owns it.
function Safety.SharedEarlyTowerBid(J, unit)
    local cfg = J.Customize
    if type(cfg) ~= 'table' or cfg.TestUnifiedSideTowerBid ~= true then return nil end
    local now, lane = DotaTime(), unit:GetAssignedLane()
    -- The callers also have level-based guards after five minutes. Keep this
    -- one physical observation until laning ends, rather than handing those
    -- guards back a larger discovery radius midway through the same wave.
    if now <= 0 or unit:GetLevel() > 10
        or (lane ~= LANE_TOP and lane ~= LANE_BOT) or not J.IsInLaningPhase(unit) then return nil end
    -- The consumers decide combat/chase/defense separately. Tower reach is
    -- the same physical observation in every selected engine mode.
    for _, tower in ipairs(unit:GetNearbyTowers(1200,true)) do
        if VisibleMatchingSideT1(J, lane, tower) then
            local boundary, attack = Safety.TowerBoundary(tower)
            if not boundary then return nil end
            local distance = GetUnitToUnitDistance(unit,tower)
            local focus = tower:GetAttackTarget()
            if focus == unit then return 2,'tower-focus',distance,boundary end
            if distance <= boundary and unit:WasRecentlyDamagedByTower(1.5) then
                return 2,'recent-tower-hit',distance,boundary
            end
            if distance <= attack then return 2,'inside-attack-range',distance,boundary end
            if distance <= boundary and not focus then return 2,'unobserved-focus-in-buffer',distance,boundary end
            return 0,distance <= boundary and 'observed-buffer' or 'outside-tower-reach',distance,boundary
        end
    end
    return nil
end

function Safety.CanKeepLane(J, unit, tower, enemies)
    local lane = unit:GetAssignedLane()
    if unit:GetActiveMode() ~= BOT_MODE_LANING or not VisibleMatchingSideT1(J, lane, tower)
        or J.GetHP(unit) < 0.65 or unit:WasRecentlyDamagedByAnyHero(2)
    then
        return false
    end
    local boundary = Safety.TowerBoundary(tower)
    local focus = tower:GetAttackTarget()
    if not boundary or focus == nil or focus == unit or GetUnitToUnitDistance(unit, tower) <= boundary then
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
    local boundary = Safety.TowerBoundary(tower)
    if not boundary then return point end
    local origin = unit:GetLocation()
    local fraction = Safety.LaneFrontFraction(origin, point, tower:GetLocation(), boundary)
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

-- Diagnostics only: after a rejected default direction, ask whether a short
-- lateral step can actually improve a visible contact point.  This returns
-- evidence to the existing lane owner; it never issues or preserves an order.
function Safety.ObserveRejectedLaneFront(J, unit, tower, enemies)
    local lane = unit:GetAssignedLane()
    if not Safety.Enabled(J) or unit:GetActiveMode() ~= BOT_MODE_LANING
        or not VisibleMatchingSideT1(J, lane, tower) then return nil, 'context' end
    if unit:IsCastingAbility() or unit:IsChanneling() or unit:IsUsingAbility() or unit:IsRooted()
        or J.IsDisabled(unit) or J.IsRetreating(unit) or J.HasPendingLaningLastHit(unit)
        or J.GetHP(unit) < 0.62 or unit:WasRecentlyDamagedByAnyHero(1.5)
        or tower:GetAttackTarget() == unit then return nil, 'committed-or-threatened' end

    local origin, center, radius = unit:GetLocation(), tower:GetLocation(), Safety.TowerBoundary(tower)
    if not radius then return nil, 'unknown-radius' end
    local function distance(a,b)
        return math.sqrt((a.x-b.x)^2 + (a.y-b.y)^2)
    end
    if distance(origin, center) <= radius then return nil, 'inside-guard' end

    local target, gap
    for _, creep in ipairs(unit:GetNearbyLaneCreeps(1500, true)) do
        if J.IsValid(creep) and creep:CanBeSeen() and J.CanBeAttacked(creep) then
            local at = creep:GetLocation()
            local d = distance(origin, at)
            if IsLocationVisible(at) and (gap == nil or d < gap) then target, gap = at, d end
        end
    end
    if target == nil then return nil, 'no-visible-wave' end
    local reach = unit:GetAttackRange()
    if gap < reach + 85 or gap > reach + 740 then return nil, 'already-near-or-unreachable', gap end

    local dx, dy = (target.x-origin.x)/gap, (target.y-origin.y)/gap
    local speed, health = math.max(1, unit:GetCurrentMovementSpeed()), unit:GetHealth()
    local best, bestGap, bestDamage = nil, math.huge, math.huge
    local feasible = 0
    for _, forward in ipairs({140, 240, 325}) do
        for _, offset in ipairs({150, -150, 260, -260}) do
            local p = Vector(origin.x+dx*forward-dy*offset,origin.y+dy*forward+dx*offset,origin.z)
            local remaining, travel = distance(target,p), distance(origin,p)
            if remaining + 105 <= gap and remaining <= reach + 360 and travel <= 425
                and Safety.LaneFrontFraction(origin,p,center,radius) == 1 then
                local allowed, maxDamage = true, 0
                for _, t in ipairs({0.25,0.5,0.75,1}) do
                    local sample = Vector(origin.x+(p.x-origin.x)*t,origin.y+(p.y-origin.y)*t,origin.z)
                    if not IsLocationVisible(sample) or not IsLocationPassable(sample)
                        or GetHeightLevel(sample) ~= GetHeightLevel(origin) then allowed=false; break end
                    local damage, control = J.GetVisibleThreatAt(unit,enemies,sample,t*travel/speed+0.45,true)
                    if control or damage > health*0.08 then allowed=false; break end
                    maxDamage=math.max(maxDamage,damage)
                end
                if allowed then
                    feasible=feasible+1
                    if remaining<bestGap or (remaining==bestGap and maxDamage<bestDamage) then
                        best,bestGap,bestDamage=p,remaining,maxDamage
                    end
                end
            end
        end
    end
    if not best then return nil, 'no-qualified-step', gap end
    return best, 'visible-contact-step', gap, bestGap, bestDamage, feasible
end


-- Execute only as the final lane owner when no higher-priority action exists.
-- A rejected slot must not become a sequence of fresh move orders.
function Safety.MayIssueReposition(status, action, now, lastIssued)
    return (status == 'no-room' or status == 'unsafe-step') and BOT_ACTION_TYPE_IDLE ~= nil
        and action == BOT_ACTION_TYPE_IDLE and now >= 25 and now < 600
        and (lastIssued == nil or now >= lastIssued + 12)
end


return Safety
