local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local OpeningRune = require(GetScriptDirectory() .. '/FunLib/opening_rune')
local Resource = require(GetScriptDirectory() .. '/FunLib/native_side_resource')
local resourceEngine = {BOT_ACTION_TYPE_IDLE=BOT_ACTION_TYPE_IDLE,DotaTime=DotaTime,
    BOT_MODE_ROAM=BOT_MODE_ROAM,BOT_MODE_LANING=BOT_MODE_LANING,BOT_ACTION_TYPE_MOVE_TO=BOT_ACTION_TYPE_MOVE_TO,
    BOT_ACTION_TYPE_MOVE_TO_DIRECTLY=BOT_ACTION_TYPE_MOVE_TO_DIRECTLY}
local function resourceEngineFor(evidence,observePicker)
    return (evidence or observePicker) and setmetatable({nativeMoveEvidence=evidence,
        traceActivePicker=observePicker==true},{__index=resourceEngine}) or resourceEngine
end
local M = {}

local bid = {yield=0.88, rejoin=0.84, stage=0.82, shot=0.82, drag=0.82, trade=0.78}
local arrival = 75
local watcherMode = BOT_MODE_WATCHER or 28

local function moving(action)
    return action == BOT_ACTION_TYPE_MOVE_TO
        or BOT_ACTION_TYPE_MOVE_TO_DIRECTLY ~= nil and action == BOT_ACTION_TYPE_MOVE_TO_DIRECTLY
end

local function samePoint(a,b)
    if a == b then return true end
    local ta,tb=type(a),type(b)
    return (ta=='table' or ta=='userdata') and (tb=='table' or tb=='userdata')
        and a.x==b.x and a.y==b.y and a.z==b.z
end

local function active(bot)
    if bot.ohaNativeSideLaneHandoff ~= true or not J.IsInLaningPhase(bot) then return false end
    local lane = bot:GetAssignedLane()
    return lane == LANE_TOP or lane == LANE_BOT
end

function M.OwnsShot(bot)
    local task=bot.ohaNativeSideLaneTask
    if not task or task.kind~='shot' or task.lane~=bot:GetAssignedLane()
        or J.CurrentActionSubmission(bot)~=task.order or DotaTime()>=task.expires
        or bot:GetLastAttackTime()~=task.attackAt or not J.IsValid(task.target)
        or not task.target:CanBeSeen() then return false end
    local current=bot:GetAttackTarget()
    return current==nil or current==task.target
end

-- Observe the swing itself. A projected kill or a Lua order is not required:
-- the engine can also be winding up on a friendly creep for a deny.
function M.ProtectsWindup(bot, enemies, tower)
    if not active(bot) then return false end
    local ownShot=M.OwnsShot(bot)
    if not ownShot and not J.IsAttacking(bot) then return false end
    local mode = bot:GetActiveMode()
    local target = ownShot and bot.ohaNativeSideLaneTask.target or bot:GetAttackTarget()
    local visibleTarget = J.IsValid(target)
    if visibleTarget and not target:IsCreep() then return false end
    if mode ~= BOT_MODE_LANING and mode ~= BOT_MODE_ROAM
        and (not visibleTarget or (mode ~= BOT_MODE_NONE and mode ~= watcherMode)) then return false end
    tower = tower or bot:GetNearbyTowers(1200, true)[1]
    if J.IsValidBuilding(tower) and tower:GetAttackTarget() == bot then return false end
    enemies = enemies or J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)
    local remaining = bot:GetAttackPoint()
    if visibleTarget then
        local _, release = J.GetAttackProDelayTime(bot, target, not ownShot)
        if release > 0 then remaining = release end
    end
    local harm = J.GetCreepAttackProjectileWillRealDamage(bot, remaining, true)
    if #enemies > 0 then harm = harm + J.GetVisibleThreatAt(bot, enemies, bot:GetLocation(), remaining) end
    return harm < bot:GetHealth()
end

function M.OwnsLaneWork(bot,enemies,tower)
    local mode,action=bot:GetActiveMode(),bot:GetCurrentActionType()
    local protected=J.CanNotUseAction(bot,false,true) or bot:NumQueuedActions()>0
        or bot:HasModifier('modifier_teleporting')
    if protected or action==BOT_ACTION_TYPE_ATTACK then
        return mode==BOT_MODE_LANING,mode==BOT_MODE_LANING and 'native-action' or 'other-active-work'
    end
    if moving(action) then
        if mode==BOT_MODE_LANING then
            local successor=Resource.Plan(J,resourceEngine,bot,bot:GetAssignedLane(),
                enemies or J.GetNearbyHeroes(bot,1600,true,BOT_MODE_NONE),tower,nil,nil,true)
            if successor then return false,'qualified-lua-work' end
        end
        return mode==BOT_MODE_LANING,mode==BOT_MODE_LANING and 'native-action' or 'other-active-work'
    end
    local owns,reason=Resource.NativeWork(J,bot,bot:GetNearbyLaneCreeps(1200,true),enemies,tower)
    if owns and M.HasReadyShot(bot) then return false,'qualified-lua-work' end
    return owns,reason
end

local function selectedDefense(bot,lane)
    local E={BOT_MODE_DEFEND_TOWER_TOP=BOT_MODE_DEFEND_TOWER_TOP,
        BOT_MODE_DEFEND_TOWER_MID=BOT_MODE_DEFEND_TOWER_MID,BOT_MODE_DEFEND_TOWER_BOT=BOT_MODE_DEFEND_TOWER_BOT,
        LANE_TOP=LANE_TOP,LANE_MID=LANE_MID,LANE_BOT=LANE_BOT}
    return require(GetScriptDirectory()..'/FunLib/defense_selection').Matches(bot,lane,E)~=false
end

function M.HasCommittedDefense(bot)
    local now = DotaTime()
    local function finish(held,reason)
        local cfg=J.Customize
        if cfg and cfg.TraceEngineDispatch and cfg.TraceNativeSideActions and now>=0 and now<600 then
            -- Read-only evidence for the already throttled plan record. Never
            -- emit/format another event from a repeated ownership query.
            bot.ohaNativeDefenseOwnerObservation={clock=now,held=held,reason=reason}
        end
        return held,reason
    end
    if J.GetDefenseTeleportDuty(bot) then return finish(true,'defense-tp') end
    local selectedBoundary=J.Customize and J.Customize.TestSideLaneDefenseWalk==true
    local outer=bot._defend
    if (bot.ohaOuterTowerHoldUntil or 0)>now
        and (not selectedBoundary or selectedDefense(bot,outer and outer.waveClearLane)) then return finish(true,'outer-hold') end
    if not selectedBoundary then return finish(false,'outside-selected-boundary') end
    local response, cover = bot.ohaHighGroundResponse, bot.ohaMidCover
    if response ~= nil and now < response.expires and selectedDefense(bot,response.lane) then return finish(true,'high-ground') end
    if cover ~= nil and now < cover.expires and selectedDefense(bot,cover.lane or LANE_MID) then
        return finish(true,cover.cover and 'selected-cover' or 'selected-clear')
    end
    if now < (bot.ohaInnerHeroDefenseUntil or 0) then return finish(true,'base-hero') end
    if now < (bot._ohaCreepDefenseUntil or 0) then return finish(true,'base-creeps') end
    return finish(false,'none')
