local f=assert(io.open('bots/FunLib/lane_supply.lua','rb'))
local code=f:read('*a'); f:close()
local a=assert(code:find('local function isNearCourierLeg',1,true))
local b=assert(code:find('-- The position of our own courier',a,true))
local function pos(x,y) return {x=x,y=y} end
local o,t,p=pos(-5202,-6224),pos(-4716,-6207),pos(5865,-5238)
local recent, unseen, visible, nativeResult = 1, p, {}, {within=0,distance=599}
local function dist(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
local j={GetLocationToLocationDistance=dist,GetEnemiesNearLoc=function() return visible end}
local env=setmetatable({J=j,PointToLineDistance=function() return nativeResult end,
    GetTeamPlayers=function() return {6} end, GetOpposingTeam=function() return 3 end,
    IsHeroAlive=function() return true end,
    GetHeroLastSeenInfo=function() return unseen and {{time_since_seen=recent,location=unseen}} or {} end}, {__index=_G})
local mathFile = assert(io.open('bots/FunLib/jmz_func.lua','rb'))
local mathCode = mathFile:read('*a'); mathFile:close()
local m = assert(mathCode:find('function J.IsPointWithinFiniteSegment(',1,true))
local stop = assert(mathCode:find('function J.GetTowerCoveredLaneCreeps(',m,true))
setfenv(assert(loadstring(mathCode:sub(m,stop-1))),env)()
local near, safe = setfenv(assert(loadstring(code:sub(a,b-1)..'return isNearCourierLeg, safeCourierLeg')),env)()
assert(dist(t,p)>10600)
assert(safe(o,t), 'R162 1:00: known foe 10,625 units away cannot intersect the 486-unit courier leg')
o,t=pos(0,0),pos(2000,0)
unseen=pos(1000,600)
nativeResult={within=false,distance=1500}
assert(not safe(o,t), 'a real last-seen contact inside the middle of the route still vetoes')
recent=6; assert(safe(o,t), 'expired last-seen contact no longer vetoes')
visible={{GetLocation=function() return pos(1000,920) end, GetAttackRange=function() return 630 end,
    GetCurrentMovementSpeed=function() return 330 end}}
assert(not safe(o,t), 'a visible long-reach hero can enter the middle of the route')
visible={}; unseen=pos(2851,0); recent=1
assert(safe(o,t), 'extension past the endpoint is not inside the finite segment')
assert(not near(pos(0,5),o,o,0,4) and near(pos(0,4),o,o,0,4), 'stationary courier retains local protection')
print('PASS: measured finite courier geometry preserves actual danger and ignores remote sightings.')
