-- Qualification only. The original Lane owner executes the exact approved point.
local M = {}
local function finite(value) return type(value)=='number' and value==value and value>-math.huge and value<math.huge end
local function point(value)
    if type(value)~='table' and type(value)~='userdata' then return false end
    local ok,x,y=pcall(function() return value.x,value.y end)
    return ok and finite(x) and finite(y)
end
M.IsPoint=point

local function resourceDistance(a,b)
    local dx,dy=a.x-b.x,a.y-b.y
    if not finite(dx) or not finite(dy) then return nil end
    local scale=math.max(math.abs(dx),math.abs(dy))
    if scale==0 then return 0 end
    local length=scale*math.sqrt((dx/scale)^2+(dy/scale)^2)
    return finite(length) and length or nil
end

-- Geometry proposal for the existing main-Lane melee fallback/setup hold. It does
-- not certify a route, exposure budget, attack range or resource collection.
-- The caller must convert/requalify/dispatch the same actual native point.
function M.ResourceStage(input)
    if type(input)~='table' or input.purpose~=nil
        and input.purpose~='lane-fallback' and input.purpose~='lane-setup' and input.purpose~='lane-transit' then
        return nil,'purpose-invalid'
    end
    local origin,goal,target=input.origin,input.goal,input.target
    if not point(origin) or not point(goal) or not point(target) then return nil,'unknown-coordinates' end
    if not finite(input.speed) or input.speed<=0 then return nil,'unknown-movement-speed' end
    local originalDistance=resourceDistance(origin,goal)
    local targetDistance=resourceDistance(origin,target)
    if not originalDistance or not targetDistance then return nil,'unknown-geometry' end
    if originalDistance==0 or targetDistance==0 then return nil,'no-resource-progress' end
    local cap,settle=2.5,0.8
    local fullSeconds=math.max(1.6,originalDistance/input.speed+settle)
    if not finite(fullSeconds) then return nil,'unknown-time-budget' end
    local actual,segmented=goal,fullSeconds>cap
    if segmented then
        local limit=input.speed*(cap-settle)
        -- Same two-coordinate-ULP allowance as the existing RouteSegment.
        -- This is native numeric precision, never a tactical distance margin.
        local magnitude=math.max(1,math.abs(origin.x),math.abs(origin.y),math.abs(goal.x),math.abs(goal.y),limit)
        local length=limit-magnitude*2^-22
        if not finite(length) or length<=0 then return nil,'stage-coordinate-precision' end
        local fraction=length/originalDistance
        actual={x=origin.x+(goal.x-origin.x)*fraction,y=origin.y+(goal.y-origin.y)*fraction}
        if finite(origin.z) then actual.z=origin.z end
    end
    local distance,remaining=resourceDistance(origin,actual),resourceDistance(actual,target)
    if not distance or not remaining then return nil,'unknown-geometry' end
    local requiredSeconds=math.max(1.6,distance/input.speed+settle)
    if not finite(requiredSeconds) or requiredSeconds>cap then return nil,'stage-coordinate-precision' end
    if distance==0 or remaining>=targetDistance then return nil,'no-resource-progress' end
    local proposal={origin=origin,intentGoal=goal,target=target,point=actual,purpose=input.purpose or 'lane-fallback',
        segmented=segmented,kind=segmented and 'stage' or 'short',distance=distance,
        originalDistance=originalDistance,requiredSeconds=requiredSeconds,fullSeconds=fullSeconds,
        targetDistance=targetDistance,remaining=remaining,progress=targetDistance-remaining,
        reason=segmented and 'bounded-resource-stage' or 'original-short-point'}
    return proposal,proposal.reason
end

