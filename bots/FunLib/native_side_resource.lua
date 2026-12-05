-- Resource position planning for the existing selected native-lane executor.
-- This module never dispatches, clears or renews an order.
local M = {StageArrival=25}

local function live(J, target)
    return J.IsValid(target) and target:IsCreep() and target:CanBeSeen()
end

local function offer(point, target, purpose, tower)
    return {kind='stage', point=point, target=target, purpose=purpose, resourceTower=tower,
        resourceWork=purpose~='pressure-rear'}
end

local function contact(J,bot,target)
    return J.IsInRange(bot,target,J.GetAttackRangeToTarget(bot,target))
end

local function ordinarySetupEnabled(J,bot,lane)
    return bot.ohaNativeSideLaneHandoff==true and J.UsesSideLaneCreepApproach
        and J.UsesSideLaneCreepApproach(bot,lane,'lane-setup')==true
end

local function qualifiedSetup(J,point,target,decision)
    return point and type(decision)=='table' and decision.allow==true
        and decision.point==point and decision.target==target and live(J,target)
end

local function pressureRear(decision)
    return decision and decision.evaluated and decision.evaluated.pressureRear==true
end

-- Existing evaluated values only. The last candidate's refusal is not the
-- reason every earlier candidate failed. Never rerun a query or inspect units
-- to explain this already-completed setup decision.
local function describeSetup(decision)
    local function number(v)
        return type(v)=='number' and v==v and math.abs(v)<math.huge and string.format('%.3f',v) or '?'
    end
    local function xy(p) return p and number(p.x)..','..number(p.y) or '-' end
    local out={}
    for _,a in ipairs(decision and decision.attempts or {}) do
        local e=a.evaluated or {};local path={}
        for _,p in ipairs(e.path or {}) do
            path[#path+1]=table.concat({xy(p.point),number(p.seconds),number(p.heroDamage),number(p.nonheroDamage),
                number(p.projectileDamage),number(p.contacts),tostring(p.control),tostring(p.visible),
                tostring(p.passable),tostring(p.towerClear),#(p.unmatchedIDs or {})},'/')
        end
        out[#out+1]=table.concat({tostring(a.source),tostring(a.kind),tostring(a.reason),
            'point:'..xy(a.point),'goal:'..xy(a.intentGoal),'arrival:'..number(e.arrivalSeconds),
            'effects:'..tostring(e.effectsCoverage and e.effectsCoverage.kind),
            'path:'..table.concat(path,';')},'|')
    end
    return 'count:'..#out..';hp:'..number(decision and decision.actorHealth)
        ..';seconds:'..number(decision and decision.requiredSeconds)..';'..table.concat(out,'~')
end

-- Shared, read-only native work observation. Seeing a wave is not a shot.
function M.NativeWork(J,bot,wave,enemies,tower,traceActivePicker)
    local target,approach,holds,urgent,point=J.GetLaningLastHitTarget(bot,wave,tower,
        J.GetLaningAttackDamage(bot),enemies,nil,nil,traceActivePicker)
    local observation={target=target,approach=approach,holds=holds,urgent=urgent,point=point}
    if holds or target and not approach then
        return true,'last-hit-window',target,approach,point,urgent==true,observation
    end
    observation.deny,observation.reserve,observation.denyUrgent=J.GetLaningDenyTarget(bot,
        bot:GetNearbyLaneCreeps(1200,false),tower,enemies)
    local reason=(observation.deny or observation.reserve) and 'deny-window' or 'no-native-window'
    return observation.deny and true or observation.reserve==true,reason,target,approach,point,urgent==true,observation
end

local function finite(value)
    return type(value)=='number' and value==value and value>=0 and value<math.huge
end

-- Native Lane movement is useful only while it preserves the resource window.
-- This admits a proposal, never an order or a safety certificate. The original
-- picker and full step/shot qualifier still decide whether work can replace it.
local function rejectNativeMove(audit,reason)
    if audit then audit.nativeMove=reason end
    return false
