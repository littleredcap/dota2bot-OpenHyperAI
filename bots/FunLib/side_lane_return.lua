-- Planning only. Native navigation and the selected caller own execution.
local M = {}
M.Revision = 'recovery-leg-chain-v7'
local maxLegSeconds, arrivalMargin = 14, 0.8

-- Recovery completion and return admission must use the same body budget.
function M.BodyReady(J, bot)
    return J.GetHP(bot) >= (J.IsCore(bot) and 0.58 or 0.65)
end

local function context(J, E, bot, lane, opening)
    local now = E.DotaTime()
    if (lane ~= E.LANE_TOP and lane ~= E.LANE_BOT) or now < 0 or (now < 40 and not opening)
        or not J.IsInLaningPhase(bot) then return nil, 'inactive-lane' end
    local core = J.IsCore(bot)
    local unified=E.unifiedOrdinary==true
    -- This only admits geometry for a low-body proposal. Its selected caller
    -- must separately certify the exact short leg with zero damage/control.
    local localRecovery=unified and E.localRecoveryReturn==true
    local outerHeld=(bot.ohaOuterTowerHoldUntil or 0)>now
    -- The unified arbiter has already delegated genuinely acquired defense.
    -- An old unselected formation proposal is no longer a return owner.
    if unified then outerHeld=false end
    if outerHeld and bot.ohaNativeSideLaneHandoff==true and J.Customize
        and J.Customize.TestSideLaneDefenseWalk==true and E.IsDefenseSelected then
        outerHeld=E.IsDefenseSelected(bot,bot._defend and bot._defend.waveClearLane,E)~=false
    end
    if not localRecovery and not M.BodyReady(J, bot) or not core and bot:GetAttackRange() < 310
        or not bot.DistanceFromFountain or bot:WasRecentlyDamagedByAnyHero(2)
        or bot:HasModifier('modifier_teleporting') or J.IsDisabled(bot)
        or outerHeld or not E.GetUnitList then return nil, 'body-unready' end
    local fountainDistance = bot:DistanceFromFountain()
    local recovered = fountainDistance < 1300 and J.GetHP(bot) > 0.90 and J.GetMP(bot) > 0.80
    if fountainDistance < 1000 and not recovered then return nil, 'fountain-recovery' end
    local supply, courier = bot.ohaLaneSupply, bot.theCourier
    if supply and not supply.proactive and supply.waitUntil > now and (bot.ohaCourierUnsafeUntil or 0) <= now
        and courier and not courier:IsNull() and courier:IsAlive()
        and (supply.item ~= 'item_clarity' or J.GetHP(bot) < 0.68) then return nil, 'delivery-hold' end
    local team, origin = bot:GetTeam(), bot:GetLocation()
    local tower = E.GetTower(team, lane == E.LANE_TOP and E.TOWER_TOP_1 or E.TOWER_BOT_1)
    if not J.IsValidBuilding(tower) then return nil, 'tower-missing' end
    local early = now < (J.IsModeTurbo() and 480 or 600)
    if not early and not J.IsInRange(bot, tower, 2800) then return nil, 'late-too-far' end
    local returning = early and (now < 40 and opening or recovered or (bot.ohaSideLaneReturnUntil or 0) > now)
    local unifiedBehind=false
    if unified then
        local direction=team==E.TEAM_RADIANT and 1 or -1
        unifiedBehind=(E.GetAmountAlongLane(lane,origin).amount-E.GetAmountAlongLane(lane,tower:GetLocation()).amount)*direction<0
        if unifiedBehind then returning=true end
    end
    local partner = J.GetLanePartner(bot, true)
    local partnerReady = J.IsValidHero(partner) and J.GetHP(partner) >= 0.60
        and not J.IsDisabled(partner) and not J.IsRetreating(partner) and not partner:HasModifier('modifier_teleporting')
    if not core and not returning and (not J.IsValidHero(partner) or not J.IsCore(partner)) then return nil, 'partner-missing' end
    local hub, wave, distance = tower:GetLocation(), nil, (core or returning) and 20000 or 4800
    local behindTower = unifiedBehind
    if returning and not unified then
        local here = E.GetAmountAlongLane(lane, origin).amount
        local shelter = E.GetAmountAlongLane(lane, hub).amount
        local direction = team == E.TEAM_RADIANT and 1 or -1
        behindTower = (here - shelter) * direction < 0
    end
    local front = E.GetLaneFrontLocation(team, lane, 0)
    for _, creep in ipairs(E.GetUnitList(E.UNIT_LIST_ENEMY_CREEPS)) do
        if J.IsValid(creep) and creep:CanBeSeen()
            and (J.IsKeyWordUnit('npc_dota_creep_', creep) or J.IsKeyWordUnit('_siege', creep))
            and E.GetAmountAlongLane(lane, creep:GetLocation()).distance <= 525
            and E.GetUnitToUnitDistance(creep, tower) <= 3200
            and E.GetUnitToLocationDistance(creep, front) <= 1600 then
            local gap = E.GetUnitToUnitDistance(bot, creep)
            if gap < distance then wave, distance = creep, gap end
        end
    end
    if not wave then
        if not returning then return nil, 'no-visible-wave' end
        -- An absent wave permits transit from home, not a recall from an
        -- already reached lane. Retreat remains a separate qualified duty.
        if not behindTower then return nil, 'already-in-lane' end
        distance = E.GetUnitToUnitDistance(bot, tower)
    end
    if distance <= math.max(600, bot:GetAttackRange() + 370) then
        return nil, wave and 'wave-contact' or 'tower-covered'
    end
    local point = wave and wave:GetLocation() or hub
    local covered = J.IsValidHero(partner) and J.GetHP(partner) >= 0.50 and not J.IsDisabled(partner)
        and not partner:HasModifier('modifier_teleporting') and not J.IsRetreating(partner)
        and E.GetUnitToLocationDistance(partner, point) <= 1050
    local distanceToTower = J.GetLocationToLocationDistance(point, hub)
    local towerOnly = not wave or not core and (not partnerReady or not covered or distance > 2200)
    if towerOnly then
        if not localRecovery and J.GetHP(bot) < 0.75
            or not returning and (distanceToTower > 1750 or not J.IsInRange(partner, tower, 800)) then
            return nil, 'tower-return-unready'
        end
        if J.IsInRange(bot, tower, 650) then return nil, 'tower-covered' end
    end
    local hasLaneCover = false
    for _, creep in ipairs(E.GetUnitList(E.UNIT_LIST_ALLIED_CREEPS)) do
        if J.IsValid(creep) and string.find(creep:GetUnitName(), 'npc_dota_creep_', 1, true)
            and E.GetUnitToLocationDistance(creep, point) <= 700 then hasLaneCover = true; break end
    end
    local native = bot.ohaNativeSideLaneHandoff == true or unified
    local speed
    if native then
        local ok
        if type(bot.GetCurrentMovementSpeed) == 'function' then ok, speed = pcall(bot.GetCurrentMovementSpeed, bot) end
        if not ok or type(speed) ~= 'number' or speed ~= speed or speed <= 0 or speed == math.huge then
            return nil, 'movement-speed-unknown'
        end
    end
    return {bot=bot, lane=lane, now=now, origin=origin, tower=tower, hub=hub, point=point, distance=distance,
        native=native, speed=speed, window=localRecovery and 2.5 or maxLegSeconds,localRecovery=localRecovery,
        team=team, returning=returning, behindTower=behindTower, recovered=recovered and early, towerOnly=towerOnly,
        distanceToTower=distanceToTower, sheltered=not towerOnly and (covered or hasLaneCover),
        radius=covered and 775 or 950,
        enemyTower=E.GetTower(E.GetOpposingTeam(), lane == E.LANE_TOP and E.TOWER_TOP_1 or E.TOWER_BOT_1)}
