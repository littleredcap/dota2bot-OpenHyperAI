-- Exercise the production qualifier with the actual 3D VectorTowards math.
-- A logical lane-front vector can have a different z on the same ground level.
local function yes() return true end
local function no() return false end
local function read()
    local f=assert(io.open('bots/FunLib/jmz_func.lua','rb'))
    local s=f:read('*a');f:close();return s
end
local source=read()
local function section(a,b)
    local first=assert(source:find(a,1,true))
    return source:sub(first,assert(source:find(b,first+1,true))-1)
end
local mt={}
local function vector(x,y,z) return setmetatable({x=x,y=y,z=z or 0},mt) end
mt.__sub=function(a,b) return vector(a.x-b.x,a.y-b.y,a.z-b.z) end
mt.__add=function(a,b) return vector(a.x+b.x,a.y+b.y,a.z+b.z) end
mt.__mul=function(a,b) return vector(a.x*b,a.y*b,a.z*b) end
mt.__index={Normalized=function(a)
    local n=math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)
    return vector(a.x/n,a.y/n,a.z/n)
end}
local function distance(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
local function unit(x,range,core)
    return {pos=vector(x,0,128),core=core,GetLocation=function(u) return u.pos end,
        GetAttackRange=function() return range end,GetHealth=function() return 300 end,
        CanBeSeen=yes,HasModifier=no,WasRecentlyDamagedByAnyHero=no,WasRecentlyDamagedByCreep=no,
        IsRooted=no,IsDisarmed=no}
end
local bot,target,partner=unit(0,150,true),unit(450,500),unit(200,600)
local friendly={unit(355,150),unit(320,150)}
bot.GetTeam=function() return 2 end
bot.GetCurrentMovementSpeed=function() return 300 end
bot.GetNearbyLaneCreeps=function() return friendly end
local J={IsCore=function(u) return u.core end,GetHP=function() return .95 end,
    IsInLaningPhase=yes,IsRetreating=no,IsDisabled=no,HasPendingLaningLastHit=no,
    IsValid=yes,IsValidHero=function(u) return u==partner end,IsValidBuilding=no,
    CanBeAttacked=yes,GetLanePartner=function() return partner end,
    GetLaneCreepGoldValue=function() return 47,true end,GetLaningAttackDamage=function() return 55 end,
    GetEnemiesNearLoc=function() return {} end,GetLastSeenEnemiesNearLoc=function() return {} end,
    GetVisibleThreatAt=function() return 0,false end,GetLocationToLocationDistance=distance,
    IsInRange=function(a,b,r) return distance(a.pos,b.pos)<=r end}
local env=setmetatable({J=J,DotaTime=function() return 411 end,LANE_TOP=1,LANE_BOT=3,
    GetLaneFrontLocation=function() return vector(-100,0,0) end,
    GetUnitToLocationDistance=function(u,p) return distance(u.pos,p) end,
    GetUnitToUnitDistance=function(a,b) return distance(a.pos,b.pos) end,
    IsLocationVisible=yes,IsLocationPassable=yes,GetHeightLevel=function() return 1 end,
    LaneAttackDamage=function() return 55 end},{__index=_G})
setfenv(assert(loadstring(section('function J.VectorTowards(','function J.VectorAway('))),env)()
setfenv(assert(loadstring(section('function J.GetScreenedSideWaveSetup(',
    '-- Only explicit main-Lane creep purposes'))),env)()
local function plan(current) return J.GetScreenedSideWaveSetup(bot,1,{target},nil,{},nil,current) end
local rejected, _, reason=plan()
assert(not rejected and reason=='screen-ahead',
    'acquisition must check the actual horizontal endpoint screen, not nominal 3D offset132 that continuation rejects')
friendly[1].pos=vector(370,0,128)
local point,creep=plan()
assert(point and creep==target and distance(point,target.pos)<130,
    'a true screen still qualifies the same 3D-generated endpoint')
local held={point=point,target=target}
bot.pos=vector(250,0,128)
local continued=plan(held)
assert(continued==point,'unchanged safe geometry keeps the held endpoint through a sub85-unit remainder')
friendly[1].pos=vector(355,0,128)
rejected,_,reason=plan(held)
assert(not rejected and reason=='screen-ahead','genuinely lost cover still rejects the same held endpoint')
print('PASS: native resource acquisition and continuation use the same actual horizontal screen geometry')
