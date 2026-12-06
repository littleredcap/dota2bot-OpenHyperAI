local Snapshot=require(GetScriptDirectory()..'/FunLib/side_lane_snapshot')
local Plan=require(GetScriptDirectory()..'/FunLib/lane_plan')
local Execution=require(GetScriptDirectory()..'/FunLib/side_lane_execution')
local Recovery=require(GetScriptDirectory()..'/FunLib/side_lane_recovery')
local Resources=require(GetScriptDirectory()..'/FunLib/side_lane_resources')
local M={Revision='unified-side-lane-v21'}

local function optional(decision)
    return decision and decision.kind=='nativeLane' and decision.proposal.optional==true
end

-- The complete Lua Attack successor may compete only with ordinary default
-- Lane. A resource timing reservation is a real job, not that default.
local function combatFallback(decision)
    return decision and decision.kind=='nativeLane' and decision.proposal
        and decision.proposal.priority==Plan.Priority.nativeLane
end

local function engine()
    return setmetatable({Camp=require(GetScriptDirectory()..'/FunLib/lane_camp')},{__index=_G})
end

function M.InScope(J,bot,E) return Snapshot.InScope(J,E or _G,bot) end

-- An own accepted reset is private task state. Allied planning gets the
-- original public return predicate, never an invented view of that task.
function M.AllowsRecoveryDeparture(J,bot,E)
    E=E or _G
    if type(E.GetBot)~='function' or bot~=E.GetBot() or not M.InScope(J,bot,E) then return true end
    return Recovery.AllowsDeparture(J,bot,bot.ohaUnifiedSideLane)
end

-- Roam is our dispatch channel, not a declaration of hero pursuit. This
-- adapter reads only this VM's own task and never refreshes bids or actions.
-- Teammates retain their public engine mode; private Lua state is not shared.
function M.CurrentTaskContext(J,bot,E)
    E=E or _G
    if type(E.GetBot)~='function' or bot~=E.GetBot() then return nil end
    if not M.InScope(J,bot,E) or bot:GetActiveMode()~=E.BOT_MODE_ROAM then return nil end
    local state=bot.ohaUnifiedSideLane
    if not state then return 'unknown' end
    local d=state.decision
    if d and d.kind=='delegate' then return nil end
    if state.recoveryGoal then return 'retreat' end
    if not d then return 'unknown' end
    if d.kind=='protect' then d=state.work and state.work.decision end
    if not d then return 'unknown' end
    if d.kind=='survival' or d.proposal and (d.proposal.recoveryHome or d.proposal.recoveryLocal)
        or d.reason=='fountain-regeneration' then return 'retreat' end
    if d.kind=='rescue' then return 'rescue' end
    if d.kind=='observe' then return 'unknown' end
    return 'laning'
end

local function publicCoreScope(J,bot,E)
    if not M.InScope(J,bot,E) or not J.IsCore(bot) then return false end
    if type(J.GetPosition)~='function' then return nil end
    local role=J.GetPosition(bot)
    if role==nil then return nil end
    if role~=1 and role~=3 then return false end
    local overrides=J.Utils and J.Utils.BuggyHeroesDueToValveTooLazy
    if type(overrides)~='table' then return nil end
    if overrides[bot:GetUnitName()] then return false end
    return true
end

-- Read-only allied ownership query. It observes actual Lane selection, never
-- probes or advances a teammate's private task lifecycle.
function M.OwnsNativeResources(J,bot,E)
    E=E or _G
    local observed,scope=pcall(publicCoreScope,J,bot,E)
    return observed and scope==true and bot:GetActiveMode()==E.BOT_MODE_LANING
end

-- A teammate's physical ability to hit a creep is not a future order. Native
-- Lane owns that ordinary job; actual observed creep attacks retain it across
-- modes. Hero combat/casting cannot reserve a hypothetical later creep hit.
-- Unknown private macro/micro contexts remain unknown, never probed here.
local function reserveLastHit(J,bot,creep,E)
    -- Some allied handles do not expose the complete own-bot interface. A
    -- failed read is uncertainty, not permission to erase the old claim.
    local inScope=publicCoreScope(J,bot,E)
    if inScope==nil then return nil,'owner-scope-unknown' end
    if not inScope then return nil,'outside-unified-scope' end
    local target,action=bot:GetAttackTarget(),bot:GetCurrentActionType()
    if type(action)~='number' or action~=action or action<0 or action==math.huge then return nil,'owner-action-unknown' end
    if target==creep and action==E.BOT_ACTION_TYPE_ATTACK then
        return true,'observed-creep-attack'
    end
    if target and target:CanBeSeen() and J.IsValidHero(target) and action==E.BOT_ACTION_TYPE_ATTACK then
        return false,'core-hero-attack'
    end
    if J.IsAttacking(bot) then return nil,'current-attack-target-unknown' end
    if bot:IsUsingAbility() or bot:IsCastingAbility() or bot:IsChanneling()
        or bot:HasModifier('modifier_teleporting') then return false,'core-other-action' end
    local mode=bot:GetActiveMode()
    if mode==E.BOT_MODE_LANING then return true,'native-core-resource-owner' end
    if mode==E.BOT_MODE_ATTACK then return false,'core-hero-combat' end
    return nil,'owner-context-unknown'