end

local function ordinaryDefenseScope(bot, lane)
    local cfg = J.Customize
    if not cfg or cfg.TestSideLaneDefenseWalk ~= true or cfg.NativeSideLaneTaskHandoff ~= true then return false end
    return require(GetScriptDirectory() .. '/FunLib/aba_defend').CanHandOrdinarySideDefenseToNative(bot, lane)
end

local function ordinaryDefenseMode(bot, mode, lane)
    return bot:GetCurrentActionType() == BOT_ACTION_TYPE_IDLE
        and (lane == LANE_TOP and mode == BOT_MODE_DEFEND_TOWER_TOP
            or lane == LANE_BOT and mode == BOT_MODE_DEFEND_TOWER_BOT)
        and ordinaryDefenseScope(bot, lane)
end

-- One release decision for Lane, ordinary defense and the selected handoff.
-- Contact can return directly to native Lane. An approach belongs to the
-- existing stage executor, rather than assuming native Lane follows its point.
local function releasedMovementWork(bot,enemies,tower,phase,selected)
    local now,lane,mode=DotaTime(),bot:GetAssignedLane(),bot:GetActiveMode()
    local cfg=J.Customize
    if not active(bot) or not cfg or cfg.NativeSideLaneTaskHandoff~=true
        or now<40 or now>=600 or not J.UsesSideLaneCreepApproach
        or not J.UsesSideLaneCreepApproach(bot,lane,'lane-native-reentry') then return nil,'outside-scope' end
    local proof=selected and selected.releasedMoveEvidence
    local entering=mode==BOT_MODE_ROAM
    local action=bot:GetCurrentActionType()
    if entering then
        if type(proof)~='table' or proof.actor~=bot or proof.lane~=lane
            or selected.kind~='stage' or selected.purpose~='native-reentry'
            or selected.target~=proof.target or selected.point~=proof.point
            or not moving(proof.action) or proof.order~=J.CurrentActionSubmission(bot)
            or type(proof.observedAt)~='number' or type(proof.expires)~='number'
            or proof.observedAt~=proof.observedAt or proof.expires~=proof.expires
            or now<proof.observedAt or now>=proof.expires
            or proof.expires-proof.observedAt<=0 or proof.expires-proof.observedAt>2.5
            or action~=proof.action and action~=BOT_ACTION_TYPE_IDLE then return nil,'selected-movement-changed' end
        mode=proof.mode
    end
    local ordinaryDefense=lane==LANE_TOP and mode==BOT_MODE_DEFEND_TOWER_TOP
        or lane==LANE_BOT and mode==BOT_MODE_DEFEND_TOWER_BOT
    if mode~=BOT_MODE_RETREAT and not ordinaryDefense then return nil,'other-mode' end
    local ownerReason,ownerLane
    local function finish(allowed,reason,target,decision)
        local intent
        if allowed then
            intent={kind=not entering and decision.kind=='in-range' and 'native' or 'stage',
                point=decision.point,target=target,purpose='native-reentry',resourceWork=true}
            if intent.kind=='stage' then
                local seconds=0
                for _,sample in ipairs(decision.evaluated.path) do seconds=math.max(seconds,sample.seconds) end
                intent.releasedMoveEvidence=proof or {actor=bot,lane=lane,mode=mode,action=action,
                    order=J.CurrentActionSubmission(bot),observedAt=now,expires=now+seconds,
                    target=target,point=decision.point}
            end
        end
        if phase and cfg.TraceEngineDispatch then
            -- Diagnostic identity only; never a permission for a later bid.
            local key=tostring(allowed)..'/'..reason..'/'..tostring(target)
            local seen=bot.ohaNativeReentryTrace or {};bot.ohaNativeReentryTrace=seen
            local interval=seen[phase]==key and 0.7 or 0;seen[phase]=key
            local at=decision and decision.evaluated and decision.evaluated.targetPoint
            local goal=decision and decision.point
            require(GetScriptDirectory()..'/FunLib/engine_probe').Emit(cfg,bot,'native-side-lane-reentry-'..phase,interval,
                'source='..phase,'allow='..tostring(allowed),'reason='..reason,
                'owner='..tostring(ownerReason or '-'),'ownerLane='..tostring(ownerLane or '-'),
                'successor='..tostring(intent and intent.kind or '-'),
                'target='..(target and target:GetUnitName() or '-'),
                'resource='..tostring(target),
                'point='..(at and string.format('%.1f,%.1f',at.x,at.y) or '-'),
                'goal='..(goal and string.format('%.1f,%.1f',goal.x,goal.y) or '-'),
                'distance='..tostring(decision and decision.evaluated and decision.evaluated.targetDistance or '-'))
        end
        return intent,reason
    end
    if not moving(action) and not entering then return finish(false,'not-previous-movement') end
    if bot.ohaNativeSideLaneTask or J.CanNotUseAction(bot,false,true) or bot:NumQueuedActions()>0
        or bot:HasModifier('modifier_teleporting') or J.HasPendingLaningLastHit(bot)
        or J.IsAttacking(bot) then return finish(false,'protected-action') end
    local committed,committedReason=M.HasCommittedDefense(bot)
    if committed then ownerReason=committedReason;return finish(false,'committed-duty') end
    if J.GetPostFightDuty then
        local role,proposal=J.GetPostFightDuty(bot)
        if role then
            ownerReason,ownerLane='post-fight-'..tostring(role),proposal and proposal.lane
            return finish(false,'committed-duty')
        end
    end
    if cfg.TestSideRecoveryTransit and J.KeepSideRecoveryTransit(bot) then
        ownerReason='recovery-transit';return finish(false,'committed-duty')
    end
    if ordinaryDefense and not ordinaryDefenseScope(bot,lane) then return finish(false,'defense-not-released') end
    enemies=enemies or J.GetNearbyHeroes(bot,1600,true,BOT_MODE_NONE)
    tower=tower or bot:GetNearbyTowers(1200,true)[1]
    if J.IsLaningUnderPressure(bot,enemies,tower)
        or J.GetSideLaneYieldPoint(bot,enemies,tower,false) then return finish(false,'still-yielding') end
    local at=bot:GetLocation()
    local rejected,rejectedTarget,rejectedDecision='no-contact-resource'
    local approach,approachReason
    for _,target in ipairs(entering and {proof.target} or bot:GetNearbyLaneCreeps(1200,true)) do
        if target:CanBeSeen() and J.IsValid(target) and target:IsCreep() and J.CanBeAttacked(target)
            and target:GetTeam()~=bot:GetTeam() then
            local point,decision
            local inContact=J.IsInRange(bot,target,J.GetAttackRangeToTarget(bot,target))
            if entering then
                point=proof.point
                decision=J.QualifyLaneCreepApproach(bot,lane,target,point,tower,enemies,'lane-native-reentry')
            elseif inContact then
                point=at
                decision=J.QualifyLaneCreepApproach(bot,lane,target,point,tower,enemies,'lane-native-reentry')
            elseif J.GetLaneCreepApproach then
                -- An old Move may prevent Lane from ever reaching contact.
                -- Reuse ordinary geometry and the full strict release budget;
                -- neither a partial stage nor a pressure-rear hold can release it.
                point,decision=J.GetLaneCreepApproach(bot,lane,{target},tower,enemies,true,'lane-native-reentry')
            end
            if point and decision and decision.allow==true
                and (entering and (decision.kind=='in-range' or decision.kind=='step')
                    or not entering and (inContact and decision.kind=='in-range' or not inContact and decision.kind=='step'))
                and decision.target==target and decision.point==point and decision.clock==now
                and J.GetLocationToLocationDistance(point,target:GetLocation())<=J.GetAttackRangeToTarget(bot,target) then
                if inContact or entering then
                    return finish(true,inContact and 'qualified-native-reentry' or 'qualified-native-approach',target,decision)
                end
                -- Prefer an already reachable native resource over new travel.
                if not approach then
                    approach,approachReason={target=target,decision=decision},'qualified-native-approach'
                end
            end
            rejected=decision and decision.reason or 'qualification-missing'
            rejectedTarget,rejectedDecision=target,decision
        end
    end
    if approach then return finish(true,approachReason,approach.target,approach.decision) end
    return finish(false,rejected,rejectedTarget,rejectedDecision)
