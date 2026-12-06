-- One executor for the new lane owner. API acceptance and real progress are
-- separate; continuing a move never renews a task or reissues it every Think.
local Plan=require(GetScriptDirectory()..'/FunLib/lane_plan')
local Recovery=require(GetScriptDirectory()..'/FunLib/side_lane_recovery')
local Resources=require(GetScriptDirectory()..'/FunLib/side_lane_resources')
local M={}
local function samePoint(J,a,b) return a and b and J.GetLocationToLocationDistance(a,b)<=1 end

function M.Submit(J,E,bot,state,method,target)
    local old=state.execution
    local current=J.CurrentActionSubmission(bot)
    local move=method=='Action_MoveToLocation'
    local same=old and old.receipt==current and old.requestedMethod==method
        and (method=='Action_MoveToLocation' and samePoint(J,old.point,target)
            or method=='Action_AttackUnit' and old.target==target)
    local now=E.DotaTime()
    if move then
        local gap=E.GetUnitToLocationDistance(bot,target)
        if type(gap)~='number' or gap~=gap or math.abs(gap)==math.huge then return nil,'unknown-move-geometry' end
        if gap<=Plan.MoveArrivalDistance then return same and old.receipt or nil,'arrived' end
    end
    if same and method=='Action_MoveToLocation' then
        local gap=E.GetUnitToLocationDistance(bot,target)
        if gap+8<old.lastDistance then
            old.lastProgress,old.lastPoint,old.lastDistance=now,bot:GetLocation(),gap
        end
        local expected=old.method=='Action_MoveDirectly' and E.BOT_ACTION_TYPE_MOVE_TO_DIRECTLY or E.BOT_ACTION_TYPE_MOVE_TO
        if bot:GetCurrentActionType()==expected and now-old.lastProgress<=1.2 then
            return old.receipt,'moving'
        end
        -- One same-endpoint correction is allowed, only after fresh planning.
        -- There is no rolling lease: a second stationary observation is exposed
        -- to the planner as blocked work, not called successful execution.
        if old.corrected then state.blocked={point=target,origin=bot:GetLocation(),at=now,reason='move-without-progress'};return nil,'blocked' end
    elseif same and method=='Action_AttackUnit' and bot:GetAttackTarget()==target
        and bot:GetLastAttackTime()==old.previousRelease and now<old.attackUntil then
        return old.receipt,'windup'
    elseif same and method=='Action_AttackUnit' and bot:GetLastAttackTime()==old.previousRelease then
        if now<old.attackUntil then return old.receipt,'attack-submission-pending' end
        if old.corrected then
            state.blocked={target=target,origin=bot:GetLocation(),at=now,release=old.previousRelease,reason='attack-without-release'}
            return nil,'attack-blocked'
        end
    end
    local receipt
    local actualMethod=method
    if move and J.GetLaneResourcePrecisionMethod then actualMethod=J.GetLaneResourcePrecisionMethod(bot,target) end
    if method=='Action_AttackUnit' and target:IsCreep() and target:GetTeam()~=E.TEAM_NEUTRAL then receipt=J.IssueLaningAttack(bot,target,true)
    elseif method=='Action_AttackUnit' then receipt=J.IssueOwnedAction(bot,'unified-side-lane',method,target,true)
    else receipt=J.IssueOwnedAction(bot,'unified-side-lane',actualMethod,target) end
    if not receipt then return nil,'not-submitted' end
    if state.returnLeg and state.returnLeg.receipt~=receipt then state.returnLeg=nil end
    if state.resourceLeg and state.resourceLeg.receipt~=receipt then state.resourceLeg=nil end
    state.resourceWait=nil
    if method=='Action_AttackUnit' then bot:SetTarget(target) end
    local impact,windup
    if method=='Action_AttackUnit' then impact,windup=J.GetAttackProDelayTime(bot,target) end
    state.execution={receipt=receipt,method=actualMethod,requestedMethod=method,target=method=='Action_AttackUnit' and target or nil,
        point=method=='Action_MoveToLocation' and target or nil,submittedAt=now,
        corrected=same and (move or method=='Action_AttackUnit' and bot:GetLastAttackTime()==old.previousRelease) or false,
        previousRelease=bot:GetLastAttackTime(),
        attackUntil=now+(windup or 0.3)+0.13,lastProgress=now,lastPoint=bot:GetLocation(),
        lastDistance=method=='Action_MoveToLocation' and E.GetUnitToLocationDistance(bot,target) or 0}
    state.blocked=nil
    return receipt,'submitted'
end

