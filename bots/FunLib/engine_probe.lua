-- Local, opt-in diagnostics. These samples report state, not action receipts.
local Probe = {}
function Probe.Emit(config, bot, event, interval, ...)
    if not config or not config.TraceEngineDispatch then return end
    local now = DotaTime()
    if not bot:IsAlive() or bot:IsIllusion() then return end
    local times = bot.ohaEngineProbeTimes
    if not times then times = {}; bot.ohaEngineProbeTimes = times end
    if times[event] and now >= times[event] and now - times[event] < interval then return end
    times[event] = now
    local point = bot:GetLocation()
    local suffix = {}
    for i = 1, select('#', ...) do suffix[i] = tostring(select(i, ...)) end
    print(string.format('[OHA engine] %.2f p=%d %s %s mode=%d desire=%.3f action=%d q=%d pos=%d,%d %s',
        now, bot:GetPlayerID(), bot:GetUnitName(), event, bot:GetActiveMode(), bot:GetActiveModeDesire(),
        bot:GetCurrentActionType(), bot:NumQueuedActions(), math.floor(point.x), math.floor(point.y), table.concat(suffix, ' ')))
end
-- A brief approval or a changed veto must not lose its only receipt to the
-- periodic limit. Keys contain outcomes/targets, not changing cost estimates.
function Probe.LaneReturnDecision(config,bot,phase,key,...)
    if not config or not config.TraceEngineDispatch or not config.TraceSideLaneExit then return end
    local keys=bot.ohaLaneReturnTraceKeys or {}
    bot.ohaLaneReturnTraceKeys=keys
    local changed=keys[phase]~=key
    keys[phase]=key
    Probe.Emit(config,bot,'lane-return-'..phase,changed and 0 or 0.7,...)
end

-- Actual returned bids and actual post-order receipts, never a second planner.
function Probe.SupportAdvanceBid(config,bot,source,bid,prior,decision)
    if not config or not config.TraceEngineDispatch or not config.TraceSideLaneExit then return bid end
    local reason=decision and decision.reason or '-'
    local unsafe=decision and decision.knownUnsafe==true or false
    local states=bot.ohaSupportAdvanceBidProbeState or {}
    bot.ohaSupportAdvanceBidProbeState=states
    local key=table.concat({tostring(bid),tostring(decision and decision.kind),reason,tostring(unsafe)},':')
    local changed=states[source]~=key
    states[source]=key
    Probe.Emit(config,bot,'support-advance-bid-'..source,changed and 0 or 0.7,
        string.format('clock=%.5f',decision and decision.now or DotaTime()),
        'bid='..tostring(bid),'prior='..tostring(prior or '-'),'reason='..reason,'knownUnsafe='..tostring(unsafe))
    return bid
end

function Probe.SupportAdvanceReceipt(config,bot,event,receipt,reason)
    if not config or not config.TraceEngineDispatch or not config.TraceSideLaneExit or not receipt then return end
    if event~='issued' and receipt.supportTraceTerminal==event..':'..tostring(reason) then return end
    if event~='issued' then receipt.supportTraceTerminal=event..':'..tostring(reason) end
    -- Actual exit transitions are finite order/lifecycle events, not periodic
    -- samples. A different exit must not lose its sole terminal receipt.
    Probe.Emit(config,bot,'support-advance-receipt-'..event..'-'..receipt.source,receipt.kind=='exit' and 0 or 0.7,
        string.format('clock=%.5f',DotaTime()),'source='..receipt.source,'kind='..tostring(receipt.kind),
        string.format('origin=%.3f,%.3f',receipt.origin.x,receipt.origin.y),
        string.format('point=%.3f,%.3f',receipt.point.x,receipt.point.y),
        receipt.intentGoal and string.format('intentGoal=%.3f,%.3f',receipt.intentGoal.x,receipt.intentGoal.y) or 'intentGoal=-',
        string.format('issuedAt=%.5f',receipt.issuedAt),string.format('deadline=%.5f',receipt.deadline),
        'reason='..tostring(reason or event))
end

