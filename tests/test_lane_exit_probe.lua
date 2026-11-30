local Probe = dofile('bots/FunLib/engine_probe.lua')
LANE_TOP, LANE_BOT, TOWER_TOP_1, TOWER_BOT_1 = 1, 3, 11, 13
BOT_MODE_RETREAT, BOT_MODE_NONE = 4, 0
local t, lane, mode = 402, 1, 1
function DotaTime() return t end
local tower = {GetLocation=function() return {x=-6400,y=1850} end}
function GetTower() return tower end
function GetUnitToLocationDistance() return 285 end
function GetUnitToUnitDistance() return 520 end
local log, calls = {}, 0
local bot = {
    IsAlive=function() return true end, IsIllusion=function() return false end, GetTeam=function() return 2 end,
    GetAssignedLane=function() return lane end, GetPlayerID=function() return 1 end,
    GetUnitName=function() return 'npc_dota_hero_dragon_knight' end,
    GetActiveMode=function() return mode end, GetActiveModeDesire=function() return .63 end,
    GetCurrentActionType=function() return 2 end, NumQueuedActions=function() return 0 end,
    GetHealth=function() return 412 end, GetMaxHealth=function() return 940 end, GetMana=function() return 94 end,
    WasRecentlyDamagedByAnyHero=function() return true end, GetLocation=function() return {x=-6010,y=4950} end,
}
local ally = {GetPlayerID=function() return 3 end, GetLocation=function() return {x=-6300,y=4800} end}
local foe = {GetPlayerID=function() return 6 end, CanBeSeen=function() return true end, GetAttackTarget=function() return ally end}
local fog = {CanBeSeen=function() return false end,
    GetPlayerID=function() error('should not call a fogged foe') end}
bot.GetNearbyHeroes=function() return {foe,fog} end
local j = {
    GetLanePartner=function() calls=calls+1;return ally end,
    IsValidHero=function(h) return h~=nil end,
    IsValidBuilding=function(h) return h==tower end,
    IsSuspiciousIllusion=function() return false end,
}
local oldprint = print
print=function(s) log[#log+1]=s end
local settings = {TraceSideLaneExit=false, TraceEngineDispatch=true}
Probe.LaneExit(settings,j,bot,'pressure-fallback',nil,{foe},.77)
assert(calls==0 and #log==0, 'disabled avoids queries and log')
settings.TraceSideLaneExit=true
Probe.LaneExit(settings,j,bot,'retreat-bid',nil,nil,.12)
assert(calls==0 and #log==0, 'declined native bid stays silent')
Probe.LaneExit(settings,j,bot,'pressure-fallback',{x=-6400,y=1850},{foe,fog})
assert(#log==1 and log[1]:find('lane-exit-pressure-fallback',1,true))
assert(log[1]:find('-6400,1850',1,true) and log[1]:find('6:520:ally',1,true))
Probe.LaneExit(settings,j,bot,'pressure-fallback',{x=-6400,y=1850},{foe,fog})
assert(#log==1 and calls==1, 'production order probe is rate bounded')
mode=4
Probe.LaneExit(settings,j,bot,'retreat-bid',nil,nil,.40)
assert(#log==2 and log[2]:find('lane-exit-retreat-bid',1,true) and log[2]:find('0.400',1,true))
lane=2
Probe.LaneExit(settings,j,bot,'pair-yield',{x=-6400,y=1850},{})
assert(#log==2, 'mid is not this experiment')
t, lane = 600, 1
Probe.LaneExit(settings,j,bot,'pair-yield',{x=-6400,y=1850},{})
assert(#log==2, 'no spillover beyond 10 minutes')
print=oldprint
print('PASS: side-lane exit probe observes commands or native bids, throttles, and excludes unknown enemies')
