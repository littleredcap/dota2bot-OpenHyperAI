
local f=assert(io.open('bots/FunLib/jmz_func.lua')); local src=f:read('*a'); f:close()
local function loadPart(name,nextName,env)
    local from=assert(src:find(name,1,true))
    local to=assert(src:find(nextName,from+1,true))
    setfenv(assert(loadstring(src:sub(from,to-1))),env)()
end
local s={now=421, clash=600}
local function no() return false end
local function yes() return true end
local function unit(x,hp,id)
    return {x=x,hp=hp, GetLocation=function(e) return e.x end, GetHealth=function(e) return e.hp end,
        CanBeSeen=function(e) return not e.hidden end, GetPlayerID=function() return id end,
        GetExtrapolatedLocation=function(e) return e.future or e.x end, GetAttackTarget=function(e) return e.target end}
end
local b, a, foe, fleeing, creep=unit(170,800,1), unit(520,800,2), unit(700,760,3),
    unit(1080,150,4), unit(610,50,5)
b.GetAssignedLane=function() return 3 end
b.GetNearbyLaneCreeps=function() return {creep} end
b.GetAttackRange=function() return s.range or 600 end
b.GetCurrentMovementSpeed=function() return 300 end
b.GetSecondsPerAttack=function() return 1.2 end
b.WasRecentlyDamagedByAnyHero=function() return s.hit end
b.HasModifier,b.IsRooted,b.IsDisarmed=no,no,no
fleeing.future=1230
local function dist(u,v) return math.abs(u.x-v.x) end
local J={IsValid=function(x) return x~=nil end,IsValidHero=function(x) return x~=nil end,
    IsInLaningPhase=yes,IsRetreating=no,IsDisabled=no,IsSuspiciousIllusion=no,IsValidBuilding=no,
    IsCore=function(u) return u==a or s.core end,GetLanePartner=function() return a end,
    GetVisibleLaneClash=function() return s.clash end,GetHP=function(u) return u.hp/1000 end,
    IsInRange=function(u,v,d) return dist(u,v)<=d end, CanBeAttacked=yes,
    GetLastSeenEnemiesNearLoc=function(point) return s.fog and point<=610 and {91} or {} end,
    GetVisibleThreatAt=function(_,_,point) return s.damage or 0,s.control or s.blockMid and point<450 end,
    GetAttackProDelayTime=function() return .4,.24,s.wait or 0 end,
    CanSpendLaneTradeTime=function() return not s.reserved end,
    HasPendingLaningLastHit=function() return s.reserved end,IsFinishingLaningAttack=no,
    GetLaningLastHitTarget=function() return s.lethal and creep,s.approach,s.reserve,nil,s.step end,
    GetLaningAttackDamage=function() return 70 end,GetLaningCreepPosition=function() return 580 end,
    GetLocationToLocationDistance=function(x,y) return math.abs(x-y) end,
    CanAdvanceSideLaneStep=yes,VectorTowards=function(x,y,d) return x+(y>x and d or -d) end}