-- One already-evaluated creep-position call. A missing field was not queried.
function Probe.LaneCreepPosition(config,bot,data)
    if not config or not config.TraceEngineDispatch or not config.TraceSideLaneExit then return end
    local key=tostring(data.target)..':'..data.reason
    local changed=bot.ohaLaneCreepPositionTraceKey~=key
    bot.ohaLaneCreepPositionTraceKey=key
    local function point(value)
        return value and string.format('%.3f,%.3f',value.x,value.y) or '-'
    end
    Probe.Emit(config,bot,'lane-creep-position',changed and 0 or 0.7,
        string.format('clock=%.5f',data.clock),'seq='..data.seq,'lane='..tostring(data.lane),
        'target='..tostring(data.target or '-'),'targetPoint='..point(data.targetPoint),
        'hold='..point(data.hold),'rear='..point(data.rear),'travel='..tostring(data.travel or '-'),
        'distance='..tostring(data.distance or '-'),'range='..tostring(data.range or '-'),
        'seen='..tostring(data.seen or '-'),'threats='..tostring(data.threats or '-'),
        'reason='..data.reason,'point='..point(data.point))
end

function Probe.LaneCreepSelection(config,bot,stage,target,approach,point,positionSeq)
    if not config or not config.TraceEngineDispatch or not config.TraceSideLaneExit then return end
    local key=tostring(target)..':'..tostring(approach~=nil)..':'..tostring(point~=nil)
    local field='ohaLaneCreepSelectionTrace'..stage
    local changed=bot[field]~=key
    bot[field]=key
    local function vector(value) return value and string.format('%.3f,%.3f',value.x,value.y) or '-' end
    Probe.Emit(config,bot,'lane-creep-selection-'..stage,changed and 0 or 0.7,
        string.format('clock=%.5f',DotaTime()),'source=last-hit-position','selected='..tostring(target or '-'),
        'positionSeq='..tostring(positionSeq or '-'),'approachStep='..vector(approach),'point='..vector(point))
end

-- This records an engine API invocation, not a release, impact or last hit.
function Probe.BreathOrder(config, bot, branch, point, range, distance, waveCount, tower, staged)
    if not config or not config.TraceEngineDispatch then return end
    Probe.Emit(config, bot, 'dk-defense-breath-order', 0, branch or '-',
        math.floor(point.x), math.floor(point.y), math.floor(range), math.floor(distance),
        waveCount, tower or '-', staged)
end

local function RecoveryProbeEnabled(config, bot)
    if not config or not config.TraceEngineDispatch or not config.TraceSideRecoveryHandoff then return false end
    local now, lane = DotaTime(), bot:GetAssignedLane()
    if now < 120 or now >= 600 or (lane ~= LANE_TOP and lane ~= LANE_BOT) then return false end
    return bot.ohaSideRecoveryTransit ~= nil
        or bot:GetHealth() < bot:GetMaxHealth() * 0.35 and bot:WasRecentlyDamagedByAnyHero(3)
end

-- Reasons and distances come from the decision already made, not a second
-- eligibility evaluation. A changed mode/action/reason is never throttled.
function Probe.RecoveryCheck(config, bot, stage, keep, reason, distance, projected, tower, before, after, regen, point)
    if not RecoveryProbeEnabled(config, bot) then return end
    local key = table.concat({tostring(keep), tostring(reason), tostring(bot:GetActiveMode()),
        tostring(bot:GetCurrentActionType()), tostring(tower), tostring(regen), tostring(before ~= after)}, ':')
    local prior = bot.ohaRecoveryProbeChecks or {}
    bot.ohaRecoveryProbeChecks = prior
    local changed = prior[stage] ~= key
    prior[stage] = key
    local state = bot.ohaSideRecoveryTransit
    local spatial = point and string.format('projection=%.3f,%.3f', point.x, point.y) or 'projection=-'
    if reason == 'projection-blocked' then
        local here = bot:GetLocation()
        spatial = spatial .. ' here=' .. tostring(IsLocationPassable(here)) .. ',' .. tostring(IsLocationVisible(here))
    end
    Probe.Emit(config, bot, 'side-recovery-check-' .. stage, changed and 0 or 0.6,
        keep, reason, bot:GetHealth(), bot:GetMaxHealth(), distance or '-', projected or '-',
        tower == nil and '-' or tower, before or '-', after or '-', regen == nil and '-' or regen,
        state and state.started or '-', state and state.at or '-', state and state.distance or '-',
        state and state.untilTime or '-', spatial)
end

-- Called immediately before an existing lane move; does not dispatch it.
function Probe.RecoveryMove(config, bot, stage, point)
    if not point or not RecoveryProbeEnabled(config, bot) then return end
    Probe.Emit(config, bot, 'side-recovery-move-' .. stage, 0.35,
        bot:GetHealth(), bot:GetMaxHealth(), math.floor(point.x), math.floor(point.y))
end

