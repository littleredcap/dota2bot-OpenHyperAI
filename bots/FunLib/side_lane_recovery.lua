-- A body reset is explicit work, not the absence of a last-hit permission.
-- Only visible, locally checked legs are offered; native Retreat owns an
-- emergency when this module cannot qualify such a leg.
local M={}

local function finite(v)return type(v)=='number' and v==v and math.abs(v)<math.huge end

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
    if not finite(hp) or not finite(mp) then return end
    local home=state and state.work and state.work.decision.proposal
        and state.work.decision.proposal.recoveryHome==true
    if hp>=.80 and mp>=.70 then home=false end
    local floor=bot:GetAttackRange()<310 and .52 or .65
    if not home and hp>=floor then return end
    if bot:HasModifier('modifier_tango_heal') or bot:HasModifier('modifier_flask_healing')
        or bot:HasModifier('modifier_bottle_regeneration') then return end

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
    if point then return {action='move',point=point,routeKnown=true,recoveryKey='home',recoveryHome=true,reason='qualified-body-reset'} end
    return {action='native',mode=E.BOT_MODE_RETREAT,bid=1.0,reason='body-reset-route-unavailable'}
end

return M
