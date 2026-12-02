-- Continuation contract tests. Real production functions and submission adapter;
-- API doubles do not emulate navigation, animation, or historical matches.
local function read(p)local f=assert(io.open(p,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s end
local base=read('tests/test_execution_submission_review.lua')
local stop=assert(base:find("for _,kind in ipairs({'creep','support'})",1,true))
local fixture,section=assert(loadstring(base:sub(1,stop-1)..'return fixture,section'))()
local checks,failed=0,{}
local function check(v,msg)checks=checks+1;assert(v,msg)end
local function run(name,f)local ok,e=pcall(f);if not ok then failed[#failed+1]=name..': '..tostring(e)end end
local function install(e,path,a,b)setfenv(assert(loadstring(section(path,a,b))),e)()end

run('recovered mid return',function()
    local s,e,j=fixture();local p={x=200,y=0}
    j.GetRecoveredMidReturnPoint=function()return p,{}end
    j.GetLocationToLocationDistance=function(a,b)return math.abs(a.x-b.x)end
    install(e,'bots/FunLib/jmz_func.lua','function J.RunRecoveredMidReturn(', '-- Handles only an identifiable')
    check(j.RunRecoveredMidReturn(s.bot,2) and #s.calls==1,'fresh recovery move submits once')
    check(j.RunRecoveredMidReturn(s.bot,2) and #s.calls==1,'normal own recovery cache does not churn')
    j.SubmitLaneMove(s.bot,{x=-200,y=0},'another-task')
    check(j.RunRecoveredMidReturn(s.bot,2) and #s.calls==3,'replaced move cannot be counted as continuing recovery')
end)

run('selected yield exact order',function()
    local s,e,j=fixture();local p={x=200,y=0}
    e.LANE_TOP,e.LANE_BOT,e.BOT_MODE_LANING,e.BOT_MODE_DESIRE_ABSOLUTE=1,3,1,1
    e.GetUnitToLocationDistance=function(_,q)return math.abs(q.x)end
    e.IsLocationVisible=function()return true end;e.IsLocationPassable=e.IsLocationVisible
    j.Customize={TestSelectedSideYield=true};j.GetHP=function()return .7 end;j.IsDisabled=function()return false end
    j.GetLocationToLocationDistance=function(a,b)return math.abs(a.x-b.x)end
    j.GetSideLaneYieldPoint=function()return p end
    s.bot.GetAssignedLane=function()return 3 end;s.bot.GetNearbyHeroes=function()return {}end
    s.bot.GetNearbyTowers=function()return {}end;s.bot.GetExtrapolatedLocation=function()return {x=100,y=0}end
    s.bot.IsAlive=function()return true end
    for _,n in ipairs({'IsIllusion','IsRooted','IsUsingAbility','IsCastingAbility','IsChanneling','HasModifier'})do s.bot[n]=function()return false end end
    local order=j.SubmitLaneMove(s.bot,p,'support-yield')
    s.bot.ohaSideLaneYield={point=p,expires=102,issuedAt=100,order=order}
    install(e,'bots/FunLib/jmz_func.lua','function J.KeepSelectedSideYield(', 'function J.GetSideLaneReturnScreen(')
    check(j.KeepSelectedSideYield(s.bot,1),'current safe progressing selected exit still owns its bid')
    j.SubmitLaneMove(s.bot,{x=180,y=0},'another-task')
    check(not j.KeepSelectedSideYield(s.bot,1),'another MOVE cannot inherit old exit authority even with compatible progress')
end)

run('native mid reconnect continuation',function()
    local s,e,j=fixture();local p={x=200,y=0};local state={}
    e.BOT_MODE_ROAM=1;e.TraceNativeMidReconnect=function()end
    s.bot.ohaOwnedMidReconnect=state
    j.PlanOwnedNativeMidReconnect=function()return 'walk',p,state end
    j.GetLocationToLocationDistance=function(a,b)return math.abs(a.x-b.x)end
    install(e,'bots/FunLib/jmz_func.lua','function J.ExecuteOwnedNativeMidReconnect(', '-- This is a handoff guard')
    check(j.ExecuteOwnedNativeMidReconnect(s.bot) and #s.calls==1,'fresh native reconnect submits once')
    check(j.ExecuteOwnedNativeMidReconnect(s.bot) and #s.calls==1,'same current reconnect order remains protected')
    j.SubmitLaneMove(s.bot,{x=-200,y=0},'another-task')
    check(j.ExecuteOwnedNativeMidReconnect(s.bot) and #s.calls==3,'reconnect cannot wait indefinitely on a different MOVE')
end)

for _,kind in ipairs({'lane','contact'})do
 run(kind..' shot continuation',function()
    local s,e,j=fixture();local target={CanBeSeen=function()return true end}
    s.bot.GetLastAttackTime=function()return 0 end;s.bot.GetAttackTarget=function()return target end
    s.bot.GetAttackRange=function()return 600 end;s.bot.GetHealth=function()return 1000 end
    e.GetUnitToLocationDistance=function()return 0 end
    j.IsValidHero=function(x)return x~=nil end;j.IsInRange=function()return true end
    j.GetVisibleThreatAt=function()return 0,false end
    local order=j.IssueOwnedAction(s.bot,'lane-shot','Action_AttackUnit',target,true)
    if kind=='lane'then e.laneShot={target=target,previous=0,clash={},contactUntil=101,order=order};e.kind='focus';e.target=target
    else e.contactShot={target=target,attack=0,expires=101,order=order};e.kind='yield';e.point={}end
    local prefix=section('bots/mode_laning_generic.lua','    if supportExit then laneShot,contactShot=nil,nil;', '\tif not supportExit and bot.ohaCreepDrag')
    local body=section('bots/mode_laning_generic.lua','\t\tif contactShot then',"\t\tif kind == 'peel-cast'")
    local f=setfenv(assert(loadstring('return function() '..prefix..body..' return "next" end')),e)()
    check(f()==nil,'unreleased own shot retains its original short wait')
    j.SubmitLaneMove(s.bot,{x=-100,y=0},'ability-approach')
    check(f()=='next','superseded shot cannot block the next current decision')
 end)
end

local campSource=read('tests/test_7_42_lane_camps.lua')
local campEnd=assert(campSource:find('\ndo\n',1,true))
local campFixture=assert(loadstring(campSource:sub(1,campEnd-1)..'return fixture'))()
run('camp attack publish after API',function()
    local s,bot,_,_,_,camp=campFixture(true)
    local plan=assert(camp.Plan(bot,3));s.now=plan.attackAt or s.now
    bot.Action_AttackUnit=function()error('camp-api-error')end
    local ok,err=pcall(camp.Think,bot,plan)
    check(not ok and tostring(err):find('camp%-api%-error'),'original camp API error is preserved')
    check(plan.drawAt==nil and plan.attackTime==nil,'failed attack must not leave an expected draw/aggro wait')
end)
run('camp wait after replacement',function()
    local s,bot,_,_,_,camp=campFixture(true)
    local plan=assert(camp.Plan(bot,3));s.now=plan.attackAt or s.now
    check(camp.Think(bot,plan) and plan.drawAt~=nil,'normal camp attack enters its short wait')
    bot:Action_MoveToLocation({x=0,y=0})
    check(not camp.Think(bot,plan),'old unreleased camp attack cannot keep waiting after replacement')
end)

run('opening walk identity',function()
    local s,e,j=fixture();s.now=-30;e.Opening={}
    e.GetUnitToLocationDistance=function()return 500 end;j.CanNotUseAction=function()return false end
    install(e,'bots/FunLib/opening_rune.lua','function Opening.Walk(', 'return Opening')
    check(e.Opening.Walk(s.bot,1,{x=500,y=0}) and #s.calls==1,'fresh opening walk submits once')
    check(e.Opening.Walk(s.bot,1,{x=500,y=0}) and #s.calls==1,'normal opening throttle preserves the same current order')
    local gate=setfenv(assert(loadstring('return function() '..section('bots/mode_laning_generic.lua',
        '\t\tif DotaTime() < 0 and bot.ohaOpeningRuneSpot','\t\tif IssueQualifiedSupportMove(opening')..'return "next" end')),e)()
    check(gate()==nil,'main Lane caller also preserves the current opening step')
    j.SubmitLaneMove(s.bot,{x=-100,y=0},'another-task')
    check(gate()=='next','main Lane cannot wait on a replaced opening step')
    check(e.Opening.Walk(s.bot,1,{x=500,y=0}) and #s.calls==3,'old opening throttle cannot claim another move')
end)
run('opening error cannot publish a walk',function()
    local s,e,j=fixture();s.now=-30;e.Opening={}
    e.GetUnitToLocationDistance=function()return 500 end;j.CanNotUseAction=function()return false end
    s.bot.Action_MoveToLocation=function()error('opening-api-error')end
    install(e,'bots/FunLib/opening_rune.lua','function Opening.Walk(', 'return Opening')
    local ok,err=pcall(e.Opening.Walk,s.bot,1,{x=500,y=0})
    check(not ok and tostring(err):find('opening%-api%-error'),'original opening error propagates')
    check(not s.bot.ohaOpeningRuneSpot and not s.bot.ohaOpeningRuneStepAt,'failed opening does not publish spot/throttle')
end)
for _,kind in ipairs({'trade','kite'})do
 run(kind..' shot publish after API',function()
    local s,e,j=fixture();local target={}
    s.bot.GetLastAttackTime=function()return 0 end;s.bot.GetSecondsPerAttack=function()return 1.5 end
    s.bot.GetAttackTarget=function()end;s.bot.Action_AttackUnit=function()error('shot-api-error')end
    s.bot.ohaLaneContact={nextShot=0};e.TraceLaneDecision=function()end
    j.IsFinishingLaningAttack=function()return false end
    local f
    if kind=='trade'then
        f=setfenv(assert(loadstring(section('bots/mode_laning_generic.lua','local function IssueLaneTradeShot(',
            'local function ShootAtLaneClash(')..'return IssueLaneTradeShot')),e)()
    else
        e.kind,e.target,e.release='kite',target,.35
        f=setfenv(assert(loadstring('return function() '..section('bots/mode_laning_generic.lua',
            "\t\tif kind == 'kite' then",'\t\tif not kind then point, avoidControl')..'end')),e)()
    end
    local ok,err=pcall(f,target,{},'test')
    check(not ok and tostring(err):find('shot%-api%-error'),'original shot API error propagates')
    check(not e.laneShot and not e.contactShot and s.bot.ohaLaneContact.nextShot==0,'failed shot acquires no wait or shot throttle')
    j.IssueOwnedAction=function()return nil end -- explicit rejected boundary
    check(f(target,{},'test')~=true and not e.laneShot and not e.contactShot and s.bot.ohaLaneContact.nextShot==0,
        'rejected shot also acquires no protection state')
 end)
end

local function chaseFixture()
    local src=read('tests/test_7_42_native_chase_screen.lua')
    local a=assert(src:find('\narm()\n',1,true))
    local r,bot,j,e,arm,reset=assert(loadstring(src:sub(1,a-1)..'\nreturn r,bot,J,env,arm,reset'))()
    local owner=dofile('tests/helpers/action_owner.lua')(e,j);owner.Install(bot)
    return r,bot,j,arm,reset
end
run('chase lease exact order',function()
    local r,bot,j,arm,reset=chaseFixture();reset();arm();r.mode=16
    check(j.ExecuteNativeChaseScreen(bot,1106.6),'fresh chase brake submits')
    bot:Action_MoveToLocation({x=-6300,y=-1500})
    check(not j.GetNativeChaseScreenLease(bot,1106.7),'another MOVE cannot retain a dispatched chase brake lease')
end)
run('chase brake publish after API',function()
    local r,bot,j,arm,reset=chaseFixture();reset();arm();r.mode=16
    bot.Action_MoveToLocation=function()error('chase-api-error')end
    local ok,err=pcall(j.ExecuteNativeChaseScreen,bot,1106.6)
    check(not ok and tostring(err):find('chase%-api%-error'),'original chase API error propagates')
    check(not bot.ohaNativeChaseLease.sentAt,'failed brake cannot publish dispatch')
end)
run('pending sentry placement cancellation',function()
    local s,e,j=fixture();local p={x=10,y=0}
    e.GetTeamPlayers=function()return {1}end;e.GetTeam=function()return 2 end;e.GetTeamMember=function()return s.bot end
    j.Site={SentryTrueSightRange=1000,IsLocationHaveTrueSight=function()return s.liveWard==true end}
    j.GetDistance=function(a,b)return math.abs(a.x-b.x)end
    install(e,'bots/FunLib/jmz_func.lua','local function HasTeamDetectionArea(', 'function J.IsClosestToDustLocation(')
    j.RecordSentryOrder(s.bot,p)
    check(not j.HasSentryCoverage(p),'no actual placement submission cannot reserve true sight')
    j.IssueOwnedAction(s.bot,'sentry','Action_UseAbilityOnLocation',{},p);j.RecordSentryOrder(s.bot,p)
    check(j.HasSentryCoverage(p),'current submitted placement retains its brief bridge')
    s.bot:Action_ClearActions(true)
    check(not j.HasSentryCoverage(p),'cancelled unobserved placement is not actual true sight')
    s.liveWard=true
    check(j.HasSentryCoverage(p),'live ward remains coverage after order replacement')
end)

local function lastHitFixture()
    local s,e,j=fixture();e.GameTime=e.DotaTime
    s.bot.GetLastAttackTime=function()return 0 end
    j.GetAttackProDelayTime=function()return 0,.3 end
    install(e,'bots/FunLib/jmz_func.lua','function J.IssueLaningAttack(', 'function J.HasPendingLaningLastHit(')
    return s,e,j
end
run('last-hit submission propagation',function()
    local s,e,j=lastHitFixture()
    check(j.IssueLaningAttack(s.bot,{})==j.CurrentActionSubmission(s.bot) and #s.calls==1,
        'last-hit producer returns the real receipt to its consumers')
end)
run('ward travel shot commit',function()
    local s,e,j=lastHitFixture();local target={}
    e.Customize={};j.GetWardTravelLastHit=function()return target,.3 end
    s.bot.Action_AttackUnit=function()error('ward-shot-error')end
    local block=section('bots/mode_ward_generic.lua','                if DotaTime() >= (bot.ohaNextWardTravelShot',
        '                if bot.ohaWardTravelShot and Customize')
    local f=setfenv(assert(loadstring('return function() '..block..'end')),e)()
    local ok,err=pcall(f)
    check(not ok and tostring(err):find('ward%-shot%-error'),'ward travel preserves actual API error')
    check(not s.bot.ohaWardTravelShot and not s.bot.ohaNextWardTravelShot,'unsubmitted ward shot cannot consume its five-second opportunity')
end)
run('native reconnect hit rejection',function()
    local s,e,j=lastHitFixture();e.BOT_MODE_ROAM=1
    s.bot.ohaOwnedMidReconnect={};local traces=0
    e.TraceNativeMidReconnect=function()traces=traces+1 end
    j.PlanOwnedNativeMidReconnect=function()return 'hit',{GetUnitName=function()return 'creep'end}end
    j.IssueOwnedAction=function()return nil end
    install(e,'bots/FunLib/jmz_func.lua','function J.ExecuteOwnedNativeMidReconnect(', '-- This is a handoff guard')
    check(not j.ExecuteOwnedNativeMidReconnect(s.bot) and traces==0,'rejected native reconnect shot cannot report a hit order')
end)
run('native mid last-hit rejection',function()
    local s,e,j=lastHitFixture();local creep={}
    s.bot.ohaEngineMid=true;s.bot.GetSecondsPerAttack=function()return 1.5 end
    s.bot.GetAttackRange=function()return 600 end;s.bot.GetAttackTarget=function()end
    s.bot.GetNearbyLaneCreeps=function()return {creep}end;s.bot.GetNearbyTowers=function()return {}end
    s.bot.IsDisarmed=function()return false end
    j.IsLaning=function()return true end;j.IsInLaningPhase=j.IsLaning
    j.CanNotUseAction=function()return false end;j.HasPendingLaningLastHit=j.CanNotUseAction
    j.IsValid=function(x)return x~=nil end;j.IsAttacking=j.CanNotUseAction
    j.GetNearbyHeroes=function()return {}end;j.IsLaningUnderPressure=j.CanNotUseAction
    j.GetLaningAttackDamage=function()return 100 end;j.GetLaningLastHitTarget=function()return creep,false end
    j.IssueOwnedAction=function()return nil end
    install(e,'bots/FunLib/jmz_func.lua','function J.TrySecureNativeMidLastHit(', '-- The tower is about to take')
    check(not j.TrySecureNativeMidLastHit(s.bot),'rejected native last hit cannot report success')
end)
run('watcher dispatch identity',function()
    local s,e,j=fixture();local p={x=200,y=0};s.bot.ohaWatcherRecoveryUntil=110
    install(e,'bots/FunLib/jmz_func.lua','function J.CanSendStalledWatcherMove(', 'function J.GetStalledWatcherExit(')
    j.RecordStalledWatcherMove(s.bot,p)
    check(not s.bot.ohaWatcherMove,'unsubmitted point cannot acquire Watcher dispatch')
    j.SubmitLaneMove(s.bot,p,'watcher');j.RecordStalledWatcherMove(s.bot,p)
    check(not j.CanSendStalledWatcherMove(s.bot),'current Watcher move retains original send throttle')
    j.SubmitLaneMove(s.bot,{x=-200,y=0},'another-task')
    check(j.CanSendStalledWatcherMove(s.bot),'replaced Watcher move cannot keep the selected executor waiting')
end)
run('watcher failure attribution',function()
    local s,e,j=fixture();local p={x=200,y=0};s.bot.ohaWatcherRecoveryUntil=110
    j.GetLocationToLocationDistance=function(a,b)return math.abs(a.x-b.x)end
    install(e,'bots/FunLib/jmz_func.lua','function J.CanSendStalledWatcherMove(', 'function J.GetStalledWatcherExit(')
    local f=setfenv(assert(loadstring('return function() '..section('bots/FunLib/jmz_func.lua',
        '\tlocal last = bot.ohaWatcherMove\n\tif last','\n\tlocal failures = bot.ohaWatcherBadSteps')..'\nend')),e)()
    j.SubmitLaneMove(s.bot,p,'watcher');j.RecordStalledWatcherMove(s.bot,p)
    e.now,e.origin=101.2,s.bot:GetLocation();f()
    check(s.bot.ohaWatcherBadSteps and #s.bot.ohaWatcherBadSteps==1,'unchanged own no-progress order retains old bounded failure policy')
    s.bot.ohaWatcherBadSteps=nil;s.now=102
    j.SubmitLaneMove(s.bot,p,'watcher');j.RecordStalledWatcherMove(s.bot,p)
    j.SubmitLaneMove(s.bot,{x=-200,y=0},'another-task')
    e.now=103.2;f()
    check(not s.bot.ohaWatcherBadSteps,'replacement cannot be blamed on the old path and blacklist its direction')
end)

run('Invoker zero-based queue reader',function()
    local s,e,j=fixture();e.X={};e.print=function()end
    local queried={};s.bot.NumQueuedActions=function()return s.queue end
    s.bot.GetQueuedActionType=function(_,i)queried[#queried+1]=i;if i<0 or i>=s.queue then return -1 end;return s.invalid and i==0 and -1 or 7 end
    install(e,'bots/BotLib/hero_invoker.lua','function X.ConsiderClearActions()', '-- cast/use a spell available')
    for n=0,5 do
        s.queue=n;s.calls={};queried={};e.X.ConsiderClearActions()
        check(#s.calls==0 and #queried==n and (n==0 or queried[1]==0 and queried[n]==n-1),
            'normal Invoker queue '..n..' must not be cleared by an out-of-range read')
    end
    s.queue=1;s.invalid=true;queried={};e.X.ConsiderClearActions()
    check(#s.calls==1 and queried[1]==0,'existing invalid-head policy sees the actual first entry')
    s.queue=6;s.calls={};queried={};e.X.ConsiderClearActions()
    check(#s.calls==1 and #queried==0,'existing six-action backlog policy is unchanged')
end)
run('tower attack commit',function()
    local s,e,j=fixture();s.bot.GetAttackTarget=function()end
    s.bot.GetSecondsPerAttack=function()return 1 end;j.IsAttacking=function()return false end
    s.bot.Action_AttackUnit=function()error('tower-attack-error')end
    install(e,'bots/FunLib/jmz_func.lua','function J.IssueTowerDefenseAttack(', 'function J.GetTowerDefenseTarget(')
    local ok,err=pcall(j.IssueTowerDefenseAttack,s.bot,{})
    check(not ok and tostring(err):find('tower%-attack%-error'),'tower attack preserves API failure')
    check(not s.bot.ohaTowerAttack,'failed tower attack cannot publish its retry-suppression cache')
end)
run('tower attack current cache',function()
    local s,e,j=fixture();local target={}
    s.bot.GetAttackTarget=function()return target end;s.bot.GetSecondsPerAttack=function()return 1 end
    j.IsAttacking=function()return false end
    install(e,'bots/FunLib/jmz_func.lua','function J.IssueTowerDefenseAttack(', 'function J.GetTowerDefenseTarget(')
    check(j.IssueTowerDefenseAttack(s.bot,target) and #s.calls==1,'fresh tower attack submits')
    check(j.IssueTowerDefenseAttack(s.bot,target) and #s.calls==1,'own short tower-attack cache prevents windup churn')
    j.SubmitLaneMove(s.bot,{x=-100,y=0},'another-task')
    check(j.IssueTowerDefenseAttack(s.bot,target) and #s.calls==3,'old tower attack cache cannot treat a replacement as its own shot')
end)
run('wisdom movement commit',function()
    local s,e,j=fixture();s.bot.rune={};e.vLocation={x=500,y=0}
    e.GetUnitToLocationDistance=function()return 500 end
    local original=s.bot.Action_MoveToLocation;s.bot.Action_MoveToLocation=function()error('wisdom-move-error')end
    local f=setfenv(assert(loadstring('return function() '..section('bots/mode_rune_generic.lua',
        '\t\t\t\tif GetUnitToLocationDistance(bot, vLocation) < 250 then',
        '\t\t\telse\n\t\t\t\tnInRangeEnemy')..'end')),e)()
    local ok,err=pcall(f)
    check(not ok and tostring(err):find('wisdom%-move%-error'),'wisdom movement preserves original API failure')
    check(not s.bot.ohaWisdomMoveUntil,'unsubmitted wisdom step cannot reserve a two-second movement window')
    s.bot.Action_MoveToLocation=original;f()
    check(s.bot.ohaWisdomMoveUntil==102 and e.wisdomOrder==j.CurrentActionSubmission(s.bot),
        'normal wisdom movement records its actual current order and original window')
end)

local function idleFixture()
    local src=read('tests/test_7_42_laning_decisions.lua')
    local a=assert(src:find('-- R170 3:44.63',1,true))
    local make=assert(loadstring(src:sub(1,a-1)..'return fixture'))()
    local s,e,_,_,bot=make(false,false);local j=e.J
    s.time=100;bot.GetLastAttackTime=function()return 0 end
    bot.GetActiveMode=function()return 1 end;bot.DistanceFromFountain=function()return 5000 end
    bot.GetAttackTarget=function()end
    j.IsDefending=function()return false end;j.IsDoingRoshan=j.IsDefending;j.IsDoingTormentor=j.IsDefending;j.IsRetreating=j.IsDefending
    j.HasQueuedAction=function()return s.queue==true end
    j.GetEnemiesNearLoc=function()return {}end;j.GetLastSeenEnemiesNearLoc=j.GetEnemiesNearLoc
    j.GetHP=function()return .9 end;j.GetMP=j.GetHP
    j.CanNotUseAction=j.IsDefending;j.IsTryingtoUseAbility=j.IsDefending
    install(e,'bots/FunLib/jmz_func.lua','function J.CheckBotIdleState(', 'local watcherExitSteps =')
    local owner=e.require('bots/FunLib/action_owner')
    local api={ActionQueue_UseAbility=function()s.queue=true end,
        Action_ClearActions=function(_,stop)s.queue=false;s.orders[#s.orders+1]={'hold',stop}end}
    owner.Install(api);bot.Action_ClearActions=api.Action_ClearActions
    return s,e,j,bot,function()api.ActionQueue_UseAbility(bot,{})end
end
run('fresh queue versus old idle sample',function()
    local s,e,j,bot,enqueue=idleFixture()
    for t=100,108 do s.time=t;j.CheckBotIdleState()end
    s.time=109;enqueue();s.orders={};j.CheckBotIdleState()
    check(s.queue and #s.orders==0 and not bot.ohaIdleRecoveryUntil,'old stationary clock cannot clear a newly submitted queue')
end)
run('stale queue keeps existing recovery',function()
    local s,e,j,bot,enqueue=idleFixture();enqueue()
    for t=100,109 do s.time=t;j.CheckBotIdleState()end
    check(not s.queue and s.orders[#s.orders][1]=='hold' and s.orders[#s.orders][2]==false,
        'the same stale queue remains eligible for the existing bounded clear')
end)
run('repeated Move cannot hide position stasis',function()
    local s,e,j,bot=idleFixture()
    for t=100,109 do
        s.time=t;j.SubmitLaneMove(bot,{x=500,y=0},'repeated-move');j.CheckBotIdleState()
    end
    check(bot.ohaIdleRecoveryUntil and bot.ohaIdleRecoveryUntil>109,
        'fresh Move IDs cannot endlessly restart the old physical no-progress clock')
end)

run('Elder Titan minion preserves hero channel',function()
    local s,e,j=fixture();e.X={};local phase,channel=true,false
    local stomp={IsInAbilityPhase=function()return phase end}
    local returning={IsHidden=function()return false end,GetCooldownTimeRemaining=function()return 0 end}
    s.bot.GetAbilityByName=function(_,name)return name=='elder_titan_echo_stomp' and stomp or returning end
    s.bot.IsChanneling=function()return channel end;s.bot.IsCastingAbility=function()return false end;s.bot.IsUsingAbility=s.bot.IsCastingAbility
    e.GetBot=function()return s.bot end;s.bot.IsAlive=function()return true end
    s.bot.NumQueuedActions=function()return s.queue and 1 or 0 end
    for _,name in ipairs({'IsInvulnerable','HasModifier','IsStunned','IsHexed','IsNightmared','IsSilenced'})do s.bot[name]=function()return false end end
    install(e,'bots/FunLib/jmz_func.lua','function J.HasQueuedAction(', '-- Lane movement ownership:')
    j.Utils={IsUnitWithName=function()return true end}
    local unit={IsUsingAbility=function()return false end,IsCastingAbility=function()return false end}
    e.Minion={MinionThink=function()end};e.ConsiderEchoStomp=function()return 1 end;e.ConsiderReturnMinion=function()return 0 end
    install(e,'bots/BotLib/hero_elder_titan.lua','function SpiritShouldBeAvailable()', 'function ConsiderMoveAstralSpirit(')
    install(e,'bots/BotLib/hero_elder_titan.lua','function X.MinionThink(', 'function X.SkillsComplement(')
    e.X.MinionThink(unit)
    check(#s.calls==0,'spirit callback cannot cancel hero Echo Stomp windup')
    phase,channel=false,true;e.X.MinionThink(unit)
    check(#s.calls==0,'spirit callback cannot clear another hero channel such as TP')
    channel=false;e.X.MinionThink(unit)
    check(#s.calls==1 and s.calls[1][1]=='Action_UseAbility' and s.calls[1][2]==stomp,'normal ready spirit may still request the hero stomp')
    s.queue=true;s.calls={};e.X.MinionThink(unit)
    check(#s.calls==0,'spirit callback also respects the hero existing queue through the common guard')
end)
run('Lion channel ownership',function()
    local s,e,j=fixture();e.X={};e.abilityE={};local active={name='tp'}
    s.bot.IsChanneling=function()return true end;s.bot.GetCurrentActiveAbility=function()return active end
    s.bot.GetNearbyCreeps=function()return {{HasModifier=function()return true end}}end
    j.GetNearbyHeroes=function()return {}end;j.IsRetreating=function()return true end;j.CanNotUseAbility=function()return true end
    e.BOT_ACTION_DESIRE_HIGH=1;e.BOT_ACTION_DESIRE_NONE=0
    install(e,'bots/BotLib/hero_lion.lua','function X.ConsiderStopDrain()', 'function X.ConsiderQ(')
    install(e,'bots/BotLib/hero_lion.lua','function X.SkillsComplement()', 'function X.ConsiderStopDrain(')
    e.X.SkillsComplement()
    check(#s.calls==0,'another caster drain modifier cannot make Lion cancel his TP')
    active=e.abilityE;e.X.SkillsComplement()
    check(#s.calls==1 and s.calls[1][1]=='Action_ClearActions','own Mana Drain can still be stopped by existing retreat decision')
end)
for _,hero in ipairs({'elder_titan','ringmaster','void_spirit'})do
 run(hero..' exclusive independent spells',function()
    local s,e,j=fixture();e.X={};local first=true
    s.bot.IsCastingAbility=function()return false end;s.bot.IsChanneling=s.bot.IsCastingAbility
    s.bot.NumQueuedActions=function()return 0 end;s.bot.GetLevel=function()return 10 end
    j.CanNotUseAbility=function()return false end;j.GetProperTarget=function()end;j.GetNearbyHeroes=function()return {}end
    j.IsPTReady=function()return true end
    install(e,'bots/FunLib/jmz_func.lua','function J.SetQueuePtToINT(', 'function J.IsPTReady(')
    local api={ActionQueue_UseAbilityOnLocation=function(_,a,p)s.calls[#s.calls+1]={'ActionQueue_UseAbilityOnLocation',a,p}end}
    s.owner.Install(api);s.bot.ActionQueue_UseAbilityOnLocation=api.ActionQueue_UseAbilityOnLocation
    local expected,later
    if hero=='elder_titan'then
        local spells={}
        s.bot.GetAbilityByName=function(_,name)spells[name]=spells[name] or {};return spells[name]end
        expected=s.bot:GetAbilityByName('elder_titan_ancestral_spirit');later=s.bot:GetAbilityByName('elder_titan_earth_splitter')
        e.ConsiderEchoStomp=function()return 0 end
        e.ConsiderAstralSpirit=function()return first and 1 or 0,{}end
        e.ConsiderEarthSplitter=function()return 1,{}end;e.ConsiderMoveAstralSpirit=function()return 1,{}end
        install(e,'bots/BotLib/hero_elder_titan.lua','function X.SkillsComplement()', 'function ConsiderAstralSpirit(')
    elseif hero=='ringmaster'then
        for _,name in ipairs({'WhoopeeCushion','WheelOfWonder','TameTheBeastsCrack','TameTheBeasts'})do e.X['Consider'..name]=function()return 0 end end
        for _,name in ipairs({'EscapeAct','ImpalementArts','StrongmanTonic','Spotlight','FunhouseMirror','CrystalBall','WeightedPie','Unicycle'})do
            local n=name;e[n]={};e.X['Consider'..n]=function()return (n=='EscapeAct' and not first) and 0 or 1,{}end
        end
        expected,later=e.EscapeAct,e.ImpalementArts
        install(e,'bots/BotLib/hero_ringmaster.lua','function X.SkillsComplement()', 'function X.ConsiderTameTheBeasts(')
    else
        e.AstralStep,e.AetherRemnant,e.Dissimilate,e.ResonantPulse={},{},{},{}
        e.X.ConsiderAstralStep=function()return 0 end
        e.X.ConsiderAetherRemnant=function()return first and 1 or 0,{}end
        e.X.ConsiderDissimilate=function()return 1 end;e.X.ConsiderResonantPulse=function()return 1 end
        expected,later=e.AetherRemnant,e.Dissimilate
        install(e,'bots/BotLib/hero_void_spirit.lua','function X.SkillsComplement()', 'function X.ConsiderAetherRemnant(')
    end
    local function casts()
        local a={};for _,c in ipairs(s.calls)do if c[1]:find('UseAbility',1,true)then a[#a+1]=c end end;return a
    end
    e.X.SkillsComplement();local a=casts()
    check(#a==1 and a[1][2]==expected,'selected first independent spell cannot be overwritten in the same callback')
    first=false;s.calls={};e.X.SkillsComplement();a=casts()
    check(#a==1 and a[1][2]==later,'next existing priority remains reachable when the earlier option declines')
 end)
end
run('Legion queued preparation survives Duel',function()
    local s,e,j=fixture();e.X={};local target={};local ready=true;local mana=100
    e.X.ConsiderR=function()return 1,target end;j.SetReportMotive=function()end
    e.abilityW={IsTrained=function()return true end,IsFullyCastable=function()return ready end,GetManaCost=function()return 10 end}
    e.abilityR={GetManaCost=function()return 10 end};e.talent5={IsTrained=function()return false end}
    local mail={IsFullyCastable=function()return true end,GetManaCost=function()return 7 end}
    j.IsItemAvailable=function()return ready and mail or nil end;s.bot.GetMana=function()return mana end
    local f=setfenv(assert(loadstring('return function() '..section('bots/BotLib/hero_legion_commander.lua',
        '\tcastRDesire, castRTarget, sMotive = X.ConsiderR()', '\tcastQDesire, castQTarget, sMotive = X.ConsiderQ()')..'end')),e)()
    f()
    check(#s.calls==3 and s.calls[3][1]=='ActionQueue_UseAbilityOnEntity' and s.calls[3][2]==e.abilityR,
        'Duel must follow its actual queued Press/Blade Mail preparation')
    ready=false;s.calls={};f()
    check(#s.calls==1 and s.calls[1][1]=='Action_UseAbilityOnEntity','Duel without preparation keeps the original direct API')
    ready=true;mana=26;s.calls={};f()
    check(#s.calls==2 and s.calls[1][2]==e.abilityW and s.calls[2][2]==e.abilityR,
        'preparation must reserve aggregate mana for the actual Duel, not double-spend its budget')
end)
run('pregame ability caller ownership gate',function()
    local s,e,j=fixture();s.now=-30;e.Opening={}
    e.GetUnitToLocationDistance=function()return 500 end;j.CanNotUseAction=function()return false end
    s.bot.IsIllusion=function()return false end;e.RefreshBotHandle=function()return false end
    e.GAME_STATE_PRE_GAME=1;e.GetGameState=function()return 1 end
    install(e,'bots/FunLib/opening_rune.lua','function Opening.Walk(', 'return Opening')
    e.OpeningRune={Target=function()return 1,{x=500,y=0}end,Walk=e.Opening.Walk}
    setfenv(assert(loadstring(section('bots/ability_item_usage_generic.lua','function AbilityUsageThink()',
        '\tif not bot:IsHero() or not bot:IsAlive()')..'end')),e)()
    e.AbilityUsageThink();check(#s.calls==1,'pregame ability callback starts the original opening walk')
    j.SubmitLaneMove(s.bot,{x=-100,y=0},'another-task');e.AbilityUsageThink()
    check(#s.calls==3,'ability callback cannot skip a replaced opening walk merely because of old throttle time')
end)

run('Rubick specialized stolen spell commits before generic fallback',function()
    local s,e,j=fixture();local selected=true;local ready=true;local generic=0
    j.GetProperTarget=function()return {}end;j.CanNotUseAbility=function()return false end
    e.GetBot=function()return s.bot end
    local spell={GetName=function()return 'abaddon_aphotic_shield' end,IsFullyCastable=function()return ready end}
    local specialist={};local ae=setmetatable({X=specialist,bot=s.bot,J=j,GetBot=e.GetBot},{__index=_G})
    specialist.ConsiderAphoticShield=function()return selected and 1 or 0,{}end
    install(ae,'bots/FunLib/rubick_hero/abaddon.lua','function X.ConsiderStolenSpell(', 'function X.ConsiderMistCoil(')
    local originalRequire=e.require
    e.require=function(path)
        if path:find('/rubick_hero/',1,true)then
            return path:find('/abaddon',1,true) and specialist or {ConsiderStolenSpell=function()end}
        end
        if path:find('/jmz_func',1,true)then return j end
        return originalRequire(path)
    end
    install(e,'bots/FunLib/rubick_utility.lua','local Abaddon =', 'function X.ConsiderSpellBehavior(')
    e.X.LoadAbilityProperties=function()generic=generic+1;return {isForNoTarget=true}end
    e.X.ConsiderSpellBehavior=function()return 1 end
    j.SetReportMotive=function()end;j.SetQueuePtToINT=function()end
    e.X.ConsiderStolenSpell(spell)
    check(generic==0 and #s.calls==1 and s.calls[1][2]==spell,'specialist API call cannot be overwritten by generic fallback in the same dispatch')
    selected=false;s.calls={};e.X.ConsiderStolenSpell(spell)
    check(generic==1 and #s.calls==1 and s.calls[1][1]=='ActionQueue_UseAbility','generic fallback remains reachable when every specialist declines')
    ready=false;s.calls={};e.X.ConsiderStolenSpell(spell)
    check(#s.calls==0 and generic==1,'unavailable generic spell still declines without acquiring a submission')
end)
run('Rubick stolen slots commit before another independent spell',function()
    local s,e,j=fixture();local first,second=true,true
    local slots={{GetName=function()return 'first' end,IsFullyCastable=function()return first end},
        {GetName=function()return 'second' end,IsFullyCastable=function()return second end}}
    s.bot.GetAbilityInSlot=function(_,i)return slots[i-2]end
    j.CanNotUseAbility=function()return false end;j.GetHP=function()return .2 end;j.GetProperTarget=function()end
    e.SpellSteal={};e.R={ConsiderStolenSpell=function(a)s.bot:Action_UseAbilityOnEntity(a,{})end}
    e.X.ConsiderSpellSteal=function()return 1,{}end
    install(e,'bots/BotLib/hero_rubick.lua','function X.ConsiderStolenSpell1()', 'function X.ConsiderSpellSteal(')
    install(e,'bots/BotLib/hero_rubick.lua','function X.SkillsComplement()', 'function X.ConsiderTelekinesis(')
    e.X.SkillsComplement()
    check(#s.calls==1 and s.calls[1][2]==slots[1],'first actual stolen spell cannot be replaced by second slot or native Spell Steal')
    first=false;s.calls={};e.X.SkillsComplement()
    check(#s.calls==1 and s.calls[1][2]==slots[2],'empty or unavailable first slot cannot block the second actual choice')
    second=false;s.calls={};e.X.SkillsComplement()
    check(#s.calls==1 and s.calls[1][2]==e.SpellSteal,'both declined slots preserve the existing native spell priority')
end)

run('stolen Shuriken targets the selected unit',function()
    local s,e,j=fixture();local target={unit=true}
    e.GetBot=function()return s.bot end
    j.CanNotUseAbility=function()return false end;j.GetProperTarget=function()return target end
    j.GetNearbyHeroes=function()return {}end;j.GetAlliesNearLoc=j.GetNearbyHeroes
    s.bot.GetLevel=function()return 10 end;s.bot.GetMana=function()return 100 end;s.bot.GetMaxMana=s.bot.GetMana
    s.bot.GetHealth=s.bot.GetMana;s.bot.GetMaxHealth=s.bot.GetMana
    local spell={GetName=function()return 'bounty_hunter_shuriken_toss' end}
    local selected=true;e.X.ConsiderShurikenToss=function()return selected and 1 or 0,target end
    install(e,'bots/FunLib/rubick_hero/bounty_hunter.lua','function X.ConsiderStolenSpell(', 'function X.ConsiderShurikenToss(')
    e.X.ConsiderStolenSpell(spell)
    check(#s.calls==1 and s.calls[1][3]==target,'Shuriken API receives its selected unit, not the ability handle')
    selected=false;s.calls={};e.X.ConsiderStolenSpell(spell)
    check(#s.calls==0,'declined Shuriken still emits no action')
end)
for _,kind in ipairs({'hero','stolen'})do
 run(kind..' Brain Sap argument shape',function()
    local s,e,j=fixture();local point={x=50,y=30};local target={GetLocation=function()return point end}
    local api={ActionQueue_UseAbilityOnLocation=function(_,a,p)s.calls[#s.calls+1]={'ActionQueue_UseAbilityOnLocation',a,p}end}
    s.owner.Install(api);s.bot.ActionQueue_UseAbilityOnLocation=api.ActionQueue_UseAbilityOnLocation
    local behavior,targetType=8,2
    local spell={GetName=function()return 'bane_brain_sap' end,IsTrained=function()return true end,
        GetTargetType=function()return targetType end,GetBehavior=function()return behavior end}
    e.ABILITY_BEHAVIOR_UNIT_TARGET,e.ABILITY_BEHAVIOR_POINT=8,16
    e.bit={band=function(a,b)local n,p=0,1;while a>0 and b>0 do if a%2==1 and b%2==1 then n=n+p end;a,b,p=math.floor(a/2),math.floor(b/2),p*2 end;return n end}
    e.____exports={};install(e,'bots/FunLib/utils.lua','function ____exports.AbilityBehaviorHasFlag(', 'local everySecondsCallRegistry =')
    j.Utils=e.____exports;j.SetReportMotive=function()end;j.SetQueuePtToINT=function()end
    e.abilityWFirstType=1 -- Old mask-comparison branch; this is not a cast-shape flag.
    local selected=true
    local f
    if kind=='hero'then
        e.abilityW=spell;e.X.ConsiderW=function()return selected and 1 or 0,target end
        f=setfenv(assert(loadstring('return function() '..section('bots/BotLib/hero_bane.lua',
            '\tcastWDesire, castWTarget, sMotive = X.ConsiderW()', '\tcastRDesire, castRTarget, sMotive = X.ConsiderR()')..'end')),e)()
    else
        e.GetBot=function()return s.bot end
        j.CanNotUseAbility=function()return false end;j.GetProperTarget=function()return target end
        j.GetNearbyHeroes=function()return {}end;j.GetAlliesNearLoc=j.GetNearbyHeroes
        s.bot.GetLevel=function()return 10 end;s.bot.GetMana=function()return 100 end;s.bot.GetMaxMana=s.bot.GetMana
        e.X.ConsiderBrainSap=function()return selected and 1 or 0,target end
        install(e,'bots/FunLib/rubick_hero/bane.lua','function X.ConsiderStolenSpell(', 'function X.ConsiderEnfeeble(')
        f=function()e.X.ConsiderStolenSpell(spell)end
    end
    f();check(#s.calls==1 and s.calls[1][1]=='ActionQueue_UseAbilityOnEntity' and s.calls[1][3]==target,
        'unit-target Brain Sap retains the selected unit even if its target-category mask changed')
    behavior=48;s.calls={};f()
    check(#s.calls==1 and s.calls[1][1]=='ActionQueue_UseAbilityOnLocation' and s.calls[1][3]==point,
        'point-target behavior uses the target unit location and a location API')
    behavior=24;s.calls={};f()
    check(#s.calls==1 and s.calls[1][1]=='ActionQueue_UseAbilityOnEntity' and s.calls[1][3]==target,
        'optional point behavior does not discard a still-supported unit target')
    selected=false;s.calls={};f();check(#s.calls==0,'no Brain Sap selection still declines without orders')
 end)
end

run('Brewmaster submits the chosen companion spell',function()
    local s,e,j=fixture();local companion,split=true,false
    j.CanNotUseAbility=function()return false end
    for _,name in ipairs({'CinderBrew','ThunderClap','DrunkenBrawler','LiquidCourage'})do e.X['Consider'..name]=function()return 0 end end
    e.X.ConsiderPrimalCompanion=function()return companion and 1 or 0 end
    e.X.ConsiderPrimalSplit=function()return split and 1 or 0 end
    e.PrimalCompanion,e.PrimalSplit={},{}
    install(e,'bots/BotLib/hero_brewmaster.lua','function X.SkillsComplement()', 'function X.ConsiderThunderClap(')
    e.X.SkillsComplement()
    check(#s.calls==1 and s.calls[1][2]==e.PrimalCompanion,'a companion decision must not submit the unavailable Primal Split')
    companion,split=false,true;s.calls={};e.X.SkillsComplement()
    check(#s.calls==1 and s.calls[1][2]==e.PrimalSplit,'the original separate Primal Split priority remains unchanged')
end)
run('Storm reserves the complete queued spell cost',function()
    local s,e,j=fixture();local mana=225;local target={}
    e.StaticRemnant,e.ElectricVortex={GetManaCost=function()return 200 end},{GetManaCost=function()return 200 end}
    e.X.ConsiderElectricVortex=function()return 1,target end
    s.bot.GetMana=function()return mana end;s.bot.HasScepter=function()return false end
    j.CanCastAbility=function()return true end;j.SetQueuePtToINT=function()end
    local api={ActionQueue_Delay=function(_,t)s.calls[#s.calls+1]={'ActionQueue_Delay',t}end}
    s.owner.Install(api);s.bot.ActionQueue_Delay=api.ActionQueue_Delay
    local f=setfenv(assert(loadstring('return function() '..section('bots/BotLib/hero_storm_spirit.lua',
        '\tElectricVortexDesire, ElectricVortexTarget = X.ConsiderElectricVortex()', '\tStaticRemnantDesire, StaticRemnantLocation = X.ConsiderStaticRemnant()')..'end')),e)()
    f();check(#s.calls==1 and s.calls[1][1]=='Action_UseAbilityOnEntity','individually ready spells cannot queue a combo whose aggregate cost is unavailable')
    mana=600;s.calls={};f()
    check(#s.calls==3 and s.calls[1][2]==e.ElectricVortex and s.calls[3][2]==e.StaticRemnant,
        'a funded combo retains Vortex then its existing delay then Remnant')
    mana=500;s.calls={};f()
    check(#s.calls==1 and s.calls[1][1]=='Action_UseAbilityOnEntity','the existing 150 mana margin remains a reserve, not an insufficient-mana trigger')
end)

for _,e in ipairs(failed)do io.stderr:write('FAIL '..e..'\n')end
assert(#failed==0,tostring(#failed)..' continuation review groups failed')
print('PASS execution review loop '..checks..' checks')