end

function M.NativeLaneReentry(bot,enemies,tower,phase)
    local intent,reason=releasedMovementWork(bot,enemies,tower,phase)
    return intent~=nil and intent.kind=='native',reason,intent
end

local function recoveryReturnScope(bot)
    local cfg,now=J.Customize,DotaTime()
    if not cfg or cfg.NativeSideLaneTaskHandoff~=true or now<40 or now>=600
        or bot.ohaNativeSideLaneHandoff~=true or not J.IsCore(bot) then return false end
    if (bot.ohaSideLaneReturnUntil or 0)>now then return true end
    return bot.DistanceFromFountain and bot:DistanceFromFountain()<1300
        and J.GetHP(bot)>0.90 and J.GetMP(bot)>0.80 or false
end

local function trace(bot, phase, kind, detail, order, point, replan, resource)
    if J.Customize and J.Customize.TraceEngineDispatch then
        -- Evidence only: keep engine unit distance separate from point distance
        -- and public hulls. Missing/failed getters are unknown, never policy.
        local function number(fn, ...)
            if type(fn) ~= 'function' then return -1 end
            local ok, value = pcall(fn, ...)
            if ok and type(value) == 'number' and value == value
                and value >= 0 and value < math.huge then return value end
            return -1
        end
        local function geometry(target)
            return string.format(' unitDistance=%.1f attackRange=%.0f selfHull=%.1f targetHull=%.1f',
                number(GetUnitToUnitDistance, bot, target), number(bot.GetAttackRange, bot),
                number(bot.GetBoundingRadius, bot), number(target.GetBoundingRadius, target))
        end
        if phase == 'yielded' then
            detail = detail .. string.format(' apiSeq=%d apiErrors=%d',
                bot.ohaActionSequence or 0, bot.ohaActionObserverErrors or 0)
            if J.Customize.TraceNativeSideActions == true and DotaTime() <= 180 then
                detail = detail .. string.format(' activity=%d cycle=%.3f point=%.3f speed=%.3f',
                    bot:GetAnimActivity(), bot:GetAnimCycle(), bot:GetAttackPoint(), bot:GetAttackSpeed())
            end
            local target = bot:GetAttackTarget()
            if J.IsValid(target) and target:CanBeSeen() then
                local location = target:GetLocation()
                detail = detail .. string.format(' target=%s team=%d targetPos=%d,%d hp=%.0f distance=%.0f lastAttack=%.3f',
                    target:GetUnitName(), target:GetTeam(), math.floor(location.x), math.floor(location.y),
                    target:GetHealth(), GetUnitToLocationDistance(bot, location), bot:GetLastAttackTime()) .. geometry(target)
            end
        end
        local submission = tostring(order and order.id or '-')
        if (kind == 'rejoin' or kind == 'stage') and point then
            submission = submission .. string.format(' endpoint=%d,%d remaining=%.0f%s',
                math.floor(point.x), math.floor(point.y), GetUnitToLocationDistance(bot, point), replan and ' replan=true' or '')
        end
        if (kind == 'stage' or kind == 'shot') and J.IsValid(resource) and resource:CanBeSeen() then
            local at = resource:GetLocation()
            detail = detail .. string.format(' resource=%s resourcePos=%d,%d resourceHP=%.0f resourceDistance=%.0f',
                resource:GetUnitName(), math.floor(at.x), math.floor(at.y), resource:GetHealth(),
                GetUnitToLocationDistance(bot, at)) .. geometry(resource)
        end
        local interval = phase == 'yielded' and 1 or 0
        if phase == 'yielded' and J.Customize.TraceNativeSideActions == true and DotaTime() <= 180 then interval = 0.05 end
        require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot,
            'native-side-' .. phase, interval, kind, detail, submission)
    end
end

