local source=assert(io.open('bots/FunLib/jmz_func.lua','rb'))
local code=source:read('*a'); source:close()
local first=assert(code:find('local function SafeLaneTower(',1,true))
local last=assert(code:find('function J.GetTowerCoveredLaneCreeps(',first,true))
local function p(x,y) return {x=x,y=y} end
local function dist(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
local held, hit = p(1200,0), false
local bot = {GetLocation=function() return p(0,0) end, WasRecentlyDamagedByTower=function() return hit end}
local tower = {GetLocation=function() return held end}
local enemyLoc = p(2100,30)
local enemy = {GetLocation=function() return enemyLoc end, GetAttackRange=function() return 200 end}
local j = {GetLocationToLocationDistance=dist, AdjustLocationWithOffsetTowardsFountain=function() return held end,
    GetLastSeenEnemiesNearLoc=function() return {} end, GetHeroesTargetingUnit=function() return {} end,
    IsValidHero=function() return true end, IsSuspiciousIllusion=function() return false end}
local env=setmetatable({J=j,GetUnitToLocationDistance=function(a,point) return dist(a:GetLocation(),point) end,
    GetUnitToUnitDistance=function(a,b) return dist(a:GetLocation(),b:GetLocation()) end,
    PointToLineDistance=function() return {within=0,distance=30} end},{__index=_G})
local safe=setfenv(assert(loadstring(code:sub(first,last-1)..'return SafeLaneTower')),env)()
assert(safe(bot,tower,{enemy},0.78,nil,false)==tower, 'a visible enemy beyond the destination cannot cut off the approach')
enemyLoc=p(600,100)
assert(not safe(bot,tower,{enemy},0.78,nil,false), 'a true mid-route threat must still reject the route')
enemyLoc=p(1200,300)
assert(not safe(bot,tower,{enemy},0.78,nil,false), 'the existing occupied shelter veto still applies')
enemyLoc=p(2100,30);hit=true
assert(not safe(bot,tower,{enemy},0.78,nil,false), 'the existing recent tower damage veto still applies')
print('PASS: lane shelter uses bounded path geometry while preserving true route and shelter threats.')
