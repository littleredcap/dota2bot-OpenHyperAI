local file = assert(io.open('bots/FunLib/side_lane_tower_safety.lua', 'rb'))
local source = file:read('*a')
file:close()
local function value(v) return function() return v end end
local bot = {hp = .95, GetAssignedLane = value(3), GetActiveMode = value(1),
    WasRecentlyDamagedByAnyHero = value(false)}
local tower = {CanBeSeen = value(true), GetAttackRange = value(700), GetUnitName = value('npc_dota_badguys_tower1_bot'),
    GetAttackTarget = value({}), distance = 811}
local enemy = {CanBeSeen = value(true), GetAttackTarget = value(nil), distance = 579}
local ctx = {
    BOT_MODE_LANING = 1, LANE_TOP = 1, LANE_BOT = 3,
    J = {IsValidBuilding = function(t) return t == tower end, IsValidHero = function(e) return e == enemy end,
        GetHP = function(u) return u.hp end},
    GetUnitToUnitDistance = function(_, u) return u.distance end,
}
setmetatable(ctx,{__index=_G})
local safety = setfenv(assert(loadstring(source)), ctx)()
local function eligible(u, t, e) return safety.CanKeepLane(ctx.J, u, t, e) end
assert(eligible(bot,tower,{enemy}), 'safe R129-like geometry keeps the existing lane choice')
local focus = tower.GetAttackTarget
tower.GetAttackTarget = value(bot)
assert(not eligible(bot,tower,{enemy}), 'existing tower focus on the bot keeps the retreat')
tower.GetAttackTarget = value(nil)
assert(not eligible(bot,tower,{enemy}), 'unknown tower focus does not count as a safe observation')
tower.GetAttackTarget = focus
tower.distance = 800
assert(not eligible(bot,tower,{enemy}), 'tower range plus buffer stays protected')
tower.distance = 811
enemy.distance = 480
assert(not eligible(bot,tower,{enemy}), 'near enemy retains withdrawal')
enemy.distance = 579
enemy.GetAttackTarget = value(bot)
assert(not eligible(bot,tower,{enemy}), 'visible enemy focus retains withdrawal')
enemy.GetAttackTarget = value(nil)
bot.WasRecentlyDamagedByAnyHero = value(true)
assert(not eligible(bot,tower,{enemy}), 'recent hero damage retains withdrawal')
bot.WasRecentlyDamagedByAnyHero = value(false)
bot.hp = .60
assert(not eligible(bot,tower,{enemy}), 'low HP retains existing guard')
bot.hp = .95
tower.CanBeSeen = value(false)
assert(not eligible(bot,tower,{enemy}), 'do not infer safety from fog')
tower.CanBeSeen = value(true)
bot.GetAssignedLane = value(2)
assert(not eligible(bot,tower,{enemy}), 'mid unchanged')
bot.GetAssignedLane = value(1)
assert(not eligible(bot,tower,{enemy}), 'do not relax a tower in another lane')
tower.GetUnitName = value('npc_dota_badguys_tower1_top')
assert(eligible(bot,tower,{enemy}), 'top behaves the same as bottom')
bot.GetActiveMode = value(2)
assert(not eligible(bot,tower,{enemy}), 'no change when chasing or in other modes')
bot.GetActiveMode = value(1)
ctx.J.Customize = {TestSideLaneTowerRadius = true}
assert(not safety.ShouldEscape(ctx.J, bot, tower, {enemy}), 'enabled safe position stays with the lane owner')
ctx.J.Customize.TestSideLaneTowerRadius = false
assert(safety.ShouldEscape(ctx.J, bot, tower, {enemy}), 'disabled policy preserves legacy behavior')
ctx.J.Customize = nil
assert(safety.ShouldEscape(ctx.J, bot, tower, {enemy}), 'missing effective settings preserve legacy escape')
ctx.J.Customize = {TestSideLaneTowerRadius = true}
enemy.GetAttackTarget = value(bot)
assert(safety.ShouldEscape(ctx.J, bot, tower, {enemy}), 'enabled trial never suppresses actual adversary focus')

