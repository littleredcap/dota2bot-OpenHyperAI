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

local function effectsCoverage(sample,now)
    local coverage=sample and sample.effectsCoverage
    -- Absence is the paired feature-off interface, not an observed empty set.
    if coverage==nil then return nil end
    local reasons={}
    local sourcekind=type(coverage)=='table' and coverage.kind or 'invalid'
    if type(sourcekind)~='string' then sourcekind='invalid' end
    if type(coverage)=='table' and type(coverage.reasons)=='table' then
        for _,reason in ipairs(coverage.reasons) do reasons[#reasons+1]=reason end
    end
    local known=type(coverage)=='table' and coverage.evaluated==true
        and finite(coverage.observedAt) and coverage.observedAt==now
        and (coverage.kind=='none' or coverage.kind=='friendly-only')
    if type(coverage)~='table' then reasons[#reasons+1]='invalid-effects-coverage'
    else
        if coverage.evaluated~=true then reasons[#reasons+1]='effects-not-evaluated' end
        if not finite(coverage.observedAt) or coverage.observedAt~=now then reasons[#reasons+1]='effects-not-current' end
        if coverage.kind~='none' and coverage.kind~='friendly-only' then reasons[#reasons+1]='effects-'..sourcekind end
    end
    return known==true,sourcekind,reasons,coverage
end

-- The adapter's common predicate owns the complete source/API contract. This
-- only checks the exact fresh admission fact, never infers Word ownership.
local function resourceAdmission(o,coverage)
    if o.resourceIntent~=true or type(coverage)~='table' or coverage.kind~='ownership-unknown'
        or coverage.observationKnown~=true or not finite(coverage.observedAt) or coverage.observedAt~=o.now
        or (type(coverage.actor)~='table' and type(coverage.actor)~='userdata')
        or o.actor~=nil and o.actor~=coverage.actor or o.current.effectsAdmissionAllowed~=true then return false end
    local admission=coverage.legacyResourceAdmission
    return type(admission)=='table' and admission.actor==coverage.actor and admission.evaluated==true
        and finite(admission.observedAt) and admission.observedAt==o.now
        and admission.basis=='missing-word-source-legacy-2s' and admission.recentHeroDamage==false
end

local function safe(sample,hp,current,effectsKnown,resourceAllowed)
    if not sample or sample.known~=true or not finite(sample.damage) or sample.damage<0
        or type(sample.control)~='boolean' then return nil,'unknown-risk' end
    if sample.directControl then return false,'actor-control-cue' end
    -- Existing LaneTradeAgainst budget, never increased by a nearby ally.
    if sample.damage>=hp*0.24 then return false,'actor-damage-budget' end
    if sample.control and (sample.contacts or 0)>=2 and sample.damage>=hp*0.15 then
        return false,'paired-control-budget' -- existing CanAdvanceSideLaneStep boundary
    end
    -- Incomplete self-effect coverage cannot erase already computed danger.
    -- It constrains ordinary current work without manufacturing a new exit.
    if effectsKnown==false and not (current~=true and resourceAllowed==true) then
        return current==true,'effects-coverage-unknown',current==true
    end
    if not sample.control then return true,'independent-safe' end
    if sample.cover==true then return true,'actual-cover' end
    if current then return true,'potential-control-uncovered',true end
    return false,'uncovered-control'
end

function M.Evaluate(o)
    if not o or o.enabled~=true then return {kind='legacy',allow=true,reason='disabled'} end
    local effectsKnown,sourcekind,coverageReasons,coverage=effectsCoverage(o.current,o.now)
    local function result(value)
        if coverage~=nil then
            value.effectsCoverage,value.effectsKnown=coverage,effectsKnown
            value.sourcekind,value.coverageReasons=sourcekind,coverageReasons
        end
        return value
    end
    if not finite(o.now) or not finite(o.observedAt) or o.now<o.observedAt or o.now-o.observedAt>1.6
        or not finite(o.hp) or o.hp<=0 or not point(o.origin) then
        return result({kind='handoff',allow=false,reason='missing-or-stale-actor'})
    end
    if o.protected then return result({kind='protected',allow=false,reason='released-action-or-cast'}) end
    local current,why,constrained=safe(o.current,o.hp,true,effectsKnown)
    if current~=true then
        return result({kind=current==false and 'exit' or 'handoff',allow=false,reason=why,current=o.current,knownUnsafe=current==false})
    end
    if o.candidate then
        if not point(o.candidate) or not o.path or #o.path==0 then
            return result({kind='reject',allow=false,reason='missing-route',current=o.current})
        end
        local admitted=effectsKnown==false and resourceAdmission(o,coverage)
        local allAdmitted=admitted==true
        for _,sample in ipairs(o.path) do
            local sampleEffectsKnown=effectsCoverage(sample,o.now)
            if coverage~=nil and sampleEffectsKnown==nil then sampleEffectsKnown=false end
            local sampleAdmitted=admitted and sample.effectsAdmissionAllowed==true and sample.effectsCoverage==coverage
            if not sampleAdmitted then allAdmitted=false end
            local ok,reason=safe(sample,o.hp,false,sampleEffectsKnown,sampleAdmitted)
            if sample.budgetComplete==false then ok,reason=false,'full-action-horizon' end
            if sample.route~=true then ok,reason=false,'unobserved-or-blocked-route' end
            if ok~=true then return result({kind='reject',allow=false,reason=reason,current=o.current,constrained=constrained==true,strictSafe=false}) end
        end
        -- Self effects follow the actor. A path with omitted coverage cannot
        -- turn an explicitly uncovered current body into a new entry permit.
        if effectsKnown==false and not allAdmitted then
            return result({kind='reject',allow=false,reason='effects-coverage-unknown',current=o.current,
                constrained=true,strictSafe=false,knownUnsafe=false})
        end
        return result({kind='enter',allow=true,reason=allAdmitted and 'resource-legacy-admission' or why,
            current=o.current,constrained=constrained==true,strictSafe=not constrained,knownUnsafe=false,
            resourceAdmission=allAdmitted and true or nil})
    end
    return result({kind=constrained and 'constrained' or 'continue',allow=true,reason=why,current=o.current,
        constrained=constrained==true,strictSafe=not constrained,knownUnsafe=false})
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
