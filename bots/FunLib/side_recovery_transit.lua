-- Bounded ownership handoff: observe a real recovery trip, never choose a route.
local Transit = {}
local maxTrip, lease = 30, 2.0
local minProgress, maxStep = 55, 900
function Transit.CanArm(now)
    return now >= 40 and now < 600
end

function Transit.IsCurrent(state, now)
    return state ~= nil and Transit.CanArm(state.started)
        and now >= state.started and now < state.started + maxTrip
end

function Transit.MayTrack(state, now)
    return Transit.CanArm(now) or Transit.IsCurrent(state, now)
end


function Transit.Observe(state, now, homeDistance, escaping, departure)
    if state and (now < state.started or now - state.started > maxTrip) then state = nil end
    if not escaping then return state end
    if not state and not departure then return nil end
    if not state then
        return {started=now, at=now, distance=homeDistance, untilTime=now,
            departure=type(departure)=='string' and departure or 'critical-hit'}
    end
    if now - state.at >= 0.35 then
        -- Movement speed or a mode bid alone is not evidence of a trip.
        local change = state.distance - homeDistance
        if change >= minProgress and change <= maxStep then
            state.untilTime = math.min(state.started + maxTrip, now + lease)
        elseif change < -minProgress or change > maxStep then
            state.untilTime = now
        end
        state.at, state.distance = now, homeDistance
    end
    return state
end

-- Keep only a walk proved by the live progress lease. A linear prediction is
-- not the native path: it can cross impassable terrain while the actual path
-- goes around it. Apply the same observed reversal/jump bounds before either
-- consumer yields; this neither renews the lease nor chooses a destination.
function Transit.FollowsObservedProgress(state, homeDistance)
    local previous = state and state.distance
    if type(previous) ~= 'number' or type(homeDistance) ~= 'number'
        or previous ~= previous or homeDistance ~= homeDistance
        or previous < 0 or homeDistance < 0 or previous == math.huge or homeDistance == math.huge then
        return false, 'no-progress-distance'
    end
    local change = previous - homeDistance
    if change < -minProgress then return false, 'observed-away' end
    if change > maxStep then return false, 'position-jump' end
    return true
end

function Transit.Keep(state, now, moving, headingHome, recoverableOnLane, distant)
    return Transit.IsCurrent(state,now) and now < state.untilTime
        and moving and headingHome and distant and not recoverableOnLane
end

-- Ownership has already checked progress, expiry, recovery and interruptions.
-- Do not add a second set of mode/health/regen gates here: Lane defers to
-- precisely this owner too. This never arms a trip or dispatches movement.
function Transit.DesireFloor(current, ownsConfirmedTrip)
    if ownsConfirmedTrip then
        return math.max(current, 0.86)
    end
    return current
end

return Transit
