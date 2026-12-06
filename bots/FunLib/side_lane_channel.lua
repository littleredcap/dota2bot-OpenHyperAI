-- A stationary channel is real work, but its protection must still observe
-- survival. This module only qualifies a current channel and a shorter safe
-- route; cancellation belongs exclusively to the selected lane executor.
local Recovery=require(GetScriptDirectory()..'/FunLib/side_lane_recovery')
local RoutePolicy=require(GetScriptDirectory()..'/FunLib/channel_reposition')
local M={}
local function finite(n)return type(n)=='number'and n==n and math.abs(n)<math.huge end

function M.Observe(bot,queued)
    if not bot:IsChanneling() or queued~=0 or bot:IsCastingAbility()
        or bot:HasModifier('modifier_teleporting') then return end
    -- CanNotUseAction includes channeling itself. Independently retain every
    -- non-channel movement obstruction instead of treating that aggregate as
    -- either blanket permission or an unbreakable channel lease.
    for _,method in ipairs({'IsRooted','IsStunned','IsNightmared','IsInvulnerable'})do
        if type(bot[method])~='function'or bot[method](bot) then return end
    end
    for _,modifier in ipairs({'modifier_ringmaster_the_box_buff','modifier_item_forcestaff_active',
        'modifier_phantom_lancer_phantom_edge_boost','modifier_tinker_rearm'})do
        if bot:HasModifier(modifier)then return end
    end
    if type(bot.GetCurrentActiveAbility)~='function'then return end
    local ability=bot:GetCurrentActiveAbility()
    if not ability or type(ability.GetName)~='function'
        or type(ability.IsNull)=='function'and ability:IsNull()
        or Recovery.IsTravelCast('Action_UseAbilityOnLocation',ability)then return end
    return ability
end

function M.Exit(J,E,bot,s)
    local channel=s.commitment and s.commitment.channel
    s.channelRoute=s.mustEscape and 'no-qualified-route'or 'not-imminent'
    if not channel or not s.mustEscape or not finite(s.harm)or not finite(s.health)
        or s.health<=0 or #s.enemies==0 then return end
    local home=J.GetTeamFountain()
    if not home or type(E.GetHeightLevel)~='function'then return end
    local base=J.VectorTowards(s.origin,home,340)
    local dx,dy=base.x-s.origin.x,base.y-s.origin.y
    local candidates={base,
        E.Vector(s.origin.x+dx*.82-dy*.58,s.origin.y+dy*.82+dx*.58,s.origin.z or 0),
        E.Vector(s.origin.x+dx*.82+dy*.58,s.origin.y+dy*.82-dx*.58,s.origin.z or 0)}
    local known={};for _,enemy in ipairs(s.enemies)do known[enemy:GetPlayerID()]=true end
    local chosen,score
    for _,point in ipairs(candidates)do
        local route={visible=true,passable=true,damage=0,enemyGain=math.huge,crossGain=math.huge}
        local speed=bot:GetCurrentMovementSpeed()
        if not finite(speed)or speed<=0 then return end
        local travel=E.GetUnitToLocationDistance(bot,point)
        if finite(travel)and travel>30 then
            for _,f in ipairs({.25,.5,.75,1})do
                local at=f==1 and point or E.Vector(s.origin.x+(point.x-s.origin.x)*f,
                    s.origin.y+(point.y-s.origin.y)*f,s.origin.z or 0)
                route.visible=route.visible and E.IsLocationVisible(at)
                route.passable=route.passable and E.IsLocationPassable(at)
                    and E.GetHeightLevel(at)==E.GetHeightLevel(s.origin)
                for _,id in ipairs(J.GetLastSeenEnemiesNearLoc(at,850))do
                    if not known[id]then route.unknown=true end
                end
                for _,tower in ipairs(s.enemyTowers or {})do
                    if E.GetUnitToLocationDistance(tower,at)<=tower:GetAttackRange()+80 then route.unknown=true end
                end
                local horizon=math.max(.3,travel*f/speed+.3)
                local damage,control=J.GetVisibleThreatAt(bot,s.enemies,at,horizon,true)
                local nonhero=J.GetSideSupportNonHeroDamage(bot,at,horizon)
                local projectile=J.GetCreepAttackProjectileWillRealDamage(bot,horizon,true)
                if not finite(damage)or not finite(nonhero)or not finite(projectile)then
                    route.unknown=true
                else route.damage=math.max(route.damage,damage+nonhero+projectile)end
                route.control=route.control or control
                for _,enemy in ipairs(s.enemies)do
                    local gain=E.GetUnitToLocationDistance(enemy,at)-E.GetUnitToUnitDistance(enemy,bot)
                    if f==1 then route.enemyGain=math.min(route.enemyGain,gain)
                    else route.crossGain=math.min(route.crossGain,gain)end
                end
            end
            -- Use the existing stationary-channel route budget, including
            -- visible corridor, no new control, improved enemy spacing and
            -- strictly lower damage. Unknown effects cannot become zero.
            local effects=J.GetLaneOngoingEffectCoverage and J.GetLaneOngoingEffectCoverage(bot)
            if not J.AllowsLaneResourceEffectAdmission
                or not J.AllowsLaneResourceEffectAdmission(effects,s.clock)
                or bot:HasModifier('modifier_warlock_fatal_bonds')
                or bot:HasModifier('modifier_sniper_shrapnel_slow')then route.unknown=true end
            if RoutePolicy.SafeRoute(route,s.harm,s.health)and (not score or route.damage<score)then
                chosen,score=point,route.damage
            end
        end
    end
    if chosen then s.channelRoute='qualified-lower-risk-corridor'end
    return chosen
end
return M