function M.Run(J,E,bot,state,snapshot,decision)
    if snapshot.clock~=E.DotaTime() or decision.clock~=snapshot.clock
        or snapshot.actor~=bot or snapshot.submission~=J.CurrentActionSubmission(bot) then return false,'stale-execution-input' end
    state.work,state.transition=Plan.Advance(state.work,decision)
    if decision.kind=='delegate' then
        Recovery.Release(state,decision.reason,snapshot.clock)
        if bot.ohaLaneCamp and E.Camp then E.Camp.Cancel(bot,'macro-duty-takeover') end
        state.execution,state.drag,state.returnLeg,state.resourceLeg,state.resourceWait=nil,nil,nil,nil,nil
        return false,decision.reason
    end
    if decision.kind=='protect' or decision.kind=='observe' then return true,decision.reason end
    local p=decision.proposal
    if p.mode~=bot:GetActiveMode() then return true,'waiting-for-selected-mode' end
    if p.action=='nativeLane' then return true,'native-lane-executor' end
    if p.action=='native' then Recovery.Accept(J,E,bot,state,p);return false,p.reason end
    if p.interruptChannel then
        if decision.kind~='survival'or p.action~='move'or not snapshot.commitment
            or snapshot.commitment.channel~=p.interruptChannel then return true,'channel-identity-changed'end
        local receipt=J.IssueOwnedAction(bot,'unified-channel-survival','Action_ClearActions',true)
        if not receipt then return true,'channel-stop-not-submitted'end
        state.execution,state.drag,state.returnLeg,state.resourceLeg,state.resourceWait=nil,nil,nil,nil,nil
    end
    if p.action=='wait' then
        if bot.ohaLaneCamp and E.Camp then E.Camp.Cancel(bot,'lane-timing-or-wait') end
        if p.recoveryLocal then
            -- Canceling a remembered Lua receipt does not stop a native C++
            -- movement. The selected fresh owner must stop that actual action.
            -- True windups, casting, queues and TP were protected by the plan.
            if snapshot.action~=E.BOT_ACTION_TYPE_IDLE then
                local receipt=J.IssueOwnedAction(bot,'unified-local-recovery','Action_ClearActions',false)
                if not receipt then return true,'local-recovery-stop-not-submitted' end
                state.execution,state.drag,state.returnLeg,state.resourceLeg,state.resourceWait=nil,nil,nil,nil,nil
            end
            return true,'local-recovery-held'
        end
        if p.resourceWindow then
            -- Selected, freshly qualified in-place work may stop an old native
            -- movement. Real windups/casts/queues were protected before here.
            if snapshot.action~=E.BOT_ACTION_TYPE_IDLE then
                local receipt=J.IssueOwnedAction(bot,'unified-resource-window','Action_ClearActions',false)
                if not receipt then return true,'resource-hold-not-submitted' end
                state.execution,state.resourceLeg=nil,nil
            end
            local old=state.resourceWait
            state.resourceWait={target=p.target,kind=decision.kind,deadline=p.resourceDeadline,
                startedAt=old and old.startedAt or snapshot.clock}
            return true,'resource-window-selected'
        end
        local old=state.execution
        if old and old.receipt==J.CurrentActionSubmission(bot) then
            J.CancelOwnedAction(bot,old.receipt)
        end
        return true,p.reason
    end
    -- A camp is a subordinate state machine. It can issue only through this
    -- funnel while selected; ordinary modes and their cleanup never run beside it.
    if p.action=='camp' then
        E.Camp.Think(bot,p.camp,function(method,target) return M.Submit(J,E,bot,state,method,target) end)
        return true,'camp-selected'
    end
    if bot.ohaLaneCamp and E.Camp then E.Camp.Cancel(bot,'lane-work-preemption') end
    if decision.kind~='returnLane' then state.returnLeg=nil end
    if p.action~='drag' then state.drag=nil end
    if p.action=='drag' then
        if state.drag and state.drag.target==p.target and state.drag.receipt==J.CurrentActionSubmission(bot) then
            if snapshot.clock>=state.drag.cancelAt then
                local order,phase=M.Submit(J,E,bot,state,'Action_MoveToLocation',p.point)
                if order then
                    state.drag.receipt=order
                    state.drag.returning=true
                elseif phase=='blocked' then
                    state.drag=nil
                end
            end
        else
            local order=M.Submit(J,E,bot,state,'Action_AttackUnit',p.target)
            if order then
                state.drag={target=p.target,point=p.point,receipt=order,cancelAt=snapshot.clock+0.35,
                    deadline=snapshot.clock+0.35+E.GetUnitToLocationDistance(bot,p.point)/math.max(1,bot:GetCurrentMovementSpeed())+0.8}
                -- Match the original shared aggro provider: the retry spacing
                -- starts at acceptance, even when the return later fails.
                bot.ohaCreepDragNext=snapshot.clock+5
            end
        end
        return true,'creep-aggro-selected'
    end
    if p.action=='cast' then
        J.IssueOwnedAction(bot,'unified-lane-peel','Action_UseAbilityOnEntity',p.ability,p.target)
        return true,'peel-submitted'
    end
    if p.action=='tree' then
        local receipt=J.IssueRecoveryTreeItem(bot,'unified-lane-recovery',p.item,p.tree)
        return true,receipt and 'healing-submitted' or 'healing-not-submitted'
    end
    local receipt,phase=M.Submit(J,E,bot,state,p.action=='attack' and 'Action_AttackUnit' or 'Action_MoveToLocation',p.target and p.action=='attack' and p.target or p.point)
    if receipt then Recovery.Accept(J,E,bot,state,p,receipt) end
    if receipt then Resources.AcceptLeg(J,bot,state,snapshot,p,receipt) end
    if receipt and decision.kind=='returnLane' then
        state.returnLeg={receipt=receipt,point=p.point,goal=p.returnGoal,deadline=p.returnDeadline}
    end
    return true,receipt and phase or phase or 'not-submitted'
end

return M