end

local function same(J, a, b)
    return a and J.GetLocationToLocationDistance(a, b) <= 1
end

-- Endpoint traversability is a navigation prerequisite. A geometric midpoint
-- is a threat sample, not a promise that the native path traverses that cell.
local function safeStep(J, E, c, step, radius)
    if not E.IsLocationPassable(step) then return false, 'endpoint-blocked' end
    if not E.IsLocationVisible(step) then return false, 'endpoint-unseen' end
    if J.IsValidBuilding(c.enemyTower) and E.GetUnitToLocationDistance(c.enemyTower, step) <= 1050 then
        return false, 'enemy-tower'
    end
    local travel = E.GetUnitToLocationDistance(c.bot, step)
    local middle = travel > 0 and J.VectorTowards(c.origin, step, travel * 0.5) or c.origin
    if #J.GetEnemiesNearLoc(c.origin, radius) > 0 then return false, 'visible-threat-origin' end
    if #J.GetEnemiesNearLoc(middle, radius) > 0 then return false, 'visible-threat-middle' end
    if #J.GetLastSeenEnemiesNearLoc(middle, radius) > 0 then return false, 'lastseen-threat-middle' end
    if #J.GetEnemiesNearLoc(step, radius) > 0 then return false, 'visible-threat-endpoint' end
    if #J.GetLastSeenEnemiesNearLoc(step, radius) > 0 then return false, 'lastseen-threat-endpoint' end
    return true
