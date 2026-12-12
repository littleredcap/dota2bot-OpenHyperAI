-- R373, tick 10686-10690. A flagbearer went from 103 to 36 HP at
-- 208.667 while the carry was closing on an allied ranged creep. Test
-- selection, a fresh observation and the actual single Roam writer.
local scene=dofile('tests/baseline/fixture.lua')
local passed,errors=0,{}
local function test(name,run)
    local ok,err=pcall(run)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err) end
end
local function setup(support)
    local s=scene()
    s.clock,s.game=208.6,365.6
    local b,e=s.bot.v,s.env
    e.LANE_TOP,e.LANE_MID,e.LANE_BOT=1,2,3
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT,e.BOT_MODE_TEAM_ROAM,e.BOT_MODE_EVASIVE_MANEUVERS=2,4,16,17
    e.ACTIVITY_ATTACK,e.ACTIVITY_ATTACK2=1503,1504
    e.BOT_ACTION_TYPE_ATTACK,e.BOT_ACTION_TYPE_NONE,e.BOT_ACTION_TYPE_MOVE_TO=4,0,2
    b.x,b.y,b.hp,b.maxhp,b.mana,b.mode,b.action,b.activity=6514,-3423,747,880,108,16,4,1502
    b.lane,b.fountain,b.level,b.range,b.point,b.speed,b.interval=3,12450,3,150,.56,1.23,1.44
    b.damage,b.move,b.last=76,310,349.30
    if support then
        b.name,b.range,b.point,b.attribute,b.projectileSpeed='npc_dota_hero_shadow_shaman',400,.3,2,900
    end
    function s.bot:GetNetWorth()return 1700 end
    function s.bot:GetActiveModeDesire()return .75 end
    function s.bot:WasRecentlyDamagedByTower()return false end
    s.j.GetDistanceFromEnemyFountain=function()return 9000 end
    s.x.GetEnemyCourier=function()return nil end
    s.risk={damage=373.4,heroDamage=373.4,disengage=false,fieldPresent=false,unsafe=false}
    s.j.GetVisibleThreatBudget=function()return s.risk end
    s.d=s.unit{team=2,pid=-1,name='npc_dota_creep_goodguys_ranged',x=6432,y=-3181,hp=46,maxhp=300}
    s.f=s.unit{team=3,pid=-1,name='npc_dota_creep_badguys_flagbearer',x=6523,y=-3176,hp=103,maxhp=550,regen=3.5,multiplier=8/9}
    s.wl=s.unit{team=3,hero=true,pid=9,name='npc_dota_hero_warlock',x=6418,y=-2801,hp=699,maxhp=760,level=3,range=600}
    s.friendly,s.nearby={s.d},{}
    -- A retained deny is given. Its initial score and the precise client
    -- observation at 208.733 are not exposed by the demo.
    assert(s.roam.GetDesire()>0 and s.bot:GetTarget()==s.d,'deny not selected')
    s.enemies,s.nearby={s.wl},{s.f}
    s.clock,s.game=208.733,365.733
    b.x,b.y=6497.4375,-3374.40625
    s.d.v.hp,s.f.v.hp=102,36
    function s:expect(target)
        self.roam.Think()
        local count=0
        for _,entry in ipairs(self.actions)do
            if entry[1]=='attack' then
                count=count+1
                assert(entry[2]==target and entry[3],'wrong attack '..entry[2]:GetUnitName())
            else assert(entry[1]=='target','unrelated action')end
        end
        assert(count==(target and 1 or 0),'unexpected orders '..count)
        if target then assert(self.bot:GetTarget()==target) end
    end
    return s