-- Extra geometry for native precision, never a risk/route permission. Bound
-- API cost by30 samples and derive spacing/width from the actor's own hull.
function M.PreciseCorridor(origin,goal,radius)
    if not point(origin) or not point(goal) then return nil,'unknown-coordinates' end
    if not finite(radius) or radius<=0 then return nil,'unknown-hull' end
    local length=resourceDistance(origin,goal)
    if not length or length<=1 then return nil,'no-precision-work' end
    local steps=math.ceil(length/radius)
    if (steps+1)*3>30 then return nil,'corridor-query-budget' end
    local dx,dy=(goal.x-origin.x)/length,(goal.y-origin.y)/length
    local samples={}
    for i=0,steps do
        local fraction=i/steps
        local x,y=origin.x+(goal.x-origin.x)*fraction,origin.y+(goal.y-origin.y)*fraction
        for _,offset in ipairs({0,-radius,radius}) do
            local sx,sy=x-dy*offset,y+dx*offset
            if not finite(sx) or not finite(sy) then return nil,'unknown-corridor-geometry' end
            samples[#samples+1]={x=sx,y=sy,z=origin.z}
        end
    end
    return samples,'bounded-hull-corridor'
end

-- Whole straight segment, including circle entries away from its midpoint.
-- Like the existing LaneFrontFraction, an actor already inside may walk out.
function M.PathClearsTower(origin,destination,center,radius)
    if not point(origin) or not point(destination) or not point(center) or not finite(radius) or radius<=0 then return nil end
    local x,y=origin.x-center.x,origin.y-center.y
    local dx,dy=destination.x-origin.x,destination.y-origin.y
    local a=dx*dx+dy*dy
    local b=x*dx+y*dy
    local c=x*x+y*y-radius*radius
    if c<=0 then return b>=0 end
    if a<=1 then return true end
    local fraction=math.max(0,math.min(1,-b/a))
    return c+2*b*fraction+a*fraction*fraction>=0
end
local purposes={['lane-last-hit']=true,['lane-setup']=true,['lane-transit']=true,['lane-fallback']=true,['lane-lateral']=true,['lane-reposition']=true,['lane-replan']=true,['lane-native-reentry']=true}
local function result(input,kind,reason)
    return {kind=kind,allow=kind=='step' or kind=='stage' or kind=='in-range',reason=reason,
        clock=input.clock,origin=input.origin,point=input.point,target=input.target,purpose=input.purpose,
        actorHealth=input.health,requiredSeconds=input.requiredSeconds,
        evaluated=input.evaluated or {},active=input.active==true,
        qualifiedSnapshot=kind=='step' or kind=='stage' or kind=='in-range'}
end
function M.Evaluate(input)
    if not input or not input.active then return result(input or {},'legacy','inactive') end
    if input.protected then return result(input,'protected',input.protected) end
    if input.decline then return result(input,'decline',input.decline) end
    if not purposes[input.purpose] then return result(input,'decline','purpose-invalid') end
    if not finite(input.clock) or input.observedAt~=input.clock or input.originObservedAt~=input.clock then
        return result(input,'decline','stale-observation')
    end
    if not point(input.origin) or not point(input.point) then return result(input,'decline','unknown-coordinates') end
    if not finite(input.health) or input.health<=0 or not finite(input.requiredSeconds) then
        return result(input,'decline','unknown-actor-budget')
    end
    -- Same existing action budget as side-lane advance. It is not a rolling
    -- navigation certificate: a long creep approach must remain declined.
    if input.requiredSeconds>2.5 then return result(input,'decline','full-action-horizon') end
    if input.ongoingUnknown then return result(input,'decline','ongoing-damage-unknown') end
    if input.purpose=='lane-transit'then
        local wave=input.evaluated and input.evaluated.targetPoint
        local reach=input.attackContactRange
        if not point(wave)or not finite(reach)or reach<=0 then return result(input,'decline','transit-contact-unknown')end
        local gap,remaining,travel=resourceDistance(input.origin,wave),resourceDistance(input.point,wave),resourceDistance(input.origin,input.point)
        if not gap or not remaining or not travel or travel<=30 or remaining>=gap
            or (input.point.x-input.origin.x)*(wave.x-input.point.x)
                +(input.point.y-input.origin.y)*(wave.y-input.point.y)<0 then
            return result(input,'decline','transit-without-resource-progress')
        end
    end
    if input.purpose=='lane-native-reentry' and input.inRange~=true then
        local wave=input.evaluated and input.evaluated.targetPoint
        local reach=input.attackContactRange
        if not point(wave) or not finite(reach) or reach<=0 then
            return result(input,'decline','reentry-contact-unknown')
        end
        local gap,remaining,travel=resourceDistance(input.origin,wave),resourceDistance(input.point,wave),
            resourceDistance(input.origin,input.point)
        if not gap or not remaining or not travel or travel<=1 or remaining>=gap or remaining>reach then
            return result(input,'decline','reentry-not-resource-approach')
        end
    end
    if input.purpose=='lane-native-reentry' and input.evaluated and input.evaluated.effectsCoverage
        and input.evaluated.effectsCoverage.kind=='ownership-unknown' then
        return result(input,'decline','reentry-effects-unknown')
    end
    if input.supportAllowed==false then return result(input,'decline','support-'..tostring(input.supportReason or 'declined')) end
    local path=input.evaluated and input.evaluated.path
    if type(path)~='table' or #path==0 then return result(input,'decline','missing-path-evaluation') end
    for _,sample in ipairs(path) do
        if not point(sample.point) or not finite(sample.seconds) or sample.seconds<1.6 or sample.seconds>2.5 then
            return result(input,'decline','unknown-path-budget')
        end
        if sample.passable~=true or sample.visible~=true or sample.sameHeight~=true or sample.towerClear~=true then
            return result(input,'decline','unobserved-or-blocked-path')
        end
        if sample.recentEvaluated~=true or type(sample.unmatchedIDs)~='table' then return result(input,'decline','recent-observation-unknown') end
        if #sample.unmatchedIDs>0 then return result(input,'decline','recent-unseen-enemy') end
        if not sample.heroEvaluated or not sample.nonheroEvaluated or not sample.projectileEvaluated
            or not finite(sample.heroDamage) or not finite(sample.nonheroDamage) or not finite(sample.projectileDamage)
            or sample.heroDamage<0 or sample.nonheroDamage<0 or sample.projectileDamage<0
            or not finite(sample.contacts) or sample.contacts<0 or type(sample.control)~='boolean' then
            return result(input,'decline','damage-budget-unknown')
        end
        if sample.directCue then return result(input,'decline','visible-control-cue') end
        local damage=sample.heroDamage+sample.nonheroDamage+sample.projectileDamage
        if input.localRecoveryContact==true and (sample.control or damage>0) then
            return result(input,'decline','local-recovery-contact-exposure')
        end
        -- The original optional tower/replan angle uses the stricter 8% and
        -- no-control gate; final approval must never relax its preview.
        if (input.purpose=='lane-reposition' or input.purpose=='lane-replan' or input.purpose=='lane-native-reentry')
            and (sample.control or damage>input.health*0.08) then
            return result(input,'decline','reposition-budget')
        end
        if damage>=input.health*0.24 then return result(input,'decline','damage-budget') end
        if sample.contacts>=2 and sample.control and damage>=input.health*0.15 then
            return result(input,'decline','paired-control-budget')
        end
        if input.purpose=='lane-lateral' and sample.control and sample.contacts>=1 then
            return result(input,'decline','lateral-control')
        end
    end
    if #path<2 then return result(input,'decline','missing-path-evaluation') end
    local legacyWord=input.evaluated and input.evaluated.effectsCoverage
        and input.evaluated.effectsCoverage.kind=='ownership-unknown' and input.evaluated.effectsAdmissionAllowed==true
    return result(input,input.inRange and 'in-range' or input.stage and 'stage' or 'step',
        legacyWord and 'qualified-legacy-word-resource' or 'qualified-covered-inputs')
end
return M
