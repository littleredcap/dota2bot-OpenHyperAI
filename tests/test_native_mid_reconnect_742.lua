local m=dofile('bots/FunLib/native_mid_reconnect.lua')
local r155={visible=true,lane=true,tower=1487,reach=1984,predictionVisible=true,
    futureTower=1280,futureReach=1760,inCombat=true}
assert(not m.ResourceWindow(r155,550,1.45),'R155 protected rear cannot reach the observed wave')
assert(m.ResourceWindow({visible=true,lane=true,tower=700,reach=700},550,0)=='present')
local forward={visible=true,lane=true,tower=1140,reach=1000,predictionVisible=true,futureTower=820,futureReach=720}
assert(m.ResourceWindow(forward,550,1.45)=='incoming')
forward.inCombat=true
assert(not m.ResourceWindow(forward,550,1.45),'do not extrapolate engaged creeps through a fight')
forward.inCombat=false; forward.predictionVisible=false
assert(not m.ResourceWindow(forward,550,1.45),'no fog extrapolation')
local s=m.Arm(320,1500,305)
assert(m.Decide(s,320,{toRear=1500,rearPoint='rear'})=='walk')
assert(m.Decide(s,320.8,{toRear=1180,rearPoint='rear'})=='walk')
assert(m.Decide(s,321.8,{toRear=870,rearPoint='rear'})=='walk')
assert(m.Decide(s,322.8,{toRear=315,coveredWave=true})=='hold')
local a,b=m.Decide(s,323.2,{toRear=325,wavePoint='covered-step',toWave=210})
assert(a=='walk' and b=='covered-step')
a,b=m.Decide(s,323.8,{toRear=235,hit='siege'})
assert(a=='hit' and b=='siege')
assert(m.Decide(s,324,{toRear=235,hitPending=true})=='hold')
a,b=m.Decide(s,324.2,{toRear=240,veto='tower-defense'})
assert(a=='release' and b=='tower-defense')
s=m.Arm(320,1610,315)
assert(m.Decide(s,320,{toRear=1610,rearPoint='rear'})=='walk')
a,b=m.Decide(s,322,{toRear=1590,rearPoint='rear'})
assert(a=='release' and b=='no-rear-progress')
s=m.Arm(320,1100,315)
assert(m.Decide(s,322,{toRear=300})=='hold')
a,b=m.Decide(s,322.6,{toRear=306})
assert(a=='release' and b=='no-safe-wave')
assert(m.Decide(s,335,{toRear=306,hit='too-late'})=='release')
print('PASS: native mid scoped ownership separates approach, real wave transition, safety preemption, and stuck release')


-- Run the actual policy adapter with deterministic API inputs. A proposal
-- must not send, and the native mode may not use the retired helper.
local function vec(x) return {x=x,y=0,z=0} end
local function d(a,b) return math.abs(a.x-b.x) end
local now,x,active=321,-2100,1
local veto,dmg,queue,risk=false,false,false,false
local creep={x=320,GetLocation=function(u)return vec(u.x)end,CanBeSeen=function()return true end,
    GetUnitName=function()return 'npc_dota_creep_badguys_ranged' end}
local tower={x=0,GetLocation=function(u)return vec(u.x)end}
local sends,shots=0,0
local function yes()return true end
local function no()return false end
local function empty()return {} end
local bot={ohaEngineMid=true,GetAssignedLane=function()return 2 end,IsAlive=yes,IsRooted=no,IsInvisible=no,
    HasModifier=no,WasRecentlyDamagedByAnyHero=function()return dmg end,WasRecentlyDamagedByTower=no,
    DistanceFromFountain=function()return 5000 end,GetTeam=function()return 2 end,
    GetLocation=function()return vec(x)end,GetCurrentMovementSpeed=function()return 300 end,
    GetHealth=function()return 820 end,GetMana=function()return 230 end,
    GetActiveMode=function()return active end,GetCurrentActionType=function()return 2 end,GetAttackTarget=function()end,
    GetAttackRange=function()return 750 end,GetNearbyTowers=empty,IsDisarmed=no,
    GetNearbyLaneCreeps=function()return {creep}end,Action_MoveToLocation=function()sends=sends+1 end}
