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

    {'mid rotation away from lane',function(s)s.env.GetAmountAlongLane=function()return {distance=1100} end end},
    {'unavailable lane geometry',function(s)s.env.GetAmountAlongLane=function()return nil end end},
    {'other mid hero',function(s)s.bot.v.name='npc_dota_hero_dragon_knight' end},
    {'native chase',function(s)s.bot.v.mode=2 end},
    {'already moving',function(s)s.bot.v.action=2 end},
    {'no passable route',function(s)s.env.IsLocationPassable=function()return false end end},
}
test('synthetic side lane uses common safety rather than the mid field controller',function()
 local s=scene();s.bot.v.lane=3
 local urgent,r=s.j.ShouldDisengageLane(s.bot)
 assert(not urgent and r.laneExit and r.laneExit.sideSafety and not r.laneExit.midField)
 assert(s.roam.GetDesire()==1.1 and #s.actions==0)
 s.bot.v.mode=16;s.roam.Think()
 assert(#s.movements()==1 and s.bot.publicLaneRetreat.sideSafety)
end)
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
-- R361 9:43.233, after a 9:42.900 shot at DK. Enemy damage is
-- reconstructed to match the observed 649 budget, not per-hero estimates.
-- Nearby hits and attack targets are varied separately below.
local function group()
    local s=scene()
    s.clock,s.game=583.233,733.96634
    local b=s.bot.v
    b.hp,b.maxhp,b.x,b.y,b.last,b.cycle=670,960,-326,-67,733.63334,.30
    function s.bot:GetActualIncomingDamage(value,kind)
        return kind==2 and math.floor(value*7/10) or value
    end
    s.enemy.v.x,s.enemy.v.y,s.enemy.v.damage=378,225,100
    s.dk=s.unit{hero=true,team=3,pid=6,name='npc_dota_hero_dragon_knight',
        hp=1000,maxhp=1220,x=6,y=172,range=150,damage=80,point=.20,interval=1.10}
    s.wl=s.unit{hero=true,team=3,pid=9,name='npc_dota_hero_warlock',
        hp=880,maxhp=880,x=241,y=296,range=600,damage=42,point=.20,interval=1.10,attackTarget=s.bot}
    s.dk.GetAbilityByName=function()return nil end;s.wl.GetAbilityByName=s.dk.GetAbilityByName
    s.attackers={};s.enemies={s.dk,s.enemy,s.wl};b.attackTarget=s.dk
    s.hits={[s.dk]=580,[s.enemy]=582.667,[s.wl]=582.567}
    function s.bot:WasRecentlyDamagedByHero(enemy,seconds)
        assert(enemy:CanBeSeen(),'fogged damage query')
        local last=s.hits[enemy]
        return last and last<=s.clock and s.clock-last<=seconds or false
    end
    return s
end
test('R361 a different recent attacker still matters between shots',function()
    local s=group()
    local lethal,r=s.j.ShouldDisengageLane(s.bot)
    assert(not lethal and r.damage==649 and r.fieldDamage==63,'reconstructed budget '..r.damage)
    assert(r.laneExit and r.laneExit.reason=='mid-field-crossfire','held the group trade')
    assert(s.roam.GetDesire()==1.10 and not s.bot.publicLaneRetreat)
    s.bot.v.mode=16;s.roam.Think()
    assert(#s.movements()==1 and s.bot.publicLaneRetreat and not s.bot.publicLaneFieldExit)
    local leg=s.bot.publicLaneRetreat
    s.clock=583.33;s.bot.v.action=2;s.bot.v.attackTarget=nil
    assert(s.roam.GetDesire()==1.10);s.roam.Think()
    assert(#s.movements()==1 and leg==s.bot.publicLaneRetreat)
    s.clock=leg.deadline;noExit(s)
    for _,call in ipairs(s.actions)do assert(call[1]~='clear' and call[1]~='attack')end
end)
test('one other confirmed source suffices, regardless of iteration order',function()
    for _,order in ipairs({1,2})do
        local s=group();s.hits[s.enemy]=nil
        if order==2 then s.enemies={s.wl,s.enemy,s.dk} end
        assert(s.roam.GetDesire()==1.10)
    end
end)
test('direct trade preserves its own reason',function()
    local s=group();s.hits[s.dk]=583.0
    local _,risk=s.j.ShouldDisengageLane(s.bot)
    assert(risk.laneExit.reason=='mid-field-trade')
end)
test('a fresh target wrapper can still match a current source',function()
    local s=group();s.bot.v.attackTarget=s.unit{hero=true,team=3,pid=6,name=s.dk.v.name,x=6,y=172,hp=1000}
    assert(s.roam.GetDesire()==1.10)
end)
local groupCases={
    {'only an unverified team-wide damage flag',function(s)s.hits={} end},
    {'old contact',function(s)s.hits={[s.wl]=581.2} end},
    {'target absent from current threats',function(s)s.dk.v.damage=0 end},
    {'only a bystander hit us',function(s)s.hits[s.enemy]=nil;s.wl.v.damage=0 end},
    {'other attacker switched to a creep',function(s)s.hits[s.enemy]=nil;s.wl.v.attackTarget=s.nearby[1] end},
    {'target visibly switched away',function(s)s.dk.v.attackTarget=s.nearby[1] end},
    {'same player is not independent',function(s)s.hits[s.enemy]=nil;s.wl.v.pid=6 end},
    {'missing identity',function(s)s.hits[s.enemy]=nil;s.wl.v.pid=-1 end},
    {'no pressure from fog',function(s)
        s.hits[s.enemy]=nil;s.wl.v.hidden=true;s.wl.GetAttackTarget=function()error('fog target')end
    end},
    {'winning after a normal shot',function(s)s.dk.v.hp=700 end},
    {'winning after a released shot',function(s)
        s.dk.v.projectiles={{is_attack=true,caster=s.unit{team=2,damage=320},location={x=6,y=172}}}
    end},
    {'enough health',function(s)s.bot.v.hp=940 end},
    {'no active field',function(s)s.bot.v.modifiers={} end},
    {'windup protected',function(s)s.bot.v.cycle=.05 end},
    {'ready last hit',function(s)s.nearby[1].v.hp=20 end},
    {'ready deny',function(s)s.friendly={s.unit{team=2,x=-300,y=-70,hp=20}}end},
    {'spell busy',function(s)s.bot.v.using=true end},
    {'already walking',function(s)s.bot.v.action=2 end},
    {'queue owned',function(s)s.bot.v.queued=1 end},
}
for _,case in ipairs(groupCases)do
    test('group: '..case[1],function()local s=group();case[2](s);noExit(s)end)
end
test('the handoff rechecks visibility, contact, target and action locks',function()
    for _,change in ipairs({
        function(s)s.wl.v.hidden=true end,function(s)s.hits={} end,
        function(s)s.bot.v.attackTarget=nil end,function(s)s.bot.v.cycle=.04 end,
        function(s)s.bot.v.channel=true end,function(s)s.nearby[1].v.hp=20 end,
    })do
        local s=group();s.hits[s.enemy]=nil
        assert(s.roam.GetDesire()==1.10);change(s);s.roam.Think()
        assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
    end
end)
-- R393 3:33 has a mid-field-trade candidate but no soft move before the
-- later emergency. Exact callback order was not logged for this untimed
-- branch. These test permutations establish the static handoff defect.
local function pending393()
 local s=scene();s.env.BOT_ACTION_TYPE_IDLE,s.env.BOT_ACTION_TYPE_NONE=1,0
 assert(s.roam.GetDesire()==1.1 and #s.movements()==0)
 return s
end
local function switch393(s,action,dt)
 s.bot.v.mode,s.bot.v.action,s.bot.v.attackTarget=16,action,nil
 s.roam.OnStart();s.clock,s.game=s.clock+dt,s.game+dt
end
for _,action in ipairs({0,1,4})do
 test('R393 mid field transfers selected attack to cleared action '..action,function()
  local s=pending393();switch393(s,action,.133333);s.roam.Think()
  assert(#s.movements()==1 and s.bot.publicLaneRetreat and s.bot.publicLaneRetreat.midField)
 end)
end
test('R393 mid field extra bid cannot erase or renew selected target',function()
 local s=pending393();local at=s.clock;switch393(s,1,.05)
 assert(s.roam.GetDesire()==1.1);s.clock,s.game=s.clock+.083333,s.game+.083333
 assert(s.roam.GetDesire()==1.1)
 local pick=s.bot.publicLaneThreat.risk.laneExit
 assert(pick.pickedAt==at and pick.selectionHandoff.enteredAt==at)
 s.roam.Think();assert(#s.movements()==1 and pick.selectionHandoff.used)
end)
for _,case in ipairs({
 {'expired without admission',function(s)s.bot.v.mode,s.bot.v.action,s.bot.v.attackTarget=16,1,nil;s.clock=s.clock+.133333 end},
 {'new movement',function(s)s.bot.v.action=2 end},
 {'new queue',function(s)s.bot.v.queued=1 end},
 {'windup',function(s)s.bot.v.cycle=.04 end},
 {'casting',function(s)s.bot.v.casting=true end},
 {'lost field',function(s)s.bot.v.modifiers={} end},
 {'target hidden',function(s)s.enemy.v.hidden=true end},
 {'different attack target',function(s)s.bot.v.attackTarget=s.nearby[1] end},
 {'different raw target',function(s)s.bot.v.target=s.nearby[1] end},
 {'spare health',function(s)s.bot.v.hp=800 end},
 {'ready last hit',function(s)s.nearby[1].v.hp=20 end},
})do
 test('R393 mid field received intent protects '..case[1],function()
  local s=pending393()
  if case[1]~='expired without admission' then switch393(s,1,.133333) end
  case[2](s);s.roam.Think();assert(#s.movements()==0)
 end)
end
test('R393 no selected mid field intent cannot invent a cleared attack',function()
 local s=scene();s.env.BOT_ACTION_TYPE_IDLE,s.env.BOT_ACTION_TYPE_NONE=1,0;s.bot.v.mode,s.bot.v.action,s.bot.v.attackTarget=16,1,nil
 assert(s.roam.GetDesire()==0);s.roam.Think();assert(#s.movements()==0)
end)

for _,lock in ipairs({'queued','casting','channel'})do
 test('R393 mid field firstThink consumes failed '..lock..' handoff',function()
  local s=pending393();switch393(s,1,.133333);s.bot.v[lock]=lock=='queued' and 1 or true
  s.roam.Think();assert(#s.movements()==0)
  s.bot.v[lock]=lock=='queued' and 0 or false;s.clock=s.clock+.033333;s.roam.Think()
  assert(#s.movements()==0)
 end)
end
test('R393 received mid field target accepts a visible same-player wrapper',function()
 local s=pending393();switch393(s,1,.133333)
 local target=s.unit{hero=true,team=3,pid=5,name='npc_dota_hero_sniper',x=410,y=190,hp=440,maxhp=840}
 function s.bot:WasRecentlyDamagedByHero(enemy)return enemy==target end
 s.bot.v.attackTarget=target;s.roam.Think();assert(#s.movements()==1)
end)
-- 476.4 actual order and 476.6 position. Controlled visibility and
-- actions exercise both the known and missing field-caster cases.
local function edge(known)
 local s=scene();local b=s.bot.v;s.clock=476.4
 b.mode,b.action,b.x,b.y,b.hp,b.attackTarget=16,2,-1051,-818,292,nil
 s.attackers,s.nearby={},{}
 if known then b.hp=50 else s.enemies={} end
 s.j.GetLocationTowardDistanceLocation=function(_,goal,step)
  return {x=-1484,y=-1233}
 end
 assert(s.roam.GetDesire()==1.25);s.roam.Think()
 assert(#s.movements()==1 and s.bot.publicLaneFieldExit)
 b.modifiers={};b.x,b.y,b.hp=-1094,-859,293;s.clock=476.6
 return s
end
local function finishOnly(s)
 local emergency,r=s.j.ShouldDisengageLane(s.bot)
 assert(not emergency and not r.fieldPresent and r.laneExit and r.laneExit.fieldClearance,'lost clearance')
 assert(r.laneExit.destination==s.movements()[1] and s.roam.GetDesire()==1.10)
 s.roam.Think();assert(#s.movements()==1,'duplicate order')
end
for _,known in ipairs({true,false})do
 test('R415 clear edge preserves actual movement '..tostring(known),function()
  local s=edge(known);finishOnly(s)
  s.clock=477.2;s.bot.v.x,s.bot.v.y=-1210,-983;finishOnly(s)
  s.clock=478;s.bot.v.x,s.bot.v.y=-1450,-1198;noExit(s)
  assert(not s.bot.publicLaneFieldExit)
 end)
end
test('polling cannot renew the original field move',function()
 local s=edge(false);finishOnly(s)
 local deadline=s.bot.publicLaneFieldExit.deadline
 s.clock=deadline-.01;finishOnly(s);s.clock=deadline;noExit(s)
 assert(not s.bot.publicLaneFieldExit)
end)
test('new field contact supersedes clearance',function()
 local s=edge(false);finishOnly(s);s.clock=477
 s.bot.v.modifiers={modifier_sniper_shrapnel_slow=true}
 assert(s.roam.GetDesire()==1.25)
end)
test('never dispatched an emergency move',function()
 local s=scene();s.enemies={};assert(s.roam.GetDesire()==1.25)
 s.clock=s.clock+.1;s.bot.v.modifiers={};s.bot.v.mode,s.bot.v.action=16,2
 noExit(s);assert(not s.bot.publicLaneFieldExit)
end)
for _,case in ipairs({
 {'action replaced',function(s)s.bot.v.action=4 end},
 {'already attacking',function(s)s.bot.v.cycle=0 end},
 {'queued spell',function(s)s.bot.v.queued=1 end},
 {'channel',function(s)s.bot.v.channel=true end},
 {'rooted',function(s)s.bot.v.rooted=true end},
 {'left mode',function(s)s.bot.v.mode=1 end},
 {'clock reset',function(s)s.clock=476 end},
 {'destination blocked',function(s)s.env.IsLocationPassable=function()return false end end},
 {'ready creep',function(s)s.j.HasLaningCreepShot=function()return true end end},
 {'crossing enemy',function(s)s.enemy.v.x,s.enemy.v.y=-1250,-1040;s.enemies={s.enemy}end},
})do
 test('clearance revalidation releases on '..case[1],function()
  local s=edge(false);finishOnly(s);case[2](s);noExit(s)
  assert(not s.bot.publicLaneFieldExit and #s.movements()==1)
 end)
end
test('clearance does not follow the actor outside the opening window',function()
 local s=edge(false);s.clock=600;noExit(s)
 assert(not s.bot.publicLaneFieldExit)
end)
test('death discards clearance even between mode callbacks',function()
 local s=edge(false);s.bot.v.dead=true;s.j.ShouldDisengageLane(s.bot)
 assert(not s.bot.publicLaneFieldExit)
end)
test('a clear frame cannot latch into a different lane',function()
 local s=edge(false);s.bot.v.lane=3;s.enemies={};s.bot.v.recentDamage=false
 s.j.ShouldDisengageLane(s.bot);assert(not s.bot.publicLaneFieldExit)
end)
test('mid assignment does not retain an exit on a side rotation',function()
 local s=edge(false);s.env.GetAmountAlongLane=function()return {distance=1100} end
 noExit(s);assert(not s.bot.publicLaneFieldExit)
end)
-- R440 381.100 -> 382.167: already walking out, a 36 HP allied
-- ranged creep becomes deniable. Use the existing synthetic field geometry
-- and threat, exercise the actual selection and Think callbacks.
local function walking440()
    local s=scene()
    s.clock=381.1
    assert(s.roam.GetDesire()==1.1)
    s.bot.v.mode=16
    s.roam.Think()
    local leg=assert(s.bot.publicLaneRetreat)
    s.clock,s.game=382.167,s.game+1.067
    local b=s.bot.v
    b.action,b.attackTarget,b.x,b.hp=2,nil,leg.destination.x+305,270
    b.activity,b.cycle=1502,.6
    s.friendly={s.unit{team=2,x=b.x+345,y=b.y,hp=36,maxhp=300}}
    assert(s.j.HasLaningCreepShot(s.bot,.1,true),'missing control deny')
    return s,leg
end
for _,raw in ipairs({true,false})do
    test('R440 losing trade inside field keeps submitted walk over fresh deny '..tostring(raw),function()
        local s,leg=walking440()
        if raw then s.bot.v.target=s.friendly[1] end
        local untilAt=leg.deadline
        for i=1,2 do
            local emergency,r=s.j.ShouldDisengageLane(s.bot)
            assert(not emergency and r.laneExit and r.laneExit.reason=='finish-retreat-leg','deny broke exit')
            assert(r.laneExit.destination==leg.destination and s.roam.GetDesire()==1.1)
            local n=#s.actions
            s.roam.Think()
            assert(#s.actions==n and #s.movements()==1 and leg.deadline==untilAt)
            assert(s.bot.publicLaneRetreat==leg)
            s.clock=s.clock+.1
        end
    end)
end
for _,case in ipairs({
    {'actual last hit also ready',function(s)s.nearby[1].v.hp=31 end},
    {'R440 movement label with live swing',function(s)s.bot.v.activity=1503;s.bot.v.cycle=.01 end},
    {'channeling',function(s)s.bot.v.channel=true end},
    {'queued spell',function(s)s.bot.v.queued=1 end},
    {'started swing',function(s)s.bot.v.action=4;s.bot.v.activity=1503;s.bot.v.cycle=.01 end},
    {'arrived',function(s,leg)s.bot.v.x=leg.destination.x end},
    {'expired',function(s,leg)s.clock=leg.deadline end},
    {'left field',function(s)s.bot.v.modifiers={} end},
    {'recovered reserve',function(s)s.bot.v.hp=700 end},
    {'blocked route',function(s)s.env.IsLocationPassable=function()return false end end},
})do
    test('R440 release when '..case[1],function()
        local s,leg=walking440()
        case[2](s,leg)
        noExit(s)
        assert(not s.bot.publicLaneRetreat)
    end)
end
-- R471 564.033 and 566.033: still taking known field damage after the
-- visible hero disappeared. No inference about the enemy's current location.
local function fieldOnly(at,action,hp,maxhp,x,y)
    local s=scene()
    s.env.BOT_ACTION_TYPE_IDLE,s.env.BOT_ACTION_TYPE_NONE=1,0
    local b=s.bot.v
    s.clock,s.game=at,at+154.6
    b.hp,b.maxhp,b.x,b.y=hp,maxhp,x,y
    b.action,b.activity,b.attackTarget,b.target=action,action==2 and 1502 or 1500,nil,nil
    b.last=s.game-3
    s.enemies,s.nearby,s.attackers={},{},{}
    s.bot.publicGroundThreat={modifier_sniper_shrapnel_slow=30}
    function s.bot:GetActualIncomingDamage(dmg,kind)
        return kind==2 and math.floor(dmg*.7+.01) or dmg
    end
    return s
end
local function idle471()
    return fieldOnly(566.033,1,256,1120,-878,-798)
end
for _,row in ipairs({
    {564.033,2,307,1120,-887,-581}, {566.033,1,256,1120,-878,-798},
    {452.033,1,226,880,-929,-934}, {348.033,2,316,880,-231,-239},
}) do
    test('uncommitted field movement '..row[1],function()
        local s=fieldOnly(unpack(row))
        local emergency,r=s.j.ShouldDisengageLane(s.bot)
        assert(not emergency and r.fieldDamage==63 and r.heroDamage==0)
        assert(r.laneExit and r.laneExit.reason=='mid-field-exposure')
        assert(s.roam.GetDesire()==1.1 and not s.bot.publicLaneRetreat)
        switch393(s,1,.13)
        s.roam.Think()
        assert(#s.movements()==1 and s.bot.publicLaneRetreat.midField)
        local leg=s.bot.publicLaneRetreat
        s.clock,s.bot.v.action,s.bot.v.x=s.clock+.2,2,s.bot.v.x-60
        assert(s.roam.GetDesire()==1.1)
        s.roam.Think()
        assert(#s.movements()==1 and s.bot.publicLaneRetreat==leg)
        s.bot.v.modifiers={};s.clock=s.clock+.15
        -- R474: release immediately only if the clear frame restores reserve.
        if s.bot.v.hp<s.bot.v.maxhp*.30 then
            finishOnly(s)
            s.clock=leg.deadline
        end
        noExit(s)
    end)
end
for _,case in ipairs({
    {'reserve restored',function(s)s.bot.v.hp=399 end},
    {'no field',function(s)s.bot.v.modifiers={} end},
    {'raw target',function(s)s.bot.v.target=s.enemy end},
    {'attack target',function(s)s.bot.v.attackTarget=s.enemy end},
    {'new attack',function(s)s.bot.v.action=4 end},
    {'queued action',function(s)s.bot.v.queued=1 end},
    {'active spell',function(s)s.bot.v.casting=true end},
    {'channeling',function(s)s.bot.v.channel=true end},
    {'rooted',function(s)s.bot.v.rooted=true end},
    {'impassable',function(s)s.env.IsLocationPassable=function()return false end end},
    {'last hit',function(s)s.nearby={s.unit{team=3,x=-800,y=-790,hp=26}} end},
    {'deny',function(s)s.friendly={s.unit{team=2,x=-800,y=-790,hp=26}} end},
    {'lane no longer nearby',function(s)s.env.GetAmountAlongLane=function()return {distance=1200}end end},
    {'after laning',function(s)s.clock=600 end},
}) do
    test('exposure first Think protects '..case[1],function()
        local s=idle471()
        assert(s.roam.GetDesire()==1.1)
        switch393(s,0,.04)
        case[2](s)
        s.roam.Think()
        assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
    end)
end
test('exposure cannot take a new move after idle bid',function()
    local s=idle471()
    assert(s.roam.GetDesire()==1.1)
    switch393(s,2,.05);s.roam.Think()
    assert(#s.movements()==0)
end)
test('exposure rechecks an unchanged moving action at first Think',function()
    local s=idle471();s.bot.v.action=2
    assert(s.roam.GetDesire()==1.1)
    switch393(s,2,.05);s.roam.Think()
    assert(#s.movements()==1)
end)
test('non-lane action cannot invent a targetless exit',function()
    local s=idle471();s.bot.v.mode=16;noExit(s)
end)
test('moving with an active hero target remains native',function()
    local s=idle471();s.bot.v.target=s.enemy;s.bot.v.action=2;noExit(s)
end)
test('high reserve can move normally in a field',function()
    local s=idle471();s.bot.v.hp=399;noExit(s)
end)
test('targetless attack is not an idle action',function()
    local s=idle471();s.bot.v.action=4;noExit(s)
end)

-- R474 422.7/424.3. Recorded movement origins, HP and destinations.
-- Simulate removal of the slow during each issued move. No reads of
-- field center, spell lifetime or enemy position are needed.
local function ordinaryEdge(at,x,y,hp,tx,ty)
    local s=fieldOnly(at,2,hp,880,x,y)
    s.j.GetLocationTowardDistanceLocation=function() return {x=tx,y=ty} end
    assert(s.roam.GetDesire()==1.1)
    switch393(s,1,.033)
    s.roam.Think()
    local leg=assert(s.bot.publicLaneRetreat)
    assert(not s.bot.publicLaneFieldExit and #s.movements()==1)
    s.clock,s.game=s.clock+.5,s.game+.5
    local b=s.bot.v
    b.modifiers,b.x,b.y,b.action={},x-90,y-90,2
    return s,leg
end
for _,sample in ipairs({
    {422.7,-911,-636,216,-1343,-1053},
    {424.3,-903,-649,201,-1336,-1064},
})do
    test('R474 original step survives clear edge '..sample[1],function()
        local s,leg=ordinaryEdge(unpack(sample))
        local stop=leg.deadline
        finishOnly(s)
        s.clock=s.clock+.2
        finishOnly(s)
        assert(s.bot.publicLaneRetreat==leg and leg.deadline==stop and not s.bot.publicLaneFieldExit)
        s.clock=stop;noExit(s)
        assert(not s.bot.publicLaneRetreat)
    end)
end
local function cleared()
    return ordinaryEdge(422.7,-911,-636,216,-1343,-1053)
end
for _,case in ipairs({
    {'arrived',function(s,r)s.bot.v.x,s.bot.v.y=r.destination.x,r.destination.y end},
    {'new intent',function(s)s.bot.v.target=s.enemy end},
    {'attack lock',function(s)s.bot.v.attackTarget=s.enemy end},
    {'windup',function(s)s.bot.v.activity=1503;s.bot.v.cycle=.01 end},
    {'channel',function(s)s.bot.v.channel=true end},
    {'cast',function(s)s.bot.v.casting=true end},
    {'queue',function(s)s.bot.v.queued=1 end},
    {'ready last hit or deny',function(s)s.j.HasLaningCreepShot=function()return true end end},
    {'blocked route',function(s)s.env.IsLocationPassable=function()return false end end},
    {'mode lost',function(s)s.bot.v.mode=1 end},
    {'rotation',function(s)s.env.GetAmountAlongLane=function()return {distance=900}end end},
    {'displaced',function(s)s.bot.v.action=1 end},
    {'reserve recovered',function(s)s.bot.v.hp=600 end},
    {'end of opening',function(s)s.clock=600 end},
    {'clock reset',function(s)s.clock=0 end},
    {'rooted',function(s)s.bot.v.rooted=true end},
})do
    test('R474 clear edge frees '..case[1],function()
        local s,leg=cleared()
        case[2](s,leg);noExit(s)
        assert(not s.bot.publicLaneRetreat and not s.bot.publicLaneFieldExit and #s.movements()==1)
    end)
end
test('R474 unknown reentry yields to emergency',function()
    local s=cleared();finishOnly(s)
    s.clock=s.clock+.2
    s.bot.v.modifiers={modifier_sniper_shrapnel_slow=true}
    local emergency,r=s.j.ShouldDisengageLane(s.bot)
    assert(emergency and r.unknownField and not r.laneExit)
end)
test('R474 known reentry remains an ordinary step',function()
    local s,leg=cleared();finishOnly(s)
    s.enemies={s.enemy}
    s.enemy.v.attackTarget=nil
    s.clock=s.clock+.2
    s.bot.v.modifiers={modifier_sniper_shrapnel_slow=true}
    local emergency,r=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and r.laneExit and r.laneExit.destination==leg.destination)
    s.roam.Think();assert(#s.movements()==1)
end)
for _,e in ipairs(errors)do print(e) end
print('Sniper mid field retreat: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'Sniper mid field retreat regression')
