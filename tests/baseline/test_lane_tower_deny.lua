-- R358-inspired synthetic priority test. The replay does not expose the full decision frame.
local fixture=dofile('tests/baseline/fixture.lua')
local function scene()
    local s=fixture()
    s.clock=312.5;s.game=467.9
    s.env.LANE_TOP,s.env.LANE_MID,s.env.LANE_BOT=1,2,3
    s.env.ACTIVITY_ATTACK,s.env.ACTIVITY_ATTACK2=1503,1504
    s.env.BOT_MODE_ATTACK,s.env.BOT_MODE_RETREAT,s.env.BOT_MODE_TEAM_ROAM,s.env.BOT_MODE_EVASIVE_MANEUVERS=2,4,16,17
    local b=s.bot
    b.v.hero=true;b.v.lane=3;b.v.fountain=9000;b.v.x=0;b.v.level=5
    b.v.hp=869;b.v.maxhp=1010;b.v.range=150;b.v.point=.56;b.v.speed=1.25;b.v.interval=1.44
    b.v.last=s.game-4;b.v.damage=81;b.v.move=310;b.v.mode=16;b.v.action=4;b.v.activity=1502
    b.GetNetWorth=function()return 2300 end
    s.j.GetDistanceFromEnemyFountain=function()return 10000 end
    s.risk={heroDamage=45,damage=45,disengage=false,fieldPresent=false,unsafe=false}
    s.j.GetVisibleThreatBudget=function()return s.risk end
    b.GetActiveModeDesire=function()return .4 end
    b.WasRecentlyDamagedByTower=function()return false end
    s.x.GetEnemyCourier=function()return nil end
    s.d=s.unit{team=2,x=225,hp=26,maxhp=550,regen=.5,pid=-1,name='npc_dota_creep_goodguys_melee'}
    s.c=s.unit{team=3,x=150,hp=139,maxhp=550,regen=.5,pid=-1,name='npc_dota_creep_badguys_melee',multiplier=8/9}
    s.t=s.unit{team=2,hp=1600,maxhp=1800,x=700,tower=true,building=true,name='npc_dota_goodguys_tower1_bot',
        attackTarget=s.c,activity=0,range=700,damage=90,interval=.9/1.1,last=s.game-.4,point=.6,speed=1.1,projectileSpeed=750}
    s.towers={s.t}
    s.friendly={s.d}
    s.c.v.projectiles={{is_attack=true,caster=s.t,location={x=450,y=0}}}
    return s
