-- Read-only, opt-in observation of Lua calls while diagnosing native laning.
-- Native engine orders do not traverse the Lua API adapter.
local Probe = require(GetScriptDirectory() .. '/FunLib/engine_probe')
local ReturnPolicy = require(GetScriptDirectory() .. '/FunLib/side_lane_return')
local M = {}
local untilTime = 180

local function target(bot)
    local unit = bot:GetAttackTarget()
    if not unit or not unit:CanBeSeen() then return '-' end
    local point = unit:GetLocation()
    return string.format('%s:%d:%d,%d:%.0f', unit:GetUnitName(), unit:GetTeam(),
        math.floor(point.x), math.floor(point.y), unit:GetHealth())
end

function M.Install(bot, config)
    if not config or not config.TraceEngineDispatch or config.TraceNativeSideActions ~= true then return end
    bot.ohaActionSubmissionObserver = function(actor, phase, method, before, receipt)
        if phase == 'before' then
            local now = DotaTime()
            if now < 0 or now > untilTime or not actor:IsAlive() or actor:IsIllusion() then return end
            local point = actor:GetLocation()
            return {at=now, mode=actor:GetActiveMode(), action=actor:GetCurrentActionType(),
                activity=actor:GetAnimActivity(), cycle=actor:GetAnimCycle(),
                attack=actor:GetLastAttackTime(), target=target(actor), x=point.x, y=point.y}
        end
        if not before then return end
        Probe.Emit(config, actor, 'native-side-api', 0,
            'seq=' .. receipt.id, 'method=' .. method,
            string.format('beforeClock=%.3f beforeMode=%d beforeAction=%d beforeActivity=%d beforeCycle=%.3f beforeAttack=%.3f beforePos=%d,%d',
                before.at, before.mode, before.action, before.activity, before.cycle, before.attack,
                math.floor(before.x), math.floor(before.y)),
            'beforeTarget=' .. before.target, 'afterTarget=' .. target(actor))
    end
    -- Mode scripts load before the engine has selected an active mode.
    -- GetActiveMode here can assert in C++; Lua pcall cannot guard that.
    print('[OHA engine] native-side-audit-config ' .. bot:GetUnitName() .. ' enabled=true until=' .. untilTime
        .. ' returnPolicy=' .. ReturnPolicy.Revision)
    -- Customization loads during drafting, before the console switches to the
    -- new match suffix. Re-emit its plain stamp here beside the module marker.
    if type(config.ValidationRuntimeStamp) == 'string' then
        print('[OHA engine] config-version ' .. config.ValidationRuntimeStamp)
    end
end

return M