end
function M.CanOfferNativeMoveSuccessor(J,E,bot,observation,audit,readyShot)
    local now=E.DotaTime and E.DotaTime()
    if not J.Customize or J.Customize.NativeSideLaneTaskHandoff~=true
        or bot.ohaNativeSideLaneHandoff~=true or bot.ohaNativeSideLaneTask
        or not finite(now) or now>=600 or not observation
        or E.BOT_MODE_LANING==nil or not J.CurrentActionSubmission then return rejectNativeMove(audit,'outside-scope') end
    local mode,proof=bot:GetActiveMode(),E.nativeMoveEvidence
    local entering=E.BOT_MODE_ROAM~=nil and mode==E.BOT_MODE_ROAM
    if mode~=E.BOT_MODE_LANING and not entering then return rejectNativeMove(audit,'other-mode') end
    local action=bot:GetCurrentActionType()
    local moving=E.BOT_ACTION_TYPE_MOVE_TO~=nil and action==E.BOT_ACTION_TYPE_MOVE_TO
        or E.BOT_ACTION_TYPE_MOVE_TO_DIRECTLY~=nil and action==E.BOT_ACTION_TYPE_MOVE_TO_DIRECTLY
    if entering then
        if not proof then return rejectNativeMove(audit,'missing-selected-evidence') end
        if proof.actor~=bot then return rejectNativeMove(audit,'different-selected-actor') end
        if proof.mode~=E.BOT_MODE_LANING then return rejectNativeMove(audit,'non-native-selected-mode') end
        if proof.lane~=bot:GetAssignedLane() then return rejectNativeMove(audit,'changed-selected-lane') end
        if not finite(proof.observedAt) or now<proof.observedAt then return rejectNativeMove(audit,'invalid-selected-clock') end
        if proof.order~=J.CurrentActionSubmission(bot) then return rejectNativeMove(audit,'changed-selected-order') end
        if action~=proof.action and action~=E.BOT_ACTION_TYPE_IDLE then return rejectNativeMove(audit,'changed-selected-action') end
    elseif not moving then return rejectNativeMove(audit,'not-moving-action') end
    if not bot.GetExtrapolatedLocation then return rejectNativeMove(audit,'missing-motion-interface') end
    if J.CanNotUseAction(bot,false,true) then return rejectNativeMove(audit,'action-unavailable') end
    if J.IsDisabled(bot) then return rejectNativeMove(audit,'disabled') end
    if bot:IsDisarmed() then return rejectNativeMove(audit,'disarmed') end
    if bot:IsRooted() then return rejectNativeMove(audit,'rooted') end
    if bot:NumQueuedActions()>0 then return rejectNativeMove(audit,'queued-action') end
    if bot:HasModifier('modifier_teleporting') then return rejectNativeMove(audit,'teleporting') end
    if J.IsAttacking and J.IsAttacking(bot) then return rejectNativeMove(audit,'attack-windup') end
    if J.HasPendingLaningLastHit and J.HasPendingLaningLastHit(bot) then return rejectNativeMove(audit,'pending-last-hit') end
    local target=observation.target and (not observation.approach or observation.urgent==true) and observation.target
        or not observation.holds and observation.denyUrgent and observation.deny
    -- The deny picker returns false urgency when allied creeps are healthy;
    -- the and/or expression can therefore be false rather than a unit/nil.
    if not target or not live(J,target) then return rejectNativeMove(audit,'no-live-urgent-target') end
    if entering and proof.target~=target then return rejectNativeMove(audit,'changed-target') end
    local attacked=bot:GetAttackTarget()
    if attacked~=nil and attacked~=target then return rejectNativeMove(audit,'different-attack-target') end
    local origin,point=bot:GetLocation(),bot:GetExtrapolatedLocation(0.6)
    local away=entering and proof.away==true or false
    if moving then
        if not point then return rejectNativeMove(audit,'missing-motion-point') end
        -- Approaches need outward motion, not the general IsMoving helper's
        -- >75% nominal speed. In-place shots use the full resource qualifier.
        local projectedDistance=J.GetLocationToLocationDistance(point,target:GetLocation())
        local currentDistance=J.GetLocationToLocationDistance(origin,target:GetLocation())
        if audit then
            audit.nativeMoveDistance=string.format('%.1f->%.1f',currentDistance,projectedDistance)
        end
        away=projectedDistance>currentDistance
        -- A fully qualified in-place last hit does not need outward motion.
        -- Any plain native move may hand that ready resource to
        -- the same selected executor. Approaches still require outward motion.
        if not readyShot and not away then return rejectNativeMove(audit,'not-moving-away') end
    end
    if not entering then
        proof={actor=bot,mode=mode,action=action,order=J.CurrentActionSubmission(bot),
            target=target,lane=bot:GetAssignedLane(),observedAt=now,away=away}
    end
    if audit then audit.nativeMove='candidate' end
    return true,proof,away