local function read(path)
    local f = assert(io.open(path, 'rb')); local s = f:read('*a'); f:close(); return s
end
local farm = read('bots/mode_farm_generic.lua')
local retreat = read('bots/mode_retreat_generic.lua')
for _, branch in ipairs({'long-primary','short-primary','long-secondary','short-secondary'}) do
    assert(farm:find("hEnemyHeroList, '" .. branch .. "')",1,true), 'all farm fixed-radius copies must defer: ' .. branch)
end
assert(farm:find('SideTowerSafety.ShouldEscape(J, unit, tower, enemies)',1,true), 'farm and retreat share the guard')
assert(retreat:find('SideTowerSafety.ShouldEscape(J, bot, nEnemyTowers[1], hEnemyHeroList)',1,true), 'retreat uses the same guard')
assert(farm:find("'side-farm-tower-radius-config'",1,true) and retreat:find("'side-tower-radius-config'",1,true))
print('PASS: farm and retreat share effective side T1 radius policy and keep live risk and legacy fallback')

local function point(x,y) return {x=x,y=y,z=0} end
local center=point(0,0)
local from, destination=point(980,0),point(565,0)
local t=safety.LaneFrontFraction(from,destination,center,800)
assert(t and t > 0 and t < 1 and math.abs((980-415*t)-835)<.01, 'clip before the same live tower radius')
assert(safety.LaneFrontFraction(point(835,0),destination,center,800)==nil, 'no oscillation when already at staging position')
assert(safety.LaneFrontFraction(point(775,0),point(900,0),center,800)==1, 'allow walking out if already inside')
assert(safety.LaneFrontFraction(point(775,0),point(670,0),center,800)==nil, 'no speculative deeper walking while inside')
assert(safety.LaneFrontFraction(point(1200,0),point(-1200,0),center,800)<1, 'outside endpoint cannot hide a crossing chord')
assert(safety.LaneFrontFraction(point(1200,900),point(-1200,900),center,800)==1, 'outside segment remains identical')

bot.GetLocation=value(from); tower.GetLocation=value(center); bot.GetActiveMode=value(1)
ctx.Vector=function(x,y,z) return {x=x,y=y,z=z} end
ctx.IsLocationPassable=value(true);ctx.IsLocationVisible=value(true)
ctx.J.CanAdvanceSideLaneStep=value(true)
local safe,why=safety.PlanLaneFront(ctx.J,bot,tower,destination,{})
assert(why=='clipped' and math.abs(safe.x-835)<.01, 'live module clips only the ordinary default position')
ctx.IsLocationPassable=value(false)
local blocked,reason=safety.PlanLaneFront(ctx.J,bot,tower,destination,{})
assert(blocked==nil and reason=='unsafe-step', 'do not route through a blocked tile or fog')
ctx.IsLocationPassable=value(true)
ctx.J.Customize.TestSideLaneTowerRadius=false
assert(safety.PlanLaneFront(ctx.J,bot,tower,destination,{})==destination, 'legacy exact destination with experiment off')
print('PASS: side lane clips only speculative movement before entering tower range and preserves an outward route')

