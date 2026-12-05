local Snapshot=require(GetScriptDirectory()..'/FunLib/side_lane_snapshot')
local Plan=require(GetScriptDirectory()..'/FunLib/lane_plan')
local Execution=require(GetScriptDirectory()..'/FunLib/side_lane_execution')
local M={Revision='unified-side-lane-v6'}

local function optional(decision)
    return decision and decision.kind=='nativeLane' and decision.proposal.optional==true
end

local function engine()
    return setmetatable({Camp=require(GetScriptDirectory()..'/FunLib/lane_camp')},{__index=_G})
end

function M.InScope(J,bot,E) return Snapshot.InScope(J,E or _G,bot) end

-- Read-only allied ownership query. It observes actual Lane selection, never
-- probes or advances a teammate's private task lifecycle.
function M.OwnsNativeResources(J,bot,E)
    E=E or _G
    return M.InScope(J,bot,E) and J.IsCore(bot) and bot:GetActiveMode()==E.BOT_MODE_LANING
end

local function protectsAction(state,s,d)
    if d.kind=='protect' and (s.commitment.hard or not s.mustEscape) then return true end
    -- A fake order and its mandatory return are one accepted micro action.
    -- The zero-queue gap must not let a spell append behind the fake attack.
    return d.action=='drag' and state.drag and state.drag.receipt==s.submission
        and s.clock<=state.drag.deadline and not s.mustEscape or false
end

local function currentSnapshot(state,J,bot,E)
    local s=state.snapshot
    return s and s.clock==E.DotaTime() and s.submission==J.CurrentActionSubmission(bot)
        and s.mode==bot:GetActiveMode() and s.action==bot:GetCurrentActionType()
        and s.attackTarget==bot:GetAttackTarget() and s.lastAttack==bot:GetLastAttackTime()
end

local function observe(J,bot,E,fresh,selected)
    local state=bot.ohaUnifiedSideLane or {}
    bot.ohaUnifiedSideLane=state
    if not state.policy then
        state.policy=function(actor,method)
            if not M.InScope(J,actor,E) then return true end
            if state.expert and state.expert.failed then return false end
            -- Spell/item use remains with its expert. Ordinary move/attack and
            -- Clear cannot sneak in through an old mode or idle callback.
            local ordinary=method:find('Move',1,true) or method:find('Attack',1,true)
                or method:find('ClearActions',1,true)
            if not ordinary then return true end
            if state.dispatching then return true end
            -- Mark preparation incomplete before refreshing: if either the
            -- fresh guard or an observation fails, later queue calls in this
            -- callback cannot append behind an action that was not cleared.
            local preparing=method=='Action_ClearActions' and state.expert
            if preparing then preparing.failed='preparation-incomplete' end
            if not currentSnapshot(state,J,actor,E) then
                observe(J,actor,E,true)
            end
            local d=state.decision
            if method=='Action_ClearActions' and state.expert
                and not protectsAction(state,state.snapshot,d) then
                preparing.failed=nil
                return true
            elseif preparing then return false end
            if d and (d.kind=='delegate' or d.proposal and d.proposal.action=='native'
                and d.proposal.mode==actor:GetActiveMode()) then return true end
            local external=state.external
            return optional(d) and external and external.clock==E.DotaTime()
                and external.mode==actor:GetActiveMode() or false
        end
        bot.ohaActionPolicy=state.policy
    end
    if fresh or not currentSnapshot(state,J,bot,E) then
        state.snapshot=Snapshot.Capture(J,E,bot,state,selected)
        state.decision=Plan.Choose(state.snapshot)
        -- Native modes have no Lua Think and do not replace a Lua receipt.
        -- Observe selection for every native successor, including Retreat;
        -- otherwise an old Lua subtask can keep forcing that successor forever.
        local nextAction=state.decision.proposal
        if nextAction and (nextAction.action=='nativeLane' or nextAction.action=='native')
            and state.snapshot.mode==nextAction.mode then
            state.work,state.transition=Plan.Advance(state.work,state.decision)
            state.execution,state.drag,state.returnLeg=nil,nil,nil
        end
    end
    return state,state.snapshot,state.decision
end

