local p=dofile('bots/FunLib/side_lane_replan.lua')
local s,replan=p.MayTry(nil,230.50)
assert(not replan)
for i=1,7 do s,replan=p.MayTry(s,230.50+i*0.5);assert(not replan) end
s,replan=p.MayTry(s,234.50);assert(replan)
s,replan=p.MayTry(s,234.60);assert(not replan)
s,replan=p.MayTry(s,240);assert(not replan,'new episode must not inherit old timer')
local choices={
 {key='old-crossing',visible=true,passable=true,outsideTower=true,control=true,damage=207,travel=320,remaining=380},
 {key='passable-angle',visible=true,passable=true,outsideTower=true,control=false,damage=18,travel=410,remaining=630},
 {key='unseen-angle',visible=false,passable=true,outsideTower=true,control=false,damage=0,travel=370,remaining=500},
 {key='tower-aggro',visible=true,passable=true,outsideTower=false,control=false,damage=0,travel=350,remaining=520},
}
assert(p.Choose(choices,880,813).key=='passable-angle')
choices[2].control=true
assert(not p.Choose(choices,880,813),'a true two-hero lock may still leave no safe path')
choices[2].control=false
assert(not p.Choose(choices,880,700),'must change access materially')
print('PASS: repeated side-route veto replans only to measurable, visible and safe access')

-- Execute the production adapter against two visible routes. The straight
-- lane crossing is already vetoed by the caller. Only the lower lateral
-- half is safe here; changing live risk must invalidate the short move lease.
local f=assert(io.open('bots/mode_laning_generic.lua'))
local body=f:read('*a');f:close()
local adapter=assert(body:match('(local function TryBlockedSideLaneReplan%b().-)local laneTierOne'))
local helpersStart=assert(body:find('-- Main Lane creep approach',1,true))
local helpersEnd=assert(body:find('local function TryBlockedSideLaneReplan(',helpersStart,true))
local moveHelpers=body:sub(helpersStart,helpersEnd-1)
local now, unsafe, moved=230.5,false,nil
local position={x=0,y=0,z=0}
local function dist(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
local bot={IsCastingAbility=function() return false end,IsChanneling=function() return false end,
    IsUsingAbility=function() return false end,IsRooted=function() return false end,
    WasRecentlyDamagedByAnyHero=function() return false end,GetLocation=function() return position end,
    GetAttackRange=function() return 150 end,GetHealth=function() return 880 end,
    GetCurrentMovementSpeed=function() return 315 end,Action_MoveToLocation=function(_,p) moved=p end}
local creep={GetLocation=function() return {x=813,y=0,z=0} end}
local env=setmetatable({bot=bot,DotaTime=function() return now end,Vector=function(x,y,z) return {x=x,y=y,z=z} end,
    GetScriptDirectory=function()return 'bots'end,require=function()return p end,
    IsLocationVisible=function()return true end,IsLocationPassable=function()return true end,
    GetUnitToLocationDistance=function(h,q)return dist(h:GetLocation(),q)end,
    GetUnitToUnitDistance=function(h,c)return dist(h:GetLocation(),c:GetLocation())end,
    TraceLaneDecision=function()end,
    J={Customize={TestSideLaneReplan=true},IsDisabled=function()return false end,
       IsRetreating=function()return false end,GetHP=function()return 1 end,
       HasPendingLaningLastHit=function()return false end,IsValid=function()return true end,
       CanBeAttacked=function()return true end,IsValidBuilding=function()return false end,
       GetLocationToLocationDistance=dist,VectorTowards=function(a,b,length)
           local d=dist(a,b);return {x=a.x+(b.x-a.x)*length/d,y=a.y+(b.y-a.y)*length/d}
       end,
       GetVisibleThreatAt=function(_,_,q) return (unsafe or q.y>=0) and 207 or 18,unsafe or q.y>=0 end}
},{__index=_G})
-- Preserve the production lexical forward bindings and actual Move adapter.
dofile('tests/helpers/lane_move_owner.lua')(env)
-- The approach trial stays disabled; no always-allow qualification stub is
-- needed to keep the original replan geometry and live-risk assertions.
local invoke=setfenv(assert(loadstring(
    'local IssueQualifiedLaneCreepMove, QueryLaneCreepApproach, StopOwnedLaneCreepMove\n'
    ..moveHelpers..adapter..'return TryBlockedSideLaneReplan')),env)()
for i=0,7 do now=230.5+i*0.5;assert(not invoke(nil,{}, {creep})) end
now=234.5
assert(invoke(nil,{}, {creep}) and moved and moved.y<0, 'production dispatcher moves only along the safe angle')
now=234.7
assert(invoke(nil,{}, {creep}),'preserve a still-safe in-flight move against the original veto')
unsafe=true
assert(not invoke(nil,{}, {creep}),'live threat invalidates the landing lease')
print('PASS: production side replan dispatcher moves to vetted lateral access and releases an unsafe lease')
