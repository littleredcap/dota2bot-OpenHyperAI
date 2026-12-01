-- Local, opt-in evidence from the existing side-lane picker. No orders or mode decisions.
local M = {}

function M.Enabled(config)
    return config and config.TraceEngineDispatch and config.TraceLaneShotTiming
end

local function visible(creep)
    return creep and creep.CanBeSeen and creep:CanBeSeen() and creep:IsAlive()
end

local function active(bot)
    local t, lane = DotaTime(), bot:GetAssignedLane()
    return t >= 150 and t < 600 and (lane == LANE_TOP or lane == LANE_BOT)
end

local function emit(config, bot, kind, row, ...)
    require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(config, bot, 'side-shot-' .. kind, 0,
        row.id, row.name, row.x, row.y, ...)
end

function M.Observe(config, bot, creep, hp, forecast, damage, delay, wait, distance, evidence)
    if not M.Enabled(config) or not active(bot) or not visible(creep)
        or creep:GetTeam() == bot:GetTeam() or not (damage > 0) then return end
    local now = DotaTime()
    local data = bot.ohaSideShotTiming
    if not data then
        data = {tracks={}, sequence=0}
        bot.ohaSideShotTiming = data
    end
    local row = data.tracks[creep]
    if not row and hp > damage * 3 and forecast > damage * 2 then return end
    if not row then
        local pos = creep:GetLocation()
        data.sequence = data.sequence + 1
        row = {id=data.sequence, name=creep:GetUnitName(), x=math.floor(pos.x), y=math.floor(pos.y)}
        data.tracks[creep] = row
    end
    local point = creep:GetLocation()
    row.x, row.y, row.seen = math.floor(point.x), math.floor(point.y), now
    if forecast > damage then
        row.before = {t=now, hp=hp, forecast=forecast}
        return
    end
    local status = forecast <= 0 and 'too-late' or wait > 0.17 and 'cooldown' or 'ready'
    if status == 'ready' then row.readyAt = now end
    if row[status] then return end
    row[status] = true
    if evidence and (status == 'ready' or status == 'too-late' and evidence.lethalAt) then
        local inputs = string.format('projectile=%.1f creep-windup=%.1f hero-windup=%.1f',
            evidence.projectile or 0, evidence.creep or 0, evidence.hero or 0)
        if evidence.regen then
            inputs = inputs .. string.format(' regen=%.3f lethal-at=%s', evidence.regen,
                evidence.lethalAt and string.format('%.3f', evidence.lethalAt) or '-')
        end
        emit(config, bot, 'forecast-input', row, inputs)
    end
    local prior = row.before
    emit(config, bot, status, row, math.floor(hp), math.floor(forecast), math.floor(damage),
        string.format('%.3f', delay), string.format('%.3f', wait), math.floor(distance),
        prior and string.format('%.2f', prior.t) or '-',
        prior and math.floor(prior.hp) or '-', prior and math.floor(prior.forecast) or '-')
end

local function ownAttackInFlight(bot, creep)
    if not creep.GetIncomingTrackingProjectiles then return false end
    for _, projectile in ipairs(creep:GetIncomingTrackingProjectiles()) do
        if projectile.is_attack and projectile.caster == bot then return true end
    end
    return false
end

function M.Poll(config, bot)
    local data = bot.ohaSideShotTiming
    if not data or not M.Enabled(config) then return end
    local now = DotaTime()
    if not bot:IsAlive() or not active(bot) then bot.ohaSideShotTiming = nil; return end
    if now >= (data.pruneAt or 0) then
        data.pruneAt = now + 1
        for creep, row in pairs(data.tracks) do
            if now - row.seen > 4 or not visible(creep) then data.tracks[creep] = nil end
        end
    end
    local pending = data.pending
    if not pending then return end
    local status, target = nil, pending.target
    if now > pending.expires then
        status = 'unconfirmed'
    elseif not visible(target) then
        status = 'unobserved'
    elseif bot:GetLastAttackTime() > pending.previous then
        if not pending.hadProjectile and ownAttackInFlight(bot, target) then
            status = 'projectile'
        elseif bot:GetAttackTarget() == target then
            status = 'probable-release'
        else
            status = 'different-target'
        end
    end
    if status then
        data.pending = nil
        emit(config, bot, status, pending.row, string.format('%.2f', pending.orderedAt))
    end
end

function M.Order(config, bot, creep, previousAttack, release, fromPicker)
    local data = bot.ohaSideShotTiming
    if not data or not M.Enabled(config) or not active(bot) then return end
    M.Poll(config, bot)
    if data.pending then
        emit(config, bot, 'superseded', data.pending.row, string.format('%.2f', data.pending.orderedAt))
        data.pending = nil
    end
    local now, row = DotaTime(), data.tracks[creep]
    if not fromPicker or not row or row.readyAt ~= now or not visible(creep) then return end
    data.pending = {row=row, target=creep, previous=previousAttack, orderedAt=now,
        expires=now + math.max(0.2, math.min(1.5, release or 0.3)) + 0.25,
        hadProjectile=ownAttackInFlight(bot, creep)}
    emit(config, bot, 'order', row, string.format('%.3f', release or 0))
end

return M