end

local function ownsResourceMove(J,E,bot,lane,current,now)
    if not current or current~=bot.ohaNativeSideLaneTask
        or (current.kind~='stage' and current.kind~='rejoin') or current.lane~=lane
        or not finite(current.expires) or now>=current.expires then return false end
    local order=current.order
    local owns=J.CurrentActionSubmission(bot)==order
    if not owns and J.GetRecoveryReturnWalk then
        local task,phase=J.GetRecoveryReturnWalk(bot)
        owns=task==current and (phase=='walking' or phase=='arrived')
    end
    if type(order)~='table' or order.actor~=bot or not owns
        or E.BOT_MODE_ROAM==nil or order.mode~=E.BOT_MODE_ROAM
        or bot:GetActiveMode()~=E.BOT_MODE_ROAM then return false end
    local action=bot:GetCurrentActionType()
    local method=order.method
    if method~='Action_MoveToLocation' and method~='Action_MoveDirectly' then return false end
    return action==E.BOT_ACTION_TYPE_IDLE
        or method=='Action_MoveToLocation' and E.BOT_ACTION_TYPE_MOVE_TO~=nil and action==E.BOT_ACTION_TYPE_MOVE_TO
        or method=='Action_MoveDirectly' and E.BOT_ACTION_TYPE_MOVE_TO_DIRECTLY~=nil and action==E.BOT_ACTION_TYPE_MOVE_TO_DIRECTLY
end

