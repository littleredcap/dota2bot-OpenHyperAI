-- Run real main-Lane consumer blocks. Threat outcomes are explicit adapter
-- fixtures; these are not reconstructed R183 per-frame risk budgets.
local function read(path)
    local file=assert(io.open(path,'rb'));local value=file:read('*a');file:close();return value:gsub('\r\n','\n')
end
local lane=read('bots/mode_laning_generic.lua')
local function section(first,last)
    local a=assert(lane:find(first,1,true),'missing production start: '..first)
    local b=assert(lane:find(last,a,true),'missing production end: '..last)
    return lane:sub(a,b-1)
end
local checks=0
local function check(value,why) checks=checks+1;assert(value,why) end
local function fixture(active)
    local s={active=active~=false,allow=false,now=183.23334,moves={},orders={},calls=0,cancels=0,supportCalls=0,queries={},lines={}}
    local bot={loc={x=0,y=0,z=0},hp=900,action=1}
    function bot:GetAssignedLane() return s.assigned or 3 end
    function bot:GetLocation() return self.loc end
    function bot:Action_MoveToLocation(point) s.moves[#s.moves+1]=point;s.orders[#s.orders+1]='move';self.action=2 end
    function bot:GetCurrentActionType() return self.action end
    function bot:GetActiveMode() return s.mode or 1 end
    function bot:NumQueuedActions() return s.queue or 0 end
    function bot:IsUsingAbility() return s.using or false end
    function bot:IsCastingAbility() return s.casting or false end
    function bot:IsChanneling() return s.channel or false end
    function bot:HasModifier() return s.teleport or false end
    function bot:GetAttackRange() return s.range or 150 end
    function bot:Action_ClearActions() s.cleared=(s.cleared or 0)+1;self.action=1 end
    function bot:GetPlayerID() return 1 end
    function bot:GetAttackTarget() return self.target end
    function bot:SetTarget(unit) self.target=unit end
    local target={loc={x=400,y=0,z=0},visible=true}
    function target:CanBeSeen() return self.visible end
    function target:GetLocation() return self.loc end
    local point={x=285,y=0,z=0}
    local j={Customize={TestSideLaneCreepApproach=true}}
    j.IsCore=function() return s.core or false end
    j.IsValid=function(unit) return unit~=nil end
    j.IsValidHero=function(unit) return unit~=nil end
    j.CanBeAttacked=function() return true end
    j.HasPendingLaningLastHit=function() return s.pending or false end
    j.HoldLaningAttack=function() s.holds=(s.holds or 0)+1 end
    j.IssueLaningAttack=function(_, unit)
        s.attacks=(s.attacks or 0)+1
        return {actor=bot, target=unit, method='Action_AttackUnit'}
    end
    j.GetSideLaneFallbackStep=function() return s.lateral,s.target end
    j.UsesSideLaneCreepApproach=function(_,assigned,purpose) return s.active and assigned==3 and s.now>=0 and purpose~=nil end
    j.QualifyLaneCreepApproach=function(_,assigned,creep,actual,tower,enemies,purpose,continuation)
        s.calls=s.calls+1;s.lastQuery={target=creep,point=actual,purpose=purpose}
        s.queries[#s.queries+1]={target=creep,point=actual,purpose=purpose,continuation=continuation}
        local allowed=s.allow and not s.cue and bot.hp>=200 and (not s.allowPoint or s.allowPoint==actual)
        local protected=s.pending or s.channel or s.casting or s.using or s.teleport
        if protected then allowed=false end
        if continuation and (continuation~=bot.ohaLaneCreepApproachLastOrder or s.now>=continuation.expires) then allowed=false end
        return {active=true,allow=allowed,point=s.substitute or actual,target=creep,clock=s.now,origin=bot.loc,
            kind=protected and 'protected' or allowed and 'stage' or 'decline',
            reason=protected and 'fixture-protected' or allowed and 'fixture-qualified' or 'fixture-unsafe',
            evaluated={targetPoint=creep and creep.loc,visibleIDs={5},coverage='fixture-explicit',
                path={{point=actual,seconds=1.6,recentEvaluated=true,recentIDs={5},unmatchedIDs={},passable=true,visible=true,towerClear=true,
                    heroEvaluated=true,nonheroEvaluated=true,projectileEvaluated=true,heroDamage=0,nonheroDamage=0,
                    projectileDamage=0,contacts=0,control=false}}}}
    end
    j.GetLaningCreepPosition=function(_,assigned,creeps,tower,enemies,approaching,purpose)
        s.positionPurpose=purpose
        if not purpose then return point end
        local d=j.QualifyLaneCreepApproach(bot,assigned,creeps[1],point,tower,enemies,purpose)
        return d.allow and point or nil,d
    end
    j.CanSideSupportAdvance=function(_,actual)
        s.supportCalls=s.supportCalls+1
        return s.supportAllowed~=false,{dispatchPoint=s.supportPoint or actual,routeSegment=s.rolling}
    end
    j.RecordSideSupportAdvance=function() s.orders[#s.orders+1]='support-receipt' end
    local env=setmetatable({bot=bot,J=j,botAssignedLane=3,nInRangeEnemy={},nEnemyCreeps={target},
        approachStep=point,hitCreep=target,moveToCreep=true,urgentApproach=true,
        LaneCamp={Cancel=function()s.cancels=s.cancels+1;s.orders[#s.orders+1]='cancel' end},
        DotaTime=function() return s.now end,GetScriptDirectory=function() return 'bots' end,
        BOT_MODE_LANING=1,BOT_ACTION_TYPE_MOVE_TO=2,
        SideTowerSafety={PlanLaneFront=function(_,_,_,requested) return s.clip or requested,s.clipStatus end,
            Enabled=function()return true end,MayIssueReposition=function()return true end,
            ObserveRejectedLaneFront=function()return s.reposition end},
        TraceSideTowerApproach=function()end,TraceLaneDecision=function()end,
        GetUnitToUnitDistance=function(a,b) return math.sqrt((a.loc.x-b.loc.x)^2+(a.loc.y-b.loc.y)^2) end,
        GetUnitToLocationDistance=function(a,b) return math.sqrt((a.loc.x-b.x)^2+(a.loc.y-b.y)^2) end,
        require=function(name)
            assert(name=='bots/FunLib/engine_probe')
            return {Emit=function(_,_,event,interval,...)
                local fields={...};s.lines[#s.lines+1]=event..' '..table.concat(fields,' ')
                bot.ohaEngineProbeTimes=bot.ohaEngineProbeTimes or {};bot.ohaEngineProbeTimes[event]=s.now
            end,LaneCreepSelection=function()end,SupportAdvance=function()end}
        end}, {__index=_G})
    dofile('tests/helpers/lane_move_owner.lua')(env)
    s.bot,s.target,s.point,s.j,s.env=bot,target,point,j,env
    bot.ohaLaneCamp={kind='pull'}
    local code=''
    if lane:find('-- Main Lane creep approach',1,true) then
        code=section('-- Main Lane creep approach','local laneTierOne =')
    end
    code=code..section('local function IssueQualifiedSupportMove(','-- Returning to the lane')
    code=code..'\nreturn {IssueQualifiedSupportMove=IssueQualifiedSupportMove,'
        ..'IssueQualifiedLaneCreepMove=IssueQualifiedLaneCreepMove,'
        ..'LaneCreepApproachEnabled=LaneCreepApproachEnabled,'
        ..'GetRootLaneCreepPosition=GetRootLaneCreepPosition,'
        ..'QueryLaneCreepApproach=QueryLaneCreepApproach,StopOwnedLaneCreepMove=StopOwnedLaneCreepMove,'
        ..'TryLaneCreepApproachFallback=TryLaneCreepApproachFallback,TryBlockedSideLaneReplan=TryBlockedSideLaneReplan}'
    local methods=setfenv(assert(loadstring(code)),env)()
    for name,method in pairs(methods) do env[name]=method end
    return s
end
local function earlyFiring(s)
    local code=section('\tlocal positionSeqBefore = bot.ohaLaneCreepPositionTraceSeq',
        '\tif not hitCreep and TrySideTowerResidentShot(')
    return setfenv(assert(loadstring('return function() '..code..' return "later-work" end')),s.env)()
end
do
    local s=fixture();local result=earlyFiring(s)()
    check(#s.moves==0 and s.cancels==0,'old approachStep must not bypass final qualification or clear camp')
    check(result=='later-work','a rejected optional approach must leave later legal work reachable')
    check(s.calls>0,'the real main-Lane consumer must query the new final qualifier')
end

do
    local s=fixture();s.allow=true
    earlyFiring(s)()
    local order=s.bot.ohaLaneCreepApproachLastOrder
    check(#s.moves==1 and s.moves[1]==s.point and s.cancels==1,'qualified old step issues one exact Move and then owns its receipt')
    check(order and order.target==s.target and order.nativePoint==s.point and order.clock==s.now,'actual receipt preserves target, native point and clock')
    check(order.expires>s.now and order.expires<=s.now+2.5 and order.waveSnapshot.x==s.target.loc.x,'receipt expiry and geometry use already-evaluated evidence')
    check(s.orders[1]=='move' and s.orders[2]=='cancel','camp state changes only after final qualification and actual move submission')
end
do
    local s=fixture(false);s.supportAllowed=false
    earlyFiring(s)()
    check(#s.moves==0 and s.cancels==0,'legacy last-hit entry cannot clear camp before support qualification rejects the move')
end
for _,change in ipairs({'hp','cue','point','support-point','rolling'}) do
    local s=fixture();s.allow=true
    local preview=s.env.QueryLaneCreepApproach(s.target,s.point,nil,{},'lane-last-hit')
    check(preview.allow,'fixture starts from a qualified preview')
    if change=='hp' then s.bot.hp=100 elseif change=='cue' then s.cue=true
    elseif change=='point' then s.substitute={x=999,y=0}
    elseif change=='support-point' then s.supportPoint={x=999,y=0} else s.rolling=true end
    earlyFiring(s)()
    check(#s.moves==0 and s.cancels==0,'fresh '..change..' cannot borrow a preview or mutate camp')
end
do
    local s=fixture(false);s.allow=false
    earlyFiring(s)()
    check(#s.moves==1 and s.cancels==1 and s.calls==0,'feature off retains the old exact approach and support adapter')
    check(s.bot.ohaLaneCreepApproachLastOrder==nil,'legacy Move never mints new approach ownership')
end

-- The original later deny remains reachable after the actual early block.
do
    local s=fixture();s.env.denyCreep=s.target
    local start=assert(lane:find('J.RunSideLaneCreepDrag(bot, nInRangeEnemy, enemyTower, false',1,true))
    local a=assert(lane:find('\tif J.IsValid(denyCreep)',start,true))
    local z=assert(lane:find('\n\tif reserveDeny then',a,true))
    local code=section('\tlocal positionSeqBefore = bot.ohaLaneCreepPositionTraceSeq',
        '\tif not hitCreep and TrySideTowerResidentShot(')..lane:sub(a,z-1)
    setfenv(assert(loadstring('return function() '..code..' end')),s.env)()()
    check(s.attacks==1 and #s.moves==0 and s.cancels==0,'a vetoed approach leaves a genuine legal deny executable')
end
for _,kind in ipairs({'late','step'}) do
    local code=kind=='late' and section('\tif firingPosition and not firingApproachDeclined then',
        '\tif J.IsFinishingLaningAttack(bot, attackTarget) then return end')
        or section('\tif approachStep ~= nil and not firingApproachDeclined then','\tif not urgentDeny and denyCreep')
    for _,allow in ipairs({false,true}) do
        local s=fixture();s.allow=allow;s.env.firingPosition=s.point;s.env.firingApproachDeclined=false
        local result=setfenv(assert(loadstring('return function() '..code..' return "next" end')),s.env)()()
        check(#s.moves==(allow and 1 or 0),'real '..kind..' branch uses final qualification')
        check(allow or result=='next','real '..kind..' rejection preserves later work')
    end
end

do
    local s=fixture(false);s.supportAllowed=false;s.env.firingApproachDeclined=false
    local code=section('\tif approachStep ~= nil and not firingApproachDeclined then','\tif not urgentDeny and denyCreep')
    setfenv(assert(loadstring('return function() '..code..' end')),s.env)()()
    check(#s.moves==0 and s.cancels==0,'legacy later approach cannot clear camp before support qualification rejects the move')
end

do
    local s=fixture();s.allow=true;s.env.currentTime=s.now
    local code=section('\t\tif approachStep then','\t\tif reserve and botAssignedLane')
    local get=setfenv(assert(loadstring('return function() '..code..' return 7 end')),s.env)()
    check(get()==.55 and s.calls==1,'real GetDesire consults the same explicit purpose')
    check(#s.moves==0 and s.cancels==0 and not s.bot.ohaLaneCreepApproachLastOrder,'GetDesire creates no order, camp mutation or receipt')
    s.allow=false;check(get()==7,'unsafe existing step does not acquire its old bid')
end
for _,mode in ipairs({'on','off','local','mid','pre-horn'}) do
    local s=fixture();s.allow=true
    if mode=='off' then s.active=false elseif mode=='local' then s.env.local_mode_laning_generic={}
    elseif mode=='mid' then s.env.botAssignedLane=2;s.assigned=2 elseif mode=='pre-horn' then s.now=-1 end
    local point=s.env.GetRootLaneCreepPosition({s.target},nil,{},true,'lane-last-hit')
    check(point==s.point,'position wrapper keeps original point for '..mode)
    check(s.positionPurpose==(mode=='on' and 'lane-last-hit' or nil),'only scoped '..mode..' passes the seventh purpose')
end

do
    local s=fixture();s.allow=true;s.clip={x=200,y=0};s.allowPoint=s.clip
    local inScope,issued=s.env.TryLaneCreepApproachFallback(nil,nil,3,{s.target},nil,{},s.point,nil)
    check(inScope and issued and #s.moves==1 and s.moves[1]==s.clip,'clipped final point is the only actual fallback Move')
    check(s.lastQuery.point==s.clip and s.lastQuery.target==s.target,'clipping is requalified against the real visible target')
    check(s.bot.ohaLaneCreepApproachLastOrder.requested.x==s.point.x,'actual receipt retains the requested point separately')
    s=fixture();s.allow=true;s.clip={x=200,y=0};s.allowPoint=s.point
    inScope,issued=s.env.TryLaneCreepApproachFallback(nil,nil,3,{s.target},nil,{},s.point,nil)
    check(inScope and not issued and #s.moves==0,'an allowed original point cannot certify an unsafe clip')
    s=fixture();s.allow=true;s.clip={x=200,y=0};s.lateral={x=150,y=100};s.allowPoint=s.lateral
    inScope,issued=s.env.TryLaneCreepApproachFallback(nil,nil,3,{s.target},nil,{},s.point,nil)
    check(inScope and issued and s.moves[1]==s.lateral and s.lastQuery.purpose=='lane-lateral','rejected first candidate permits a separately qualified real lateral')
end
do
    local s=fixture();s.target.visible=false;s.target.GetLocation=function()error('hidden target position read')end
    s.j.Customize.TraceEngineDispatch=true;s.j.Customize.TraceSideLaneExit=true
    local scope=s.env.TryLaneCreepApproachFallback(nil,nil,3,{s.target},nil,{},s.point,nil)
    check(not scope and s.calls==0 and #s.moves==0,'no visible resource is out of scope, never a fabricated fallback target')
    check(table.concat(s.lines,'\n'):find('no%-visible%-resource%-navigation'),'real no-wave entry logs its navigation boundary')
end

-- A real issued receipt permits only observed continuation; it is not a lease
-- that can clear another owner or renew itself through another query.
do
    local s=fixture();s.allow=true;s.env.IssueQualifiedLaneCreepMove(s.point,s.target,nil,{},'lane-last-hit')
    local order=s.bot.ohaLaneCreepApproachLastOrder;local expiry=order.expires;s.now=s.now+.1
    s.env.StopOwnedLaneCreepMove(nil,{})
    check(#s.moves==1 and s.bot.ohaLaneCreepApproachLastOrder==order and order.expires==expiry,'safe continuation neither reissues Move nor renews the actual receipt')
    check(s.queries[#s.queries].continuation==order,'fresh continuation uses the actual issued object')
    s.allow=false;s.env.StopOwnedLaneCreepMove(nil,{})
    check(s.cleared==1 and #s.moves==1 and not s.bot.ohaLaneCreepApproachLastOrder,'new danger cancels only the still-owned actual Move')
end
for _,change in ipairs({'mode','action','queue','channel','pending','stale'}) do
    local s=fixture();s.allow=true;s.env.IssueQualifiedLaneCreepMove(s.point,s.target,nil,{},'lane-last-hit')
    if change=='mode' then s.mode=4 elseif change=='action' then s.bot.action=4 elseif change=='queue' then s.queue=1
    elseif change=='channel' then s.channel=true elseif change=='pending' then s.pending=true else s.now=s.now+20 end
    s.allow=false;s.env.StopOwnedLaneCreepMove(nil,{})
    check(not s.cleared and not s.bot.ohaLaneCreepApproachLastOrder,'known '..change..' owner/stale observation cannot be cleared by an old receipt')
end
do
    local s=fixture();s.allow=true;s.env.IssueQualifiedLaneCreepMove(s.point,s.target,nil,{},'lane-last-hit')
    local order=s.bot.ohaLaneCreepApproachLastOrder;s.now=order.expires-.05;order.lastObserved=s.now;s.now=order.expires+.01
    s.env.StopOwnedLaneCreepMove(nil,{})
    check(s.cleared==1 and #s.moves==1,'a continuously observed own Move is cancelled when its fixed qualification expires')
    s=fixture();s.allow=true;s.env.IssueQualifiedLaneCreepMove(s.point,s.target,nil,{},'lane-last-hit')
    s.env.IssueQualifiedSupportMove({x=-300,y=0},'opening-step')
    check(not s.bot.ohaLaneCreepApproachLastOrder,'another real native Move releases approach ownership')
    s.allow=false;s.env.StopOwnedLaneCreepMove(nil,{})
    check(not s.cleared,'old approach proof cannot stop the later independent Move')
    local onEnd=section('function OnEnd()','function PickOneAnnouncer()')
    s.allow=true;s.env.IssueQualifiedLaneCreepMove(s.point,s.target,nil,{},'lane-last-hit')
    setfenv(assert(loadstring(onEnd)),s.env)();s.env.OnEnd()
    check(not s.bot.ohaLaneCreepApproachLastOrder,'the real mode OnEnd releases ownership')
end

do
    local function early(s)
        s.now=100;s.j.Customize.TestSideEarlySupportStance=true
        s.j.IsTryingtoUseAbility=function()return false end;s.j.HasQueuedAction=function()return false end
        s.j.GetScreenedSideWaveSetup=function()return s.point,s.target end
        local code=section('local function TryEarlyScreenedSetup(','local function TraceSideTowerApproach(')
        return setfenv(assert(loadstring(code..'\nreturn TryEarlyScreenedSetup')),s.env)()
    end
    local s=fixture();local run=early(s)
    check(not run(3,{s.target},nil,{}) and #s.moves==0 and s.cancels==0 and not s.bot.ohaEarlySupportStance,'real early prepared stance cannot bypass or mutate before rejection')
    s.allow=true;check(run(3,{s.target},nil,{}) and #s.moves==1 and s.cancels==1,'real early stance retains its qualified original Move')
    local order=s.bot.ohaLaneCreepApproachLastOrder;s.now=s.now+.1
    check(run(3,{s.target},nil,{}) and #s.moves==1 and s.bot.ohaLaneCreepApproachLastOrder==order,'early stance continuation does not mint a duplicate order')
    s.allow=false;check(not run(3,{s.target},nil,{}) and s.cleared==1,'unsafe early continuation stops the actual owned Move')
end
do
    local s=fixture();s.allow=true;s.j.Customize.TraceEngineDispatch=true;s.j.Customize.TraceSideLaneExit=true
    s.env.IssueQualifiedLaneCreepMove(s.point,s.target,nil,{},'lane-last-hit')
    local log=table.concat(s.lines,'\n')
    check(log:find('TestSideLaneCreepApproach=true',1,true) and log:find('purpose=lane-last-hit',1,true),'runtime evidence identifies the actual trial and purpose')
    check(log:find('recentEvaluated=true',1,true) and log:find('recent=5',1,true) and log:find('unmatched=none',1,true),'trace prints already-evaluated visibility classification')
    check(log:find('budgetEvaluated=true/true/true',1,true) and log:find('hero=0',1,true),'trace distinguishes evaluated zero from missing budget')
end
-- Admission/risk here is explicit, as in the other adapter fixtures. Use the
-- real typed model to distinguish step/stage/in-range; do not reconstruct the
-- R184 unlogged frame or equate an allowed partial stage with resource arrival.
local approachModel=assert(loadfile('bots/FunLib/lane_creep_approach.lua'))()
local function nearPointFixture(goal, targetDistance, kind)
    local s=fixture();s.allow=true;s.range=400
    s.point={x=goal,y=0,z=0};s.target.loc={x=targetDistance,y=0,z=0}
    local qualify=s.j.QualifyLaneCreepApproach
    s.j.QualifyLaneCreepApproach=function(...)
        local d=qualify(...)
        if not d.allow then return d end
        for _,sample in ipairs(d.evaluated.path) do sample.sameHeight=true end
        local second={}
        for k,v in pairs(d.evaluated.path[1]) do second[k]=v end
        d.evaluated.path[2]=second
        d.evaluated.targetDistance=s.env.GetUnitToUnitDistance(s.bot,s.target)
        d.evaluated.remaining=s.env.GetUnitToLocationDistance(s.target,d.point)
        d.evaluated.pressureRear=s.pressureRear or false
        return approachModel.Evaluate({active=true,clock=s.now,observedAt=s.now,originObservedAt=s.now,
            origin=s.bot:GetLocation(),point=d.point,target=d.target,purpose=s.lastQuery.purpose,
            health=s.bot.hp,requiredSeconds=1.6,inRange=kind=='in-range',stage=kind=='stage',
            evaluated=d.evaluated})
    end
    return s
end
local function nearPointFallback(s,setup)
    return s.env.TryLaneCreepApproachFallback(setup and s.point or nil,
        setup and {target=s.target} or nil,3,{s.target},nil,{},s.point,nil)
end
for _,setup in ipairs({false,true}) do
    for _,kind in ipairs({'stage','step'}) do
        for _,gap in ipairs({1.1,20,29.9,30,43.225,99.9,100,100.1}) do
            -- A step endpoint can reach attack range while the real actor is
            -- still outside it; a stage endpoint remains outside that range.
            local targetDistance=kind=='step' and 400+gap*.5 or setup and 630 or 666
            local s=nearPointFixture(gap,targetDistance,kind)
            local scope,issued,d=nearPointFallback(s,setup)
            check(scope and issued and #s.moves==1 and s.moves[1]==s.point and not s.holds,
                (setup and 'setup' or 'fallback')..' '..kind..' must move the actual '..gap..' before claiming its goal')
            local order=s.bot.ohaLaneCreepApproachLastOrder
            check(d.kind==kind and order and order.nativePoint==s.point and order.target==s.target,
                'only the exact issued partial point creates an order receipt')
        end
    end
end
for _,gap in ipairs({0,.8,1}) do
    local s=nearPointFixture(gap,350,'in-range')
    local scope,issued,d=nearPointFallback(s,false)
    check(scope and not issued and #s.moves==0 and s.holds==1 and d.kind=='in-range',
        'an actual in-range position at the original goal keeps its normal Hold')
    s=nearPointFixture(gap,666,'stage');s.range=150;s.core=true;s.pressureRear=true
    scope,issued,d=nearPointFallback(s,true)
    check(scope and not issued and #s.moves==0 and s.holds==1 and d.kind=='stage'
        and d.evaluated.targetDistance>s.range and not s.bot.ohaLaneCreepApproachLastOrder,
        'reaching an admitted pressure-rear stage holds that point without claiming resource arrival')
end
for _,protection in ipairs({'pending','channel','casting','using','teleport'}) do
    local s=nearPointFixture(43.225,666,'stage');s[protection]=true
    local scope,issued,d=nearPointFallback(s,false)
    check(scope and not issued and d.kind=='protected' and #s.moves==0 and not s.holds
        and not s.cleared and not s.bot.ohaLaneCreepApproachLastOrder,
        'near-goal '..protection..' retains the necessary action instead of moving or clearing it')
end
for _,change in ipairs({'hp','cue','unknown','support'}) do
    local s=nearPointFixture(20,630,'stage')
    local qualify=s.j.QualifyLaneCreepApproach
    s.j.QualifyLaneCreepApproach=function(...)
        local d=qualify(...)
        if s.calls==1 then
            if change=='hp' then s.bot.hp=100 elseif change=='cue' then s.cue=true
            elseif change=='support' then s.supportAllowed=false end
        elseif change=='unknown' then d.allow=false;d.kind='decline';d.reason='damage-budget-unknown' end
        return d
    end
    local scope,issued,d=nearPointFallback(s,true)
    check(scope and not issued and #s.moves==0 and not s.holds and s.cancels==0
        and not s.bot.ohaLaneCreepApproachLastOrder and s.calls>=2,
        'near-goal preview cannot bypass final fresh '..change..' or manufacture an order')
end
do
    local s=nearPointFixture(43.225,666,'stage');s.allow=false
    local qualify=s.j.QualifyLaneCreepApproach
    s.j.QualifyLaneCreepApproach=function(...)
        local d=qualify(...);d.reason='damage-budget-unknown';return d
    end
    local scope,issued,d=nearPointFallback(s,false)
    check(scope and not issued and d.kind=='decline' and d.reason=='damage-budget-unknown'
        and #s.moves==0 and not s.holds,'unknown near-point budget is not a guessed safe Hold')
end
for _,setup in ipairs({false,true}) do
    local s=fixture(false);s.point={x=20,y=0,z=0}
    s.env.target_loc=s.point;s.env.setup=setup and s.point or nil
    local scope=nearPointFallback(s,setup)
    local code=section('\tif GetUnitToLocationDistance(bot, target_loc) > (setup and 30 or 100) then',
        '\n-- Omitting this callback')
    -- The section includes the original Think's final end.
    setfenv(assert(loadstring('return function()\n'..code)),s.env)()()
    check(not scope and s.calls==0 and #s.moves==0 and s.holds==1,
        'feature off retains the actual original '..(setup and '30' or '100')..' terminal tolerance')
end
-- A forward last-hit proposal that failed final qualification owns no work.
-- Compose the real first consumer, the real later drag dispatch, and the real
-- drag runner/action owner. Qualification outcomes are explicit adapter inputs,
-- not a reconstruction of an unrecorded R204 drag opportunity.
local function rejectedApproachThenDrag(s)
    local start=assert(lane:find('\t-- A rejected forward proposal owns no last-hit work.',1,true))
    local finish=assert(lane:find('\tif firingPosition and not firingApproachDeclined then',start,true))
    local code=section('\tlocal positionSeqBefore = bot.ohaLaneCreepPositionTraceSeq',
        '\tif not hitCreep and TrySideTowerResidentShot(')..lane:sub(start,finish-1)
    local jtext=read('bots/FunLib/jmz_func.lua')
    local a=assert(jtext:find('function J.RunSideLaneCreepDrag(',1,true))
    local b=assert(jtext:find('function J.GetLaningDenyTarget(',a,true))
    setfenv(assert(loadstring(jtext:sub(a,b-1))),s.env)()
    s.j.GetSideLaneCreepDrag=function(actor,enemies,tower)
        s.dragQueries=(s.dragQueries or 0)+1
        check(actor==s.bot and enemies==s.env.nInRangeEnemy,'drag uses this caller and fresh current enemies')
        if s.dragAllowed then return s.target,{x=-330,y=0,z=0},{s.target} end
    end
    s.bot.Action_AttackUnit=function(_,target,once)
        check(target==s.target and once==true,'existing drag submits its single fake attack through the real owner')
        s.orders[#s.orders+1]='drag-attack';s.bot.action=4
    end
    return setfenv(assert(loadstring('return function()\n'..code..'\nreturn "later-work" end')),s.env)()
end
do
    local s=fixture();s.core=true;s.dragAllowed=true
    local result=rejectedApproachThenDrag(s)()
    check(result==nil and s.dragQueries==1 and s.orders[1]=='drag-attack'and #s.orders==1,
        'a finally rejected forward proposal must not block independently qualified existing creep drag')
    check(s.bot.ohaCreepDrag and s.bot.ohaCreepDragOrder==s.j.CurrentActionSubmission(s.bot),
        'the actual existing drag runner owns its resulting attack and bounded pull continuation')
end
do
    local s=fixture();s.core=true
    check(rejectedApproachThenDrag(s)()=='later-work'and s.dragQueries==1 and #s.orders==0,
        'a rejected drag alternative falls through without moving, attacking, or canceling other work')
end
for _,selected in ipairs({'deny','reserve-deny'}) do
    local s=fixture();s.core=true;s.dragAllowed=true
    if selected=='deny' then s.env.denyCreep=s.target else s.env.reserveDeny=true end
    rejectedApproachThenDrag(s)()
    check(not s.dragQueries and #s.orders==0 and (selected=='deny' and s.attacks==1 or selected=='reserve-deny' and s.holds==1),
        'a rejected forward proposal retains its original selected '..selected..' before the new drag alternative')
end
do
    local s=fixture();s.core=true;s.dragAllowed=true
    s.env.approachStep=nil;s.env.moveToCreep=false;s.env.hitCreep=nil
    rejectedApproachThenDrag(s)()
    check(s.dragQueries==1 and s.orders[1]=='drag-attack','no forward proposal preserves the original drag path')
end
for _,protection in ipairs({'pending','channel','casting','using','teleport'}) do
    local s=fixture();s.core=true;s.dragAllowed=true;s[protection]=true
    rejectedApproachThenDrag(s)()
    check(not s.dragQueries and #s.orders==0,
        'protected '..protection..' is not a rejected optional move and must never fall through to drag')
end
do
    local s=fixture();s.core=true;s.allow=true;s.dragAllowed=true
    rejectedApproachThenDrag(s)()
    check(#s.moves==1 and not s.dragQueries and not s.bot.ohaCreepDrag,
        'a real qualified forward last-hit move retains priority over optional creep drag')
end
do
    local s=fixture(false);s.core=true;s.dragAllowed=true
    rejectedApproachThenDrag(s)()
    check(not s.dragQueries and #s.moves==1,'feature off keeps the original successful legacy forward consumer')
end
do
    local s=fixture();s.core=true;s.dragAllowed=true;s.j.Customize.TraceLaneDecisions=true
    local lines={};s.env.print=function(line)lines[#lines+1]=line end
    rejectedApproachThenDrag(s)()
    check(#lines==1 and lines[1]:find('phase=fake-attack',1,true)
        and lines[1]:find('context=declined-forward',1,true)and lines[1]:find('apiObserved=true',1,true),
        'the real rejected-forward consumer reports the actual drag API boundary and its context')
    check(lines[1]:find('point=-330.000,0.000',1,true)and lines[1]:find('eligible=1',1,true),
        'trace preserves the already-qualified actual pull point and candidate count')
    s.env.IsLocationPassable=function()return true end
    s.j.GetEnemiesNearLoc=function()return{}end;s.j.GetLastSeenEnemiesNearLoc=function()return{}end
    s.j.RunSideLaneCreepDrag(s.bot,s.env.nInRangeEnemy,nil,true)
    check(#lines==2 and lines[2]:find('phase=pull',1,true)and lines[2]:find('apiObserved=true',1,true)
        and #s.moves==1 and s.moves[1].x==-330,'the pending callback separately reports the real backward Move boundary')
end
do
    local s=fixture();s.core=true;s.dragAllowed=true;s.j.Customize.TraceLaneDecisions=true
    local run=rejectedApproachThenDrag(s);local lines={};s.env.print=function(line)lines[#lines+1]=line end
    s.j.IssueOwnedAction=function()return nil end -- explicit rejected API-boundary fixture
    check(run()=='later-work' and not s.bot.ohaCreepDrag and not s.bot.ohaLaneDragSample and not s.bot.ohaCreepDragNext,
        'a rejected fake attack cannot seize the lane tick, schedule a pull, start a cooldown or arm a result sample')
    check(#lines==1 and lines[1]:find('apiObserved=false',1,true)and lines[1]:find('order=-',1,true)
        and #s.orders==0,'a qualified candidate without a boundary receipt is never logged as an observed API order')
end
do
    local s=fixture();s.core=true;s.dragAllowed=true
    rejectedApproachThenDrag(s)()
    s.env.IsLocationPassable=function()return true end
    s.j.GetEnemiesNearLoc=function()return{}end;s.j.GetLastSeenEnemiesNearLoc=function()return{}end
    s.j.IssueOwnedAction=function()return nil end
    check(not s.j.RunSideLaneCreepDrag(s.bot,s.env.nInRangeEnemy,nil,true) and not s.bot.ohaCreepDrag
        and not s.bot.ohaCreepDragOrder and s.bot.action==1,
        'a rejected pull stops its own fake attack and leaves alternative lane work reachable')
end
for _,selected in ipairs({'deny','reserve-deny'}) do
    local s=fixture();s.core=true;s.dragAllowed=true
    s.env.approachStep=nil;s.env.moveToCreep=false;s.env.hitCreep=nil
    if selected=='deny' then s.env.denyCreep=s.target else s.env.reserveDeny=true end
    rejectedApproachThenDrag(s)()
    check(not s.dragQueries and #s.orders==0 and (selected=='deny' and s.attacks==1 or selected=='reserve-deny' and s.holds==1),
        'the no-forward drag observes the same selected '..selected..' priority as a declined forward approach')
end
do
    local s=fixture();s.core=true;s.dragAllowed=true;s.j.Customize.TraceLaneDecisions=true
    s.env.print=function()error('trace sink unavailable')end
    rejectedApproachThenDrag(s)()
    check(#s.orders==1 and s.bot.ohaCreepDragOrder==s.j.CurrentActionSubmission(s.bot),
        'diagnostic failure cannot prevent or replace the real drag order')
end
do
    local s=fixture();s.core=true;s.dragAllowed=true;s.j.Customize.TraceLaneDecisions=true
    local lines={};s.env.print=function(line)lines[#lines+1]=line end
    rejectedApproachThenDrag(s)()
    local newer=s.j.IssueOwnedAction(s.bot,'other-work','Action_MoveToLocation',{x=0,y=100,z=0})
    local count=#s.orders
    check(not s.j.RunSideLaneCreepDrag(s.bot,s.env.nInRangeEnemy,nil,true)
        and #s.orders==count and s.j.CurrentActionSubmission(s.bot)==newer,
        'the observation keeps the original handoff to a newer actual owner intact')
    check(#lines==2 and lines[2]:find('phase=replaced',1,true)and lines[2]:find('apiObserved=-',1,true),
        'a release with no new API call is not mislabeled as a failed or successful dispatch')
end
local function residentShot(s)
    s.j.GetSideTowerResidentShot=function()return s.target,s.point end
    s.j.GetLaningDenyTarget=function()end
    s.bot.GetNearbyLaneCreeps=function()return{}end
    s.bot.GetCurrentMovementSpeed=function()return 300 end
    local code=section('local function TrySideTowerResidentShot(', '-- This adapter qualifies')
    return setfenv(assert(loadstring(code..'\nreturn TrySideTowerResidentShot')),s.env)()
end
do
    local s=fixture();local work=residentShot(s)
    s.j.SubmitLaneMove=function()return nil end
    check(not work(nil,{},{}), 'a rejected tower preparation cannot consume the tick')
    check(not s.bot.ohaResidentTowerStep and s.cancels==0,
        'no actual tower Move means no wait window or canceled camp work')
end
do
    local s=fixture();local work=residentShot(s)
    check(work(nil,{},{}) and #s.moves==1, 'a qualified resident preparation dispatches its exact point')
    check(work(nil,{},{}) and #s.moves==1, 'the same still-owned movement has one bounded wait window')
    local other=s.j.IssueOwnedAction(s.bot,'other-work','Action_MoveToLocation',{x=0,y=120})
    check(not work(nil,{},{}) and #s.moves==2 and s.j.CurrentActionSubmission(s.bot)==other,
        'the stale tower wait cannot consume later work or replace a newer owner')
end
do
    local code=section('local function IssueLaneTradeShot(', 'local function ShootAtLaneClash(')
        ..section('local function IssueQualifiedSupportMove(', '-- Returning to the lane')
        ..'\nreturn function()\n'
        ..section('\tif not convert and not J.IsFinishingLaningAttack(bot, attackTarget) then\n\t\tlocal target, step, tradeClash',
            '\tif not convert and campPlan ~= nil and campPlan.kind')
        ..'\nreturn "later-work"\nend'
    for _,kind in ipairs({'rejected-step','protected-step','rejected-shot','accepted-step','accepted-shot'}) do
        local s=fixture()
        local shot=kind:find('shot',1,true)~=nil
        local accepted=kind:find('accepted',1,true)~=nil
        s.j.GetSideLaneDuoTrade=function() return s.target,not shot and s.point or nil,s.point end
        s.j.IsFinishingLaningAttack=function() return false end
        s.bot.GetLastAttackTime=function() return 0 end
        s.bot.Action_AttackUnit=function()s.orders[#s.orders+1]='attack' end
        local issue=s.j.IssueOwnedAction
        s.j.IssueOwnedAction=function(...)
            if kind~='rejected-shot' then return issue(...) end
        end
        local tower={};s.env.enemyTower=tower
        local seenTower
        s.j.CanSideSupportAdvance=function(_,point,_,observedTower)
            seenTower=observedTower
            return accepted,{dispatchPoint=point,kind=kind=='protected-step' and 'protected' or 'fixture'}
        end
        local execute=setfenv(assert(loadstring(code)),s.env)()
        local result=execute()
        check((result==nil)==(accepted or kind=='protected-step'),kind..' consumes only an actual order or protected work')
        check(s.cancels==(accepted and 1 or 0),kind..' releases camp work only on actual substitution')
        check(shot or seenTower==tower,kind..' keeps the enemy tower in the final support path check')
    end
end
do
    local s=fixture();local tower={};local clash={x=10,y=20}
    local towerQueries, otherQueries, shots=0,0,{}
    s.j.GetTowerLaneHarassTarget=function()towerQueries=towerQueries+1;return s.towerTarget,clash end
    s.j.GetCoveredRangedLaneShot=function()otherQueries=otherQueries+1;return s.target,clash end
    s.env.IssueLaneTradeShot=function(t,c,_,towerCovered)shots[#shots+1]={t,c,towerCovered};return true end
    local body=section('local function ShootAtLaneClash(', '-- Announcer state')
    local shoot=setfenv(assert(loadstring(body..'\nreturn ShootAtLaneClash')),s.env)()
    check(shoot({},nil,tower,nil) and otherQueries==1 and shots[1][1]==s.target and not shots[1][3],
        'a nearby friendly tower without a covered clash must not hide a qualified ordinary wave shot')
    check(not shoot({},nil,tower,clash) and towerQueries==1 and otherQueries==1,
        'a rejected tower-clash shot cannot bypass its safety and timing checks through the other picker')
    s.towerTarget=s.target
    check(shoot({},nil,tower,clash) and shots[2][3], 'a real tower-clash shot keeps its tower continuation rules')
end
do
    local s=fixture();local tower={};s.env.enemyTower=tower
    s.j.GetSideLaneRejoinAfterYield=function()return 'step',s.target,s.point end
    local attempts=0
    s.env.IssueQualifiedSupportMove=function(point,source,actualTower)
        attempts=attempts+1;check(point==s.point and source=='after-yield-step','the checked return keeps its original point')
        s.returnTower=actualTower;return false,{kind='decline'}
    end
    local rejoin=section('\tif not underPressure and type(J.GetSideLaneRejoinAfterYield)', '\tlocal holdTower, coveredRecovery, holdReason')
    local run=setfenv(assert(loadstring('return function()\n'..rejoin..'\nreturn "later-work"\nend')),s.env)()
    check(run()=='later-work' and attempts==1 and s.returnTower==tower,
        'a rejected final rejoin step preserves the enemy tower and defers to other eligible work')
end
do
    local s=fixture();local tower={};s.env.enemyTower=tower;s.env.reserve=true
    s.j.GetLaningDenyStep=function()end;s.j.GetTowerCoveredLaneClash=function()end
    s.j.GetSideLaneCoverAttack=function()end;s.j.GetSideLaneFinishTarget=function()end
    s.env.LaneCamp.Plan=function()end
    s.j.GetSideLaneDuoTrade=function()return s.target,s.point end
    s.j.GetSideLanePressureTarget=function()end;s.j.GetSideLanePressureStep=function()end
    s.j.GetCoveredRangedLaneShot=function()end
    local bidBlock=section('\t\tif not local_mode_laning_generic and not deny and not reserveDeny',
        '\t\tif deny ~= nil or reserveDeny then return 0.7 end')
    local run=setfenv(assert(loadstring('return function()\n'..bidBlock..'\nreturn 0\nend')),s.env)()
    s.j.CanSideSupportAdvance=function(_,point,_,enemyTower,source)
        check(point==s.point and enemyTower==tower and source=='side-duo-step','bid uses the same exact setup and tower as Think')
        return s.supportAllowed
    end
    s.supportAllowed=false;check(run()==0,'unqualified duo step cannot win a higher mode bid')
    s.supportAllowed=true;check(run()==.68,'the original achievable step keeps its existing score')
    s.j.GetSideLaneDuoTrade=function()end
    s.j.GetSideLanePressureTarget=function()return s.target end
    s.bot.GetSecondsPerAttack=function()return 1.45 end
    s.j.CanSpendLaneTradeTime=function()return s.tradeTime==true end
    check(run()==0,'a pressure bid cannot claim the tick when the same attack time is reserved for a creep')
    s.tradeTime=true;check(run()==.71,'a free pressure shot retains the existing priority')
end
print('PASS lane creep approach real consumers '..checks..' checks')