end
test('R373 current time, before the observed windup',function()
    local s=setup()
    local t=s.j.GetAttackProDelayTime(s.bot,s.f)
    assert(t>.45 and s.clock+t<209.467)
    s:expect(s.f)
end)
test('208.667 still less walking than the former deny',function()
    local s=setup();s.clock=208.667;s.bot.v.x,s.bot.v.y=6507,-3404
    s:expect(s.f)
end)
test('same urgency after entering normal melee reach',function()
    local s=setup();s.clock=208.8;s.bot.v.x,s.bot.v.y=6488,-3345
    s:expect(s.f)
end)
test('a priority flag can outrank a potentially successful ordinary deny',function()
    local s=setup();s.d.v.hp=40
    s:expect(s.f)
end)
test('original windup is owned by the engine',function()
    local s=setup();s.bot.v.activity=1503;s.bot.v.cycle=.14
    s:expect(nil)
end)
test('second attack animation is protected too',function()
    local s=setup();s.bot.v.activity=1504;s.bot.v.cycle=.08
    s:expect(nil)
end)
test('queued skill is preserved',function()
    local s=setup();s.bot.v.queued=1
    s:expect(nil)
end)
test('new target stays owned by its selector',function()
    local s=setup();s.bot:SetTarget(s.wl)
    s:expect(nil)
end)
for _,row in ipairs({
    {'enemy flag not yet killable',function(s)s.f.v.hp=103 end},
    {'deny on another flag',function(s)s.d.v.name='npc_dota_creep_goodguys_flagbearer' end},
    {'uncontested',function(s)s.enemies={} end},
    {'out of enemy reach',function(s)s.wl.v.x=5600 end},
    {'no visible enemy',function(s)s.wl.v.hidden=true;s.wl.GetLocation=function()error('fog')end end},
    {'stunned opponent',function(s)s.wl.v.stunned=true end},
    {'ordinary enemy creep',function(s)s.f.v.name='npc_dota_creep_badguys_melee' end},
    {'claimed by ally',function(s)s.allies={s.unit{hero=true,team=2,target=s.f}}end},
    {'allied projectile',function(s)s.f.v.projectiles={{is_attack=true,caster=s.unit{team=2,hero=true,damage=10},location={x=6520,y=-3176}}}end},
    {'attack already tracking deny',function(s)s.bot.v.attackTarget=s.d end},
    {'controlled creep',function(s)s.f.v.pid=6 end},
    {'no longer visible',function(s)s.f.v.hidden=true;s.f.GetLocation=function()error('fog')end end},
    {'out of range this frame',function(s)s.f.v.y=-2900 end},
    {'no new direction',function(s)s.f.v.x=6688;s.f.v.y=-3374 end},
    {'no added walk',function(s)s.d.v.y=-3290 end},
    {'immediate lethal tower arrow',function(s)s.f.v.projectiles={{is_attack=true,caster=s.unit{team=2,tower=true,damage=90},location={x=6520,y=-3176}}}end},
    {'unsafe',function(s)s.risk.unsafe=true end},
    {'attack unavailable',function(s)s.bot.v.last=s.game end},
    {'low reserve',function(s)s.risk.damage=620 end},
    {'tower reach',function(s)s.towers={s.unit{tower=true,building=true,team=3,x=6500,y=-2600,range=700}}end},
    {'mid lane',function(s)s.bot.v.lane=2 end},
    {'ten minutes',function(s)s.clock=600 end},
    {'recent low health',function(s)s.bot.v.hp=400;s.bot.v.recentDamage=true;s.risk.damage=90 end},
    {'human team',function(s)s.x.HasHumanAlly=function()return true end end},
})do test(row[1],function()local s=setup();row[2](s);s:expect(s.d)end)end
test('support already in range',function()
    local s=setup(true);s:expect(s.f)
end)
test('support need not leave its current range',function()
    local s=setup(true);s.bot.v.y=-3590;s:expect(s.d)
end)
local function swing()
    local s=setup()
    s.nearby={s.f}
    local a=s.unit{pid=-1,team=2,name='npc_dota_creep_goodguys_flagbearer',x=6517,y=-3210,
        activity=1503,attackTarget=s.f,damage=27,cycle=.25,point=.467,interval=1,last=s.game-.6}
    s.friendly={a}
    function s:incoming()
        return self.j.GetCreepAttackActivityWillRealDamage(s.f,.38)
    end
    return s,a.v
end
test('a visible flag swing uses the melee damage model',function()
    local s=swing()
    assert(s:incoming()==24)
end)
test('prospective flag hit opens a one-hit window',function()
    local s=swing();s.f.v.hp=81
    local hit=s.j.GetLaneTowerLastHit(s.bot,s.f,76,.38)
    assert(hit and hit.canLastHit)
end)
test('prospective flag hit can close a window before own impact',function()
    local s=swing();s.f.v.hp=17
    s:expect(s.d)
end)
for _,item in ipairs({
    {'no vision',function(s,v)v.hidden=true end},
    {'backswing',function(s,v)v.cycle=.53 end},
    {'released',function(s,v)v.last=s.game-.09 end},
    {'different target',function(s,v)v.attackTarget=s.d end},
    {'controlled flag',function(s,v)v.pid=8 end},
    {'a hero target',function(s,v)s.f.v.hero=true end},
    {'outside the pilot',function(s,v)s.bot.v.lane=2 end},
    {'disarmed',function(s,v)v.disarmed=true end},
    {'already dead',function(s,v)v.dead=true end},
    {'stunned',function(s,v)v.stunned=true end},
    {'no attack yet',function(s,v)v.activity=1502 end}
})do test('forecast skips '..item[1],function()
    local s,v=swing()
    item[2](s,v)
    assert(s:incoming()==0)
end)end
print(string.format('Flag and deny switch: %d passed, %d failed',passed,#errors))
for _,msg in ipairs(errors)do print(msg)end
assert(#errors==0)