local function laneTask(bot, lane, enemies, tower, pressure, current, opening, watching, audit, ordinaryDefense, engine)
    engine=engine or resourceEngine
    if not watching and not ordinaryDefense then
        local currentYield = current and current.kind == 'yield' and current or nil
        local retreat, avoidControl = J.GetSideLaneYieldPoint(bot, enemies, tower, pressure, nil, nil, nil, currentYield)
        if audit then audit.yield=retreat and 'candidate' or 'none' end
        if retreat then return {kind='yield', point=retreat, avoidControl=avoidControl} end
    end
    if pressure or J.IsRetreating(bot) then
        if audit then audit.stop='pressure-retreat' end
        return
    end

    local rearming = DotaTime() < (bot.ohaNativeSideLaneRearmAt or 0)
    local resource, nativeWork, checkedResource
    local ordinaryResourceScope=not watching and (not current or current.kind=='stage')
        and (ordinaryDefense or ordinaryDefenseScope(bot,lane))
    if rearming and not current then
        if not watching then
            -- The old optional-task cooldown is not a reservation on a new
            -- collectible creep. Reuse the same current picker and short route.
            resource,nativeWork=Resource.Plan(J,engine,bot,lane,enemies,tower,nil,audit,not ordinaryResourceScope)
            -- A fresh fully-qualified shot is necessary resource work. The
            -- optional positioning/trade cooldown is not ownership of a new
            -- dying creep; pending attacks and real windup are checked first.
            if resource and (resource.kind=='shot' or resource.urgentResource==true) then
                if audit then audit.rearm='necessary-approach' end
                return resource,nativeWork
            end
        end
        if audit then
            audit.stop='rearm'
            audit.rearm=nativeWork and 'native-work' or 'no-necessary-successor'
        end
        return nil,nativeWork
    end
    if ordinaryResourceScope then
        -- Give the qualified successor the same priority on both sides of a
        -- mode change. No resource still means the original ordinary fallback.
        resource, nativeWork = Resource.Plan(J, engine, bot, lane, enemies, tower, current, audit)
        checkedResource = true
        if ordinaryDefense and resource and resource.resourceWork==false then
            if audit then audit.stop='defense-needs-resource-successor' end
            return
        end
        if ordinaryDefense or resource or nativeWork then return resource, nativeWork end
    end

    if current and current.kind == 'stage' then
        return Resource.Plan(J, engine, bot, lane, enemies, tower, current, audit)
    end

    if not current or current.kind == 'rejoin' then
        local nativeWork, reason, _, _, _, _, observation = Resource.NativeWork(J, bot,
            bot:GetNearbyLaneCreeps(1200, true), enemies, tower,engine.traceActivePicker)
        if audit then audit.native=reason end
        if nativeWork then
            if current then return {kind='rejoin', finish='native-work-ready'} end
            if not watching then
                local shot=Resource.ShotCandidate(J,engine,bot,lane,enemies,tower,observation,audit)
                if shot then return shot,true end
            end
            return nil, true
        end
    end

    local currentPoint = current and current.kind == 'rejoin' and current.point or nil
    local goal = current and current.kind == 'rejoin' and current.returnGoal or nil
    local deadline = current and current.kind == 'rejoin' and current.expires or nil
    local rejoin, recovered, _, handoff, veto, legSeconds, returnGoal = J.GetSideLaneReturnPoint(bot, lane, currentPoint, opening, goal, deadline)
    if audit then audit.rejoin=rejoin and 'candidate' or handoff or veto or 'no-reason' end
    if rejoin then return {kind='rejoin', point=rejoin, recovered=recovered, legSeconds=legSeconds, returnGoal=returnGoal} end
    if currentPoint then return {kind='rejoin', finish=handoff or veto or 'route-unavailable'} end
    if watching then return end
    if not checkedResource then
        resource, nativeWork = Resource.Plan(J, engine, bot, lane, enemies, tower, nil, audit)
    end
    if resource then return resource,nativeWork end
    if nativeWork then return nil, true end
    local dragTarget = J.GetSideLaneCreepDrag(bot, enemies, tower)
    if audit then audit.drag=dragTarget and 'candidate' or 'none' end
    if dragTarget then
        local canSpend = J.CanSpendLaneTradeTime(bot, tower, enemies, 0.35 + 330 / math.max(1, bot:GetCurrentMovementSpeed()))
        if audit then audit.dragTime=canSpend and 'allowed' or 'denied' end
        if canSpend then return {kind='drag', target=dragTarget, enemies=enemies, tower=tower} end
    end
    local target, approach = J.GetSideLaneDuoTrade(bot, enemies, tower, bot:GetAttackRange())
    if audit then audit.trade=target and 'candidate' or 'none' end
    if target then return {kind='trade', point=approach, target=target} end
end

local normalResourceFinish={['resource-contact']=true,['native-work-ready']=true,
    ['wave-contact']=true,['resource-gone']=true,arrived=true}

local function finishResourceMove(bot,task,offer,lane,enemies,tower,audit,nativeWork,pressure)
    if pressure==false and not J.IsRetreating(bot)
        and (task.kind=='stage' or task.kind=='rejoin') and normalResourceFinish[offer.finish] then
        local _,_,_,_,_,_,observation=Resource.NativeWork(J,bot,
            bot:GetNearbyLaneCreeps(1200,true),enemies,tower)
        local shot=Resource.ShotCandidate(J,resourceEngine,bot,lane,enemies,tower,observation,audit,task)
        if shot then return shot,nil,true end
    end
    return offer,nil,nativeWork
end

-- One entry contract for actual core work and a support's hypothetical claim.
-- A predicted lethal swing is not available while another duty owns the core.
local function workEntry(bot, task, now, mode, lane,releasedApproach)
    local gameMode = now < 40 and GetGameMode()
    local opening = now < 40 and gameMode ~= GAMEMODE_MO and gameMode ~= GAMEMODE_1V1MID
    local watching = mode == watcherMode
    local ordinaryDefense = ordinaryDefenseMode(bot, mode, lane)
    local recoveryReturn=not task and not ordinaryDefense and recoveryReturnScope(bot)
        and bot:GetCurrentActionType()==BOT_ACTION_TYPE_IDLE and bot:GetAttackTarget()==nil
    local idleRecoveryFarm=BOT_MODE_FARM~=nil and mode==BOT_MODE_FARM and recoveryReturn
    local recoverySuccessor
    if not task and J.Customize.TestSideRecoveryTransit and J.GetSideRecoveryReturnPoint then
        local point,recovered,_,_,_,seconds,goal=J.GetSideRecoveryReturnPoint(bot)
        if point then recoverySuccessor={point=point,recovered=recovered,legSeconds=seconds,
            returnGoal=goal,trip=bot.ohaSideRecoveryTransit} end
    end
    if (mode ~= BOT_MODE_LANING and mode ~= BOT_MODE_ROAM and mode ~= BOT_MODE_NONE
            and not (opening and watching) and not ordinaryDefense and not idleRecoveryFarm
            and not recoverySuccessor and not releasedApproach) then
        return nil,'other-mode'
    end
    if J.CanNotUseAction(bot, false, true) then return nil,'action-unavailable' end
    if J.IsDisabled(bot) then return nil,'actor-disabled' end
    if bot:IsRooted() then return nil,'actor-rooted' end
    if bot:HasModifier('modifier_teleporting') then return nil,'teleporting' end
    if M.HasCommittedDefense(bot) then return nil,'committed-defense' end
    if opening and now <= 6 and OpeningRune.Target(bot) then return nil,'opening-rune' end
    if not recoverySuccessor and J.Customize.TestSideRecoveryTransit and J.KeepSideRecoveryTransit(bot) then
        return nil,'recovery-transit'
    end
    return {opening=opening,watching=watching,ordinaryDefense=ordinaryDefense,
        recoveryReturn=recoveryReturn,idleRecoveryFarm=idleRecoveryFarm,recoverySuccessor=recoverySuccessor}
