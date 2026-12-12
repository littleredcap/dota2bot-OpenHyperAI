-- R374 bottom. Actual tower projectile and observed damage totals.
-- Two synthetic spell-free sources reproduce the combined forecast.
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local passed,errors=0,{}
local function scene()
    local s=opening()
    s.clock=313.767
    local b=s.bot.v
    b.hp,b.maxhp,b.mode,b.recentDamage=685,990,1,true
    s.env.BOT_MODE_ATTACK,s.env.BOT_MODE_RETREAT=2,4
    s.env.BOT_ACTION_TYPE_ATTACK,s.env.BOT_ACTION_TYPE_NONE=4,0
    s.enemies={s.unit{team=3,hero=true,pid=6,x=442,range=150,damage=202,interval=4},
        s.unit{team=3,hero=true,pid=9,x=530,range=600,damage=166.6,interval=4}}
    function s:tower(x)
        return self.unit{team=3,building=true,tower=true,name="npc_dota_badguys_tower1_bot",
            x=x or 1183,range=700,damage=72,interval=4,move=0,pid=-1,attackTarget=self.bot}
    end
    s.t=s:tower()
    s.c=s.unit{pid=-1,team=3,x=330,range=500,damage=9,interval=4,name="npc_dota_creep_badguys_ranged"}
    function s:shots(...)
        b.projectiles={}
        for _,src in ipairs({...})do
            table.insert(b.projectiles,{is_attack=true,caster=src})
        end
    end
    s:shots(s.t)
    function s:check(expected,hero)
        local r=self.j.GetVisibleThreatBudget(self.bot,3,nil,true)
        assert(math.abs(r.damage-expected)<.001,('actual %.2f expected %.2f'):format(r.damage,expected))
        assert(math.abs(r.heroDamage-(hero or 368.6))<.001)
        return r
    end
    return s
end
local function test(name,run)
    local ok,reason=pcall(run,scene())
    if ok then passed=passed+1 else errors[#errors+1]=name..' '..tostring(reason)end
end
test('R374 only one tower shot remains after leaving scan',function(s)
    local r=s:check(440.6)
    assert(r.projectileDamage==72 and r.towerDamage==0 and math.abs(r.laneShotExtra-72)<.001)
end)
test('R374 313.4 lower forecast alone preserves reserve',function(s)
    s.bot.v.hp=683;s.enemies[1].v.damage=145
    s:check(383.6,311.6)
    assert(s.roam.GetDesire()==0 and #s.movements()==0)
end)
test('simultaneous independent ranged creep can change pre-swing exit',function(s)
    s.bot.v.hp=683;s.enemies[1].v.damage=145
    s:shots(s.c,s.t)
    assert(s.roam.GetDesire()==1.10)
    s.roam.Think()
    assert(#s.movements()==1)
    s:check(392.6,311.6)
end)
test('only a prior tower projectile',function(s)
    s.enemies={};s:check(72,0)
end)
test('current lock already pays for the shot',function(s)
    s.t.v.x=630;s.towers={s.t};s:check(440.6)
end)
test('a replacement wrapper for the same tower',function(s)
    s.t.v.x=630;s.towers={s:tower(630)};s:check(440.6)
end)
test('distinct towers must not mask one another',function(s)
    s.towers={s:tower(640)};s:check(512.6)
end)
test('two actual shots but one planned',function(s)
    s.t.v.x=630;s.towers={s.t};s:shots(s.t,s.t)
    s:check(512.6)
end)
test('one projectile repeated in the list counts once',function(s)
    local a=s.bot.v.projectiles;a[2]=a[1]
    assert(s:check(440.6).projectileDamage==72)
end)
test('retarget and loss of focus preserve launched damage',function(s)
    s.t.v.x=630;s.t.v.attackTarget=s.c;s.towers={s.t};s:check(440.6)
end)
test('creep plan already includes its ordinary arrow',function(s)
    s.c.v.attackTarget=s.bot;s.attackers={s.c};s:shots(s.c)
    local r=s:check(377.6);assert(r.minionDamage==9)
end)
test('creep outside plan with two independent heroes',function(s)
    s:shots(s.c);s:check(377.6)
end)
test('hero tracking attack already overlaps the plan',function(s)
    s:shots(s.t,s.enemies[1]);s:check(440.6)
end)
test('no tower contact',function(s)s:shots();s:check(368.6)end)
test('hostile tower with no shot and no lock',function(s)
    s:shots();s.t.v.x=600;s.t.v.attackTarget=nil;s.towers={s.t};s:check(368.6)
end)
test('no fog caster data',function(s)
    s.t.v.hidden=true
    function s.t:GetLocation()error('hidden tower')end
    function s.t:GetAttackDamage()error('hidden attack')end
    assert(s:check(368.6).unknownProjectile)
end)
test('allied shot',function(s)s.t.v.team=2;s:check(368.6)end)
test('ownerless attack',function(s)s.bot.v.projectiles[1].caster=nil;assert(s:check(368.6).unknownProjectile)end)
test('fit to actual physical mitigation',function(s)
    s.bot.v.multiplier=.8
    s:check(440.6*.8,368.6*.8)
end)
test('selection is read-only',function(s)
    local emer,r=s.j.ShouldDisengageLane(s.bot)
    assert(not emer and r.laneExit and #s.movements()==0)
end)
test('no pregame change',function(s)s.clock=-1;s:check(368.6)end)
test('ordinary midgame decision unchanged',function(s)s.clock=600;s:check(368.6)end)
test('non-lane budget unchanged',function(s)
    assert(math.abs(s.j.GetVisibleThreatBudget(s.bot,3).damage-368.6)<.001)
end)
for _,m in ipairs(errors)do io.stderr:write(m..'\n')end
print('Lane shot accounting: '..passed..' passed, '..#errors..' failed')
assert(#errors==0)
