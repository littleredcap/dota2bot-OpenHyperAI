local function v(x,y,z) return {x=x,y=y,z=z or 0} end
local function dist(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
local function unit(x,y) return {GetLocation=function() return v(x,y) end} end
local bot, creep, screen, enemy1, enemy2 = unit(0,0),unit(500,0),unit(420,60),unit(440,-120),unit(510,-160)
local tower = unit(2000,0)
local mode, hp = 'one', .9
function bot:GetAttackRange() return 150 end
function bot:GetCurrentMovementSpeed() return 300 end
function bot:GetHealth() return hp*1000 end
function bot:WasRecentlyDamagedByAnyHero() return mode == 'recent-hit' end
function bot:GetNearbyLaneCreeps() return mode=='no-screen' and {} or {screen} end
local J = {
    IsCore=function() return mode~='support' end,
    GetHP=function() return hp end,
    IsValid=function(u) return u~=nil end,
    IsValidBuilding=function(u) return u~=nil end,
    CanBeAttacked=function() return true end,
    HasPendingLaningLastHit=function() return mode=='pending' end,
    GetLocationToLocationDistance=dist,
    VectorTowards=function(a,b,d)
        local r=d/dist(a,b); return v(a.x+(b.x-a.x)*r,a.y+(b.y-a.y)*r)
    end,
    GetVisibleThreatAt=function(_,_,at)
        if mode=='single-control' then return 10,true,1 end
        if at.y<=0 or mode=='all-danger' or (mode=='danger-mid' and at.x<230) then return 180,true,2 end
        return 0,false,0
    end,
}
local env = setmetatable({J=J, LANE_TOP=1, LANE_BOT=3, Vector=v,
    GetUnitToLocationDistance=function(u,p) return dist(u:GetLocation(),p) end,
    GetUnitToUnitDistance=function(a,b) return dist(a:GetLocation(),b:GetLocation()) end,
    IsLocationVisible=function(p) return mode~='fog' or p.x>230 end,
    IsLocationPassable=function(p) return mode~='blocked' or p.x>230 end,
}, {__index=_G})
local f=assert(io.open('bots/FunLib/jmz_func.lua','rb'))
local s=f:read('*a');f:close()
local a=assert(s:find('function J.CanAdvanceSideLaneStep(',1,true))
local b=assert(s:find('function J.GetLaningCreepPosition(',a,true))
setfenv(assert(loadstring(s:sub(a,b-1))),env)()
local enemies={enemy1,enemy2}
assert(not J.CanAdvanceSideLaneStep(bot,1,v(340,0),creep:GetLocation(),enemies,'fallback'),
    'straight route across dual control remains vetoed')
local get=assert(J.GetSideLaneFallbackStep,'need a safe alternative after straight path veto')
assert(get(bot,1,{creep},tower,enemies).y>0,'choose a reachable screened alternative over straight movement')
for _,state in ipairs({'all-danger','single-control','recent-hit','danger-mid','fog','blocked','no-screen','pending','support'}) do
    mode=state
    assert(not get(bot,1,{creep},tower,enemies),'reject '..state)
end
mode='single-control'
assert(J.CanAdvanceSideLaneStep(bot,1,v(340,0),creep:GetLocation(),enemies,'fallback'),
    'keep straight and existing attack-route rules unchanged')
mode='one'
assert(not get(bot,2,{creep},tower,enemies),'never change the mid fallback')
assert(not get(bot,1,{creep},unit(700,0),enemies),'no enemy tower exposure')
assert(not get(bot,1,{unit(730,0)},tower,enemies),'do not cross a whole exposed gap')
hp=.49
assert(not get(bot,1,{creep},tower,enemies),'do not chase the wave while too low')
print('PASS: side-lane fallback only advances on a screened safe lateral route')

-- Exercise the actual mode's dispatch branch, not only the geometry helper.
local f2=assert(io.open('bots/mode_laning_generic.lua','rb'))
local s2=f2:read('*a'); f2:close()
local beg=assert(s2:find("TraceLaneDecision('side-fallback-danger')",1,true))
local ending=assert(s2:find('if not setup then',beg,true))
local body=s2:sub(beg,ending-1):gsub('%s+end%s*$', '')
local dispatch
local sent, canceled, traced
function bot:Action_MoveToLocation(point) sent=point end
function bot:Action_ClearActions(stop) canceled=stop end
function bot:GetCurrentActionType() return 2 end
local dispatchEnv=setmetatable({J=J,bot=bot,botAssignedLane=1,nEnemyCreeps={creep},enemyTower=tower,
    TraceSideTowerApproach=function() end,
    nInRangeEnemy=enemies,DotaTime=function() return 172.10 end,BOT_ACTION_TYPE_MOVE_TO=2,TraceLaneDecision=function(reason) traced=reason end}, {__index=_G})
dofile('tests/helpers/lane_move_owner.lua')(dispatchEnv)
dispatch=setfenv(assert(loadstring(body)),dispatchEnv)
hp, mode=.9,'one'
dispatch()
assert(sent and sent.y>0 and not canceled and traced=='side-fallback-lateral','mode sends the selected route')
sent, canceled, mode=nil,nil,'all-danger'
dispatch()
assert(not sent and canceled and bot.ohaLaneAdvanceBlockedAt == 172.10,'failed alternatives stop the core and mark a short handoff window')
print('PASS: laning mode dispatches safe lateral movement and preserves the blocked-route stop')

-- The existing rear setup must not bypass the crossing check when it
-- progresses toward a wave. A genuine move away from the wave stays legal.
local c=assert(s:find('function J.CanSupportTakeLaneLastHit(',b,true))
setfenv(assert(loadstring(s:sub(b,c-1))),env)()
local x0=0
function bot:GetLocation() return v(x0,0) end
function bot:WasRecentlyDamagedByAnyHero() return false end
function bot:GetNearbyLaneCreeps() return {screen,screen} end
function enemy1:GetAttackRange() return 150 end
function enemy2:GetAttackRange() return 150 end
J.IsValidHero=function() return true end
J.IsSuspiciousIllusion=function() return false end
J.GetLastSeenEnemiesNearLoc=function() return {} end
J.GetEnemiesNearLoc=function() return {} end
J.GetLocationTowardDistanceLocation=function(u,_,d) return v(u:GetLocation().x-d,0) end
env.GetLaneFrontLocation=function() return v(-1500,0) end
env.GetTeam=function() return 2 end
mode='one'
assert(J.GetLaningCreepPosition(bot,1,{creep},nil,enemies).x==-150,'unblocked defensive retreat remains legal')
x0=-250
function creep:GetLocation() return v(400,0) end
function screen:GetLocation() return v(390,0) end
function enemy1:GetLocation() return v(400,0) end
function enemy2:GetLocation() return v(460,0) end
-- Hold is exposed, while the rear candidate retains the original rear coordinate.
-- Force the receiving gate to reject it and verify it is consulted.
local original=J.CanAdvanceSideLaneStep
local checked=false
J.CanAdvanceSideLaneStep=function(_,_,p,_,_,source)
    checked=p.x==-250 and source=='setup'
    return false
end
assert(not J.GetLaningCreepPosition(bot,1,{creep},nil,enemies) and checked,'rear candidate must use the same route gate')
J.CanAdvanceSideLaneStep=original
print('PASS: the rear setup uses the common route gate without removing a genuine retreat')
