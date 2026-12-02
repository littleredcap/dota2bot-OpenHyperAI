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

for _,e in ipairs(failed)do io.stderr:write('FAIL '..e..'\n')end
assert(#failed==0,tostring(#failed)..' continuation review groups failed')
print('PASS execution review loop '..checks..' checks')
