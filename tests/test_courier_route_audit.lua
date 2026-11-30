local f=assert(io.open('bots/FunLib/lane_supply.lua','rb'))
local source=f:read('*a');f:close()
local a=assert(source:find('function Supply.TraceCourierRoute(',1,true))
local b=assert(source:find('function Supply.IsCourierExposed(',a,true))
local receipts={}
local S,J={}, {Customize={TraceCourierRoute=false,TraceEngineDispatch=true},GetLastSeenEnemiesNearLoc=function()return {} end,
    GetLocationToLocationDistance=function(a,b)return math.abs(a.x-b.x) end}
local pt={x=35,y=-50}
local clock=100
local bot={
    GetLocation=function()return {x=1000,y=0} end,
    GetCourierValue=function()return 200 end, GetStashValue=function()return 180 end,
}
local courier={IsNull=function()return false end,GetLocation=function()return pt end,GetHealth=function()return 8 end}
local env=setmetatable({Supply=S,J=J,DotaTime=function()return clock end,
    GetUnitList=function()return {} end, GetTeamPlayers=function()return {} end, GetOpposingTeam=function()return 3 end, trace=function(_,...) receipts[#receipts+1]={...} end,
    COURIER_STATE_DELIVERING_ITEMS=5, COURIER_STATE_RETURNING_TO_BASE=8,
    COURIER_STATE_DEAD=0, COURIER_STATE_AT_BASE=2},{__index=_G})
setfenv(assert(loadstring(source:sub(a,b-1))),env)()
S.TraceCourierRoute(bot,courier,'stash-send',2,true)
assert(#receipts==0 and not bot.ohaCourierRouteTrace)
J.Customize.TraceCourierRoute=true
S.TraceCourierRoute(bot,courier,'stash-send',2,true)
S.TraceCourierRoute(bot,courier,'motion',5)
assert(#receipts==2 and receipts[1][3]==1 and receipts[1][4]=='stash-send')
assert(receipts[2][3]==1 and receipts[2][4]=='motion')
clock=101
S.TraceCourierRoute(bot,courier,'motion',5)
assert(#receipts==2)
S.TraceCourierRoute(bot,courier,'exposed-return',5,true)
assert(#receipts==3 and receipts[3][4]=='exposed-return')
S.TraceCourierRoute(bot,courier,'motion',8)
assert(#receipts==4,'state transition is preserved even within the motion sampling cadence')
print('PASS: ordinary courier route diagnostics are opt-in, join receipts, and retain a real transition')

local generic=assert(io.open('bots/ability_item_usage_generic.lua','rb'))
local raw=generic:read('*a');generic:close()
a=assert(raw:find('function X.IsCourierTargetedByUnit(',1,true))
b=assert(raw:find('function X.IsInvFull(',a,true))
local target, towerTarget, level, health, allies, visible=nil,nil,1,1,{},true
courier.DistanceFromFountain=function()return 1500 end
local tower={CanBeSeen=function()return visible end,GetAttackTarget=function()return towerTarget end,d=300}
local creep={GetAttackTarget=function()return target end,GetUnitName=function()return 'visible_creep' end,d=500}
local towers={}
local X={}
local instance={X=X,bot={GetLevel=function()return level end},J={GetHP=function()return health end,
    IsValid=function()return visible end,GetAlliesNearLoc=function()return allies end},
    GetGameMode=function()return 0 end,GAMEMODE_TURBO=1,UNIT_LIST_ENEMY_CREEPS=2,
    GetUnitToUnitDistance=function(_,e)return e.d end,GetTower=function(_,i)return towers[i] end,
    GetOpposingTeam=function()return 3 end,GetUnitList=function()return {creep} end}
setfenv(assert(loadstring(raw:sub(a,b-1))),setmetatable(instance,{__index=_G}))()
assert(not X.IsCourierTargetedByUnit(courier))
health=.7
assert(select(2,X.IsCourierTargetedByUnit(courier))=='already-damaged');health=1
towers[0]=tower
assert(select(2,X.IsCourierTargetedByUnit(courier))=='tower-near-idle')
towerTarget=courier
assert(select(2,X.IsCourierTargetedByUnit(courier))=='tower-target')
towers[0]=nil;target=courier;allies={bot}
assert(select(2,X.IsCourierTargetedByUnit(courier))=='creep-target')
target=nil;level=11
assert(not X.IsCourierTargetedByUnit(courier))
allies={}
assert(select(2,X.IsCourierTargetedByUnit(courier))=='unescorted-creep')
visible=false
assert(not X.IsCourierTargetedByUnit(courier))
print('PASS: courier return sources distinguish actual targeting from proximity without changing threat gates')
