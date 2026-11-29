-- Test the real ability callback and the real idle watchdog together. A
-- recovered hero can retain fountain invulnerability until its first order.
do
    local function extract(path, first, last)
        local f = assert(io.open(path, 'rb'))
        local src = f:read('*a'); f:close()
        local a = assert(src:find(first, 1, true))
        local b = assert(src:find(last, a, true))
        return src:sub(a, b - 1)
    end
    local function yes() return true end
    local function no() return false end
    local function empty() return {} end
    local time, hp, mp, hasFountain, immune, channel = 344.67, 1, 1, true, true, false
    local cleared, skillCalls = 0, 0
    local unit = {
        IsHero = yes, IsAlive = yes, IsIllusion = no,
        IsInvulnerable = function() return immune end,
        HasModifier = function(_, name)
            return (hasFountain and name == 'modifier_fountain_invulnerability')
                or (channel and name == 'modifier_teleporting')
        end,
        DistanceFromFountain = function() return 350 end, IsRooted = no,
        GetActiveMode = function() return 8 end, GetLastAttackTime = function() return 0 end,
        GetLocation = function() return 0 end, GetAttackTarget = function() end,
        Action_ClearActions = function(_, hard) assert(not hard); cleared = cleared + 1 end,
        frameProcessTime = 0.1,
    }
    local J = {
        GetHP = function() return hp end, GetMP = function() return mp end,
        CanNotUseAction = no, IsTryingtoUseAbility = no,
        IsDefending = no, IsDoingRoshan = no, IsDoingTormentor = no, IsRetreating = yes,
        GetEnemiesNearLoc = empty, GetLastSeenEnemiesNearLoc = empty, HasQueuedAction = yes,
        IsNoAbilityIllution = no,
    }
    unit.WasRecentlyDamagedByAnyHero = no
    local env = setmetatable({bot = unit, botName = 'npc_dota_hero_dragon_knight', J = J, Customize = {ThinkLess = 0},
        BOT_MODE_WATCHER = 28, GAME_STATE_PRE_GAME = 4,
        GetGameState = function() return 5 end, DotaTime = function() return time end,
        GetBot = function() return unit end, RefreshBotHandle = no,
        GetUnitToLocationDistance = function() return 0 end,
        BotBuild = {SkillsComplement = function() skillCalls = skillCalls + 1 end}}, {__index = _G})
    setfenv(assert(loadstring(extract('bots/FunLib/jmz_func.lua', 'function J.CheckBotIdleState()', 'local watcherExitSteps'))), env)()
    setfenv(assert(loadstring(extract('bots/ability_item_usage_generic.lua', 'function AbilityUsageThink()', 'function BuybackUsageThink()'))), env)()
    local function advance(seconds)
        for _ = 1, seconds do env.AbilityUsageThink(); time = time + 1 end
    end
    hp, mp = 0.70, 0.5
    advance(12)
    assert(cleared == 0 and not unit.ohaIdleRecoveryUntil, 'fountain recovery never interrupts rest below the HP or mana gate')
    hp, mp, channel = 1, 1, true
    advance(12)
    assert(cleared == 0 and not unit.ohaIdleRecoveryUntil, 'do not interrupt a real TP')
    channel, hasFountain = false, false
    advance(12)
    assert(cleared == 0 and not unit.ohaIdleRecoveryUntil, 'arbitrary invulnerability is not a fountain recovery')
    hasFountain = true
    advance(12)
    assert(cleared == 1 and unit.ohaIdleRecoveryUntil > time and skillCalls == 0,
        'fountain-protected recovered bot releases its stale queue without using a hero ability')
    immune, hasFountain = false, false
    advance(1)
    assert(skillCalls == 1, 'ordinary abilities remain available after leaving fountain protection')
end

print("PASS: recovered fountain bots can replan without releasing a live channel or using a hero skill.")
