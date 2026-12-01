local p=dofile('bots/FunLib/channel_reposition.lua')
local function f(ch)
    local out={confirmed=true,route=true,windup=false,damage=140,health=705,maxHealth=930,elapsed=7.8,recentLoss=118,cover=false}
    for k,v in pairs(ch or {}) do out[k]=v end
    return out
end
assert(p.ShouldReposition(f()),'R152 late channel with real pressure and no partner is cut before its old half-health stop')
assert(not p.ShouldReposition(f({cover=true})),'same damage with effective support can preserve the channel')
assert(not p.ShouldReposition(f({confirmed=false,health=280})),'no low-health threshold')
assert(not p.ShouldReposition(f({route=false})))
assert(not p.ShouldReposition(f({elapsed=.3})),'leave time for the cast to matter')
assert(p.ShouldReposition(f({elapsed=.3,windup=true})),'committed control supersedes the minimum')
assert(p.ShouldReposition(f({damage=410,cover=true})),'lethal exposure trumps cover')
local good={visible=true,passable=true,enemyGain=105,crossGain=35,damage=35}
assert(p.SafeRoute(good,140,705))
for _,key in ipairs({'visible','passable'}) do
    local r={visible=true,passable=true,enemyGain=95,crossGain=25,damage=35};r[key]=false
    assert(not p.SafeRoute(r,140,705))
end
assert(not p.SafeRoute({visible=true,passable=true,enemyGain=101,crossGain=-60,damage=30},140,705))
assert(not p.SafeRoute({visible=true,passable=true,unknown=true,enemyGain=101,crossGain=0,damage=30},140,705))
assert(not p.SafeRoute({visible=true,passable=true,control=true,enemyGain=101,crossGain=0,damage=30},140,705))
print('PASS: defensive channel loss budget distinguishes active focus, useful cover, and a viable way out')

-- Verify the live entry remains scoped, with teleports and unknown abilities
-- delegated to the existing hero/retreat logic rather than preempted.
local function no()return false end
local function yes()return true end
local name,channel,tp,spell,active='npc_dota_hero_warlock',true,false,'warlock_upheaval',true
local b={GetUnitName=function()return name end,IsChanneling=function()return channel end,
    HasModifier=function(_,m)return m=='modifier_teleporting' and tp end, IsRooted=yes,
    GetCurrentActiveAbility=function()return active and {IsNull=no,GetName=function()return spell end} end,
    GetHealth=function()return 810 end}
local J={Customize={TestProtectedDefenseChannel=true},IsDisabled=no}
local e=setmetatable({J=J,DotaTime=function()return 512 end,GetScriptDirectory=function()return 'bots' end,
    require=function()return p end}, {__index=_G})
local fp=assert(io.open('bots/FunLib/jmz_func.lua','rb'));local source=fp:read('*a');fp:close()
local a=assert(source:find('function J.KeepProtectedDefenseChannel(',1,true))
local z=assert(source:find('function J.UsesOwnedNativeMidReconnect(',a,true))
setfenv(assert(loadstring(source:sub(a,z-1))),e)()
assert(J.KeepProtectedDefenseChannel(b) and b.ohaProtectedChannel)
tp=true
assert(not J.KeepProtectedDefenseChannel(b) and not b.ohaProtectedChannel)
tp=false;spell='enigma_black_hole'
assert(not J.KeepProtectedDefenseChannel(b))
spell='warlock_upheaval';active=false
assert(not J.KeepProtectedDefenseChannel(b))
active=true;J.Customize.TestProtectedDefenseChannel=false
assert(not J.KeepProtectedDefenseChannel(b))
J.Customize.TestProtectedDefenseChannel=true;name='npc_dota_hero_tinker'
assert(not J.KeepProtectedDefenseChannel(b))
print('PASS: only the opt-in verified channel may yield; other spells and teleports keep their owner')


-- A confirmed windup along the tested short route dispatches exactly once.
name='npc_dota_hero_warlock'; J.Customize.TestProtectedDefenseChannel=true
local function vec(x,y) return {x=x,y=y or 0,z=0} end
local function d(a,b) return ((a.x-b.x)^2+(a.y-b.y)^2)^.5 end
local u={CanBeSeen=yes,GetPlayerID=function()return 7 end,GetAttackRange=function()return 380 end,
    GetAttackTarget=function()return b end,GetLocation=function()return vec(445)end}
local n=0
b.IsRooted=no
b.GetAssignedLane=function()return 1 end
b.GetHealth=function()return 626 end
b.GetMaxHealth=function()return 930 end
b.GetTeam=function()return 2 end
b.GetLocation=function()return vec(0)end
b.GetNearbyTowers=function()return {}end
b.Action_ClearActions=function()n=n+1 end
b.Action_MoveToLocation=function(_,goal)assert(goal.x< -270);n=n+1 end
J.GetEnemiesNearLoc=function()return {u}end
J.GetLastSeenEnemiesNearLoc=function()return {}end
J.IsValidHero=yes; J.IsSuspiciousIllusion=no; J.IsAttacking=yes
J.GetAvailableFightAllies=function()return 0 end
J.GetVisibleThreatAt=function(_,_,point)return point.x< -100 and 30 or 200,false end
J.IsValidBuilding=no;J.GetTeamFountain=function()return vec(-8000)end
J.GetLocationToLocationDistance=d
J.VectorTowards=function(a,b,n)local len=d(a,b);return vec(a.x+(b.x-a.x)*n/len,a.y+(b.y-a.y)*n/len)end
e.require=function(m)return m:find('visible_threat',1,true) and {ControlCue=function()return 'windup'end} or p end
e.IsLocationVisible=yes;e.IsLocationPassable=yes;e.GetHeightLevel=function()return 0 end
e.GetUnitToUnitDistance=function(a,b)return d(a:GetLocation(),b:GetLocation())end
e.GetUnitToLocationDistance=function(a,p)return d(a:GetLocation(),p)end
e.GetTower=function()return nil end
e.Vector=vec;e.LANE_TOP=1;e.LANE_BOT=3
assert(J.KeepProtectedDefenseChannel(b) and n==2)
assert(J.KeepProtectedDefenseChannel(b) and n==2,'not a second cancel or movement')
print('PASS: validated downgrade dispatches one cancel and one short walk')
