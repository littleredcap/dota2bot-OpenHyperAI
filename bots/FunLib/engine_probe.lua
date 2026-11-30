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
-- This records an engine API invocation, not a release, impact or last hit.
function Probe.BreathOrder(config, bot, branch, point, range, distance, waveCount, tower, staged)
    if not config or not config.TraceEngineDispatch then return end
    Probe.Emit(config, bot, 'dk-defense-breath-order', 0, branch or '-',
        math.floor(point.x), math.floor(point.y), math.floor(range), math.floor(distance),
        waveCount, tower or '-', staged)
end
return Probe
