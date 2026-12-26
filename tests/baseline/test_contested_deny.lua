-- R356, 423.600. The replay has the linked ranged creep at 69/300.
-- .67 is a synthetic native retreat desire, not an observed engine value.
-- Model the measured danger split while exercising the real lane owner,
-- support/carry picker, health prediction, retained selection and Think.
local fixture = dofile('tests/baseline/fixture.lua')
local count,failures = 0,{}
local function test(label,body)
    local ok,why=pcall(body)
    if not ok then failures[#failures+1]=label..': '..tostring(why);return end
    count=count+1
end
local function scene(initialHero)
    local s=fixture(initialHero)
    s.clock,s.game=423.6,573.17
    local e=s.env
    e.LANE_TOP,e.LANE_MID,e.LANE_BOT=1,2,3
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT,e.BOT_MODE_TEAM_ROAM,e.BOT_MODE_EVASIVE_MANEUVERS=2,4,16,17
    e.BOT_ACTION_TYPE_MOVE_TO,e.BOT_ACTION_TYPE_ATTACK=2,4
    e.ACTIVITY_ATTACK,e.ACTIVITY_ATTACK2=1503,1504
    e.GetAmountAlongLane=function() return {distance=0} end
    e.IsLocationPassable=function() return true end
    local b=s.bot.v
    b.name,b.x,b.y,b.hp,b.maxhp='npc_dota_hero_shadow_shaman',6239,-3634,617,800
    b.level,b.recentDamage,b.range,b.interval,b.mode,b.action,b.activity=4,true,400,1.38,4,2,1502
    b.fountain,b.lane,b.damage,b.attribute,b.point,b.projectileSpeed=12000,3,73,2,.3,900
    s.bot.GetActiveModeDesire=function() return .67 end
    s.bot.GetNetWorth=function() return 2300 end
    s.enemies={s.unit{hero=true,team=3,level=4,x=6377,y=-3591},s.unit{hero=true,team=3,level=4,x=6492,y=-3096}}
    function s:creep(distance)
        return self.unit{team=2,pid=-1,hp=69,maxhp=300,x=b.x,y=b.y+distance,
            name='npc_dota_creep_goodguys_ranged'}
    end
    s.c=s:creep(485)
    s.c.v.x=6256
    s.friendly={s.c}
    s.j.GetDistanceFromEnemyFountain=function() return 10000 end
    s.linked,s.word,s.threat=.033,52,218
    s.j.GetVisibleThreatBudget=function()
        return {disengage=false,damage=s.threat+s.word,heroDamage=s.threat,linkedHealthLossAge=s.linked,
            possibleDotDamage=s.word,unknownDot=s.word>0,dotDamage=0,fieldPresent=false}
    end
    function s:quiet()
        b.mode=1
        self.linked,self.word=nil,0
    end
    function s:expectNoAttack()
        for _,a in ipairs(self.actions) do
            assert(a[1]~='attack' and a[1]~='clear' and a[1]~='move','unexpected '..a[1])
        end
    end
    function s:expectAttack(target)
        assert(self.roam.GetDesire()>0 and self.bot:GetTarget()==target,'ordinary resource lost')
        b.mode=16
        self.roam.Think()
        local a=self.actions[#self.actions]
        assert(a[1]=='attack' and a[2]==target and a[3]==true)
    end
    return s
end

for _,mode in ipairs({4,1,16}) do
    test('exposed deny in mode '..mode,function()
        local s=scene()
        s.bot.v.mode=mode
        assert(s.roam.GetDesire()==0 and not s.bot:GetTarget())
        assert(not s.bot.publicLaneThreat.risk.laneExit and not s.bot.publicLaneRetreat)
        s.roam.Think()
        s:expectNoAttack()
    end)
end
for _,case in ipairs({
    {'native retreat without a carried effect',function(s) s.linked,s.word=nil,0 end},
    {'possible hostile word',function(s) s.bot.v.mode=1;s.linked=nil end},
    {'observed linked health loss',function(s) s.bot.v.mode=16;s.word=0 end},
    {'off lane support',function(s) s.bot.v.lane=1 end},
    {'other team lane creep',function(s) s.c.v.name='npc_dota_creep_badguys_melee' end},
    {'carry approach',function(s)
        s.bot.v.name='npc_dota_hero_skeleton_king';s.bot.v.range=150;s.c=s:creep(260);s.friendly={s.c}
    end},
}) do
    test(case[1],function()
        local s=scene()
        case[2](s)
        assert(s.roam.GetDesire()==0 and not s.bot:GetTarget())
    end)
end
for _,case in ipairs({
    {'actual attack range',function(s) s.c=s:creep(400) end},
    {'contact allowance',function(s) s.c=s:creep(450) end},
    {'healthy ordinary laning',function(s) s:quiet() end},
    {'no recent damage',function(s) s.bot.v.recentDamage=false end},
    {'no visible hero pressure',function(s) s.threat=0;s.enemies={} end},
    {'middle lane',function(s) s.bot.v.lane=2 end},
    {'after opening',function(s) s.clock=600 end},
    {'another support outside the pilot',function(s) s.bot.v.name='npc_dota_hero_warlock' end},
    {'an acquired attack',function(s) s.bot.v.attackTarget=s.c end},
    {'carry in contact',function(s)
        s.bot.v.name='npc_dota_hero_skeleton_king';s.bot.v.range=150;s.c=s:creep(170)
    end},
}) do
    test(case[1],function()
        local s=scene()
        case[2](s)
        s.friendly={s.c}
        s:expectAttack(s.c)
    end)
end
test('a rejected approach does not hide a reachable deny',function()
    local s=scene()
    local second=s:creep(250)
    s.friendly={s.c,second}
    s:expectAttack(second)
end)
test('ordinary enemy last hit retains priority',function()
    local s=scene()
    local enemy=s:creep(515)
    enemy.v.team,enemy.v.name=3,'npc_dota_creep_badguys_ranged'
    s.nearby={enemy}
    s:expectAttack(enemy)
end)
for _,kind in ipairs({'hero','building','owned','other'}) do
    test('unchanged friendly '..kind,function()
        local s=scene()
        s.j.ShouldDisengageLane(s.bot)
        if kind=='owned' then s.c.v.pid=5
        elseif kind=='other' then s.c.v.name='npc_dota_neutral_centaur_outRunner'
        else s.c.v[kind]=true end
        assert(s.x.CanBeAttacked(s.c))
    end)
end
local function acquired()
    local s=scene()
    s:quiet()
    assert(s.roam.GetDesire()==.97 and s.bot:GetTarget()==s.c)
    s.clock,s.bot.v.mode,s.linked,s.word=423.633,16,.033,52
    return s
end
test('new pressure invalidates the retained bid without writing movement',function()
    local s=acquired()
    assert(s.roam.GetDesire()==0 and not s.bot:GetTarget())
    s.roam.Think()
    s:expectNoAttack()
end)
test('Think rechecks pressure even without another bid',function()
    local s=acquired()
    s.roam.Think()
    assert(not s.bot:GetTarget())
    s:expectNoAttack()
end)
test('the newer owner keeps its target',function()
    local s=acquired()
    s.bot.v.target=s.enemies[1]
    s.roam.Think()
    assert(s.bot:GetTarget()==s.enemies[1])
    s:expectNoAttack()
end)
test('an existing last-hit windup is not cleared or redirected',function()
    local s=acquired()
    local target=s:creep(220)
    target.v.team=3
    s.bot.v.activity,s.bot.v.attackTarget=1503,target
    s.roam.Think()
    assert(s.bot:GetAttackTarget()==target)
    s:expectNoAttack()
end)
test('a queued spell is not replaced',function()
    local s=acquired()
    s.bot.v.queued=1
    s.roam.Think()
    s:expectNoAttack()
end)
for _,state in ipairs({'dead','hidden','immune'}) do
    test('release invalid '..state..' before retaining',function()
        local s=acquired()
        s.c.v[state]=true
        if state=='hidden' then
            local function forbidden() error('read hidden creep') end
            s.c.GetHealth,s.c.GetLocation,s.c.GetPlayerID=forbidden,forbidden,forbidden
        end
        assert(s.roam.GetDesire()==0 and not s.bot:GetTarget())
        s.roam.Think()
        s:expectNoAttack()
    end)
end
-- R408 589.000 distance/HP and enemy contact from the replay.
-- The target handle, activity and damage roll are controlled inputs.
local function race()
    local s=scene('npc_dota_hero_warlock')
    s:quiet()
    function s.bot:GetNearbyBarracks()return {}end
    s.env.GetAncient=function()return s.unit{team=3,building=true,x=5800,y=5500}end
    s.clock,s.game=589,740.5
    local b=s.bot.v
    b.name,b.x,b.y,b.hp,b.maxhp='npc_dota_hero_warlock',-6533,3220,639,880
    b.range,b.speed,b.move,b.damage,b.lane,b.recentDamage=600,1.12,350,80,1,false
    s.c=s:creep(892)
    s.c.v.name,s.c.v.hp,s.c.v.maxhp='npc_dota_creep_goodguys_flagbearer',75,562
    s.c.v.x,s.c.v.y=-6010,3943
    s.w=s.unit{hero=true,team=3,level=5,pid=7,name='npc_dota_hero_skeleton_king',
        x=-6041,y=4092,activity=1503,cycle=.12,attackTarget=s.c,
        range=150,point=.56,speed=1.2,interval=1.417,damage=76,last=735.8}
    s.friendly,s.enemies={s.c},{s.w}
    return s
end
for _,activity in ipairs({1503,1504})do
    test('R408 visible lethal melee swing '..activity,function()
        local s=race();s.w.v.activity=activity
        assert(not s.x.CanBeAttacked(s.c))
        assert(s.roam.GetDesire()==0 and not s.bot:GetTarget())
        s:expectNoAttack()
    end)
end
test('R408 later reachable deny remains available',function()
    local s=race();local close=s:creep(200);s.friendly={s.c,close}
    s:expectAttack(close)
end)
test('R408 recheck between bid and writer',function()
    local s=race();s.w.v.activity=1500
    assert(s.roam.GetDesire()>0 and s.bot:GetTarget()==s.c)
    s.bot.v.mode=16;s.w.v.activity=1503
    s.roam.Think();s:expectNoAttack()
    assert(not s.bot:GetTarget())
end)
test('R408 cancelled opposing swing restores original candidate',function()
    local s=race();assert(not s.x.CanBeAttacked(s.c))
    s.w.v.attackTarget=nil;s:expectAttack(s.c)
end)
for _,c in ipairs({
    {'target missing',function(s)s.w.v.attackTarget=nil end},
    {'other target',function(s)s.w.v.attackTarget=s:creep(892)end},
    {'no swing',function(s)s.w.v.activity=1502 end},
    {'backswing',function(s)s.w.v.cycle=.7 end},
    {'just released',function(s)s.w.v.last=s.game end},
    {'stunned',function(s)s.w.v.stunned=true end},
    {'disarmed',function(s)s.w.v.disarmed=true end},
    {'illusion',function(s)s.w.v.illusion=true end},
    {'not lethal',function(s)s.w.v.damage=74 end},
    {'mitigation',function(s)s.c.v.multiplier=.8 end},
    {'regeneration',function(s)s.c.v.regen=10 end},
    {'projectile user',function(s)s.w.v.range=450 end},
    {'too slow',function(s)s.w.v.speed=.6 end},
    {'outside contact',function(s)s.w.v.y=4250 end},
    {'uncertain hull',function(s)s.w.GetBoundingRadius=nil end},
    {'covered swing',function(s)s.bot.v.attackTarget=s.c end},
    {'own windup',function(s)s.bot.v.activity=1503 end},
    {'near contact',function(s)s.bot.v.range=850 end},
    {'middle',function(s)s.bot.v.lane=2 end},
    {'late',function(s)s.clock=600 end},
    {'enemy creep',function(s)s.c.v.team=3 end},
    {'fog',function(s)s.w.v.hidden=true;s.w.GetAttackTarget=function()error('fog input')end end},
})do
    test('R408 keep '..c[1],function()
        local s=race();c[2](s);assert(s.x.CanBeAttacked(s.c));s:expectNoAttack()
    end)
end
local function moving()
    local s=scene();s:quiet()
    local b=s.bot.v
    s.clock=555.633;s.game=709.267
    b.name='npc_dota_hero_skeleton_king';b.x=5010.089;b.y=-6471.071;b.hp=995;b.maxhp=1060
    b.range=150;b.move=355;b.interval=1.4173;b.activity=1502;b.recentDamage=false
    s.env.ACTIVITY_RUN=1502
    s.c.v.x=5014.65;s.c.v.y=-5988.96;s.c.v.hp=73;s.c.v.maxhp=312;s.c.v.move=325;s.c.v.activity=1502
    s.c.IsFacingLocation=function(_,pos,cone)assert(pos.x==b.x and cone==150);return false end
    s.bot.publicLaneThreat={at=s.clock,risk={sideLaneRetreatRouting=true,heroDamage=134.5}}
    return s
end
test('R411 555.633 moving ranged deny takes several cycles',function()
    local s=moving();assert(not s.x.CanBeAttacked(s.c));s:expectNoAttack()
end)
test('R411 557.000 full approach and new writer agree',function()
    local s=moving();s.bot.v.x=5151.303;s.bot.v.y=-6028.624
    s.c.v.x=5363.711;s.c.v.y=-5715.344;s.c.v.hp=76
    assert(not s.x.CanBeAttacked(s.c))
    s.bot.v.target=s.c
    assert(not s.x.SubmitSelectedAttack(s.c,'selected') and s.bot:GetTarget()==nil)
    s:expectNoAttack()
end)
test('R411 559.100 still too far even after closing',function()
    local s=moving();s.c.v.y=s.bot.v.y+313;s.c.v.hp=80
    assert(not s.x.CanBeAttacked(s.c));s:expectNoAttack()
end)
test('old handle outside reach does not reissue a long moving deny',function()
    local s=moving();s.bot.v.target=s.c;s.bot.v.attackTarget=s.c
    assert(not s.x.SubmitSelectedAttack(s.c,'selected') and not s.bot:GetTarget());s:expectNoAttack()
end)
test('a nonclosing runner is released without issuing a stop',function()
    local s=moving();s.c.v.move=430;assert(not s.x.CanBeAttacked(s.c));s:expectNoAttack()
end)
test('a turn while selected releases only our own bid',function()
    local s=moving();s.c.v.activity=0;assert(s.x.CanBeAttacked(s.c))
    s.c.v.activity=1502;s.bot.v.target=s.enemies[1];local newer=s.bot:GetTarget()
    assert(not s.x.SubmitSelectedAttack(s.c,'selected') and s.bot:GetTarget()==newer);s:expectNoAttack()
end)
for _,case in ipairs({
    {'in reach',function(s)s.c.v.y=s.bot.v.y+185 end},
    {'one cycle catches it',function(s)s.c.v.y=s.bot.v.y+260 end},
    {'stopped',function(s)s.c.v.activity=0 end},
    {'moving towards us',function(s)s.c.IsFacingLocation=function()return true end end},
    {'rooted',function(s)s.c.v.rooted=true end},
    {'already swung',function(s)s.bot.v.attackTarget=s.c;s.bot.v.activity=1503;s.bot.v.cycle=.05 end},
    {'no hero threat',function(s)s.bot.publicLaneThreat.risk.heroDamage=0 end},
    {'no current sample',function(s)s.bot.publicLaneThreat=nil end},
    {'stale threat',function(s)s.clock=s.clock+.1 end},
    {'different lane',function(s)s.bot.publicLaneThreat.risk.sideLaneRetreatRouting=false end},
    {'after ten',function(s)s.clock=600;s.bot.publicLaneThreat.at=600 end},
    {'enemy creep',function(s)s.c.v.team=3 end},
    {'summon',function(s)s.c.v.pid=4 end},
    {'zero creep speed',function(s)s.c.v.move=0 end},
    {'zero interval',function(s)s.bot.v.interval=0 end},
    {'contact hull',function(s)s.bot.v.boundRadius=350 end},
})do
    test('keep moving deny boundary '..case[1],function()
        local s=moving();case[2](s);assert(s.x.CanBeAttacked(s.c));s:expectNoAttack()
    end)
end
test('no creep motion reads under fog',function()
    local s=moving();s.c.v.hidden=true;s.c.GetAnimActivity=function()error('fog')end
    assert(not s.x.CanBeAttacked(s.c));s:expectNoAttack()
end)
print(string.format('Contested deny: %d passed, %d failed',count,#failures))
assert(#failures==0,table.concat(failures,' / '))
