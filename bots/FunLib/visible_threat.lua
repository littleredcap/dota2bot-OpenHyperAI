-- Estimate what a visible opponent can do before a move or channel completes.
local M = {}
local AttackTiming = require(GetScriptDirectory() .. '/FunLib/attack_timing')

local rootEffects = {'root', 'frostbite', 'overgrowth', 'rod_of_atos', 'gungir', 'searing_chains', 'ensnare'}
local silenceEffects = {'silence', 'orchid_malevolence_debuff', 'bloodthorn_debuff', 'ancient_seal', 'waning_rift'}

local function restrictionTime(enemy, effects)
    local longest = 0
    for i = 0, enemy:NumModifiers() - 1 do
        local name = enemy:GetModifierName(i) or ''
        for _, effect in ipairs(effects) do
            if name:find(effect, 1, true) then
                longest = math.max(longest, enemy:GetModifierRemainingDuration(i) or 0)
                break
            end
        end
    end
    -- A status with no identifiable expiry cannot guarantee a safe channel.
    return longest
end

local function travelTime(distance, reach, enemy, rooted)
    if distance <= reach then return 0 end
    return rooted + (distance - reach) / math.max(1, enemy:GetCurrentMovementSpeed())
end

local function visibleManaActivation(enemy)
    if not enemy.GetItemInSlot then return 0 end
    local best = 0
    for slot = 0, 5 do
        local item = enemy:GetItemInSlot(slot)
        if item and not item:IsNull() then
            local name = item:GetName()
            if name == 'item_magic_stick' or name == 'item_magic_wand' then
                -- One activation spends all visible charges. Cooldown remains
                -- unknown; do not ask an opponent item whether it is ready.
                local restore = math.max(0, item:GetCurrentCharges() or 0)
                    * math.max(0, item:GetSpecialValueInt('restore_per_charge') or 0)
                best = math.max(best, restore)
            end
        end
    end
    return best
end

local instantControl = {shadow_shaman_voodoo=true, lion_voodoo=true, shadow_shaman_shackles=true}

function M.IsControl(J, a, allowChannel)
    local name = a:GetName()
    if not allowChannel and name == 'shadow_shaman_shackles' then return false end
    return J.IsStunProjectileSpell(name) or instantControl[name] == true
        or (a:GetSpecialValueFloat('stun_duration') or 0) > 0 or (a:GetSpecialValueFloat('root_duration') or 0) > 0
end

-- Windup shows a spell, not its private target. Report only a plausible
-- visible candidate, and let the caller compare both allied positions.
function M.ControlCue(J, enemy, victim)
    if not enemy:CanBeSeen() or not enemy.IsFacingLocation or not enemy.GetCurrentActiveAbility
        or J.GetFightHardControlRemaining(enemy) > 0.2 or victim:IsMagicImmune() then return nil end
    local point = victim:GetLocation()
    if not enemy:IsFacingLocation(point, 28) then return nil end
    local distance = GetUnitToLocationDistance(enemy, point)
    local winding = enemy:IsCastingAbility() or (enemy:IsUsingAbility() and not enemy:IsChanneling())
    local ability = winding and enemy:GetCurrentActiveAbility()
    if ability and not ability:IsNull() and not ability:IsItem() and M.IsControl(J, ability, true)
        and J.Utils.AbilityBehaviorHasFlag(ability:GetBehavior(), ABILITY_BEHAVIOR_UNIT_TARGET)
        and J.Utils.AbilityBehaviorHasFlag(ability:GetTargetTeam(), ABILITY_TARGET_TEAM_ENEMY or DOTA_UNIT_TARGET_TEAM_ENEMY or 2)
        and distance <= ability:GetCastRange() + 45 then return 'windup' end
    -- A confirmed visible form changes reach, not intent. Only a continuing
    -- forward trajectory through the new reach yields a spacing cue.
    if not enemy.GetAbilityByName or not enemy.GetExtrapolatedLocation or not enemy.HasModifier
        or enemy:IsRooted() or enemy:IsSilenced() or not enemy:HasModifier('modifier_dragon_knight_dragon_form') then return nil end
    local tail = enemy:GetAbilityByName('dragon_knight_dragon_tail')
    if not tail or tail:IsNull() or not tail:IsTrained() or enemy:GetMana() < tail:GetManaCost() then return nil end
    local reach = tail:GetCastRange()
    local soon = J.GetLocationToLocationDistance(enemy:GetExtrapolatedLocation(0.42), point)
    if reach > 240 and distance - soon >= 65 and soon <= reach + 55 then return 'spacing' end
