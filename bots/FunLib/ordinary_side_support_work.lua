-- Read-only successor check for ordinary side-T1 defense. Main Lane keeps
-- execution and requalification; this module never orders or reserves work.
local M={}

function M.Plan(J,E,bot,lane)
    local now=E.DotaTime()
    if now<0 or now>=600 or bot:GetAssignedLane()~=lane
        or not J.UsesSideSupportAdvance(bot) or J.IsCore(bot)
        or not J.IsInLaningPhase(bot) or J.IsRetreating(bot)
        or J.CanNotUseAction(bot,false,true) or J.IsDisabled(bot)
        or bot:IsDisarmed() or bot:IsRooted() or bot:NumQueuedActions()>0
        or J.GetEnemiesAroundAncient(bot,3200)>0 or J.Utils.IsTeamPushingSecondTierOrHighGround(bot)
        or bot:HasModifier('modifier_teleporting') then return end
    if J.HasPendingLaningLastHit(bot) then return {kind='protected'} end
    local current=bot:GetAttackTarget()
    if J.IsValid(current) and current:CanBeSeen() and current:IsCreep()
        and J.IsFinishingLaningAttack(bot,current) then return {kind='protected'} end
    if bot.ohaLaneCamp then return end
    local _,recovering,reason=J.GetLaningHoldTower(bot)
    if recovering or reason=='supply' or reason=='recovery'
        or J.Customize.TestSideRecoveryTransit and J.KeepSideRecoveryTransit(bot) then return end
    local enemies=J.GetNearbyHeroes(bot,1600,true,E.BOT_MODE_NONE)
    local tower=bot:GetNearbyTowers(1200,true)[1]
    if J.IsLaningUnderPressure(bot,enemies,tower) then return end
    local state=J.GetSideSupportAdvanceDecision(bot,nil,enemies,tower,'ordinary-defense-current')
    if not state or state.allow~=true then return end
    local wave={}
    for _,creep in ipairs(bot:GetNearbyLaneCreeps(1600,true)) do
        if J.IsValid(creep) and creep:CanBeSeen() and creep:IsCreep() then wave[#wave+1]=creep end
    end
    local target,approach,_,_,point=J.GetLaningLastHitTarget(bot,wave,tower,J.GetLaningAttackDamage(bot),enemies)
    local function qualified(creep,at,continuation)
        if not at or not J.IsValid(creep) or not creep:CanBeSeen() or not creep:IsCreep() then return end
        local decision=J.QualifyLaneCreepApproach(bot,lane,creep,at,tower,enemies,'lane-last-hit',continuation)
        if decision and decision.allow==true and decision.clock==now
            and decision.target==creep and decision.point==at
            and (decision.kind=='in-range' or decision.kind=='step' or decision.kind=='stage') then return decision end
    end
    if target and not approach then
        point=bot:GetLocation()
        local decision=qualified(target,point)
        if decision and decision.kind=='in-range' then return {kind='shot',target=target,point=point,tower=tower,enemies=enemies} end
    end
    local prior=bot.ohaLaneCreepApproachLastOrder
    if prior and prior.purpose=='lane-last-hit' and now<prior.expires
        and J.OwnsLaneMove(bot,prior.moveOwner) and qualified(prior.target,prior.nativePoint,prior) then
        return {kind='keep'}
    end
    if approach and qualified(target,point) then return {kind='move',target=target,point=point,tower=tower,enemies=enemies} end
end

function M.Ready(J,E,bot,lane)
    return M.Plan(J,E,bot,lane)~=nil
end

return M
