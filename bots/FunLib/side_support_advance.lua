-- One qualification for support entry, continued exposure and release.
-- Pure inputs only: no game queries, orders, clock reads or ownership renewal.
local M = {}

local function finite(v) return type(v)=='number' and v==v and math.abs(v)<math.huge end
local function point(p) return type(p)=='table' and finite(p.x) and finite(p.y) end
local function copy(p) return {x=p.x,y=p.y,z=p.z} end
local function distance(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end

function M.Withdrawing(previous,current,rear,now,window,minimum)
    if not previous or not point(previous.point) or not point(current) or not point(rear)
        or not finite(previous.at) or now<=previous.at or now-previous.at>window then return nil end
    return distance(previous.point,rear)-distance(current,rear)>=minimum
end

local function safe(sample,hp,current)
    if not sample or sample.known~=true or not finite(sample.damage) or sample.damage<0
        or type(sample.control)~='boolean' then return nil,'unknown-risk' end
    if sample.directControl then return false,'actor-control-cue' end
    -- Existing LaneTradeAgainst budget, never increased by a nearby ally.
    if sample.damage>=hp*0.24 then return false,'actor-damage-budget' end
    if sample.control and (sample.contacts or 0)>=2 and sample.damage>=hp*0.15 then
        return false,'paired-control-budget' -- existing CanAdvanceSideLaneStep boundary
    end
    if not sample.control then return true,'independent-safe' end
    if sample.cover==true then return true,'actual-cover' end
    if current then return true,'potential-control-uncovered',true end
    return false,'uncovered-control'
end

function M.Evaluate(o)
    if not o or o.enabled~=true then return {kind='legacy',allow=true,reason='disabled'} end
    if not finite(o.now) or not finite(o.observedAt) or o.now<o.observedAt or o.now-o.observedAt>1.6
        or not finite(o.hp) or o.hp<=0 or not point(o.origin) then
        return {kind='handoff',allow=false,reason='missing-or-stale-actor'}
    end
    if o.protected then return {kind='protected',allow=false,reason='released-action-or-cast'} end
    local current,why,constrained=safe(o.current,o.hp,true)
    if current~=true then
        return {kind=current==false and 'exit' or 'handoff',allow=false,reason=why,current=o.current,knownUnsafe=current==false}
    end
    if o.candidate then
        if not point(o.candidate) or not o.path or #o.path==0 then
            return {kind='reject',allow=false,reason='missing-route',current=o.current}
        end
        for _,sample in ipairs(o.path) do
            local ok,reason=safe(sample,o.hp,false)
            if sample.budgetComplete==false then ok,reason=false,'full-action-horizon' end
            if sample.route~=true then ok,reason=false,'unobserved-or-blocked-route' end
            if ok~=true then return {kind='reject',allow=false,reason=reason,current=o.current,constrained=constrained==true,strictSafe=false} end
        end
        return {kind='enter',allow=true,reason=why,current=o.current,constrained=constrained==true,strictSafe=not constrained,knownUnsafe=false}
    end
    return {kind=constrained and 'constrained' or 'continue',allow=true,reason=why,current=o.current,
        constrained=constrained==true,strictSafe=not constrained,knownUnsafe=false}
end

-- Navigation intent is distinct from this observation's actual Move endpoint.
-- This pure helper is used only by explicit return/opening route sources.
function M.RouteSegment(origin,goal,speed,cap,settle)
    if not point(origin) or not point(goal) or not finite(speed) or speed<=0
        or not finite(cap) or not finite(settle) or cap<=settle then return nil,'invalid-route-input' end
    local distanceToGoal=distance(origin,goal)
    local limit=speed*(cap-settle)
    if distanceToGoal<=limit then
        return {point=copy(goal),distance=distanceToGoal,segmented=false,goal=copy(goal)}
    end
    -- VScript Vectors use single precision. Reserve two coordinate ULPs so
    -- rounding a native endpoint cannot turn the exact temporal boundary into
    -- a permanent reject. This is numeric precision, not a tactical distance.
    local magnitude=math.max(1,math.abs(origin.x),math.abs(origin.y),math.abs(goal.x),math.abs(goal.y),limit)
    local length=math.max(0,limit-magnitude*2^-22)
    if length<=0 then return nil,'route-coordinate-precision' end
    local ratio=length/distanceToGoal
    return {point={x=origin.x+(goal.x-origin.x)*ratio,y=origin.y+(goal.y-origin.y)*ratio,z=origin.z},
        distance=length,segmented=true,goal=copy(goal)}
end

function M.Issued(prior,source,origin,target,core,now,deadline,kind,intentGoal)
    if type(source)~='string' or not point(origin) or not point(target) or not finite(now)
        or not finite(deadline) or deadline<=now or deadline>now+3 then return nil,'invalid-order' end
    -- A repeated order for the same live point cannot prolong its original lease.
    if prior and prior.source==source and prior.kind==kind and point(prior.point)
        and prior.point.x==target.x and prior.point.y==target.y
        and ((not prior.intentGoal and not intentGoal) or point(prior.intentGoal) and point(intentGoal)
            and prior.intentGoal.x==intentGoal.x and prior.intentGoal.y==intentGoal.y) and now>=prior.issuedAt and now<prior.deadline then
        return prior,'same-order'
    end
    return {source=source,origin=copy(origin),point=copy(target),core=core,
        issuedAt=now,deadline=deadline,kind=kind,intentGoal=point(intentGoal) and copy(intentGoal) or nil},'issued'
end

return M