end

-- Called only for an allied side core under the same public native-handoff
-- configuration. nil means this adapter cannot disprove the old reservation.
-- Cross-bot Lua fields are not evidence that a special task is absent.
function M.CanReserveLastHit(bot, creep)
    local cfg,now=J.Customize,DotaTime()
    local lane=bot:GetAssignedLane()
    if not cfg or cfg.NativeSideLaneTaskHandoff~=true or cfg.TestNativeSideLaneCores==true
        or now<0 or now>=600 or lane~=LANE_TOP and lane~=LANE_BOT
        or bot.ohaNativeSideLaneHandoff==false
        or J.Utils and J.Utils.BuggyHeroesDueToValveTooLazy
            and J.Utils.BuggyHeroesDueToValveTooLazy[bot:GetUnitName()] then return nil,'outside-native-scope' end
    -- Preserve an already necessary swing independently of new-task entry.
    if bot:GetAttackTarget()==creep and J.IsAttacking(bot) then return true,'actual-windup' end
    if bot.ohaLaningAttackTarget==creep and J.HasPendingLaningLastHit(bot) then return true,'accepted-shot' end
    local mode=bot:GetActiveMode()
    -- The Lua task planner is not the native Lane executor. In particular a
    -- rooted native core can still attack in place. Keep its existing claim
    -- until an actual different mode has acquired it; the caller still checks
    -- real contact, damage and timing before reserving this particular creep.
    if mode==BOT_MODE_LANING then return true,'native-lane-owned' end
    -- Those readers advance/release their owner's lifecycle (or trace state).
    -- A teammate's claim query must never run them on an existing private task.
    if bot.ohaDefenseTPTask or cfg.TestSideRecoveryTransit and bot.ohaSideRecoveryTransit then
        return nil,'owner-lifecycle-unknown'
    end
    local context,reason=workEntry(bot,bot.ohaNativeSideLaneTask,now,mode,lane)
    if not context then
        local possiblePrivateException=mode==BOT_MODE_FARM
            or lane==LANE_TOP and mode==BOT_MODE_DEFEND_TOWER_TOP
            or lane==LANE_BOT and mode==BOT_MODE_DEFEND_TOWER_BOT
        if reason=='other-mode' and possiblePrivateException and bot.ohaNativeSideLaneHandoff~=true then
            return nil,'unknown-owner-context'
        end
        return false,reason
    end
    if bot:NumQueuedActions()>0 then return false,'queued-other-work' end
    local enemies=J.GetNearbyHeroes(bot,1600,true,BOT_MODE_NONE)
    local tower=bot:GetNearbyTowers(1200,true)[1]
    if J.IsLaningUnderPressure(bot,enemies,tower) then return false,'pressure-retreat' end
    return true,'entry-ready'
end

local function taskReceipt(bot,task)
    local current=J.CurrentActionSubmission(bot)
    if current==task.order then return current end
    if J.GetRecoveryReturnWalk then
        local held,phase=J.GetRecoveryReturnWalk(bot)
        if held==task and (phase=='walking' or phase=='arrived') then return current end
    end
end

-- A transit leg is not the recovery trip. At its original arrival boundary,
-- acquire a fresh, fully qualified next leg before releasing reciprocal Farm
-- ownership. The first accepted return commitment is the absolute trip cap.
local function nextRecoveryLeg(bot,task,candidate,lane,opening,pressure,audit)
    local now,limit=DotaTime(),task.returnDeadline
    if task.kind~='rejoin' or task.recoveryReturn~=true or pressure~=false or J.IsRetreating(bot)
        or not candidate or candidate.kind~='rejoin' or not candidate.point or candidate.finish
        or type(limit)~='number' or limit~=limit or limit==math.huge or now>=limit then return end
    local point,recovered,_,_,reason,seconds,goal=J.GetSideLaneReturnPoint(bot,lane,nil,opening,nil,limit)
    local ready=point and GetUnitToLocationDistance(bot,point)>arrival
        and type(seconds)=='number' and seconds==seconds and seconds>0 and seconds<math.huge
        and now+seconds<=limit
    if audit then audit.returnLeg=ready and 'qualified-next-leg' or reason or 'no-next-leg-budget' end
    if not ready then return end
    return {kind='rejoin',point=point,recovered=recovered,legSeconds=seconds,returnGoal=goal,
        recoveryReturn=true,nextReturnLeg=true}
end

