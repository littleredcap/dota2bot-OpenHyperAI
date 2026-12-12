local fixture=dofile('tests/baseline/fixture.lua')
local count,errors=0,{}
local function test(name,f)
    local ok,err=pcall(f)
    if ok then count=count+1 else errors[#errors+1]=name..': '..tostring(err) end
end
local function scene()
    local s=fixture()
    s.clock=435.733; s.game=586.233
    s.env.LANE_TOP,s.env.LANE_MID,s.env.LANE_BOT=1,2,3
    s.env.ACTIVITY_ATTACK,s.env.ACTIVITY_ATTACK2=1503,1504
    s.env.BOT_MODE_EVASIVE_MANEUVERS=17
    local b=s.bot
    b.v.hero=true;b.v.lane=3;b.v.fountain=9000;b.v.x=173;b.v.level=4
    b.v.hp=586;b.v.maxhp=1010;b.v.range=150;b.v.point=.56;b.v.speed=1.25;b.v.interval=1.44
    b.v.last=576.333;b.v.damage=81;b.v.move=355
    local c=s.unit{team=3,x=0,hp=70,maxhp=550,regen=.5,pid=-1,name='npc_dota_creep_badguys_melee'}
    local tower=s.unit{team=2,x=633,tower=true,building=true,name='npc_dota_goodguys_tower1_bot',
        attackTarget=c,activity=0,range=700,damage=90,interval=.9/1.1,last=585.585,point=.6,speed=1.1,projectileSpeed=750}
    s.c,s.t=c,tower
    s.towers={tower};s.nearby={c}
    function s:project(distance)
        c.v.projectiles={{is_attack=true,caster=tower,location={x=distance,y=0}}}
    end
    function s:pick(damage)
        return self.x.GetNearbyLastHitCreep(false,true,damage or 80,850,b)
    end
    function s:support()
        b.v.name='npc_dota_hero_shadow_shaman';b.v.level=6;b.v.hp=675;b.v.maxhp=800
        b.v.x=742;b.v.range=400;b.v.point=.3;b.v.speed=1.28;b.v.projectileSpeed=900
        b.v.attribute=2;b.v.move=330;b.v.damage=90;b.v.last=583.933;b.v.interval=1.7/1.28
        c.v.hp=174;c.v.maxhp=300;c.v.name='npc_dota_creep_badguys_ranged'
    end
    function s:setPicker(useTower)
        self.j.ShouldDisengageLane=function()return false,nil end
        self.x.GetEnemyCourier=function()return nil end
        self.x.CarryFindTarget=function()if self.allow and not useTower then return c,1 end end
        self.x.ShouldAttackTowerCreep=function()if self.allow and useTower then return 1,c end;return 0,nil end
        self.allow=true
        assert(self.roam.GetDesire()>0 and b:GetTarget()==c)
        self.allow=false
    end
    function s:noOrders()
        for _,a in ipairs(self.actions)do assert(a[1]=='target','unexpected '..a[1])end
    end
    return s
end
test('R357 melee: a tower hit at .42 precedes our .448 and kills',function()
    local s=scene();s:project(315);assert(s:pick()==nil)
end)
test('R357 melee: same hit creates a real last hit window',function()
    local s=scene();s:project(315);s.c.v.hp=128;assert(s:pick()==s.c)
end)
test('true arrival after the swing does not invalidate a normal last hit',function()
    local s=scene();s:project(350);assert(s:pick()==s.c)
end)
test('retains an ordinary last hit away from towers',function()
    local s=scene();s.towers={};assert(s:pick()==s.c)
end)
test('does not assume another shot from tower aggro alone',function()
    local s=scene();s:support();s:project(147);assert(s:pick(88)==s.c)
end)
test('R357 support: in flight plus distinct windup disqualifies a late hit',function()
    local s=scene();s:support();s:project(147);s.t.v.activity=1503;s.t.v.cycle=.45
    assert(s:pick(88)==nil)
end)
test('a reliable windup alone can open a last hit',function()
    local s=scene();s:support();s.t.v.activity=1503;s.t.v.cycle=.45
    assert(s:pick(88)==s.c)
end)
test('windup after own arrival does not block a short hit',function()
    local s=scene();s.t.v.activity=1503;s.t.v.cycle=.45;assert(s:pick()==s.c)
end)
test('just released is not also a new windup',function()
    local s=scene();s:support();s:project(615);s.t.v.activity=1503;s.t.v.cycle=.45;s.t.v.last=s.game-.02
    assert(s:pick(88)==s.c)
end)
test('backswing never adds a second hit',function()
    local s=scene();s:support();s:project(147);s.t.v.activity=1503;s.t.v.cycle=.91
    assert(s:pick(88)==s.c)
end)
test('tower retarget invalidates prospective fire, not the launched shot',function()
    local s=scene();s:support();s:project(147);s.t.v.activity=1503;s.t.v.cycle=.45
    s.t.v.attackTarget=s.unit{};assert(s:pick(88)==s.c)
end)
test('fogged towers do not expose private state',function()
    local s=scene();s:project(315);s.t.v.hidden=true
    local function fog()error('fog getter')end
    s.t.GetAttackProjectileSpeed=fog;s.t.GetAttackTarget=fog;s.t.GetAttackDamage=fog
    assert(s:pick()==s.c)
end)
test('unavailable speed is not an instant impact',function()
    local s=scene();s:project(315);s.t.v.projectileSpeed=0;assert(s:pick()==s.c)
end)
test('a later live candidate is selected when the first is already lost',function()
    local s=scene();s:project(315)
    s.nearby[2]=s.unit{team=3,hp=40,x=42,pid=-1}
    assert(s:pick()==s.nearby[2])
end)
test('non-pilot hero keeps old projectile estimate',function()
    local s=scene();s:project(315);s.bot.v.name='npc_dota_hero_dragon_knight';assert(s:pick()==s.c)
end)
test('mid keeps old projectile estimate',function()
    local s=scene();s:project(315);s.bot.v.lane=2;assert(s:pick()==s.c)
end)
test('top pilot also receives the scoped estimate',function()
    local s=scene();s:project(315);s.bot.v.lane=1;assert(s:pick()==nil)
end)
test('not extended after lane time',function()
    local s=scene();s:project(315);s.clock=600;assert(s:pick()==s.c)
end)
test('no effect on owned summons or heroes',function()
    local s=scene();s:project(315);s.c.v.pid=6;assert(s:pick()==s.c)
    s.c.v.hero=true;s.c.v.pid=-1;assert(s:pick()==s.c)
end)
test('ordinary WillKillTarget and tower attack keep previous behavior',function()
    local s=scene();s:project(315);assert(s.j.WillKillTarget(s.c,80,1,.448))
    assert(s.j.GetTotalAttackWillRealDamage(s.c,.448)==0)
    s.c.v.name='npc_dota_badguys_tower1_bot';s.c.v.building=true;assert(s:pick()==s.c)
end)
test('R357 support switches the real sticky picker to a second available creep',function()
    local s=scene();s:support();s:project(147)
    s.j.ShouldDisengageLane=function()return false,nil end
    s.x.GetEnemyCourier=function()return nil end
    assert(s.roam.GetDesire()==1 and s.bot:GetTarget()==s.c)
    s.clock=s.clock+.2;s.game=s.game+.2
    s.c.v.hp=84;s.bot.v.x=680;s:project(610)
    local fresh=s.unit{team=3,hp=40,x=650,pid=-1}
    s.nearby[2]=fresh
    assert(s:pick(88)==fresh)
    assert(s.roam.GetDesire()>0 and s.bot:GetTarget()==fresh)
    s.roam.Think()
    local a=s.actions[#s.actions]
    assert(a[1]=='attack' and a[2]==fresh and a[3]==true)
end)
test('a swing is not a free pass for a fresh nonlethal candidate',function()
    local s=scene();s.c.v.hp=220;s.bot.v.attackTarget=s.c;s.bot.v.activity=1503;s.bot.v.cycle=.1
    assert(s:pick()==nil)
end)
test('allied center queries retain their original estimate',function()
    local s=scene();s:project(315)
    local ally=s.unit{team=2,x=173,hero=true,hp=560,name='npc_dota_hero_skeleton_king',
        level=4,lane=3,fountain=9000,point=.56,speed=1.25,interval=1.44}
    assert(s.x.GetNearbyLastHitCreep(true,true,80,850,ally)==s.c)
end)
test('a disarmed tower cannot add a prospective second attack',function()
    local s=scene();s:support();s:project(147);s.t.v.activity=1503;s.t.v.cycle=.45;s.t.v.disarmed=true
    assert(s:pick(88)==s.c)
end)
test('a stunned tower cannot add a prospective second attack',function()
    local s=scene();s:support();s:project(147);s.t.v.activity=1503;s.t.v.cycle=.45;s.t.v.stunned=true
    assert(s:pick(88)==s.c)
end)
test('physical mitigation and regen can save a creep from the tower',function()
    local s=scene();s:project(315);s.c.v.multiplier=.8;s.c.v.regen=8;assert(s:pick()==s.c)
end)
test('friendly denies retain their old estimate',function()
    local s=scene();s:project(315);s.c.v.team=2;s.t.v.team=3;s.friendly={s.c}
    assert(s.x.GetNearbyLastHitCreep(true,false,80,850,s.bot)==s.c)
end)
test('projectile only comes from visible current information',function()
    local s=scene();s:project(315);s.towers={};s.t.v.attackTarget=nil
    assert(s:pick()==nil)
end)
test('the ETA considers two distinct active projectiles from one tower',function()
    local s=scene();s:support();s:project(15)
    s.c.v.projectiles[2]={is_attack=true,caster=s.t,location={x=629,y=0}}
    assert(s:pick(88)==nil)
end)
for _,useTower in ipairs({false,true})do
    local label=useTower and 'tower preparation' or 'ordinary bid'
    test(label..' loses a stale claim before a repeat bid',function()
        local s=scene();s:setPicker(useTower);s:project(315)
        assert(s.roam.GetDesire()==0 and s.bot:GetTarget()==nil);s:noOrders()
    end)
    test(label..' rechecks after selection, before command',function()
        local s=scene();s:setPicker(useTower);s:project(315);s.roam.Think()
        assert(s.bot:GetTarget()==nil);s:noOrders()
    end)
    test(label..' preserves a newer target',function()
        local s=scene();s:setPicker(useTower);local other=s.unit{}
        s.bot:SetTarget(other);s:project(315);s.roam.Think()
        assert(s.bot:GetTarget()==other);s:noOrders()
    end)
    test(label..' preserves existing swing and does not restart it',function()
        local s=scene();s:setPicker(useTower);s:project(315)
        s.bot.v.attackTarget=s.c;s.bot.v.activity=1503;s.bot.v.cycle=.1
        s.roam.Think();assert(s.bot:GetTarget()==s.c);s:noOrders()
    end)
    test(label..' preserves a swing begun on a different creep',function()
        local s=scene();s:setPicker(useTower);s:project(315)
        s.bot.v.attackTarget=s.unit{team=3,pid=-1};s.bot.v.activity=1503;s.bot.v.cycle=.1
        s.roam.Think();s:noOrders()
    end)
    test(label..' preserves queued work',function()
        local s=scene();s:setPicker(useTower);s.bot.v.queued=1;s:project(315)
        s.roam.Think();s:noOrders()
    end)
    test(label..' preserves a normal successful command',function()
        local s=scene();s:setPicker(useTower);s.roam.Think()
        local a=s.actions[#s.actions];assert(a[1]=='attack'and a[2]==s.c and a[3]==true)
    end)
end
for _,e in ipairs(errors)do io.stderr:write(e..'\n')end
print('R357 tower forecast: '..count..' passed, '..#errors..' failed')
assert(#errors==0)
