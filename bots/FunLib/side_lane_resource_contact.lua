-- One ordinary setup producer for the unified owner. A local transit is a
-- movement job; it neither grants a future shot nor requires its original
-- position to have the screen/range of a completed resource engagement.
local Geometry=require(GetScriptDirectory()..'/FunLib/lane_creep_approach')
local Plan=require(GetScriptDirectory()..'/FunLib/lane_plan')
local M={}
local function finite(n)return type(n)=='number'and n==n and math.abs(n)<math.huge end

function M.Plan(J,E,bot,lane,wave,tower,enemies)
    local clock,origin=E.DotaTime(),bot:GetLocation()
    local candidates={}
    for _,unit in ipairs(wave or {})do
        if unit and unit:CanBeSeen()and J.IsValid(unit)and unit:IsCreep()and J.CanBeAttacked(unit)then
            local distance=E.GetUnitToUnitDistance(bot,unit)
            if finite(distance)then candidates[#candidates+1]={target=unit,distance=distance}end
        end
    end
    table.sort(candidates,function(a,b)return a.distance<b.distance end)
    for _,candidate in ipairs(candidates)do
        local reach=J.GetAttackRangeToTarget(bot,candidate.target)
        if finite(reach)and reach>0 and candidate.distance<=reach then
            return nil,{active=true,kind='decline',allow=false,reason='resource-contact-arrived',
                target=candidate.target,clock=clock,purpose='lane-transit',evaluated={}}
        end
    end
    local attempts,first={},nil
    for _,candidate in ipairs(candidates)do
        local target=candidate.target
        local reach=J.GetAttackRangeToTarget(bot,target)
        if finite(reach)and reach>0 and candidate.distance>reach then
            -- The executor treats <=30 as arrived. Put a genuinely out-of-
            -- range target far enough inside contact that this tolerance
            -- cannot turn a missing final step into perpetual native fallback.
            local goal=J.GetLocationTowardDistanceLocation(target,origin,math.max(0,reach-Plan.MoveArrivalDistance-12))
            local segment,reason=Geometry.ResourceStage({origin=origin,goal=goal,target=target:GetLocation(),
                speed=bot:GetCurrentMovementSpeed(),purpose='lane-transit'})
            local point=segment and E.Vector(segment.point.x,segment.point.y,segment.point.z or origin.z or 0)
            local d=point and J.QualifyLaneCreepApproach(bot,lane,target,point,tower,enemies,'lane-transit')
            d=d or {active=true,kind='decline',allow=false,reason=reason or 'transit-qualification-unavailable',
                target=target,point=point,clock=clock,purpose='lane-transit',evaluated={}}
            d.evaluated=d.evaluated or {};d.evaluated.transitSegment=segment
            attempts[#attempts+1]={target=target,originDistance=candidate.distance,point=point,
                reason=d.reason,requiredSeconds=d.requiredSeconds}
            first=first or d
            if d.allow==true and d.clock==clock and d.target==target and d.point==point then
                d.attempts=attempts;return point,d
            end
        elseif not finite(reach)or reach<=0 then
            first=first or {active=true,kind='decline',allow=false,reason='unknown-contact-range',
                target=target,clock=clock,purpose='lane-transit',evaluated={}}
        end
    end
    first=first or {active=true,kind='decline',allow=false,reason=#candidates>0 and 'resource-contact-arrived'or 'no-target',
        clock=clock,purpose='lane-transit',evaluated={}}
    -- A diagnostic retains the first tested failure and all subsequent attempts.
    -- The last rejected alternate must not erase the actual first boundary.
    first.attempts=attempts
    return nil,first
end
return M
