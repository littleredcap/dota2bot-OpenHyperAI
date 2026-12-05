-- Lifecycle only: Begin is called exclusively after the actual defense TP
-- order is submitted. A planner/GetDesire proposal must never call Begin.
-- This module neither selects a destination nor issues any game API call.
local Handoff = {}
local submitGrace, minimumOriginDistance, arrivalRadius = 1.0, 1800, 550

local function finite(value)
    return type(value)=='number' and value==value
        and value~=math.huge and value~=-math.huge
end

local function point(value)
    return (type(value)=='table' or type(value)=='userdata')
        and finite(value.x) and finite(value.y)
end

local function release(task, reason, now)
    if type(task)=='table' then
        task.phase='released'
        task.releaseReason=reason
        task.releasedAt=finite(now) and now or nil
    end
    return nil, reason
end

function Handoff.Begin(proposal, now, originDistance)
    if type(proposal)~='table' or not finite(now)
        or not (proposal.lane==1 or proposal.lane==2 or proposal.lane==3)
        or proposal.building==nil or proposal.building==false
        or not (proposal.role=='clear' or proposal.role=='cover')
        or not point(proposal.landing) or not finite(proposal.deadline)
        or proposal.deadline<=now then
        return nil, 'invalid-proposal'
    end
    if not finite(originDistance) or originDistance<=minimumOriginDistance then
        return nil, 'origin-too-near'
    end
    return {
        proposal=proposal,
        lane=proposal.lane, building=proposal.building, role=proposal.role,
        landing={x=proposal.landing.x,y=proposal.landing.y,z=proposal.landing.z},
        deadline=proposal.deadline, originDistance=originDistance,
        hold=proposal.hold, reach=proposal.reach, staging=proposal.staging,
        source=proposal.source, primary=proposal.primary,
        evaluatedAt=proposal.evaluatedAt, firstActionEvidence=proposal.firstActionEvidence,
        phase='submitted', submittedAt=now, lastObservedAt=now,
    }, 'submitted'
end

-- valid and needed describe the ORIGINAL building/demand, never whether the
-- current planner still nominates this hero. target* optionally describes an
-- observed actual TP target, not a replacement planner proposal. Missing input
-- cannot establish ownership. Real arrival may bridge a missed channel sample.
function Handoff.Observe(task, observed)
    if task==nil then return nil, 'no-task' end
    if type(task)=='table' and task.phase=='released' then
        return nil, task.releaseReason or 'released'
    end
    if type(task)~='table' or type(observed)~='table'
        or not finite(observed.now) or not finite(observed.distance) or observed.distance<0
        or type(observed.teleporting)~='boolean' then
        return release(task, 'invalid-observation')
    end
    local now=observed.now
    if not finite(task.lastObservedAt) or not finite(task.deadline)
        or not finite(task.originDistance) or task.originDistance<=minimumOriginDistance
        or not finite(task.submittedAt) or not point(task.landing) then
        return release(task, 'invalid-task', now)
    end
    if now<task.lastObservedAt then return release(task, 'clock-regressed', now) end
    if now>=task.deadline then return release(task, 'expired', now) end
    if observed.alive==false then return release(task, 'dead', now) end
    if observed.unsafe then return release(task, 'unsafe', now) end
    if observed.highPriorityRetreat then return release(task, 'higher-priority-retreat', now) end
    if observed.cancelled then return release(task, 'cancelled', now) end
    if observed.targetLanding~=nil and not point(observed.targetLanding) then
        return release(task, 'invalid-observation', now)
    end
    if observed.targetLane~=nil and observed.targetLane~=task.lane
        or observed.targetBuilding~=nil and observed.targetBuilding~=task.building
        or observed.targetRole~=nil and observed.targetRole~=task.role then
        return release(task, 'target-changed', now)
    end
    if observed.targetLanding then
        local dx=observed.targetLanding.x-task.landing.x
        local dy=observed.targetLanding.y-task.landing.y
        if dx*dx+dy*dy>1 then return release(task, 'target-changed', now) end
    end
    if observed.valid==false then return release(task, 'invalid-target', now) end
    if observed.valid~=true then return release(task, 'unknown-target', now) end
    if type(observed.needed)~='boolean' then return release(task, 'unknown-need', now) end

    task.lastObservedAt=now
    if task.phase=='arrived' then
        if observed.teleporting then return release(task, 'new-teleport', now) end
        if not observed.needed or task.cancelOnLand then return release(task, 'no-longer-needed', now) end
        return task, 'arrived'
    end
    if task.phase~='submitted' and task.phase~='inflight' then
        return release(task, 'invalid-phase', now)
    end
    if observed.teleporting then
        if task.phase=='submitted' then task.channelAt=now end
        task.phase='inflight'
        -- A vanished wave does not hand an active TP channel to Laning. The
        -- original demand is completed on landing; it cannot acquire a new wave.
        if not observed.needed then task.cancelOnLand=true end
        return task, 'inflight'
    end
    if observed.distance<=arrivalRadius then
        -- Begin established the far origin. Real displacement takes precedence
        -- over the submit timeout when a long frame omitted the channel sample.
        task.arrivalEvidence=task.channelAt and 'channel-and-displacement' or 'displacement'
        task.arrivedAt=now
        task.phase='arrived'
        if not observed.needed or task.cancelOnLand then return release(task, 'no-longer-needed', now) end
        return task, 'arrived'
    end
    if task.phase=='inflight' then return release(task, 'channel-ended-away', now) end
    -- The item action already exists, but its modifier may appear next frame.
    -- A vanished demand cannot hand that unacknowledged action to Lane. Keep
    -- only the original submit grace, then finish on land or on missing ack.
    if not observed.needed then task.cancelOnLand=true end
    if now-task.submittedAt>=submitGrace then return release(task, 'channel-not-observed', now) end
    return task, 'submitted'
end

return Handoff
