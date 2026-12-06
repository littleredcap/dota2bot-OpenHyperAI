-- A body reset is explicit work, not the absence of a last-hit permission.
-- Only visible, locally checked legs are offered; native Retreat owns an
-- emergency when this module cannot qualify such a leg.
local M={}

local function finite(v)return type(v)=='number' and v==v and math.abs(v)<math.huge end

-- These actual temporary bodies already have complete special handling in
-- the original modes. HP/MP regeneration cannot restore their normal life.
-- Do not confuse them with recoverable Grave/False Promise protection.
function M.HasTemporaryBody(bot)
    return bot:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
        or bot:HasModifier('modifier_item_helm_of_the_undying_active')
        or bot:HasModifier('modifier_dazzle_nothl_projection_soul_clone')
end

local function healing(bot)
    return bot:HasModifier('modifier_tango_heal') or bot:HasModifier('modifier_flask_healing')
        or bot:HasModifier('modifier_bottle_regeneration')
end

local function floor(range)return range<310 and .52 or .65 end
local function fragile(bot)
    return bot:HasModifier('modifier_flask_healing') or bot:HasModifier('modifier_bottle_regeneration')
end

-- A low body may still walk to an ordinary creep through an actually safe
-- segment. This is not permission for the default navigator/combat expert:
-- the full qualifier must prove zero damage/control at every path sample.
function M.LocalContact(J,E,bot,purpose)
    if purpose~='lane-transit' and purpose~='lane-last-hit' then return false end
    if M.HasTemporaryBody(bot) then return false end
    if not J.Customize or J.Customize.UnifiedSideLaneController~=true
        or type(E.GetBot)~='function' or E.GetBot()~=bot then return false end
    local clock,lane=E.DotaTime(),bot:GetAssignedLane()
    if clock<0 or clock>=900 or lane~=E.LANE_TOP and lane~=E.LANE_BOT or not J.IsInLaningPhase(bot)
        or bot.ohaUnifiedSideLane and bot.ohaUnifiedSideLane.recoveryGoal then return false end
    local hp,mp,range=J.GetHP(bot),J.GetMP(bot),bot:GetAttackRange()
    if not finite(hp) or not finite(mp) or not finite(range)
        or hp<.30 or hp<.50 and mp<.25 then return false end
    local protectHeal=fragile(bot) and not M.BodyReady(hp,mp)
    return protectHeal or purpose=='lane-transit' and hp<floor(range)
end

-- One completion predicate for the held reset and an ordinary departure.
-- Leaving with no accepted reset keeps the legacy return policy unchanged.
function M.BodyReady(hp,mp)
    return finite(hp) and finite(mp) and hp>=.80 and mp>=.70
end

function M.AllowsDeparture(J,bot,state)
    if M.HasTemporaryBody(bot) then return true end
    local goal=state and state.recoveryGoal
    if not goal or goal.actor~=bot or goal.lane~=bot:GetAssignedLane() then return true end
    return M.BodyReady(J.GetHP(bot),J.GetMP(bot))
end

function M.IsTravelCast(method,ability)
    if not (method:find('UseAbilityOnLocation',1,true) or method:find('UseAbilityOnEntity',1,true))
        or not ability or type(ability.GetName)~='function' then return false end
    local name=ability:GetName()
    return name=='item_tpscroll' or name=='item_travel_boots' or name=='item_travel_boots_2'
        or name=='furion_teleportation'
end

-- Called at the actual own-bot action boundary after a fresh observation.
-- A trip into the home fountain remains available during unfinished recovery;
-- a stale ordinary return or hero teleport cannot carry that goal out to lane.
function M.AllowsTravel(J,E,bot,state,method,target)
    if M.AllowsDeparture(J,bot,state) then return true end
    local point=target
    if method:find('UseAbilityOnEntity',1,true) then
        if not target or type(target.CanBeSeen)~='function' or not target:CanBeSeen()
            or type(target.GetLocation)~='function' then return false end
        point=target:GetLocation()
    end
    if not point or not finite(point.x) or not finite(point.y) then return false end
    local home=J.GetTeamFountain()
    return home~=nil and J.GetLocationToLocationDistance(point,home)<=1000
end

function M.Release(state,reason,clock)
    if state.recoveryGoal then
        state.recoveryReleased={reason=reason,clock=clock,startedAt=state.recoveryGoal.startedAt}
        state.recoveryGoal=nil
    end
end