function M.Bid(J,bot,mode,E)
    E=E or engine()
    if not M.InScope(J,bot,E) then return nil end
    -- Lane intentionally has no Lua Think under the native executor. Keep
    -- submission feedback observable even while that executor is selected.
    if J.Customize.TraceEngineDispatch and J.Customize.TraceLaneShotTiming then
        require(GetScriptDirectory()..'/FunLib/lane_shot_timing').Poll(J.Customize,bot)
    end
    local state,s,decision=observe(J,bot,E,false)
    if J.Customize.TraceEngineDispatch then
        require(GetScriptDirectory()..'/FunLib/engine_probe').Emit(J.Customize,bot,'unified-side-lane-bid',0.7,
            M.Revision,'kind='..tostring(decision.kind),'reason='..tostring(decision.reason),
            'selectedMode='..tostring(s.mode),'action='..tostring(s.action),'lastAttack='..tostring(s.lastAttack),
            'target='..tostring(decision.target),'x='..tostring(s.origin and s.origin.x),
            'y='..tostring(s.origin and s.origin.y),'resourceRefusal='..tostring(s.resourceRefusal),
            'queue='..tostring(s.queued),'first='..tostring(s.queuedFirst),
            'method='..tostring(s.submission and s.submission.method),
            'source='..tostring(s.submission and s.submission.source),
            'expert='..tostring(s.submission and s.submission.expert),
            'dragReceipt='..tostring(state and state.drag and state.drag.receipt.id))
    end
    return Plan.ModeBid(decision,mode)
end

-- Optional map work keeps its existing expert, but only after the common
-- arbiter has proved there is no current lane action or timing reservation.
function M.OptionalBid(J,bot,mode,E)
    E=E or engine()
    if not M.InScope(J,bot,E) then return nil end
    local _,_,decision=observe(J,bot,E,false)
    if optional(decision) then return nil end
    return Plan.ModeBid(decision,mode)
end

function M.OptionalThink(J,bot,mode,E)
    E=E or engine()
    if not M.InScope(J,bot,E) then return false end
    local state,_,decision=observe(J,bot,E,true)
    if optional(decision) and mode==bot:GetActiveMode() then
        state.external={clock=E.DotaTime(),mode=mode}
        return false
    end
    if decision.kind=='delegate' then return false end
    return true
end

function M.Think(J,bot,mode,E)
    E=E or engine()
    if not M.InScope(J,bot,E) then return false end
    if mode~=bot:GetActiveMode() then return true end
    -- A selected callback must reobserve. A cached bid is never permission to
    -- replace a newly started attack, cast, teleport or a newer action receipt.
    local state,snapshot,decision=observe(J,bot,E,true,true)
    state.dispatching=true
    local ok,handled,phase=pcall(Execution.Run,J,E,bot,state,snapshot,decision)
    state.dispatching=false
    if not ok then error(handled,0) end
    state.phase=phase
    if J.Customize.TraceEngineDispatch then
        local submitted=J.CurrentActionSubmission(bot)
        require(GetScriptDirectory()..'/FunLib/engine_probe').Emit(J.Customize,bot,'unified-side-lane',0.7,
            M.Revision,'kind='..tostring(decision.kind),'reason='..tostring(decision.reason),
            'phase='..tostring(phase),'mode='..tostring(mode),'submission='..tostring(submitted and submitted.id),
            'target='..tostring(decision.target),'workSince='..tostring(state.work and state.work.startedAt),
            'action='..tostring(snapshot.action),'lastAttack='..tostring(snapshot.lastAttack),
            'x='..tostring(snapshot.origin and snapshot.origin.x),'y='..tostring(snapshot.origin and snapshot.origin.y),
            'goalX='..tostring(decision.point and decision.point.x),'goalY='..tostring(decision.point and decision.point.y),
            'wave='..tostring(snapshot.wave and #snapshot.wave),'resourceRefusal='..tostring(snapshot.resourceRefusal),
            'rejected='..tostring(bot.ohaActionPolicyRejected and bot.ohaActionPolicyRejected.method),
            'rejectedAt='..tostring(bot.ohaActionPolicyRejected and bot.ohaActionPolicyRejected.clock),
            'rejectedAgainst='..tostring(bot.ohaActionPolicyRejected and bot.ohaActionPolicyRejected.submission))
    end
    return handled
end

-- Hero spell/item callbacks share the observed real commitment. Ordinary idle
-- recovery movement must be disabled separately while the lane owns decisions.
function M.ProtectsAction(J,bot,E)
    E=E or engine()
    if not M.InScope(J,bot,E) then return false end
    local state,s,d=observe(J,bot,E,true)
    return protectsAction(state,s,d)
end

-- The existing expert owns its Clear/PT/skill preparation only inside this
-- synchronous call. This grants no Move/Attack permission and no timed lease.
function M.RunExpert(J,bot,fn,E,label)
    E=E or engine()
    if not M.InScope(J,bot,E) then return fn() end
    local state,s,d=observe(J,bot,E,true)
    if protectsAction(state,s,d) then return false,'protected-action' end
    local prior,before=state.expert,J.CurrentActionSubmission(bot)
    local expert={label=label or 'ability-item'}
    state.expert=expert
    local ok,value=pcall(fn)
    state.expert=prior
    if expert.failed and prior then prior.failed=expert.failed end
    local receipt=J.CurrentActionSubmission(bot)
    if receipt and receipt~=before then receipt.expert=label or 'ability-item' end
    if not ok then error(value,0) end
    if expert.failed then return false,'expert-preparation-rejected' end
    return value
end

return M
