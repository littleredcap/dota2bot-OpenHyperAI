local function yes()return true end
local function no()return false end
local function vec(x,y)return {x=x,y=y,z=1}end
local function d(a,b)return ((a.x-b.x)^2+(a.y-b.y)^2)^0.5 end
local function unit(x,y,reach,isCore)
    return {p=vec(x,y),hp=800,GetLocation=function(u)return u.p end,CanBeSeen=yes,GetAttackTarget=no,
        GetAttackRange=function()return reach end,GetHealth=function(u)return u.hp end,core=isCore,
        HasModifier=no,WasRecentlyDamagedByAnyHero=no,WasRecentlyDamagedByCreep=no,IsRooted=no,IsDisarmed=no}
end
-- Positions and nominal reach from R151 t=135.47. Prediction and terrain
-- are controlled inputs, not a claim that a replay proves live safety.
local support=unit(-6249,4083,600,false)
local core=unit(-6240,4330,150,true)
local target=unit(-6054,5083,500,false); target.hp=300
local screen={unit(-6195,4605,500),unit(-6089,4802,100),unit(-6012,4782,100)}
local opponents={unit(-6313,5192,150),unit(-5759,5209,400)}
opponents[1].GetPlayerID=function()return 7 end
opponents[2].GetPlayerID=function()return 8 end
local tower=unit(-5275,6036,700)
local now=135.47
local danger,control,lastSeen,pass,future,claim=0,false,false,true,92,false
local moved=0
support.GetTeam=function()return 2 end
support.GetAssignedLane=function()return 1 end
support.GetNearbyLaneCreeps=function()return screen end
support.GetNearbyTowers=function()return {}end
support.GetNearbyHeroes=function()return {}end
support.GetCurrentMovementSpeed=function()return 300 end
support.GetCurrentActionType=function()return moved>0 and 2 or 1 end
support.Action_MoveToLocation=function()moved=moved+1 end
local J={Customize={TestSideEarlySupportStance=true},GetHP=function()return .95 end,
    IsCore=function(u)return u.core end,IsInLaningPhase=yes,IsRetreating=no,IsDisabled=no,HasPendingLaningLastHit=no,
    GetLanePartner=function()return core end,IsValidHero=yes,IsValid=yes,CanBeAttacked=yes,
    IsValidBuilding=function(x)return x==tower end,IsSuspiciousIllusion=no,
    GetEnemiesNearLoc=function()return opponents end,GetLastSeenEnemiesNearLoc=function()return lastSeen and {lastSeen} or {} end,
    GetLocationToLocationDistance=d,CanSupportTakeLaneLastHit=function()return not claim end,
    GetLaneCreepGoldValue=function()return 47,true end,GetLaningAttackDamage=function()return 55 end,
    GetAttackProDelayTime=function()return 2.0 end,GetVisibleThreatAt=function()return danger,control end,
    IsTryingtoUseAbility=no,HasQueuedAction=no}
J.VectorTowards=function(a,b,n)local len=d(a,b);return vec(a.x+(b.x-a.x)*n/len,a.y+(b.y-a.y)*n/len)end
J.IsInRange=function(a,b,n)return d(a.p,b.p)<=n end
local e=setmetatable({J=J,bot=support,LANE_TOP=1,LANE_BOT=3,BOT_ACTION_TYPE_MOVE_TO=2,
    DotaTime=function()return now end,IsLocationVisible=yes,IsLocationPassable=function()return pass end,
    GetHeightLevel=function()return 1 end,GetLaneFrontLocation=function()return vec(-6336,1856)end,
    GetUnitToLocationDistance=function(u,p)return d(u.p,p)end,GetUnitToUnitDistance=function(a,b)return d(a.p,b.p)end,
    LaneAttackDamage=function()return 55 end,GetLaneAttackers=function()return {}end,
    GetLaneCreepHealthAt=function()return future end,TraceLaneDecision=function()end}, {__index=_G})
local function excerpt(file,a,b)
    local f=assert(io.open(file,'rb'));local t=f:read('*a');f:close()
    local lower=assert(t:find(a,1,true));return t:sub(lower,assert(t:find(b,lower+1,true))-1)
end
setfenv(assert(loadstring(excerpt('bots/FunLib/jmz_func.lua','function J.GetScreenedSideWaveSetup(','function J.GetLaningCreepPosition('))),e)()
local function setup() return J.GetScreenedSideWaveSetup(support,1,{target},tower,opponents,true) end
local q,c=setup()
assert(q and c==target and d(q,core.p)<250 and d(support.p,q)<465)
assert(not J.GetScreenedSideWaveSetup(support,1,{target},tower,opponents),'older phase has no early stance')
danger=120; assert(not setup());danger=0
control=true;assert(not setup());control=false
lastSeen=9;assert(not setup());lastSeen=7;assert(setup());lastSeen=false
pass=false;assert(not setup());pass=true
future=290;assert(not setup());future=92
claim=true;assert(not setup());claim=false
local old=core.p;core.p=vec(-6135,4810);assert(not setup(),'do not stage to take a core window');core.p=old
old=core.p;core.p=vec(-6206,3688);assert(not setup(),'the support cannot overextend alone');core.p=old
now=150;assert(not setup());now=135.47
-- The existing early-stance consumer now reaches the real final Move adapter.
dofile('tests/helpers/lane_move_owner.lua')(e)
-- Load that dependency; leave its new trial disabled so these old geometry,
-- ownership and native-order assertions still exercise the legacy path.
setfenv(assert(loadstring(excerpt('bots/mode_laning_generic.lua','-- Main Lane creep approach',
    'local function TryBlockedSideLaneReplan('))),e)()
local run=setfenv(assert(loadstring(excerpt('bots/mode_laning_generic.lua','local function TryEarlyScreenedSetup(','local function TraceSideTowerApproach(')..'return TryEarlyScreenedSetup')),e)()
target.GetUnitName=function()return 'npc_dota_creep_badguys_ranged'end
assert(run(1,{target},tower,opponents) and moved==1)
now=135.85
assert(run(1,{target},tower,opponents) and moved==1,'short owned approach is not spammed')
print('PASS: early support stance from real lane geometry respects safety, ownership and a true near-term last-hit forecast')
