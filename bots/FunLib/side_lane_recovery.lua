-- A body reset is explicit work, not the absence of a last-hit permission.
-- Only visible, locally checked legs are offered; native Retreat owns an
-- emergency when this module cannot qualify such a leg.
local M={}

local function finite(v)return type(v)=='number' and v==v and math.abs(v)<math.huge end

local function healing(bot)
    return bot:HasModifier('modifier_tango_heal') or bot:HasModifier('modifier_flask_healing')
        or bot:HasModifier('modifier_bottle_regeneration')
end

-- One completion predicate for the held reset and an ordinary departure.
-- Leaving with no accepted reset keeps the legacy return policy unchanged.
function M.BodyReady(hp,mp)
    return finite(hp) and finite(mp) and hp>=.80 and mp>=.70
end

function M.AllowsDeparture(J,bot,state)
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
    if not inScope or goal.actor~=bot or goal.lane~=bot:GetAssignedLane() then reason='scope-ended'
    elseif not bot:IsAlive() then reason='actor-unavailable'
    elseif healing(bot) then reason='local-healing-active'
    else
        local hp,mp=J.GetHP(bot),J.GetMP(bot)
        if M.BodyReady(hp,mp) then reason='body-ready' end
    end
    if reason then M.Release(state,reason,E.DotaTime()) end
end

function M.Accept(J,E,bot,state,proposal,receipt)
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

function M.Route(J,E,bot,s,goal,state,key)
    local speed=bot:GetCurrentMovementSpeed()
    if not goal or not finite(speed) or speed<=0 then return end
    local gap=E.GetUnitToLocationDistance(bot,goal)
    local point=gap>speed*1.7 and J.VectorTowards(s.origin,goal,speed*1.7) or goal
    local old=state and state.execution
    local prior=state and state.work and state.work.decision.proposal
    if key and prior and prior.recoveryKey==key and old and old.point
        and old.receipt==J.CurrentActionSubmission(bot)
        and E.GetUnitToLocationDistance(bot,old.point)>30 then
        -- Recheck the original leg below. Moving the endpoint forward each
        -- frame would replace an actually progressing movement continuously.
        point=old.point
    end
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
        if not finite(damage) or not finite(nonhero) or control or damage+nonhero+projectile>=s.health*.24 then return end
    end
    return point
end

function M.Plan(J,E,bot,s,state)
    local hp,mp=J.GetHP(bot),J.GetMP(bot)
    local home=state and state.recoveryGoal~=nil
    if not finite(hp) or not finite(mp) then
        if home then return homeIntent(E) end
        return
    end
    if M.BodyReady(hp,mp) then home=false end
    local floor=bot:GetAttackRange()<310 and .52 or .65
    if not home and hp>=floor then return end
    if healing(bot) then return end

    -- Preserve tree-item functionality formerly hidden inside Roam. The item
    -- is cast only in range; walking to it is an ordinary requalified leg.
    if not home and not bot:WasRecentlyDamagedByAnyHero(2) then
        for slot=0,5 do
            local item=bot:GetItemInSlot(slot)
            if item and not item:IsNull() and (item:GetName()=='item_tango' or item:GetName()=='item_tango_single')
                and item:GetCurrentCharges()>0 and item:IsFullyCastable() then
                local range=item:GetCastRange()
                if finite(range) and range>0 then
                    for _,tree in ipairs(bot:GetNearbyTrees(800))do
                        local at=E.GetTreeLocation(tree)
                        local gap=E.GetUnitToLocationDistance(bot,at)
                        if E.IsLocationVisible(at) then
                            if gap<=range then return {action='tree',item=item,tree=tree,reason='available-lane-healing'} end
                            local contact=J.VectorTowards(s.origin,at,gap-range+25)
                            local point=M.Route(J,E,bot,s,contact,state,tree)
                            if point then return {action='move',point=point,routeKnown=true,recoveryKey=tree,reason='qualified-healing-contact'} end
                        end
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

return M