local function plan(bot, audit, selectedOffer, observePicker)
    local nativeMoveEvidence=selectedOffer and selectedOffer.nativeMoveEvidence
    local task, now = bot.ohaNativeSideLaneTask, DotaTime()
    local mode = bot:GetActiveMode()
    if not active(bot) then if audit then audit.stop='outside-native-scope' end;return end
    if now < 0 then if audit then audit.stop='before-horn' end;return end
    local lane = bot:GetAssignedLane()
    if task and J.GetRecoveryReturnWalk then
        local held,phase=J.GetRecoveryReturnWalk(bot)
        if held==task then
            if phase=='item' then
                if audit then audit.stop='accepted-recovery-item' end
                return {kind='rejoin',keep=true}
            end
            if phase=='stopped' or phase=='unproven' then
                return {kind='rejoin',finish='recovery-walk-'..phase}
            end
        end
    end
    local releasedApproach
    if not task and (mode==BOT_MODE_RETREAT or mode==BOT_MODE_DEFEND_TOWER_TOP
        or mode==BOT_MODE_DEFEND_TOWER_BOT or selectedOffer and selectedOffer.releasedMoveEvidence) then
        local intent,why=releasedMovementWork(bot,nil,nil,nil,selectedOffer)
        if audit then audit.movementRelease=why end
        if intent and intent.kind=='stage' then releasedApproach=intent end
        if selectedOffer and selectedOffer.releasedMoveEvidence and not releasedApproach then
            if audit then audit.stop='released-movement-invalid' end
            return
        end
    end
    local context,reason=workEntry(bot,task,now,mode,lane,releasedApproach)
    if not context then if audit then audit.stop=reason end;return end
    local opening,watching,ordinaryDefense=context.opening,context.watching,context.ordinaryDefense
    local recoveryReturn,idleRecoveryFarm=context.recoveryReturn,context.idleRecoveryFarm
    local enemies = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)
    local tower = bot:GetNearbyTowers(1200, true)[1]
    if task and task.kind=='shot' then
        local current=bot:GetAttackTarget()
        if task.lane~=lane or J.CurrentActionSubmission(bot)~=task.order
            or current~=nil and current~=task.target then return {kind='shot',finish='superseded'} end
        if bot:GetLastAttackTime()~=task.attackAt then return {kind='shot',finish='attack-released'} end
        if M.ProtectsWindup(bot,enemies,tower) then
            if now<task.expires and M.OwnsShot(bot) then return {kind='shot',keep=true},nil,true end
            return nil,'creep-windup',true
        end
        if now>=task.expires then return {kind='shot',finish='deadline'} end
        if bot:NumQueuedActions()>0 then return end
        local pressure=J.IsLaningUnderPressure(bot,enemies,tower)
        local retreat,avoidControl=J.GetSideLaneYieldPoint(bot,enemies,tower,pressure)
        if retreat then return {kind='yield',point=retreat,avoidControl=avoidControl} end
        return {kind='shot',finish='shot-unavailable'}
    end
    if M.ProtectsWindup(bot, enemies, tower) then return nil, 'creep-windup', true end

    local pressure = J.IsLaningUnderPressure(bot, enemies, tower)
    if task and (task.lane ~= lane or not taskReceipt(bot,task)) then
        return {kind=task.kind, finish='superseded'}
    end
    if bot:NumQueuedActions() > 0 then
        if task and now < task.expires and not pressure then return {kind=task.kind, keep=true} end
        return
    end
    if task and task.attackAt and bot:GetLastAttackTime() ~= task.attackAt then
        return {kind=task.kind, finish='attack-released'}
    end
    if task and task.dragPending and not pressure then
        return {kind='drag', follow=true, enemies=enemies, tower=tower}
    end
    if releasedApproach then return releasedApproach end
    if context.recoverySuccessor then
        local retreat,avoidControl=J.GetSideLaneYieldPoint(bot,enemies,tower,pressure)
        if retreat then return {kind='yield',point=retreat,avoidControl=avoidControl} end
        if pressure then return end
        local successor=context.recoverySuccessor
        if audit then audit.rejoin='confirmed-recovery-successor' end
        return {kind='rejoin',point=successor.point,recovered=successor.recovered,
            legSeconds=successor.legSeconds,returnGoal=successor.returnGoal,
            recoveryReturn=true,recoveryTrip=successor.trip}
    end
    if recoveryReturn and not pressure and not J.IsRetreating(bot) then
        local point,recovered,_,_,_,seconds,goal=J.GetSideLaneReturnPoint(bot,lane)
        if point then return {kind='rejoin',point=point,recovered=recovered,legSeconds=seconds,
            returnGoal=goal,recoveryReturn=true} end
    end
    if idleRecoveryFarm then return end
    local candidate, nativeWork = laneTask(bot, lane, enemies, tower, pressure, task, opening, watching, audit,
        ordinaryDefense,resourceEngineFor(nativeMoveEvidence,observePicker))
    if not task and nativeMoveEvidence and mode==BOT_MODE_ROAM
        and (not candidate or candidate.kind~='yield' and candidate.nativeMoveEvidence~=nativeMoveEvidence) then return end
    if not task then return candidate, nil, nativeWork end
    if candidate and candidate.kind == 'yield' and task.kind ~= 'yield' then return candidate end
    if now >= task.expires then return {kind=task.kind, finish='deadline'} end
    if task.kind=='stage' and candidate then
        if candidate.kind=='shot' then return candidate,nil,true end
        if candidate.kind=='stage' and candidate.contact==true then
            return {kind='stage',keep=true,resourceWork=true}
        end
        if task.purpose=='native-reentry' and candidate.kind=='stage'
            and candidate.purpose==task.purpose and candidate.target==task.target
            and candidate.point and not samePoint(candidate.point,task.point) then return candidate end
    end
    if task.attackAt then
        if not J.IsValidHero(task.target) or not J.IsInRange(bot, task.target, bot:GetAttackRange()) or pressure then
            return {kind=task.kind, finish='trade-ended'}
        end
        return {kind=task.kind, keep=true}
    end
    if task.kind == 'trade' and candidate and candidate.kind == 'trade'
        and candidate.target == task.target and not candidate.point then return candidate end
    local close = task.kind == 'stage' and Resource.StageArrival or task.kind == 'trade' and 25 or arrival
    if task.point and GetUnitToLocationDistance(bot, task.point) <= close then
        local nextLeg=nextRecoveryLeg(bot,task,candidate,lane,opening,pressure,audit)
        if nextLeg then return nextLeg end
        local qualifiedStage = task.kind == 'stage' and candidate and candidate.kind == 'stage'
            and (candidate.point ~= nil and candidate.resourceWork~=false
                or candidate.finish == 'resource-contact' or candidate.finish == 'native-work-ready')
        return finishResourceMove(bot,task,{kind=task.kind,finish='arrived'},lane,enemies,tower,audit,qualifiedStage==true,pressure)
    end
    if (task.kind == 'rejoin' or task.kind == 'stage') and candidate and candidate.finish then
        return finishResourceMove(bot,task,candidate,lane,enemies,tower,audit,nativeWork,pressure)
    end
    if task.kind == 'drag' and not pressure then
        if IsLocationPassable(task.point) and #J.GetEnemiesNearLoc(task.point, 660) == 0
            and #J.GetLastSeenEnemiesNearLoc(task.point, 660) == 0 then return {kind='drag', keep=true} end
    elseif candidate and candidate.kind == task.kind and candidate.target == task.target and candidate.point then
        if J.GetLocationToLocationDistance(candidate.point, task.point) <= 1 then
            return {kind=task.kind, keep=true, resourceWork=candidate.resourceWork}
        end
        if task.kind == 'rejoin' then return candidate end
    end
    return {kind=task.kind, finish='no-longer-qualified'}
end

function M.HasReadyShot(bot)
    if not J.UsesSideLaneCreepApproach
        or not J.UsesSideLaneCreepApproach(bot,bot:GetAssignedLane(),'lane-last-hit') then return false end
    local offer=plan(bot)
    return offer~=nil and offer.kind=='shot' and not offer.finish and not offer.keep
end

function M.HasReadyRecoveryReturn(bot)
    local task=bot.ohaNativeSideLaneTask
    local held=task and task.kind=='rejoin' and task.recoveryReturn==true
    if not held and not recoveryReturnScope(bot) then return false end
    local offer=plan(bot)
    return offer~=nil and offer.kind=='rejoin' and not offer.finish
        and (offer.recoveryReturn==true or held==true)
