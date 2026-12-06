-- Public observation -> qualified proposals. No mode bids or action APIs.
-- Tactical calculations remain shared with the rest of OHA, but no old mode
-- arbitrator, native stage lease or post-fight proposal owns this controller.
local Plan=require(GetScriptDirectory()..'/FunLib/lane_plan')
local Recovery=require(GetScriptDirectory()..'/FunLib/side_lane_recovery')
local WaveContext=require(GetScriptDirectory()..'/FunLib/side_lane_wave_context')
local Resources=require(GetScriptDirectory()..'/FunLib/side_lane_resources')
local Channel=require(GetScriptDirectory()..'/FunLib/side_lane_channel')
local TeamRune=require(GetScriptDirectory()..'/FunLib/team_rune_task')
local M={}
local function finite(v) return type(v)=='number' and v==v and math.abs(v)<math.huge end

local function visible(J,u)
    return u~=nil and u:CanBeSeen() and J.IsValid(u)
end

local function unitSummary(J,E,actor,unit)
    if unit==nil then return 'none' end
    if not visible(J,unit) then return 'unobserved' end
    local point=unit:GetLocation()
    return string.format('%s:%d:%.1f,%.1f:%.1f:%.1f',unit:GetUnitName(),unit:GetTeam(),
        point.x,point.y,unit:GetHealth(),E.GetUnitToUnitDistance(actor,unit))
end

-- Read-only trace, distinct from the plan's proposed target. Diagnostic
-- failures and hidden/stale handles must not affect the selected behavior.
function M.ObservedAttack(J,E,s)
    local ok,text=pcall(function()
        return unitSummary(J,E,s.actor,s.attackTarget)
    end)
    return ok and text or 'unknown'
end

function M.ObservedSubmission(J,E,s)
    if not s.submission then return 'callArguments=none' end
    local ok,text=pcall(function()
        local r=s.submission;local method=r.method
        local first,second=r.luaArg1,r.luaArg2
        if method:find('UseAbility',1,true) then
            local ability=first and first:GetName() or 'unknown'
            if method:find('OnEntity',1,true) then
                return 'callAbility='..ability..' callTargetNow='..unitSummary(J,E,s.actor,second)
            elseif method:find('OnLocation',1,true) then
                return string.format('callAbility=%s callPoint=%.1f,%.1f',ability,second.x,second.y)
            end
            return 'callAbility='..ability
        elseif method:find('AttackUnit',1,true) then
            return 'callTargetNow='..unitSummary(J,E,s.actor,first)
        elseif method:find('MoveToLocation',1,true) or method:find('MoveDirectly',1,true) then
            return string.format('callPoint=%.1f,%.1f',first.x,first.y)
        end
        return 'callArguments=not-summarized'
    end)
    return ok and text or 'callArguments=unknown'
end