end

local function observed(row, key, value)
    if row then row[key] = value end
    return value
end

local function spellWindow(J, enemy, distance, seconds, rooted, silence, checkInterrupt, immune, burstMana, audit)
    local earliest, physicalSpell, interrupt = math.huge, math.huge, false
    local mana, charge = enemy:GetMana(), nil
    local hasStun = checkInterrupt and (enemy:GetStunDuration(true) > 0 or enemy:IsSilenced())
    if audit then audit.mana, audit.hasStun, audit.spells = mana, hasStun, {} end
    for slot = 0, 8 do
        local spell = enemy:GetAbilityInSlot(slot)
        local row = audit and {slot=slot, present=spell~=nil} or nil
        if row then audit.spells[#audit.spells+1] = row end
        if spell and not observed(row,'null',spell:IsNull()) and observed(row,'trained',spell:IsTrained())
            and not observed(row,'hidden',spell:IsHidden()) and not observed(row,'passive',spell:IsPassive())
            and observed(row,'manaGate',burstMana or mana >= observed(row,'cost',spell:GetManaCost())) then
            local behavior = spell:GetBehavior()
            local unitTarget = J.Utils.AbilityBehaviorHasFlag(behavior, ABILITY_BEHAVIOR_UNIT_TARGET)
            local aimed = J.Utils.AbilityBehaviorHasFlag(behavior, ABILITY_BEHAVIOR_POINT)
            local hostile = J.Utils.AbilityBehaviorHasFlag(spell:GetTargetTeam(), ABILITY_TARGET_TEAM_ENEMY or DOTA_UNIT_TARGET_TEAM_ENEMY or 2)
            local radius = spell:GetAOERadius() or 0
            if row then row.behavior, row.unitTarget, row.aimed, row.hostile, row.radius = behavior, unitTarget, aimed, hostile, radius end
            if hostile or aimed or (not unitTarget and radius > 0) then
                local reach = math.max(0, spell:GetCastRange()) + (unitTarget and not aimed and 0 or radius)
                local cast = math.max(0, spell:GetCastPoint())
                local contact = travelTime(distance, reach, enemy, rooted)
                -- An enemy ability handle cannot report its cooldown. Count a
                -- reachable control if the visible caster can pay for it.
                local ready = math.max(silence, contact)
                if row then row.reach, row.cast, row.contact, row.ready = reach, cast, contact, ready end
                if ready + cast < seconds then
                    local cost = spell:GetManaCost()
                    if mana >= cost then
                        earliest = math.min(earliest, ready)
                        if spell.GetDamageType and spell:GetDamageType() == DAMAGE_TYPE_PHYSICAL then
                            physicalSpell = math.min(physicalSpell, ready)
                        end
                    end
                    if checkInterrupt and (not immune or J.Utils.AbilityBehaviorHasFlag(spell:GetTargetFlags(),
                        ABILITY_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES or 16)) then
                        local name = spell:GetName()
                        local stun = J.IsStunProjectileSpell(name) or hasStun and spell:GetSpecialValueFloat('stun_duration') > 0
                        local otherControl = name == 'shadow_shaman_shackles' or name == 'shadow_shaman_voodoo'
                            or name == 'lion_voodoo' or spell:GetSpecialValueFloat('root_duration') > 0
                        if row then row.name, row.stun, row.otherControl, row.cost = name, stun, otherControl, cost end
                        if stun or otherControl then
                            if mana >= cost then
                                interrupt = true
                            elseif burstMana and ready + cast + 0.15 < seconds then
                                if charge == nil then charge = visibleManaActivation(enemy) end
                                if mana + charge >= cost then interrupt = true end
                            end
                        end
                    end
                end
            end
        end
    end
    return earliest, physicalSpell, interrupt
end

function M.Evaluate(J, bot, enemies, point, seconds, checkInterrupt, burstMana, breakdown)
    local damage, interrupt, contacts = 0, false, 0
    for _, enemy in ipairs(enemies) do
        if enemy:CanBeSeen() and J.IsValidHero(enemy) and not J.IsSuspiciousIllusion(enemy) then
            local distance = GetUnitToLocationDistance(enemy, point)
            local delay = J.GetFightHardControlRemaining(enemy)
            local available = seconds - delay
            if available > 0 then
                local rooted = enemy:IsRooted() and math.max(0, restrictionTime(enemy, rootEffects) - delay) or 0
                local attackReach = AttackTiming.Reach(enemy,bot)
                local attackTime = travelTime(distance, attackReach, enemy, rooted)
                local physical = 0
                local windup = not enemy:IsDisarmed() and AttackTiming.Windup(enemy:GetAttackPoint(), enemy:GetAttackSpeed())
                local committed = false
                -- The visible attacker may already be winding up on this bot.
                -- Reuse the lane timing contract rather than restarting that
                -- committed swing; another target's windup cannot be borrowed.
                if windup and distance <= attackReach and enemy.GetAttackTarget
                    and enemy:GetAttackTarget() == bot and J.GetAttackProDelayTime then
                    local _, remaining = J.GetAttackProDelayTime(enemy, bot, true)
                    if remaining > 0 then windup,committed = math.min(windup, remaining),true end
                end
                if windup and available >= attackTime + windup then
                    local period = math.max(0.25, enemy:GetSecondsPerAttack())
                    local first = attackTime + windup
                    -- A released swing consumes its real attack interval.
                    -- Recovery overlaps walking/disable time; it is not an
                    -- extra interval after arrival. An actual windup wins.
                    if not committed and type(enemy.GetLastAttackTime)=='function' and type(GameTime)=='function' then
                        local ok,last = pcall(enemy.GetLastAttackTime,enemy)
                        local clock = GameTime()
                        if ok and type(last)=='number' and last==last and last>-math.huge and last<=clock then
                            first = math.max(first,period-(clock-last)-delay)
                        end
                    end
                    if available >= first then
                        physical = bot:GetActualIncomingDamage(enemy:GetAttackDamage(), DAMAGE_TYPE_PHYSICAL)
                            * (1 + math.floor((available-first)/period))
                    end
                end
                local physicalBase = physical
                local estimate, stop = 0, false
                local estimateWindow, physicalEstimateWindow, physicalEstimate
                local spellAudit = breakdown and breakdown.observeSpells and {} or nil
                local silence = enemy:IsSilenced() and math.max(0, restrictionTime(enemy, silenceEffects) - delay) or 0
                if silence < available then
                    local spellTime, physicalSpell
                    spellTime, physicalSpell, stop = spellWindow(J, enemy, distance, available, rooted, silence, checkInterrupt, bot:IsMagicImmune(), burstMana, spellAudit)
                    if spellTime < available then
                        local window = available - spellTime
                        estimateWindow = window
                        estimate = enemy:GetEstimatedDamageToTarget(true, bot, window, DAMAGE_TYPE_MAGICAL + DAMAGE_TYPE_PURE)
                        if physicalSpell < available then
                            physicalEstimateWindow = available - physicalSpell
                            physicalEstimate = enemy:GetEstimatedDamageToTarget(true, bot, physicalEstimateWindow, DAMAGE_TYPE_PHYSICAL)
                            physical = math.max(physical, physicalEstimate)
                        end
                    end
                end
                if physical + estimate > 0 or stop then contacts = contacts + 1 end
                if breakdown then
                    -- Evidence from the existing calculations only. A nil window
                    -- means no API call; a returned zero is not verified zero risk.
                    breakdown[enemy]={damage=physical+estimate,control=stop,contacts=(physical+estimate>0 or stop) and 1 or 0,
                        physical=physical,physicalBase=physicalBase,estimate=estimate,estimateWindow=estimateWindow,
                        physicalEstimate=physicalEstimate,physicalEstimateWindow=physicalEstimateWindow,available=available,
                        distance=distance,delay=delay,rooted=rooted,silence=silence,spellAudit=spellAudit}
                end
                damage, interrupt = damage + physical + estimate, interrupt or stop
            elseif breakdown and breakdown.observeSpells then
                breakdown[enemy]={distance=distance,delay=delay,available=available,damage=0,control=false,contacts=0,
                    notEvaluated='hard-control-covers-window'}
            end
        end
    end
    return damage, interrupt, contacts
end

return M
