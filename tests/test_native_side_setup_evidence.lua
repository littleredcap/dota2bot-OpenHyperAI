-- The actual native planner/trace consumes completed qualification values.
-- This observation change must not issue an order or rerun a threat query.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local source=read('tests/test_native_side_lane_handoff.lua')
local at=assert(source:find('\ndo\n',1,true))
local fixture=assert(loadstring(source:sub(1,at-1)..'\nreturn fixture'))()
local model=dofile('bots/FunLib/lane_creep_approach.lua')
local checks=0
local function check(v,why)checks=checks+1;assert(v,why)end
local function point(x)return{x=x,y=0,z=0}end
local function path(x)
    return{point=point(x),seconds=1.6,passable=true,visible=true,sameHeight=true,towerClear=true,
        recentEvaluated=true,unmatchedIDs={},heroEvaluated=true,nonheroEvaluated=true,
        projectileEvaluated=true,heroDamage=300,nonheroDamage=20,projectileDamage=10,contacts=1,control=false}
end
local function decisions()
    local hidden={GetLocation=function()error('trace must not query its target')end,
        GetHealth=function()error('trace must not query target health')end}
    local input={active=true,purpose='lane-setup',clock=180,observedAt=180,originObservedAt=180,
        origin=point(0),point=point(300),health=1000,requiredSeconds=1.8,target=hidden,
        evaluated={path={path(150),path(300)},arrivalSeconds=1.8}}
    local a=model.Evaluate(input)
    check(a.reason=='damage-budget','first candidate really fails the original damage model')
    input={active=true,purpose='lane-setup',clock=180,observedAt=180,originObservedAt=180,
        origin=point(0),point=point(700),health=1000,requiredSeconds=3.1,target=hidden,
        evaluated={path={},arrivalSeconds=3.1}}
    local b=model.Evaluate(input)
    check(b.reason=='full-action-horizon','last candidate really fails a different original gate')
    b.attempts={{source='hold',kind=a.kind,reason=a.reason,point=a.point,intentGoal=point(800),evaluated=a.evaluated},
        {source='pressure-rear',kind=b.kind,reason=b.reason,point=b.point,intentGoal=b.point,evaluated=b.evaluated}}
    return b
end
for _,tracing in ipairs({true,false})do
    local s=fixture();local J=s.env.J;s.action=1
    J.Customize.NativeSideLaneTaskHandoff=true
    J.Customize.TraceEngineDispatch=tracing;J.Customize.TraceNativeSideActions=tracing
    J.UsesSideLaneCreepApproach=function()return true end
    local decision=decisions();local queries=0
    J.GetLaningCreepPosition=function()queries=queries+1;return nil,decision end
    local bid=s.handoff.Desire(s.bot,nil,'setup-proof')
    check(bid==nil and #s.commands==0 and queries==1,'observation retains the same refusal and original single planner call')
    if tracing then
        local details=s.probeDetails or ''
        check(details:find('setupAttempts=count:2',1,true)
            and details:find('hold|decline|damage-budget',1,true)
            and details:find('pressure-rear|decline|full-action-horizon',1,true),
            'all original setup attempts must reach native trace rather than only the last refusal')
        check(details:find('hp:1000.000;seconds:3.100',1,true)
            and details:find('goal:800.000,0.000',1,true)
            and details:find('300.000/20.000/10.000/1.000/false/true/true/true/0',1,true),
            'trace retains original actor/time, actual/intent points and evaluated path budgets without target queries')
    else check(s.probeDetails==nil,'disabled observation has no trace or extra planner query')end
end
do
    local s=fixture();local J=s.env.J;s.action=1
    J.Customize.NativeSideLaneTaskHandoff=true;J.Customize.TraceEngineDispatch=true;J.Customize.TraceNativeSideActions=true
    J.UsesSideLaneCreepApproach=function()return true end
    J.GetLaningCreepPosition=function()return nil,{reason='unknown',kind='decline',evaluated={}}end
    check(s.handoff.Desire(s.bot)==nil and #s.commands==0,'unknown and missing candidate budgets remain a refusal')
    check(s.probeDetails:find('count:0;hp:?;seconds:?',1,true),'missing values are unknown, never fabricated zero damage')
end
do
    local s=fixture();local J=s.env.J;s.action=1
    J.Customize.NativeSideLaneTaskHandoff=true;J.Customize.TraceEngineDispatch=true;J.Customize.TraceNativeSideActions=true
    J.UsesSideLaneCreepApproach=function()return true end
    local d=decisions()
    d.attempts[1].point=setmetatable({},{__index=function()error('optional evidence unavailable')end})
    J.GetLaningCreepPosition=function()return nil,d end
    check(s.handoff.Desire(s.bot)==nil and #s.commands==0,'optional observation failure cannot change or abort the refusal')
    check(s.probeDetails:find('setupAttempts=unavailable:format-error',1,true),'failed evidence stays explicitly unavailable')
end
print('PASS '..checks..' native setup evidence checks; no strategy, order or qualifier changes')