-- Use a nearly tangent desired wave: the original front vector can fail while
-- a visible alternative reduces the distance without crossing the tower circle.
ctx.J.Customize.TestSideLaneTowerRadius = true
bot.GetLocation = value(point(836,0))
bot.IsCastingAbility=value(false); bot.IsChanneling=value(false); bot.IsUsingAbility=value(false)
bot.IsRooted=value(false); bot.GetAttackRange=value(400); bot.GetCurrentMovementSpeed=value(300); bot.GetHealth=value(900)
local creep = {GetLocation=value(point(580,620)),CanBeSeen=value(true)}
bot.GetNearbyLaneCreeps=value({creep})
ctx.GetHeightLevel=value(0)
ctx.J.IsDisabled=value(false); ctx.J.IsRetreating=value(false)
ctx.J.HasPendingLaningLastHit=value(false); ctx.J.CanBeAttacked=value(true); ctx.J.IsValid=value(true)
ctx.J.GetVisibleThreatAt=function() return 1,false end
tower.GetAttackTarget=focus
local step, status, before, after, damage, alternatives=safety.ObserveRejectedLaneFront(ctx.J,bot,tower,{})
assert(step and status=='visible-contact-step' and before-after>=105 and damage==1 and alternatives>=1)
assert(safety.LaneFrontFraction(bot:GetLocation(),step,center,800)==1, 'candidate never crosses the tower guard')
ctx.IsLocationVisible=function(p) return p.y==620 end
local p, r=safety.ObserveRejectedLaneFront(ctx.J,bot,tower,{})
assert(not p and r=='no-qualified-step', 'wave vision cannot stand in for path vision')
ctx.IsLocationVisible=value(true)
ctx.J.GetVisibleThreatAt=function()return 1,true end
p,r=safety.ObserveRejectedLaneFront(ctx.J,bot,tower,{})
assert(not p and r=='no-qualified-step', 'visible hard control blocks a speculative step')
ctx.J.GetVisibleThreatAt=function()return 100,false end
p,r=safety.ObserveRejectedLaneFront(ctx.J,bot,tower,{})
assert(not p and r=='no-qualified-step', 'whole route must fit the damage budget')
ctx.J.GetVisibleThreatAt=function()return 1,false end
creep.CanBeSeen=value(false)
p,r=safety.ObserveRejectedLaneFront(ctx.J,bot,tower,{})
assert(not p and r=='no-visible-wave', 'do not infer a useful alternative from hidden units')
creep.CanBeSeen=value(true)
ctx.J.HasPendingLaningLastHit=value(true)
p,r=safety.ObserveRejectedLaneFront(ctx.J,bot,tower,{})
assert(not p and r=='committed-or-threatened', 'never count an alternative while already committed to a last hit')
print('PASS: rejected tower route probe identifies safe visible lateral contact without claiming execution')

ctx.BOT_ACTION_TYPE_IDLE=1
assert(safety.MayIssueReposition('no-room',1,82,nil))
assert(safety.MayIssueReposition('unsafe-step',1,94,82))
assert(not safety.MayIssueReposition('no-room',1,93.9,82), 'bounded replacement cannot reissue every think')
assert(not safety.MayIssueReposition('no-room',2,95,82), 'preserve movement and any non-idle engine action')
assert(not safety.MayIssueReposition('no-room',1,600,nil), 'do not extend beyond laning')
assert(not safety.MayIssueReposition('clipped',1,82,nil), 'an existing safe default order keeps ownership')
assert(not safety.MayIssueReposition(nil,1,82,nil), 'only after an explicit path rejection')
ctx.BOT_ACTION_TYPE_IDLE=nil
assert(not safety.MayIssueReposition('no-room',nil,82,nil), 'fail closed without the engine action enum')
local laneSource=read('bots/mode_laning_generic.lua')
local _, paths=laneSource:gsub("side%-tower%-reposition%-order","")
assert(paths==1 and laneSource:find('if canIssue and candidate then',1,true), 'one final gated action owner')
print('PASS: optional tower-side dispatch requires an idle rejection and a bounded cooldown')

-- Runtime radius is one physical quantity even while the engine changes its
-- current mode. Farm and retreat must not mistake discovery for exposure.
ctx.DotaTime=value(88.13)
ctx.BOT_MODE_FARM=17
ctx.BOT_MODE_RETREAT=4
ctx.J.IsInLaningPhase=value(true)
ctx.J.Customize.TestUnifiedSideTowerBid=true
bot.GetLevel=value(2)
bot.GetNearbyTowers=function(_,range,enemyTower) assert(range==1200 and enemyTower); return {tower} end
bot.WasRecentlyDamagedByTower=value(false)
tower.GetAttackTarget=value(nil)
tower.distance=1169
for _,mode in ipairs({1,17,4}) do
    bot.GetActiveMode=value(mode)
    local duration,reason,distance,boundary=safety.SharedEarlyTowerBid(ctx.J,bot)
    assert(duration==0 and reason=='outside-tower-reach' and distance==1169 and boundary==800)