local J={Customize={TestOwnedNativeMidReconnect=true},GetHP=function()return 1 end,GetMP=function()return .60 end,
    GetPosition=function()return 2 end,IsTryingtoUseAbility=no,CanNotUseAction=no,IsDisabled=no,IsInLaningPhase=yes,
    GetEnemiesAroundAncient=function()return veto and 1 or 0 end,IsValidBuilding=function(u)return u==tower end,
    GetPostFightDuty=no,AdjustLocationWithOffsetTowardsFountain=function(_,dist)return vec(-dist)end,
    HasQueuedAction=function()return queue end,HasPendingLaningLastHit=function()return shots>0 end,
    IsAttacking=no,IsFinishingLaningAttack=no,GetEnemiesNearLoc=empty,GetLastSeenEnemiesNearLoc=empty,
    CanCommitToLaneTeleport=function()return not risk end,GetHighGroundWalkPoint=function(_,p)return p end,
    GetLocationToLocationDistance=d,GetVisibleThreatAt=function()return 0,false end,IsLaningUnderPressure=no,
    IsValid=yes,IsKeyWordUnit=yes,GetTowerRangedPrepareStep=no,GetLaningAttackDamage=function()return 120 end,GetLaningLastHitTarget=function()return creep,false end,
    IssueLaningAttack=function()shots=shots+1 end}
local e=setmetatable({J=J,DotaTime=function()return now end,LANE_MID=2,TOWER_MID_1=12,
    BOT_MODE_ROAM=3,BOT_ACTION_TYPE_MOVE_TO=2,UNIT_LIST_ENEMY_CREEPS=1,GetUnitList=function()return {creep}end,IsLocationPassable=yes,IsLocationVisible=yes,
    GetTower=function()return tower end,GetAmountAlongLane=function()return {distance=0}end,GetScriptDirectory=function()return 'bots' end,
    GetUnitToLocationDistance=function(u,p)return d(u:GetLocation(),p)end,
    GetUnitToUnitDistance=function(u,v)return d(u:GetLocation(),v:GetLocation())end,
    require=function()return m end}, {__index=_G})
dofile('tests/helpers/action_owner.lua')(e,J)
local f=assert(io.open('bots/FunLib/jmz_func.lua','rb')); local src=f:read('*a'); f:close()
bot.GetLastAttackTime=function()return 0 end
bot.Action_AttackUnit=function()shots=shots+1 end
J.GetAttackProDelayTime=function()return 0,.3 end
e.GameTime=function()return now end
local attackStart=assert(src:find('function J.IssueLaningAttack(',1,true))
local attackEnd=assert(src:find('function J.HasPendingLaningLastHit(',attackStart,true))
setfenv(assert(loadstring(src:sub(attackStart,attackEnd-1))),e)()
local i=assert(src:find('function J.RunRecoveredMidReturn(',1,true))
local j=assert(src:find('-- This is a handoff guard, not a second movement owner.',i,true))
setfenv(assert(loadstring(src:sub(i,j-1))),e)()
J.GetRecoveredMidReturnPoint=function()return vec(-360) end
assert(not J.RunRecoveredMidReturn(bot,2),'old dispatch cannot race the trial owner')
queue=true
assert(not J.PlanOwnedNativeMidReconnect(bot,true))
queue=false
creep.x=1487
assert(not J.PlanOwnedNativeMidReconnect(bot,true) and sends==0,'outer wave does not start an empty retreat/rejoin loop')
creep.x=320
now=321.4
assert(J.PlanOwnedNativeMidReconnect(bot,true)=='walk' and sends==0)
assert(not J.ExecuteOwnedNativeMidReconnect(bot) and sends==0,'no order from another active mode')
active=3
assert(J.ExecuteOwnedNativeMidReconnect(bot) and sends==1)
assert(J.ExecuteOwnedNativeMidReconnect(bot) and sends==1,'same move is not queued again')
x,now=-570,323
assert(J.ExecuteOwnedNativeMidReconnect(bot) and sends==1 and shots==0,
    'crossing the previous boundary does not blindly chase a creep')
x,now=-385,323.5
assert(J.ExecuteOwnedNativeMidReconnect(bot) and shots==1,'a legal in-range last hit follows true arrival')
assert(J.ExecuteOwnedNativeMidReconnect(bot) and shots==1,'released attack is not immediately replaced')
veto=true
assert(not J.ExecuteOwnedNativeMidReconnect(bot) and not bot.ohaOwnedMidReconnect,'urgent duty takes ownership')
veto=false; now=329; x=-2350; shots=0
assert(J.PlanOwnedNativeMidReconnect(bot,true)=='walk')
dmg=true
assert(not J.ExecuteOwnedNativeMidReconnect(bot) and not bot.ohaOwnedMidReconnect,'actual dangerous contact releases')
print('PASS: Native-mid reconnect uses one live dispatch owner and hands off to a legal hit or urgent override')
