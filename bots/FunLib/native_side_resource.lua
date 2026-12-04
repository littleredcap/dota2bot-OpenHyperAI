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

-- Shared, read-only native work observation. Seeing a wave is not a shot.
function M.NativeWork(J,bot,wave,enemies,tower)
    local target,approach,holds,urgent,point=J.GetLaningLastHitTarget(bot,wave,tower,
        J.GetLaningAttackDamage(bot),enemies)
    if holds or target and not approach then return true,'last-hit-window',target,approach,point,urgent==true end
    local deny,reserve=J.GetLaningDenyTarget(bot,bot:GetNearbyLaneCreeps(1200,false),tower,enemies)
    if deny or reserve then return true,'deny-window',target,approach,point,urgent==true end
    return false,'no-native-window',target,approach,point,urgent==true
end

function M.Plan(J, E, bot, lane, enemies, enemyTower, current, audit, urgentOnly)
    if current then
        if not live(J, current.target) then return {kind='stage', finish='resource-gone'} end
        if contact(J,bot,current.target) then
            return {kind='stage', finish='resource-contact'}
        end
        local nativeWork=M.NativeWork(J,bot,bot:GetNearbyLaneCreeps(1200,true),enemies,enemyTower)
        if nativeWork then return {kind='stage',finish='native-work-ready'} end
        local point, reason, resourceWork
        if current.purpose == 'ordinary-setup' or current.purpose == 'pressure-rear' then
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
                J.GetLaningAttackDamage(bot), enemies)
            local available = target == current.target and approach
            if not available and current.purpose == 'tower-shot' then
                local _, eligible = J.GetSideTowerResidentShot(bot, own, {current.target}, enemies, enemyTower)
                available = eligible ~= nil
            elseif not available and current.purpose == 'tower-prepare' then
                available = J.GetTowerRangedPrepareStep(bot, own, {current.target}, enemies, enemyTower) ~= nil
            end
            if not available then return {kind='stage', finish='resource-unavailable'} end
            point, reason = J.GetLaningResourceStep(bot, current.target, enemyTower, enemies, current.point, own)
        end
        if point then
            local candidate=offer(current.point,current.target,current.purpose,current.resourceTower)
            if resourceWork~=nil then candidate.resourceWork=resourceWork end
            return candidate
        end
        return {kind='stage', finish='resource-route-unavailable:' .. (reason or 'unknown')}
    end

    local wave = bot:GetNearbyLaneCreeps(1200, true)
    local nativeWork,nativeReason,target,approach,point,urgent=M.NativeWork(J,bot,wave,enemies,enemyTower)
    if audit then
        audit.resourceNative=nativeReason
        audit.lastHit=target and (approach and 'approach' or 'shot') or 'no-target'
        audit.lastHitUrgent=tostring(urgent)
    end
    if nativeWork then return nil,true end
    -- Native attacks and useful native movement keep their work. Only an idle
    -- native core borrows the existing last-hit/tower position proposals.
    if bot:GetCurrentActionType() ~= E.BOT_ACTION_TYPE_IDLE then return end
    if urgentOnly and not urgent then
        if audit then audit.lastHitStep='not-lethal-on-arrival' end
        return
    end
    if approach and live(J, target) then
        if contact(J,bot,target) then return nil,true end
        local reason
        point, reason = J.GetLaningResourceStep(bot, target, enemyTower, enemies, point)
        if audit then audit.lastHitStep=point and 'candidate' or reason or 'no-reason' end
        if point then
            local candidate=offer(point,target,'last-hit')
            candidate.urgentResource=urgent
            return candidate
        end
    end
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
        if audit then audit.setup=qualified and (rear and 'pressure-rear' or 'candidate')
            or decision and decision.reason or 'no-qualified-point' end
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
