-- Execute the real production handoff wrappers, without a second action path.
local function read(path)
    local f = assert(io.open(path, 'rb'))
    local s = f:read('*a'); f:close()
    return (s:gsub('\r\n', '\n'))
end
local defend = read('bots/FunLib/aba_defend.lua')
local rune = read('bots/mode_rune_generic.lua')
local function between(s, first, last)
    local a = assert(s:find(first, 1, true), first)
    local b = assert(s:find(last, a + #first, true), last)
    return s:sub(a, b - 1)
end
local function run(text, env)
    return setfenv(assert(loadstring(text)), setmetatable(env, {__index=_G}))()
end

local function fixture()
    local s = {now=483, role='clear', fallback=0, held=0, getter=0, canceled=0}
    local tower = {GetLocation=function() return 'tower' end}
    s.plan = {lane=1, building=tower, hold='hold', primary={reach=700, staging='stage'}, defenseTPTaskId=17}
    local bot = {
        HasModifier=function(_, m) return m == 'modifier_teleporting' and s.tp or false end,
        IsChanneling=function() return s.channel or false end,
        IsCastingAbility=function() return s.casting or false end,
        IsUsingAbility=function() return s.using or false end,
        GetAttackRange=function() return 150 end,
    }
    local J = {
        CanNotUseAction=function() return s.blocked or s.channel or s.casting or s.using or false end,
        GetDefenseTeleportDuty=function()
            s.getter=s.getter+1
            if s.role then return s.role, s.plan, {id=17} end
        end,
        GetPostFightDuty=function() return s.role, s.plan end,
        GetExposedMidCover=function() return nil end,
        IsValidBuilding=function(b) return b == tower end,
        CanCommitToLaneTeleport=function() return not s.unsafeStage end,
        RunOuterTowerHold=function(b, location, reach, cover, stage, guard)
            assert(b == bot and location == 'tower')
            s.held=s.held+1;s.reach=reach;s.cover=cover;s.stage=stage;s.guard=guard
        end,
        HasAssignedWaveDefense=function() return false end,
    }
    local env = {jmz=J, ____exports={}, Lane={Mid=2}, BotModeDesire={VeryLow=.1},
        DotaTime=function() return s.now end,
        IsBaseThreatActive=function() return s.base or false end,
        GetUnitToLocationDistance=function() error('the committed wrapper cannot create another walk path') end,
        IsStandingHighGroundBuilding=function() return false end,
        recordFallback=function() s.fallback=s.fallback+1 end,
    }
    local body = between(defend, 'function ____exports.DefendThink(bot, lane)',
        '    if jmz.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "defend") then')
    dofile('tests/helpers/action_owner.lua')(env, J)
    run(between(defend, 'local function IssueDefendAction(', 'local ____dota =') .. body .. '    recordFallback()\nend', env)
    return s, bot, J, env.____exports.DefendThink, env
end

do
    local s,b,J,think=fixture()
    think(b,1)
    assert(s.held==1 and s.fallback==0 and s.reach==700 and s.stage=='stage')
    assert(b.ohaMidCover.defenseTPTaskId==17, 'committed id survives in the existing executor guard')
    think(b,3)
    assert(s.held==1 and s.fallback==0, 'another lane cannot execute the committed task')
    s.role='cover';think(b,1)
    assert(s.held==2 and s.cover and s.reach==150 and s.stage==nil)
    s.role='clear';s.unsafeStage=true;think(b,1)
    assert(s.held==3 and s.stage==nil, 'unsafe staging keeps the existing safe hold path')
end

do
    local s,b,J,think=fixture()
    b.ohaMidCover={tower=s.plan.building,lane=1,reach=700,expires=484,defenseTPTaskId=17}
    s.role=nil;think(b,1)
    assert(b.ohaMidCover==nil and s.held==0 and s.fallback==1, 'release resumes the normal executor in this callback')
    b.ohaMidCover={tower=s.plan.building,lane=1,reach=500,expires=484}
    think(b,1)
    assert(s.held==1 and s.reach==500 and s.fallback==1, 'ordinary live-plan guard remains unchanged')
    b.ohaMidCover=nil;think(b,1)
    assert(s.held==1 and s.fallback==2, 'ordinary return with no task remains normal defense')
end

for _, state in ipairs({'tp','channel','casting','using','blocked'}) do
    local s,b,J,think=fixture();s[state]=true
    think(b,1)
    assert(s.held==0 and s.fallback==0, state .. ' must not be interrupted or reissued')
end

for _, emergency in ipairs({'base','creeps'}) do
    local s,b,J,think=fixture()
    if emergency=='base' then s.base=true else b._ohaCreepDefenseUntil=484 end
    think(b,3)
    assert(s.held==0 and s.fallback==1, 'base emergency passes through even on a different lane')
end

do
    local s,b,J,think,env=fixture()
    local desire = between(defend, '    if jmz.GetExposedMidCover and not IsBaseThreatActive() then', '    local botLevel = bot:GetLevel()')
    local getDesire=run('return function(bot,lane)\n'..desire..'end',env)
    assert(getDesire(b,1)==.83 and b.ohaMidCover.defenseTPTaskId==17)
    assert(getDesire(b,3)==.1, 'get-desire cannot recruit the same task for another lane')
end

local function runeFixture()
    local s={now=490, role='clear', canceled=0, fallback=0}
    local bot={GetActiveMode=function() return 1 end, GetActiveModeDesire=function() return .5 end,
        GetAssignedLane=function() return 1 end, GetNearbyHeroes=function() return {} end,
        FindItemSlot=function() return -1 end, WasRecentlyDamagedByAnyHero=function() return false end,
        IsBot=function()return true end,GetAttackTarget=function()end}
    local J={CanNotUseAction=function() return s.channel or s.blocked or false end,
        GetDefenseTeleportDuty=function() return s.role,{} end,
        HasPendingLaningLastHit=function()return s.pending end,IsInLaningPhase=function()return true end,
        IsValid=function(u)return u~=nil end,
        GetHP=function() return 1 end,GetMP=function() return 1 end,GetPosition=function() return 3 end,
        Utils={IsTeamPushingSecondTierOrHighGround=function() return false end}}
    local function cancel() s.canceled=s.canceled+1 end
    local env={J=J,bot=bot,TeamRune={},X={InitRune=function() end},
        DotaTime=function() return s.now end, GetTeam=function() return 2 end,GetAncient=function() return nil end,
        IsInIdleRecovery=function() return s.idle or false end,
        CancelBountyMove=cancel,CancelRiverMove=cancel,CancelWisdomMove=cancel,
        BOT_MODE_NONE=0,BOT_MODE_DESIRE_NONE=0,
        recordFallback=function() s.fallback=s.fallback+1 end}
    dofile('tests/helpers/action_owner.lua')(env, J)
    run(between(rune,'local function HasProtectedLaneShot(', 'local function IsMidPowerRuneWindow(')
        .. ' exportedShotProtection=HasProtectedLaneShot',env)
    env.HasProtectedLaneShot=env.exportedShotProtection
    run(between(rune, 'local function MustStayForObjective()', 'local function CancelBountyMove(')
        .. ' exportedMustStay=MustStayForObjective',env)
    env.MustStayForObjective=env.exportedMustStay
    run(between(rune, 'function Think()', '\tlocal openingRune, openingLocation = Opening.Target(bot)')
        .. ' recordFallback()\nend',env)
    run(between(rune,'function GetDesire()', '\tif Opening.Target(bot) then return 0.93 end')
        .. 'return 99\nend',env)
    return s,bot,env
end

do
    local s,b,e=runeFixture()
    assert(e.GetDesire()==0, 'committed defense cannot bid for a rune')
    e.Think()
    assert(s.canceled==3 and s.fallback==0, 'all old rune paths yield through their existing cleanup')
    s.role=nil
    assert(e.GetDesire()==99, 'no task leaves normal rune selection unchanged')
    e.Think();assert(s.fallback==1 and s.canceled==3, 'task release resumes rune decisions in the same callback')
    s.idle=true;assert(e.GetDesire()==0, 'ordinary preexisting objective hold remains')
end
do
    local s,b,e=runeFixture();s.channel=true
    e.Think();assert(s.canceled==0 and s.fallback==0, 'rune cleanup cannot interrupt a channel')
end
print('PASS: defense TP executor ownership and rune handoff')