end

function M.CanReserveLastHit(J,bot,creep,E)
    local observed,claim,reason=pcall(reserveLastHit,J,bot,creep,E or _G)
    if not observed then return nil,'owner-observation-unknown' end
    return claim,reason
end

local function protectsAction(state,s,d)
    -- An exit bid does not authorize another expert to replace the channel.
    -- Its current identity is canceled only by the selected survival consumer.
    if s.commitment and s.commitment.channel then return true end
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
        state.policy=function(actor,method,first,second)
            if not M.InScope(J,actor,E) then return true end
            if state.expert and state.expert.failed then return false end
            if state.recoveryGoal and Recovery.IsTravelCast(method,first) then
                -- Completion is observed before the scroll/skill spends mana.
                -- Thus an actually recovered actor does not resurrect its old
                -- reset when the accepted departure consumes that mana.
                observe(J,actor,E,true)
                return Recovery.AllowsTravel(J,E,actor,state,method,second)
            end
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
            if d and d.proposal and d.proposal.teamRune then
                return actor:GetActiveMode()==E.BOT_MODE_RUNE
                    and require(GetScriptDirectory()..'/FunLib/team_rune_task').Dispatching(actor)
            end
            if d and (d.kind=='delegate' or d.proposal and d.proposal.action=='native'
                and d.proposal.mode==actor:GetActiveMode()) then return true end
            local external=state.external
            local combat=state.combatDispatch
            if combat and combat.clock==E.DotaTime() and actor:GetActiveMode()==E.BOT_MODE_ATTACK
                and combatFallback(d) then return true end
            return optional(d) and external and external.clock==E.DotaTime()
                and external.mode==actor:GetActiveMode() or false
        end
        bot.ohaActionPolicy=state.policy
    end
    if fresh or not currentSnapshot(state,J,bot,E) then
        if state.localHold and state.localHold.receipt~=J.CurrentActionSubmission(bot) then state.localHold=nil end
        Recovery.RefreshGoal(J,E,bot,state,M.InScope(J,bot,E))
        state.snapshot=Snapshot.Capture(J,E,bot,state,selected)
        Resources.Refresh(state,state.snapshot)
        state.decision=Plan.Choose(state.snapshot)
        if state.decision.kind=='delegate' then
            Recovery.Release(state,state.decision.reason,E.DotaTime());state.localHold=nil
        end
        -- Native modes have no Lua Think and do not replace a Lua receipt.
        -- Observe selection for every native successor, including Retreat;
        -- otherwise an old Lua subtask can keep forcing that successor forever.
        local nextAction=state.decision.proposal
        if nextAction and (nextAction.action=='nativeLane' or nextAction.action=='native')
            and state.snapshot.mode==nextAction.mode then
            state.work,state.transition=Plan.Advance(state.work,state.decision)
            Recovery.Accept(J,E,bot,state,nextAction)
            state.execution,state.drag,state.returnLeg,state.resourceLeg=nil,nil,nil,nil
            if not nextAction.recoveryLocal then state.localHold=nil end
        elseif state.snapshot.mode==E.BOT_MODE_ATTACK and state.decision.kind=='nativeLane'
            and nextAction.priority<Plan.Priority.deny then
            -- Native Attack remains engine-owned; its actual selection with no
            -- qualified lane work also completes the old Lua contact leg.
            state.execution,state.drag,state.returnLeg,state.resourceLeg=nil,nil,nil,nil
        end
    end
    return state,state.snapshot,state.decision
end

