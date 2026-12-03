local function read(path)
    local file = assert(io.open(path, 'rb'))
    local source = file:read('*a'):gsub('\r\n', '\n')
    file:close()
    return source
end

local function section(source, first, last)
    local start = assert(source:find(first, 1, true), first)
    local stop = assert(source:find(last, start + #first, true), last)
    return source:sub(start, stop - 1)
end

local function none() end
local function no() return false end
local function yes() return true end
local function empty() return {} end
local function distance(a, b) return math.abs(a - b) end
local strategy = read('bots/FunLib/jmz_func.lua')
local shared = section(strategy, 'function J.IsAttacking(', 'function J.IsChasingTarget(')
    .. section(strategy, 'function J.RunSideLaneCreepDrag(', 'function J.GetLaningDenyTarget(')
local roam = read('bots/mode_roam_generic.lua')
local move, attack, lane, roamMode = 2, 3, 1, 6

local function fixture()
    local s = {now=180, mode=lane, pos=0, anim=0.1, last=179, hp=630, commands={}, safe=true}
    local bot = {ohaNativeSideLaneHandoff=true}
    local enemy = {GetLocation=function() return 500 end, IsCreep=no}
    local function record(method, target)
        s.commands[#s.commands + 1] = {method, target}
    end
    function bot:Action_MoveToLocation(point) record('move', point); s.action, s.target = move, nil end
    function bot:Action_AttackUnit(target) record('attack', target); s.action, s.target = attack, target end
    function bot:Action_ClearActions() record('clear'); s.action, s.target = 0, nil end
    bot.GetUnitName = function() return 'npc_dota_hero_test' end
    bot.IsHero, bot.IsAlive, bot.IsInvulnerable, bot.IsIllusion = yes, yes, no, no
    bot.IsRooted = function() return s.rooted end
    bot.GetAttackPoint, bot.GetAttackRange = function() return 0.3 end, function() return 150 end
    bot.GetAnimActivity = function() return s.windup and 8 or 0 end
    bot.GetAnimCycle = function() return s.anim end
    bot.GetAttackTarget = function() return s.target end
    bot.GetLastAttackTime = function() return s.last end
    bot.GetActiveMode = function() return s.mode end
    bot.GetCurrentActionType = function() return s.action or 0 end
    bot.GetAssignedLane = function() return s.assigned or 3 end
    bot.GetLocation = function() return s.pos end
    bot.GetHealth = function() return s.hp end
    bot.GetCurrentMovementSpeed = function() return 300 end
    bot.GetSecondsPerAttack = function() return 1.5 end
    bot.GetNearbyTowers, bot.GetNearbyLaneCreeps, bot.GetNearbyHeroes = empty, empty, empty
    bot.NumQueuedActions = function() return s.queued or 0 end
    bot.HasModifier = function() return s.teleport end
    local J = {Customize={}, Item={GetItemCharges=function() return 0 end},
        Utils={IsBotThinkingMeaningfulAction=no, GetItemFromFullInventory=none},
        IsInLaningPhase=function() return not s.late end, IsDisabled=no, IsRetreating=no,
        CanNotUseAction=function() return s.channel end, IsValid=function(unit) return unit ~= nil end,
        IsValidHero=function(unit) return unit == enemy end, IsValidBuilding=no,
        GetNearbyHeroes=function() return {enemy} end, GetDefenseTeleportDuty=function() return s.defense end,
        GetAttackProDelayTime=function() return 0.4, 0.25 end,
        GetVisibleThreatAt=function() return s.harm or 0 end, GetCreepAttackProjectileWillRealDamage=function() return s.projectiles or 0 end,
        IsLaningUnderPressure=function() return s.pressure end, GetEnemiesNearLoc=function() return s.safe and {} or {enemy} end,
        GetLastSeenEnemiesNearLoc=empty, GetLocationToLocationDistance=distance,
        IsInRange=function(actor, target, range) return distance(actor:GetLocation(), target:GetLocation()) <= range end,
        GetSideLaneYieldPoint=function(_, _, _, _, _, _, _, current)
            if s.yield then assert(not current or current.point == s.yield); return s.yield end
        end,
        GetSideLaneReturnPoint=function(_, _, current) if s.rejoin then return current or s.rejoin end end,
        GetScreenedSideWaveSetup=none,
        GetSideLaneDuoTrade=function() if s.trade then return enemy, s.approach end end,
        GetSideLaneCreepDrag=function() if s.drag then return enemy, -330, {} end end,
        CanSpendLaneTradeTime=function() return not s.valuableDeny end,
        GetChronosphereAvoidanceLocation=function() return s.chrono end, GetShrapnelEscapeLocation=none,
        GetProperTarget=none,
    }
    local env = setmetatable({J=J, bot=bot, GetBot=function() return bot end,
        GetScriptDirectory=function() return 'bots' end, GetUnitToLocationDistance=function(unit, x) return distance(unit:GetLocation(), x) end,
        DotaTime=function() return s.now end, IsLocationPassable=function() return s.safe end, IsLocationVisible=yes,
        TOWER_TOP_1=11, TOWER_TOP_2=12, TOWER_MID_1=13, TOWER_MID_2=14, TOWER_BOT_1=15, TOWER_BOT_2=16,
        LANE_TOP=1, LANE_BOT=3, LANE_MID=2, BOT_MODE_LANING=lane, BOT_MODE_ROAM=roamMode,
        BOT_MODE_NONE=0, BOT_MODE_DESIRE_NONE=0, BOT_MODE_DESIRE_ABSOLUTE=1,
        BOT_ACTION_TYPE_MOVE_TO=move, BOT_ACTION_TYPE_ATTACK=attack, ACTIVITY_ATTACK=8, ACTIVITY_ATTACK2=9,
        ConsiderUseTango=function() return 0 end, TinkerWaitInBaseAndHeal=no, ConsiderHeroMoveOutsideFountain=no,
        ConsiderHeroSpecificRoaming={}, ConsiderGeneralRoamingInConditions=none, EndLaneGank=none,
        Customize=J.Customize,
    }, {__index=_G})
    local owner = dofile('bots/FunLib/action_owner.lua')
    owner.Install(bot)
    J.CurrentActionSubmission, J.IssueOwnedAction, J.CancelOwnedAction = owner.Current, owner.Issue, owner.Cancel
    setfenv(assert(loadstring(shared)), env)()
    local handoff
    env.require = function(path)
        if path == 'bots/FunLib/jmz_func' then return J end
        assert(path == 'bots/FunLib/native_side_lane_handoff', path)
        return handoff
    end
    handoff = setfenv(assert(loadfile('bots/FunLib/native_side_lane_handoff.lua')), env)()
    setfenv(assert(loadstring('local nativeSideTaskSelected, roamExecutor\n'
        .. section(roam, 'function GetDesireHelper()', 'function ThinkIndividualRoaming()')
        .. section(roam, 'function OnEnd()', 'function IsInHealthyState()'))), env)()
    s.bot, s.enemy, s.owner, s.handoff, s.env = bot, enemy, owner, handoff, env
    return s
end

local function selectRoam(s)
    assert(s.env.GetDesireHelper() > 0)
    s.mode = roamMode
    s.env.Think()
end

for _,team in ipairs({2,3}) do
    local s = fixture()
    s.rejoin = 450
    s.target = {IsCreep=yes, GetTeam=function() return team end}
    s.windup, s.action = true, attack
    assert(s.handoff.ProtectsWindup(s.bot) and s.env.GetDesireHelper() == 0 and #s.commands == 0,
        'both a native last hit and a native deny veto Roam before selection')
    s.anim = .55
    assert(not s.handoff.ProtectsWindup(s.bot), 'backswing neither holds the task nor waits for projectile impact')
    selectRoam(s)
    assert(#s.commands == 1 and s.commands[1][2] == 450)
end

do
    local s = fixture()
    s.rejoin = 450
    assert(s.env.GetDesireHelper() == 0.84 and not s.bot.ohaNativeSideLaneTask and #s.commands == 0)
    s.target, s.windup, s.action, s.mode = {IsCreep=yes}, true, attack, roamMode
    s.env.Think()
    assert(#s.commands == 0, 'a native windup begun between the vote and selected Think cannot be replaced')
    s.harm, s.pressure, s.yield = s.hp, true, -360
    assert(not s.handoff.ProtectsWindup(s.bot), 'a lethal exposure does not protect a swing')
    selectRoam(s)
    assert(s.commands[1][2] == -360, 'the same selected executor permits a qualified emergency exit')
end

do
    local s = fixture()
    s.rejoin = 450
    selectRoam(s)
    local task = assert(s.bot.ohaNativeSideLaneTask)
    s.now, s.pos = s.now + 0.5, 200
    selectRoam(s)
    assert(#s.commands == 1 and s.bot.ohaNativeSideLaneTask == task, 'fresh path validation keeps the original receipt and deadline')
    s.pos = 390
    selectRoam(s)
    assert(#s.commands == 1 and not s.bot.ohaNativeSideLaneTask and s.env.GetDesireHelper() == 0,
        'arrival cedes the lane without clearing or immediately bidding again')
end

do
    local s = fixture()
    s.rejoin = 450
    selectRoam(s)
    s.now = s.bot.ohaNativeSideLaneTask.expires + 0.1
    selectRoam(s)
    assert(s.commands[2][1] == 'clear' and not s.bot.ohaNativeSideLaneTask, 'only the expired owned move is stopped')
    s.now = s.now + 2
    selectRoam(s)
    local newer = s.owner.Issue(s.bot, 'other-mode', 'Action_AttackUnit', s.enemy, true)
    selectRoam(s)
    assert(#s.commands == 4 and not s.bot.ohaNativeSideLaneTask and s.owner.Current(s.bot) == newer,
        'a newer submission survives task release')
    s.defense = true
    assert(s.env.GetDesireHelper() == 0, 'assigned defense has priority')
end

do
    local s = fixture()
    s.drag, s.valuableDeny = true, true
    assert(s.env.GetDesireHelper() == 0, 'an imminent valuable deny keeps the swing for native laning')
    s.valuableDeny = false
    selectRoam(s)
    assert(s.commands[1][1] == 'attack' and s.bot.ohaNativeSideLaneTask.dragPending)
    s.now = s.now + .1
    selectRoam(s)
    assert(s.commands[2][1] == 'move' and s.commands[2][2] == -330 and not s.bot.ohaNativeSideLaneTask.dragPending)
    s.pos = -330
    selectRoam(s)
    assert(#s.commands == 2 and not s.bot.ohaNativeSideLaneTask)
end

do
    local s = fixture()
    s.trade, s.approach = true, 365
    selectRoam(s)
    assert(s.commands[1][1] == 'move')
    s.pos, s.approach = 365, nil
    selectRoam(s)
    assert(s.commands[2][1] == 'attack' and s.commands[2][2] == s.enemy)
    selectRoam(s)
    assert(#s.commands == 2, 'the trade does not reissue during its attack animation')
    s.last = s.now
    selectRoam(s)
    assert(#s.commands == 2 and not s.bot.ohaNativeSideLaneTask, 'one released hero attack ends the short task')
end

print('PASS: native side lane keeps last-hit and deny windups, preserves urgent exits and returns after one owned task')
