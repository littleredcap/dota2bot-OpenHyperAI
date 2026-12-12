-- Public TP inputs only. These are independent-source counterexamples,
-- not an assertion that the R370 channel would have survived.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err) end
end
local function copy(v)local c={};for k,x in pairs(v) do c[k]=x end;return c end
local function setup()
    local s=fixture('sniper')
    s.bot.hp,s.bot.regen=99,0
    function s:hero(id,damage)
        local u=self.unit(200)
        u.GetPlayerID=function()return id end
        u.name='npc_dota_hero_sniper'
        u.range,u.damage=600,damage
        u.GetSecondsPerAttack=function()return 4 end
        u.IsDisarmed=function()return u.disarmed==true end
        self.nearby[#self.nearby+1]=u
        return u
    end
    function s:shot(u,x)
        return {caster=u,is_attack=true,location={x=x or 120,y=0}}
    end
    function s:channel(seconds)
        self.bot.modifiers=self.bot.modifiers or {}
        self.bot.modifiers.modifier_teleporting=true
        self.bot.modifierDurations={modifier_teleporting=seconds}
    end
    function s:decide()return self.j.GetTeleportDecision(self.bot)end
    s.a=s:hero(5,41);s.a.disarmed=true
    s.b=s:hero(6,64)
    s.p=s:shot(s.a)
    s.bot.projectiles={s.p}
    return s
end

test('a launched attack from a now disarmed source and a second ready hero both count',function()
    local s=setup();local d=s:decide()
    assert(d.risk.heroDamage==64 and d.risk.projectileDamage==41)
    assert(d.risk.damage==105 and d.state=='deny' and d.reason=='unsafe-start')
    assert(#s.actions==0)
end)
test('ongoing TP also uses the joint floor',function()
    local s=setup();s:channel(.8);local d=s:decide()
    assert(d.cancel and d.risk.damage==105 and d.reason=='unsafe-before-landing')
end)
test('only a stronger incoming budget replaces its own smaller forecast',function()
    local s=setup();s.b.damage=80;s.a.disarmed=false;s.a.damage=12
    local alias=copy(s.a);alias.damage=40;s.p.caster=alias
    local d=s:decide()
    assert(d.risk.heroDamage==92 and d.risk.projectileDamage==40 and d.risk.damage==120)
end)
test('the stronger same-source forecast is not added to its projectile',function()
    local s=setup();s.a.disarmed=false;s.bot.hp=106
    s.p.caster=copy(s.a);s.p.caster.damage=35
    local d=s:decide();assert(d.canStart and d.risk.damage==105)
end)
test('a real same-source spell plan also absorbs an ordinary shot',function()
    local s=setup();s.a.abilities={[0]=s.ability('dragon_knight_breathe_fire')}
    local d=s:decide()
    assert(d.risk.spellDamage>41 and d.risk.damage==d.risk.heroDamage)
end)
test('same-source attack wrapper refreshes do not renew or accumulate hits',function()
    local s=setup()
    for i=1,3 do
        s.clock=s.clock+.1;s.nearby[1]=copy(s.a);s.p.caster=copy(s.a)
        local d=s:decide();assert(d.risk.damage==105)
    end
    s.bot.projectiles={};assert(s:decide().canStart)
end)
test('the very same table is one projectile and one visible hero',function()
    local s=setup();s.bot.projectiles={s.p,s.p};s.nearby[3]=s.b
    local r=s:decide().risk
    assert(r.damage==105 and r.projectileDamage==41 and r.heroDamage==64)
end)
test('distinct reachable projectiles of one hero form a single source floor',function()
    local s=setup();s.a.disarmed=false;s.bot.projectiles={s.p,s:shot(copy(s.a),360)}
    local r=s:decide().risk
    assert(r.damage==146 and r.heroDamage==105 and r.projectileDamage==82)
end)
test('independent sources are order invariant even with identical hero names',function()
    local s=setup();local c=s:hero(8,23);c.disarmed=true
    s.bot.projectiles={s:shot(c),s.p};assert(s:decide().risk.damage==128)
    s.nearby={c,s.b,s.a};s.bot.projectiles={s.p,s:shot(c)}
    assert(s:decide().risk.damage==128)
end)
test('a projectile due after landing contributes nothing',function()
    local s=setup();s:channel(.5);s.p.location.x=1800
    local d=s:decide();assert(d.state=='hold' and d.risk.damage==64 and d.risk.projectileDamage==0)
end)
test('missing arrival information keeps only the old whole-projectile floor',function()
    local s=setup();s.p.location=nil
    assert(s:decide().risk.damage==64)
    s.p.location={x=120,y=0};s.a.GetAttackProjectileSpeed=function()return 0 end
    assert(s:decide().risk.damage==64)
    s.a.damage=120;assert(not s:decide().canStart)
end)
test('absent and ambiguous current primary identities cannot claim a new floor',function()
    local s=setup();s.nearby={s.b};assert(s:decide().risk.damage==64)
    s.nearby={s.b,s.a,copy(s.a)};assert(s:decide().risk.damage==64)
end)
test('a projectile-only stale primary alias cannot create a current match',function()
    local s=setup();s.bot.projectiles={};s:decide()
    s.nearby={s.b};s.bot.projectiles={s:shot(copy(s.a))}
    assert(s:decide().risk.damage==64)
end)
test('no hidden getter needed even when a projectile keeps the caster handle',function()
    local s=setup();s.a.visible=false
    for _,name in ipairs({'GetTeam','GetUnitName','GetMana','GetLocation','GetPlayerID','GetAttackDamage','GetAttackProjectileSpeed','IsHero'}) do
        s.a[name]=function()error('fog '..name)end
    end
    local d=s:decide();assert(not d.canStart and d.risk.unknownProjectile and d.risk.damage==64)
    s:channel(.8);assert(not s:decide().cancel)
end)
test('unknown, friendly and non-ordinary projectiles cannot claim an additional attack',function()
    local s=setup();s.p.caster=nil;assert(s:decide().risk.unknownProjectile)
    s.p.caster=s.bot;assert(s:decide().risk.damage==64)
    s.p.caster=s.a;s.p.ability=s.ability('sniper_shrapnel')
    assert(s:decide().risk.damage==64)
end)
test('creep shots do not stack onto their own focus budget',function()
    local s=setup();local c=s.unit(100);c.hero=false;c.damage=13;c.target=s.bot
    c.name='npc_dota_creep_badguys_ranged';c.GetPlayerID=function()return -1 end
    s.bot.GetNearbyCreeps=function()return {c} end
    s.bot.projectiles={s.p,s:shot(c)}
    local r=s:decide().risk
    assert(r.damage==131 and r.minionDamage==26 and r.projectileDamage==54)
end)
test('ordinary lane risk and recovery keep the preexisting budget',function()
    local s=setup()
    local r=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(r.damage==64 and r.recoveryBreakDamage==64 and not r.lethal)
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).damage==64)
end)
test('a protected forecast already including several attacks is never reduced',function()
    local s=setup();s.a.disarmed=false;s.a.GetSecondsPerAttack=function()return 1.078 end
    s.b.damage=0;local r=s:decide().risk
    assert(r.damage==123 and r.projectileDamage==41 and r.lethal)
end)
local function aim(s)
    local a=s.ability('sniper_assassinate')
    a.special={AbilityCastPoint=2,AbilityCastRange=3000,damage=200,projectile_speed=2500}
    a.phase=true;s.a.abilities={[0]=a};s.a.activeAbility=a;s.a.mana=0;s.a.abilityTarget=s.bot
    s.bot.modifiers={modifier_sniper_assassinate=true}
    return a
end
test('a same-source aiming phase and ordinary shot share one maximum',function()
    local s=setup();aim(s);s.bot.hp=180;s:channel(2.7)
    local d=s:decide()
    assert(d.risk.damage==264 and d.risk.aimedDamageOnlyLethal and not d.cancel)
end)
test('independent lethal damage without the aiming phase must still cancel',function()
    local s=setup();aim(s);s:channel(2.7)
    local d=s:decide();assert(d.risk.damage==264 and not d.risk.aimedDamageOnlyLethal and d.cancel)
end)
test('actual aimed flight replaces its phase exactly once',function()
    local s=setup();local a=aim(s);s.bot.hp=180;s:channel(2.7)
    s.bot.projectiles={s.p,{caster=copy(s.a),ability=a,location={x=90,y=0}}}
    local d=s:decide()
    assert(d.risk.aimedImpactDamage==nil and d.risk.damage==241 and not d.cancel)
end)

for _,e in ipairs(errors)do print('FAIL '..e)end
print(string.format('TP independent ordinary attacks: %d passed, %d failed',passed,#errors))
assert(#errors==0)