-- Critical shots share the same observation as native work. A bid is still
-- read-only: only the selected handoff executor can submit the actual shot.
function M.ShotCandidate(J,E,bot,lane,enemies,tower,observation,audit,current)
    local cfg=J.Customize
    local now=E.DotaTime and E.DotaTime()
    if not cfg or cfg.NativeSideLaneTaskHandoff~=true or bot.ohaNativeSideLaneHandoff~=true
        or not finite(now) or now>=600 or not J.IsCore or not J.IsCore(bot)
        or not J.UsesSideLaneCreepApproach or not J.UsesSideLaneCreepApproach(bot,lane,'lane-last-hit')
        or not observation then return end
    local nativeMove,moveEvidence,nativeAway
    if not current then nativeMove,moveEvidence,nativeAway=M.CanOfferNativeMoveSuccessor(J,E,bot,observation,audit,true) end
    if current then
        if not ownsResourceMove(J,E,bot,lane,current,now) then return end
    elseif bot:GetCurrentActionType()~=E.BOT_ACTION_TYPE_IDLE
        and not nativeMove then return end
    if J.CanNotUseAction(bot,false,true) or J.IsDisabled(bot) or bot:IsDisarmed() or bot:IsRooted()
        or bot:NumQueuedActions()>0 or bot:HasModifier('modifier_teleporting') then return end
    local target=observation.target and not observation.approach and observation.target
        or not observation.holds and observation.denyUrgent and observation.deny
    if not target or not live(J,target) or not J.CanBeAttacked(target) or not contact(J,bot,target) then return end
    nativeAway=nativeMove and nativeAway==true
        or current and current.purpose=='native-away-last-hit' and current.target==target
    if J.HasPendingLaningLastHit and J.HasPendingLaningLastHit(bot) then return end
    local impact=J.GetAttackProDelayTime(bot,target)
    local cycle=bot:GetSecondsPerAttack()
    if not finite(impact) or not finite(cycle) or cycle<=0 then return end
    local contested=false
    for _,enemy in ipairs(enemies or {}) do
        -- No geometry, mana or cooldown reads on hidden or unusable opponents.
        if J.IsValidHero(enemy) and enemy:CanBeSeen() and not enemy:IsIllusion()
            and not J.IsDisabled(enemy) and not enemy:IsDisarmed() then
            local eta=J.GetAttackProDelayTime(enemy,target)
            if finite(eta) and eta<=impact+cycle
                and (not enemy:IsRooted() or contact(J,enemy,target)) then contested=true;break end
        end
    end
    -- The resource window, not idle/motion/contest, owns this transition.
    -- A current owned approach and a plain native move already at contact use
    -- the same original picker and complete shot qualification as idle Lane.
    -- Ordinary/nonurgent denies retain their native continuation.
    local ordinary=target~=observation.deny
    if not contested and not nativeAway and not ordinary then
        if audit then audit.shot='no-visible-contest' end
        return
    end
    local at=bot:GetLocation()
    local decision=J.QualifyLaneCreepApproach(bot,lane,target,at,tower,enemies,'lane-last-hit')
    local qualified=decision and decision.allow==true and decision.kind=='in-range'
        and decision.target==target and decision.point==at and decision.clock==now
    if audit then audit.shot=qualified and (decision.evaluated and decision.evaluated.stationaryShotWithoutScreen
        and 'candidate-no-screen' or 'candidate') or decision and decision.reason or 'missing-qualification' end
    if qualified then return {kind='shot',target=target,
        purpose=(nativeAway and 'native-away-' or contested and 'contested-'
            or current and 'resource-contact-' or nativeMove and 'native-move-' or 'native-idle-')
            ..(target==observation.deny and 'deny' or 'last-hit'),
        resourceWork=true,urgentResource=contested or nativeAway==true,nativeMoveEvidence=moveEvidence} end
end

-- Contact is not a completed last hit. Keep only this already-owned ordinary
-- stage, at its literal submitted point and within its original deadline.
-- No new route, wait lease or early attack is created by this handoff.
local function contactContinuation(J,E,bot,lane,enemies,tower,current,audit)
    if current.kind~='stage' or not current.point then return end
    if current.purpose~='ordinary-setup' and current.purpose~='last-hit'
        and current.purpose~='native-away-last-hit' and current.purpose~='native-reentry' then return end
    local now=E.DotaTime and E.DotaTime()
    if not J.Customize or J.Customize.NativeSideLaneTaskHandoff~=true
        or not J.IsCore or not J.IsCore(bot) or not ordinarySetupEnabled(J,bot,lane)
        or not finite(now) or now>=600 or not ownsResourceMove(J,E,bot,lane,current,now)
        or J.CanNotUseAction(bot,false,true) or J.IsDisabled(bot) or bot:IsDisarmed() or bot:IsRooted()
        or bot:NumQueuedActions()>0 or bot:HasModifier('modifier_teleporting')
        or (J.IsAttacking and J.IsAttacking(bot)) then return end
    local nativeWork,_,_,_,_,_,observation=M.NativeWork(J,bot,
        bot:GetNearbyLaneCreeps(1200,true),enemies,tower,E.traceActivePicker)
    local shot=M.ShotCandidate(J,E,bot,lane,enemies,tower,observation,audit,current)
    if shot then return shot end
    -- Reservations and other ready native resources retain their old owner;
    -- contact is permission to use otherwise empty time, not to steal a shot.
    if nativeWork then return end
    local decision=J.QualifyLaneCreepApproach(bot,lane,current.target,current.point,
        tower,enemies,current.purpose=='native-reentry' and 'lane-native-reentry' or 'lane-setup')
    local qualified=qualifiedSetup(J,current.point,current.target,decision)
        and decision.clock==now and not pressureRear(decision)
    if audit then audit.contact=qualified and 'finite-original-stage'
        or decision and decision.reason or 'qualification-missing' end
    if not qualified then return end
    local candidate=offer(current.point,current.target,current.purpose)
    candidate.contact=true
    return candidate
