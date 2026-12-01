-- Qualification only. The original Lane owner executes the exact approved point.
local M = {}
local function finite(value) return type(value)=='number' and value==value and value>-math.huge and value<math.huge end
local function point(value)
    if type(value)~='table' and type(value)~='userdata' then return false end
    local ok,x,y=pcall(function() return value.x,value.y end)
    return ok and finite(x) and finite(y)
end
M.IsPoint=point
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
local purposes={['lane-last-hit']=true,['lane-setup']=true,['lane-fallback']=true,['lane-lateral']=true,['lane-reposition']=true,['lane-replan']=true}
local function result(input,kind,reason)
    return {kind=kind,allow=kind=='step' or kind=='stage' or kind=='in-range',reason=reason,
        clock=input.clock,origin=input.origin,point=input.point,target=input.target,purpose=input.purpose,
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
        -- The original optional tower/replan angle uses the stricter 8% and
        -- no-control gate; final approval must never relax its preview.
        if (input.purpose=='lane-reposition' or input.purpose=='lane-replan') and (sample.control or damage>input.health*0.08) then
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
    return result(input,input.inRange and 'in-range' or input.stage and 'stage' or 'step','qualified-covered-inputs')
end
return M
