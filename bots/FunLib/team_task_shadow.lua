-- Optional read-only experiment. Values on allied handles may not be shared by the
-- engine. Log incomplete samples and disagreeing signatures; never dispatch.
local Shadow = {}
local Task = require(GetScriptDirectory()..'/FunLib/team_tasks')
local Probe = require(GetScriptDirectory()..'/FunLib/engine_probe')

function Shadow.Enabled(config)
    if not config or not config.TraceTeamTaskShadow or not config.TraceEngineDispatch then return false end
    local now = DotaTime()
    return now >= 600 and now <= 1200
end

Shadow.SideWaveOccupancy = Task.SideWaveOccupancy

function Shadow.Publish(bot, source, job, detail)
    local now = DotaTime()
    local own = bot.ohaTaskShadow
    if not own then own = {}; bot.ohaTaskShadow = own end
    own[source] = {at=now, job=job, detail=detail}
end

local function ReadRoster(bot)
    local team, roster = bot:GetTeam(), {}
    for slot = 1, #GetTeamPlayers(team) do
        local ally = GetTeamMember(slot)
        if not ally or ally:IsNull() then return nil, 'missing-team-slot-'..slot end
        if ally:IsBot() and ally:IsAlive() and not ally:IsIllusion() then
            local locked = ally:HasModifier('modifier_teleporting') and 'teleport'
                or ally:IsChanneling() and 'channel' or ally:IsCastingAbility() and 'cast'
                or ally:GetActiveMode() == BOT_MODE_RETREAT and 'retreat' or nil
            roster[#roster+1] = {id=ally:GetPlayerID(), samples=ally.ohaTaskShadow, locked=locked}
        end
    end
    return roster
end

local function Report(config, bot)
    local now = DotaTime()
    local last = bot.ohaTaskShadowReported
    if last and now >= last and now - last < 2 then return end
    bot.ohaTaskShadowReported = now
    local roster, reason = ReadRoster(bot)
    if not roster then Probe.Emit(config, bot, 'task-shadow', 2, 'incomplete', reason); return end
    local plan = Task.Solve(now, roster)
    local own = bot.ohaTaskShadow
    local function details(source)
        local sample = own and own[source]
        if not sample or sample.at > now or now - sample.at > 1.5 then return 'unseen' end
        return sample.job and sample.job.kind or sample.detail or 'no-candidate'
    end
    Probe.Emit(config, bot, 'task-shadow', 2, math.floor(now / 2),
        #roster, #plan.missing > 0 and 'incomplete' or 'complete',
        #plan.missing > 0 and table.concat(plan.missing, ',') or Task.Signature(plan),
        details('mid'), details('wave'), details('watcher'), table.concat(plan.rejected, ','),
        plan.inputSignature and 'inputs='..plan.inputSignature..'!' or '')
end

-- Keep a failed diagnostic from changing original desires. Sample each
-- source independently so callback ordering is itself observable.
function Shadow.Capture(config, bot, source, build, a, b, c)
    if not Shadow.Enabled(config) or not bot:IsAlive() then return end
    local now = DotaTime()
    local last = bot.ohaTaskShadow and bot.ohaTaskShadow[source]
    if last and now >= last.at and now - last.at < 0.25 then return end
    local ok, job, detail = pcall(build, a, b, c)
    if not ok then job, detail = nil, 'adapter-error' end
    Shadow.Publish(bot, source, job, detail)
    if source == 'mid' then
        if not pcall(Report, config, bot) then
            Probe.Emit(config, bot, 'task-shadow', 2, 'incomplete', 'roster-error')
        end
    end
end

return Shadow
