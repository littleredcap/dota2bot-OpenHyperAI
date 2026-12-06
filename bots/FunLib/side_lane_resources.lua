-- One ordinary wave-resource producer for cores and supports. It never bids,
-- issues actions, probes teammate tasks or certifies a native job as complete.
local Plan=require(GetScriptDirectory()..'/FunLib/lane_plan')
local M={}
local function visible(J,u)return u~=nil and u:CanBeSeen() and J.IsValid(u)end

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
    local target,approach,reserve,urgent,point=J.GetLaningLastHitTarget(bot,s.wave,s.enemyTower,
        J.GetLaningAttackDamage(bot),s.enemies,nil,nil,selected==true and s.mode==s.scriptMode)
    return {target=target,approach=approach,reserve=reserve,urgent=urgent,point=point}
end

local function qualified(J,bot,s,creep,point,purpose)
    if not visible(J,creep) or not point then return false end
    local d=J.QualifyLaneCreepApproach(bot,s.lane,creep,point,s.enemyTower,s.enemies,purpose)
    if d and d.allow==true and d.clock==s.clock and d.target==creep and d.point==point then return true end
    s.resourceRefusal=d and d.reason or 'qualification-unavailable'
    return false
end

function M.Offer(J,bot,s,resource,offer)
    local hit=resource.target
    s.resourceReserved=resource.reserve==true
    local ready=false
    if hit and (s.core or J.CanSupportTakeLaneLastHit(bot,hit)) then
        if not resource.approach and qualified(J,bot,s,hit,s.origin,'lane-last-hit') then
            ready=offer('lastHit','attack',{target=hit,targetVisible=true,reason='qualified-last-hit'}).eligible
        elseif resource.approach and qualified(J,bot,s,hit,resource.point,'lane-last-hit') then
            ready=offer('receive','move',{target=hit,point=resource.point,routeKnown=true,priority=Plan.Priority.lastHit-1,
                reason=resource.urgent and 'urgent-resource-approach' or 'timed-resource-approach'}).eligible
        end
    end
    local deny,reserve=J.GetLaningDenyTarget(bot,s.alliedWave,s.enemyTower,s.enemies)
    s.resourceReserved=s.resourceReserved or reserve==true
    if deny and not J.ShouldSaveSideDenySwing(bot,deny,s.wave,s.enemyTower,s.enemies)
        and qualified(J,bot,s,deny,s.origin,'lane-last-hit') then
        local proposal=offer('deny','attack',{target=deny,targetVisible=true,reason='qualified-deny'})
        ready=ready or proposal.eligible
    end
    return ready
end

function M.Receive(J,E,bot,s,offer)
    if #s.wave==0 then return end
    local setup,decision=J.GetLaningCreepPosition(bot,s.lane,s.wave,s.enemyTower,s.enemies,false,'lane-setup')
    local closest,distance
    for _,unit in ipairs(s.wave)do
        local gap=E.GetUnitToUnitDistance(bot,unit)
        if not distance or gap<distance then closest,distance=unit,gap end
    end
    local target=type(decision)=='table' and decision.target or closest
    local ready=type(decision)=='table' and decision.allow==true and decision.clock==s.clock
        and decision.point==setup and visible(J,target)
    if setup and (ready or qualified(J,bot,s,target,setup,'lane-setup'))
        and E.GetUnitToLocationDistance(bot,setup)>Plan.MoveArrivalDistance then
        offer('receive','move',{target=target,point=setup,routeKnown=true,reason='wave-contact-position'})
    end
    -- Experience-only coverage is an auxiliary job, not a core's last-hit
    -- position. Cores use the qualified ordinary contact provider above.
    if not s.core and distance and distance>1100 then
        local point=J.VectorTowards(closest:GetLocation(),s.origin,1100)
        local d=J.GetSideSupportAdvanceDecision(bot,point,s.enemies,s.enemyTower,'lane-return')
        if d and d.allow==true and d.now==s.clock and d.dispatchPoint then
            offer('receive','move',{point=d.dispatchPoint,routeKnown=true,reason='qualified-experience-contact'})
        end
    end
end

return M
