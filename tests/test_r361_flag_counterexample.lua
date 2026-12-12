-- R361 8:40.900. This checks eligibility, not a guaranteed counterfactual hit.
-- Source2 packets: two tower shots aimed at #6521375, prior attack on
-- #15614618. Approximate the projectile positions between sampled frames.
local fixture=dofile('tests/baseline/fixture.lua')
local function scene(mode)
    local s=fixture()
    local horn=150.73333740234375
    s.clock=520.900;s.game=horn+s.clock
    s.env.LANE_TOP,s.env.LANE_MID,s.env.LANE_BOT=1,2,3
    s.env.ACTIVITY_ATTACK,s.env.ACTIVITY_ATTACK2=1503,1504
    s.env.BOT_MODE_ATTACK,s.env.BOT_MODE_RETREAT,s.env.BOT_MODE_TEAM_ROAM,s.env.BOT_MODE_EVASIVE_MANEUVERS=2,4,16,17
    local b=s.bot
    b.v.name='npc_dota_hero_shadow_shaman'
    b.v.lane,b.v.fountain,b.v.level,b.v.hp,b.v.maxhp=3,12021,5,787,860
    b.v.x,b.v.y,b.v.range,b.v.attribute,b.v.projectileSpeed=5664,-5775,400,2,900
    b.v.point,b.v.speed,b.v.interval,b.v.last=.3,1.264,1.7/1.264,670.9667
    b.v.damage,b.v.move,b.v.mode,b.v.action,b.v.activity,b.v.cycle=82,285,mode,4,1503,.67
    b.GetNetWorth=function()return 2200 end
    b.GetActiveModeDesire=function()return .4 end
    b.WasRecentlyDamagedByTower=function()return false end
    s.j.GetDistanceFromEnemyFountain=function()return 10000 end
    s.risk={damage=548,heroDamage=501,disengage=false,fieldPresent=false,unsafe=false}
    s.j.GetVisibleThreatBudget=function()return s.risk end
    s.x.GetEnemyCourier=function()return nil end
    s.c=s.unit{team=3,x=5483,y=-5863,hp=137,maxhp=562,regen=3.5,pid=-1,name='npc_dota_creep_badguys_flagbearer',multiplier=8/9}
    s.t=s.unit{team=2,hp=1289,maxhp=1800,x=4860,y=-6379,tower=true,building=true,name='npc_dota_goodguys_tower1_bot',
        attackTarget=s.c,activity=0,range=700,damage=90,interval=.9/1.1,last=horn+520.8,point=.6,speed=1.1,projectileSpeed=750}
    s.friendly={s.unit{team=2,x=5550,y=-5840,hp=247,maxhp=562,pid=-1,name='npc_dota_creep_goodguys_melee',
        activity=1503,cycle=.367,point=.467,interval=1,damage=21.375,attackTarget=s.c,last=horn+520}}
    s.towers={s.t};s.nearby={s.c}
    s.enemies={s.unit{team=3,hero=true,name='npc_dota_hero_dragon_knight',level=5,x=5750,y=-5664,hp=1083,maxhp=1160},
        s.unit{team=3,hero=true,name='npc_dota_hero_warlock',level=5,x=5977,y=-5463,hp=608,maxhp=840}}
    s.allies={s.unit{team=2,hero=true,name='npc_dota_hero_skeleton_king',x=5465,y=-5944,hp=832,maxhp=1160}}
    b.v.target=s.enemies[2];b.v.attackTarget=s.enemies[2]
    s.c.v.projectiles={}
    for _,launch in ipairs({519.933,520.800}) do
        local f=(s.clock-launch)*750/s.env.GetUnitToUnitDistance(s.t,s.c)
        table.insert(s.c.v.projectiles,{is_attack=true,caster=s.t,location={x=4860+623*f,y=-6379+516*f}})
    end
    local eta=s.j.GetAttackProDelayTime(b,s.c)
    assert(eta>.82 and eta<.84,'ETA '..eta)
    assert(not s.j.IsAttacking(b))
    local hit=s.j.GetLaneTowerLastHit(b,s.c,80)
    assert(hit and hit.canLastHit and not hit.expires and hit.towerDamage==90)
    assert(s.x.GetNearbyLastHitCreep(false,true,80,850,b)==s.c)
    s.eta=eta
    return s
end
local a=scene(2)
assert(not a.x.IsModeSuitToHitCreep(a.bot))
assert(a.x.SupportFindTarget(a.bot)==nil)
assert(a.roam.GetDesire()==0 and a.bot:GetTarget()==a.enemies[2])
local l=scene(1)
assert(l.x.IsModeSuitToHitCreep(l.bot))
assert(l.x.SupportFindTarget(l.bot)==l.c)
assert(l.roam.GetDesire()==1 and l.bot:GetTarget()==l.c)
l.roam.Think()
local attacks=0
for _,action in ipairs(l.actions) do
    assert(action[1]=='attack' or action[1]=='target')
    if action[1]=='attack' then
        assert(action[2]==l.c and action[3])
        attacks=attacks+1
    end
end
assert(attacks==1)
local d=scene(2)
d.bot.v.level=3
assert(d.x.IsModeSuitToHitCreep(d.bot))
assert(d.x.SupportFindTarget(d.bot)==d.c)
assert(d.roam.GetDesire()==1 and d.bot:GetTarget()==d.c)
-- The same forecast with a modest delay loses to the second shot.
local late=a.j.GetLaneTowerLastHit(a.bot,a.c,80,a.eta+.2)
assert(late and not late.canLastHit and late.expires and late.towerDamage==180)
-- No pre-existing shot: the only remaining missile is too late to help.
table.remove(a.c.v.projectiles,1)
local noEarly=a.j.GetLaneTowerLastHit(a.bot,a.c,80)
assert(noEarly and not noEarly.canLastHit and noEarly.towerDamage==0)
-- Opening the gate does not authorize a new attack while the hero is winding up.
local busy=scene(1)
busy.bot.v.cycle=.1
assert(busy.j.IsAttacking(busy.bot))
busy.roam.GetDesire()
busy.roam.Think()
for _,action in ipairs(busy.actions) do assert(action[1]=='target','effect during windup') end
print('R361 baseline: flag bid blocked at level 5 attack, accepted in lane and at level 3. Delay, projectile and windup controls passed.')
