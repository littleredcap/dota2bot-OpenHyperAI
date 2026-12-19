local function traceSelectedRetreatHandoff(phase,risk,input)
    if bot.xingyiLaneSafetyTrace~=true then return end
    local at=DotaTime()
    if at<0 or at>615 then return end
    local exit=risk and risk.laneExit
    local chosen=input or selectedRetreat
    local leg=bot.publicLaneRetreat
    if not chosen and not exit and not leg then return end
    local picked=type(chosen)=="table" and chosen or exit
    local pickedAt=picked and picked.pickedAt
    local function publicName(unit)
        if not unit then return "none" end
        if unit:IsNull() or not unit:CanBeSeen() then return "unseen" end
        return unit:GetUnitName()
    end
    local ability=bot:GetCurrentActiveAbility()
    local here=bot:GetLocation()
    print(string.format("[XY retreat-handoff] t=%.3f phase=%s hero=%s mode=%s action=%s activity=%s queued=%d selected=%s pickedAt=%.6f age=%.6f reason=%s rawTarget=%s attackTarget=%s active=%s cast=%s using=%s channel=%s rooted=%s legStarted=%.6f legDeadline=%.6f pos=%.3f,%.3f",
        at,phase,botName,tostring(bot:GetActiveMode()),tostring(bot:GetCurrentActionType()),tostring(bot:GetAnimActivity()),bot:NumQueuedActions(),tostring(not not chosen),
        pickedAt or -1,pickedAt and at-pickedAt or -1,exit and exit.reason or picked and picked.reason or "none",publicName(bot:GetTarget()),publicName(bot:GetAttackTarget()),
        ability and ability:GetName() or "none",tostring(bot:IsCastingAbility()),tostring(bot:IsUsingAbility()),tostring(bot:IsChanneling()),tostring(bot:IsRooted()),leg and leg.started or -1,leg and leg.deadline or -1,here.x,here.y))
end
