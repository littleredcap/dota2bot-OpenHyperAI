-- R361 446.700 target 705, 447.067 target 620, 447.467 enemy tower
-- kills that ranged creep. Geometry from replay. Tower target, incoming
-- projectile and hit values are controlled inputs, not observed API results.
local fixture=dofile('tests/baseline/fixture.lua')
local passed,errors=0,{}
local function test(label,f)
    local ok,err=pcall(f)
    if ok then passed=passed+1 else errors[#errors+1]=label..': '..tostring(err) end
end
local mt={}
local function vec(x,y)return setmetatable({x=x,y=y},mt)end
mt.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y)end
mt.__add=function(a,b)return vec(a.x+b.x,a.y+b.y)end
mt.__div=function(a,n)return vec(a.x/n,a.y/n)end
mt.__mul=function(n,a)return vec(a.x*n,a.y*n)end
local function setup()
    local s=fixture()
    s.clock,s.game=446.700,597.433
    local e=s.env
    e.LANE_TOP,e.LANE_MID,e.LANE_BOT=1,2,3
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT,e.BOT_MODE_TEAM_ROAM,e.BOT_MODE_EVASIVE_MANEUVERS=2,4,16,17
    e.BOT_ACTION_TYPE_MOVE_TO,e.BOT_ACTION_TYPE_ATTACK=2,4
    e.ACTIVITY_ATTACK,e.ACTIVITY_ATTACK2=1503,1504
    e.GetAmountAlongLane=function()return {distance=0} end
    e.IsLocationPassable=function()return true end
    local b=s.bot.v
    b.name,b.x,b.y,b.hp,b.maxhp='npc_dota_hero_shadow_shaman',6509,-3176,555,800
    b.level,b.recentDamage,b.range,b.interval,b.mode,b.action,b.activity=5,false,400,1.38,1,1,1500
    b.fountain,b.lane,b.damage,b.attribute,b.point,b.projectileSpeed=13312,3,73,2,.3,900
    function s.bot:GetLocation()return vec(self.v.x,self.v.y)end
    function s.bot:GetActiveModeDesire()return .4 end
    function s.bot:GetNetWorth()return 2000 end
    function s.bot:GetNearbyBarracks()return {} end
    function s.bot:GetNearbyTowers(radius,enemy)
        return enemy and (radius>=e.GetUnitToUnitDistance(s.bot,s.t)) and {s.t} or {}
    end
    s.j.GetDistanceFromEnemyFountain=function()return 9800 end
    function s:creep(x,y)
        local c=self.unit{team=2,pid=-1,x=x,y=y,hp=99,maxhp=300,name='npc_dota_creep_goodguys_ranged'}
        function c:GetLocation()return vec(self.v.x,self.v.y)end
        c.v.projectiles={{caster=self.unit{team=3,pid=-1,damage=30},is_attack=true,location=vec(x,y)}}
        return c
    end
    s.c=s:creep(6510,-2471)
    s.t=s.unit{team=3,name='npc_dota_badguys_tower1_bot',building=true,tower=true,
        x=6269,y=-2240,range=700,hp=1587,maxhp=1800,attackTarget=s.c,damage=70,interval=.82}
    s.shield=s.unit{team=2,pid=-1,x=6380,y=-2430,hp=530,name='npc_dota_creep_goodguys_melee'}
    s.friendly={s.c}
    s.enemy=s.unit{team=3,pid=6,name='npc_dota_hero_dragon_knight',hero=true,
        level=5,x=6500,y=-2120,range=150,damage=117,interval=2.3,point=.2,move=400}
    s.enemies={s.enemy}
    function s:attack(c)
        assert(self.roam.GetDesire()>0 and self.bot:GetTarget()==c,'lost normal target')
        b.mode=16
        self.roam.Think()
        local a=self.actions[#self.actions]
        assert(a and a[1]=='attack' and a[2]==c and a[3]==true,'normal attack not submitted')
    end
    function s:noWrites()
        for _,a in ipairs(self.actions) do
            assert(a[1]~='move' and a[1]~='clear' and a[1]~='attack','unexpected '..a[1])
        end
    end
    function s:reject()
        assert(self.roam.GetDesire()==0 and self.bot:GetTarget()==nil,'tower approach retained')
        self.roam.Think();self:noWrites()
    end
    return s
end
test('R361: hero pressure and enemy tower on our ranged creep',function()
    local s=setup()
    local lethal,r=s.j.ShouldDisengageLane(s.bot)
    assert(not lethal and not r.laneExit and r.heroDamage==117 and r.towerDamage==0)
    local dist=s.env.GetUnitToUnitDistance(s.bot,s.c)
    local stop=s.j.GetLocationTowardDistanceLocation(s.bot,s.c:GetLocation(),dist-400)
    local firing=s.env.GetUnitToLocationDistance(s.t,stop)
    assert(dist>705 and dist<706 and firing>674 and firing<676)
    s:reject()
end)
test('actual start of our shot remains protected',function()
    local s=setup()
    s.bot.v.attackTarget,s.bot.v.activity,s.bot.v.cycle=s.c,1503,.05
    s.j.ShouldDisengageLane(s.bot)
    assert(s.x.CanBeAttacked(s.c))
    s.roam.GetDesire();s.roam.Think()
    assert(s.bot:GetAttackTarget()==s.c);s:noWrites()
end)
for _,case in ipairs({
    {'already targeted by tower',function(s)s.t.v.attackTarget=s.bot end},
    {'tower shot on deny',function(s)
        s.t.v.attackTarget=nil
        s.c.v.projectiles={{caster=s.t,is_attack=true,location=vec(6500,-2450)}}
    end},
    {'tower shot on self',function(s)
        s.t.v.attackTarget=nil
        s.bot.v.projectiles={{caster=s.t,is_attack=true,location=vec(6509,-3100)}}
    end},
    {'retargeting cannot recall a shot already going to self',function(s)
        s.t.v.attackTarget=s.shield
        s.bot.v.projectiles={{caster=s.t,is_attack=true,location=vec(6509,-3100)}}
    end},
    {'a disabled tower still has an attack in the air',function(s)
        s.t.v.stunned=true
        s.c.v.projectiles={{caster=s.t,is_attack=true,location=vec(6500,-2450)}}
    end},
    {'top lane',function(s)s.bot.v.lane=1 end},
    {'melee carry',function(s)
        s.bot.v.name='npc_dota_hero_skeleton_king';s.bot.v.range=150;s.bot.v.y=-3010
        s.c.v.y=-2580
    end},
}) do
    test(case[1],function()local s=setup();case[2](s);s:reject()end)
end
for _,case in ipairs({
    {'existing reach',function(s)s.bot.v.y=-2870 end},
    {'existing contact margin',function(s)s.bot.v.y=-2919 end},
    {'firing point outside tower',function(s)s.c.v.y=-2595 end},
    {'already inside, no new crossing',function(s)
        s.bot.v.x,s.bot.v.y=6269,-2925
    end},
    {'R361 451.067 siege is outside nominal tower area',function(s)
        s.bot.v.x,s.bot.v.y=6522,-3570
        s.c.v.name,s.c.v.x,s.c.v.y='npc_dota_goodguys_siege',6240,-3005
    end},
    {'no visible hero threat',function(s)s.enemies={} end},
    {'unrelated visible target taking tower fire',function(s)s.t.v.attackTarget=s.shield end},
    {'tower has no focus',function(s)s.t.v.attackTarget=nil end},
    {'unrelated attack projectile',function(s)
        s.t.v.attackTarget=s.shield
        s.bot.v.projectiles={{caster=s.enemy,is_attack=true,location=vec(6509,-2970)}}
    end},
    {'stunned tower without in-flight shots',function(s)s.t.v.stunned=true end},
    {'disarmed tower without in-flight shots',function(s)s.t.v.disarmed=true end},
    {'after opening',function(s)s.clock=600 end},
    {'middle lane',function(s)s.bot.v.lane=2 end},
    {'non-attack projectile on hero',function(s)
        s.t.v.attackTarget=nil;s.bot.v.projectiles={{caster=s.t,is_attack=false,location=vec(6400,-2450)}}
    end},
    {'ordinary last hit',function(s)
        s.c.v.team,s.c.v.name=3,'npc_dota_creep_badguys_flagbearer';s.nearby,s.friendly={s.c},{}
        s.t.v.attackTarget=s.bot
    end},
})do
    test(case[1],function()local s=setup();case[2](s);s:attack(s.c)end)
end
test('invalidated walk cannot hide the safe alternative',function()
    local s=setup()
    local easy=s:creep(6410,-3220)
    s.friendly={s.c,easy}
    s:attack(easy)
end)
test('no hidden tower reads',function()
    local s=setup()
    s.t.v.hidden=true
    function s.bot:GetNearbyTowers(_,enemy)return enemy and {s.t} or {}end
    local function bad()error('hidden tower read')end
    s.t.GetLocation,s.t.GetAttackRange,s.t.GetAttackTarget=bad,bad,bad
    s.t.GetTeam,s.t.IsBuilding,s.t.IsTower,s.t.GetAttackDamage=bad,bad,bad,bad
    s.c.v.projectiles={{caster=s.t,is_attack=true,location=vec(6500,-2450)}}
    s.j.ShouldDisengageLane(s.bot)
    assert(s.x.CanBeAttacked(s.c))
end)
local function selected()
    local s=setup()
    s.t.v.attackTarget=s.shield
    assert(s.roam.GetDesire()>0 and s.bot:GetTarget()==s.c)
    s.clock,s.bot.v.mode,s.bot.v.y,s.t.v.attackTarget=447.067,16,-3091,s.c
    return s
end
test('retention checks the tower after selection',function()
    local s=selected();s:reject()
end)
test('final submission rechecks without another bid',function()
    local s=selected();s.roam.Think()
    assert(not s.bot:GetTarget());s:noWrites()
end)
test('changing tower focus in one frame invalidates the order',function()
    local s=selected();s.clock=446.700;s.bot.v.y=-3176
    s.roam.Think()
    assert(not s.bot:GetTarget());s:noWrites()
end)
test('a newer selection cannot be cleared',function()
    local s=selected();s.bot.v.target=s.enemy;s.roam.Think()
    assert(s.bot:GetTarget()==s.enemy);s:noWrites()
end)
test('a queued cast cannot be replaced by a deny or movement',function()
    local s=selected();s.bot.v.queued=1;s.roam.Think();s:noWrites()
end)
for _,msg in ipairs(errors) do print(msg) end
print(string.format('Tower deny approach: %d passed, %d failed',passed,#errors))
assert(#errors==0,'tower deny approach regression')
