-- Real pure planner only. No generated point is a safety/last-hit certificate.
-- R186 origin/intent geometry below is historical; target is an explicit
-- synthetic point, not an invented complete R186 threat oracle.
local M=assert(loadfile('bots/FunLib/lane_creep_approach.lua'))()
local checks=0
local function check(value,why) checks=checks+1;assert(value,why) end
local function p(x,y,z) return {x=x,y=y,z=z} end
local function distance(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
local function opaque(x,y,z)
    local value=newproxy(true);getmetatable(value).__index={x=x,y=y,z=z};return value
end
local function scene(origin,goal,target,speed,purpose)
    return {origin=origin,goal=goal,target=target,speed=speed,purpose=purpose}
end
local function rejected(input,reason,why)
    local result,actual=M.ResourceStage(input)
    check(result==nil and actual==reason,why..': '..tostring(actual))
end

-- Every global engine function is forbidden; the planner must use its input.
local oldGetUnitList,oldDotaTime,oldVector=GetUnitList,DotaTime,Vector
GetUnitList=function() error('planner queried an engine unit list') end
DotaTime=function() error('planner read an engine clock') end
Vector=function() error('pure planner constructed a native Vector') end

do
    local origin,goal,target=p(0,0),p(1000,0),p(1100,0)
    local input=scene(origin,goal,target,300,'lane-fallback')
    local result,why=M.ResourceStage(input)
    check(result and result.segmented and result.kind=='stage' and why=='bounded-resource-stage','far fallback proposes a partial stage')
    check(result.point~=goal and result.intentGoal==goal and result.origin==origin and result.target==target,
        'original goal/actor/resource intent retained without substituting distant endpoint')
    check(result.point.x>0 and result.point.x<510 and result.point.y==0,'actual stage lies on original direction within existing1.7s travel')
    check(result.distance==distance(origin,result.point) and result.requiredSeconds<=2.5,'actual geometry owns the stage budget')
    check(result.fullSeconds>2.5 and result.originalDistance==1000,'distant full action is recorded honestly, never time-clipped safe')
    check(result.remaining<result.targetDistance and result.progress>0,'stage proves progress toward the real resource')
    check(result.allow==nil and result.safe==nil and result.issuedAt==nil and result.deadline==nil,
        'pure proposal does not authorize safety, an order or lease')
    check(goal.x==1000 and target.x==1100 and origin.x==0,'input geometry is not mutated')
    local again=M.ResourceStage(input)
    check(again~=result and again.point~=result.point and again.point.x==result.point.x,'repeated pure query has no task or cached point')
end
for _,constructor in ipairs({p,opaque}) do
    for _,length in ipairs({1,20,43.225,100,509,510}) do
        local origin,goal,target=constructor(0,0,128),constructor(length,0,0),constructor(1000,0,128)
        local result=M.ResourceStage(scene(origin,goal,target,300))
        check(result and not result.segmented and result.kind=='short' and result.point==goal,
            'short native/table point keeps exact original reference at '..length)
        check(result.intentGoal==goal and result.fullSeconds==result.requiredSeconds and result.requiredSeconds>=1.6
            and result.requiredSeconds<=2.5,'short point retains complete original time budget')
    end
end
do
    local result=M.ResourceStage(scene(p(4999.921,-6103.510,128),p(5861.581,-5537.306,0),p(6000,-5300),300,'lane-fallback'))
    check(result and result.segmented and result.requiredSeconds<=2.5,'historical far fallback geometry now has a bounded proposal')
    local dx,dy=result.point.x-result.origin.x,result.point.y-result.origin.y
    local gx,gy=result.intentGoal.x-result.origin.x,result.intentGoal.y-result.origin.y
    check(math.abs(dx*gy-dy*gx)<0.00001 and dx*gx+dy*gy>0,'historical actual stage stays on the original intent ray')
    check(result.point.z==128 and result.point~=result.intentGoal,'different endpoint Z does not apply global3D normalization')
end
for _,axis in ipairs({{1,0},{0,1},{-1,0},{0,-1},{.6,.8},{-.6,.8}}) do
    for _,speed in ipairs({200,300,550}) do
        local origin=p(7000,-6200,128)
        local goal=p(origin.x+axis[1]*5000,origin.y+axis[2]*5000,0)
        local target=p(origin.x+axis[1]*5500,origin.y+axis[2]*5500,128)
        local result=M.ResourceStage(scene(origin,goal,target,speed))
        check(result and result.segmented and result.requiredSeconds<=2.5 and result.requiredSeconds>=1.6,
            'turned path retains a complete actual stage budget')
        check(result.remaining<result.targetDistance and result.point~=goal,'turned stage is real progress without the far endpoint')
        check(distance(origin,result.point)<=speed*1.7 and distance(origin,result.point)>0,'stage is inside existing movement-window length')
        check(math.abs((result.point.x-origin.x)*axis[2]-(result.point.y-origin.y)*axis[1])<0.000001,
            'stage never creates a second navigation direction')
    end
end
do
    rejected(scene(p(0,0),p(-1000,0),p(1000,0),300),'no-resource-progress','step away from real target')
    rejected(scene(p(0,0),p(0,1000),p(1000,0),300),'no-resource-progress','perpendicular goal is not resource progress')
    rejected(scene(p(0,0),p(2000,0),p(10,0),300),'no-resource-progress','a long stage cannot overshoot a close resource and claim progress')
    rejected(scene(p(0,0),p(0,0),p(1000,0),300),'no-resource-progress','zero travel')
    rejected(scene(p(0,0),p(1000,0),p(0,0),300),'no-resource-progress','resource at actor cannot justify a new forward stage')
    rejected(scene(p(0,0),p(-20,0),p(1000,0),300),'no-resource-progress','short reference preservation does not approve a wrong-way goal')
    -- Prefix is the only claimed action. Fresh observation must reject the
    -- next segment after passing a target even if the old intent is unchanged.
    local first=M.ResourceStage(scene(p(0,0),p(2000,0),p(300,0),300))
    check(first and first.remaining<300,'first prefix can progress without certifying the distant remainder')
    rejected(scene(first.point,first.intentGoal,p(300,0),300),'no-resource-progress','no automatic multi-stage chase after resource passed')
end
do
    local setup=M.ResourceStage(scene(p(0,0),p(535,0),p(650,0),310,'lane-setup'))
    check(setup and setup.segmented and setup.purpose=='lane-setup' and setup.requiredSeconds<=2.5,
        'ordinary setup geometry shares the same bounded actual-segment proposal')
end
for _,purpose in ipairs({'lane-last-hit','lane-lateral','lane-reposition','lane-replan','lane-return','attack'}) do
    rejected(scene(p(0,0),p(1000,0),p(1500,0),300,purpose),'purpose-invalid','other purpose is never a resource-route bypass')
end
for _,value in ipairs({false,1,'point',p(math.huge,0),p(0,0/0)}) do
    rejected(scene(value,p(1000,0),p(1500,0),300),'unknown-coordinates','invalid origin')
    rejected(scene(p(0,0),value,p(1500,0),300),'unknown-coordinates','invalid goal')
    rejected(scene(p(0,0),p(1000,0),value,300),'unknown-coordinates','invalid resource target')
end
for _,speed in ipairs({0,-1,math.huge,0/0,'300',false}) do
    rejected(scene(p(0,0),p(1000,0),p(1500,0),speed),'unknown-movement-speed','invalid speed')
end
rejected(nil,'purpose-invalid','missing proposal input')
rejected(scene(p(1e308,0),p(-1e308,0),p(0,0),300),'unknown-geometry','overflowing coordinate delta')
rejected(scene(p(0,0),p(1000,0),p(1500,0),1e-320),'unknown-time-budget','infinite action time')
rejected(scene(p(1e10,0),p(1e10+1000,0),p(1e10+1500,0),1),'stage-coordinate-precision',
    'unrepresentable native short segment is unknown rather than safe')

do
    local origin,goal,target=p(0,0),p(1000,0),p(1500,0)
    local result=M.ResourceStage(scene(origin,goal,target,300))
    local input={active=true,clock=100,observedAt=100,originObservedAt=100,
        origin=origin,point=goal,target=target,purpose='lane-fallback',health=1000,
        requiredSeconds=1000/300+.8,evaluated={path={}}}
    local far=M.Evaluate(input)
    check(not far.allow and far.reason=='full-action-horizon','original pure qualifier still rejects the unchanged far point')
    input.point=result.point;input.requiredSeconds=result.requiredSeconds
    local unqualified=M.Evaluate(input)
    check(not unqualified.allow and unqualified.reason=='missing-path-evaluation',
        'a stage still needs original complete path and danger qualification')
    check(input.point~=goal and result.intentGoal==goal,'cannot shorten seconds while sending the original far point')
end
GetUnitList,DotaTime,Vector=oldGetUnitList,oldDotaTime,oldVector
print('PASS lane resource stage '..checks..' checks')