function M.Bid(J,bot,mode,E)
    E=E or engine()
    if not M.InScope(J,bot,E) then
        if type(E.GetBot)=='function' and bot==E.GetBot() and bot.ohaUnifiedSideLane then
            Recovery.RefreshGoal(J,E,bot,bot.ohaUnifiedSideLane,false)
        end
        return nil
    end
    -- Lane intentionally has no Lua Think under the native executor. Keep
    -- submission feedback observable even while that executor is selected.
    if J.Customize.TraceEngineDispatch and J.Customize.TraceLaneShotTiming then
        require(GetScriptDirectory()..'/FunLib/lane_shot_timing').Poll(J.Customize,bot)
    end
    local state,s,decision=observe(J,bot,E,false)
    -- Use the logger's own last emission time before collecting expensive
    -- diagnostics. Several mode bids may inspect this same actor/frame.
    local lastTrace=bot.ohaEngineProbeTimes and bot.ohaEngineProbeTimes['unified-side-lane-bid']
    if J.Customize.TraceEngineDispatch and (not lastTrace or s.clock<lastTrace or s.clock-lastTrace>=0.7) then
        require(GetScriptDirectory()..'/FunLib/engine_probe').Emit(J.Customize,bot,'unified-side-lane-bid',0.7,
            M.Revision,'kind='..tostring(decision.kind),'reason='..tostring(decision.reason),
            'selectedMode='..tostring(s.mode),'action='..tostring(s.action),'lastAttack='..tostring(s.lastAttack),
            'target='..tostring(decision.target),'x='..tostring(s.origin and s.origin.x),
            'y='..tostring(s.origin and s.origin.y),'resourceRefusal='..tostring(s.resourceRefusal),
            'channel='..tostring(s.commitment and s.commitment.channel and s.commitment.channel:GetName()),
            'channelRisk='..tostring(s.harm),'channelRoute='..tostring(s.channelRoute),
            'actualAttackTarget='..Snapshot.ObservedAttack(J,E,s),
            Snapshot.ObservedBody(s),
            'submission='..tostring(s.submission and s.submission.id),
            'submittedClock='..tostring(s.submission and s.submission.luaCallClock),
            Snapshot.ObservedSubmission(J,E,s),
            Snapshot.ObservedContact(J,E,s),
            Snapshot.ObservedResource(J,E,s),
            'lane='..tostring(s.lane),'wave='..tostring(s.wave and #s.wave),
            'foreignWave='..tostring(s.foreignWave),'unknownWave='..tostring(s.unknownWave),
            'alliedWave='..tostring(s.alliedWave and #s.alliedWave),
            'foreignAllied='..tostring(s.foreignAlliedWave),'unknownAllied='..tostring(s.unknownAlliedWave),
            'queue='..tostring(s.queued),'first='..tostring(s.queuedFirst),
            'method='..tostring(s.submission and s.submission.method),
            'source='..tostring(s.submission and s.submission.source),
            'expert='..tostring(s.submission and s.submission.expert),
            'dragReceipt='..tostring(state and state.drag and state.drag.receipt.id),
            'recoverySince='..tostring(state.recoveryGoal and state.recoveryGoal.startedAt),
            'recoveryAccepted='..tostring(state.recoveryGoal and state.recoveryGoal.acceptedBy),
            'recoveryReleased='..tostring(state.recoveryReleased and state.recoveryReleased.reason),
            'recoveryReleasedAt='..tostring(state.recoveryReleased and state.recoveryReleased.clock),
            'localRecovery='..tostring(s.localRecovery),
            'localRecoveryReturn='..tostring(s.localRecoveryReturn),'returnRefusal='..tostring(s.returnRefusal),
            'returnDeadline='..tostring(state.returnLeg and state.returnLeg.deadline
                or decision.proposal and decision.proposal.returnDeadline),
            'holdVerified='..tostring(state.localHold and state.localHold.verified),
            'holdFailed='..tostring(state.localHold and state.localHold.failed),
            'localRecoverySeconds='..tostring(s.localRecoverySeconds),
            'walkRecoverySeconds='..tostring(s.walkRecoverySeconds),
            'resourceContactSince='..tostring(state.resourceLeg and state.resourceLeg.startedAt),
            'resourcePurpose='..tostring(state.resourceLeg and state.resourceLeg.purpose),
            'resourceContactUntil='..tostring(state.resourceLeg and state.resourceLeg.deadline),
            'resourceWaitSince='..tostring(state.resourceWait and state.resourceWait.startedAt),
            'resourceWaitUntil='..tostring(state.resourceWait and state.resourceWait.deadline),
            'resourceTarget='..tostring(s.resourceObservation and s.resourceObservation.target))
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
    if decision.proposal and decision.proposal.teamRune and mode==E.BOT_MODE_RUNE
        and mode==bot:GetActiveMode() then return false end
    if optional(decision) and mode==bot:GetActiveMode() then
        state.external={clock=E.DotaTime(),mode=mode}
        return false
    end
    if decision.kind=='delegate' then return false end
    return true
end

-- Both sides of Attack are Lua-owned for an installed pilot. Returning nil
-- from a C++ callback was not passthrough on this client; this function never
-- relies on that contract. The caller provides the full legacy Lua expert.
function M.CombatBid(J,bot,fallback,E)
    E=E or engine()
    local bid=M.Bid(J,bot,E.BOT_MODE_ATTACK,E)
    local state=bot.ohaUnifiedSideLane
    if bid==nil or state and combatFallback(state.decision) then return fallback() end
    return bid
end

function M.CombatThink(J,bot,fn,E)
    E=E or engine()
    if bot:GetActiveMode()~=E.BOT_MODE_ATTACK then return true end
    if not M.InScope(J,bot,E) then return fn() end
    local state,_,decision=observe(J,bot,E,true,true)
    if decision.kind=='delegate' then return fn() end
    if not combatFallback(decision) then return true end
    local prior=state.combatDispatch
    state.combatDispatch={clock=E.DotaTime()}
    local ok,value=pcall(fn)
    state.combatDispatch=prior
    if not ok then error(value,0) end
    return value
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
