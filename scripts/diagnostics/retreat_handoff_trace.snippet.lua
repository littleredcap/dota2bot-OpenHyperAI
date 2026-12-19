local function traceSelectedRetreatHandoff(phase,risk,input)
    if bot.xingyiLaneSafetyTrace~=true then return end
    local at=DotaTime()
    if at<0 or at>615 then return end
    local exit=risk and risk.laneExit
    local chosen=input or selectedRetreat
    local picked=type(chosen)=="table" and chosen or exit
    -- Only the timed pending handoff needs per-callback output. Ordinary
    -- active retreat legs keep the original rate-limited safety trace.
    if type(picked)~="table" or type(picked.pickedAt)~="number" then return end
    local pickedAt=picked.pickedAt
    local receipt=type(picked.selectionHandoff)=="table" and picked.selectionHandoff
    local leg=bot.publicLaneRetreat
    local function publicName(unit)
        if not unit then return "none" end
        if unit:IsNull() or not unit:CanBeSeen() then return "unseen" end
        return unit:GetUnitName()
    end
    local ability=bot:GetCurrentActiveAbility()
    local here=bot:GetLocation()
    print(string.format("[XY retreat-handoff] t=%.3f phase=%s hero=%s mode=%s action=%s activity=%s queued=%d selected=%s hasExit=%s liveReason=%s receivedAt=%.6f receiptOrigin=%s receiptUsed=%s pickedAt=%.6f age=%.6f reason=%s rawTarget=%s attackTarget=%s active=%s cast=%s using=%s channel=%s rooted=%s legStarted=%.6f legDeadline=%.6f pos=%.3f,%.3f emergency=%s rejectGate=%s liveHP=%.1f reserve=%.1f risk=%.1f heroRisk=%.1f",
        at,phase,botName,tostring(bot:GetActiveMode()),tostring(bot:GetCurrentActionType()),tostring(bot:GetAnimActivity()),bot:NumQueuedActions(),tostring(not not chosen),
        tostring(exit~=nil),exit and exit.reason or "none",receipt and receipt.enteredAt or -1,receipt and receipt.origin or "none",receipt and tostring(receipt.used) or "none",
        pickedAt,at-pickedAt,exit and exit.reason or picked.reason or "none",publicName(bot:GetTarget()),publicName(bot:GetAttackTarget()),
        ability and ability:GetName() or "none",tostring(bot:IsCastingAbility()),tostring(bot:IsUsingAbility()),tostring(bot:IsChanneling()),tostring(bot:IsRooted()),leg and leg.started or -1,leg and leg.deadline or -1,here.x,here.y,risk and tostring(risk.disengage==true) or "unobserved",risk and risk.xyPursuitGate or "unobserved",risk and risk.xyPursuitHP or -1,risk and risk.xyPursuitReserve or -1,risk and risk.damage or -1,risk and risk.heroDamage or -1))
end
