local function read(path)
    local f=assert(io.open(path,'rb')); local s=f:read('*a'); f:close(); return (s:gsub('\r\n','\n'))
end
local source=read(arg and arg[1] or 'bots/FunLib/jmz_func.lua')
local transit=dofile('bots/FunLib/side_recovery_transit.lua')
local probe=dofile('bots/FunLib/engine_probe.lua')
local function fixture(text)
    local s={now=300, hp=.25, action=2, mode=4, projected=7900, hold=false, checks=0}
    local bot={ohaSideRecoveryTransit={started=295,at=300,distance=8000,untilTime=301}}
    local J={Customize={TraceEngineDispatch=true,TraceSideRecoveryHandoff=false}}
    J.GetHP=function() return s.hp end
    J.IsCore=function() return true end
    J.CanNotUseAction=function() return false end
    J.HasPendingLaningLastHit=function() return false end
    J.IsAttacking=function() return false end
    J.GetSideLaneReturnPoint=function() return nil end
    J.IsDisabled=function() return s.disabled end
    J.GetTeamFountain=function() return 0 end
    J.GetLocationToLocationDistance=function(a,b)
        return math.abs((type(a)=='table' and a.y or a)-(type(b)=='table' and b.y or b))
    end
    J.GetLaningHoldTower=function() s.checks=s.checks+1;return s.hold end
    J.GetEnemiesNearLoc=function() return s.enemy and {1} or {} end
    J.GetLastSeenEnemiesNearLoc=function() return {} end
    bot.GetAssignedLane=function() return s.lane or 1 end
    bot.GetActiveMode=function() return s.mode end
    bot.GetActiveModeDesire=function() return .49 end
    bot.GetCurrentActionType=function() return s.action end
    bot.NumQueuedActions=function() return 0 end
    bot.GetPlayerID=function() return 2 end
    bot.GetUnitName=function() return 'npc_dota_hero_test' end
    bot.GetLocation=function() return {x=0,y=8000} end
    bot.GetExtrapolatedLocation=function()
        s.lastProjection=s.projected and {x=0,y=s.projected} or nil
        return s.lastProjection
    end
    bot.GetHealth=function() return s.hp*(s.maxHealth or 1000) end
    bot.GetMaxHealth=function() return s.maxHealth or 1000 end
    bot.HasModifier=function(_,m) return m=='modifier_skeleton_king_reincarnation_scepter_active' and s.terminal
        or m=='modifier_teleporting' and s.tp
        or m=='modifier_tango_heal' and s.regen or false end
    bot.IsChanneling=function() return s.channel end
    bot.IsAlive=function() return not s.dead end;bot.IsIllusion=function() return s.illusion or false end
    bot.WasRecentlyDamagedByAnyHero=function() return s.hit end
    bot.GetItemInSlot=function() return nil end
    bot.Action_MoveToLocation=function() error('a probe cannot issue orders') end
    bot.Action_ClearActions=function() error('a probe cannot clear orders') end
    local env=setmetatable({J=J,DotaTime=function() return s.now end,
        LANE_TOP=1,LANE_BOT=3,BOT_MODE_RETREAT=4,BOT_MODE_ROAM=3,BOT_ACTION_TYPE_MOVE_TO=2,
        GetScriptDirectory=function() return 'bots' end,
        GetUnitToLocationDistance=function() return s.home or 8000 end,
        IsLocationPassable=function() return not s.blocked end,
        IsLocationVisible=function() return not s.unseen end,
        require=function(name)
            if name:find('side_recovery_transit',1,true) then return transit end
            if name:find('side_lane_return',1,true) then return dofile('bots/FunLib/side_lane_return.lua') end
            if name:find('engine_probe',1,true) then return probe end
            error(name)
        end,
    },{__index=_G})
    -- Load the real shared pending-item predicate when present. The old source
    -- remains loadable for the transition regression's expected failure.
    local pending=text:find('function J.HasPendingRecoveryTreeItem(',1,true)
    if pending then
        local finish=assert(text:find('function J.IssueRecoveryTreeItem(',pending,true))
        setfenv(assert(loadstring(text:sub(pending,finish-1))),env)()
    end
    local first=assert(text:find('function J.KeepSideRecoveryTransit(',1,true))
    local last=assert(text:find('function J.GetLaningHoldTower(',first,true))
    setfenv(assert(loadstring(text:sub(first,last-1))),env)()
    return s,bot,J,env
end