-- Current active-mode desire is not this pass's proposed bid. Record the
-- actual returned value once, with a shared high precision game-clock key.
function Probe.RecoveryBid(config, bot, stage, value)
    if not RecoveryProbeEnabled(config, bot) then return end
    Probe.Emit(config, bot, 'side-recovery-bid-' .. stage, 0,
        string.format('clock=%.5f', DotaTime()), string.format('bid=%.5f', value))
end
-- The explicit call is an order about to be issued; a native row is only
-- a mode bid/observation. Neither proves successful movement or safety.
function Probe.LaneExit(config, jmz, bot, branch, destination, enemies, bid)
    if not config or not config.TraceSideLaneExit or not config.TraceEngineDispatch then return end
    local now = DotaTime()
    if now < 240 or now >= 600 or not bot:IsAlive() or bot:IsIllusion() then return end
    local lane = bot:GetAssignedLane()
    if lane ~= LANE_TOP and lane ~= LANE_BOT then return end
    if not destination and (type(bid) ~= 'number' or (bid < 0.60 and bot:GetActiveMode() ~= BOT_MODE_RETREAT)) then return end
    local times = bot.ohaLaneExitProbeSample
    if not times then times = {}; bot.ohaLaneExitProbeSample = times end
    if times[branch] and now >= times[branch] and now - times[branch] < 0.8 then return end
    times[branch] = now
    local partner = jmz.GetLanePartner(bot)
    local partnerLoc = jmz.IsValidHero(partner) and partner:GetLocation() or nil
    local tower = GetTower(bot:GetTeam(), lane == LANE_TOP and TOWER_TOP_1 or TOWER_BOT_1)
    local hostiles, recent = {}, bot:WasRecentlyDamagedByAnyHero(1.0)
    for _, enemy in ipairs(enemies or bot:GetNearbyHeroes(1250, true, BOT_MODE_NONE)) do
        if jmz.IsValidHero(enemy) and enemy:CanBeSeen() and not jmz.IsSuspiciousIllusion(enemy) then
            local target = enemy:GetAttackTarget()
            local gap = math.floor(GetUnitToUnitDistance(bot, enemy))
            hostiles[#hostiles + 1] = enemy:GetPlayerID() .. ':' .. gap .. ':'
                .. (target == bot and 'self' or partnerLoc and target == partner and 'ally' or '-')
        end
    end
    table.sort(hostiles)
    local function xy(p) return p and (math.floor(p.x) .. ',' .. math.floor(p.y)) or '-' end
    Probe.Emit(config, bot, 'lane-exit-' .. branch, 0, lane, xy(destination),
        bid and string.format('%.3f', bid) or '-', bot:GetHealth(), bot:GetMaxHealth(), math.floor(bot:GetMana()), recent,
        partnerLoc and partner:GetPlayerID() or '-', xy(partnerLoc),
        partnerLoc and math.floor(GetUnitToLocationDistance(bot, partnerLoc)) or '-',
        jmz.IsValidBuilding(tower) and xy(tower:GetLocation()) or '-',
        #hostiles > 0 and table.concat(hostiles, ',') or '-')
end

-- Evidence for a move already selected by the lane executor. No planning,
-- safety evaluation, enemy discovery or action dispatch belongs in this probe.
function Probe.SupportAdvance(config, jmz, bot, source, point, enemies)
    if not config or not config.TraceEngineDispatch or not config.TraceSideLaneExit then return end
    local now = DotaTime()
    if now < 180 or now >= 600 or not bot or not point then return end
    local function query(method, ...)
        local receipt = {methodType=type(method), status='missing', ok='not-called', resultType='nil'}
        if method == nil then return nil, receipt end
        -- Engine methods may be callable objects. Protected invocation tests
        -- the actual contract; a type label must not silently discard them.
        local ok, value = pcall(method, ...)
        receipt.ok = ok
        if ok then
            receipt.status, receipt.resultType = 'ok', type(value)
            return value, receipt
        end
        receipt.status, receipt.error = 'failed', tostring(value):gsub('%s+', ' '):sub(1, 160)
        return nil, receipt
    end
    source = tostring(source or '-')
    local function gate(method, receipt, reason)
        local times = bot.ohaSupportAdvanceGateTimes
        if not times then times = {}; bot.ohaSupportAdvanceGateTimes = times end
        if times[source] and now >= times[source] and now - times[source] < 1 then return end
        times[source] = now
        print(string.format('[OHA engine] %.3f support-advance-gate source=%s reason=%s method=%s method-type=%s status=%s pcall=%s result-type=%s error=%s',
            now, source, reason, method, receipt.methodType, receipt.status,
            tostring(receipt.ok), receipt.resultType, receipt.error or '-'))
    end
    -- Eligibility queries precede state collection. Core heroes never read
    -- coordinates/health/partners/enemies merely because this probe was called.
    local isCore, coreQuery = query(jmz and jmz.IsCore, bot)
    if isCore == true then return end
    if isCore ~= false then
        gate('IsCore', coreQuery, coreQuery.status == 'ok' and 'unknown-core' or 'eligibility-' .. coreQuery.status)
        return
    end
    local lane, laneQuery = query(bot.GetAssignedLane, bot)
    if LANE_MID ~= nil and lane == LANE_MID then return end
    if lane ~= LANE_TOP and lane ~= LANE_BOT then
        gate('GetAssignedLane', laneQuery, laneQuery.status == 'ok' and 'unknown-lane' or 'eligibility-' .. laneQuery.status)
        return
    end
    local times = bot.ohaSupportAdvanceProbeTimes
    if not times then times = {}; bot.ohaSupportAdvanceProbeTimes = times end
    if times[source] and now >= times[source] and now - times[source] < 1 then return end
    times[source] = now

    local function read(unit, name)
        if unit == nil then return nil end
        local value = query(unit[name], unit)
        return value
    end
    local function finite(value)
        return type(value) == 'number' and value == value and math.abs(value) < math.huge
    end
    local function scalar(value, format)
        if finite(value) then return string.format(format or '%.3f', value) end
        if type(value) == 'boolean' or type(value) == 'string' then return tostring(value) end
        return '-'
    end
    local function spatial(p)
        local kind = type(p)
        return (kind == 'table' or kind == 'userdata') and finite(p.x) and finite(p.y)
    end
    local function xy(p)
        return spatial(p) and string.format('%.6f,%.6f', p.x, p.y) or '-'
    end
    local function distance(a, b)
        if spatial(a) and spatial(b) then return math.sqrt((a.x - b.x)^2 + (a.y - b.y)^2) end
    end
    local actor = read(bot, 'GetLocation')
    local partner = query(jmz.GetLanePartner, bot, true)
    local partnerCore = partner and query(jmz.IsCore, partner)
    local core = partnerCore == true and partner or nil
    local corePoint = read(core, 'GetLocation')
    local hostiles, unseen, unknown = {}, 0, 0
    if enemies ~= nil then
        for _, enemy in ipairs(enemies) do
            local visible = read(enemy, 'CanBeSeen')
            if visible == true then
                local location = read(enemy, 'GetLocation')
                hostiles[#hostiles + 1] = 'id=' .. scalar(read(enemy, 'GetPlayerID'), '%.0f')
                    .. ',name=' .. scalar(read(enemy, 'GetUnitName')) .. ',visible=true,pos=' .. xy(location)
                    .. ',mp=' .. scalar(read(enemy, 'GetMana')) .. ',dpoint=' .. scalar(distance(location, point))
            elseif visible == false then
                unseen = unseen + 1
            else
                unknown = unknown + 1
            end
        end
    end
    local fields = {'source=' .. source, 'lane=' .. scalar(lane, '%.0f'),
        'iscore-method-type=' .. coreQuery.methodType, 'iscore-pcall=' .. tostring(coreQuery.ok),
        'iscore-result=' .. tostring(isCore), 'lane-method-type=' .. laneQuery.methodType,
        'lane-pcall=' .. tostring(laneQuery.ok), 'lane-result=' .. tostring(lane),
        'actor=' .. scalar(read(bot, 'GetPlayerID'), '%.0f'), 'actor-pos=' .. xy(actor),
        'actor-hp=' .. scalar(read(bot, 'GetHealth')) .. '/' .. scalar(read(bot, 'GetMaxHealth')),
        'actor-mp=' .. scalar(read(bot, 'GetMana')) .. '/' .. scalar(read(bot, 'GetMaxMana')),
        'point=' .. xy(point), 'partner-is-core=' .. scalar(partnerCore),
        'core=' .. scalar(read(core, 'GetPlayerID'), '%.0f'), 'core-pos=' .. xy(corePoint),
        'core-alive=' .. scalar(read(core, 'IsAlive')),
        'core-hp=' .. scalar(read(core, 'GetHealth')) .. '/' .. scalar(read(core, 'GetMaxHealth')),
        'core-action=' .. scalar(read(core, 'GetCurrentActionType'), '%.0f'),
        'core-mode=' .. scalar(read(core, 'GetActiveMode'), '%.0f'),
        'core-desire=' .. scalar(read(core, 'GetActiveModeDesire')),
        'core-channel=' .. scalar(read(core, 'IsChanneling')), 'core-using=' .. scalar(read(core, 'IsUsingAbility')),
        'core-dpoint=' .. scalar(distance(corePoint, point)),
        'enemies=' .. (enemies == nil and '-' or #hostiles > 0 and ('{' .. table.concat(hostiles, ';') .. '}') or 'none-in-input'),
        'unseen=' .. unseen, 'unknown-vis=' .. unknown, 'scope=before-existing-move,visible-inputs'}
    print(string.format('[OHA engine] %.3f support-advance %s', now, table.concat(fields, ' ')))
end
-- Selected Lane reached the old tower fallback without another work action.
-- The bounded visible-wave snapshot is diagnostic, never a new planner or an
-- admission certificate. Hidden handles contribute no private state reads.
function Probe.LaneTowerWork(config, bot, state)
    if not config or not config.TraceEngineDispatch or not config.TraceSideLaneExit or not state then return end
    local now, lane = DotaTime(), bot:GetAssignedLane()
    if now < 0 or now >= 600 or (lane ~= LANE_TOP and lane ~= LANE_BOT) then return end
    if bot.ohaTowerWorkProbeAt and now >= bot.ohaTowerWorkProbeAt and now-bot.ohaTowerWorkProbeAt < 1.5 then return end
    bot.ohaTowerWorkProbeAt=now
    local point, tower = bot:GetLocation(), state.tower:GetLocation()
    local function xy(p) return string.format('%.2f,%.2f',p.x,p.y) end
    local function gap(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
    local function value(v) return v==nil and '-' or tostring(v) end
    local raw,filtered={},{}
    for _,unit in ipairs(state.rawWave or {}) do raw[unit]=true end
    for _,unit in ipairs(state.wave or {}) do filtered[unit]=true end
    local samples,unobserved={},0
    for _,unit in ipairs(bot:GetNearbyLaneCreeps(1600,true)) do
        if unit.CanBeSeen and unit:CanBeSeen() and not unit:IsNull() then
            if #samples<8 then
                local at=unit:GetLocation()
                samples[#samples+1]=string.format('%s@%s:xy=%s,hp=%.0f,bot=%.1f,tower=%.1f,raw=%s,filtered=%s',
                    tostring(unit),unit:GetUnitName(),xy(at),unit:GetHealth(),gap(point,at),gap(tower,at),
                    tostring(raw[unit]==true),tostring(filtered[unit]==true))
            end
        else unobserved=unobserved+1 end
    end
    Probe.Emit(config,bot,'lane-tower-work-fallback',0,
        'scope=observed-snapshot-not-planner-or-command',
        'raw='..#(state.rawWave or {}),'filtered='..#(state.wave or {}),
        'covered='..value(state.covered),'recovery='..value(state.coveredRecovery),
        'pressure='..value(state.underPressure),'target='..value(state.target),
        'approach='..value(state.approach),'reserve='..value(state.reserve),
        'hold='..xy(state.hold),'holdDistance='..value(state.holdDistance),
        'visible='..#samples,'unobserved='..unobserved,
        'waves='..(#samples>0 and table.concat(samples,';') or '-'))
end
-- Explicit game-clock receipt, independent of lane/action decision logging.
function Probe.SideTrialClock(config, bot)
    if not config or not config.TraceSideTrialClock or bot:GetTeam() ~= TEAM_RADIANT then return end
    local now = DotaTime()
    local cutoff = config.SideTrialMinutes == 15 and 900 or 600
    if now < -120 or now > cutoff + 30 then return end
    -- Slot 1 usually supplies all ticks; all teammates cover the cutoff windows.
    local primary = GetTeamMember(1) == bot
    local nearSample = now >= 298 and now <= 303 or now >= 598 and now <= 603 or cutoff == 900 and now >= 895
    if not primary and not nearSample then return end
    if bot.ohaSideTrialClockAt and now >= bot.ohaSideTrialClockAt
        and now - bot.ohaSideTrialClockAt < (nearSample and 0.5 or 5) then return end
    bot.ohaSideTrialClockAt = now
    print(string.format('[OHA side15 clock] %.3f p=%d lane=%d', now, bot:GetPlayerID(), bot:GetAssignedLane()))
end
return Probe
