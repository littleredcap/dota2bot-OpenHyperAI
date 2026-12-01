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
