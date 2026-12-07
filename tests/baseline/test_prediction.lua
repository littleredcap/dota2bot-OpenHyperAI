local scene=dofile('tests/baseline/fixture.lua')
local n=0
local function check(v,why)n=n+1;assert(v,why)end
local function near(a,b)return math.abs(a-b)<.000001 end
do
    local s=scene();local creep=s.unit{x=150}
    check(near(s.j.GetAttackProDelayTime(s.bot,creep),.5),'melee attack point in range')
    creep.v.x=450
    check(near(s.j.GetAttackProDelayTime(s.bot,creep),.5+250/300),'out-of-range approach contributes to impact')
    creep.v.x=100;s.bot.v.attackTarget=creep;s.bot.v.activity=1503;s.bot.v.cycle=.2
    check(near(s.j.GetAttackProDelayTime(s.bot,creep),.27),'actual ongoing windup uses remaining animation')
end
do
    local s=scene();local c=s.unit{x=400}
    s.bot.v.range=600;s.bot.v.point=.3;s.bot.v.attribute=2
    check(near(s.j.GetAttackProDelayTime(s.bot,c),.3+341/900),'ranged projectile and intellect offset')
    s.bot.v.last=299.8
    check(near(s.j.GetAttackProDelayTime(s.bot,c),.3+1.2*.98+341/900),'attack cooldown participates in impact')
end
do
    local s=scene();local c=s.unit{hp=100,team=3}
    check(not s.j.WillKillTarget(c,99,1,.5),'do not promise a hit below health plus margin')
    check(s.j.WillKillTarget(c,102,1,.5),'actual lethal own hit')
    c.v.regen=10
    check(not s.j.WillKillTarget(c,102,1,.5),'regeneration during flight is included')
    c.v.regen=0
    local caster=s.unit{damage=50,projectileSpeed=1000}
    c.v.projectiles={{is_attack=true,caster=caster,location={x=10,y=0}}}
    check(s.j.WillKillTarget(c,60,1,.5),'a preceding allied projectile can prepare a collectible hit')
    caster.v.damage=110
    check(not s.j.WillKillTarget(c,60,1,.5),'a lethal preceding projectile removes the opportunity')
end
do
    local s=scene();s.bot.v.items={item_quelling_blade=0}
    check(s.x.GetAttackDamageToCreep(s.bot)==58,'melee quelling bonus')
    s.bot.v.range=600
    check(s.x.GetAttackDamageToCreep(s.bot)==54,'ranged quelling bonus')
    s.bot.v.items={item_bfury=0}
    check(s.x.GetAttackDamageToCreep(s.bot)==65,'reference battlefury damage source')
end
do
    local s=scene();local c=s.unit{hp=40,team=3};s.nearby={c}
    check(s.x.GetNearbyLastHitCreep(true,true,50,2400,s.bot)==c,'production picker consumes the real prediction')
    check(s.radiusReads[1]==1600,'native nearby API radius stays capped')
    for _,key in ipairs({'hidden','dead','immune','invulnerable'})do
        c.v[key]=true
        check(s.x.GetNearbyLastHitCreep(true,true,50,800,s.bot)==nil,'invalid target cannot become a collectible hit: '..key)
        c.v[key]=nil
    end
    c.v.hp=80
    check(s.x.GetNearbyLastHitCreep(true,true,50,800,s.bot)==nil,'do not attack a nonlethal candidate as a last hit')
end
print('PASS reference lane prediction '..n..' checks')
