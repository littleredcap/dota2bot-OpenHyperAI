local source=assert(io.open('bots/FunLib/jmz_func.lua','rb'))
local text=source:read('*a'); source:close()
local function section(first,last)
    local a=assert(text:find(first,1,true),first)
    return text:sub(a,assert(text:find(last,a+1,true),last)-1)
end
local function yes() return true end
local function no() return false end
local function empty() return {} end
local function v(x) return {x=x,y=0,z=0,GetLocation=function(self)return self end} end
local function distance(a,b) return math.abs(a.x-b.x) end
local P=dofile('bots/FunLib/lane_teleport_policy.lua')
local bot,landing,tower=v(-7200),v(-240),v(0)
local wave, rescue, blocked, unseen, low, disarmed = v(880),false,false,false,false,false
tower.GetHealth=function()return 1200 end
bot.GetCurrentMovementSpeed=function()return 335 end
bot.GetAttackRange=function()return 550 end
bot.GetTeam=function()return 2 end
bot.DistanceFromFountain=function()return 300 end
bot.GetMana=function()return low and 100 or 222 end
bot.HasModifier=no
bot.IsDisarmed=function()return disarmed end
local silenced, scrolling, hasScroll=false,false,true
bot.IsSilenced=function()return silenced end
bot.HasModifier=function(_,name)return scrolling and name=='modifier_teleporting'end
local spell={GetManaCost=function()return 75 end,GetAOERadius=function()return 400 end,
    GetSpecialValueInt=function(_,key)return key=='shrapnel_damage' and 30 or key=='duration' and 10 or 0 end,
    GetAbilityDamage=function()return 0 end,GetCastRange=function()return 900 end,
    GetCastPoint=function()return 0.3 end,GetCooldownTimeRemaining=function()return 0 end,
    GetBehavior=function()return 16 end,IsUltimate=no,IsFullyCastable=yes}
bot.GetAbilityInSlot=function(_,i) return i==0 and spell or nil end
local threat={count=2,near=2,towerHP=.65,underAttack=true,heroAttacking=true,
    waveSize=2,eta=0,siege=false,siegeAttacking=false,clearAt=wave,damageRate=30}
local J={CanCastAbilitySoon=function(a)return a~=nil end,
    GetItem2=function()return hasScroll and {GetManaCost=function()return 75 end,IsNull=no} or nil end,
    Utils={AbilityBehaviorHasFlag=function(a,b)return a==b end},
    GetTeleportHomeLane=function()return 2 end,IsInLaningPhase=yes,IsValidBuilding=yes,
    GetOuterTowerThreat=function()return threat end,IsCore=yes,GetHP=function()return .86 end,
    GetEnemiesNearLoc=empty,GetLastSeenEnemiesNearLoc=empty,CanCommitToLaneTeleport=yes,
    ShouldKeepLaningWave=no,ShouldKeepMidOpportunity=no,
    CanJoinObservedFightByTeleport=function()return rescue end,GetLocationToLocationDistance=distance,
    GetTeamFountain=function()return v(-7500)end,
    VectorTowards=function(a,b,s)return v(a.x+(b.x>a.x and s or -s))end}
local env=setmetatable({J=J,LaneTeleportPolicy=P,LANE_MID=2,LANE_TOP=1,LANE_BOT=3,
    ABILITY_BEHAVIOR_UNIT_TARGET=8,ABILITY_BEHAVIOR_POINT=16,DotaTime=function()return 444.23 end,
    GetUnitToLocationDistance=distance,GetUnitToUnitDistance=distance,
    IsLocationVisible=function(p)return not unseen or p~=wave end,
    IsLocationPassable=function(p)return not blocked or p==landing end,
    GetIncomingTeleports=empty,GetTeamPlayers=empty}, {__index=_G})
setfenv(assert(loadstring(section('local function HasSourceLaneOpportunity(', '-- Route only on information'))),env)()
-- Load the actual scoring/landing geometry when present; on old code the
-- same fixture exercises the old production decision and must fail below.
local score = setfenv(assert(loadstring(section('local function GetWaveClearScore(', '-- A rear rally')
    .. '\nreturn GetWaveClearScore')),env)()
assert(score(bot,0)>0,'normal on-site cast still counts')
silenced=true
assert(score(bot,0)==0,'no instant assignment to an on-site silenced caster')
assert(score(bot,4)>0,'do not assume the same silence will still be present after a later walk')
silenced=false; hasScroll=false
assert(score(bot,4,true)==0,'a missing scroll is not a free arrival')
scrolling=true
assert(score(bot,4,true)>0,'an observed ongoing teleport has already paid its cost')
hasScroll=true; scrolling=false
local function tp() return J.CanTakeLaneDefenseTeleport(bot,3,landing,tower,nil,true,1200,threat) end
threat.clearAt=nil
local allowed, reason=tp()
assert(not allowed and reason=='no-timely-side-action',
    'R78: apparent pressure on a safe anchor cannot reserve the mid core without a reachable action: '..tostring(reason))
threat.clearAt=wave
assert(tp(),'R68: safe, visible, reachable wave with the mana to act after TP')
low=true
assert(not tp(),'scroll mana plus spell, not current mana alone')
low=false; unseen=true
assert(not tp(),'never assign an action to a hidden wave')
unseen=false; wave.x=1400; blocked=true
assert(not tp(),'do not assume a walk across impassable ground to cast')
blocked=false; wave.x=2300
assert(not tp(),'landing next to a tower is not reaching the target')
rescue=true
assert(tp(),'a confirmed nearby rescue takes precedence over source lane cost')
rescue=false; threat.clearAt=wave; threat.towerHP=.25
assert(tp(),'retain the existing emergency policy for a threatened, nearly lost tower')
threat.towerHP=.65; wave.x=1050; threat.damageRate=195
assert(not tp(),'spell impact plus safety margin misses the tower deadline')
print('PASS: early fountain mid TP requires a tangible action rather than just an arrival, preserving true rescues')