do
    -- R176 7:34.90: actual home distance closes 82.7 since the last observation,
    -- but the future linear point is blocked. Both bids previously released.
    local s,b,J=fixture(source)
    s.now=454.9;s.hp=387/1070;s.maxHealth=1070;s.home=6114.33;s.projected=6044.60;s.blocked=true
    b.ohaSideRecoveryTransit={started=435.6,at=454.6667,distance=6197.04,untilTime=456.6667}
    assert(J.KeepSideRecoveryTransit(b),'R176: retain the real native homeward trip across a blocked linear extrapolation')
    assert(J.KeepSideRecoveryDesire(b,-.6871444)==.86,'R176: the same owner must govern the retreat bid')
    -- R176 7:42.57: even the current-location nav query returned false while
    -- replay positions continued walking; navigation is not a route executor.
    s.now=462.57;s.hp=534/1070;s.home=3539.43;s.projected=3400.71
    b.ohaSideRecoveryTransit.at=462.233;b.ohaSideRecoveryTransit.distance=3656.11
    b.ohaSideRecoveryTransit.untilTime=464.233
    assert(J.KeepSideRecoveryTransit(b),'already observed physical motion does not require a new nav plan')
    s.home=3712.12
    assert(not J.KeepSideRecoveryTransit(b),'actual reversal releases even when a future projection looks homeward')
    s.home=3539.43;s.hp=.58
    assert(not J.KeepSideRecoveryTransit(b),'the common recovery completion still releases immediately')
end

local cases={
    {function()end,true,'homeward-progress'},
    {function(s,b)b.ohaSideRecoveryTransit=nil end,false,'no-trip'},
    {function(s)s.terminal=true end,false,'terminal'},
    {function(s)s.dead=true end,false,'terminal'},
    {function(s)s.illusion=true end,false,'terminal'},
    {function(s)s.now=630 end,false,'outside-trip'},
    {function(s)s.now=301 end,false,'progress-expired'},
    {function(s)s.hp=.58 end,false,'health-recovered'},
    {function(s)s.disabled=true end,false,'disabled'},
    {function(s)s.tp=true end,false,'teleport'},
    {function(s)s.channel=true end,false,'channel'},
    {function(s)s.action=1 end,false,'not-moving'},
    {function(s,b)b.GetExtrapolatedLocation=nil end,true,'homeward-progress'},
    {function(s)s.lane=2 end,false,'not-side-lane'},
    {function(s)s.projected=nil end,true,'homeward-progress'},
    {function(s)s.blocked=true end,true,'homeward-progress'},
    {function(s)s.unseen=true end,true,'homeward-progress'},
    {function(s)s.projected=8100 end,true,'homeward-progress'},
    {function(s)s.home=8056 end,false,'observed-away'},
    {function(s)s.home=7099 end,false,'position-jump'},
    {function(s,b)b.ohaSideRecoveryTransit.distance=nil end,false,'no-progress-distance'},
    {function(s)s.hold=true end,false,'local-tower'},
}
for _,case in ipairs(cases) do
    local s,b,J=fixture(source);case[1](s,b)
    local keep,reason=J.KeepSideRecoveryTransit(b)
    assert(keep==case[2] and reason==case[3],case[3])
end

do
    local s,b,J=fixture(source)
    s.blocked=true
    local keep,reason,distance,projected,_,point=J.KeepSideRecoveryTransit(b)
    assert(keep and reason=='homeward-progress','an imagined blocked point cannot cancel actual bounded progress')
    assert(distance==8000 and projected==7900 and point==s.lastProjection,
        'R175 first failed projection gate must retain both gaps and the exact sampled point')
end


do
    -- R174 8:27.43: same-pass lane deferral, live homeward lease, just over 30%.
    -- Physical route/hold results are injected from the observed log gates.
    local s,b,J=fixture(source)
    s.now=507.43335;s.hp=313/1040;s.maxHealth=1040;s.home=6760.34326;s.projected=6621
    b.ohaSideRecoveryTransit={started=495.33331,at=507.43335,distance=s.home,untilTime=509.43335}
    assert(J.KeepSideRecoveryTransit(b),'the existing lane callback defers to this live trip')
    assert(J.KeepSideRecoveryDesire(b,-.639306247)==.86,
        'R174: crossing 30% cannot abandon a trip before its shared completion condition')
    s.mode=1
    assert(J.KeepSideRecoveryDesire(b,-.644043982)==.86,
        'a mode transition cannot discard a still proven native recovery owner')
    b.ohaSideRecoveryTransit=nil
    assert(J.KeepSideRecoveryDesire(b,-.644043982)==-.644043982,
        'half health without an observed trip must not create retreat')