end

-- Acquisition and continuation of ordinary last-hit moves share the model
-- already used by native setup and shots. Legacy tower/screen work retains
-- its own existing contract. A rejected model never falls through to the
-- older recent-damage/enemy-distance heuristic for this same responsibility.
local function lastHitStep(J,E,bot,lane,target,point,tower,enemies)
    if not J.Customize or J.Customize.NativeSideLaneTaskHandoff~=true
        or bot.ohaNativeSideLaneHandoff~=true or not J.UsesSideLaneCreepApproach
        or not J.UsesSideLaneCreepApproach(bot,lane,'lane-last-hit') then
        local legacyPoint,reason=J.GetLaningResourceStep(bot,target,tower,enemies,point)
        return legacyPoint,reason,'legacy'
    end
    if not J.QualifyLaneCreepApproach or not point and not J.GetLaneCreepApproach then
        return nil,'missing-resource-model','complete'
    end
    local decision
    if point then
        -- Recheck the submitted point, never choose a new continuation goal.
        decision=J.QualifyLaneCreepApproach(bot,lane,target,point,tower,enemies,'lane-last-hit')
    else
        point,decision=J.GetLaneCreepApproach(bot,lane,{target},tower,enemies,true,'lane-last-hit')
    end
    local now=E.DotaTime and E.DotaTime()
    if not point or not decision or decision.allow~=true
        or decision.kind~='step' and decision.kind~='in-range'
        or decision.target~=target or decision.point~=point or not finite(now) or decision.clock~=now then
        return nil,decision and decision.reason or 'missing-resource-qualification','complete'
    end
    if pressureRear(decision) then return nil,'resource-point-is-pressure-rear','complete' end
    local remaining=J.GetLocationToLocationDistance(point,target:GetLocation())
    local reach=J.GetAttackRangeToTarget(bot,target)
    if not finite(remaining) or not finite(reach) or remaining>reach then return nil,'resource-point-out-of-reach','complete' end
    return point,nil,'complete'
end

-- The resource, rather than a stale coordinate, owns this released-move
-- successor. Only a moved target can replace an invalid contact endpoint;
-- the same full qualifier and the original action deadline still apply.
local function reentryPoint(J,E,bot,lane,enemies,tower,current)
    local purpose='lane-native-reentry'
    local decision=J.QualifyLaneCreepApproach(bot,lane,current.target,current.point,tower,enemies,purpose)
    if qualifiedSetup(J,current.point,current.target,decision) then return current.point end
    local reason=decision and decision.reason or 'qualification-missing'
    local now=E.DotaTime and E.DotaTime()
    if reason~='reentry-not-resource-approach' or not finite(now)
        or not ownsResourceMove(J,E,bot,lane,current,now) or not J.GetLaneCreepApproach then return nil,reason end
    local point,fresh=J.GetLaneCreepApproach(bot,lane,{current.target},tower,enemies,true,purpose)
    if not qualifiedSetup(J,point,current.target,fresh) or fresh.clock~=now
        or fresh.kind~='step' and fresh.kind~='in-range' or pressureRear(fresh)
        or J.GetLocationToLocationDistance(point,current.target:GetLocation())>J.GetAttackRangeToTarget(bot,current.target) then
        return nil,fresh and fresh.reason or 'qualification-missing'
    end
    -- The qualifier's threat horizon retains its normal 1.6-second floor.
    -- Actual arrival plus its existing margin must fit the unextended lease.
    local seconds=fresh.evaluated and fresh.evaluated.arrivalSeconds
    if not finite(seconds) or seconds<=0 or now+seconds>current.expires then
        return nil,'native-reentry-original-deadline'
    end
    return point
