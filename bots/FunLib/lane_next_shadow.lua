-- LANE-NEXT shadow: measure a stalled side-lane handoff without changing orders.
-- A possible receiver is not confirmation of a safe, timely or successful last hit.
local Shadow = {}
local nextSample = {}

local function Assess(J, unit, creep)
    if not J.IsValidHero(unit) or not unit:IsAlive() then return 'absent' end
    local gap = GetUnitToUnitDistance(unit, creep) - unit:GetAttackRange()
    if J.IsRetreating(unit) or J.IsDisabled(unit) or unit:IsCastingAbility()
        or unit:IsUsingAbility() or unit:IsChanneling() or unit:IsDisarmed()
        or unit:HasModifier('modifier_teleporting') then return 'busy', gap end
    if gap > 0 then return 'outside', gap end
    local point = unit:GetLocation()
    if not IsLocationVisible(point) then return 'unseen', gap end
    local eta = J.GetAttackProDelayTime(unit, creep)
    if type(eta) ~= 'number' or eta <= 0 or eta > 2 then return 'late', gap, eta end
    local foes = {}
    for _, foe in ipairs(unit:GetNearbyHeroes(1450, true, BOT_MODE_NONE)) do
        if foe:CanBeSeen() and J.IsValidHero(foe) then foes[#foes + 1] = foe end
    end
    local harm, control = J.GetVisibleThreatAt(unit, foes, point, math.max(1.2, eta), true)
    if #foes > 1 or control or harm >= unit:GetHealth() * 0.12
        or #J.GetLastSeenEnemiesNearLoc(point, 650) > 0
        or J.IsValidBuilding(unit:GetNearbyTowers(950, true)[1]) then
        return 'danger', gap, eta
    end
    local damage = creep:GetActualIncomingDamage(J.GetLaningAttackDamage(unit), DAMAGE_TYPE_PHYSICAL)
    return creep:GetHealth() <= damage and 'lethal-now' or 'in-range', gap, eta, damage
end

local function Small(number, scale)
    if type(number) ~= 'number' then return '-' end
    return math.floor(number * (scale or 1) + 0.5)
end

function Shadow.Observe(J, bot, lane, creeps)
    local config = J.Customize
    if not config or not config.TraceEngineDispatch or not config.TraceLaneNextShadow then return end
    local now = DotaTime()
    if now < 150 or now >= 720 or (lane ~= LANE_TOP and lane ~= LANE_BOT)
        or not J.IsCore(bot) or bot:GetAttackRange() >= 310 then return end
    local id = bot:GetPlayerID()
    local prior = nextSample[id]
    if prior and now >= prior and now - prior < 2 then return end
    nextSample[id] = now
    local probe = require(GetScriptDirectory() .. '/FunLib/engine_probe')
    local ally = J.GetLanePartner(bot)
    local receiver = J.IsValidHero(ally) and not J.IsCore(ally) and ally or nil
    local nearest, high, nearDistance, highDistance = nil, nil, math.huge, math.huge
    for _, creep in ipairs(creeps or {}) do
        if J.IsValid(creep) and creep:CanBeSeen() and J.CanBeAttacked(creep) then
            local d = GetUnitToUnitDistance(bot, creep)
            if d < nearDistance then nearest, nearDistance = creep, d end
            local _, valuable = J.GetLaneCreepGoldValue(bot, creep)
            if valuable and d < highDistance then high, highDistance = creep, d end
        end
    end
    local function sample(label, creep)
        if not creep then return end
        local core, cg, ce, cd = Assess(J, bot, creep)
        local aid = receiver and receiver:GetPlayerID() or '-'
        local handoff, ag, ae, ad = Assess(J, receiver, creep)
        local pos = creep:GetLocation()
        probe.Emit(config, bot, 'lane-next-shadow-' .. label, 0,
            lane, creep:GetUnitName(), Small(pos.x), Small(pos.y), Small(creep:GetHealth()),
            core, Small(cg), Small(ce, 1000), Small(cd), aid,
            handoff, Small(ag), Small(ae, 1000), Small(ad))
    end
    if nearest then
        sample('nearest', nearest)
        if high ~= nearest then sample('valuable', high) end
    else
        probe.Emit(config, bot, 'lane-next-shadow-empty', 0, lane, receiver and receiver:GetPlayerID() or '-')
    end
end

return Shadow
