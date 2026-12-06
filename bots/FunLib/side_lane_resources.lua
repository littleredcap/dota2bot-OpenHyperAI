-- One ordinary wave-resource producer for cores and supports. It never bids,
-- issues actions, probes teammate tasks or certifies a native job as complete.
local Plan=require(GetScriptDirectory()..'/FunLib/lane_plan')
local M={}
local function visible(J,u)return u~=nil and u:CanBeSeen() and J.IsValid(u)end
local function finite(v)return type(v)=='number' and v==v and math.abs(v)<math.huge end

function M.Observe(J,bot,s,selected)
    -- A real current swing is already owned. Contact/survival may inspect its
    -- actual lethal creep, but no new selector may replace its target.
    if s.commitment then
        local current=s.attackTarget
        if visible(J,current) and current:IsCreep()
            and J.IsInRange(bot,current,J.GetAttackRangeToTarget(bot,current))
            and current:GetHealth()<=J.GetLaningCreepAttackDamage(bot,current) then
            return {target=current,committed=true}
        end
        return {committed=true}
    end
    local target,approach,reserve,urgent,point,_,reservation=J.GetLaningLastHitTarget(bot,s.wave,s.enemyTower,
        J.GetLaningAttackDamage(bot),s.enemies,nil,nil,selected==true and s.mode==s.scriptMode)
    return {target=target,approach=approach,reserve=reserve,urgent=urgent,point=point,reservation=reservation}
end

local function qualified(J,bot,s,creep,point,purpose)
    if not visible(J,creep) or not point then return false end
    local d=J.QualifyLaneCreepApproach(bot,s.lane,creep,point,s.enemyTower,s.enemies,purpose)
    if d and d.allow==true and d.clock==s.clock and d.target==creep and d.point==point then return d end
    s.resourceRefusal=d and d.reason or 'qualification-unavailable'
    return false
end

local function continuation(J,bot,s,state,target,purpose)
    local leg=state and state.resourceLeg
    if not leg or leg.target~=target or purpose and leg.purpose~=purpose or leg.receipt~=s.submission
        or s.mode~=s.scriptMode or s.clock>=leg.deadline or not visible(J,target) then return end
    local assigned=false
    for _,u in ipairs(s.wave)do if u==target then assigned=true end end
    if not assigned or J.GetLocationToLocationDistance(s.origin,leg.point)<=Plan.MoveArrivalDistance
        or J.GetLocationToLocationDistance(leg.point,target:GetLocation())
            >=J.GetLocationToLocationDistance(s.origin,target:GetLocation()) then return end
    local d=qualified(J,bot,s,target,leg.point,leg.purpose)
    if d then return leg,d end
end

-- The picker intentionally delegates a core's position to its caller. The
-- original Lane caller completed this contract with a singleton target list;
-- the unified owner must not replace that selected job with nearest-wave setup.
local function selectedApproach(J,bot,s,resource,state)
    local target=resource.target
    if not visible(J,target) then s.resourceApproachRefusal='selected-target-unobserved';return end
    local leg,d=continuation(J,bot,s,state,target,'lane-last-hit')
    local point=leg and leg.point or resource.point
    s.resourceApproachSource=leg and 'continued-selected-leg' or point and 'producer-step' or 'selected-target-position'
    if not point then
        point,d=J.GetLaningCreepPosition(bot,s.lane,{target},s.enemyTower,s.enemies,true,'lane-last-hit')
        if d and (d.allow~=true or d.clock~=s.clock or d.target~=target or d.point~=point or d.purpose~='lane-last-hit') then
            s.resourceApproachRefusal=d.allow==true and 'selected-position-identity-mismatch'
                or d.reason or 'selected-position-unqualified'
            return
        end
    end
    d=d or qualified(J,bot,s,target,point,'lane-last-hit')
    if not point or not d then
        s.resourceApproachRefusal=s.resourceRefusal or 'selected-resource-position-unavailable'
        return
    end
    s.resourceApproachPoint=point
    return point,d,leg
end

function M.Offer(J,bot,s,resource,offer,state)
    local hit=resource.target
    s.resourceReserved=resource.reserve==true
    local ready=false
    if hit and (s.core or J.CanSupportTakeLaneLastHit(bot,hit)) then
        if not resource.approach and qualified(J,bot,s,hit,s.origin,'lane-last-hit') then
            ready=offer('lastHit','attack',{target=hit,targetVisible=true,reason='qualified-last-hit'}).eligible
        elseif resource.approach then
            local prior=state and state.resourceLeg
            if prior and prior.purpose=='lane-last-hit' and prior.target==hit
                and prior.receipt==s.submission and s.clock>=prior.deadline then
                s.resourceRefusal='resource-contact-expired'
            else
                local point,d,leg=selectedApproach(J,bot,s,resource,state)
                if d then ready=offer('receive','move',{target=hit,point=point,routeKnown=true,
                    resourceStarted=leg and leg.startedAt,resourceDeadline=leg and leg.deadline,
                    resourcePurpose='lane-last-hit',resourceSeconds=d.requiredSeconds,priority=Plan.Priority.lastHit-1,
                    reason=resource.urgent and 'urgent-resource-approach' or 'timed-resource-approach'}).eligible end
            end
        end
    end
    local deny,reserve,_,reservation=J.GetLaningDenyTarget(bot,s.alliedWave,s.enemyTower,s.enemies)
    s.resourceReserved=s.resourceReserved or reserve==true
    if deny and not J.ShouldSaveSideDenySwing(bot,deny,s.wave,s.enemyTower,s.enemies)
        and qualified(J,bot,s,deny,s.origin,'lane-last-hit') then
        local proposal=offer('deny','attack',{target=deny,targetVisible=true,reason='qualified-deny'})
        ready=ready or proposal.eligible
    end
    s.resourcesObserved=true
    s.resourceReservation=resource.reservation or reservation
    return ready