end

do
    local s,b,J=fixture(source)
    assert(J.KeepSideRecoveryDesire(b,.2)==.86)
    s.regen=true
    assert(J.KeepSideRecoveryDesire(b,.2)==.86,'a heal alone cannot release a trip while Lane still defers')
    s.hold=true
    assert(not J.KeepSideRecoveryTransit(b) and J.KeepSideRecoveryDesire(b,.2)==.2,
        'a validated local tower releases both consumers to the existing recovery route')
    s.hold=false;s.regen=false;s.action=1
    assert(J.KeepSideRecoveryDesire(b,.2)==.2,'a reason receipt does not turn an idle action into a trip')
    s.action=2;s.terminal=true
    assert(J.KeepSideRecoveryDesire(b,0)==0,'R174 delayed death keeps the intentional zero retreat bid')
    s.terminal=false
    assert(J.KeepSideRecoveryDesire(b,1.15)==1.15,'higher urgency is never reduced')
end

do
    local s,b,J,env=fixture(source)
    local log={};local oldprint=print
    _G.DotaTime=env.DotaTime;_G.LANE_TOP=1;_G.LANE_BOT=3
    print=function(v)log[#log+1]=v end
    probe.RecoveryCheck(J.Customize,{},'lane-bid',false,'no-trip')
    assert(#log==0,'disabled probe performs no bot reads')
    J.Customize.TraceSideRecoveryHandoff=true
    local keep,reason,d,p,t=J.KeepSideRecoveryTransit(b)
    probe.RecoveryCheck(J.Customize,b,'lane-bid',keep,reason,d,p,t)
    assert(#log==1 and log[1]:find('8000 7900 false',1,true))
    probe.RecoveryCheck(J.Customize,b,'lane-bid',keep,reason,d,p,t)
    assert(#log==1,'identical decisions are bounded')
    s.now=s.now+.02;s.action=1
    probe.RecoveryCheck(J.Customize,b,'lane-bid',false,'not-moving')
    assert(#log==2 and log[2]:find('not-moving',1,true),'first changed gate is recorded within the throttle window')
    probe.RecoveryMove(J.Customize,b,'lane-front-fallback',{x=-6200,y=2900})
    assert(#log==3 and log[3]:find('-6200 2900',1,true),'the exact existing move goal is recorded')
    assert(b.ohaSideRecoveryTransit.untilTime==301 and s.checks==1,'logging cannot reevaluate hold safety or renew a trip')
    s.action=2
    assert(J.KeepSideRecoveryDesire(b,.2)==.86)
    assert(#log==4 and log[4]:find('0.2 0.86 -',1,true),
        'the actual retreat floor reports its already-evaluated recovery alternative')
    assert(s.checks==2,'the floor and its probe share one eligibility evaluation')
    probe.RecoveryBid(J.Customize,b,'retreat',.123456)
    assert(log[5]:find('clock=300.02000 bid=0.12346',1,true),
        'returned bids have a same-pass game-clock key rather than the active-mode score')
    local lane=read('bots/mode_laning_generic.lua')
    local a=assert(lane:find('if J.Customize and J.Customize.TraceSideRecoveryHandoff then\n\tlocal laneGetDesire',1,true))
    local z=assert(lane:find('function GetFurthestEnemyAttackRange(',a,true))
    local calls=0
    env.GetDesire=function()calls=calls+1;return .765432 end
    env.bot=b
    setfenv(assert(loadstring(lane:sub(a,z-1))),env)()
    assert(env.GetDesire()==.765432 and calls==1,
        'the real wrapper returns the original early-return bid and evaluates only once')
    assert(log[6]:find('side-recovery-bid-lane',1,true)
        and log[6]:find('bid=0.76543',1,true),'lane and retreat both report their returned bids')
    _G.IsLocationPassable=function(p)assert(p.x==0);return true end
    _G.IsLocationVisible=function(p)assert(p.x==0);return true end
    probe.RecoveryCheck(J.Customize,b,'lane-bid',false,'projection-blocked',8000,7900,nil,nil,nil,nil,{x=-1.25,y=7900.5})
    assert(log[7]:find('projection=-1.250,7900.500 here=true,true',1,true),
        'the failed future point and current physical navigation checks are distinguishable')
    assert(s.checks==2 and b.ohaSideRecoveryTransit.untilTime==301,
        'extra spatial receipts neither reevaluate hold safety nor extend the task')
    print=oldprint
end
print('PASS: a shared recovery owner survives R174 handoff, releases safely and is observed without issuing orders')
