-- R360 / 9136958842. Counterexample to assuming an old tower shot
-- assisted the next creep. Packet ticks and handles: docs/evidence/xingyi-9136958842-projectiles.json.
-- Synthetic claims and cycles bracket the missing Lua frame. No bot changes.
local fixture=dofile('tests/baseline/fixture.lua')
local function setup(tracked)
    local s=fixture()
    local horn=151.1333465576172
    local function at(t) s.clock=t;s.game=horn+t end
    at(248.8)
    s.env.LANE_TOP,s.env.LANE_MID,s.env.LANE_BOT=1,2,3
    s.env.ACTIVITY_ATTACK,s.env.ACTIVITY_ATTACK2=1503,1504
    s.env.BOT_MODE_ATTACK,s.env.BOT_MODE_RETREAT,s.env.BOT_MODE_TEAM_ROAM,s.env.BOT_MODE_EVASIVE_MANEUVERS=2,4,16,17
    local b=s.bot
    b.v.name='npc_dota_hero_shadow_shaman'
    b.v.lane,b.v.fountain,b.v.level,b.v.hp,b.v.maxhp=3,9000,3,601,760
    b.v.x,b.v.y,b.v.range,b.v.attribute,b.v.projectileSpeed=5015,-5892,400,2,900
    b.v.point,b.v.speed,b.v.interval,b.v.last=.3,1.232,1.7/1.232,399.40002
    b.v.damage,b.v.move,b.v.mode,b.v.action,b.v.activity=80,285,16,4,1500
    b.GetNetWorth=function()return 1600 end
    b.GetActiveModeDesire=function()return .4 end
    b.WasRecentlyDamagedByTower=function()return false end
    s.j.GetDistanceFromEnemyFountain=function()return 10000 end
    s.risk={heroDamage=145,damage=145,disengage=false,fieldPresent=false,unsafe=false}
    s.j.GetVisibleThreatBudget=function()return s.risk end
    s.x.GetEnemyCourier=function()return nil end
    s.d=s.unit{team=2,x=5285,y=-5950,hp=54,maxhp=550,regen=.5,pid=-1,name='npc_dota_creep_goodguys_melee'}
    s.c=s.unit{team=3,x=5298,y=-5872,hp=115,maxhp=550,regen=.5,pid=-1,name='npc_dota_creep_badguys_melee',multiplier=8/9}
    s.t=s.unit{team=2,hp=1571,maxhp=1800,x=4860,y=-6379,tower=true,building=true,name='npc_dota_goodguys_tower1_bot',
        attackTarget=s.c,activity=0,range=700,damage=90,interval=.9/1.1,last=horn+248.655,point=.6,speed=1.1,projectileSpeed=750}
    s.friendly={s.d};s.towers={s.t}
    assert(s.roam.GetDesire()>0 and b:GetTarget()==s.d,'initial deny not selected')
    at(249.2)
    b.v.hp=606
    if tracked then b.v.attackTarget=s.d end
    s.nearby={s.c}
    s.enemies={s.unit{team=3,hero=true,name='npc_dota_hero_dragon_knight',level=3,x=5498,y=-5864,hp=920,maxhp=920}}
    s.allies={s.unit{team=2,hero=true,name='npc_dota_hero_skeleton_king',x=5316,y=-6173,hp=930,maxhp=930}}
    -- Demo packet 11864: the tower projectile is on 3326422, NOT our 116943.
    -- Packet 11888: only then is a projectile launched at 116943.
    s.t.v.activity=1503;s.t.v.cycle=(249.2-248.933)/s.t.v.interval
    s.c.v.projectiles={}
    local eta=s.j.GetAttackProDelayTime(b,s.c)
    assert(eta>.69 and eta<.70,'unexpected ETA '..eta)
    local hit=s.j.GetLaneTowerLastHit(b,s.c,78)
    assert(hit and not hit.canLastHit and hit.towerDamage==0,'a late tower shot must not assist this hit')
    -- Reconstruct two allied creeps already winding up since packet 11874.
    -- Assume both target this enemy. Later melee windups start at ticks
    -- 11886 and 11888 and cannot be used at the decision timestamp.
    s.d.v.attackTarget=s.c;s.d.v.damage=21;s.d.v.activity=1503;s.d.v.cycle=.2
    s.d.v.last=horn+248.467;s.d.v.interval=1;s.d.v.point=.467
    local r=s.unit{team=2,x=4875,y=-6009,hp=300,maxhp=300,pid=-1,name='npc_dota_creep_goodguys_ranged',
        attackTarget=s.c,activity=1503,damage=24,cycle=.2,point=.5,interval=1,last=horn+248.5,projectileSpeed=900}
    s.friendly={s.d,r}
    local swing=s.j.GetCreepAttackActivityWillRealDamage(s.c,eta)
    assert(swing>18 and swing<19,'unexpected early allied damage '..swing)
    hit=s.j.GetLaneTowerLastHit(b,s.c,78)
    assert(hit and not hit.canLastHit and hit.towerDamage==0,'insufficient damage before expected impact')
    assert(s.x.GetNearbyLastHitCreep(false,true,78,850,b)==nil,'no supported positive last hit yet')
    assert(s.roam.GetDesire()>0 and b:GetTarget()==s.d,'expected retained deny until Think')
    function s:expect(target)
        local offset=#self.actions
        self.roam.Think()
        local attacks=0
        for i=offset+1,#self.actions do
            local a=self.actions[i]
            assert(a[1]=='attack' or a[1]=='target','unrelated action '..a[1])
            if a[1]=='attack' then
                assert(a[2]==target and a[3]==true,'unexpected attack on '..a[2]:GetUnitName())
                attacks=attacks+1
            end
        end
        assert(attacks==(target and 1 or 0),'unexpected attack count '..attacks)
        if target then assert(b:GetTarget()==target,'wrong target ownership') end
    end
    return s
end
for _,tracked in ipairs({false,true}) do
    local s=setup(tracked)
    s:expect(s.d)
    -- At packet 11888 the deny animation has begun. Preserve it.
    s.clock=249.467;s.game=151.1333465576172+s.clock
    s.bot.v.activity=1504;s.bot.v.cycle=.04;s.bot.v.attackTarget=s.d
    s.c.v.projectiles={{is_attack=true,caster=s.t,location=s.t:GetLocation()}}
    s.t.v.activity=0
    s:expect(nil);assert(s.bot:GetTarget()==s.d)
    -- Counterfactual only: put the *preceding* shot on the new creep.
    -- This is the unobserved premise needed for a tower-assisted hit.
    s=setup(tracked)
    local progress=(s.game-s.t.v.last)*750/s.env.GetUnitToUnitDistance(s.t,s.c)
    s.c.v.projectiles={{is_attack=true,caster=s.t,location={x=4860+438*progress,y=-6379+507*progress}}}
    local whatIf=s.j.GetLaneTowerLastHit(s.bot,s.c,78)
    assert(whatIf.towerDamage==90 and whatIf.canLastHit)
end
print('R360 tower target counterexample: selected/tracked, late shot, windup and counterfactual passed')