end
local passed,failed=0,{}
local function test(label,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else failed[#failed+1]=label..': '..tostring(err) end
end
local function setup(support)
    local s=scene()
    if support then
        s.bot.v.name='npc_dota_hero_shadow_shaman'
        s.bot.v.range,s.bot.v.point,s.bot.v.attribute,s.bot.v.projectileSpeed=400,.3,2,900
        s.d.v.x=510;s.c.v.x=280
    end
    assert(s.roam.GetDesire()>0 and s.bot:GetTarget()==s.d,'initial deny not selected')
    s.game=s.game+.1;s.clock=s.clock+.1;s.nearby={s.c}
    assert(s.x.GetNearbyLastHitCreep(true,true,79,630,s.bot)==s.c,'available positive last hit')
    assert(s.roam.GetDesire()>0 and s.bot:GetTarget()==s.d,'expected walking deny until Think')
    s.game=s.game+.033;s.clock=s.clock+.033
    function s:expect(target)
        self.roam.Think()
        local attacks=0
        for _,a in ipairs(self.actions)do
            assert(a[1]=='attack' or a[1]=='target','unrelated work '..a[1])
            if a[1]=='attack'then
                assert(a[2]==target and a[3]==true,'unexpected attack')
                attacks=attacks+1
            end
        end
        assert(attacks==(target and 1 or 0),'unexpected attack count '..attacks)
        if target then assert(self.bot:GetTarget()==target,'lost target ownership') end
    end
    return s
end
for _,support in ipairs({false,true})do
    local title=support and 'support 'or 'carry '
    test(title..'switches near a tower only at submission',function()
        local s=setup(support);s:expect(s.c)
        s.roam.OnEnd();assert(s.bot:GetTarget()==nil)
    end)
    test(title..'outside actual range does not prompt movement',function()
        local s=setup(support);s.c.v.x=s.bot:GetAttackRange()+1
        s.c.v.projectiles[1].location.x=s.c.v.x+200;s:expect(s.d)
    end)
    test(title..'in-range deny stays owned',function()
        local s=setup(support);s.d.v.x=s.bot:GetAttackRange()-5;s:expect(s.d)
    end)
    test(title..'real windup on a deny is never reissued',function()
        local s=setup(support)
        s.bot.v.attackTarget=s.d;s.bot.v.activity=1503;s.bot.v.cycle=.1
        s:expect(nil);assert(s.bot:GetTarget()==s.d)
    end)
    test(title..'an attack already tracking the deny stays on it',function()
        local s=setup(support);s.bot.v.attackTarget=s.d;s:expect(s.d)
    end)
    test(title..'queue stays owned by engine',function()
        local s=setup(support);s.bot.v.queued=1;s:expect(nil)
    end)
    test(title..'a newer target retains ownership',function()
        local s=setup(support);local owner=s.unit{team=3,hero=true}
        s.bot:SetTarget(owner);s:expect(nil);assert(s.bot:GetTarget()==owner)
    end)
    test(title..'a fatal tower shot precludes the replacement',function()
        local s=setup(support);s.c.v.hp=79;s:expect(s.d)
    end)
    test(title..'a nonlethal hero hit stays a deny',function()
        local s=setup(support);s.c.v.hp=235;s:expect(s.d)
    end)
    test(title..'tower aggro is insufficient',function()
        local s=setup(support);s.c.v.hp=45;s.c.v.projectiles={};s:expect(s.d)
    end)
    test(title..'ordinary free hit away from a tower is unchanged',function()
        local s=setup(support);s.c.v.hp=45;s.c.v.projectiles={};s.towers={};s:expect(s.d)
    end)
    test(title..'a non-tower projectile does not authorize a switch',function()
        local s=setup(support);s.t.v.tower=false;s:expect(s.d)
    end)
    for _,key in ipairs({'dead','immune','invulnerable','hidden'})do
        test(title..'unavailable creep '..key,function()
            local s=setup(support);s.c.v[key]=true
            if key=='hidden'then s.c.GetLocation=function()error('fog position')end end
            s:expect(s.d)
        end)
    end
    test(title..'does not inspect fogged tower damage',function()
        local s=setup(support);s.t.v.hidden=true
        s.t.GetAttackDamage=function()error('fog tower damage')end
        s:expect(s.d)
    end)
    test(title..'player summon remains outside scope',function()
        local s=setup(support);s.c.v.pid=7;s:expect(s.d)
    end)
    test(title..'mid remains unchanged',function()
        local s=setup(support);s.bot.v.lane=2;s:expect(s.d)
    end)
    test(title..'not a pilot',function()
        local s=setup(support);s.bot.v.name='npc_dota_hero_sniper';s:expect(s.d)
    end)
    test(title..'no extension past ten minutes',function()
        local s=setup(support);s.clock=600;s:expect(s.d)
    end)
    for _,key in ipairs({'target','attackTarget'})do
        test(title..'one ally with '..key..' claims the kill',function()
            local s=setup(support);s.allies={s.unit{team=2,hero=true,[key]=s.c}}
            s:expect(s.d)
        end)
    end
    test(title..'a visible allied hero projectile is left alone',function()
        local s=setup(support)
        s.c.v.projectiles[2]={caster=s.unit{team=2,hero=true,damage=30},is_attack=true,location={x=s.c.v.x+20,y=0}}
        s:expect(s.d)
    end)
    test(title..'no nearby human courtesy override',function()
        local s=setup(support);s.x.HasHumanAlly=function()return true end;s:expect(s.d)
    end)
    test(title..'field present blocks a new hit',function()
        local s=setup(support);s.risk.fieldPresent=true;s:expect(s.d)
    end)
    test(title..'unsafe projectile blocks a new hit',function()
        local s=setup(support);s.risk.unsafe=true;s.risk.unknownProjectile=true;s:expect(s.d)
    end)
    test(title..'recent damage at low health does not open a new hit',function()
        local s=setup(support);s.bot.v.hp=480;s.bot.v.recentDamage=true;s:expect(s.d)
    end)
    test(title..'retreat never adds a new enemy hit',function()
        local s=setup(support);s.bot.v.mode=4;s:expect(s.d)
    end)
end
for _,e in ipairs(failed)do io.stderr:write(e..'\n')end
print('R358 tower hit vs walking deny: '..passed..' passed, '..#failed..' failed')
assert(#failed==0)