end
tower.distance=790
local duration,reason=safety.SharedEarlyTowerBid(ctx.J,bot)
assert(duration==2 and reason=='unobserved-focus-in-buffer')
tower.GetAttackTarget=focus
assert(safety.SharedEarlyTowerBid(ctx.J,bot)==0,'known other target outside actual tower reach')
bot.WasRecentlyDamagedByTower=value(true)
assert(safety.SharedEarlyTowerBid(ctx.J,bot)==2,'recent tower hit in the buffer keeps the emergency')
bot.WasRecentlyDamagedByTower=value(false)
tower.distance=699
assert(safety.SharedEarlyTowerBid(ctx.J,bot)==2,'inside actual range remains an emergency')
tower.distance=1169
tower.GetAttackTarget=value(bot)
local d,r=safety.SharedEarlyTowerBid(ctx.J,bot)
assert(d==2 and r=='tower-focus','actual tower target bypasses the distance estimate')
tower.CanBeSeen=value(false)
assert(safety.SharedEarlyTowerBid(ctx.J,bot)==nil,'unseen tower does not provide live safety information')
tower.CanBeSeen=value(true)
bot.GetAssignedLane=value(2)
assert(safety.SharedEarlyTowerBid(ctx.J,bot)==nil,'do not change mid arbitration')
bot.GetAssignedLane=value(1)
ctx.DotaTime=value(300)
ctx.J.IsInLaningPhase=value(false)
assert(safety.SharedEarlyTowerBid(ctx.J,bot)==nil,'do not change post-lane arbitration')
ctx.J.IsInLaningPhase=value(true)
ctx.DotaTime=value(88.13)
ctx.J.Customize.TestUnifiedSideTowerBid=false
assert(safety.SharedEarlyTowerBid(ctx.J,bot)==nil,'one switch restores both legacy callers')
assert(farm:find('SideTowerSafety.SharedEarlyTowerBid(J, bot)',1,true)
    and retreat:find('SideTowerSafety.SharedEarlyTowerBid(J, bot)',1,true))
print('PASS: both safe-lane and offlane withdrawal bids distinguish search distance from live tower danger')