end

function M.OrdinaryDefenseWorkReady(bot, lane, phase)
    if not active(bot) or bot:GetAssignedLane() ~= lane or not ordinaryDefenseScope(bot, lane) then return false end
    local mode, action = bot:GetActiveMode(), bot:GetCurrentActionType()
    local ready, detail
    if M.NativeLaneReentry(bot,nil,nil,phase and 'defense-'..phase) then
        ready,detail=true,'qualified-native-reentry'
    elseif mode == BOT_MODE_LANING and action ~= BOT_ACTION_TYPE_IDLE and M.OwnsLaneWork(bot) then
        ready, detail = true, 'native-action'
    else
        local offer, reason, nativeWork = plan(bot)
        local task = bot.ohaNativeSideLaneTask
        local ownStage = task and task.kind == 'stage' and mode == BOT_MODE_ROAM
            and task.order == J.CurrentActionSubmission(bot)
        local normalFinish = offer and (offer.finish == 'resource-contact'
            or offer.finish == 'native-work-ready')
        ready = nativeWork == true or offer ~= nil and offer.kind == 'stage'
            and (offer.point ~= nil and offer.resourceWork~=false
                or ownStage and (offer.keep and offer.resourceWork~=false and task.purpose~='pressure-rear' or normalFinish))
        detail = reason or (nativeWork and 'native-work') or (ready and 'resource-stage' or 'no-qualified-successor')
    end
    if phase and J.Customize.TraceEngineDispatch then
        require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot,
            'side-defense-native-work', 0.7, phase, ready == true, detail)
    end
    return ready == true
end

local function planAudit(bot,event)
    local cfg = J.Customize
    local now, times = DotaTime(), bot.ohaEngineProbeTimes
    local lastProbe = times and times[event]
    return cfg and cfg.TraceEngineDispatch and cfg.TraceNativeSideActions
        and now >= 0 and now < 600
        and (not lastProbe or now < lastProbe or now-lastProbe >= 0.7) and {} or nil
end

