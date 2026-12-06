-- Pure lane decision and lifecycle. Input contains observations and proposals;
-- this module never queries a unit, changes a mode, or submits an action.
local M = {}
M.MoveArrivalDistance = 30

M.Priority = {nativeLane=0, survival=100, recovery=90, rescue=85, lastHit=80, deny=75,
    defend=70, receive=60, returnLane=55, pressure=40, drag=35, pull=30, wait=10}

local function finite(v)
    return type(v)=='number' and v==v and math.abs(v)<math.huge
end

local function result(snapshot, kind, reason, proposal)
    return {clock=snapshot.clock,observedAt=snapshot.observedAt,actor=snapshot.actor,
        lane=snapshot.lane,kind=kind,reason=reason,proposal=proposal,
        workKey=proposal and proposal.workKey,mode=proposal and proposal.mode,
        target=proposal and proposal.target,point=proposal and proposal.point,
        action=proposal and proposal.action}
end

local function current(snapshot, observation)
    return type(observation)=='table' and observation.actor==snapshot.actor
        and observation.clock==snapshot.clock and observation.lane==snapshot.lane
end

local function eligible(snapshot, proposal)
    if not current(snapshot,proposal) or proposal.eligible~=true then return false end
    if type(proposal.workKey)~='string' or not finite(proposal.priority) then return false end
    if proposal.action=='attack' then return proposal.target~=nil and proposal.targetVisible==true end
    if proposal.action=='move' then return proposal.point~=nil and proposal.routeKnown==true end
    return proposal.action=='wait' or proposal.action=='native' or proposal.action=='nativeLane'
        or proposal.action=='camp' and proposal.camp~=nil
        or proposal.action=='tree' and proposal.item~=nil and proposal.tree~=nil
        or proposal.action=='drag' and proposal.target~=nil and proposal.point~=nil
            and (proposal.targetVisible==true or proposal.returning==true and proposal.routeKnown==true)
        or proposal.action=='cast' and proposal.target~=nil and proposal.targetVisible==true and proposal.ability~=nil
end

local function better(a,b)
    if not b or a.priority~=b.priority then return not b or a.priority>b.priority end
    -- Opportunity value breaks a real tie, never a survival/ownership boundary.
    local av,bv=finite(a.value) and a.value or 0,finite(b.value) and b.value or 0
    if av~=bv then return av>bv end
    local ae,be=finite(a.impact) and a.impact or math.huge,finite(b.impact) and b.impact or math.huge
    if ae~=be then return ae<be end
    return a.workKey<b.workKey
end

function M.Choose(snapshot)
    if type(snapshot)~='table' then return {kind='observe',reason='snapshot-missing'} end
    if snapshot.active~=true then return result(snapshot,'delegate','outside-lane-scope') end
    if not finite(snapshot.clock) or snapshot.observedAt~=snapshot.clock
        or snapshot.actor==nil or snapshot.lane==nil then return result(snapshot,'observe','snapshot-stale-or-incomplete') end
    if snapshot.alive~=true then return result(snapshot,'delegate','actor-unavailable') end

    -- Real execution and the bounded initial submission grace are distinct.
    -- Grace protects handoff latency, never certifies an attack release.
    local commitment=snapshot.commitment
    local pending=current(snapshot,commitment) and commitment.pending==true
        and finite(commitment.pendingUntil) and snapshot.clock<commitment.pendingUntil
        and commitment.pendingUntil<=snapshot.clock+0.12
    local protected=current(snapshot,commitment) and commitment.current==true
        and (commitment.actual==true or pending) and commitment.receipt~=nil
    if protected and commitment.channel and snapshot.mustEscape==true and snapshot.ownershipKnown==true then
        for _,p in ipairs(snapshot.proposals or {})do
            if eligible(snapshot,p)and p.kind=='survival'and p.action=='move'
                and p.interruptChannel==commitment.channel then
                return result(snapshot,p.kind,p.reason,p)
            end
        end
    end
    if protected and (commitment.hard==true or snapshot.mustEscape~=true) then
        return result(snapshot,'protect',commitment.reason or 'actual-commitment',commitment)
    end

    -- Macro proposals cannot acquire the lane. Actual selected/accepted work
    -- can delegate the whole responsibility; an ambiguous observation grants
    -- no new order and leaves the current real commitment untouched.
    local macro=snapshot.macro
    if current(snapshot,macro) and macro.accepted==true and snapshot.mustEscape~=true then
        return result(snapshot,'delegate',macro.reason or 'accepted-macro-duty',macro)
    end
    if snapshot.ownershipKnown~=true then return result(snapshot,'observe','ownership-unknown') end

    local winner
    for _,proposal in ipairs(snapshot.proposals or {}) do
        if eligible(snapshot,proposal)
            and (snapshot.mustEscape~=true or proposal.kind=='survival')
            and better(proposal,winner) then winner=proposal end
    end
    if not winner then return result(snapshot,'observe',snapshot.mustEscape and 'escape-route-unknown' or 'no-qualified-work') end
    return result(snapshot,winner.kind,winner.reason or winner.kind,winner)
end

-- A continuous work item survives ordinary substeps and mode transitions.
-- Only actual feedback can complete/interrupt it. There is no optional rearm
-- timer between arrival at the wave and collection of the next resource.
function M.Advance(previous, decision, feedback)
    if not decision or not finite(decision.clock) then return previous,'decision-unknown' end
    if previous and (previous.actor~=decision.actor or previous.lane~=decision.lane) then previous=nil end
    if decision.kind=='protect' then return previous,'protected' end
    if decision.kind=='observe' then return previous,'observation-pending' end
    if decision.kind=='delegate' then return nil,'delegated' end

    -- Feedback is matched explicitly below; a stale release of another target
    -- must not terminate the ongoing wave responsibility.
    local completed=previous and feedback and feedback.actor==previous.actor
        and feedback.workKey==previous.workKey and feedback.completed==true
    local same=previous and not completed and previous.workKey==decision.workKey
    if same then
        return {actor=previous.actor,lane=previous.lane,workKey=previous.workKey,kind=decision.kind,
            startedAt=previous.startedAt,clock=decision.clock,decision=decision,
            receipt=previous.receipt,endpoint=decision.point,target=decision.target,
            lastProgress=previous.lastProgress},'continued'
    end
    return {actor=decision.actor,lane=decision.lane,workKey=decision.workKey,kind=decision.kind,
        startedAt=decision.clock,clock=decision.clock,decision=decision},completed and 'next-work' or 'selected'
end

function M.ModeBid(decision, mode)
    if not decision or decision.kind=='delegate' then return nil end
    if decision.kind=='protect' then return decision.mode==mode and (decision.proposal.bid or 0) or 0 end
    if decision.kind=='observe' then return 0 end
    return decision.mode==mode and (decision.proposal.bid or 0) or 0
end

return M