-- R231 5:05.17: the shared physical guard expired at 300 seconds while
-- Retreat's old level-based 898-unit trigger still owned the next branch.
-- Run each actual caller's tower block, not a copy of its decision logic.
local function section(text, first, last)
    local a=assert(text:find(first,1,true),first)
    local b=assert(text:find(last,a+#first,true),last)
    return text:sub(a,b-1)
end
local function lateTowerCaller(sourceText, lane, at, options)
    options=options or {}
    local actor, seenTower, foe = {}, {}, {}
    local mode=options.mode or 1
    local J={Customize={TestUnifiedSideTowerBid=options.enabled~=false,TestSideLaneTowerRadius=true},
        IsValidBuilding=function(t)return t==seenTower end,
        IsValidHero=function(t)return t==foe end, GetHP=value(860/950),
        IsInLaningPhase=value(options.laning~=false)}
    actor.GetAssignedLane=value(lane)
    actor.GetActiveMode=value(mode)
    actor.GetLevel=value(options.level or 4)
    actor.GetHealth=value(860)
    actor.WasRecentlyDamagedByAnyHero=value(false)
    actor.WasRecentlyDamagedByTower=value(options.recent==true)
    seenTower.GetUnitName=value('npc_dota_badguys_tower1_'..(lane==1 and 'top' or 'bot'))
    seenTower.CanBeSeen=value(options.visible~=false)
    seenTower.GetAttackRange=value(700)
    seenTower.HasModifier=value(false)
    seenTower.distance=options.distance or 896
    local towerFocus={}
    if options.focusSelf then towerFocus=actor elseif options.unknownFocus then towerFocus=nil end
    seenTower.GetAttackTarget=value(towerFocus)
    foe.CanBeSeen=value(true)
    foe.GetAttackTarget=value(nil)
    foe.distance=353
    actor.GetNearbyTowers=function(_,radius) return radius>=seenTower.distance and {seenTower} or {} end
    local env=setmetatable({J=J,bot=actor,botLevel=options.level or 4,
        hEnemyHeroList={foe},hAllyHeroList={{},{}},nEnemyTowers={seenTower},
        DotaTime=value(at),GetUnitToUnitDistance=function(_,u)return u.distance end,
        LANE_TOP=1,LANE_MID=2,LANE_BOT=3,BOT_MODE_LANING=1,BOT_MODE_RETREAT=4,BOT_MODE_FARM=17,
        GetScriptDirectory=value('bots')},{__index=_G})
    local policy=setfenv(assert(loadfile('bots/FunLib/side_lane_tower_safety.lua')),env)()
    env.SideTowerSafety=policy
    env.ShouldEscapeEarlyTower=function(u,t,enemies)return policy.ShouldEscape(J,u,t,enemies) end
    local block=section(sourceText,'-- 前期谨慎冲塔','    if #hAllyHeroList <= 1')
    return setfenv(assert(loadstring(block..'\nreturn '..tostring(options.after or 0))),env)()
end

for _,lane in ipairs({1,3}) do
    for _,caller in ipairs({retreat,farm}) do
        assert(lateTowerCaller(caller,lane,305.17)==0,
            'R231: level-based legacy radius must not reacquire tower authority after five minutes')
        assert(lateTowerCaller(caller,lane,305.17,{focusSelf=true})==2,
            'actual tower focus still owns an emergency retreat')
        assert(lateTowerCaller(caller,lane,305.17,{distance=699})==2,
            'actual attack range remains protected')
        assert(lateTowerCaller(caller,lane,305.17,{distance=790,recent=true})==2,
            'recent tower hit inside the existing buffer remains protected')
        assert(lateTowerCaller(caller,lane,305.17,{enabled=false})==2,
            'rollback returns both actual callers to the old policy')
        assert(lateTowerCaller(caller,lane,305.17,{laning=false})==2,
            'post-lane work remains outside this scoped policy')
        assert(lateTowerCaller(caller,lane,305.17,{unknownFocus=true})==0,
            'unknown focus beyond the attack radius and buffer is not itself tower reach')
        assert(lateTowerCaller(caller,lane,305.17,{distance=790,unknownFocus=true})==2,
            'unknown focus inside the existing buffer remains an emergency')
        assert(lateTowerCaller(caller,lane,305.17,{after=1.3})==1.3,
            'a zero tower bid still reaches the following independent combat decision')
    end
end
print('PASS: actual farm/retreat callers retain the same physical tower policy through late laning')

-- R224 9:48.60 and R225 7:28.93: Attack/Push selected while the
-- visible assigned T1 was outside reach and focused another unit. Physics
-- must not change merely because the engine changes its selected mode.
for _,lane in ipairs({1,3}) do
    for _,mode in ipairs({2,3,9,16,28}) do
        for _,caller in ipairs({retreat,farm}) do
            assert(lateTowerCaller(caller,lane,305.17,{mode=mode})==0,
                'tower discovery distance must not reacquire authority in another active mode')
            assert(lateTowerCaller(caller,lane,305.17,{mode=mode,focusSelf=true})==2,
                'actual tower focus remains an emergency in every mode')
            assert(lateTowerCaller(caller,lane,305.17,{mode=mode,distance=699})==2,
                'actual tower reach remains an emergency in every mode')
            assert(lateTowerCaller(caller,lane,305.17,{mode=mode,after=1.3})==1.3,
                'independent combat safety still evaluates after the physical observation')
        end
    end
end
print('PASS: physical tower observation is independent of the selected engine mode')