local env=setmetatable({J=J,LANE_TOP=1,LANE_BOT=3,
    GetUnitToLocationDistance=function(u,p) return math.abs(u.x-p) end,
    GetUnitToUnitDistance=dist, IsLocationVisible=yes,IsLocationPassable=yes,GetHeightLevel=function() return 1 end,
    LaneTradeCreepHarm=function() return 0 end,IsContestForLaneCreep=function() return s.contest end,
},{__index=_G})
loadPart('function J.GetSideLaneRejoinAfterYield','function J.GetVisibleLaneClash',env)
loadPart('function J.GetSideLaneWaveConversion','-- Keep both lane partners in range of the wave.',env)
local enemies={fleeing,foe}
foe.target=a
local convert,screen=J.GetSideLaneWaveConversion(b,enemies,nil)
assert(convert and screen==foe,'one in-place shot screens the actual threat to the farming partner, not the retreating foe')
s.reserved=true; convert,screen=J.GetSideLaneWaveConversion(b,enemies,nil)
assert(convert and not screen,'reserve the next swing for the wave')
s.reserved=false; s.core=true; convert,screen=J.GetSideLaneWaveConversion(b,enemies,nil)
assert(convert and not screen,'core uses the opening for farm rather than screening')
s.core=false; fleeing.future=fleeing.x
assert(not J.GetSideLaneWaveConversion(b,enemies,nil),'a low HP foe still facing the wave is not proven out')
fleeing.future=1230; s.fog=true
assert(not J.GetSideLaneWaveConversion(b,enemies,nil),'do not infer a safe 2v1 when another foe disappeared')
s.fog=false
b.ohaLaneWaveReturn={lane=3,started=420,lastYield=420.9}
assert(not J.GetSideLaneRejoinAfterYield(b,3,enemies,nil,421),'do not reverse on the next tick after a yield')
local kind,_,point=J.GetSideLaneRejoinAfterYield(b,3,enemies,nil,421.3)
assert(kind=='step' and point==580,'take a short verified step toward the real wave')
s.blockMid=true; assert(not J.GetSideLaneRejoinAfterYield(b,3,enemies,nil,421.3),'do not walk through control to reach the endpoint')
s.blockMid=false; s.fog=true
assert(not J.GetSideLaneRejoinAfterYield(b,3,enemies,nil,421.3),'respect known recent missing enemy')
s.fog=false; s.lethal=true
assert(J.GetSideLaneRejoinAfterYield(b,3,enemies,nil,421.3)=='hit','prioritize the timed immediate last hit')
s.control=true; assert(not J.GetSideLaneRejoinAfterYield(b,3,enemies,nil,421.3),'renewed control outweighs the immediate creep')
s.control=false
assert(not J.GetSideLaneRejoinAfterYield(b,3,enemies,nil,425),'an old yield cannot own the new wave')
-- Run the real local dispatch prefix and mode exit, not a fabricated receipt.
local mode=assert(io.open('bots/mode_laning_generic.lua'))
local body=mode:read('*a'); mode:close()
local from=assert(body:find('local function ThinkLane()',1,true))
local moveFrom=assert(body:find('local function IssueQualifiedSupportMove(',1,true))
local moveTo=assert(body:find('-- Returning to the lane is movement',moveFrom,true))
local traceFrom=assert(body:find('local function TraceSideTowerApproach(',1,true))
local traceTo=assert(body:find('local function TryBlockedSideLaneReplan(',traceFrom,true))
local to=assert(body:find('local holdTower, coveredRecovery',from,true))
local finish=assert(body:find('function OnEnd()',to,true))
local after=assert(body:find('function PickOneAnnouncer()',finish,true))
local orders={}
b.IsAlive,b.IsUsingAbility,b.IsChanneling=yes,no,no
b.GetNearbyHeroes=function() return enemies end
b.GetNearbyTowers=function() return {} end
b.DistanceFromFountain=function() return s.fountain and 300 or 5000 end
b.Action_MoveToLocation=function(_,p) orders[#orders+1]=p end
b.GetLastAttackTime=function() return 0 end
J.GetTowerCoveredLaneClash,J.CanNotUseAction,J.IsLaningUnderPressure=no,no,no
J.GetSideLaneYieldPoint=no
J.GetSideLaneContactResponse=function() if s.yield then return 'yield', 100,nil,nil,true end return 'lane' end
env.bot,env.DotaTime,env.GetOpeningLaneDestination=b,function() return s.now end,function() end
env.GetScriptDirectory=function() return 'bots' end
dofile('tests/helpers/lane_move_owner.lua')(env)
env.TraceLaneDecision,env.LaneCamp=no,{Cancel=no}
-- This old conversion fixture exercises the paired legacy route explicitly.
-- Load the real new qualification and order adapter, rather than replacing
-- the missing helper with an unconditional Move/true stub.
J.Customize={TestSideSupportAdvance=false}
loadPart('function J.UsesSideSupportAdvance(', 'function J.ObserveSideSupportAdvance(',env)
loadPart('function J.GetSideSupportAdvanceDecision(', 'function J.CanSideSupportAdvance(',env)
loadPart('function J.CanSideSupportAdvance(', 'function J.TraceSideSupportBid(',env)
loadPart('function J.RecordSideSupportAdvance(', 'function J.CanLandByTeleport(',env)
local qualify=J.CanSideSupportAdvance
local qualified={}
J.CanSideSupportAdvance=function(actor,point,seen,tower,source)
    qualified[source or 'current']=(qualified[source or 'current'] or 0)+1
    return qualify(actor,point,seen,tower,source)
end
setfenv(assert(loadstring(body:sub(traceFrom,traceTo-1)..body:sub(moveFrom,moveTo-1)..body:sub(from,to-1)..'end\n'..body:sub(finish,after-1)..'\nTick=ThinkLane')),env)()
local function startYield(now)
    s.now,s.yield,s.lethal=now,true,false
    env.Tick()
    assert(orders[#orders]==100 and b.ohaLaneWaveReturn.started==now, 'a real yield dispatch writes the wave receipt')
    env.OnEnd()
    assert(not b.ohaSideLaneYield and b.ohaLaneWaveReturn, 'the move ends, but its short-lived receipt persists')
    s.now,s.yield=now+1,false
end
startYield(430)
env.Tick()
assert(orders[#orders]==580,'the live Laning callback reconnects after a short mode interruption')
assert((qualified['after-yield-step'] or 0)>0 and not b.ohaSupportAdvanceReceipt,
    'the real unique Move adapter calls the production disabled qualification without creating a support task')
startYield(440)
s.fountain=true
env.Tick()
assert(orders[#orders]==100 and not b.ohaLaneWaveReturn, 'a real fountain reset is not a short lane yield')
s.fountain=false
startYield(450)
s.blockMid=true
env.Tick()
assert(orders[#orders]==100, 'renewed danger still blocks movement after the interruption')
s.blockMid=false
startYield(460)
b.x=-1220
env.Tick()
assert(orders[#orders]==100 and not b.ohaLaneWaveReturn, 'a long displacement ends the local handoff')
print('PASS: side-lane opening becomes farm, denies and short screened return, not a chase')
