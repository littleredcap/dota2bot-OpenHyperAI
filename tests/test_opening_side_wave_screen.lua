local function extract(path,a,b)
    local f=assert(io.open(path,'rb')); local s=f:read('*a'); f:close()
    local p=assert(s:find(a,1,true)); return s:sub(p,assert(s:find(b,p,true))-1)
end
local function point(x,y) return {x=x,y=y} end
local function distance(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
local function unit(x,y)
    return {GetLocation=function() return point(x,y) end, CanBeSeen=function() return true end,
        GetAttackTarget=function() return nil end}
end
local t, bot, partner, creeps, visibleEnemy, heroAt, lastSeen, pending, visible = nil,nil,nil,nil,false,false,false,false,true
local J={Customize={TestOpeningSideWaveScreen=true},IsCore=function() return true end,
    GetHP=function() return 1 end,
    IsRetreating=function() return false end, IsDisabled=function() return false end,
    HasPendingLaningLastHit=function() return pending end,
    IsValid=function(a) return a~=nil end, IsValidHero=function(a) return a~=nil end,
    IsValidBuilding=function(a) return a~=nil end,
    GetLanePartner=function() return partner end, GetLocationToLocationDistance=distance,
    GetEnemiesNearLoc=function() return heroAt and {partner} or {} end,
    GetLastSeenEnemiesNearLoc=function() return lastSeen and {partner} or {} end,
    IsLaningUnderPressure=function() return false end,
    IsInRange=function(a,b,n) return distance(a:GetLocation(),b:GetLocation())<=n end}
J.VectorTowards=function(a,b,length)
    local d=distance(a,b)
    return point(a.x+(b.x-a.x)*length/d,a.y+(b.y-a.y)*length/d)
end
local tower=unit(4860,-6379)
local front=point(5980,-5300)
local env=setmetatable({
    J=J,laneTierOne={[3]=5}, LANE_TOP=1,LANE_BOT=3,GAMEMODE_MO=23,GAMEMODE_1V1MID=21,
    DotaTime=function() return t end,GetGameMode=function() return 1 end,
    GetTeam=function() return 2 end,GetTower=function() return tower end,
    GetLaneFrontLocation=function() return front end,
    IsLocationPassable=function() return true end,IsLocationVisible=function() return visible end,
    GetHeightLevel=function() return 0 end,
    GetUnitToLocationDistance=function(u,p) return distance(u:GetLocation(),p) end}, {__index=_G})
setfenv(assert(loadstring(extract('bots/FunLib/jmz_func.lua','function J.GetOpeningSideWaveScreen','function J.GetScreenedSideWaveSetup'))),env)()
local raw=extract('bots/mode_laning_generic.lua','local function GetOpeningLaneDestination','function GetDesire()')
local opening=setfenv(assert(loadstring(raw..'return GetOpeningLaneDestination')),env)()
local function setup(x,y,ax,ay,coords)
    t=26.6
    bot,partner=unit(x,y),unit(ax,ay)
    bot.GetAttackRange=function() return 150 end
    bot.IsRooted=function() return false end
    bot.WasRecentlyDamagedByAnyHero=function() return false end
    bot.GetNearbyLaneCreeps=function(_,_,enemy) if enemy then return visibleEnemy and {partner} or {} end; return creeps end
    env.bot=bot; env.firstWaveReached=false
    creeps={}
    for _,p in ipairs(coords) do creeps[#creeps+1]=unit(p[1],p[2]) end
end
for _,f in ipairs({
    {4901,-6077,4768,-6090,{{5031,-5957},{5155,-5926},{5281,-5895},{4827,-6007}}},
    {4741,-6126,4650,-6104,{{4983,-5970},{5095,-5942},{5230,-5908},{4814,-6011}}},
}) do
    setup(unpack(f))
    local dest,_,gain=opening(3,{})
    assert(dest and gain and gain>=100 and distance(dest,tower:GetLocation())<=800, 'two archived quiet frames allow bounded setup')
    pending=true; assert(select(3,opening(3,{}))==nil); pending=false
    heroAt=true; assert(select(3,opening(3,{}))==nil); heroAt=false
    lastSeen=true; assert(select(3,opening(3,{}))==nil); lastSeen=false
    visible=false; assert(select(3,opening(3,{}))==nil); visible=true
    assert(select(3,opening(3,{partner,unit(f[1]+250,f[2])}))==nil, 'double contact cannot use the opening step')
    visibleEnemy=true; assert(select(3,opening(3,{}))==nil); visibleEnemy=false
    env.firstWaveReached=false
    J.Customize.TestOpeningSideWaveScreen=false; assert(select(3,opening(3,{}))==nil, 'disabled migration cannot take over')
    J.Customize.TestOpeningSideWaveScreen=true
    t=30; assert(select(3,opening(3,{}))==nil, 'regular last-hit logic owns the next phase')
end
print('PASS: first-wave screen moves only in the original pre-contact branch with two archived configurations and safety negatives.')
