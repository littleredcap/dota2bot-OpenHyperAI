-- R359 5:44.000-5:44.267, native Lane held a hero attack outside windup.
-- Visible attack and siege inputs are synthetic to match the observed budget.
-- Enemy attack target and hero-specific damage query were not in the trace.
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local function scene()
    local s=opening()
    s.clock,s.game=344.267,496.267
    s.env.BOT_ACTION_TYPE_ATTACK,s.env.DAMAGE_TYPE_MAGICAL=4,2
    s.env.BOT_MODE_RETREAT,s.env.BOT_MODE_ATTACK=4,2
    local b=s.bot.v
    b.name,b.x,b.y,b.hp,b.maxhp='npc_dota_hero_sniper',-242,-243,317,840
    b.mode,b.action,b.activity,b.cycle,b.range,b.damage,b.interval,b.point=1,4,1503,.8,850,42,1.1,.17
    b.last,b.projectileSpeed=496,3000
    b.modifiers={modifier_sniper_shrapnel_slow=true}
    function s.bot:GetAssignedLane() return self.v.lane or 2 end
    function s.bot:WasRecentlyDamagedByHero(enemy) return self.v.recentDamage and enemy==s.enemy end
    function s.bot:GetActualIncomingDamage(dmg,kind)
        return kind==2 and math.floor(dmg*64/90) or dmg
    end
    local e=s.unit{hero=true,team=3,pid=5,name='npc_dota_hero_sniper',
        x=410,y=190,hp=440,maxhp=840,range=850,damage=41,point=.2,interval=1.1,attackTarget=s.bot}
    function e:GetAbilityByName(name)
        if name=='sniper_shrapnel' then
            return {IsTrained=function()return true end,GetSpecialValueFloat=function()return 30 end}
        end
    end
    s.enemy,s.enemies,b.attackTarget=e,{e},e
    local cart=s.unit{team=3,pid=-1,name='npc_dota_badguys_siege',x=75,y=0,
        range=690,damage=25,interval=3.5,hp=725,maxhp=935,attackTarget=s.bot}
    function cart:GetAbilityByName() return nil end
    s.nearby,s.attackers={cart},{cart}
    return s
