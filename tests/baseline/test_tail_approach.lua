-- R370 2:19.333. The order was already in progress at 139.833. The
-- precise selection mode and raw target in between are unobserved, so
-- exercise each ordinary branch with the same public positions.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local tail='dragon_knight_dragon_tail'
local function forbidden() error('hidden or private input') end
local function no() return false end
local function scene()
    local s=fixture('dragon_knight')
    local b,e,j=s.bot,s.env,s.j
    e.BOT_MODE_LANING,e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT=1,2,4
    e.BOT_MODE_TEAM_ROAM,e.BOT_MODE_EVASIVE_MANEUVERS=16,17
    e.LANE_TOP,e.LANE_MID,e.LANE_BOT=1,2,3
    e.ACTIVITY_RUN,e.ACTIVITY_ATTACK,e.ACTIVITY_ATTACK2=1502,1503,1504
    e.BOT_ACTION_TYPE_MOVE_TO,e.BOT_MODE_DESIRE_HIGH=2,.75
    e.GetHeroLevel=function() return 3 end
    e.IsHeroAlive=function() return true end
    local requireStub=e.require
    e.require=function()return {}end
    local real=setfenv(assert(loadfile(e.GetScriptDirectory()..'/FunLib/jmz_func.lua')),e)()
    e.require=requireStub
    real.Buff.enemy_is_immune={};real.Buff.enemy_is_undead={}
    j.IsValidHero,j.IsValid=s.actualIsValidHero,s.actualIsValid
    j.CanNotUseAbility,j.SetQueuePtToINT=s.actualCanNotUseAbility,s.actualSetQueuePtToINT
    for _,name in ipairs({'CanCastOnNonMagicImmune','CanCastOnTargetAdvanced','IsDisabled','IsSuspiciousIllusion',
        'GetAlliesNearLoc','IsGoingOnSomeone','IsRetreating','GetProperTarget','CanKillTarget','IsInRange'}) do
        j[name]=real[name]
    end
    local function observe(u,id,x,y)
        u.id,u.x,u.y=id,x,y
        function u:GetLocation() return e.Vector(self.x,self.y,0) end
        function u:GetPlayerID() return self.id end
        function u:GetActiveMode() return self.mode or 1 end
        function u:GetTarget() return self.intent end
        function u:IsStunned() return self.stunned==true end
        function u:IsChanneling() return self.channel==true end
        function u:IsDisarmed() return self.disarmed==true end
        function u:IsBuilding() return self.building==true end
        function u:GetAnimActivity() return self.activity or 1502 end
        function u:NumQueuedActions() return self.queued or 0 end
        function u:GetEstimatedDamageToTarget() return self.damage end
        u.IsHexed,u.IsNightmared,u.IsMuted=no,no,no
        return u
    end
    observe(b,1,-5791,5296)
    b.hp,b.maxhp,b.mana,b.level,b.mode,b.lane=860,860,339,3,2,1
    function b:GetAssignedLane() return self.lane end
    function b:GetActiveModeDesire() return .95 end
    s.wk=observe(s.unit(),7,-5456,5443)
    s.ss=observe(s.unit(),8,-5573,5565)
    s.wl=observe(s.unit(),4,-6417,4685)
    s.wk.hp,s.ss.hp,s.wk.damage,s.ss.damage=648,635,70,58
    s.wk.name,s.ss.name,s.wl.name='npc_dota_hero_skeleton_king','npc_dota_hero_shadow_shaman','npc_dota_hero_warlock'
    s.wl.team,s.wl.range=2,600
    s.wk.IsIllusion,s.ss.IsIllusion=forbidden,forbidden
    s.tower=observe(s.unit(),-1,-5275,6036)
    s.tower.hero,s.tower.building,s.tower.range=false,true,700
    s.towers={s.tower}
    function b:GetNearbyTowers(_,enemy) assert(enemy);return s.towers end
    s.nearby,s.allies,b.intent={s.wk,s.ss},{b,s.wl},s.wk
    function b:GetNearbyHeroes(radius,enemy)
        local list={}
        for _,u in ipairs(enemy and s.nearby or s.allies) do
            if u~=b and u:CanBeSeen() and u:IsAlive() and e.GetUnitToUnitDistance(b,u)<=radius then list[#list+1]=u end
        end
        return list
    end
    j.GetLocationTowardDistanceLocation=function(unit,target,distance)
        local from=unit:GetLocation()
        local k=distance/e.GetUnitToLocationDistance(unit,target)
        return e.Vector(from.x+(target.x-from.x)*k,from.y+(target.y-from.y)*k,0)
    end
    s.clock=139.333
    s.w=s:activate(tail)
    function b:Action_MoveToLocation(point)s.actions[#s.actions+1]={'move',point}end
    s.trace={}
    e.print=function(line) s.trace[#s.trace+1]=line end
    return s
end

local function moveThenContact(s,target)
    local range=s.w:GetCastRange()
    s.module.SkillsComplement()
    local a=s.actions[1]
    assert(#s.actions==1 and a[1]=='move' and not s.cleared,'unbounded cast instead of step')
    local point=a[2]
    local d=s.env.GetUnitToLocationDistance(s.bot,point)
    assert(d<=240.001 and d>0 and math.abs(s.env.GetUnitToLocationDistance(target,point)-range)<.001)
    s.clock=s.clock+.15;s.module.SkillsComplement()
    assert(#s.actions==1,'repeated step')
    s.bot.x,s.bot.y=target.x-range+1,target.y
    s.clock=s.clock+.45
    s.module.SkillsComplement()
    assert(#s.actions==2 and s.actions[2][1]=='entity' and s.actions[2][3]==target,'lost in-range followup')
end
local function cast(s,expected)
    s.module.SkillsComplement()
    if expected then
        local a=s.actions[1]
        assert(#s.actions==1 and a[1]=='entity' and a[2]==tail and a[3]==expected,'lost a valid Tail')
    else
        assert(#s.actions==0 and not s.cleared,'queued or cleared on a rejected cast')
    end
end
local count,failed=0,{}
local function test(label,fn)
    local ok,why=pcall(fn)
    if ok then count=count+1 else failed[#failed+1]=label..' '..tostring(why) end
end
test('first projected cast location',function()
    local s=scene()
    local d=s.env.GetUnitToUnitDistance
    assert(s.w:GetManaCost()==70 and s.w:GetCastRange()==150)
    assert(math.abs(d(s.bot,s.wk)-365.83)<.1 and d(s.bot,s.tower)>902)
    local p=s.j.GetLocationTowardDistanceLocation(s.bot,s.wk:GetLocation(),d(s.bot,s.wk)-150)
    assert(math.abs(s.env.GetUnitToLocationDistance(s.tower,p)-726.7)<.1)
    assert(s.env.GetUnitToLocationDistance(s.wl,p)>1000)
    cast(s)
end)
for _,case in ipairs({
    {'still outside but closing',function(s) s.bot.x,s.bot.y,s.clock=-5715,5380,139.833 end},
    {'projected inside exact range',function(s) s.bot.x,s.bot.y=-5672,5408 end},
    {'other lane',function(s) s.bot.lane=3 end},
    {'TeamRoam raw target',function(s) s.bot.mode=16 end},
    {'retreat must not walk into the tower',function(s) s.bot.mode=4 end},
    {'evasion with recent damage',function(s) s.bot.mode,s.bot.recent=17,true end},
    {'team fight without local help',function(s) s.fight=true end},
    {'alternate enemy',function(s) s.bot.intent=s.ss end},
    {'stunned ally',function(s) s.wl.x,s.wl.y,s.wl.stunned=-5500,5350,true end},
    {'disarmed ally',function(s) s.wl.x,s.wl.y,s.wl.disarmed=-5500,5350,true end},
    {'channeling ally',function(s) s.wl.x,s.wl.y,s.wl.channel=-5500,5350,true end},
    {'retreating ally',function(s) s.wl.x,s.wl.y,s.wl.mode=-5500,5350,4 end},
    {'dead ally',function(s) s.wl.x,s.wl.y,s.wl.dead=-5500,5350,true end},
    {'slow ally cannot reach during stun',function(s)
        s.wl.x,s.wl.y,s.wl.range=-5956,5443,150
        function s.wl:GetCurrentMovementSpeed()return 100 end
    end},
    {'deeper approach while under tower',function(s) s.bot.x,s.bot.y=-5658,5470 end},
    {'own queue',function(s) s.bot.queued=1 end},
    {'own cast',function(s) s.bot.casting=true end},
    {'own channel',function(s) s.bot.channel=true end},
    {'no order into fog',function(s)
        s.wk.visible=false
        s.wk.GetLocation,s.wk.GetHealth=forbidden,forbidden
    end},
    {'no slot',function(s) s.w.castable=false end},
}) do
    test(case[1],function() local s=scene();case[2](s);cast(s) end)
end

for _,case in ipairs({
    {'in reach',function(s) s.bot.x,s.bot.y=-5606,5443 end},
    {'retreat in reach',function(s) s.bot.mode,s.bot.x,s.bot.y=4,-5586,5468 end},
    {'walking away from tower',function(s) s.bot.mode,s.bot.x,s.bot.y=4,-5340,5722 end},
    {'finish from public damage special',function(s) s.wk.hp=30 end},
    {'finish with reported damage',function(s) s.wk.hp=30;function s.w:GetAbilityDamage()return 60 end end},
    {'interrupt',function(s) s.wk.channel=true end},
    {'interrupt beyond the ordinary approach',function(s) s.wk.channel=true;s.bot.x=-5980 end},
    {'ranged form already in reach',function(s) s.bot.range=500 end},
    {'after cutoff',function(s) s.clock=600 end},
    {'mid',function(s) s.bot.lane=2 end},
    {'no tower',function(s) s.towers={} end},
    {'dead tower',function(s) s.tower.dead=true end},
    {'friendly tower',function(s) s.tower.team=2 end},
    {'fogged tower',function(s)
        s.tower.visible=false;s.tower.GetLocation,s.tower.GetAttackRange=forbidden,forbidden
    end},
    {'before the tower margin',function(s) s.tower.range=694 end},
    {'visible ally in reach',function(s) s.wl.x,s.wl.y=-5500,5350 end},
    {'ally can follow up during stun',function(s) s.wl.x,s.wl.y,s.wl.range=-5900,5443,150 end},
    {'one enemy',function(s) s.nearby={s.wk} end},
    {'other enemy distant',function(s) s.ss.x=-6800 end},
    {'other enemy hidden',function(s)
        s.ss.visible=false;s.ss.GetLocation,s.ss.GetMana=forbidden,forbidden
    end},
    {'suspected illusion',function(s) s.ss.modifiers={modifier_illusion=true} end},
    {'duplicate public identity',function(s) s.ss.id=7 end},
}) do
    test(case[1],function() local s=scene();case[2](s)
        local k=case[1]
        if k=='walking away from tower' then
            -- Safety is directional but retreat never starts a new chase.
            cast(s);s.wk.x,s.wk.y=s.bot.x+130,s.bot.y;cast(s,s.wk)
        elseif k=='in reach' or k=='retreat in reach' or k:find('^finish') or k:find('^interrupt')
            or k=='ranged form already in reach' or k=='after cutoff' or k=='mid' then
            cast(s,s.wk)
        else
            moveThenContact(s,s.wk)
        end end)
end
test('disabled diagnostics are inert',function()
    local s=scene()
    cast(s)
    assert(#s.trace==0 and not s.bot.xyTailApproachTrace)
end)
test('vote never issues or permanently locks orders',function()
    local s=scene()
    s.bot.xingyiLaneSafetyTrace=true
    for i=1,4 do
        s.clock=s.clock+1/30
        assert(s.module.ConsiderW()==0)
    end
    assert(#s.trace==1 and s.trace[1]:find('entry=attack event=blocked%-tower'))
    assert(#s.actions==0 and not s.cleared)
    s.bot.x,s.bot.y=-5586,5468
    cast(s,s.wk)
    assert(#s.trace==2 and s.trace[2]:find('entry=attack event=queued',1,true))
end)
-- R448. The distance, entries, time and team are observed. Approximate
-- the moving target by direct displacements, never by a hidden read.
local function closing(mode,distance)
    local s=scene();s.clock=197.1
    s.bot.mode,s.bot.recent=mode,true
    s.bot.x,s.bot.y=-4977,5285
    s.wk.x,s.wk.y=s.bot.x+distance,s.bot.y
    s.ss.x,s.ss.y=s.bot.x-390,s.bot.y
    s.wl.x,s.wl.y=s.bot.x-300,s.bot.y
    return s
end
for _,mode in ipairs({4,17})do
    for _,distance in ipairs({150.5,280,339.4,341.4,389.4})do
        test('R448 no reverse walk '..mode..' '..distance,function()
            local s=closing(mode,distance);cast(s)
        end)
    end
    test('R448 ready defensive stun '..mode,function()
        local s=closing(mode,140);cast(s,s.wk)
    end)
    test('R448 team fight does not override retreat '..mode,function()
        local s=closing(mode,341.4);s.fight=true;cast(s)
    end)
end
test('R448 175.467 ordinary short close still lands',function()
    local s=closing(2,360);s.towers={};moveThenContact(s,s.wk)
end)
test('R448 full retreat boundary while in TeamRoam',function()
    local s=closing(16,339);s.bot.publicLaneRetreat={deadline=s.clock+1};cast(s)
end)
test('R448 immediate lock before first tower hit',function()
    local s=closing(2,339);s.tower.target=s.bot;cast(s)
end)
test('R448 active risk blocked before dispatch',function()
    local s=closing(2,341.4);s.bot.publicLaneThreat={at=s.clock,risk={towerDamage=190}};cast(s)
end)
test('R448 no walking through a current windup',function()
    local s=closing(2,341.4);s.bot.activity=1503;cast(s)
end)
test('R448 target leaves the first location',function()
    local s=closing(2,389.4);s.module.SkillsComplement()
    assert(#s.actions==1 and s.actions[1][1]=='move')
    s.bot.mode=17;s.wk.x=s.bot.x+341.4;s.clock=s.clock+1.033;s.module.SkillsComplement()
    s.wk.x=s.bot.x+339.4;s.clock=s.clock+2.533;s.module.SkillsComplement()
    assert(#s.actions==1 and not s.cleared)
end)
test('R448 advancing target cannot renew a continuous approach',function()
    local s=closing(2,350);s.towers={}
    for i=1,32 do s.module.SkillsComplement();s.clock=s.clock+.2 end
    assert(#s.actions==1 and s.actions[1][1]=='move')
end)
test('R448 fresh fight after separation',function()
    local s=closing(2,315);s.towers={};s.module.SkillsComplement();s.clock=s.clock+4
    s.module.SkillsComplement();assert(#s.actions==2 and s.actions[2][1]=='move')
end)
test('R448 fog after a fixed step',function()
    local s=closing(2,315);s.module.SkillsComplement()
    s.wk.visible=false;s.wk.GetLocation,s.wk.GetHealth=forbidden,forbidden
    s.clock=s.clock+.1;s.module.SkillsComplement();assert(#s.actions==1 and s.actions[1][1]=='move')
end)
test('R448 blocked terrain',function()
    local s=closing(2,310);s.env.IsLocationPassable=no;cast(s)
end)
for _,err in ipairs(failed) do print(err) end
print(string.format('Tail approach: %d passed, %d failed',count,#failed))
assert(#failed==0)