local function emitPlan(bot,audit,event,source,offer,reason,selectedOffer)
    if audit then
        -- Read the decisions already made above. Never rerun a qualifier or
        -- inspect a rejected/hidden unit merely to explain an idle native bid.
        local details = {}
        for _, key in ipairs({'stop','yield','native','rejoin','returnLeg','rearm','movementRelease','resourceNative','lastHit','lastHitUrgent',
            'lastHitStep','lastHitStepModel','nativeMove','nativeMoveDistance','shot','contact','resourceTower','towerShot','towerPrepare','screen','setup','setupAttempts','drag','dragTime','trade'}) do
            details[#details+1] = key .. '=' .. tostring(audit[key] or 'not-evaluated')
        end
        local owner=bot.ohaNativeDefenseOwnerObservation
        if not owner or owner.clock~=DotaTime() then owner=nil end
        details[#details+1]='defenseOwner='..tostring(owner and owner.reason or 'not-observed')
        details[#details+1]='defenseHeld='..tostring(owner and owner.held)
        require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot, event, 0.7,
            'source=' .. source,
            'offer=' .. tostring(offer and offer.kind or 'none'),
            'finish=' .. tostring(offer and offer.finish or '-'), 'yielded=' .. tostring(reason or '-'),
            'selectedEvidence=' .. tostring(selectedOffer~=nil and selectedOffer.nativeMoveEvidence~=nil),table.concat(details, ' '))
    end
end

-- These are actual callback state and already-selected Lua values, never a
-- second bid or a request to execute a previously previewed opportunity.
function M.ObserveRoam(bot,phase,score,selected,offer,owner,context)
    local cfg=J.Customize
    if not cfg or not cfg.TraceEngineDispatch or not cfg.TraceNativeSideActions
        or not bot.ohaNativeSideLaneHandoff then return end
    local now=DotaTime()
    if now<0 or now>=600 then return end
    local kind=type(offer)=='table' and offer.kind or 'none'
    local evidence=type(offer)=='table' and offer.nativeMoveEvidence~=nil or false
    owner=owner or (selected and 'native' or 'other')
    require(GetScriptDirectory()..'/FunLib/engine_probe').Emit(cfg,bot,'native-side-roam-'..phase..'-'..owner,0.7,
        'bid='..tostring(score or '-'),'selected='..tostring(selected==true),
        'offer='..tostring(kind),'evidence='..tostring(evidence),
        'nativeChase='..tostring(bot.ohaNativeChaseLease~=nil),'midReturn='..tostring(bot.ohaOwnedMidReconnect~=nil),
        'task='..tostring(bot.ohaNativeSideLaneTask and bot.ohaNativeSideLaneTask.kind or 'none'),context or '-')
end

function M.Desire(bot, selectedOffer, source)
    source=source or 'direct'
    local event=source=='lane-preview' and 'native-side-lane-preview' or 'native-side-work-plan'
    local audit=planAudit(bot,event)
    local offer, reason = plan(bot, audit,selectedOffer)
    emitPlan(bot,audit,event,source,offer,reason,selectedOffer)
    if reason then trace(bot, 'yielded', 'laning', reason) end
    if offer then return bid[offer.kind],offer end
end

function M.End(bot, reason)
    local task = bot.ohaNativeSideLaneTask
    if not task then return end
    -- Releasing an acquired approach must also release its own old movement.
    -- A newer order, queued/cast action or native windup remains untouched.
    if task.purpose=='native-reentry' and J.CurrentActionSubmission(bot)==task.order
        and moving(bot:GetCurrentActionType()) and bot:NumQueuedActions()==0
        and not J.CanNotUseAction(bot,false,true) and not J.IsAttacking(bot)
        and not bot:HasModifier('modifier_teleporting') then
        J.CancelOwnedAction(bot,task.order)
    end
    bot.ohaNativeSideLaneTask = nil
    if task.dragPending and bot.ohaCreepDragOrder == task.order then
        bot.ohaCreepDrag, bot.ohaCreepDragOrder, bot.ohaCreepDragExpires = nil, nil, nil
    end
    bot.ohaNativeSideLaneRearmAt = DotaTime() + bot:GetSecondsPerAttack()
    trace(bot, 'release', task.kind, reason, task.order, task.point, nil, task.target)
end

function M.Think(bot, selectedOffer)
    if bot:GetActiveMode() ~= BOT_MODE_ROAM then
        M.ObserveRoam(bot,'wrong-mode',nil,true,selectedOffer)
        return
    end
    local cfg=J.Customize
    local observePicker=cfg and cfg.TraceEngineDispatch and cfg.TraceLaneShotTiming==true
    if observePicker then
        require(GetScriptDirectory()..'/FunLib/lane_shot_timing').Poll(cfg,bot)
    end
    local probe=planAudit(bot,'native-side-think-plan')
    local audit=probe or {}
    local action, reason = plan(bot,audit,selectedOffer,observePicker)
    emitPlan(bot,probe,'native-side-think-plan','roam-think',action,reason,selectedOffer)
    local task = bot.ohaNativeSideLaneTask
    if not action then M.End(bot, reason or audit.stop or 'priority'); return end
    if action.keep then return end
    if action.finish then
        if action.finish ~= 'arrived' and action.finish ~= 'attack-released' and task then
            local current = bot:GetCurrentActionType()
            if (task.point and moving(current))
                or ((task.attackAt or task.dragPending) and current == BOT_ACTION_TYPE_ATTACK
                    and bot:GetAttackTarget() == task.target) then
                J.CancelOwnedAction(bot, taskReceipt(bot,task))
            end
        end
        M.End(bot, action.finish)
        return
    end

    local now = DotaTime()
    local replan = task and (task.kind == 'rejoin' and action.kind == 'rejoin'
        or task.kind=='stage' and action.kind=='stage' and task.purpose=='native-reentry'
            and action.purpose==task.purpose and action.target==task.target)
    local order, point, attackAt, deadline, dragPending
    if action.kind == 'drag' then
        local before = J.CurrentActionSubmission(bot)
        point = bot.ohaCreepDrag
        J.RunSideLaneCreepDrag(bot, action.enemies, action.tower, action.follow, 'native-side')
        order = J.CurrentActionSubmission(bot)
        if order == before or not order or order.source ~= 'creep-drag' then
            M.End(bot, 'drag-ended')
            return
        end
        dragPending = order == bot.ohaCreepDragOrder
        deadline = dragPending and bot.ohaCreepDragExpires or nil
    elseif action.kind=='shot' then
        order=J.IssueLaningAttack(bot,action.target,true)
        if order then
            attackAt=bot.ohaLaningAttackPreviousShot
            deadline=now+math.max(0,bot.ohaLaningAttackUntil-GameTime())
        end
    elseif action.point then
        point = action.point
        local method='Action_MoveToLocation'
        if not task and action.kind=='stage' and J.Customize and J.Customize.TestSideLanePreciseResourceMove==true
            and DotaTime()<600 then
            local before=J.CurrentActionSubmission(bot)
            local precision
            method,precision=J.GetLaneResourcePrecisionMethod(bot,point)
            if precision then
                -- A corridor certificate is geometry, not a new work/risk
                -- permission. Observe the original planner again before issuing.
                local fresh=plan(bot,nil,action)
                if J.CurrentActionSubmission(bot)~=before or bot:GetActiveMode()~=BOT_MODE_ROAM
                    or DotaTime()>=600 or not fresh or fresh.finish or fresh.keep
                    or fresh.kind~=action.kind or fresh.target~=action.target
                    or fresh.purpose~=action.purpose or fresh.resourceTower~=action.resourceTower
                    or not samePoint(fresh.point,point) then return end
                now=DotaTime()
            end
        end
        order = J.IssueOwnedAction(bot, 'native-side-' .. action.kind, method, point)
        if action.releasedMoveEvidence then deadline=action.releasedMoveEvidence.expires end
    else
        attackAt = bot:GetLastAttackTime()
        local _, release = J.GetAttackProDelayTime(bot, action.target)
        order = J.IssueOwnedAction(bot, 'native-side-trade', 'Action_AttackUnit', action.target, true)
        deadline = now + release + 0.15
    end
    if not order then
        if replan and moving(bot:GetCurrentActionType()) then J.CancelOwnedAction(bot, taskReceipt(bot,task)) end
        if action.kind=='shot' and task and (task.kind=='stage' or task.kind=='rejoin')
            and moving(bot:GetCurrentActionType()) then J.CancelOwnedAction(bot,taskReceipt(bot,task)) end
        M.End(bot, 'order-rejected')
        return
    end
    if action.kind=='shot' and task and (task.kind=='stage' or task.kind=='rejoin') then
        trace(bot,'release',task.kind,'shot-takeover',task.order,task.point,nil,task.target)
    end
    if task and task.dragPending and action.kind ~= 'drag' then M.End(bot, 'safer-task') end
    if (action.recovered or action.recoveryTrip) and not (replan and task.recoveryReturn) then
        bot.ohaSideLaneReturnUntil = now + 50
    end
    if action.recoveryTrip and bot.ohaSideRecoveryTransit==action.recoveryTrip then
        bot.ohaSideRecoveryTransit=nil
    end
    if not deadline then
        deadline = now + (action.legSeconds or math.min(14,
            GetUnitToLocationDistance(bot, point) / math.max(1, bot:GetCurrentMovementSpeed()) + 0.8))
    end
    if replan then
        -- Only arrival plus a newly acquired safe leg creates a new leg lease.
        -- Ordinary retargeting of an unfinished leg retains its old deadline.
        deadline = action.nextReturnLeg and math.min(deadline,task.returnDeadline)
            or task.purpose=='native-reentry' and task.expires or math.min(deadline, task.expires)
    end
    local recoveryReturn=action.recoveryReturn or replan and task.recoveryReturn
        or action.recovered==true and now>=40 and now<600
    local returnDeadline=replan and task.returnDeadline or recoveryReturn and bot.ohaSideLaneReturnUntil
    if action.nextReturnLeg then
        trace(bot,'release','rejoin','next-qualified-leg',task.order,task.point)
    end
    bot.ohaNativeSideLaneTask = {kind=action.kind, lane=bot:GetAssignedLane(), point=point, target=action.target,
        order=order, createdAt=now, expires=deadline, arrivalRadius=action.kind=='rejoin' and arrival or nil,
        attackAt=attackAt, dragPending=dragPending,
        avoidControl=action.avoidControl, returnGoal=action.returnGoal}
    bot.ohaNativeSideLaneTask.recoveryReturn=recoveryReturn or nil
    bot.ohaNativeSideLaneTask.returnDeadline=recoveryReturn and returnDeadline or nil
    bot.ohaNativeSideLaneTask.purpose, bot.ohaNativeSideLaneTask.resourceTower = action.purpose, action.resourceTower
    local detail=order.method..(action.purpose and ' purpose='..action.purpose or '')
    if action.recoveryTrip then
        detail=detail..' recoveryFrom='..tostring(action.recoveryTrip.started)
            ..' departure='..tostring(action.recoveryTrip.departure)
    end
    if action.nextReturnLeg then
        detail=detail..' nextLeg=true returnDeadline='..tostring(returnDeadline)
    end
    trace(bot, 'order', action.kind, detail, order, point, replan, action.target)
end

return M