end

function M.Plan(J, E, bot, lane, enemies, enemyTower, current, audit, urgentOnly)
    if current then
        if not live(J, current.target) then return {kind='stage', finish='resource-gone'} end
        if contact(J,bot,current.target) then
            local continuation=contactContinuation(J,E,bot,lane,enemies,enemyTower,current,audit)
            if continuation then return continuation end
            return {kind='stage', finish='resource-contact'}
        end
        local nativeWork=M.NativeWork(J,bot,bot:GetNearbyLaneCreeps(1200,true),enemies,enemyTower,E.traceActivePicker)
        if nativeWork then return {kind='stage',finish='native-work-ready'} end
        local point, reason, resourceWork
        if current.purpose=='native-reentry' then
            if not ordinarySetupEnabled(J,bot,lane) then return {kind='stage',finish='resource-setup-disabled'} end
            point,reason=reentryPoint(J,E,bot,lane,enemies,enemyTower,current)
            resourceWork=true
        elseif current.purpose == 'ordinary-setup' or current.purpose == 'pressure-rear' then
            if not ordinarySetupEnabled(J,bot,lane) then
                return {kind='stage',finish='resource-setup-disabled'}
            end
            -- Recheck the literal submitted point. Generating another setup
            -- here would turn a bounded stage into a rolling destination.
            local decision=J.QualifyLaneCreepApproach(bot,lane,current.target,current.point,
                enemyTower,enemies,'lane-setup')
            if qualifiedSetup(J,current.point,current.target,decision) then point=current.point end
            resourceWork=current.purpose~='pressure-rear' and not pressureRear(decision)
            reason=decision and decision.reason or 'qualification-missing'
        elseif current.purpose == 'screen' then
            local target
            point, target, reason = J.GetScreenedSideWaveSetup(bot, lane, {current.target}, enemyTower, enemies, nil, current)
        else
            local own = current.resourceTower
            if own and not J.IsValidBuilding(own) then return {kind='stage', finish='resource-tower-gone'} end
            local target, approach = J.GetLaningLastHitTarget(bot, {current.target}, enemyTower,
                J.GetLaningAttackDamage(bot), enemies,nil,nil,E.traceActivePicker)
            local available = target == current.target and approach
            if not available and current.purpose == 'tower-shot' then
                local _, eligible = J.GetSideTowerResidentShot(bot, own, {current.target}, enemies, enemyTower)
                available = eligible ~= nil
            elseif not available and current.purpose == 'tower-prepare' then
                available = J.GetTowerRangedPrepareStep(bot, own, {current.target}, enemies, enemyTower) ~= nil
            end
            if not available then return {kind='stage', finish='resource-unavailable'} end
            if current.purpose=='last-hit' or current.purpose=='native-away-last-hit' then
                local model
                point,reason,model=lastHitStep(J,E,bot,lane,current.target,current.point,enemyTower,enemies)
                if audit then audit.lastHitStepModel=model;audit.lastHitStep=point and 'candidate' or reason end
            else
                point, reason = J.GetLaningResourceStep(bot, current.target, enemyTower, enemies, current.point, own)
            end
        end
        if point then
            local candidate=offer(current.purpose=='native-reentry' and point or current.point,
                current.target,current.purpose,current.resourceTower)
            if resourceWork~=nil then candidate.resourceWork=resourceWork end
            return candidate
        end
        return {kind='stage', finish='resource-route-unavailable:' .. (reason or 'unknown')}
    end

    local wave = bot:GetNearbyLaneCreeps(1200, true)
    local nativeWork,nativeReason,target,approach,point,urgent,observation=M.NativeWork(J,bot,wave,enemies,enemyTower,E.traceActivePicker)
    if audit then
        audit.resourceNative=nativeReason
        audit.lastHit=target and (approach and 'approach' or 'shot') or 'no-target'
        audit.lastHitUrgent=tostring(urgent)
    end
    local shot=M.ShotCandidate(J,E,bot,lane,enemies,enemyTower,observation,audit)
    if shot then return shot,true end
    if nativeWork then return nil,true end
    -- Preserve useful native movement. A moving-away core may offer only the
    -- same imminent resource step; it cannot borrow optional setup/tower work.
    local away,moveEvidence=M.CanOfferNativeMoveSuccessor(J,E,bot,observation,audit)
    if bot:GetCurrentActionType() ~= E.BOT_ACTION_TYPE_IDLE and not away then return end
    if urgentOnly and not urgent then
        if audit then audit.lastHitStep='not-lethal-on-arrival' end
        return
    end
    if approach and live(J, target) then
        if contact(J,bot,target) then return nil,true end
        local reason,model
        point, reason,model = lastHitStep(J,E,bot,lane,target,point,enemyTower,enemies)
        if audit then audit.lastHitStepModel=model;audit.lastHitStep=point and 'candidate' or reason or 'no-reason' end
        if point then
            local candidate=offer(point,target,away and 'native-away-last-hit' or 'last-hit')
            candidate.urgentResource=urgent
            candidate.nativeMoveEvidence=moveEvidence
            return candidate
        end
    end
    if away then return end
    if urgentOnly then return end
    local own = bot:GetNearbyTowers(1200, false)[1]
    local validTower = J.IsValidBuilding(own)
    if audit then audit.resourceTower=validTower and 'available' or 'none' end
    if validTower then
        target, point = J.GetSideTowerResidentShot(bot, own, wave, enemies, enemyTower)
        if audit then audit.towerShot=point and 'step' or target and 'contact' or 'none' end
        if point and live(J, target) then
            if contact(J,bot,target) then return nil,true end
            return offer(point, target, 'tower-shot', own)
        end
        point, target = J.GetTowerRangedPrepareStep(bot, own, wave, enemies, enemyTower)
        if audit then audit.towerPrepare=point and 'step' or 'none' end
        if point and live(J, target) then
            if contact(J,bot,target) then return nil,true end
            return offer(point, target, 'tower-prepare', own)
        end
    end
    local point, target, reason = J.GetScreenedSideWaveSetup(bot, lane, wave, enemyTower, enemies)
    if audit then audit.screen=point and 'candidate' or reason or 'no-reason' end
    if point and live(J,target) then
        if contact(J,bot,target) then return nil,true end
        return offer(point, target, 'screen')
    end
    if ordinarySetupEnabled(J,bot,lane) then
        -- Reuse main Lane's complete ordinary positioning qualification only
        -- when the earlier resource duties and native work have no successor.
        local decision
        point,decision=J.GetLaningCreepPosition(bot,lane,wave,enemyTower,enemies,nil,'lane-setup')
        target=decision and decision.target
        local qualified=qualifiedSetup(J,point,target,decision)
        local rear=qualified and pressureRear(decision)
        if audit then
            audit.setup=qualified and (rear and 'pressure-rear' or 'candidate')
                or decision and decision.reason or 'no-qualified-point'
            local ok,details=pcall(describeSetup,decision)
            audit.setupAttempts=ok and details or 'unavailable:format-error'
        end
        if qualified then
            if contact(J,bot,target) then return nil,true end
            -- This is a qualified safety stance, not resource progress. Keep
            -- the original owner, but never submit another already-arrived rear.
            if rear and J.GetLocationToLocationDistance(bot:GetLocation(),point)<=M.StageArrival then
                if audit then audit.setup='pressure-rear-held' end
                return
            end
            return offer(point,target,rear and 'pressure-rear' or 'ordinary-setup')
        end
    end
end

return M