function M.ObservedContact(J,E,s)
    local d=s.contactDecision
    if not d then return 'contactObservation=none'end
    local ok,value=pcall(function()
        local e=d.evaluated or {};local attempts={}
        for _,a in ipairs(d.attempts or {})do
            attempts[#attempts+1]=tostring(a.originDistance)..':'..tostring(a.reason)
        end
        return table.concat({'contactPurpose='..tostring(d.purpose),
            'contactTargetNow='..unitSummary(J,E,s.actor,d.target),
            'contactDistance='..tostring(e.targetDistance),'contactRemaining='..tostring(e.remaining),
            'contactSeconds='..tostring(d.requiredSeconds),'contactAttempts='..table.concat(attempts,',')},' ')
    end)
    return ok and value or 'contactObservation=unknown'
end

function M.ObservedResource(J,E,s)
    local r=s.resourceObservation
    if not r then return 'resourceObservation=none' end
    local ok,value=pcall(function()
        local point=s.resourceApproachPoint
        return table.concat({'resourceTargetNow='..unitSummary(J,E,s.actor,r.target),
            'resourceApproach='..tostring(r.approach),'resourceUrgent='..tostring(r.urgent),
            'resourceProducerPoint='..tostring(r.point~=nil),
            'resourceApproachSource='..tostring(s.resourceApproachSource),
            'resourceApproachRefusal='..tostring(s.resourceApproachRefusal),
            'resourceApproachPoint='..(point and string.format('%.1f,%.1f',point.x,point.y)or 'none')},' ')
    end)
    return ok and value or 'resourceObservation=unknown'
end

function M.ObservedBody(s)
    local ok,text=pcall(function()
        local bot=s.actor
        return table.concat({'activity='..bot:GetAnimActivity(),'cycle='..bot:GetAnimCycle(),
            'attackPoint='..bot:GetAttackPoint(),'hp='..bot:GetHealth(),'mana='..bot:GetMana(),
            'disarmed='..tostring(bot:IsDisarmed()),'rooted='..tostring(bot:IsRooted())},' ')
    end)
    return ok and text or 'bodyObservation=unknown'
end

local function laneDistance(getAmount,lane,point)
    return getAmount(lane,point).distance
end

local function resourceWave(J,E,bot,s,enemy)
    local home,foreign,unknown={},0,0
    local lanes={E.LANE_TOP,E.LANE_MID,E.LANE_BOT}
    for _,unit in ipairs(bot:GetNearbyLaneCreeps(1600,enemy))do
        if visible(J,unit) and unit:IsCreep() then
            local distances,point={},unit:GetLocation()
            for _,lane in ipairs(lanes)do
                if type(E.GetAmountAlongLane)=='function' then
                    local ok,distance=pcall(laneDistance,E.GetAmountAlongLane,lane,point)
                    if ok then distances[lane]=distance end
                end
            end
            local owner=WaveContext.Owner(distances,lanes)
            if owner==s.lane then home[#home+1]=unit
            elseif owner then foreign=foreign+1
            else unknown=unknown+1 end
        end
    end
    return home,foreign,unknown
end

function M.InScope(J,E,bot)
    if type(J.Customize)~='table' or J.Customize.UnifiedSideLaneController~=true then return false end
    local now=E.DotaTime()
    if now<0 or now>=900 or not bot:IsHero() or bot:IsIllusion() or bot.ohaUnifiedLaneEligible==false
        or bot.ohaEngineMid==true or Recovery.HasTemporaryBody(bot) then return false end
    local lane=bot:GetAssignedLane()
    return (lane==E.LANE_TOP or lane==E.LANE_BOT) and J.IsInLaningPhase(bot)
        and E.GetGameMode()~=E.GAMEMODE_MO and E.GetGameMode()~=E.GAMEMODE_1V1MID
end

local function proposal(s,kind,action,extra)
    local p={actor=s.actor,lane=s.lane,clock=s.clock,eligible=true,kind=kind,action=action,
        priority=Plan.Priority[kind],workKey='lane:'..s.lane,mode=s.scriptMode,bid=0.84}
    for k,v in pairs(extra or {}) do p[k]=v end
    if action=='move' and p.point then
        local gap=s.distance(s.origin,p.point)
        if not finite(gap) or gap<=Plan.MoveArrivalDistance then
            -- Arrival is completion, not a new qualified job. In particular a
            -- 1100.4-range XP point can be only centimetres from this actor;
            -- keeping its Roam bid would evict native Lane forever at rest.
            p.eligible=false
            p.arrived=finite(gap)
            s.resourceRefusal=p.arrived and 'move-already-arrived' or 'move-geometry-unknown'
        end
    end
    if action=='move' and s.blocked and s.blocked.point and p.point
        and s.distance(p.point,s.blocked.point)<=30 and s.distance(s.origin,s.blocked.origin)<=40 then
        p.eligible=false
        s.resourceRefusal='observed-movement-blocked'
    end
    if action=='attack' and s.blocked and p.target==s.blocked.target
        and s.distance(s.origin,s.blocked.origin)<=40 then
        p.eligible=false
        s.resourceRefusal='observed-attack-without-release'
    end
    s.proposals[#s.proposals+1]=p
    return p
end

local function nativeLane(s,reason,optional,priority)
    return proposal(s,'nativeLane','nativeLane',{mode=s.laneMode,bid=.74,
        priority=priority or Plan.Priority.nativeLane,optional=optional,reason=reason})
end

local function retreatIfUnavailable(s,p,E)
    if p.eligible~=true then
        proposal(s,p.kind,'native',{mode=E.BOT_MODE_RETREAT,bid=1.0,
            priority=p.priority,recoveryHome=p.recoveryHome,recoveryKey=p.recoveryKey,reason='unavailable-'..p.reason})
    end
end

-- Trading spends time only after the existing shared resource budget permits
-- it. This expert never selects a creep attack for a native resource owner.
local function pressure(s,J,bot,target,kind)
    if not J.CanSpendLaneTradeTime(bot,s.enemyTower,s.enemies,bot:GetSecondsPerAttack()) then return end
    local trade=target
    if kind~='focus' and kind~='kite' then
        trade=J.GetSideLanePressureTarget(bot,s.enemies,s.enemyTower,bot:GetAttackRange())
            or J.GetLaningHarassTarget(bot,s.enemies,s.enemyTower,#s.wave)
    end
    if visible(J,trade) and J.IsInRange(bot,trade,J.GetAttackRangeToTarget(bot,trade)) then
        local impact,cast,wait=J.GetAttackProDelayTime(bot,trade)
        if finite(cast) and finite(wait) and cast<=.45 and wait<=.10 then
            proposal(s,'pressure','attack',{target=trade,targetVisible=true,reason='bounded-in-range-trade'})
        end
    else
        local point=J.GetSideLanePressureStep(bot,s.enemies,s.enemyTower)
        if point then proposal(s,'pressure','move',{point=point,routeKnown=true,reason='qualified-pressure-angle'}) end
    end
    local enemy,point=J.GetSideLaneCreepDrag(bot,s.enemies,s.enemyTower)
    if visible(J,enemy) and point then
        proposal(s,'drag','drag',{target=enemy,targetVisible=true,point=point,reason='qualified-creep-aggro'})
    end
end

local function returnToLane(s,J,E,bot,state,localRecovery)
    local held=state and state.returnLeg
    if held and (held.receipt~=s.submission or s.mode~=s.scriptMode
        or s.clock>=held.deadline or E.GetUnitToLocationDistance(bot,held.point)<=Plan.MoveArrivalDistance) then held=nil end
    -- Consume the existing return planner's continuation contract, including
    -- its original goal and deadline. Acquire on every frame would slide a
    -- short transit endpoint forward and replace the real move repeatedly.
    s.localRecoveryReturn=localRecovery==true
    local point,_,_,_,why,seconds,goal=J.GetSideLaneReturnPoint(bot,s.lane,
        held and held.point,s.clock<40,held and held.goal,held and held.deadline,s)
    if localRecovery and point and not Recovery.LocalReturn(J,E,bot,s,point) then
        point=nil;why='local-return-exposure-or-unknown'
    end
    s.returnRefusal=why
    if point and finite(seconds) and seconds>0 then
        local deadline=held and held.deadline or s.clock+seconds
        if localRecovery and held and not held.recoveryLocal then deadline=math.min(deadline,s.clock+seconds) end
        proposal(s,'returnLane','move',{point=point,routeKnown=true,
            priority=localRecovery and Plan.Priority.receive or Plan.Priority.returnLane,
            reason=localRecovery and 'qualified-local-recovery-return' or 'qualified-return-to-wave',
            recoveryLocal=localRecovery==true,returnGoal=goal,returnDeadline=deadline})
    end
end

local function commitment(s,J,E,bot)
    s.queued=bot:NumQueuedActions()
    if s.queued>0 and type(bot.GetQueuedActionType)=='function' then
        local ok,kind=pcall(bot.GetQueuedActionType,bot,0)
        if ok then s.queuedFirst=kind end
    end
    local ownFake=s.dragCurrent and s.submission and s.submission.method=='Action_AttackUnit'
        and s.queued==1 and s.queuedFirst==E.BOT_ACTION_TYPE_ATTACK
    local hard=bot:IsUsingAbility() or bot:IsCastingAbility() or bot:IsChanneling()
        or bot:HasModifier('modifier_teleporting') or s.queued>0 and not ownFake
        or J.CanNotUseAction(bot,false,true)
    local target=s.attackTarget
    local finishing=not hard and visible(J,target) and target:IsCreep() and J.IsFinishingLaningAttack(bot,target)
    local pending=not hard and J.HasPendingLaningLastHit(bot)
    local pendingUntil=pending and bot.ohaLaningAttackOrderedAt
        and s.clock+math.max(0,math.min(.12,bot.ohaLaningAttackOrderedAt+.12-E.GameTime()))
    local shot=finishing or pendingUntil and pendingUntil>s.clock
    -- Native engine work has no Lua submission. Actual observed windup and
    -- the target/last-release identity establish it, never a fabricated order.
    local attack=not hard and not shot and not s.dragCurrent and visible(J,target) and J.IsAttacking(bot)
        and s.lastAttack==s.previousRelease and s.previousTarget==target
        and s.clock<(s.previousAttackUntil or -math.huge)
    local nativeTrade=false
    if not hard and s.mode==E.BOT_MODE_ATTACK and visible(J,target) and J.IsValidHero(target) and J.IsAttacking(bot) then
        local _,release=J.GetAttackProDelayTime(bot,target,true)
        nativeTrade=finite(release) and release>0
    end
    if hard or shot or attack or nativeTrade then
        local channel=hard and Channel.Observe(bot,s.queued)
        s.commitment={actor=bot,lane=s.lane,clock=s.clock,current=true,actual=hard or finishing or attack or nativeTrade,
            pending=pending==true,pendingUntil=pendingUntil,
            receipt=s.submission or target or s.action,mode=s.mode,bid=0.90,
            hard=hard,channel=channel,reason=channel and 'observed-stationary-channel' or hard and 'cast-queue-or-disabled' or finishing and 'unreleased-resource'
                or shot and 'resource-submission-grace' or nativeTrade and 'unreleased-native-trade' or 'unreleased-trade'}
    end
end

local function ordinaryDefense(J,E,bot,lane,duty)
    -- Only a genuinely acquired cross-lane/base duty can take the whole lane.
    -- A GetPostFightDuty proposal or an expired formation marker cannot.
    if duty then return true,'accepted-defense-teleport' end
    if J.GetEnemiesAroundAncient(bot,3200)>0 then return true,'base-defense' end
    if J.Utils.IsTeamPushingSecondTierOrHighGround(bot) then return true,'team-macro' end
    local high=bot.ohaHighGroundResponse
    if high and finite(high.expires) and high.expires>E.DotaTime() then return true,'high-ground-response' end
    local mode=bot:GetActiveMode()
    local selected=mode==E.BOT_MODE_DEFEND_TOWER_TOP and E.LANE_TOP
        or mode==E.BOT_MODE_DEFEND_TOWER_MID and E.LANE_MID
        or mode==E.BOT_MODE_DEFEND_TOWER_BOT and E.LANE_BOT
    if selected and selected~=lane then return true,'selected-cross-lane-defense' end
    local human,ping=J.GetHumanPing()
    if human and ping and ping.normal_ping and finite(ping.time)
        and ping.time~=0 and E.GameTime()>=ping.time and E.GameTime()-ping.time<8 and ping.location then
        local gap=E.GetUnitToLocationDistance(bot,ping.location)
        if gap>500 and gap<3200 then return true,'accepted-human-assembly' end
    end
    return false
end

function M.Capture(J,E,bot,state,selected)
    local now=E.DotaTime()
    local s={actor=bot,lane=bot:GetAssignedLane(),clock=now,observedAt=now,
        active=M.InScope(J,E,bot),alive=bot:IsAlive(),ownershipKnown=true,proposals={},
        laneMode=E.BOT_MODE_LANING,scriptMode=E.BOT_MODE_ROAM}
    if not s.active or not s.alive then return s end
    s.mode,s.action,s.submission=bot:GetActiveMode(),bot:GetCurrentActionType(),J.CurrentActionSubmission(bot)
    s.origin,s.lastAttack,s.attackTarget=bot:GetLocation(),bot:GetLastAttackTime(),bot:GetAttackTarget()
    if state and state.blocked then
        local blocked=state.blocked
        if blocked.target and s.lastAttack~=blocked.release
            or blocked.point and J.GetLocationToLocationDistance(s.origin,blocked.origin)>8 then
            state.blocked=nil
        end
    end
    s.blocked=state and state.blocked
    s.distance=J.GetLocationToLocationDistance
    s.dragCurrent=state and state.drag and state.drag.receipt==s.submission
    if state and state.execution then
        s.previousRelease=state.execution.previousRelease
        s.previousTarget=state.execution.target
        s.previousAttackUntil=state.execution.attackUntil
    end
    commitment(s,J,E,bot)
    local acquired,reason=ordinaryDefense(J,E,bot,s.lane,J.GetDefenseTeleportDuty(bot))
    if acquired then
        s.macro={actor=bot,lane=s.lane,clock=now,accepted=true,reason=reason}
    end
    if s.commitment and s.commitment.hard and not s.commitment.channel then return s end

    s.enemies={}
    for _,u in ipairs(J.GetNearbyHeroes(bot,1600,true,E.BOT_MODE_NONE)) do
        -- No private getters before visibility, including position and mana.
        if visible(J,u) and J.IsValidHero(u) and not J.IsSuspiciousIllusion(u) then
            s.enemies[#s.enemies+1]=u
        end
    end
    s.enemyTowers={}
    for _,tower in ipairs(bot:GetNearbyTowers(1600,true))do
        if tower:CanBeSeen() and J.IsValidBuilding(tower) then s.enemyTowers[#s.enemyTowers+1]=tower end
    end
    s.enemyTower=s.enemyTowers[1]
    -- A completed cross-lane trip does not change the assigned resource job.
    -- Nearby foreign creeps must not suppress a qualified return or become a
    -- new ordinary farm target. Danger below still observes all local units.
    s.wave,s.foreignWave,s.unknownWave=resourceWave(J,E,bot,s,true)
    s.alliedWave,s.foreignAlliedWave,s.unknownAlliedWave=resourceWave(J,E,bot,s,false)
    s.health,s.maxHealth=bot:GetHealth(),bot:GetMaxHealth()
    s.underPressure=J.IsLaningUnderPressure(bot,s.enemies,s.enemyTower)
    local harm,control=J.GetVisibleThreatAt(bot,s.enemies,s.origin,1.6,true)
    local nonhero=J.GetSideSupportNonHeroDamage(bot,s.origin,1.6)
    local projectile=J.GetCreepAttackProjectileWillRealDamage(bot,1.6,true)
    if not finite(harm) or not finite(nonhero) or not finite(projectile) or not finite(s.health) or s.health<=0 then
        s.observationFailure='body-or-risk-unknown'
        s.mustEscape=true
        proposal(s,'survival','native',{mode=E.BOT_MODE_RETREAT,bid=1.0,reason='current-risk-unavailable'})
        return s
    end
    s.harm,s.control=harm+nonhero+projectile,control
    local towerFocus=s.enemyTower and s.enemyTower:GetAttackTarget()==bot
    s.mustEscape=towerFocus==true or s.harm>=s.health*0.80
    local hazard=J.GetChronosphereAvoidanceLocation(bot) or J.GetShrapnelEscapeLocation(bot)
    if s.commitment and s.commitment.channel then
        -- Only survival can interrupt a channel. Resources, ordinary pressure,
        -- recovery, macro changes and an expert's preparation cannot acquire it.
        s.mustEscape=s.mustEscape or hazard~=nil
        local point=Channel.Exit(J,E,bot,s)
        if point then
            proposal(s,'survival','move',{point=point,routeKnown=true,bid=1.0,
                interruptChannel=s.commitment.channel,reason='qualified-channel-survival-exit'})
        end
        return s
    end
    if hazard then
        s.mustEscape=true
        retreatIfUnavailable(s,proposal(s,'survival','move',{point=hazard,routeKnown=true,bid=1.0,reason='existing-area-hazard-exit'}),E)
        return s
    end
    if J.ShouldRetreatFromEnemyReinforcements(bot)
        or visible(J,s.attackTarget) and J.IsValidHero(s.attackTarget) and J.IsLethalChaseStep(bot,s.attackTarget) then
        s.mustEscape=true
        proposal(s,'survival','native',{mode=E.BOT_MODE_RETREAT,bid=1.15,reason='existing-lethal-commitment-exit'})
        return s
    end
    if acquired and not s.mustEscape then return s end
    local runeExit=not s.commitment and TeamRune.EscapeReason and TeamRune.EscapeReason(J,bot,E)
    if runeExit then
        proposal(s,'survival','native',{mode=E.BOT_MODE_RETREAT,bid=1.0,reason=runeExit})
        return s
    end
    s.core=J.IsCore(bot)
    local resource=Resources.Observe(J,bot,s,selected)
    s.resourceObservation=resource
    local kind,point,target,release,avoid,ability=J.GetSideLaneContactResponse(bot,s.enemies,s.enemyTower,
        s.underPressure,nil,s.resourceObservation)
    if kind=='yield' or s.mustEscape then
        point=point or J.GetSideLaneYieldPoint(bot,s.enemies,s.enemyTower,true)
        if point then
            retreatIfUnavailable(s,proposal(s,'survival','move',{point=point,routeKnown=true,bid=0.98,reason='qualified-short-exit'}),E)
        else
            proposal(s,'survival','native',{mode=E.BOT_MODE_RETREAT,bid=1.0,reason='native-survival-takeover'})
        end
        return s
    end
    if kind=='support-handoff' then
        proposal(s,'survival','native',{mode=E.BOT_MODE_RETREAT,bid=1.0,reason='no-qualified-support-exit'})
        return s
    end
    if kind=='peel-cast' or kind=='peel-shot' then
        proposal(s,'rescue',ability and 'cast' or 'attack',{target=target,targetVisible=visible(J,target),
            ability=ability,reason=kind})
    end

    -- A freshly safe rune may briefly interrupt generic body recovery. The
    -- accepted recovery goal is retained and resumes after collection; actual
    -- fountain regeneration, casts, shots and current survival stay protected.
    local rune=not s.commitment and TeamRune.Resolve and TeamRune.Resolve(J,bot,E,true)
    -- Recovery is judged from the body, never from a lingering Retreat mode.
    local fountain=bot:DistanceFromFountain()<1000
    if not rune and fountain and (J.GetHP(bot)<0.90 or J.GetMP(bot)<0.80) then
        if bot:HasModifier('modifier_fountain_aura_buff') then
            proposal(s,'recovery','wait',{reason='fountain-regeneration'})
        else
            -- Near the engine's fountain distance boundary is not actual
            -- regeneration. Walk a freshly checked leg into the real aura;
            -- stopping here can leave a hero waiting on natural mana regen.
            local point=Recovery.Route(J,E,bot,s,J.GetTeamFountain(),state,'fountain')
            if point then
                retreatIfUnavailable(s,proposal(s,'recovery','move',{point=point,routeKnown=true,
                    recoveryKey='fountain',recoveryHome=true,reason='qualified-fountain-contact'}),E)
            else
                proposal(s,'recovery','native',{mode=E.BOT_MODE_RETREAT,bid=1.0,
                    recoveryHome=true,recoveryKey='fountain',reason='fountain-contact-unavailable'})
            end
        end
        return s
    end
    if s.commitment then return s end
    local recovery=not rune and Recovery.Plan(J,E,bot,s,state)
    if recovery then
        recovery.priority=recovery.recoveryHome and Plan.Priority.recovery
            or recovery.action=='native' and Plan.Priority.recovery or Plan.Priority.receive
        local offered=proposal(s,'recovery',recovery.action,recovery)
        if recovery.recoveryHome then retreatIfUnavailable(s,offered,E) end
        if recovery.recoveryHome or recovery.action=='native' then return s end
    end

    -- The fake hero order is only an aggro trigger. Its return is mandatory
    -- even if the next resource picture changes, and must never become a chase.
    local drag=state and state.drag
    if drag and (drag.receipt~=s.submission or now>drag.deadline) then
        -- Expiry ends this local task. It is not a fresh tactical reason to
        -- retreat to fountain while a native action retains the Lua receipt.
        state.drag=nil
        drag=nil
    end
    if drag and drag.receipt==s.submission then
        local arrived=drag.returning and E.GetUnitToLocationDistance(bot,drag.point)<=30
        local retreat=not arrived and now<=drag.deadline and Recovery.Route(J,E,bot,s,drag.point)
        if retreat then
            proposal(s,'survival','drag',{target=drag.target,targetVisible=visible(J,drag.target),
                point=retreat,routeKnown=true,returning=true,bid=0.90,reason='finish-creep-aggro-return'})
            return s
        elseif not arrived then
            proposal(s,'survival','native',{mode=E.BOT_MODE_RETREAT,bid=1.0,reason='aggro-return-route-unavailable'})
            return s
        else
            state.drag=nil
        end
    end

    local offer=function(kind,action,extra)return proposal(s,kind,action,extra)end
    -- This is a qualified proposal, not a private mode reservation. Survival,
    -- accepted reset, rescue and actual creep shots still precede it. The same
    -- resolver is consumed by the selected Rune callback, not optional work
    -- that the Lane fallback can suppress indefinitely.
    if rune then
        proposal(s,'rune','native',{priority=65,mode=E.BOT_MODE_RUNE,bid=TeamRune.Bid(rune),
            workKey='team-rune:'..rune.task.key,teamRune=true,reason='qualified-team-rune-task'})
    end
    if Resources.Offer(J,bot,s,resource,offer,state) then return s end
    if Resources.Reserve(J,bot,s,state,offer) then return s end
    local localRecovery=Recovery.Local(J,E,bot,s,state)
    if localRecovery then
        -- Staying safe must not mean waiting beside a recoverable wave. A
        -- strictly zero-exposure resource transit is the sole moving successor;
        -- it cannot borrow the XP-only or generic native-navigation fallback.
        Resources.Receive(J,E,bot,s,offer,state,true)
        if localRecovery.localPositionQualified then returnToLane(s,J,E,bot,state,true) end
        -- The native reservation/default would let C++ walk back into the
        -- wave, and the complete Attack expert could do the same in Lua.
        -- Only a real qualified resource above may precede this successor.
        localRecovery.priority=Plan.Priority.receive-1
        local p=proposal(s,'recovery',localRecovery.action,localRecovery)
        if p.action=='move' then retreatIfUnavailable(s,p,E) end
        return s
    end
    if s.resourceReserved then
        nativeLane(s,'resource-timing-reservation',false,Plan.Priority.lastHit)
        return s
    end
    Resources.Receive(J,E,bot,s,offer,state)
    if #s.wave==0 and (not s.core or #s.alliedWave==0) then returnToLane(s,J,E,bot,state) end
    pressure(s,J,bot,target,kind)
    if not J.IsCore(bot) and not s.resourceReserved and E.Camp then
        local camp=E.Camp.Plan(bot,s.lane)
        if camp then proposal(s,'pull','camp',{camp=camp,workKey='camp:'..tostring(camp),reason='qualified-camp-work'}) end
    end
    -- The engine remains the fallback when no qualified intention wins:
    -- off-lane openings and a visible-but-distant wave must not become an
    -- indefinite Lua wait merely because a bounded micro provider has no point.
    nativeLane(s,s.resourceRefusal or 'native-lane-continuation',not s.core or #s.wave==0 and #s.alliedWave==0)
    return s
end

return M