end

local function candidates(J, E, c, held)
    local entries = {}
    local function add(point, radius, anchor, fresh, keep, label)
        entries[#entries+1] = {point=point, radius=radius, anchor=anchor, fresh=fresh, keep=keep, label=label}
    end
    local function advances(point, margin)
        return J.GetLocationToLocationDistance(point, c.point) + margin < c.distance
    end
    if held and c.sheltered and advances(held, 0) then add(held, c.radius, nil, false, true, 'held') end
    local offsets = c.towerOnly and {math.max(c.distanceToTower, 825)}
        or c.sheltered and {math.max(500, c.bot:GetAttackRange() + 120), 825, 1125, 1325}
        or {c.distanceToTower > 1050 and c.distanceToTower or 825, 1325}
    for i, offset in ipairs(offsets) do
        local step = c.distanceToTower > offset + 70 and J.VectorTowards(c.point, c.hub, offset) or c.hub
        add(step, c.radius, nil, advances(step, 90), same(J, held, step) and advances(step, 0), 'front'..i)
    end
    if c.returning then
        local canAcquireRear = c.behindTower and not J.IsInRange(c.bot, c.tower, 2400)
        local rear = J.AdjustLocationWithOffsetTowardsFountain(c.hub, 850)
        add(rear, 950, c.tower, canAcquireRear, c.behindTower and same(J, held, rear), 'rear')
        local towerDistance = E.GetUnitToUnitDistance(c.bot, c.tower)
        local rearTowers = c.lane == E.LANE_TOP and {E.TOWER_TOP_2,E.TOWER_TOP_3} or {E.TOWER_BOT_2,E.TOWER_BOT_3}
        for i, id in ipairs(rearTowers) do
            local anchor = E.GetTower(c.team, id)
            if J.IsValidBuilding(anchor) then
                local step, gap = anchor:GetLocation(), E.GetUnitToUnitDistance(anchor, c.tower)
                add(step, 950, anchor, canAcquireRear and gap + 225 < towerDistance,
                    c.behindTower and same(J, held, step) and gap < towerDistance, 'rear-tower'..i)
            end
        end
    end
    return entries
end

-- A distant intent can lose allied vision while a real local transit leg
-- remains available. Vision range only bounds proposals: actual visibility,
-- traversability and the original threat checks still decide permission.
local function nativeLeg(J, E, c, point)
    local distance = E.GetUnitToLocationDistance(c.bot, point)
    local limit = c.speed * math.max(0, c.window - arrivalMargin)
    if distance > limit then point = J.VectorTowards(c.origin, point, limit) end
    if E.IsLocationVisible(point) then return point end
    if type(c.bot.GetCurrentVisionRange) ~= 'function' then return point end
    local ok, vision = pcall(c.bot.GetCurrentVisionRange, c.bot)
    if not ok or type(vision) ~= 'number' or vision ~= vision or vision <= 0 or vision == math.huge then return point end
    local length = math.min(distance, limit, vision)
    while length > 225 do
        local near = J.VectorTowards(c.origin, point, length)
        if E.IsLocationVisible(near) then return near end
        length = length * 0.5
    end
    return point
end

local function acquire(J, E, c, entries, failures)
    for _, entry in ipairs(entries) do
        if entry.fresh and E.GetUnitToLocationDistance(c.bot, entry.point) > 225 then
            local point = entry.point
            if c.native then point = nativeLeg(J, E, c, point) end
            local safe, why = safeStep(J, E, c, point, entry.radius)
            if E.GetUnitToLocationDistance(c.bot, point) <= 225 then safe, why = false, 'leg-too-short' end
            if safe then
                local seconds = c.native and math.min(c.window,
                    E.GetUnitToLocationDistance(c.bot, point) / c.speed + arrivalMargin) or nil
                return point, c.recovered, entry.anchor, nil, nil, seconds, c.native and entry.point or nil
            end
            failures[#failures+1] = entry.label..':'..why
        end
    end
    return nil,nil,nil,nil,#failures > 0 and table.concat(failures,'|') or 'no-progressing-step'
end

local function stopped(reason, continuing)
    local handoff = continuing and (reason == 'wave-contact' or reason == 'tower-covered' or reason == 'already-in-lane') and reason or nil
    return nil,nil,nil,handoff,reason
end

local function limitLeg(c,deadline)
    if c.native and type(deadline)=='number' and deadline==deadline and deadline<math.huge then
        c.window=math.max(0,math.min(c.window,deadline-c.now))
    end
end

function M.Acquire(J, E, bot, lane, opening, deadline)
    local c, reason = context(J, E, bot, lane, opening)
    if not c then return stopped(reason, false) end
    limitLeg(c,deadline)
    return acquire(J, E, c, candidates(J, E, c), {})
end

function M.Continue(J, E, bot, lane, held, opening, goal, deadline)
    local c, reason = context(J, E, bot, lane, opening)
    if not c then return stopped(reason, true) end
    limitLeg(c,deadline)
    local entries, failures = candidates(J, E, c, held), {}
    -- A bounded leg may end before its qualified tower/return point. Retain
    -- that exact leg while its original goal is still an eligible candidate;
    -- do not project a new rolling endpoint from each observed position.
    if c.native and goal then
        for _, entry in ipairs(entries) do
            if entry.fresh and same(J, entry.point, goal) then
                table.insert(entries, 1, {point=held, radius=entry.radius, anchor=entry.anchor,
                    keep=true, fresh=false, label='held-leg'})
                break
            end
        end
    end
    for _, entry in ipairs(entries) do
        if entry.keep then
            local safe, why
            if c.localRecovery and E.GetUnitToLocationDistance(bot,entry.point)>c.speed*math.max(0,c.window-arrivalMargin)+1 then
                safe,why=false,'local-leg-too-long'
            else safe,why=safeStep(J,E,c,entry.point,entry.radius) end
            if safe then
                local seconds = c.native and math.min(c.window,
                    E.GetUnitToLocationDistance(c.bot, held) / c.speed + arrivalMargin) or nil
                return held, c.recovered, entry.anchor, nil, nil, seconds, goal
            end
            failures[#failures+1] = entry.label..':'..why
        end
    end
    -- A fresh alternative replaces the move in the existing executor. There
    -- is no Clear, second owner, retry or extended deadline in this planner.
    return acquire(J, E, c, entries, failures)
end

return M