-- A home reset belongs to the actor, not its latest navigation substep.
-- Called only from the own-controller observation/selected executor. Unknown
-- body readings cannot complete it, and proposal evaluation cannot acquire it.
function M.RefreshGoal(J,E,bot,state,inScope)
    local goal=state.recoveryGoal
    if not goal then return end
    local reason
    if M.HasTemporaryBody(bot) then reason='temporary-body-expert'
    elseif not inScope or goal.actor~=bot or goal.lane~=bot:GetAssignedLane() then reason='scope-ended'
    elseif not bot:IsAlive() then reason='actor-unavailable'
    else
        local hp,mp=J.GetHP(bot),J.GetMP(bot)
        if M.BodyReady(hp,mp) then reason='body-ready' end
    end
    if reason then M.Release(state,reason,E.DotaTime()) end
end

function M.Accept(J,E,bot,state,proposal,receipt)
    if M.HasTemporaryBody(bot) then return end
    if not proposal or proposal.recoveryHome~=true then return end
    local native=proposal.action=='native' and bot:GetActiveMode()==proposal.mode
    if not native and not receipt then return end
    if not state.recoveryGoal then
        state.recoveryGoal={actor=bot,lane=bot:GetAssignedLane(),startedAt=E.DotaTime(),
            acceptedBy=native and 'native-selection' or 'lua-submission',receipt=receipt}
    end
end

local function homeIntent(E,point)
    return {action=point and 'move' or 'native',point=point,routeKnown=point~=nil,
        mode=not point and E.BOT_MODE_RETREAT or nil,bid=not point and 1.0 or nil,
        recoveryKey='home',recoveryHome=true,
        reason=point and 'qualified-body-reset' or 'body-reset-route-unavailable'}
end

local function qualifyRoute(J,E,bot,s,point,zeroExposure)
    local speed=bot:GetCurrentMovementSpeed()
    if not point or not finite(speed) or speed<=0 then return end
    local travel=E.GetUnitToLocationDistance(bot,point)
    if travel<=30 then return end
    local horizon=math.max(1.6,travel/speed+0.8)
    if not J.GetLaneOngoingEffectCoverage or not J.AllowsLaneResourceEffectAdmission then return end
    local effects=J.GetLaneOngoingEffectCoverage(bot)
    if not J.AllowsLaneResourceEffectAdmission(effects,s.clock) then return end
    local projectile=J.GetCreepAttackProjectileWillRealDamage(bot,horizon,true)
    if not finite(projectile) then return end
    local ids={}
    for _,enemy in ipairs(s.enemies)do ids[enemy:GetPlayerID()]=true end
    -- Preserve the existing unknown-effect veto instead of treating it as zero.
    if bot:HasModifier('modifier_warlock_fatal_bonds') or bot:HasModifier('modifier_sniper_shrapnel_slow')
        or bot:HasModifier('modifier_warlock_shadow_word') and bot:WasRecentlyDamagedByAnyHero(2) then return end
    for _,f in ipairs({0,.25,.5,.75,1})do
        local at=f==0 and s.origin or f==1 and point or E.Vector(
            s.origin.x+(point.x-s.origin.x)*f,s.origin.y+(point.y-s.origin.y)*f,
            (s.origin.z or 0)+((point.z or 0)-(s.origin.z or 0))*f)
        if not E.IsLocationVisible(at) or not E.IsLocationPassable(at) then return end
        for _,tower in ipairs(s.enemyTowers or {})do
            if E.GetUnitToLocationDistance(tower,at)<=tower:GetAttackRange()+80 then return end
        end
        for _,id in ipairs(J.GetLastSeenEnemiesNearLoc(at,850))do if not ids[id] then return end end
        local damage,control=J.GetVisibleThreatAt(bot,s.enemies,at,horizon,true)
        local nonhero=J.GetSideSupportNonHeroDamage(bot,at,horizon)
        if not finite(damage) or not finite(nonhero) or control~=false
            or zeroExposure and damage+nonhero+projectile~=0
            or damage+nonhero+projectile>=s.health*.24 then return end
    end
    return point
end

function M.Route(J,E,bot,s,goal,state,key)
    local speed=bot:GetCurrentMovementSpeed()
    if not goal or not finite(speed) or speed<=0 then return end
    local gap=E.GetUnitToLocationDistance(bot,goal)
    local point=gap>speed*1.7 and J.VectorTowards(s.origin,goal,speed*1.7) or goal
    local old=state and state.execution
    local prior=state and state.work and state.work.decision.proposal
    if key and prior and prior.recoveryKey==key and old and old.point
        and old.receipt==J.CurrentActionSubmission(bot)
        and E.GetUnitToLocationDistance(bot,old.point)>30 then point=old.point end
    return qualifyRoute(J,E,bot,s,point,false)
