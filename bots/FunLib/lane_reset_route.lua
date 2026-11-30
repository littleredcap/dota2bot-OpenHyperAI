local M = {}

-- This only offers an alternative to one legacy pursuit/reset scroll.
-- It must never guess about unseen ground or replace emergency escape.
function M.Find(J, policy, bot, visible, passable, distance)
    if not J.IsInLaningPhase(bot) or J.GetHP(bot) <= 0.35 or bot:IsRooted()
        or bot:HasModifier('modifier_bloodseeker_rupture') then return nil, 'emergency-or-out-of-scope' end
    -- These hazards are not included in the sampled hero-reach estimate.
    if J.IsStunProjectileIncoming(bot, 3400, bot:IsMagicImmune())
        or bot:HasModifier('modifier_sniper_shrapnel_slow')
        or bot:HasModifier('modifier_ice_blast')
        or bot:HasModifier('modifier_warlock_golem_permanent_immolation_debuff')
        or bot:HasModifier('modifier_sniper_assassinate')
        or bot:HasModifier('modifier_item_urn_damage')
        or bot:HasModifier('modifier_dragon_knight_corrosive_breath_dot') then
        return nil, 'committed-hazard'
    end
    local origin = bot:GetLocation()
    local speed = bot:GetCurrentMovementSpeed()
    if speed < 180 then return nil, 'movement-uncertain' end
    local health = bot:GetHealth()
    local best, bestRisk, bestGap
    for _, tower in ipairs(bot:GetNearbyTowers(1000, false)) do
        if J.IsValidBuilding(tower) and tower:GetHealth() > tower:GetMaxHealth() * 0.35 then
            local point = J.AdjustLocationWithOffsetTowardsFountain(tower:GetLocation(), 320)
            local gap = distance(origin, point)
            if gap >= 160 and gap / speed <= 2.3 and visible(point) and passable(point)
                and #J.GetLastSeenEnemiesNearLoc(point, 850) == 0 then
                local damage = J.GetCreepAttackProjectileWillRealDamage(bot, 3.2, true)
                local blocked = false
                -- Sample along actual short walking direction, not just the landing point.
                for i = 0, 4 do
                    local at = i == 4 and point or J.VectorTowards(origin, point, gap * i / 4)
                    if not visible(at) or not passable(at) then blocked = true; break end
                    local harm, control = J.GetVisibleThreatAt(bot, J.GetEnemiesNearLoc(at, 1800), at,
                        i == 4 and 1.0 or math.max(0.5, gap / speed / 4), true, true)
                    if type(harm) ~= 'number' or control ~= false then blocked = true; break end
                    damage = damage + harm
                end
                if not blocked then
                    -- Preserve slack for unmodeled damage and pathing variance.
                    local action = policy.Choose({health = health, immediateEscape = false, options = {
                        walk = {reachable = true, visibleEvidence = true, interruptible = false,
                            damageUpper = damage, margin = health * 0.80, protectedEndpoint = true},
                    }})
                    if action == 'walk' and (not bestRisk or damage < bestRisk or damage == bestRisk and gap < bestGap) then
                        best, bestRisk, bestGap = point, damage, gap
                    end
                end
            end
        end
    end
    if best ~= nil then return best, 'verified-local-exit', bestRisk, bestGap end
    return nil, 'no-verified-local-exit'
end

return M