end
local passed,errors=0,{}
local function test(name,f)
    local ok,err=pcall(f)
    if ok then passed=passed+1 else errors[#errors+1]=name..' '..tostring(err) end
end
local function noExit(s)
    local before=#s.movements()
    local lethal,risk=s.j.ShouldDisengageLane(s.bot)
    assert(not lethal and not risk.laneExit)
    assert(s.roam.GetDesire()~=1.10 and #s.movements()==before)
end
test('R359 between shots starts a survivable single step, with no extra headshot damage',function()
    local s=scene()
    local lethal,r=s.j.ShouldDisengageLane(s.bot)
    assert(not lethal and r.damage==212 and r.fieldDamage==64 and r.minionDamage==25 and r.heroDamage==123)
    assert(r.laneExit and r.laneExit.reason=='mid-field-trade','5:44 lane kept trading')
    assert(s.roam.GetDesire()==1.10 and s.roam.GetDesire()==1.10 and not s.bot.publicLaneRetreat)
    s.bot.v.mode=16
    s.roam.Think()
    assert(#s.movements()==1 and s.movements()[1].x==-842 and s.bot.publicLaneRetreat)
    assert(not s.bot.publicLaneFieldExit,'soft step cannot latch into hard retreat')
    local route=s.bot.publicLaneRetreat
    s.clock,s.bot.v.x,s.bot.v.action,s.bot.v.attackTarget=344.7,-332,2,nil
    assert(s.roam.GetDesire()==1.10)
    s.roam.Think()
    assert(#s.movements()==1 and s.bot.publicLaneRetreat==route)
    s.clock,s.bot.v.x=346.4,-820
    noExit(s)
    assert(not s.bot.publicLaneRetreat)
    for _,call in ipairs(s.actions)do assert(call[1]~='clear' and call[1]~='attack') end
end)
test('hostile field independently of the enemy hero name',function()
    local s=scene()
    s.enemy.v.name='npc_dota_hero_viper'
    s.enemy.v.attackTarget=nil
    s.bot.v.modifiers={modifier_viper_nethertoxin=true}
    s.enemy.GetAbilityByName=function(_,name)
        if name=='viper_nethertoxin' then
            return {IsTrained=function()return true end,GetSpecialValueFloat=function()return 30 end}
        end
    end
    assert(s.roam.GetDesire()==1.10)
end)
test('a visible nonlethal shot already flying does not require a second shot',function()
    local s=scene()
    s.enemy.v.projectiles={{is_attack=true,caster=s.bot,location={x=390,y=182}}}
    assert(s.roam.GetDesire()==1.10)
end)
test('no fog or missing location reads for incoming attacks on hero or wave',function()
    local s=scene()
    local function bad()error('unobserved attack')end
    local hidden,missing,expired=s.unit{hidden=true},s.unit{},s.unit{}
    expired.IsNull=function()return true end
    for _,u in ipairs({hidden,missing,expired})do
        u.GetAttackDamage,u.GetAttackProjectileSpeed=bad,bad
    end
    local shots={{is_attack=true,caster=hidden,location={x=412,y=182}},
        {is_attack=true,caster=missing},{is_attack=true,caster=expired,location={x=417,y=182}},
        {is_attack=true,caster=nil}}
    s.enemy.v.projectiles,s.nearby[1].v.projectiles=shots,shots
    s.j.GetTotalAttackWillRealDamage=bad
    assert(s.roam.GetDesire()==1.10)
    s.roam.Think()
    assert(#s.movements()==1)
end)
test('an accessible new attack target wrapper does not erase a witnessed exchange',function()
    local s=scene()
    local target=s.unit{hero=true,team=3,pid=5,name='npc_dota_hero_sniper',x=410,y=190,hp=440}
    s.bot.v.attackTarget=target
    function s.bot:WasRecentlyDamagedByHero(enemy)return enemy==target end
    assert(s.roam.GetDesire()==1.10)
end)
test('R359 5:42 already committed and even a normal shot can reverse the deficit',function()
    local s=scene();s.bot.v.hp,s.bot.v.cycle=437,.1;noExit(s)
    s.bot.v.cycle=.7;noExit(s)
end)
local cases={
    {'no hostile effect on self',function(s)s.bot.v.modifiers={} end},
    {'enemy hit by friendly field only',function(s)s.enemy.v.modifiers=s.bot.v.modifiers;s.bot.v.modifiers={} end},
    {'adequate reserve',function(s)s.bot.v.hp=464;s.enemy.v.hp=710 end},
    {'enemy is out of threat range',function(s)s.enemy.v.x=3000 end},
    {'different target',function(s)s.enemy.v.attackTarget=s.nearby[1] end},
    {'no recent damage',function(s)s.bot.v.recentDamage=false end},
    {'no current attack target despite recent damage',function(s)s.bot.v.attackTarget=nil end},
    {'one hit kill',function(s)s.enemy.v.hp=40 end},
    {'already winning',function(s)s.enemy.v.hp=300 end},
    {'pending lethal projectile',function(s)
        s.enemy.v.projectiles={{caster=s.unit{x=12,damage=415},is_attack=true,location={x=401,y=188}}} end},
    {'windup',function(s)s.bot.v.cycle=.10 end},
    {'current attack is a creep',function(s)s.bot.v.attackTarget=s.nearby[1] end},
    {'immediate last hit',function(s)s.nearby[1].v.hp=34 end},
    {'immediate deny',function(s)s.friendly={s.unit{team=2,x=-130,y=-120,hp=31}} end},
    {'visible projectile creates a last hit',function(s)
        s.nearby[1].v.hp=131
        s.nearby[1].v.projectiles={{is_attack=true,caster=s.unit{team=2,damage=100,tower=true},location={x=65,y=0}}}
    end},
    {'visible enemy tower projectile creates an urgent deny',function(s)
        s.friendly={s.unit{team=2,x=-130,y=-120,hp=131,projectiles={
            {is_attack=true,caster=s.unit{team=3,damage=100,tower=true},location={x=-136,y=-128}}}}}
    end},
    {'queued command',function(s)s.bot.v.queued=1 end},
    {'casting',function(s)s.bot.v.casting=true end},
    {'channel',function(s)s.bot.v.channel=true end},
    {'root',function(s)s.bot.v.rooted=true end},
    {'after 10 min',function(s)s.clock=600 end},
    {'side lane',function(s)s.bot.v.lane=3 end},
    {'mid rotation away from lane',function(s)s.env.GetAmountAlongLane=function()return {distance=1100} end end},
    {'unavailable lane geometry',function(s)s.env.GetAmountAlongLane=function()return nil end end},
    {'other mid hero',function(s)s.bot.v.name='npc_dota_hero_dragon_knight' end},
    {'native chase',function(s)s.bot.v.mode=2 end},
    {'already moving',function(s)s.bot.v.action=2 end},
    {'no passable route',function(s)s.env.IsLocationPassable=function()return false end end},
}
for _,c in ipairs(cases) do
    test(c[1],function()local s=scene();c[2](s);noExit(s) end)
end
test('same-frame handoff rechecks the windup, field, target, last hit and action lock',function()
    for _,change in ipairs({
        function(s)s.bot.v.cycle=.05 end,
        function(s)s.bot.v.modifiers={} end,
        function(s)s.bot.v.attackTarget=s.nearby[1] end,
        function(s)s.enemy.v.hp=32 end,
        function(s)s.nearby[1].v.hp=35 end,
        function(s)s.bot.v.queued=1 end,
        function(s)s.enemy.v.hidden=true;s.enemy.GetHealth=function()error('fog health')end end,
    }) do
        local s=scene()
        assert(s.roam.GetDesire()==1.10)
        change(s)
        s.roam.Think()
        assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
    end
end)
test('handoff does not redirect or renew a soft step',function()
    for _,change in ipairs({
        function(s)s.clock=s.bot.publicLaneRetreat.deadline end,
        function(s)s.bot.v.modifiers={} end,
        function(s)s.nearby[1].v.hp=35 end,
        function(s)s.env.IsLocationPassable=function()return false end end,
    }) do
        local s=scene()
        assert(s.roam.GetDesire()==1.10);s.roam.Think()
        s.clock,s.bot.v.mode,s.bot.v.action=344.8,16,2
        change(s);noExit(s)
        assert(#s.movements()==1 and not s.bot.publicLaneRetreat)
    end
end)
test('known lethal and unknown field retain legacy emergency priority',function()
    for _,unknown in ipairs({true,false}) do
        local s=scene()
        if unknown then s.enemies={} else s.bot.v.hp=180 end
        local fatal,r=s.j.ShouldDisengageLane(s.bot)
        assert(fatal and not r.laneExit and s.roam.GetDesire()==1.25)
        s.roam.Think()
        assert(#s.movements()==1 and s.bot.publicLaneFieldExit and not s.bot.publicLaneRetreat)
    end
end)
for _,e in ipairs(errors)do print(e) end
print('Sniper mid field retreat: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'Sniper mid field retreat regression')