end

-- Geometry comes from the normal return planner. Low-body permission comes
-- from this independent, exact-endpoint, zero-exposure qualification only.
function M.LocalReturn(J,E,bot,s,point)
    if not s.localRecovery or not M.LocalContact(J,E,bot,'lane-transit') then return end
    local speed=bot:GetCurrentMovementSpeed()
    if not finite(speed) or E.GetUnitToLocationDistance(bot,point)>speed*1.7+1 then return end
    return qualifyRoute(J,E,bot,s,point,true)
end

-- Both ordinary item consideration and the selected lane executor use the
-- same stationary Tango admission. Taking damage does not break Tango; a
-- reachable tree needs no walking-risk veto or low-body approach threshold.
-- This function never moves, acquires a reset or releases an accepted one.
local function treeItemRange(J,bot,item)
    if not item or item:IsNull() then return end
    local name=item:GetName()
    if name~='item_tango' and name~='item_tango_single' then return end
    if M.HasTemporaryBody(bot) or healing(bot) or bot:HasModifier('modifier_juggernaut_healing_ward_heal')
        or bot:HasModifier('modifier_teleporting') or bot:IsChanneling() or bot:IsUsingAbility()
        or bot:IsCastingAbility() or bot:NumQueuedActions()~=0
        or J.HasPendingLaningLastHit(bot) or J.IsFinishingLaningAttack(bot,bot:GetAttackTarget())
        or not item:IsFullyCastable() or item:GetCurrentCharges()<=0 then return end
    local health,maximum,range=bot:GetHealth(),bot:GetMaxHealth(),item:GetCastRange()
    if not finite(health) or not finite(maximum) or not finite(range) or range<=0
        or maximum-health<(name=='item_tango' and 200 or 160) then return end
    return range
end

function M.TreeItem(J,E,bot,item)
    local range=treeItemRange(J,bot,item)
    if not range then return end
    local nearest,distance=nil,math.huge
    for _,tree in ipairs(bot:GetNearbyTrees(math.min(range,800)))do
        local at=E.GetTreeLocation(tree)
        local gap=E.GetUnitToLocationDistance(bot,at)
        if E.IsLocationVisible(at) and finite(gap) and gap<=range and gap<distance then
            nearest,distance=tree,gap
        end
    end
    if nearest then return {action='tree',item=item,tree=nearest,reason='available-lane-healing'} end
end

function M.Plan(J,E,bot,s,state)
    if M.HasTemporaryBody(bot) then return end
    local hp,mp=J.GetHP(bot),J.GetMP(bot)
    local home=state and state.recoveryGoal~=nil
    if not finite(hp) or not finite(mp) then
        if home then return homeIntent(E) end
        return
    end
    if M.BodyReady(hp,mp) then home=false end
    -- Look for a zero-travel heal before considering a reset or any tree
    -- approach. A farther tree returned first by the API cannot hide it.
    for slot=0,5 do
        local p=M.TreeItem(J,E,bot,bot:GetItemInSlot(slot))
        if p then return p end
    end
    local contactFloor=floor(bot:GetAttackRange())
    if not home and hp>=contactFloor then return end
    -- An item modifier is not completion of the accepted body's HP/MP goal.
    -- In particular Tango cannot hand a mana-deficient reset back to Lane.
    if not home and healing(bot) then return end

    -- Preserve tree-item functionality formerly hidden inside Roam. The item
    -- is cast only in range; walking to it is an ordinary requalified leg.
    if not home and not bot:WasRecentlyDamagedByAnyHero(2) then
        for slot=0,5 do
            local item=bot:GetItemInSlot(slot)
            local range=treeItemRange(J,bot,item)
            if range then
                for _,tree in ipairs(bot:GetNearbyTrees(800))do
                    local at=E.GetTreeLocation(tree)
                    local gap=E.GetUnitToLocationDistance(bot,at)
                    if E.IsLocationVisible(at) and gap>range then
                        local contact=J.VectorTowards(s.origin,at,gap-range+25)
                        local point=M.Route(J,E,bot,s,contact,state,tree)
                        if point then return {action='move',point=point,routeKnown=true,recoveryKey=tree,reason='qualified-healing-contact'} end
                    end
                end
            end
        end
    end
    -- Merely failing an approach health floor is not a reason for another
    -- fountain round trip. Preserve the old critical-reset boundary; safe
    -- in-place resources are decided by their actual damage/control budget.
    if not home and hp>=.30 and not (hp<.50 and mp<.25) then return end
    local point=M.Route(J,E,bot,s,J.GetTeamFountain(),state,'home')
    return homeIntent(E,point)
