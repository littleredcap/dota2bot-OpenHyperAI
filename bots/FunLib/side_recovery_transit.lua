-- Bounded ownership handoff: observe a real recovery trip, never choose a route.
local Transit = {}
local maxTrip, lease = 30, 2.0
function Transit.CanArm(now)
    return now >= 240 and now < 600
end

function Transit.MayTrack(state, now)
    return Transit.CanArm(now) or (state ~= nil and Transit.CanArm(state.started)
        and now >= state.started and now < state.started + maxTrip)
end


function Transit.Observe(state, now, homeDistance, escaping, criticalHit)
    if state and (now < state.started or now - state.started > maxTrip) then state = nil end
    if not escaping then return state end
    if not state and not criticalHit then return nil end
    if not state then
        return {started=now, at=now, distance=homeDistance, untilTime=now}
    end
    if now - state.at >= 0.35 then
        -- Movement speed or a mode bid alone is not evidence of a trip.
        local change = state.distance - homeDistance
        if change >= 55 and change <= 900 then
            state.untilTime = math.min(state.started + maxTrip, now + lease)
        elseif change < -55 or change > 900 then
            state.untilTime = now
        end
        state.at, state.distance = now, homeDistance
    end
    return state
end

function Transit.Keep(state, now, moving, headingHome, recoverableOnLane, distant)
    return state ~= nil and now >= state.started and now < state.untilTime
        and moving and headingHome and distant and not recoverableOnLane
end

-- Preserve a real critical retreat from a routine mode bid; never start
-- retreat from this function or outrank an emergency/active intervention.
function Transit.DesireFloor(current, keepsConfirmedTravel, critical, inRetreat, localRecovery)
    if keepsConfirmedTravel and critical and inRetreat and not localRecovery then
        return math.max(current, 0.86)
    end
    return current
end

return Transit
