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
local returnRoute = section(strategy, 'function J.GetSideLaneReturnPoint(', '-- Yield just enough ground')
local roam = read('bots/mode_roam_generic.lua')
local move, attack, lane, roamMode, watcher = 2, 3, 1, 6, 28

local function fixture(beforeInstall)
    local s = {now=180, mode=lane, pos=0, anim=0.1, last=179, hp=630, commands={}, safe=true, pressure=false}
    local bot = {ohaNativeSideLaneHandoff=true}
    local enemy = {GetLocation=function() return 500 end, IsCreep=no}
    local function record(method, target)
        s.commands[#s.commands + 1] = {method, target}
    end
    function bot:Action_MoveToLocation(point) record('move', point); s.action, s.target = move, nil end
    function bot:Action_MoveDirectly(point) record('direct', point); s.action, s.target = 5, nil end
    function bot:Action_AttackUnit(target) record('attack', target); s.action, s.target = attack, target end
    function bot:Action_ClearActions() record('clear'); s.action, s.target = 0, nil end
    bot.GetUnitName = function() return 'npc_dota_hero_test' end
    bot.IsHero, bot.IsAlive, bot.IsInvulnerable, bot.IsIllusion = yes, yes, no, no
    bot.IsRooted = function() return s.rooted end
    bot.IsDisarmed = function() return s.disarmed == true end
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
    bot.HasModifier = function(_, name) return name=='modifier_teleporting' and s.teleport end
    local J = {Customize={}, Item={GetItemCharges=function() return 0 end},
        Utils={IsBotThinkingMeaningfulAction=no, GetItemFromFullInventory=none},
        IsInLaningPhase=function() return not s.late end, IsDisabled=no, IsRetreating=no, IsCore=yes,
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
        GetLaningLastHitTarget=none, GetLaningAttackDamage=function() return 60 end,
        GetLaningDenyTarget=none,
        GetAttackRangeToTarget=dofile('bots/FunLib/attack_timing.lua').Reach,
        GetLaningResourceStep=function(_, _, _, _, point) return s.safe and point or nil end,
        GetSideTowerResidentShot=none, GetTowerRangedPrepareStep=none,
        GetSideLaneDuoTrade=function() if s.trade then return enemy, s.approach end end,
        GetSideLaneCreepDrag=function() if s.drag then return enemy, -330, {} end end,
        CanSpendLaneTradeTime=function() return not s.valuableDeny end,
        GetChronosphereAvoidanceLocation=function() return s.chrono end, GetShrapnelEscapeLocation=none,
        GetProperTarget=none,
    }
    local env = setmetatable({J=J, bot=bot, GetBot=function() return bot end,
        GetScriptDirectory=function() return 'bots' end, GetUnitToLocationDistance=function(unit, x) return distance(unit:GetLocation(), x) end,
        DotaTime=function() return s.now end, IsLocationPassable=function() return s.safe end, IsLocationVisible=yes,
        Clamp=function(value, low, high) return math.max(low, math.min(high, value)) end,
        GetGameMode=function() return s.gameMode or 1 end, GAMEMODE_1V1MID=21, GAMEMODE_MO=23,
        TOWER_TOP_1=11, TOWER_TOP_2=12, TOWER_MID_1=13, TOWER_MID_2=14, TOWER_BOT_1=15, TOWER_BOT_2=16,
        TEAM_RADIANT=2, LANE_TOP=1, LANE_BOT=3, LANE_MID=2, BOT_MODE_LANING=lane, BOT_MODE_ROAM=roamMode,
        BOT_MODE_NONE=0, BOT_MODE_WATCHER=watcher, BOT_MODE_DESIRE_NONE=0, BOT_MODE_DESIRE_ABSOLUTE=1,
        BOT_ACTION_TYPE_IDLE=1, BOT_ACTION_TYPE_MOVE_TO=move, BOT_ACTION_TYPE_MOVE_TO_DIRECTLY=5,
        BOT_ACTION_TYPE_ATTACK=attack, ACTIVITY_ATTACK=8, ACTIVITY_ATTACK2=9,
        ConsiderUseTango=function() return 0 end, TinkerWaitInBaseAndHeal=no, ConsiderHeroMoveOutsideFountain=no,
        ConsiderHeroSpecificRoaming={}, EndLaneGank=none,
        FindLaneGank=function() return s.gank end,
        Customize=J.Customize,
    }, {__index=_G})
    local owner = dofile('bots/FunLib/action_owner.lua')
    if beforeInstall then beforeInstall(s,bot,J,env) end
    owner.Install(bot)
    J.CurrentActionSubmission, J.IssueOwnedAction, J.CancelOwnedAction = owner.Current, owner.Issue, owner.Cancel
    setfenv(assert(loadstring(shared)), env)()
    local handoff
    env.require = function(path)
        if path == 'bots/FunLib/jmz_func' then return J end
        if path == 'bots/FunLib/side_lane_return' then return dofile('bots/FunLib/side_lane_return.lua') end
        if path == 'bots/FunLib/defense_selection' then return dofile('bots/FunLib/defense_selection.lua') end
        if path == 'bots/FunLib/native_side_resource' then return dofile('bots/FunLib/native_side_resource.lua') end
        if path == 'bots/FunLib/opening_rune' then return {Target=function() return s.rune end} end
        if path == 'bots/FunLib/engine_probe' then
            return {Emit=function(_, _, event, _, ...)
                s.probeEvent, s.probeDetails = event, table.concat({...}, ' ')
            end}
        end
        assert(path == 'bots/FunLib/native_side_lane_handoff', path)
        return handoff
    end
    handoff = setfenv(assert(loadfile('bots/FunLib/native_side_lane_handoff.lua')), env)()
    env.ConsiderGeneralRoamingInConditions = function() return env.ActualGankDesire() end
    setfenv(assert(loadstring('local nativeSideTaskSelected, roamExecutor\n'
        .. section(roam, 'function GetDesireHelper()', 'function ThinkIndividualRoaming()')
        .. section(roam, 'function ActualGankDesire()', 'ThinkLaneGank = function()')
        .. section(roam, 'function OnEnd()', 'function IsInHealthyState()'))), env)()
    s.bot, s.enemy, s.owner, s.handoff, s.env = bot, enemy, owner, handoff, env
    return s
end

local function selectRoam(s)
    assert(s.env.GetDesireHelper() > 0)
    s.mode = roamMode
    s.env.Think()
end

do
    local s=fixture()
    s.env.J.Customize.TraceEngineDispatch=true
    local observe=setfenv(assert(loadstring(section(read('bots/FunLib/native_side_lane_handoff.lua'),
        'local function trace(', 'local function laneTask(')..'\nreturn trace')),s.env)()
    local visible=true
    local creep={CanBeSeen=function() return visible end,
        GetLocation=function() assert(visible);return {x=395,y=0} end,
        GetUnitName=function() assert(visible);return 'npc_dota_creep_badguys_ranged' end,
        GetHealth=function() assert(visible);return 70 end,
        GetBoundingRadius=function() assert(visible);return 16 end}
    s.bot.GetBoundingRadius=function() return 24 end
    s.env.GetUnitToUnitDistance=function(_,target) assert(visible and target==creep);return 345 end
    s.env.GetUnitToLocationDistance=function(_,point) return point.x end
    observe(s.bot,'order','stage','move',{id=1},{x=265,y=0},nil,creep)
    assert(s.probeDetails:find('resourcePos=395,0 resourceHP=70 resourceDistance=395',1,true)
        and #s.commands==0,'visible resource diagnostics record the real candidate without issuing an action')
    assert(s.probeDetails:find('unitDistance=345.0 attackRange=150 selfHull=24.0 targetHull=16.0',1,true),
        'diagnostics keep distinct engine distance, point distance, attack range and public hulls without assuming their contract')
    creep.GetBoundingRadius=function() error('unsupported engine getter') end
    observe(s.bot,'order','stage','move',{id=1},{x=265,y=0},nil,creep)
    assert(s.probeDetails:find('targetHull=-1.0',1,true) and #s.commands==0,
        'a failed optional radius getter stays unknown and cannot break or change the live order')
    visible=false
    observe(s.bot,'release','stage','resource-gone',{id=1},{x=265,y=0},nil,creep)
    assert(not s.probeDetails:find('resourcePos=',1,true) and #s.commands==0,
        'release diagnostics do not read hidden target coordinates, name or health')
    s.env.J.Customize.TraceEngineDispatch=false
    s.bot.GetBoundingRadius=function() error('disabled diagnostics must not query geometry') end
    observe(s.bot,'order','stage','move',{id=1},{x=265,y=0},nil,creep)
    assert(#s.commands==0)
end

for _, side in ipairs({1, 3}) do
    local s = fixture()
    s.now,s.assigned,s.action=503.67,side,1
    s.env.BOT_ACTION_TYPE_IDLE=1
    local creep={IsCreep=yes,CanBeSeen=yes,GetLocation=function() return 395 end,
        GetHealth=function() return 70 end}
    s.bot.GetNearbyLaneCreeps=function() return {creep} end
    s.env.J.GetLaningAttackDamage=function() return 60 end
    s.env.J.GetLaningLastHitTarget=function()
        return creep,true,false,true,265
    end
    -- Qualified production picker output, with the real picker/safety already
    -- covered by its consumer tests. The missing boundary is native dispatch:
    -- a wave within 600 is handed back, yet the idle core is outside 150 range.
    assert(s.env.GetDesireHelper()>0 and #s.commands==0,
        'an idle native core must consume a safe short resource approach before handing the final hit to the engine')
    selectRoam(s)
    assert(#s.commands==1 and s.commands[1][1]=='move' and s.commands[1][2]==265,
        'the selected sole executor moves to the qualified point without issuing a Lua attack')
end

local function resourceFixture()
    local s=fixture()
    s.now,s.action,s.resourceX,s.resourcePoint=503.67,1,395,265
    s.resourceAvailable,s.resourceVisible=true,true
    local creep={IsCreep=yes,CanBeSeen=function() return s.resourceVisible end,
        GetLocation=function() return s.resourceX end}
    s.bot.GetNearbyLaneCreeps=function() return {creep} end
    s.env.J.GetLaningLastHitTarget=function()
        if s.resourceAvailable then return creep,true,false,true,s.resourcePoint end
    end
    s.resource=creep
    return s
end

local function preciseResourceFixture()
    local s=resourceFixture()
    s.resourceX,s.resourcePoint=205,35
    s.env.BOT_ACTION_TYPE_MOVE_TO_DIRECTLY=5
    s.env.J.Customize.TestSideLanePreciseResourceMove=true
    s.env.J.GetLaneResourcePrecisionMethod=function(_,point)
        assert(point==s.resourcePoint)
        if s.duringCorridor then s.duringCorridor() end
        return s.originalMethod and 'Action_MoveToLocation' or 'Action_MoveDirectly',{reason='fixture-corridor'}
    end
    return s
end

for _,action in ipairs({move,attack,5}) do
    local s=resourceFixture();s.action=action
    s.env.BOT_ACTION_TYPE_MOVE_TO_DIRECTLY=5
    s.env.J.GetLaningLastHitTarget=none
    local queries=0
    s.env.J.GetScreenedSideWaveSetup=function()
        queries=queries+1;return s.resourcePoint,s.resource
    end
    assert(s.handoff.Desire(s.bot)==nil and queries==0 and #s.commands==0,
        'a screened resource proposal must not steal an already active native move or attack')
end

do
    local s=resourceFixture()
    s.env.J.GetLaningLastHitTarget=none
    s.env.J.GetScreenedSideWaveSetup=function() return s.resourcePoint,s.resource end
    selectRoam(s)
    local task=assert(s.bot.ohaNativeSideLaneTask);local expires=task.expires
    s.now=s.now+.1;selectRoam(s)
    assert(#s.commands==1 and s.bot.ohaNativeSideLaneTask==task and task.expires==expires,
        'the idle-only acquisition guard must not reject continuation of its own screened move')
end

do
    local s=preciseResourceFixture()
    selectRoam(s)
    local task=assert(s.bot.ohaNativeSideLaneTask)
    assert(#s.commands==1 and s.commands[1][1]=='direct' and s.commands[1][2]==35,
        'R230: the selected native 35-unit resource step must consume the shared precision method')
    local expires=task.expires
    s.now=s.now+.1;selectRoam(s)
    assert(#s.commands==1 and s.bot.ohaNativeSideLaneTask==task and task.expires==expires,
        'an owned direct stage keeps its single submission and original deadline')
    s.resourceVisible=false;selectRoam(s)
    assert(#s.commands==2 and s.commands[2][1]=='clear' and not s.bot.ohaNativeSideLaneTask,
        'fresh invalidity cancels only the exact owned direct stage')
end

for _,change in ipairs({'risk','target','point','purpose','native-deny','queue','cast','windup','teleport','mode','new-order','late'}) do
    local s=preciseResourceFixture()
    s.duringCorridor=function()
        if change=='risk' then s.safe=false end
        if change=='target' then s.resourceVisible=false end
        if change=='point' then s.resourcePoint=75 end
        if change=='purpose' then
            s.env.J.GetLaningLastHitTarget=none
            s.env.J.GetScreenedSideWaveSetup=function() return s.resourcePoint,s.resource end
        end
        if change=='native-deny' then s.env.J.GetLaningDenyTarget=function() return s.enemy end end
        if change=='queue' then s.queued=1 end
        if change=='cast' then s.channel=true end
        if change=='windup' then s.windup,s.target=true,s.resource end
        if change=='teleport' then s.teleport=true end
        if change=='mode' then s.mode=lane end
        if change=='new-order' then s.owner.Issue(s.bot,'new-owner','Action_MoveToLocation',-100) end
        if change=='late' then s.now=601 end
    end
    selectRoam(s)
    assert(#s.commands==(change=='new-order' and 1 or 0) and not s.bot.ohaNativeSideLaneTask,
        'precision observation changing '..change..' must not authorize a stale resource order')
end

do
    local s=preciseResourceFixture();s.originalMethod=true
    selectRoam(s)
    assert(#s.commands==1 and s.commands[1][1]=='move',
        'an unavailable precise corridor retains the original pathfinding API')
    s=preciseResourceFixture();s.originalMethod=true;s.duringCorridor=function() s.safe=false end
    selectRoam(s)
    assert(#s.commands==0,'a failed corridor observation still requires fresh original qualification')
    s=preciseResourceFixture();selectRoam(s)
    local old=s.bot.ohaNativeSideLaneTask
    s.owner.Issue(s.bot,'new-owner','Action_MoveDirectly',-100)
    s.resourceVisible=false;selectRoam(s)
    assert(#s.commands==2 and not s.bot.ohaNativeSideLaneTask,
        'a replaced direct order is not cleared or overwritten by the old resource task')
    s=preciseResourceFixture();s.action=5;s.mode=lane
    assert(s.handoff.OwnsLaneWork(s.bot)==true,'real native direct movement retains Lane work')
    s.mode=roamMode
    local owns,reason=s.handoff.OwnsLaneWork(s.bot)
    assert(not owns and reason=='other-active-work','another mode direct movement cannot be reclaimed as idle Lane')
end

do
    local s=resourceFixture()
    s.bot.CanBeSeen=yes
    s.bot.GetBoundingRadius=function() return 24 end
    s.resource.GetBoundingRadius=function() return 16 end
    s.resourceX,s.resourcePoint=181.3,51.3
    assert(s.env.GetDesireHelper()==0 and #s.commands==0,
        'R223: a 150-range core with public 24/16 radii already owns the creep at 181.3 and must not receive an extra approach Move')
    s.resourceX,s.resourcePoint=395,265
    selectRoam(s)
    local task=assert(s.bot.ohaNativeSideLaneTask)
    s.pos,s.now=210,s.now+.5
    selectRoam(s)
    assert(not s.bot.ohaNativeSideLaneTask and #s.commands==2 and s.commands[2][1]=='clear',
        'real 185-unit native contact returns only the owned move without waiting to reach the old 150-unit endpoint')
    assert(task.point==265 and task.expires>s.now,'native contact does not renew or expire the original endpoint')
end

for _,purpose in ipairs({'screen','tower-shot','tower-prepare'}) do
    local s=resourceFixture()
    s.bot.CanBeSeen=yes
    s.bot.GetBoundingRadius=function() return 24 end
    s.resource.GetBoundingRadius=function() return 16 end
    s.resourceX,s.resourcePoint=181.3,51.3
    s.env.J.GetLaningLastHitTarget=none
    if purpose=='screen' then
        s.env.J.GetScreenedSideWaveSetup=function() return s.resourcePoint,s.resource end
    else
        local tower={}
        s.bot.GetNearbyTowers=function() return {tower} end
        s.env.J.IsValidBuilding=function(t) return t==tower end
        if purpose=='tower-shot' then
            s.env.J.GetSideTowerResidentShot=function() return s.resource,s.resourcePoint end
        else
            s.env.J.GetTowerRangedPrepareStep=function() return s.resourcePoint,s.resource end
        end
    end
    assert(s.env.GetDesireHelper()==0 and #s.commands==0,
        'every native resource acquisition shares actual contact rather than dispatching an unnecessary '..purpose..' move')
end

for _,lost in ipairs({'hidden','gone'}) do
    local s=resourceFixture()
    s.env.J.GetLaningLastHitTarget=none
    s.resourceVisible=false
    s.resource.GetLocation=function() error('stale screened target must not supply coordinates') end
    s.env.J.GetScreenedSideWaveSetup=function()
        return s.resourcePoint,lost=='hidden' and s.resource or nil
    end
    assert(s.env.GetDesireHelper()==0 and #s.commands==0,
        'a screened proposal with a '..lost..' resource cannot acquire native movement ownership')
end

do
    local s=resourceFixture()
    selectRoam(s)
    local friendly={IsCreep=yes,CanBeSeen=yes,GetLocation=function() return 100 end}
    s.bot.GetNearbyLaneCreeps=function(_,_,enemy) return enemy and {s.resource} or {friendly} end
    s.env.J.GetLaningDenyTarget=function(_,wave) assert(wave[1]==friendly);return friendly end
    selectRoam(s)
    assert(not s.bot.ohaNativeSideLaneTask and #s.commands==2 and s.commands[2][1]=='clear',
        'a fresh real native deny window releases only the owned resource Move before the old route expires')
end

do
    local s=resourceFixture()
    s.rejoin=800
    s.env.J.GetLaningDenyTarget=function() return {IsCreep=yes} end
    assert(s.env.GetDesireHelper()==0 and #s.commands==0,
        'a qualified farther enemy-wave return cannot take ownership over an immediate friendly deny')
end

do
    local s=resourceFixture()
    s.rejoin=800
    selectRoam(s)
    assert(s.bot.ohaNativeSideLaneTask.kind=='rejoin')
    s.env.J.GetLaningDenyTarget=function() return {IsCreep=yes} end
    selectRoam(s)
    assert(not s.bot.ohaNativeSideLaneTask and #s.commands==2 and s.commands[2][1]=='clear',
        'a newly eligible native deny releases the still-owned rejoin Move without a Lua attack')
end

do
    local s=resourceFixture()
    selectRoam(s)
    local original=assert(s.bot.ohaNativeSideLaneTask)
    s.pos,s.now,s.resourceX,s.resourcePoint=200,s.now+0.5,400,270
    selectRoam(s)
    assert(#s.commands==1 and s.bot.ohaNativeSideLaneTask==original and original.point==265,
        'resource continuation retains the actual endpoint and original deadline through a sub-85-unit remainder')
    s.pos,s.resourceX=230,380
    selectRoam(s)
    assert(not s.bot.ohaNativeSideLaneTask and s.commands[2][1]=='clear',
        'contact returns the final hit to native without issuing a Lua attack')
end

for _,failure in ipairs({'danger','hidden','unavailable','expired'}) do
    local s=resourceFixture()
    selectRoam(s)
    if failure=='danger' then s.safe=false
    elseif failure=='hidden' then s.resourceVisible=false
    elseif failure=='unavailable' then s.resourceAvailable=false
    else s.now=s.bot.ohaNativeSideLaneTask.expires+0.1 end
    selectRoam(s)
    assert(#s.commands==2 and s.commands[2][1]=='clear' and not s.bot.ohaNativeSideLaneTask,
        'resource failure releases only its still-owned move: '..failure)
end

do
    local s=resourceFixture()
    selectRoam(s)
    local newer=s.owner.Issue(s.bot,'other-mode','Action_AttackUnit',s.enemy,true)
    selectRoam(s)
    assert(#s.commands==2 and s.owner.Current(s.bot)==newer and not s.bot.ohaNativeSideLaneTask,
        'resource cleanup cannot clear a newer real submission')
end

do
    local s=resourceFixture()
    assert(s.env.GetDesireHelper()>0)
    s.mode,s.target,s.windup,s.action=roamMode,s.resource,true,attack
    s.env.Think()
    assert(#s.commands==0 and not s.bot.ohaNativeSideLaneTask,
        'a native last hit begun after the resource vote survives the selected executor')
end

for _,gate in ipairs({'channel','teleport','defense','rooted','queued'}) do
    local s=resourceFixture()
    s[gate]=gate=='queued' and 1 or true
    assert(s.env.GetDesireHelper()==0 and #s.commands==0,
        'resource acquisition cannot override priority work: '..gate)
end

do
    local s=resourceFixture()
    s.action=move
    assert(s.env.GetDesireHelper()==0 and #s.commands==0,
        'a useful native move is not replaced merely because a short resource route exists')
    s.action=1
    s.env.J.GetLaningResourceStep=none
    assert(s.env.GetDesireHelper()==0 and #s.commands==0,
        'a picker candidate without a qualified route grants no movement authority')
    s.env.J.GetLaningLastHitTarget=function() return s.resource,false end
    s.trade=true
    assert(s.env.GetDesireHelper()==0,
        'an in-range native resource takes precedence over optional trade work')
    s.env.J.GetLaningLastHitTarget=function() return nil,false,true end
    assert(s.env.GetDesireHelper()==0,
        'an imminent reserved native resource window also stays with the engine')
end

local function firstWave(side)
    local s = fixture()
    local env, bot = s.env, s.bot
    local J = env.J
    -- R206 0:03.67: the core is on Watcher, far from its first wave, with
    -- no local fight, casting, or queued command preventing the return.
    s.now, s.mode, s.assigned = 3.67, watcher, side
    s.anchor = side == env.LANE_TOP and -4290 or 4290
    local tower = {GetLocation=function() return s.anchor end}
    bot.GetTeam = function() return s.team or 2 end
    bot.DistanceFromFountain = function() return 4500 end
    bot.WasRecentlyDamagedByAnyHero = no
    J.IsCore, J.GetHP, J.IsModeTurbo = yes, function() return 1 end, no
    J.IsValidBuilding = function(unit) return unit == tower end
    J.GetLanePartner, J.IsValidHero, J.GetNearbyHeroes = none, no, empty
    J.VectorTowards = function(a, b, d) return a + (b > a and d or -d) end
    J.AdjustLocationWithOffsetTowardsFountain = function(point, d) return J.VectorTowards(point, 0, d) end
    env.GetTower = function(team, id)
        if team == (s.team or 2) and id == (side == env.LANE_TOP and env.TOWER_TOP_1 or env.TOWER_BOT_1) then return tower end
    end
    env.GetOpposingTeam = function() return s.team == 3 and 2 or 3 end
    env.GetUnitList = empty
    env.GetLaneFrontLocation = function() return s.anchor end
    env.GetAmountAlongLane = function(_, point)
        return {amount=point * (side == env.LANE_TOP and -1 or 1) * (s.team == 3 and -1 or 1), distance=0}
    end
    env.GetUnitToUnitDistance = function(a, b) return distance(a:GetLocation(), b:GetLocation()) end
    env.IsLocationVisible = function() return not s.fog end
    setfenv(assert(loadstring(returnRoute)), env)()
    return s
end

do
    -- R231 6:28.07: approximately 11,000 units at observed 355 speed.
    -- Check the real assigned move against its real executor deadline.
    local s=firstWave(3)
    s.now,s.mode,s.anchor,s.pos=388.07,lane,11000,0
    s.bot.DistanceFromFountain=function()return 200 end
    s.bot.GetCurrentMovementSpeed=function()return 355 end
    s.env.J.GetMP=function()return 1 end
    selectRoam(s)
    local task=assert(s.bot.ohaNativeSideLaneTask)
    assert(distance(s.pos,task.point)/355+0.8<=task.expires-s.now+0.0001,
        'native return leg must fit its unchanged action deadline')
end

for _, side in ipairs({1, 3}) do
    for _, team in ipairs({2, 3}) do
        local s = firstWave(side)
        s.team, s.now, s.pos = team, 29.63, s.anchor * 1.55
        -- R217: after reaching the first-wave meeting area, the temporary
        -- absence of an eligible visible wave sent DK 3,000 units backwards.
        assert(s.env.GetDesireHelper() == 0 and #s.commands == 0,
            'no visible wave cannot recall a core already beyond its own tower')
        s.pos = 0
        selectRoam(s)
        local task = assert(s.bot.ohaNativeSideLaneTask)
        s.pos, s.now = s.anchor * 1.55, s.now + 1
        selectRoam(s)
        assert(not s.bot.ohaNativeSideLaneTask and #s.commands == 2 and s.commands[2][1] == 'clear',
            'continuation releases its own obsolete return instead of sending the hero back')
        assert(s.env.GetDesireHelper() == 0 and task.order ~= nil,
            'after release native laning keeps the already reached lane')
    end
end

for _,side in ipairs({1,3}) do
    local s = firstWave(side)
    assert(s.env.ActualGankDesire() == 0, 'the production gank picker returns zero when no work exists')
    assert(s.env.GetDesireHelper() > 0.476 and #s.commands == 0,
        'a safe first-wave return must beat the observed Watcher bid without voting a move')
    selectRoam(s)
    local firstLeg = s.bot.ohaNativeSideLaneTask
    assert(#s.commands == 1 and s.commands[1][1] == 'move' and firstLeg.returnGoal == s.anchor
        and s.commands[1][2] * s.anchor > 0
        and distance(s.pos, firstLeg.point) / s.bot:GetCurrentMovementSpeed() + 0.8 <= firstLeg.expires-s.now+0.0001,
        'the selected executor walks a finite leg toward the correct side tower')
    s.now, s.pos = s.now + 2, s.anchor / 8
    selectRoam(s)
    assert(#s.commands == 1, 'the route keeps its submission while the bot is making progress')
    s.now, s.pos = 15.67, s.anchor * 0.9
    local _, _, _, handoff = s.env.J.GetSideLaneReturnPoint(s.bot, side, s.anchor, true)
    assert(handoff == 'tower-covered', 'reaching tower cover is distinguished from losing the route')
    selectRoam(s)
    assert(not s.bot.ohaNativeSideLaneTask and s.env.GetDesireHelper() == 0,
        'reaching the tower cover yields back to native laning')
end

for _, side in ipairs({1, 3}) do
    for _, team in ipairs({2, 3}) do
        local s = firstWave(side)
        local env, bot = s.env, s.bot
        local outward = side == env.LANE_TOP and -1 or 1
        s.team, s.now, s.pos = team, 28.83, s.anchor + outward * 2450
        local wave = {GetLocation=function() return s.anchor + outward * 3200 end,
            GetUnitName=function() return 'npc_dota_creep_test_melee' end, CanBeSeen=yes}
        local cover = {GetLocation=function() return wave:GetLocation() - outward * 200 end,
            GetUnitName=function() return 'npc_dota_creep_own_melee' end}
        env.UNIT_LIST_ENEMY_CREEPS, env.UNIT_LIST_ALLIED_CREEPS = 1, 2
        env.GetUnitList = function(kind) return kind == 1 and {wave} or {cover} end
        env.GetLaneFrontLocation = function() return wave:GetLocation() end
        env.J.IsKeyWordUnit = function(word, unit) return unit:GetUnitName():find(word, 1, true) ~= nil end
        selectRoam(s)
        local task = assert(bot.ohaNativeSideLaneTask)
        assert((task.point - s.pos) * outward > 0, 'a screened visible wave permits a forward return')
        s.now, s.pos = s.now + .1, s.pos + outward * 15
        env.J.GetEnemiesNearLoc = function(point)
            return (point - s.pos) * outward > 0 and {s.enemy} or {}
        end
        selectRoam(s)
        assert(not bot.ohaNativeSideLaneTask and #s.commands == 2 and s.commands[2][1] == 'clear',
            'a front route losing safety cannot be replanned to a rear tower from an already reached lane')
    end
end

do
    local s = firstWave(3)
    s.gank = {}
    assert(s.env.GetDesireHelper() == 0.66 and #s.commands == 0,
        'a positive general Roam task retains priority over the opening handoff')
end

do
    local s = firstWave(3)
    s.rune = 2
    assert(s.env.GetDesireHelper() == 0, 'a live assigned opening rune retains priority')
    s.rune, s.queued = nil, 1
    assert(s.env.GetDesireHelper() == 0, 'a committed queue cannot be preempted to reach wave one')
    s.queued, s.fog = 0, true
    assert(s.env.GetDesireHelper() == 0, 'an unobserved opening destination cannot bid')
    s.fog, s.gameMode = false, s.env.GAMEMODE_1V1MID
    assert(s.env.GetDesireHelper() == 0, 'the standard opening route does not override a special game mode')
    s.gameMode = 1
    assert(s.env.GetDesireHelper() > 0.476)
    s.mode, s.safe = roamMode, false
    s.env.Think()
    assert(#s.commands == 0, 'a route that becomes dangerous after the mode vote sends no order')
end

do
    local s = firstWave(1)
    s.target, s.windup, s.action = {IsCreep=yes}, true, attack
    assert(s.env.GetDesireHelper() == 0, 'an observed creep swing vetoes the opening handoff before changing native mode')
    s.target = s.enemy
    assert(s.env.GetDesireHelper() > 0.476, 'the first-wave route can still replace an optional hero attack')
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
    s.env.J.Customize.TraceEngineDispatch = true
    s.target = {IsCreep=yes, CanBeSeen=yes, GetLocation=function() return {x=100,y=0} end,
        GetUnitName=function() return 'npc_dota_creep_badguys_ranged' end,
        GetTeam=function() return 3 end, GetHealth=function() return 44 end}
    s.env.GetUnitToLocationDistance = function(_, point) return math.abs(s.pos - point.x) end
    s.windup, s.action = true, attack
    assert(s.env.GetDesireHelper() == 0 and #s.commands == 0)
    assert(s.probeEvent == 'native-side-yielded' and s.probeDetails:find('team=3 targetPos=100,0 hp=44 distance=100', 1, true),
        'the observed native swing records its actual visible target without issuing an action')
    s.target.CanBeSeen = no
    s.target.GetHealth = function() error('hidden target health must not be inspected') end
    assert(s.env.GetDesireHelper() == 0 and not s.probeDetails:find('targetPos=', 1, true),
        'a hidden native target has no health or target snapshot in diagnostics')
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
    local s = firstWave(3)
    local env = s.env
    local tier1, ownTeam = env.GetTower(2, env.TOWER_BOT_1), 2
    local tier2 = {GetLocation=function() return 1650 end}
    env.GetTower = function(team, id)
        if team ~= ownTeam then return end
        if id == env.TOWER_BOT_1 then return tier1 end
        if id == env.TOWER_BOT_2 then return tier2 end
    end
    env.J.IsValidBuilding = function(unit) return unit == tier1 or unit == tier2 end
    env.IsLocationVisible = function(point) return point == tier2:GetLocation() end
    selectRoam(s)
    local task = assert(s.bot.ohaNativeSideLaneTask)
    assert(task.point == 1650, 'the screened T2 route is available when T1 is not visible')
    s.now, s.pos = s.now + 4.5, 1451
    selectRoam(s)
    assert(s.bot.ohaNativeSideLaneTask == task and #s.commands == 1,
        'a safe owned return can finish the last 199 units of an already qualified route')
    s.now, s.pos = s.now + 0.5, 1580
    selectRoam(s)
    assert(not s.bot.ohaNativeSideLaneTask and #s.commands == 1,
        'the rear waypoint releases on arrival')
end

do
    local s = fixture()
    s.rejoin = 900
    s.env.J.GetSideLaneReturnPoint = function() return s.rejoin end
    selectRoam(s)
    local original = assert(s.bot.ohaNativeSideLaneTask)
    s.now, s.pos, s.rejoin = s.now + 1, 250, 1200
    selectRoam(s)
    assert(#s.commands == 2 and s.commands[2][1] == 'move' and s.commands[2][2] == 1200,
        'an adjusted safe return waypoint replaces the move without clearing it or rearming')
    assert(s.bot.ohaNativeSideLaneTask.expires == original.expires and not s.bot.ohaNativeSideLaneRearmAt,
        'changing waypoints cannot extend the original task or start a cooldown')
    s.rejoin = nil
    selectRoam(s)
    assert(s.commands[3][1] == 'clear' and not s.bot.ohaNativeSideLaneTask,
        'losing all safe waypoints still ends the owned move')
end

do
    local s = fixture()
    s.rejoin = 900
    s.env.J.GetSideLaneReturnPoint = function() return s.rejoin end
    selectRoam(s)
    s.now, s.pos, s.rejoin = s.now + 1, 250, 1200
    s.env.J.IssueOwnedAction = none
    selectRoam(s)
    assert(#s.commands == 2 and s.commands[2][1] == 'clear' and not s.bot.ohaNativeSideLaneTask,
        'a rejected route replacement cannot leave the abandoned move in control')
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

for _, side in ipairs({1, 3}) do
    local s = firstWave(side)
    selectRoam(s)
    local task = assert(s.bot.ohaNativeSideLaneTask)
    s.now, s.pos = s.now + 1, s.anchor * 0.1
    -- MoveToLocation delegates the actual route to native navigation. A
    -- geometric midpoint can fall in trees after an already safe detour.
    s.env.IsLocationPassable = function(point) return point == task.point end
    selectRoam(s)
    assert(s.bot.ohaNativeSideLaneTask == task and #s.commands == 1,
        'a blocked untraversed midpoint cannot cancel a progressing native route')
    local middle = (s.pos + task.point) * 0.5
    s.env.J.GetEnemiesNearLoc = function(point)
        return point == middle and {s.enemy} or {}
    end
    selectRoam(s)
    assert(not s.bot.ohaNativeSideLaneTask and s.commands[2][1] == 'clear',
        'fresh visible danger on the corridor still stops only the owned route')
    local _, _, _, _, veto = s.env.J.GetSideLaneReturnPoint(s.bot, side, task.point, true, task.returnGoal)
    assert(veto:find('visible-threat-middle', 1, true), 'a real safety refusal retains its specific cause')
end

do
    local s=fixture()
    s.action=1
    s.env.J.GetSideLaneReturnPoint=function() return nil,nil,nil,nil,'wave-outside-reach' end
    s.env.J.GetScreenedSideWaveSetup=function() return nil,nil,'partner-not-ready' end
    local calls={}
    for _,name in ipairs({'GetSideLaneYieldPoint','GetLaningLastHitTarget','GetLaningDenyTarget',
        'GetSideLaneReturnPoint','GetScreenedSideWaveSetup','GetSideLaneCreepDrag',
        'CanSpendLaneTradeTime','GetSideLaneDuoTrade','IsValidBuilding'}) do
        local original,key=s.env.J[name],name
        s.env.J[name]=function(...)
            calls[key]=(calls[key] or 0)+1
            return original(...)
        end
    end
    local function observed(enabled)
        calls={}
        s.env.J.Customize.TraceEngineDispatch=enabled
        s.env.J.Customize.TraceNativeSideActions=enabled
        s.probeEvent,s.probeDetails=nil,nil
        local desire=s.handoff.Desire(s.bot)
        assert(#s.commands==0 and not s.bot.ohaNativeSideLaneTask,
            'a work preview must not dispatch or acquire an order, including with diagnostics enabled')
        return desire,calls
    end
    local plain,plainCalls=observed(false)
    local traced,tracedCalls=observed(true)
    assert(plain==nil and traced==plain and s.probeEvent=='native-side-work-plan',
        'an idle failed succession needs its actual rejection record, without changing the returned bid')
    assert(s.probeDetails:find('rejoin=wave-outside-reach',1,true)
        and s.probeDetails:find('screen=partner-not-ready',1,true)
        and s.probeDetails:find('native=no-native-window',1,true)
        and s.probeDetails:find('trade=none',1,true),
        'the record distinguishes observed rejections from unevaluated alternatives')
    for key,n in pairs(plainCalls) do assert(tracedCalls[key]==n,'diagnostics repeated qualifier '..key) end
    for key,n in pairs(tracedCalls) do assert(plainCalls[key]==n,'diagnostics added qualifier '..key) end
    s.trade=true
    plain=observed(false)
    traced=observed(true)
    assert(plain==.78 and traced==plain and s.probeDetails:find('offer=trade',1,true),
        'a qualified successor keeps the same bid when tracing is on')
    s.env.J.GetLaningDenyTarget=function() return s.enemy end
    assert(observed(true)==nil and s.probeDetails:find('native=deny-window',1,true)
        and s.probeDetails:find('screen=not-evaluated',1,true),
        'a real native window stops planning; diagnostics must not run rejected downstream candidates')
    s.bot.ohaEngineProbeTimes={['native-side-work-plan']=s.now}
    assert(observed(true)==nil and s.probeEvent==nil,
        'a throttled preview must not format or emit another decision record')
    s.now=s.now+1
    assert(observed(true)==nil and s.probeEvent=='native-side-work-plan',
        'a fresh due sample resumes the same observed decision without a new timer')
    s.now=-1
    assert(observed(true)==nil and s.probeEvent==nil,
        'pregame planning cannot introduce an engine probe from this diagnostic')
end

print('PASS: native side lane keeps last-hit and deny windups, preserves urgent exits and returns after one owned task')

for _,side in ipairs({1,3}) do
    for _,team in ipairs({2,3}) do
        local s=firstWave(side)
        local direction=side==s.env.LANE_TOP and -1 or 1
        s.team,s.now,s.mode,s.anchor,s.pos=team,388.07,lane,direction*11000,0
        s.bot.DistanceFromFountain=function()return 200 end
        s.bot.GetCurrentMovementSpeed=function()return 355 end
        s.env.J.GetMP=function()return 1 end
        selectRoam(s)
        local task=assert(s.bot.ohaNativeSideLaneTask)
        local required=distance(s.pos,task.point)/355+0.8
        assert(required<=task.expires-s.now+0.0001,
            'native return leg must fit its unchanged action deadline')
        assert(task.returnGoal==s.anchor and task.point~=s.anchor,
            'the protected far intent must not be submitted as an impossible single move')
        local endpoint,expires=task.point,task.expires
        s.pos,s.now=direction*3000,s.now+9
        selectRoam(s)
        assert(#s.commands==1 and s.bot.ohaNativeSideLaneTask.point==endpoint
            and s.bot.ohaNativeSideLaneTask.expires==expires,
            'a progressing partial leg keeps the original endpoint, order, and deadline')
        s.pos,s.now=endpoint,s.now+1
        selectRoam(s)
        local nextLeg=assert(s.bot.ohaNativeSideLaneTask)
        assert(#s.commands==2 and nextLeg.order~=task.order and nextLeg.returnDeadline==task.returnDeadline,
            'arrival transfers the completed recovery leg to its freshly qualified successor without a Farm gap')
        local nextPoint,nextExpiry=nextLeg.point,nextLeg.expires
        s.now=s.now+2
        selectRoam(s)
        assert(s.bot.ohaNativeSideLaneTask==nextLeg and #s.commands==2 and nextLeg.point==nextPoint
            and nextLeg.expires==nextExpiry and (nextLeg.point-endpoint)*direction>0 and nextLeg.returnGoal==s.anchor,
            'a later selection retains the same new leg rather than restarting or renewing it')
    end
end
print('PASS: a recovered native core returns in finite legs without rolling endpoints or renewing its move')

for _,side in ipairs({1,3}) do
    local function recovery()
        local s=firstWave(side)
        local direction=side==s.env.LANE_TOP and -1 or 1
        s.now,s.mode,s.anchor,s.pos=388.07,lane,direction*11000,0
        s.bot.DistanceFromFountain=function()return 200 end
        s.bot.GetCurrentMovementSpeed=function()return 355 end
        s.env.J.GetMP=function()return 1 end
        return s
    end
    local s=recovery()
    s.env.IsLocationVisible=function(point)return math.abs(point)<5000 end
    local checked={}
    s.env.J.GetEnemiesNearLoc=function(point)
        checked[#checked+1]=point
        return math.abs(point)>10000 and {s.enemy} or {}
    end
    selectRoam(s)
    local task=assert(s.bot.ohaNativeSideLaneTask)
    assert(math.abs(task.point)<5000 and s.commands[1][2]==task.point,
        'only the visible qualified near leg is submitted; the distant goal is not a route certificate')
    for _,point in ipairs(checked) do
        assert(math.abs(point)<5000,'threat checks use the actual near leg, not an unexecuted distant route')
    end
    s.bot:Action_MoveToLocation(123)
    local count=#s.commands
    s.env.Think()
    assert(#s.commands==count and not s.bot.ohaNativeSideLaneTask,
        'the completed ownership handoff cannot cancel or replace a newer external move')

    s=recovery()
    s.env.IsLocationVisible=function()return false end
    assert(s.env.GetDesireHelper()==0 and #s.commands==0,
        'a hidden actual leg cannot borrow visibility from its known tower goal')
    s=recovery()
    s.bot.GetCurrentMovementSpeed=function()return 0 end
    assert(s.env.GetDesireHelper()==0 and #s.commands==0,
        'unknown or nonpositive speed cannot authorize a bounded native leg')
    s=recovery()
    assert(s.env.GetDesireHelper()>0)
    s.env.J.GetEnemiesNearLoc=function(point)
        return math.abs(point)>4000 and {s.enemy} or {}
    end
    s.mode=roamMode
    s.env.Think()
    assert(#s.commands==0 and not s.bot.ohaNativeSideLaneTask,
        'danger newly visible at the actual endpoint after voting vetoes submission')

    s=recovery()
    selectRoam(s)
    local first=s.bot.ohaNativeSideLaneTask
    local blockedEndpoint,originalExpiry=first.point,first.expires
    s.now,s.pos=s.now+12,(side==s.env.LANE_TOP and -1 or 1)*1000
    s.env.IsLocationPassable=function(point)return point~=blockedEndpoint end
    selectRoam(s)
    local replanned=assert(s.bot.ohaNativeSideLaneTask)
    assert(distance(s.pos,replanned.point)/355+0.8<=originalExpiry-s.now+0.0001
        and replanned.expires==originalExpiry,
        'a replacement leg must fit the remaining original deadline, not a fresh fourteen seconds')
end
print('PASS: finite return legs retain fog, fresh danger, speed and newer-order protections')

local function ordinarySetupFixture(side, now)
    local s=resourceFixture()
    s.assigned,s.now=side,now
    s.resourceX,s.resourcePoint=630,450
    s.env.J.GetLaningLastHitTarget=none
    s.env.J.UsesSideLaneCreepApproach=function(_,lane,purpose)
        return s.env.J.Customize.TestSideLaneCreepApproach==true
            and lane==side and purpose=='lane-setup'
    end
    s.env.J.Customize.TestSideLaneCreepApproach=true
    s.setupQueries,s.setupChecks=0,0
    s.env.J.GetLaningCreepPosition=function(_,lane,wave,tower,enemies,approaching,purpose)
        assert(lane==side and wave[1]==s.resource and purpose=='lane-setup' and not approaching)
        s.setupQueries=s.setupQueries+1
        if s.beforeSetup then s.beforeSetup() end
        return s.safe and s.resourcePoint or nil,{allow=s.safe,point=s.resourcePoint,target=s.resource}
    end
    s.env.J.QualifyLaneCreepApproach=function(_,lane,target,point,tower,enemies,purpose)
        assert(lane==side and target==s.resource and purpose=='lane-setup')
        s.setupChecks=s.setupChecks+1
        return {allow=s.safe,point=point,target=target,reason=s.safe and 'qualified' or 'damage-budget'}
    end
    return s
end

for _,side in ipairs({1,3}) do
    for _,now in ipairs({143.43,503.67}) do
        local s=ordinarySetupFixture(side,now)
        assert(s.handoff.Desire(s.bot)==0.82 and #s.commands==0,
            'ordinary qualified setup must reach the existing native resource owner before or after150')
        selectRoam(s)
        local task=assert(s.bot.ohaNativeSideLaneTask)
        assert(task.kind=='stage' and task.purpose=='ordinary-setup' and task.target==s.resource
            and #s.commands==1 and s.commands[1][1]=='move' and s.commands[1][2]==450,
            'the selected original executor dispatches one qualified ordinary position, never a Lua last hit')
        local point,expires=task.point,task.expires
        s.now,s.pos,s.resourcePoint=s.now+.2,60,520
        selectRoam(s)
        assert(s.bot.ohaNativeSideLaneTask==task and task.point==point and task.expires==expires
            and #s.commands==1 and s.setupChecks>0,
            'continuation requalifies the literal original endpoint without planning or issuing a rolling point')
        s.safe=false
        selectRoam(s)
        assert(not s.bot.ohaNativeSideLaneTask and s.commands[2][1]=='clear',
            'fresh danger cancels only the owned ordinary move')
    end
end

for _,reason in ipairs({'off','moving','attacking','queue','channel','windup','last-hit','deny','hidden','risk'}) do
    local s=ordinarySetupFixture(3,143.43)
    if reason=='off' then s.env.J.Customize.TestSideLaneCreepApproach=false end
    if reason=='moving' then s.action=move end
    if reason=='attacking' then s.action=attack end
    if reason=='queue' then s.queued=1 end
    if reason=='channel' then s.channel=true end
    if reason=='windup' then s.action,s.target,s.windup,s.anim=attack,s.resource,true,.1 end
    if reason=='last-hit' then s.env.J.GetLaningLastHitTarget=function()return s.resource,false end end
    if reason=='deny' then s.env.J.GetLaningDenyTarget=function()return s.resource end end
    if reason=='hidden' then s.resourceVisible=false end
    if reason=='risk' then s.safe=false end
    assert(not s.handoff.Desire(s.bot) and #s.commands==0,
        'ordinary setup must preserve existing scope/protection: '..reason)
end

do
    local s=ordinarySetupFixture(1,143.43)
    assert(s.handoff.Desire(s.bot))
    s.safe=false;s.mode=roamMode;s.env.Think()
    assert(#s.commands==0,'a qualification lost between bidding and selection cannot submit an ordinary move')
    s=ordinarySetupFixture(1,143.43)
    selectRoam(s);s.env.J.Customize.TestSideLaneCreepApproach=false
    selectRoam(s)
    assert(not s.bot.ohaNativeSideLaneTask and s.commands[2][1]=='clear',
        'disabling the paired creep approach switch releases its existing ordinary resource stage')
    s=ordinarySetupFixture(1,143.43)
    selectRoam(s);s.bot:Action_MoveToLocation(700)
    local count=#s.commands;s.safe=false;s.env.Think()
    assert(#s.commands==count and not s.bot.ohaNativeSideLaneTask,
        'ordinary stage cleanup cannot clear a newer external submission')
end
print('PASS: ordinary native resource setup uses the existing qualified planner and sole executor')

local function ordinaryDefenseFixture(side)
    local s=ordinarySetupFixture(side,170.93)
    s.mode=side==1 and 11 or 13
    s.env.BOT_MODE_DEFEND_TOWER_TOP,s.env.BOT_MODE_DEFEND_TOWER_BOT=11,13
    s.env.J.Customize.TestSideLaneDefenseWalk=true
    s.env.J.Customize.NativeSideLaneTaskHandoff=true
    -- Use the production Defend scope and its reciprocal call back into this
    -- actual handoff module. Only public engine observations are fixtures.
    local defend={GetFurthestBuildingOnLane=function() return {s.ownTower,1,s.defenseScope==false and 2 or 1} end}
    s.ownTower={GetLocation=function() return 0 end}
    s.env.____exports,s.env.jmz=defend,s.env.J
    s.env.Lane,s.env.Tower,s.env.nTeam={Top=1,Mid=2,Bot=3},{Top1=11,Bot1=15},2
    s.env.GetTower=function() return s.ownTower end
    s.env.IsBaseThreatActive=no
    s.env.IsValidBuildingTarget=function(target) return target==s.ownTower end
    s.env.J.IsModeTurbo=no
    s.env.J.GetHumanPing=none
    s.env.J.Utils.CountEnemyHeroesOnHighGround=function() return 0 end
    s.bot.WasRecentlyDamagedByAnyHero,s.bot.WasRecentlyDamagedByTower=no,no
    s.bot.GetActiveModeDesire=function() return .913 end
    s.bot.GetPlayerID=function() return 2 end
    s.env.BotModeDesire,s.env.SEARCH_RANGE_DEFAULT={None=0},1600
    s.env.GetLaneFrontLocation=function() return 0 end
    s.env.getDefendState=function() return {nInRangeEnemy={},nInRangeAlly={},distanceToLane={}} end
    s.env.__TS__ArrayForEach,s.env.__TS__ObjectKeys=none,empty
    s.env.GetUnitToUnitDistance=function(a,b) return distance(a:GetLocation(),b:GetLocation()) end
    s.env.J.GetEnemiesNearLoc=function() return {s.enemy,s.enemy} end
    s.env.J.AdjustLocationWithOffsetTowardsFountain=function() return -250 end
    local oldRequire=s.env.require
    s.env.require=function(path)
        if path=='bots/FunLib/aba_defend' then
            return defend
        end
        return oldRequire(path)
    end
    local source=read('bots/FunLib/aba_defend.lua')
    setfenv(assert(loadstring(
        section(source,'local function IssueDefendAction(', 'local ____dota =') ..
        section(source,'local function OuterDefenseWalkReach(', 'function ____exports.GetDefendDesireHelper(') ..
        section(source,'local function CanRunOrdinaryOuterDefense(', 'function ____exports.DefendThink(') ..
        section(source,'function ____exports.DefendThink(', 'function ____exports.OnEnd('))),s.env)()
    s.defend=defend
    return s
end

for _,side in ipairs({1,3}) do
    local s=ordinaryDefenseFixture(side)
    assert(s.handoff.Desire(s.bot)==.82 and #s.commands==0,
        'idle ordinary Defend must offer an already-qualified native resource successor')
    assert(s.handoff.OrdinaryDefenseWorkReady(s.bot,side),
        'the same offered successor must qualify ordinary defense release')
    s.defend.DefendThink(s.bot,side)
    assert(#s.commands==0,'the actual defense Think cannot send a competing rear order over this qualified successor')
    selectRoam(s)
    local task=assert(s.bot.ohaNativeSideLaneTask)
    assert(task.purpose=='ordinary-setup' and #s.commands==1,
        'the original selected Roam executor remains the only resource dispatcher after defense release')
    assert(s.handoff.OrdinaryDefenseWorkReady(s.bot,side) and #s.commands==1,
        'ordinary defense must not retake an already owned resource stage')
    s.resourceX=s.pos+150
    assert(s.handoff.OrdinaryDefenseWorkReady(s.bot,side),
        'normal resource contact keeps the final handback eligible before the owner releases it')
    selectRoam(s)
    assert(not s.bot.ohaNativeSideLaneTask,'normal contact finishes the original resource task')
    s.action=1
    assert(not s.handoff.Desire(s.bot) and s.handoff.OrdinaryDefenseWorkReady(s.bot,side),
        'native contact remains ready during the unchanged Lua rearm interval after normal release')

    s=ordinaryDefenseFixture(side);s.rejoin=1100;s.trade=true;s.drag=true
    selectRoam(s)
    assert(s.bot.ohaNativeSideLaneTask.kind=='stage' and s.commands[1][2]==450,
        'the same resource successor keeps priority after the engine selects Roam, before optional return/trade')
    local task=assert(s.bot.ohaNativeSideLaneTask);local expires=task.expires
    s.now,s.pos=s.now+.2,60
    assert(s.handoff.OrdinaryDefenseWorkReady(s.bot,side))
    selectRoam(s)
    assert(s.bot.ohaNativeSideLaneTask==task and task.expires==expires and #s.commands==1,
        'a ready held stage keeps one original point, order and deadline')

    for _,reason in ipairs({'pressure','risk','hidden','deadline','superseded','unsafe-arrival'}) do
        s=ordinaryDefenseFixture(side);selectRoam(s)
        local task=s.bot.ohaNativeSideLaneTask
        if reason=='pressure' then s.pressure=true end
        if reason=='risk' then s.safe=false end
        if reason=='hidden' then s.resourceVisible=false end
        if reason=='deadline' then s.now=task.expires end
        if reason=='superseded' then s.bot:Action_MoveToLocation(900) end
        if reason=='unsafe-arrival' then s.pos=task.point;s.pressure=true end
        local count=#s.commands
        assert(not s.handoff.OrdinaryDefenseWorkReady(s.bot,side) and #s.commands==count,
            'an invalid stage cannot be treated as a qualified defense successor: '..reason)
        s.env.Think()
        assert(not s.bot.ohaNativeSideLaneTask)
        if reason=='superseded' then
            assert(#s.commands==count,'releasing an old stage cannot cancel a newer external move')
        end
    end

    for _,kind in ipairs({'last-hit','deny','windup','native-move','native-cast'}) do
        s=ordinaryDefenseFixture(side);s.mode=lane
        if kind=='last-hit' then s.env.J.GetLaningLastHitTarget=function() return s.resource,false end end
        if kind=='deny' then s.env.J.GetLaningDenyTarget=function() return s.resource end end
        if kind=='windup' then s.action,s.target,s.windup=attack,s.resource,true end
        if kind=='native-move' then s.action=move end
        if kind=='native-cast' then s.action,s.channel=7,true end
        assert(s.handoff.OrdinaryDefenseWorkReady(s.bot,side) and not s.handoff.Desire(s.bot)
            and #s.commands==0,'ordinary defense cannot steal real native work: '..kind)
    end
end

for _,reason in ipairs({'wrong-defend-lane','mid-defend','other-mode','moving','attacking','queue','channel',
    'teleport','root','pressure','risk','hidden','off','native-off','scope','rearm'}) do
    local s=ordinaryDefenseFixture(3)
    if reason=='wrong-defend-lane' then s.mode=11 end
    if reason=='mid-defend' then s.mode=12 end
    if reason=='other-mode' then s.mode=4 end
    if reason=='moving' then s.action=move end
    if reason=='attacking' then s.action,s.target=attack,s.enemy end
    if reason=='queue' then s.queued=1 end
    if reason=='channel' then s.channel=true end
    if reason=='teleport' then s.teleport=true end
    if reason=='root' then s.rooted=true end
    if reason=='pressure' then s.pressure=true end
    if reason=='risk' then s.safe=false end
    if reason=='hidden' then s.resourceVisible=false end
    if reason=='off' then s.env.J.Customize.TestSideLaneDefenseWalk=false end
    if reason=='native-off' then s.env.J.Customize.NativeSideLaneTaskHandoff=false end
    if reason=='scope' then s.defenseScope=false end
    if reason=='rearm' then s.bot.ohaNativeSideLaneRearmAt=s.now+1 end
    assert(not s.handoff.Desire(s.bot) and not s.handoff.OrdinaryDefenseWorkReady(s.bot,3)
        and #s.commands==0,'a blocked new defense handoff cannot bid, release or issue: '..reason)
end

for _,commitment in ipairs({'tp','outer','high-ground','cover','inner','creeps'}) do
    local s=ordinaryDefenseFixture(3)
    assert(s.env.GetDesireHelper()>0)
    if commitment=='tp' then s.defense='clear' end
    if commitment=='outer' then s.bot.ohaOuterTowerHoldUntil=s.now+1;s.bot._defend={waveClearLane=3} end
    if commitment=='high-ground' then s.bot.ohaHighGroundResponse={lane=3,expires=s.now+1} end
    if commitment=='cover' then s.bot.ohaMidCover={lane=3,expires=s.now+1} end
    if commitment=='inner' then s.bot.ohaInnerHeroDefenseUntil=s.now+1 end
    if commitment=='creeps' then s.bot._ohaCreepDefenseUntil=s.now+1 end
    assert(s.handoff.HasCommittedDefense(s.bot))
    -- A selected defense mode is an acquired duty; a mere bid is tested
    -- separately and cannot poison a still-selected Roam successor.
    if commitment=='tp' or commitment=='inner' or commitment=='creeps' then s.mode=roamMode end
    s.env.Think()
    assert(#s.commands==0 and not s.bot.ohaNativeSideLaneTask,
        'a defense assignment appearing between bidding and Think prevents the resource issue: '..commitment)
    s.now=s.now+2;s.defense=nil;s.action=1
    assert(not s.handoff.HasCommittedDefense(s.bot) and s.handoff.Desire(s.bot),
        'an expired own assignment cannot block resource work indefinitely: '..commitment)
end

do
    local s=ordinaryDefenseFixture(3);s.safe=false;s.rejoin=1100;s.trade=true;s.drag=true
    assert(not s.handoff.Desire(s.bot) and not s.handoff.OrdinaryDefenseWorkReady(s.bot,3)
        and #s.commands==0,'Defend acquisition only offers resource work, never an optional return/trade/drag')
    s.defend.DefendThink(s.bot,3)
    assert(#s.commands==1 and s.commands[1][2]==-250,
        'without a successor the actual existing two-hostile defense fallback retains its order')
    s.mode=lane
    assert(s.handoff.Desire(s.bot)==.84 and #s.commands==1,
        'no qualified resource keeps the original optional return fallback in Lane')
    s=ordinaryDefenseFixture(3)
    assert(s.env.GetDesireHelper()>0)
    s.safe=false;s.mode=roamMode;s.env.Think()
    assert(#s.commands==0,'a resource qualification lost after voting cannot be borrowed at the issue boundary')
end

do
    local s=ordinaryDefenseFixture(3)
    assert(s.handoff.OrdinaryDefenseWorkReady(s.bot,3))
    local before=s.setupQueries
    s.env.J.Customize.TraceEngineDispatch=true
    local originalRequire=s.env.require
    s.env.require=function(path)
        if path=='bots/FunLib/engine_probe' then
            return {Emit=function(_,actor,event,interval,phase,ready,reason)
                assert(actor==s.bot and event=='side-defense-native-work' and interval==.7
                    and phase=='bid' and ready==true and reason=='resource-stage')
                s.logged=true
            end}
        end
        return originalRequire(path)
    end
    assert(s.handoff.OrdinaryDefenseWorkReady(s.bot,3,'bid') and s.logged
        and s.setupQueries-before==1 and #s.commands==0,
        'defense handoff diagnostics read the existing decision without another qualification or any order')
end
local function pressureRearFixture()
    local s=ordinaryDefenseFixture(3)
    s.resourceX,s.resourcePoint=400,-250
    local pick,qualify=s.env.J.GetLaningCreepPosition,s.env.J.QualifyLaneCreepApproach
    s.env.J.GetLaningCreepPosition=function(...)
        local point,decision=pick(...)
        decision.candidateSource,decision.evaluated='pressure-rear',{pressureRear=true}
        return point,decision
    end
    s.env.J.QualifyLaneCreepApproach=function(...)
        local decision=qualify(...);decision.evaluated={pressureRear=true};return decision
    end
    return s
end

do
    local s=pressureRearFixture()
    assert(not s.handoff.Desire(s.bot) and not s.handoff.OrdinaryDefenseWorkReady(s.bot,3)
        and #s.commands==0,'ordinary Defend cannot offer a qualified rear as a resource successor')
    s.mode=lane
    selectRoam(s)
    local task=assert(s.bot.ohaNativeSideLaneTask);local expires=task.expires
    assert(task.purpose=='pressure-rear' and task.point==-250 and #s.commands==1,
        'the original Lane/Roam executor still issues an actually qualified safety rear')
    assert(not s.handoff.OrdinaryDefenseWorkReady(s.bot,3),
        'a held rear does not become native resource work merely because the original order is owned')
    s.now=s.now+.1;selectRoam(s)
    assert(s.bot.ohaNativeSideLaneTask==task and task.expires==expires and #s.commands==1,
        'qualified rear continuation keeps its literal point, order and original deadline')
    s.pos=task.point
    assert(not s.handoff.OrdinaryDefenseWorkReady(s.bot,3),
        'arriving at a rear point does not certify actual native resource work')
    selectRoam(s)
    s.action,s.now=1,s.now+3
    assert(not s.handoff.Desire(s.bot) and not s.bot.ohaNativeSideLaneTask and #s.commands==1,
        'an idle core already at the rear cannot reacquire and reissue the same completed move')

    s=pressureRearFixture();s.mode=lane;selectRoam(s)
    s.env.J.GetLaningDenyTarget=function() return s.resource end
    assert(s.handoff.OrdinaryDefenseWorkReady(s.bot,3),
        'a newly eligible real native deny is a successor even while releasing a rear')
    selectRoam(s)
    assert(not s.bot.ohaNativeSideLaneTask and s.commands[2][1]=='clear',
        'the original owner releases its rear to real native work')

    s=ordinaryDefenseFixture(3);s.mode=lane;selectRoam(s)
    local original=s.bot.ohaNativeSideLaneTask
    local qualify=s.env.J.QualifyLaneCreepApproach
    s.env.J.QualifyLaneCreepApproach=function(...)
        local decision=qualify(...);decision.evaluated={pressureRear=true};return decision
    end
    assert(not s.handoff.OrdinaryDefenseWorkReady(s.bot,3),
        'a held ordinary intent cannot use its old work label after fresh qualification only permits a rear')
    selectRoam(s)
    assert(s.bot.ohaNativeSideLaneTask==original and #s.commands==1,
        'fresh safety classification does not mutate or resubmit the original owned move')

    for _,reason in ipairs({'risk','switch-off','new-order'}) do
        s=pressureRearFixture();s.mode=lane;selectRoam(s)
        if reason=='risk' then s.safe=false end
        if reason=='switch-off' then s.env.J.Customize.TestSideLaneCreepApproach=false end
        if reason=='new-order' then s.bot:Action_MoveToLocation(900) end
        local before=#s.commands
        assert(not s.handoff.OrdinaryDefenseWorkReady(s.bot,3))
        s.env.Think()
        assert(not s.bot.ohaNativeSideLaneTask,'rear release keeps its original scope and risk refusal: '..reason)
        if reason=='new-order' then
            assert(#s.commands==before,'rear cleanup cannot clear a newer external submission')
        else
            assert(s.commands[#s.commands][1]=='clear','only the original rear is released on '..reason)
        end
    end
end
print('PASS: ordinary defense and native resource ownership keep the same qualified successor across mode selection')

for _,side in ipairs({1,3}) do
    local s=resourceFixture();s.assigned=side
    s.bot.ohaNativeSideLaneRearmAt=s.now+1.5
    assert(s.handoff.Desire(s.bot)==.82 and #s.commands==0,
        'a freshly qualified lethal-on-arrival step must not wait for optional handoff rearm')
    local rearm=s.bot.ohaNativeSideLaneRearmAt
    selectRoam(s)
    local task=assert(s.bot.ohaNativeSideLaneTask);local expires=task.expires
    assert(task.purpose=='last-hit' and task.point==265 and #s.commands==1
        and s.bot.ohaNativeSideLaneRearmAt==rearm,
        'the selected original executor issues the qualified point without changing the old rearm clock')
    s.now=s.now+.1;selectRoam(s)
    assert(s.bot.ohaNativeSideLaneTask==task and task.expires==expires and #s.commands==1,
        'the acquired necessary stage continues instead of being dropped by the old cooldown next tick')
    s.resourceX=s.pos+150;selectRoam(s)
    assert(not s.bot.ohaNativeSideLaneTask and #s.commands==2 and s.commands[2][1]=='clear',
        'contact still hands the last hit to native execution after one owned move')
end

do
    local s=resourceFixture();s.resourceAvailable=false;s.rejoin=-100
    selectRoam(s);s.pos=-100;selectRoam(s)
    assert(not s.bot.ohaNativeSideLaneTask and s.bot.ohaNativeSideLaneRearmAt>s.now,
        'actual return completion establishes the existing handback cooldown')
    s.resourceAvailable,s.action=true,1
    local before=#s.commands
    assert(s.handoff.Desire(s.bot)==.82)
    selectRoam(s)
    assert(#s.commands==before+1 and s.bot.ohaNativeSideLaneTask.purpose=='last-hit',
        'an actual completed return cannot delay an independently qualified expiring creep approach')
end

for _,urgency in ipairs({false,'missing'}) do
    local s=resourceFixture();s.bot.ohaNativeSideLaneRearmAt=s.now+1.5
    s.env.J.GetLaningLastHitTarget=function()
        local urgent=urgency;if urgent=='missing' then urgent=nil end
        return s.resource,true,false,urgent,s.resourcePoint
    end
    s.env.J.GetLaningResourceStep=function() error('no urgent qualification is authorized') end
    s.env.J.GetSideLaneReturnPoint=function() error('optional return cannot enter during rearm') end
    s.env.J.GetScreenedSideWaveSetup=function() error('screen setup cannot enter during rearm') end
    s.env.J.GetSideLaneDuoTrade=function() error('optional trade cannot enter during rearm') end
    assert(not s.handoff.Desire(s.bot) and #s.commands==0,
        'nonlethal or absent urgency retains the original optional-task cooldown')
end

for _,reason in ipairs({'move','attack','queue','channel','teleport','root','pressure','risk','hidden','defense','windup','deny'}) do
    local s=resourceFixture();s.bot.ohaNativeSideLaneRearmAt=s.now+1.5
    if reason=='move' then s.action=move end
    if reason=='attack' then s.action,s.target=attack,s.enemy end
    if reason=='queue' then s.queued=1 end
    if reason=='channel' then s.channel=true end
    if reason=='teleport' then s.teleport=true end
    if reason=='root' then s.rooted=true end
    if reason=='pressure' then s.pressure=true end
    if reason=='risk' then s.safe=false end
    if reason=='hidden' then s.resourceVisible=false end
    if reason=='defense' then s.defense='clear' end
    if reason=='windup' then s.action,s.target,s.windup=attack,s.resource,true end
    if reason=='deny' then s.env.J.GetLaningDenyTarget=function() return s.resource end end
    assert(not s.handoff.Desire(s.bot) and #s.commands==0,
        'necessary approach cannot overrule existing action, native work or fresh safety refusal: '..reason)
end

do
    local s=ordinaryDefenseFixture(3)
    s.bot.ohaNativeSideLaneRearmAt=s.now+1.5
    s.env.J.GetLaningLastHitTarget=function() return s.resource,true,false,true,s.resourcePoint end
    assert(s.handoff.Desire(s.bot)==.82 and s.handoff.OrdinaryDefenseWorkReady(s.bot,3))
    s.defend.DefendThink(s.bot,3)
    assert(#s.commands==0,'ordinary defense still yields only to this fresh necessary successor')
    selectRoam(s)
    local before=#s.commands
    s.bot:Action_MoveToLocation(900);s.env.Think()
    assert(not s.bot.ohaNativeSideLaneTask and #s.commands==before+1,
        'cleanup of a necessary step cannot clear a newer external move')
    s=resourceFixture();s.bot.ohaNativeSideLaneRearmAt=s.now+1.5
    assert(s.env.GetDesireHelper()>0)
    s.safe=false;s.mode=roamMode;s.env.Think()
    assert(#s.commands==0,'a necessary step still rechecks its original qualification before selection issues it')
end
print('PASS: optional handback rearm yields to freshly qualified lethal resource approaches only')

do
    local s=resourceFixture();s.bot.ohaNativeSideLaneRearmAt=s.now+1.5
    local picker=s.env.J.GetLaningLastHitTarget;local queries=0
    s.env.J.GetLaningLastHitTarget=function(...) queries=queries+1;return picker(...) end
    assert(s.handoff.Desire(s.bot)==.82 and queries==1 and #s.commands==0)
    s.env.J.Customize.TraceEngineDispatch,s.env.J.Customize.TraceNativeSideActions=true,true
    assert(s.handoff.Desire(s.bot)==.82 and queries==2 and #s.commands==0
        and s.probeDetails:find('rearm=necessary-approach',1,true)
        and s.probeDetails:find('lastHitUrgent=true',1,true),
        'rearm diagnostics report the existing urgency decision without rerunning any picker or submitting')
end

-- R234 WK 7:36.73: a far intent lost allied vision, then every return
-- alternative failed before Farm took over. Local visibility below is an
-- explicit fixture, not a reconstructed replay vision/safety map.
local function localReturn(side,team)
    local s=firstWave(side)
    local direction=side==s.env.LANE_TOP and -1 or 1
    s.team,s.now,s.mode,s.anchor,s.pos=team,451.07,lane,direction*11000,0
    s.bot.DistanceFromFountain=function()return 200 end
    s.bot.GetCurrentMovementSpeed=function()return 355 end
    s.bot.GetCurrentVisionRange=function()return s.vision or 1800 end
    s.env.J.GetMP=function()return 1 end
    s.env.IsLocationVisible=function(point)return distance(point,s.pos)<1700 end
    return s,direction
end
local function recoveryFarm(side,team)
    local s=localReturn(side,team)
    s.mode,s.action,s.env.BOT_MODE_FARM=17,1,17
    s.env.J.Customize.NativeSideLaneTaskHandoff=true
    return s
end
for _,side in ipairs({1,3})do for _,team in ipairs({2,3})do
    local s=recoveryFarm(side,team)
    assert(s.handoff.Desire(s.bot)==.84 and #s.commands==0,
        'an idle Farm core with a qualified recovery return must offer the original Roam successor')
    local farm=read('bots/mode_farm_generic.lua')
    local helper=section(farm,'local function NativeRecoveryReturnReady()', 'local LaneResourceWindow =')
    local bidTail=section(farm,'\tif bot.ohaNativeSideLaneHandoff and NativeRecoveryReturnReady() then return BOT_MODE_DESIRE_NONE end',
        '\tRefreshFarmCamps()')
    local thinkAt=assert(farm:find('function Think()',1,true))
    local tail=farm:sub(thinkAt)
    local thinkTail=section(tail,'\tif bot.ohaNativeSideLaneHandoff and NativeRecoveryReturnReady() then return end',
        '\tif shelterFarmActive and shelterFarmTask then')
    local bid,think=setfenv(assert(loadstring(helper..'\nreturn function() '..bidTail
        ..' return .76 end,function() '..thinkTail..' return "farm-work" end')),s.env)()
    assert(bid()==0 and think()==nil and #s.commands==0,'actual Farm bid and stale Think yield only to that same executable recovery return')
    selectRoam(s)
    local task=assert(s.bot.ohaNativeSideLaneTask)
    assert(task.kind=='rejoin' and task.recoveryReturn and #s.commands==1,'the original Roam remains the only recovery-return executor')
    local expiry,order,point=task.expires,task.order,task.point
    s.now=s.now+.1
    assert(s.handoff.HasReadyRecoveryReturn(s.bot) and bid()==0 and think()==nil,
        'Farm cannot reclaim the same still-qualified held return after the mode switch')
    selectRoam(s)
    assert(#s.commands==1 and task.expires==expiry and task.order==order and task.point==point,
        'the original held return endpoint, identity and deadline are not renewed')
    s.env.J.GetSideLaneReturnPoint=function()return nil,nil,nil,nil,'new-danger' end
    assert(not s.handoff.HasReadyRecoveryReturn(s.bot) and bid()==.76 and think()=='farm-work',
        'a lost recovery route gives ordinary Farm back its work without fabricating permission')
end end
for _,kind in ipairs({'move','attack','queue','tp','cast','pressure','windup','assigned','off','late','not-recovered','no-route'})do
    local s=recoveryFarm(3,2)
    if kind=='move' then s.action=2
    elseif kind=='attack' then s.action,s.target=3,s.enemy
    elseif kind=='queue' then s.queued=1
    elseif kind=='tp' then s.teleport=true
    elseif kind=='cast' then s.channel=true
    elseif kind=='pressure' then s.pressure=true
    elseif kind=='windup' then s.windup,s.action,s.target=true,3,{IsCreep=yes}
    elseif kind=='assigned' then s.defense=true
    elseif kind=='off' then s.env.J.Customize.NativeSideLaneTaskHandoff=false
    elseif kind=='late' then s.now=600
    elseif kind=='not-recovered' then s.bot.DistanceFromFountain=function()return 6000 end
    elseif kind=='no-route' then s.env.IsLocationVisible=no end
    assert(not s.handoff.HasReadyRecoveryReturn(s.bot) and #s.commands==0,
        'recovery Farm handback cannot acquire active work or missing qualification: '..kind)
end
do
    local s=recoveryFarm(3,2)
    s.bot.DistanceFromFountain=function()return 6000 end
    s.bot.ohaSideLaneReturnUntil=s.now+20
    s.bot.ohaNativeSideLaneRearmAt=s.now+1.5
    assert(s.handoff.HasReadyRecoveryReturn(s.bot),'an existing recovery return is not the optional task rearm cooldown')
    selectRoam(s)
    assert(s.bot.ohaNativeSideLaneTask and s.bot.ohaNativeSideLaneTask.recoveryReturn and #s.commands==1,
        'recovery return keeps the same qualified successor after Farm hands back to Roam')
end
for _,side in ipairs({1,3}) do
    for _,team in ipairs({2,3}) do
        local s,direction=localReturn(side,team)
        assert(s.env.GetDesireHelper()>0 and #s.commands==0,
            'a hidden far return intent must allow a fresh visible local leg')
        selectRoam(s)
        local task=assert(s.bot.ohaNativeSideLaneTask)
        assert(s.commands[1][1]=='move' and s.commands[1][2]==task.point
            and task.point==direction*900 and task.returnGoal==s.anchor,
            'only the actual observed near leg is submitted, with the original far intent retained')
        local expires,order=task.expires,task.order
        s.now,s.pos=s.now+1,direction*300
        selectRoam(s)
        assert(#s.commands==1 and s.bot.ohaNativeSideLaneTask.order==order
            and s.bot.ohaNativeSideLaneTask.point==task.point and task.expires==expires,
            'progress retains the exact visible leg, order and original deadline without rolling the endpoint')
    end
end
do
    local s,direction=localReturn(3,2)
    s.env.IsLocationVisible=yes
    selectRoam(s)
    local original=assert(s.bot.ohaNativeSideLaneTask)
    assert(distance(s.pos,original.point)>4000,'an already visible ordinary long leg stays unchanged')
    s.now,s.pos=s.now+1,direction*355
    s.env.IsLocationVisible=function(point)return distance(point,s.pos)<1700 end
    selectRoam(s)
    local replacement=assert(s.bot.ohaNativeSideLaneTask)
    assert(#s.commands==2 and s.commands[2][1]=='move' and replacement.order~=original.order
        and replacement.point==s.pos+direction*900 and replacement.returnGoal==original.returnGoal
        and replacement.expires<=original.expires,
        'lost endpoint vision replaces only the owned route with a checked near segment inside the original deadline')
end
for _,kind in ipairs({'missing-vision','unknown-vision','failed-vision','blind','all-unseen',
    'local-danger','new-danger','visible-danger','blocked-near','expiry','queue','tp','windup'}) do
    local s=localReturn(3,2)
    if kind=='missing-vision' then s.bot.GetCurrentVisionRange=nil
    elseif kind=='unknown-vision' then s.bot.GetCurrentVisionRange=function()return 0/0 end
    elseif kind=='failed-vision' then s.bot.GetCurrentVisionRange=function()error('unavailable')end
    elseif kind=='blind' then s.vision=200
    elseif kind=='all-unseen' then s.env.IsLocationVisible=no
    elseif kind=='blocked-near' then s.env.IsLocationPassable=function(point)return distance(point,s.pos)>1800 end
    elseif kind=='local-danger' then s.env.J.GetEnemiesNearLoc=function()return {s.enemy} end
    elseif kind=='visible-danger' then
        s.env.IsLocationVisible=yes
        s.env.J.GetEnemiesNearLoc=function(point)return distance(point,s.pos)>4000 and {s.enemy} or {} end
    elseif kind=='queue' then s.queued=1
    elseif kind=='tp' then s.teleport=true
    elseif kind=='windup' then s.windup=true;s.target={IsCreep=yes}
    elseif kind=='new-danger' then
        assert(s.env.GetDesireHelper()>0 and #s.commands==0)
        s.env.J.GetEnemiesNearLoc=function()return {s.enemy} end
    elseif kind=='expiry' then
        s.env.IsLocationVisible=yes
        selectRoam(s)
        local task=assert(s.bot.ohaNativeSideLaneTask)
        s.now=task.expires-.9
        s.env.IsLocationVisible=function(point)return distance(point,s.pos)<1700 end
    end
    local before=#s.commands
    s.mode=roamMode;s.env.Think()
    for i=before+1,#s.commands do
        assert(s.commands[i][1]~='move','no new local return move for '..kind)
    end
end
do
    local s=localReturn(3,2)
    s.env.IsLocationVisible=yes
    s.bot.GetCurrentVisionRange=function()error('an already visible leg must not query vision range')end
    selectRoam(s)
    assert(s.bot.ohaNativeSideLaneTask and distance(s.pos,s.bot.ohaNativeSideLaneTask.point)>4000,
        'normal already-visible transit does not gain a new API prerequisite')
end
print('PASS: native return selects real visible local legs without extending deadlines or bypassing known danger')
