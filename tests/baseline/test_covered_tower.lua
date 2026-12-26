-- R367 586.7. Positions and health from the replay, tower shots to
-- 11469632 at 584.867..590.600. Public visibility and action changes are
-- controlled inputs. Exercise the real lane pickers, Roam bid and Think.
local fixture=dofile('tests/baseline/fixture.lua')
local passed,errors=0,{}
local function test(name,fn)
    local ok,msg=pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(msg) end
end

local function scene(melee)
    local s=fixture()
    local e,b=s.env,s.bot
    e.LANE_TOP,e.LANE_MID,e.LANE_BOT=1,2,3
    e.ACTIVITY_IDLE,e.ACTIVITY_ATTACK,e.ACTIVITY_ATTACK2=1500,1503,1504
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT,e.BOT_MODE_TEAM_ROAM,e.BOT_MODE_EVASIVE_MANEUVERS=2,4,16,17
    e.BOT_ACTION_TYPE_IDLE,e.BOT_ACTION_TYPE_MOVE_TO,e.BOT_ACTION_TYPE_ATTACK=1,2,4
    e.DAMAGE_TYPE_MAGICAL=2
    e.IsLocationPassable=function()return true end
    -- The fixture uses plain coordinates in place of engine vector operators.
    function s.j.GetUnitTowardDistanceLocation(unit,target,distance)
        local from,to=unit:GetLocation(),target:GetLocation()
        local k=distance/e.GetUnitToUnitDistance(unit,target)
        return e.Vector(from.x+(to.x-from.x)*k,from.y+(to.y-from.y)*k,0)
    end
    s.clock,s.game=586.7,738.267
    b.v.name='npc_dota_hero_'..(melee and 'skeleton_king' or 'shadow_shaman')
    b.v.x,b.v.y=melee and 6490 or 6057,melee and -3241 or -3185
    b.v.hp,b.v.range,b.v.last=melee and 1070 or 880,melee and 150 or 400,melee and 728.30 or 732.23
    b.v.maxhp,b.v.fountain,b.v.level,b.v.lane=b.v.hp,12800,6,3
    b.v.action,b.v.activity,b.v.damage,b.v.move=1,1500,70,330
    function b:GetNetWorth()return 3200 end
    function b:GetActiveModeDesire()return self.v.mode==e.BOT_MODE_RETREAT and .9 or .369 end
    local function wave(team,x,y,hp,ranged)
        local name=team==2 and 'npc_dota_creep_goodguys_' or 'npc_dota_creep_badguys_'
        return s.unit{team=team,x=x,y=y,hp=hp,maxhp=ranged and 312 or 562,pid=-1,
            range=ranged and 500 or 100,name=name..(ranged and 'ranged' or 'melee')}
    end
    s.friendly={wave(2,6237,-2440,403),wave(2,6165,-2436,513),wave(2,6305,-2472,562),wave(2,6185,-2811,312,true)}
    s.nearby={wave(3,6608,-1727,562),wave(3,6569,-1593,562),wave(3,6522,-1435,562),wave(3,6467,-1261,312,true)}
    s.t=s.unit{team=3,x=6269,y=-2240,hp=1626,maxhp=1800,damage=90,range=700,interval=.82,
        tower=true,building=true,name='npc_dota_badguys_tower1_bot',attackTarget=s.friendly[1]}
    local function nearby(units,r)
        local list={}
        for _,u in ipairs(units)do
            if u:IsAlive() and u:CanBeSeen() and e.GetUnitToUnitDistance(b,u)<=r then list[#list+1]=u end
        end
        return list
    end
    function b:GetNearbyTowers(r,enemy)return enemy and nearby({s.t},r) or {}end
    function b:GetNearbyLaneCreeps(r,enemy)return nearby(enemy and s.nearby or s.friendly,r)end
    function b:GetNearbyHeroes(r,enemy)return nearby(enemy and s.enemies or s.allies,r)end
    function b:GetNearbyBarracks()return {}end
    e.GetAncient=function()return s.unit{team=3,x=7000,y=6700,building=true}end
    setfenv(assert(loadfile(e.GetScriptDirectory()..'/mode_team_roam_generic.lua')),e)()
    function s:tick(dt)
        self.clock,self.game=self.clock+dt,self.game+dt
    end
    function s:orders()
        local orders={}
        for _,v in ipairs(self.actions)do if v[1]~='target' then orders[#orders+1]=v end end
        return orders
    end
    function s:pick()
        local before=#self:orders()
        assert(e.GetDesire()>0 and b:GetTarget()==self.t,'missing tower bid')
        assert(#self:orders()==before,'selection submitted an action')
    end
    function s:hit(target)
        local n=#self:orders()
        e.Think()
        local orders=self:orders()
        local last=orders[n+1]
        assert(#orders==n+1 and last[1]=='attack' and last[2]==target and last[3]==true,'expected one attack')
    end
    function s:move()
        local n=#self:orders()
        e.Think()
        local orders=self:orders()
        local last=orders[n+1]
        assert(#orders==n+1 and last[1]=='move','expected one bounded approach')
        local step=e.GetUnitToLocationDistance(b,last[2])
        local remain=e.GetUnitToUnitDistance(b,self.t)-b:GetAttackRange()+25
        assert(math.abs(step-math.min(300,remain))<.01,'unexpected step length')
        assert(math.abs(e.GetUnitToLocationDistance(self.t,last[2])+step-e.GetUnitToUnitDistance(b,self.t))<.01)
        return last[2]
    end
    function s:advance()
        local dest=self:move()
        b.v.x,b.v.y=dest.x,dest.y
        b.v.action,b.v.activity,b.v.mode=2,1502,e.BOT_MODE_TEAM_ROAM
        self:tick(1)
    end
    function s:reach()
        self:pick();self:advance()
        assert(e.GetUnitToUnitDistance(b,self.t)>b:GetAttackRange())
        self:pick();self:advance()
        assert(math.abs(e.GetUnitToUnitDistance(b,self.t)-375)<.01)
        self:pick()
    end
    function s:resource(ally)
        local creep=wave(ally and 2 or 3,6100,-3000,15)
        table.insert(ally and self.friendly or self.nearby,1,creep)
        return creep
    end
    return s
end

test('R367 idle support moves 300 then to 375 from the tower and attacks once',function()
    local s=scene();s:reach();s:hit(s.t)
end)
test('existing nearby moving tower attack remains available',function()
    local s=scene()
    s.bot.v.x,s.bot.v.y,s.bot.v.activity,s.bot.v.action=6269,-2780,1502,2
    s:pick();s:hit(s.t)
end)
for _,ally in ipairs({false,true})do
    test(ally and 'deny takes priority' or 'last hit takes priority',function()
        local s=scene();local target=s:resource(ally)
        assert(s.env.GetDesire()>0 and s.bot:GetTarget()==target)
        s:hit(target)
    end)
end
test('three living lane creeps in tower range suffice',function()
    local s=scene();table.remove(s.friendly,4)
    s:pick();s:move()
end)
test('an approach after mode selection survives a new frame',function()
    local s=scene();s:pick();s:tick(.067)
    s.bot.v.mode=s.env.BOT_MODE_TEAM_ROAM
    s:move()
end)
test('a melee hero cannot borrow the remote ranged opportunity',function()
    local s=scene(true)
    assert(s.env.GetDesire()==0 and not s.bot:GetTarget())
    assert(#s:orders()==0)
end)
test('the original move to a nearby tower remains available to melee',function()
    local s=scene(true)
    s.bot.v.x,s.bot.v.y,s.bot.v.activity,s.bot.v.action=6269,-2530,1502,2
    s:pick();s:hit(s.t)
end)

local function defender(s)
    local enemy=s.unit{team=3,hero=true,pid=7,name='npc_dota_hero_warlock',range=600,
        x=6380,y=-2520,hp=900,maxhp=900,damage=50}
    s.enemies={enemy}
    return enemy
end
test('fog never exposes a defender',function()
    local s=scene();local enemy=defender(s);enemy.v.hidden=true
    function enemy:GetHealth()error('hidden enemy health')end
    function enemy:GetLocation()error('hidden enemy position')end
    function enemy:GetAbilityInSlot()error('hidden enemy spell')end
    s:pick();s:move()
end)
local blockers={
    {'middle lane',function(s)s.bot.v.lane=s.env.LANE_MID end},
    {'outside the lane window',function(s)s.clock=600 end},
    {'low health',function(s)s.bot.v.hp=180 end},
    {'two covering creeps',function(s)s.friendly[3],s.friendly[4]=nil,nil end},
    {'out of tower reach',function(s)s.friendly[3].v.y=-3000;s.friendly[4].v.y=-3000 end},
    {'two dead creeps',function(s)s.friendly[3].v.dead=true;s.friendly[4].v.dead=true end},
    {'owned summons',function(s)s.friendly[3].v.pid=4;s.friendly[4].v.pid=4 end},
    {'no active tower lock',function(s)s.t.v.attackTarget=nil end},
    {'tower focuses bot',function(s)s.t.v.attackTarget=s.bot end},
    {'tower focuses a hero',function(s)s.t.v.attackTarget=s.unit{hero=true,x=6200,y=-2450}end},
    {'dead tower target',function(s)s.friendly[1].v.dead=true end},
    {'hidden tower target',function(s)s.friendly[1].v.hidden=true end},
    {'tower in fog',function(s)s.t.v.hidden=true end},
    {'invulnerable tower',function(s)s.t.v.invulnerable=true end},
    {'dead tower',function(s)s.t.v.dead=true end},
    {'low remaining cover',function(s)for i=1,3 do s.friendly[i].v.hp=205 end end},
    {'unseen projectile source',function(s)s.bot.v.projectiles={{is_attack=true}}end},
    {'attack immune tower',function(s)s.t.v.immune=true end},
    {'live ability',function(s)function s.bot:GetCurrentActiveAbility()return {}end end},
    {'glyph',function(s)s.t.v.modifiers={modifier_fountain_glyph=true}end},
    {'backdoor',function(s)s.t.v.modifiers={modifier_backdoor_protection=true}end},
    {'visible defender',defender},
    {'tower projectile',function(s)s.bot.v.projectiles={{is_attack=true,caster=s.t}}end},
    {'recent hero hit',function(s)s.bot.v.recentDamage=true end},
    {'retreat',function(s)s.bot.v.mode=s.env.BOT_MODE_RETREAT end},
    {'queue',function(s)s.bot.v.queued=1 end},
    {'root',function(s)s.bot.v.rooted=true end},
    {'cast',function(s)s.bot.v.casting=true end},
    {'channel',function(s)s.bot.v.channel=true end},
    {'using ability',function(s)s.bot.v.using=true end},
    {'disarmed',function(s)s.bot.v.disarmed=true end},
    {'stunned',function(s)s.bot.v.stunned=true end},
    {'windup',function(s)
        s.bot.v.activity,s.bot.v.cycle=1503,.08
        s.bot.v.action,s.bot.v.attackTarget=4,s.nearby[1]
    end},
}
for _,row in ipairs(blockers)do
    test('selection skips '..row[1],function()
        local s=scene();row[2](s)
        local bid=s.env.GetDesire()
        assert(not (bid>0 and s.bot:GetTarget()==s.t),'unsafe tower bid')
        assert(#s:orders()==0)
    end)
    test('Think rechecks '..row[1],function()
        local s=scene();s:pick();s:tick(.067)
        row[2](s);s.env.Think()
        assert(#s:orders()==0,'stale bid produced an order')
    end)
end
for _,ally in ipairs({false,true})do
    test('a new '..(ally and 'deny' or 'last hit')..' wins the next bid',function()
        local s=scene();s:pick();s:advance()
        local c=s:resource(ally)
        assert(s.env.GetDesire()>0 and s.bot:GetTarget()==c)
        s:hit(c)
    end)
    test('an emerging '..(ally and 'deny' or 'last hit')..' prevents the next step at Think',function()
        local s=scene();s:pick();s:advance();s:pick()
        local c=s:resource(ally)
        s:tick(.033);s.env.Think()
        local orders=s:orders()
        assert(#orders==1 or (#orders==2 and orders[2][1]=='attack' and orders[2][2]==c))
    end)
end
test('a tower switching among living covering creeps keeps the option',function()
    local s=scene();s:pick();s:advance()
    s.friendly[1].v.dead=true;s.t.v.attackTarget=s.friendly[2]
    s:pick();s:move()
end)
test('no live tower lock can be borrowed from a hidden target',function()
    local s=scene();s:pick();s:tick(.067)
    local target=s.t.v.attackTarget
    target.v.hidden=true
    function target:GetLocation()error('hidden tower victim position')end
    function target:GetHealth()error('hidden tower victim health')end
    s.env.Think()
    assert(#s:orders()==0)
end)
test('losing cover as a second step starts prevents it',function()
    local s=scene();s:pick();s:advance();s:pick()
    s.friendly[1].v.dead=true;s.friendly[2].v.dead=true
    s.t.v.attackTarget=s.friendly[3]
    s:tick(.033);s.env.Think()
    assert(#s:orders()==1)
end)
test('a defender arriving in attack range prevents the shot',function()
    local s=scene();s:reach();defender(s);s:tick(.033)
    s.env.Think()
    assert(#s:orders()==2)
end)
test('tower aggro at contact prevents the shot',function()
    local s=scene();s:reach();s.t.v.attackTarget=s.bot;s:tick(.033)
    s.env.Think()
    assert(#s:orders()==2)
end)
test('mode end cannot dispatch a stale second step',function()
    local s=scene();s:pick();s:advance()
    s.env.OnEnd();s.env.Think()
    assert(not s.bot:GetTarget() and #s:orders()==1)
end)
test('a different target owner survives Think and OnEnd',function()
    local s=scene();s:pick();s:tick(.067)
    local other=s.nearby[1];s.bot.v.target=other
    s.env.Think();s.env.OnEnd()
    assert(s.bot:GetTarget()==other and #s:orders()==0)
end)
test('movement in progress is not issued twice',function()
    local s=scene();s:pick();s:move()
    local b=s.bot
    b.v.action,b.v.activity,b.v.mode=2,1502,s.env.BOT_MODE_TEAM_ROAM
    s:tick(.067);s.env.GetDesire();s.env.Think()
    assert(#s:orders()==1)
end)
test('windup does not restart an attack',function()
    local s=scene();s:reach();s:hit(s.t)
    s.bot.v.action,s.bot.v.activity=4,1502
    s:tick(.067);s.env.Think()
    s.bot.v.attackTarget,s.bot.v.activity,s.bot.v.cycle=s.t,1503,.1
    s:tick(.1);s.env.GetDesire();s.env.Think()
    assert(#s:orders()==3,'repeated or cancelled a committed attack')
end)
test('level two is too early for a new approach',function()
    local s=scene();s.bot.v.level=2
    assert(s.env.GetDesire()==0 and not s.bot:GetTarget())
end)
test('top lane can use the same bounded movement',function()
    local s=scene();s.bot.v.lane=s.env.LANE_TOP
    s:pick();s:move()
end)
test('a visible defender without a damage plan still blocks an offer',function()
    local s=scene();local unit=defender(s)
    unit.v.damage,unit.v.x=0,6810
    assert(s.env.GetDesire()==0 and s.bot.publicLaneThreat.risk.damage==0)
end)
test('a defender arriving between steps releases the tower in GetDesire',function()
    local s=scene();s:pick();s:advance();defender(s)
    assert(s.env.GetDesire()==0 and not s.bot:GetTarget())
    s.env.Think()
    assert(#s:orders()==1)
end)
test('a stationary step cannot renew its original deadline by repeated bids',function()
    local s=scene();s:pick();s:move()
    s.bot.v.action,s.bot.v.activity,s.bot.v.mode=2,1502,s.env.BOT_MODE_TEAM_ROAM
    for i=1,5 do
        s:tick(.8)
        if s.env.GetDesire()>0 then s.env.Think()end
    end
    assert(#s:orders()==1 and not s.bot:GetTarget())
end)
test('the first step does not interrupt a move owned elsewhere',function()
    local s=scene();s.bot.v.action,s.bot.v.activity=2,1502
    assert(s.env.GetDesire()==0 and not s.bot:GetTarget())
end)
for _,ally in ipairs({false,true})do
    local name=ally and 'deny' or 'last hit'
    local function incoming(s)
        local c=s:resource(ally)
        c.v.x,c.v.y=s.bot.v.x-600,s.bot.v.y
        return c
    end
    test('ordinary '..name..' at 600 wins the next selection',function()
        local s=scene();s:pick();s:advance()
        local c=incoming(s)
        assert(s.env.GetDesire()>0 and s.bot:GetTarget()==c)
        s:hit(c)
    end)
    test('ordinary '..name..' at 600 also prevents a conflicting move at Think',function()
        local s=scene();s:pick();s:advance();s:pick();s:tick(.033)
        local c=incoming(s)
        s.env.Think()
        local orders=s:orders()
        assert(#orders==1 or (#orders==2 and orders[2][1]=='attack' and orders[2][2]==c))
    end)
end
test('an impassable first waypoint cannot issue a move',function()
    local s=scene();s:pick()
    s.env.IsLocationPassable=function()return false end
    s.env.Think()
    assert(#s:orders()==0)
end)
test('an impassable second waypoint is rechecked',function()
    local s=scene();s:pick();s:advance();s:pick()
    s.env.IsLocationPassable=function()return false end
    s.env.Think()
    assert(#s:orders()==1)
end)
test('an unfulfilled walk yields early and cannot be nominated immediately again',function()
    local s=scene();s:pick();s:move()
    s.bot.v.mode,s.bot.v.action,s.bot.v.activity=s.env.BOT_MODE_TEAM_ROAM,2,1502
    s:tick(1.5)
    if s.env.GetDesire()>0 then s.env.Think()end
    assert(not s.bot:GetTarget() and #s:orders()==1,'blocked step retained')
    s.env.OnEnd()
    s.bot.v.mode,s.bot.v.action,s.bot.v.activity=s.env.BOT_MODE_LANING,1,1500
    s:tick(.067)
    assert(s.env.GetDesire()==0 and not s.bot:GetTarget(),'blocked step reacquired')
end)
local function closeScene()
    local s=scene()
    s.bot.v.x,s.bot.v.y,s.bot.v.activity,s.bot.v.action=6269,-2780,1502,2
    return s
end
local function incomingShot(s)
    s.bot.v.projectiles={{is_attack=true,caster=s.t,location=s.env.Vector(6269,-2500,0)}}
end
test('legacy nearby selection cannot spend high HP against an enemy tower lock',function()
    local s=closeScene();s.t.v.attackTarget=s.bot
    assert(s.env.GetDesire()==0 and s.bot:GetTarget()==nil)
end)
for _,pair in ipairs({{'legacy',closeScene},{'distant',scene}})do
    test(pair[1]..' tower order rechecks a new same-frame projectile',function()
        local s=pair[2]();s:pick();incomingShot(s);s.env.Think()
        assert(#s:orders()==0)
    end)
    test(pair[1]..' tower order rechecks a same-frame tower lock',function()
        local s=pair[2]();s:pick();s.t.v.attackTarget=s.bot;s.env.Think()
        assert(#s:orders()==0)
    end)
end
test('same-frame tower shot also blocks the final attack',function()
    local s=scene();s:reach();incomingShot(s);s.env.Think()
    assert(#s:orders()==2)
end)
test('the last 50 units of step two cannot trigger new orders before attack range',function()
    local s=scene();s:pick();s:advance();s:pick();s:move()
    local b=s.bot
    for i,distance in ipairs({422,412,402,392})do
        local loc=s.j.GetUnitTowardDistanceLocation(s.t,b,distance)
        b.v.x,b.v.y,b.v.activity,b.v.action=loc.x,loc.y,1502,2
        s:tick(i==1 and .75 or .033);s:pick()
        if distance>400 then
            s.env.Think()
            assert(#s:orders()==2,'reissued approach at '..distance)
        else
            s:hit(s.t)
        end
    end
end)
for _,ally in ipairs({false,true})do
    test('a visible creep projectile opens a '..(ally and 'deny' or 'last hit')..' before tower release',function()
        local s=scene();s:reach()
        local c=s:resource(ally)
        c.v.x,c.v.y,c.v.hp=s.bot.v.x+200,s.bot.v.y,145
        assert(not s.j.HasLaningCreepShot(s.bot,.1,true))
        local caster=ally and s.nearby[4] or s.friendly[4]
        caster.v.damage,caster.v.projectileSpeed=90,700
        c.v.projectiles={{is_attack=true,caster=caster,location=s.env.Vector(c.v.x+100,c.v.y,0)}}
        assert(s.j.HasLaningCreepShot(s.bot,.1,true),'visible shot should make the creep collectible')
        s.env.Think()
        local orders=s:orders()
        assert(#orders==2 or (#orders==3 and orders[3][1]=='attack' and orders[3][2]==c),'stole a creep hit')
    end)
end
test('the tower can report a second handle for a visible ordinary lane creep',function()
    local s=scene()
    local u=s.unit(s.friendly[1].v)
    s.t.v.attackTarget=u
    s:pick();s:move()
end)
test('an owned target cannot borrow cover from three other lane creeps',function()
    local s=scene();s.friendly[1].v.pid=3
    assert(s.env.GetDesire()==0 and not s.bot:GetTarget())
end)
test('an unobserved focus does not qualify even with three fresh creeps',function()
    local s=scene();s.friendly[1].v.hidden=true
    assert(s.env.GetDesire()==0 and not s.bot:GetTarget())
end)
test('a stationary nearby ranged hero uses the same cover check',function()
    local s=scene();s.bot.v.x,s.bot.v.y=6269,-2750
    s:pick();s:move()
end)
test('an idle ranged hero already in range can shoot without walking',function()
    local s=scene();s.bot.v.x,s.bot.v.y=6269,-2630
    s:pick();s:hit(s.t)
end)
test('no repeat after release in the same tick',function()
    local s=scene();s:reach();s:hit(s.t)
    s.env.GetDesire();s.env.Think()
    assert(#s:orders()==3)
end)
-- R420 525.333. Extra wave, tower focus and reach are controlled inputs.
local function reinforced()
    local s=scene(true)
    s.clock,s.game=525.333,680
    s.bot.v.x,s.bot.v.y,s.bot.v.last=6147,-3194,671
    s.friendly[1].v.hp,s.friendly[2].v.hp=424,245
    s.friendly[5]=s.unit{team=2,x=6240,y=-2750,hp=312,maxhp=312,pid=-1,range=500,
        name='npc_dota_creep_goodguys_ranged'}
    return s
end
test('R420 idle melee closes in three bounded steps under reinforced cover',function()
    local s=reinforced()
    for i=1,3 do
        s:pick();s:advance()
        if i==1 then table.remove(s.friendly) end
    end
    s:pick();s:hit(s.t)
    assert(#s:orders()==4)
end)
for name,change in pairs({
    duplicate=function(s)s.friendly[5]=s.friendly[4]end,
    weak=function(s)s.friendly[1].v.hp=80;s.friendly[3].v.hp=100 end,
    focus=function(s)s.t.v.attackTarget=s.bot end,
    defender=function(s)s.enemies={s.unit{team=3,hero=true,x=6147,y=-1830}}end,
    resource=function(s)s:resource(false)end,
})do
    test('melee approach yields to '..name,function()
        local s=reinforced();change(s)
        assert(s.env.GetDesire()==0 or s.bot:GetTarget()~=s.t)
    end)
end
local function submit()
    local s=scene();s:reach();s:hit(s.t)
    assert(not s.bot:GetTarget())
    s:tick(.067)
    return s
end
test('R420 retain through move acknowledgement, windup, release once',function()
    local s=submit()
    assert(s.env.GetDesire()>.8,'lost the first frame after submission')
    s.env.Think()
    s.bot.v.action,s.bot.v.activity,s.bot.v.attackTarget,s.bot.v.cycle=4,1503,s.t,.05
    s:tick(.21)
    assert(s.env.GetDesire()>.8);s.env.Think()
    s.bot.v.last=s.game;s:tick(.033)
    assert(s.env.GetDesire()==0)
    assert(#s:orders()==3)
end)
for name,change in pairs({
    timeout=function(s)s:tick(.15)end,
    focus=function(s)s.t.v.attackTarget=nil end,
    disarm=function(s)function s.bot:IsDisarmed()return true end end,
    cover=function(s)s.friendly[2]=nil;s.friendly[3]=nil end,
    ownership=function(s)s.bot.v.target=s.friendly[1]end,
    modeEnd=function(s)s.env.OnEnd()end,
    deadline=function(s)s.bot.v.action,s.bot.v.attackTarget=4,s.t;s:tick(.7)end,
})do
    test('no retained tower attack after '..name,function()
        local s=submit();change(s)
        assert(s.env.GetDesire()==0)
        if name=='ownership' then assert(s.bot:GetTarget()==s.friendly[1])end
        assert(#s:orders()==3)
    end)
end
test('observed attack cannot fall back to unconfirmed move',function()
    local s=submit()
    s.bot.v.action,s.bot.v.attackTarget=4,s.t
    assert(s.env.GetDesire()>.8)
    s:tick(.033);s.bot.v.action,s.bot.v.attackTarget=2,nil
    assert(s.env.GetDesire()==0)
end)
for _,ally in ipairs({false,true})do
    test('new creep shot before tower acknowledgement '..tostring(ally),function()
        local s=submit()
        local c=s:resource(ally)
        c.v.x,c.v.y=s.bot.v.x-120,s.bot.v.y
        assert(s.env.GetDesire()>0 and s.bot:GetTarget()==c)
        s:hit(c)
    end)
end
test('an urgent exit takes over the pending attack',function()
    local s=submit()
    function s.j.ShouldDisengageLane()return true,{}end
    function s.j.RequiresLaneRetreatRoute()return false end
    assert(s.env.GetDesire()>1)
    function s.j.ShouldDisengageLane()return false,{}end
    assert(s.env.GetDesire()==0)
end)
test('cooldown is bounded even with no release',function()
    local s=scene();s:reach();s.bot.v.last=s.game-.5;s:hit(s.t)
    s.bot.v.action,s.bot.v.attackTarget=4,s.t
    s:tick(.8);assert(s.env.GetDesire()>.8)
    s:tick(.63);assert(s.env.GetDesire()==0)
    assert(#s:orders()==3)
end)
-- R447: the client replay establishes stationary coordinates and deaths.
-- Visibility and a friendly attack lock are explicit fixture assumptions.
local function quiet(x,y)
    local s=scene(true)
    s.env.BOT_MODE_DESIRE_HIGH=.75
    s.clock,s.game=399,554.6
    local b=s.bot.v
    b.name,b.mode,b.lane,b.move,b.interval='npc_dota_hero_dragon_knight',1,1,355,1.3
    b.x,b.y,b.hp,b.maxhp,b.range=-6476,3832,800,980,150
    s.t.v.dead=true
    s.creep=s.nearby[1]
    s.creep.v.x,s.creep.v.y,s.creep.v.hp=x or -6185,y or 4825,155
    s.nearby={s.creep}
    local ally=s.friendly[1];ally.v.x,ally.v.y,ally.v.attackTarget=-6200,4440,s.creep
    s.friendly={ally}
    function s:bid()
        assert(self.env.GetDesire()==0,'early movement')
        self:tick(1.35)
        assert(self.env.GetDesire()==.75,'no idle bid')
        assert(#self:orders()==0 and not self.bot:GetTarget())
        self:tick(.033);self.bot.v.mode=16
    end
    return s
end
for _,row in ipairs({{-6185,4825},{-6168,4549}})do
    test('R447 moves inside existing scan '..row[1],function()
        local s=quiet(row[1],row[2]);s:bid();s.env.Think()
        local a=s:orders();assert(#a==1 and a[1][1]=='move')
        assert(s.env.GetUnitToLocationDistance(s.bot,a[1][2])<=462)
        assert(s.env.GetUnitToLocationDistance(s.creep,a[1][2])<=630)
        assert(not s.bot:GetTarget());s.env.Think();assert(#s:orders()==1)
        s.bot.v.x,s.bot.v.y,s.bot.v.mode=a[1][2].x,a[1][2].y,1
        s.creep.v.hp=24;s:tick(1.35)
        assert(s.env.GetDesire()>0 and s.bot:GetTarget()==s.creep,'original last hit missing')
        s:hit(s.creep)
    end)
end
for _,row in ipairs({
    {'fog',function(s)s.creep.v.hidden=true;s.creep.GetLocation=function()error('hidden location')end end},
    {'gone',function(s)s.creep.v.dead=true end},
    {'lost wave',function(s)s.friendly={}end},
    {'different creep',function(s)s.friendly[1].v.attackTarget=s.unit{team=3,x=-6190,y=4800,pid=-1}end},
    {'hostile tower',function(s)s.t.v.dead,s.t.v.x,s.t.v.y=false,-6200,5100 end},
    {'purchase route',function(s)s.bot.v.action=2 end},
    {'low HP',function(s)s.bot.v.hp=350 end},
    {'mid',function(s)s.bot.v.lane=2 end},
    {'blocked',function(s)s.env.IsLocationPassable=function()return false end end},
    {'root',function(s)s.bot.v.rooted=true end},
    {'queue',function(s)s.bot.v.queued=1 end},
    {'attack',function(s)s.bot.v.activity=1503 end},
    {'channel',function(s)s.bot.v.channel=true end},
    {'new order',function(s)s.bot.v.target=s.creep end},
    {'expiry',function(s)s:tick(1.4)end},
    {'shot in reach',function(s)s.creep.v.y,s.creep.v.x,s.creep.v.hp=3900,-6400,20 end},
    {'claimed',function(s)s.allies={s.unit{team=2,hero=true,pid=4,x=-6150,y=4250,target=s.creep}} end},
    {'out of scope',function(s)s.clock=600 end},
})do
    test('R447 recheck '..row[1],function()
        local s=quiet();s:bid();row[2](s);s.env.Think()
        assert(#s:orders()==0)
    end)
end
test('R447 no repeated command when the actor does not move',function()
    local s=quiet();s:bid();s.env.Think();s.env.OnEnd();s.bot.v.mode=1
    for i=1,5 do s:tick(.7);assert(s.env.GetDesire()==0) end
    assert(#s:orders()==1)
end)
test('R447 no bid on short idle',function()
    local s=quiet();assert(s.env.GetDesire()==0);s:tick(1.1);assert(s.env.GetDesire()==0)
end)
test('R447 no advance on moving native lane',function()
    local s=quiet();s.bot.v.action=2
    assert(s.env.GetDesire()==0);s:tick(1.4);assert(s.env.GetDesire()==0)
end)
test('R447 repeated bids cannot extend stale approach',function()
    local s=quiet();s:bid();s:tick(1);assert(s.env.GetDesire()==.75)
    s:tick(.4);s.env.Think();assert(#s:orders()==0)
end)
test('R447 idle crossing to another task never dispatches',function()
    local s=quiet();s:bid();s.bot.v.mode=2;s.env.Think();assert(#s:orders()==0)
end)
test('R447 hero arrival revokes safe wave',function()
    local s=quiet();s:bid()
    s.enemies={s.unit{team=3,hero=true,pid=8,name='npc_dota_hero_shadow_shaman',x=-6000,y=5150,hp=800,damage=30}}
    s.env.Think();assert(#s:orders()==0)
end)
test('R447 no assignment while current attack is already committed',function()
    local s=quiet();s:bid();s.bot.v.attackTarget=s.creep
    s.env.Think();assert(#s:orders()==0)
end)
for _,msg in ipairs(errors)do io.stderr:write('FAIL '..msg..'\n')end
print(string.format('Covered tower: %d passed, %d failed',passed,#errors))
assert(#errors==0,'covered tower regression')
