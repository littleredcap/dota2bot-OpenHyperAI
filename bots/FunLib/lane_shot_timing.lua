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

local function scalar(value, format)
    return type(value) == 'number' and string.format(format, value) or '-'
end

local function observationReceipt(row, prior, evidence, now)
    -- These are admitted observations of a tracked picker target, not all
    -- Think calls, GetDesire previews or frames. No extra per-frame output.
    local text = string.format('picker-samples=%d last-gap=%s max-gap=%.5f since-nonlethal=%s dt=%s',
        row.samples, scalar(row.lastGap, '%.5f'), row.maxGap,
        prior and tostring(row.samples - prior.samples) or '-',
        prior and scalar(now - prior.t, '%.5f') or '-')
    if prior then
        local inputs = prior.evidence or {}
        text = text .. string.format(' prior-delay=%s prior-wait=%s prior-distance=%s prior-damage=%s',
            scalar(prior.delay, '%.5f'), scalar(prior.wait, '%.5f'),
            scalar(prior.distance, '%.3f'), scalar(prior.damage, '%.3f'))
            .. string.format(' prior-input={projectile=%s creep-windup=%s hero-windup=%s regen=%s lethal-at=%s}',
                scalar(inputs.projectile, '%.1f'), scalar(inputs.creep, '%.1f'), scalar(inputs.hero, '%.1f'),
                scalar(inputs.regen, '%.3f'), scalar(inputs.lethalAt, '%.3f'))
            .. ' prior-sources={' .. tostring(inputs.heroSources or '-') .. '}'
            .. ' prior-creep-sources={' .. tostring(inputs.creepSources or '-') .. '}'
    end
    return text .. ' current-sources={' .. tostring(evidence and evidence.heroSources or '-')
        .. '} current-creep-sources={' .. tostring(evidence and evidence.creepSources or '-')
        .. '} scope=admitted-picker'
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
    row.lastGap = row.sampledAt and now - row.sampledAt or nil
    row.maxGap = math.max(row.maxGap or 0, row.lastGap or 0)
    row.sampledAt, row.samples = now, (row.samples or 0) + 1
    if forecast > damage then
        -- Copy the inputs: the forecast evidence table can be reused by a
        -- caller, and a later estimate cannot reconstruct this sample.
        row.before = {t=now, hp=hp, forecast=forecast, damage=damage, delay=delay,
            wait=wait, distance=distance, samples=row.samples,
            evidence=evidence and {projectile=evidence.projectile, creep=evidence.creep,
                hero=evidence.hero, regen=evidence.regen, lethalAt=evidence.lethalAt,
                heroSources=evidence.heroSources,creepSources=evidence.creepSources}}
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
        prior and math.floor(prior.hp) or '-', prior and math.floor(prior.forecast) or '-',
        observationReceipt(row, prior, evidence, now))
end

local function ownAttackInFlight(bot, creep)
    if not creep.GetIncomingTrackingProjectiles then return false end
    for _, projectile in ipairs(creep:GetIncomingTrackingProjectiles()) do
        if projectile.is_attack and projectile.caster == bot then return true end
    end
    return false
end

-- Submission identity is Lua evidence only: native actions can change while
-- the same receipt remains current. Observe the first change, never arbitrate.
local function safeRead(actor, name, ...)
    local ok, value = pcall(function(object, key, ...) return object[key](object, ...) end, actor, name, ...)
    if ok then return value end
end

local function label(value)
    return value == nil and '-' or tostring(value):gsub('%s', '_'):sub(1, 96)
end

-- A sampled refusal in the actual support picker, not an opportunity count.
-- Core projection comes from the original owner query. All extra getter reads
-- below are allied/public evidence and failures cannot affect that decision.
function M.ObserveClaim(config,bot,creep,evidence,project)
    if not M.Enabled(config) or not visible(creep) or type(evidence)~='table'
        or not evidence.core then return end
    local now,lane=DotaTime(),bot:GetAssignedLane()
    if now<0 or now>=600 or lane~=LANE_TOP and lane~=LANE_BOT then return end
    local prior=bot.ohaSideClaimTraceAt
    if prior and now>=prior and now-prior<0.7 then return end
    bot.ohaSideClaimTraceAt=now
    local core=evidence.core
    local targetKnown,target=pcall(function()return core:GetAttackTarget()end)
    local targetKind=not targetKnown and 'unknown' or target==creep and 'same'
        or target==nil and 'none' or 'different'
    local projected,own
    if type(project)=='function' then projected,own=pcall(project) end
    own=projected and type(own)=='table' and own or {}
    local pos=creep:GetLocation()
    local row={id='claim',name=creep:GetUnitName(),x=math.floor(pos.x),y=math.floor(pos.y)}
    emit(config,bot,'claim-held',row,
        'target='..label(creep),'reason='..label(evidence.reason),
        'hp='..label(creep:GetHealth()),'core='..label(safeRead(core,'GetPlayerID')),
        'coreMode='..label(safeRead(core,'GetActiveMode')),
        'coreAction='..label(safeRead(core,'GetCurrentActionType')),
        'coreQueue='..label(safeRead(core,'NumQueuedActions')),
        'coreTarget='..targetKind,'coreLastAttack='..label(safeRead(core,'GetLastAttackTime')),
        'impact='..label(evidence.impact),'release='..label(evidence.release),
        'forecast='..label(evidence.health),'damage='..label(evidence.damage),
        'committedRelease='..label(evidence.committedRelease),
        'nativeApproach='..label(evidence.nativeApproach),
        'supportImpact='..label(own.impact),'supportWait='..label(own.wait),
        'supportDistance='..label(own.distance),'supportReach='..label(own.reach),
        'supportForecast='..label(own.health),'supportDamage='..label(own.damage),
        'scope=selected-support-picker-sample-not-safety-permission')
