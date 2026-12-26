local fixture=dofile("tests/baseline/fixture.lua")
local count,errors=0,{}
local function test(label,check)
    local s=fixture()
    s.clock=312.033;s.game=480
    s.env.LANE_TOP,s.env.LANE_MID,s.env.LANE_BOT=1,2,3
    local b=s.bot.v
    b.hero=true;b.lane=3;b.fountain=9000;b.x=275;b.level=5;b.hp=800;b.maxhp=1010
    b.range=150;b.point=.56;b.speed=1.25;b.interval=1.44;b.last=479.258;b.move=300
    local c=s.unit{team=3,x=0,hp=70,maxhp=550,regen=.5,pid=-1,name='npc_dota_creep_badguys_melee'}
    function s:eta()return self.j.GetAttackProDelayTime(self.bot,c)end
    function s:want(value)assert(math.abs(self:eta()-value)<0.00001,'ETA '..self:eta()..' expected '..value)end
    function s:shot(seconds)
        local tower=s.unit{team=2,x=633,tower=true,building=true,damage=90,projectileSpeed=750}
        c.v.projectiles={{is_attack=true,caster=tower,location={x=seconds*750,y=0}}}
        return self.j.GetLaneTowerLastHit(self.bot,c,80)
    end
    local ok,err=pcall(check,s,b,c)
    if ok then count=count+1 else errors[#errors+1]=label..': '..tostring(err) end
end
test('walk and cooldown overlap',function(s)s:want(.698)end)
test('approach ending during cooldown',function(s,b)b.x=230;s:want(.693)end)
test('same absolute ETA after reaching the creep',function(s,b)
    local first=s:eta();s.game=s.game+.25;b.x=200;s:want(first-.25)
end)
test('tower at .800 no longer kills before contact',function(s)assert(s:shot(.8).canLastHit)end)
test('tower at .600 still wins',function(s)assert(s:shot(.6).expires)end)
test('do not rely on a tower hit coming later',function(s,b,c)c.v.hp=136;assert(not s:shot(.8).canLastHit)end)
test('already in reach',function(s,b)b.x=150;s:want(.693)end)
test('no idle cooldown',function(s,b)b.last=470;s:want(.698)end)
test('unseen target',function(s,b,c)c.v.hidden=true;s:want(.943)end)
test('allied deny',function(s,b,c)c.v.team=2;s:want(.943)end)
test('summon',function(s,b,c)c.v.name='npc_dota_warlock_golem';s:want(.943)end)
test('other hero',function(s,b)b.name='npc_dota_hero_dragon_knight';s:want(.943)end)
test('middle',function(s,b)b.lane=2;s:want(.943)end)
test('after ten',function(s)s.clock=600;s:want(.943)end)
test('ranged flight follows the walk',function(s,b)
    b.name='npc_dota_hero_shadow_shaman';b.range=400;b.x=524.166666667;b.projectileSpeed=900;b.attribute=2
    s:want(.448+.25+368/900)
end)
-- R410 360.500 gives the actor and creep. The projectile is a
-- controlled input: the replay does not expose the Lua projectile list.
local function flight(label,change,expected)
    test(label,function(s,b,c)
        s.clock=360.5
        b.name='npc_dota_hero_shadow_shaman';b.range=400;b.x=554.983;b.projectileSpeed=900;b.attribute=2
        b.point=.3;b.speed=1.232;b.move=285;b.target=c;b.last=470
        s.env.ACTIVITY_ATTACK,s.env.ACTIVITY_ATTACK2=1503,1504
        c.v.hp=44;c.v.move=325;c.v.multiplier=.9
        local a=s.unit{hero=true,team=3,pid=6,projectileSpeed=1200,damage=58}
        local p={caster=a,location={x=120,y=0},is_attack=true}
        c.v.projectiles={p}
        change(b,c,a,p,s)
        local owner=b.target
        local issued=s.x.SubmitSelectedAttack(c,"selected")
        if expected=='release' then
            assert(not issued and b.target==(owner~=c and owner or nil),'still bidding')
        elseif expected=='locked' then
            assert(not issued and b.target==owner,'windup changed')
        else
            assert(issued and b.target==owner,'prematurely released')
        end
        for _,entry in ipairs(s.actions) do
            assert(entry[1]=='target' or (issued and entry[1]=='attack'),'extra action')
        end
    end)
end
flight('R410 visible lethal deny already in flight',function()end,'release')
flight('stale attack handle without windup',function(b,c)b.attackTarget=c end,'release')
flight('preserve newer owner',function(b,c,a)b.target=a end,'release')
flight('carry approaching same contested wave',function(b)
    b.name='npc_dota_hero_skeleton_king';b.range=150;b.point=.56;b.attribute=0
end,'release')
flight('real attack windup',function(b,c)b.activity=1503;b.attackTarget=c;b.cycle=.05 end,'locked')
flight('nearby swing instead of projectile',function(b,c,a)c.v.projectiles={};a.v.attackTarget=c end)
flight('projectile with no caster',function(b,c,a,p)p.caster=nil end)
flight('hidden source',function(b,c,a)a.v.hidden=true;a.GetAttackDamage=function()error('fog')end end)
flight('no location',function(b,c,a,p)p.location=nil end)
flight('non attack',function(b,c,a,p)p.is_attack=false end)
flight('illusion',function(b,c,a)a.v.illusion=true end)
flight('friendly source',function(b,c,a)a.v.team=2 end)
flight('non hero source',function(b,c,a)a.v.hero=false end)
flight('flight too late',function(b,c,a,p)p.location.x=340 end)
flight('creep can close first',function(b,c)b.point=.1;c.v.move=500 end)
flight('R409 258.733 near contact but a fresh swing loses',function(b,c,a,p)
    b.name='npc_dota_hero_skeleton_king';b.range=150;b.point=.56;b.speed=1.24;b.move=310;b.x=208.027
    c.v.hp=15;p.location.x=80
end,'release')
flight('R410 546.967 approaching second deny',function(b,c,a,p)
    b.name='npc_dota_hero_skeleton_king';b.range=150;b.point=.56;b.speed=1.27;b.move=355;b.x=358.846
    c.v.hp=41;p.location.x=40
end,'release')
flight('quick windup can still win near contact',function(b)b.x=458;b.point=.1 end)
flight('no attack speed proof near contact',function(b)b.x=458;b.speed=0 end)
flight('walking alone loses even with a short attack point',function(b)b.x=720;b.point=.08 end,'release')
flight('cannot overtake creep',function(b,c,a)a.v.projectileSpeed=325 end)
flight('at reach',function(b)b.x=450 end)
flight('large contact hull',function(b)b.boundRadius=140 end)
flight('not lethal through armor',function(b,c,a)a.v.damage=48 end)
flight('regen wins',function(b,c,a)a.v.damage=50;c.v.regen=10 end)
flight('do not add duplicate nonlethal projectiles',function(b,c,a,p)a.v.damage=30;c.v.projectiles[2]=p end)
flight('different lane',function(b)b.lane=2 end)
flight('outside opening',function(b,c,a,p,s)s.clock=600 end)
flight('non lane summon',function(b,c)c.v.pid=6 end)
flight('candidate already sees lethal flight',function(b,c,a,p,s)
    assert(not s.j.GetLaneTowerLastHit(s.bot,c,80).canLastHit)
end,'release')
print(string.format('Lane walk cooldown: %d passed, %d failed',count,#errors))
if #errors>0 then error(table.concat(errors,'\n'))end