end

-- This is the complete ordinary successor while a local body cannot yet
-- qualify normal contact. It is offered only after actual in-place resources
-- and short producer reservations, before native Lane/combat/camp fallback.
-- A local constraint is observed afresh, not an accepted fountain goal.
function M.Local(J,E,bot,s,state)
    if M.HasTemporaryBody(bot) then return end
    local hp,mp,range=J.GetHP(bot),J.GetMP(bot),bot:GetAttackRange()
    if not finite(hp) or not finite(mp) or not finite(range) then
        s.localRecovery=true
        return {action='native',mode=E.BOT_MODE_RETREAT,bid=1.0,recoveryLocal=true,reason='local-body-unknown'}
    end
    local contactFloor=floor(range)
    local protectHeal=fragile(bot) and not M.BodyReady(hp,mp)
    if hp>=contactFloor and not protectHeal then return end
    s.localRecovery=true
    local regen=type(bot.GetHealthRegen)=='function' and bot:GetHealthRegen() or nil
    local need=math.max(0,contactFloor*s.maxHealth-s.health)
    local localSeconds=finite(regen) and regen>0 and need/regen or need==0 and 0 or math.huge
    local distance,speed=bot:DistanceFromFountain(),bot:GetCurrentMovementSpeed()
    local homeSeconds=finite(distance) and distance>=0 and finite(speed) and speed>0 and 2*distance/speed or nil
    s.localRecoverySeconds,s.walkRecoverySeconds=localSeconds,homeSeconds

    local known=finite(regen) and regen>=0 and finite(s.harm) and s.control==false
        and s.harm<=regen*1.6 and (not protectHeal or s.harm==0)
    local effects=J.GetLaneOngoingEffectCoverage and J.GetLaneOngoingEffectCoverage(bot)
    known=known and effects and effects.kind~='ownership-unknown'
        and J.AllowsLaneResourceEffectAdmission and J.AllowsLaneResourceEffectAdmission(effects,s.clock)
    if bot:HasModifier('modifier_warlock_fatal_bonds') or bot:HasModifier('modifier_sniper_shrapnel_slow')
        or bot:HasModifier('modifier_warlock_shadow_word') and bot:WasRecentlyDamagedByAnyHero(2) then known=false end
    local ids={}
    for _,enemy in ipairs(s.enemies)do ids[enemy:GetPlayerID()]=true end
    for _,id in ipairs(J.GetLastSeenEnemiesNearLoc(s.origin,850))do if not ids[id] then known=false end end
    if not known then
        local goal=J.GetSideLaneYieldPoint(bot,s.enemies,s.enemyTower,true)
        local point=goal and M.Route(J,E,bot,s,goal,state,'local-exit')
        if point then return {action='move',point=point,routeKnown=true,recoveryKey='local-exit',
            recoveryLocal=true,reason='qualified-local-recovery-exit'} end
        return {action='native',mode=E.BOT_MODE_RETREAT,bid=1.0,recoveryLocal=true,reason='local-recovery-position-unavailable'}
    end
    -- Compare real recovery rate to even a pure walking round trip. A slow
    -- passive hold cannot become unlimited waiting; existing usable healing
    -- contact still wins this fallback, as do qualified immediate resources.
    if not finite(localSeconds) or homeSeconds and localSeconds>homeSeconds then
        local p=homeIntent(E,M.Route(J,E,bot,s,J.GetTeamFountain(),state,'home'))
        p.reason=p.point and 'local-recovery-slower-than-home' or 'local-recovery-home-route-unavailable'
        return p
    end
    local hold=state and state.localHold
    if hold and hold.failed and hold.receipt==s.submission then
        return {action='native',mode=E.BOT_MODE_RETREAT,bid=1.0,recoveryLocal=true,
            localPositionQualified=true,reason='local-hold-drift-unresolved'}
    end
    return {action='wait',recoveryLocal=true,localPositionQualified=true,reason='qualified-local-body-recovery'}
end

return M