end

local function submission(receipt)
    if type(receipt) ~= 'table' then return {id='-',source='-',method='-',mode='-'} end
    return {id=label(receipt.id),source=label(receipt.source),method=label(receipt.method),mode=label(receipt.mode)}
end

local function actionSnapshot(bot, pending)
    local current = bot.ohaActionSubmission
    local original = pending.submitted or submission(pending.order)
    local present = submission(current)
    local target = safeRead(bot, 'GetAttackTarget')
    local targetState = target == pending.target and 'same' or target == nil and 'none' or 'different-unobserved'
    if target and target ~= pending.target and safeRead(target, 'CanBeSeen') == true then
        targetState = 'different:' .. label(safeRead(target, 'GetUnitName'))
    end
    local relation = pending.order == nil and 'original-untracked'
        or current == pending.order and 'same-lua-submission' or current == nil and 'no-current-submission' or 'different-lua-submission'
    return {current=current,target=target,text=string.format(
        'submission=%s original=%s/%s/%s current=%s/%s/%s original-mode=%s mode=%s action=%s q=%s target=%s last-attack=%s previous=%s using=%s casting=%s channel=%s scope=own-state-not-execution',
        relation,original.id,original.source,original.method,present.id,present.source,present.method,
        original.mode,label(safeRead(bot,'GetActiveMode')),label(safeRead(bot,'GetCurrentActionType')),
        label(safeRead(bot,'NumQueuedActions')),targetState,label(safeRead(bot,'GetLastAttackTime')),
        label(pending.previous),label(safeRead(bot,'IsUsingAbility')),label(safeRead(bot,'IsCastingAbility')),
        label(safeRead(bot,'IsChanneling')))}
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
    local state = actionSnapshot(bot, pending)
    if pending.order ~= nil and state.current ~= pending.order and not pending.submissionChanged then
        pending.submissionChanged = true
        emit(config, bot, 'submission-change', pending.row, string.format('%.2f', pending.orderedAt), state.text)
    end
    if now - pending.orderedAt > 0.12 and state.target ~= pending.target and not pending.targetChanged then
        pending.targetChanged = true
        emit(config, bot, 'target-change', pending.row, string.format('%.2f', pending.orderedAt), state.text)
    end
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
        emit(config, bot, status, pending.row, string.format('%.2f', pending.orderedAt), state.text)
    end
end

-- Raw public own-state at submission, separate from the forecast's seconds.
-- The engine contract cannot be inferred from a successful Lua API receipt.
function M.CaptureTiming(bot,creep)
    if safeRead(creep,'CanBeSeen')~=true or safeRead(creep,'IsAlive')~=true then return end
    local point=safeRead(creep,'GetLocation')
    return string.format('point=%s speed=%s interval=%s cycle=%s activity=%s facing45=%s scope=own-pre-submit',
        label(safeRead(bot,'GetAttackPoint')),label(safeRead(bot,'GetAttackSpeed')),
        label(safeRead(bot,'GetSecondsPerAttack')),label(safeRead(bot,'GetAnimCycle')),
        label(safeRead(bot,'GetAnimActivity')),label(safeRead(bot,'IsFacingLocation',point,45)))
end

function M.Order(config, bot, creep, previousAttack, release, fromPicker, order, impact,timing)
    local data = bot.ohaSideShotTiming
    if not data or not M.Enabled(config) or not active(bot) then return end
    M.Poll(config, bot)
    if data.pending then
        emit(config, bot, 'superseded', data.pending.row, string.format('%.2f', data.pending.orderedAt))
        data.pending = nil
    end
    local now, row = DotaTime(), data.tracks[creep]
    if not fromPicker or not row or row.readyAt ~= now or not visible(creep) then return end
    data.pending = {row=row, target=creep, previous=previousAttack, orderedAt=now,order=order,submitted=submission(order),
        expires=now + math.max(0.2, math.min(1.5, impact or release or 0.3)) + 0.25,
        hadProjectile=ownAttackInFlight(bot, creep)}
    emit(config, bot, 'order', row, string.format('%.3f', release or 0),
        'impact=' .. scalar(impact, '%.3f') .. ' ' .. actionSnapshot(bot, data.pending).text
            .. ' timing={'..tostring(timing or '-')..'}')
end

return M