end

-- Hold only a real producer's near-future in-range shot. Its first selected
-- deadline cannot slide while successive forecasts keep saying "soon".
function M.Reserve(J,bot,s,state,offer)
    local r=s.resourceReservation
    if not r or r.clock~=s.clock or not finite(r.seconds) or r.seconds<=0 or r.seconds>2.5
        or not visible(J,r.target) or not J.IsInRange(bot,r.target,J.GetAttackRangeToTarget(bot,r.target)) then return end
    if J.IsAttacking(bot) and not visible(J,s.attackTarget) then
        s.resourceRefusal='current-attack-target-unknown';return
    end
    local old=state.resourceWait
    local deadline=old and old.deadline or s.clock+r.seconds
    if s.clock>=deadline then s.resourceRefusal='forecast-wait-expired';return end
    if not qualified(J,bot,s,r.target,s.origin,'lane-last-hit') then return end
    return offer(r.kind,'wait',{target=r.target,targetVisible=true,resourceDeadline=deadline,
        resourceWindow=true,reason='qualified-resource-window'})
end

function M.Refresh(state,s)
    if s.resourcesObserved and state.resourceWait then
        local r=s.resourceReservation
        if not r then state.resourceWait=nil end
    end
end

function M.AcceptLeg(J,bot,state,s,p,receipt)
    if not receipt or not p.resourcePurpose then return end
    local old=state.resourceLeg
    if old and old.receipt==receipt then return end
    if not finite(p.resourceSeconds) or p.resourceSeconds<=0 or p.resourceSeconds>2.5 then return end
    state.resourceLeg={target=p.target,point=p.point,purpose=p.resourcePurpose,receipt=receipt,
        startedAt=p.resourceStarted or s.clock,deadline=p.resourceDeadline or s.clock+p.resourceSeconds}
end

function M.Receive(J,E,bot,s,offer,state,localOnly)
    if #s.wave==0 then return end
    local leg=state and state.resourceLeg
    if leg and leg.receipt==s.submission and s.clock>=leg.deadline then
        s.resourceRefusal='resource-contact-expired';return
    end
    local held,d
    if leg then held,d=continuation(J,bot,s,state,leg.target) end
    if held and (not localOnly or d.evaluated and d.evaluated.localRecoveryContact==true) then
        offer('receive','move',{target=held.target,point=held.point,routeKnown=true,
            resourcePurpose=held.purpose,resourceSeconds=d.requiredSeconds,
            resourceStarted=held.startedAt,resourceDeadline=held.deadline,
            reason='continue-qualified-resource-contact'})
        return
    end
    local setup,decision=J.GetLaningCreepPosition(bot,s.lane,s.wave,s.enemyTower,s.enemies,false,'lane-setup')
    local closest,distance
    for _,unit in ipairs(s.wave)do
        local gap=E.GetUnitToUnitDistance(bot,unit)
        if not distance or gap<distance then closest,distance=unit,gap end
    end
    local target=type(decision)=='table' and decision.target or closest
    local ready=type(decision)=='table' and decision.allow==true and decision.clock==s.clock
        and decision.point==setup and visible(J,target)
    if not setup then s.resourceRefusal=type(decision)=='table' and decision.reason or s.resourceRefusal end
    s.contactDecision=decision
    local d=ready and decision or setup and qualified(J,bot,s,target,setup,'lane-setup')
    if setup and d and (not localOnly or d.evaluated and d.evaluated.localRecoveryContact==true)
        and E.GetUnitToLocationDistance(bot,setup)>Plan.MoveArrivalDistance then
        offer('receive','move',{target=target,point=setup,routeKnown=true,
            resourcePurpose=d.purpose or 'lane-setup',resourceSeconds=d.requiredSeconds,reason='wave-contact-position'})
    end
    -- Experience-only coverage is an auxiliary job, not a core's last-hit
    -- position. Cores use the qualified ordinary contact provider above.
    if not localOnly and not s.core and distance and distance>1100 then
        local point=J.VectorTowards(closest:GetLocation(),s.origin,1100)
        local d=J.GetSideSupportAdvanceDecision(bot,point,s.enemies,s.enemyTower,'lane-return')
        if d and d.allow==true and d.now==s.clock and d.dispatchPoint then
            offer('receive','move',{point=d.dispatchPoint,routeKnown=true,reason='qualified-experience-contact'})
        end
    end
end

return M
