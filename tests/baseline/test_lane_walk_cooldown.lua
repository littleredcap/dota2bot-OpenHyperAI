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
print(string.format('Lane walk cooldown: %d passed, %d failed',count,#errors))
if #errors>0 then error(table.concat(errors,'\n'))end
