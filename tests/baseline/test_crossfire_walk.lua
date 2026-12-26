-- R408 includes pre-expiry Blast ticks. Synthetic HP boundaries follow the revised budget.
-- R371 (9137374829). WL locations, HP, action and 537.233 damage come
-- from the log. Enemy geometry is from replay tick 20506 at the matching WL
-- position. The nearby WK and SS plans are logged; DK is a simulated third
-- contact, not proof of his visibility. Attack cadence, mitigation and
-- lack of recent damage are scenario inputs. No creep is needed here.
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local ability=dofile('tests/baseline/patch742_fixture.lua')('shadow_shaman').ability
local function forbidden() error('private input') end
local function scene()
    local s=opening()
    s.clock,s.game=536.867,687.367
    local e,b=s.env,s.bot.v
    e.GetHeroLevel=function() return 5 end
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT=2,4
    e.BOT_ACTION_TYPE_IDLE,e.BOT_ACTION_TYPE_ATTACK,e.BOT_ACTION_TYPE_NONE=1,4,0
    e.DAMAGE_TYPE_MAGICAL=2
    b.name,b.pid,b.level='npc_dota_hero_warlock',4,5
    b.x,b.y,b.hp,b.maxhp,b.regen,b.range,b.damage=-6608,2571,591,840,11,600,65
    b.point,b.interval,b.move,b.projectileSpeed=.3,1.46,345,1200
    b.mode,b.action,b.activity,b.recentDamage,b.lane=1,2,1502,false,e.LANE_TOP
    function s.bot:GetAssignedLane()return b.lane end
    function s.bot:IsMagicImmune()return b.immune==true end
    function s.bot:GetCurrentActiveAbility()return b.active end
    function s.bot:GetActualIncomingDamage(d,k)
        return k==e.DAMAGE_TYPE_MAGICAL and math.floor(d*.71+.5) or d
    end
    s.j.GetTeamFountain=function()return {x=-7175,y=-6670} end
    s.j.GetLocationTowardDistanceLocation=function(u,p,step)
        local pos=u:GetLocation()
        local k=step/e.GetUnitToLocationDistance(u,p)
        return {x=pos.x+k*(p.x-pos.x),y=pos.y+k*(p.y-pos.y)}
    end
    local function hero(id,name,x,y,hp,mana,range,move,damage)
        local u=s.unit{hero=true,team=3,pid=id,name='npc_dota_hero_'..name,
            x=x,y=y,hp=hp,level=5,mana=mana,range=range,move=move,damage=damage,point=.3,interval=1.4}
        function u:GetMana()return self.v.mana end
        function u:IsSilenced()return self.v.silenced==true end
        function u:GetAbilityTarget()return self.v.target end
        return u
    end
    s.wk=hero(7,'skeleton_king',-6532,1810,927,182,150,355,60)
    s.ss=hero(8,'shadow_shaman',-6553,2156,465,175,400,310,61)
    s.dk=hero(6,'dragon_knight',-6558,1984,603,65,150,345,59)
    s.stun,s.nuke=ability('skeleton_king_hellfire_blast'),ability('shadow_shaman_ether_shock')
    s.stun.level,s.nuke.level=3,3
    s.stun.GetCooldownTimeRemaining,s.nuke.GetCooldownTimeRemaining=forbidden,forbidden
    function s.wk:GetAbilityInSlot(i)if i==0 then return s.stun end end
    function s.ss:GetAbilityInSlot(i)if i==0 then return s.nuke end end
    s.enemies={s.wk,s.ss,s.dk}
    s.nearby,s.friendly={},{}
    -- Seed the actual observation cache via the public decision path.
    s.j.ShouldDisengageLane(s.bot)
    s.clock,s.game,b.x,b.y,b.hp=537.233,687.733,-6565,2455,595
    return s
end
local function budgets(s)
    return s.j.GetVisibleThreatBudget(s.bot,3,nil,true),
        s.j.GetVisibleThreatBudget(s.bot,3+s.bot:GetSecondsPerAttack(),nil,true)
end
local passed,failed=0,{}
local function test(name,run)
    local ok,why=pcall(run)
    if ok then passed=passed+1 else failed[#failed+1]=name..' '..tostring(why) end
end
local function pick(s)
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    local exit=r.laneExit
    assert(not panic and exit and exit.reason=='control-exposure' and exit.walkOrigin,'no approach exit')
    assert(r.channelArrival<s.bot:GetSecondsPerAttack())
    assert(s.roam.GetDesire()==1.1 and #s.actions==0 and not s.bot.publicLaneRetreat)
    return exit
end
local function skip(s)
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(not panic and not r.laneExit and #s.actions==0)
end
local function submit(s)
    s.bot.v.mode=s.env.BOT_MODE_TEAM_ROAM
    s.roam.Think()
    local move=assert(s.movements()[1],'no retreat after selection')
    assert(#s.movements()==1)
    local leg=assert(s.bot.publicLaneRetreat)
    assert(leg.destination==move and leg.controlExposure)
    -- The normal path to our fountain cuts through the hostile group.
    -- Check the full selected segment rather than only its end.
    local p=s.bot:GetLocation()
    local dx,dy=move.x-p.x,move.y-p.y
    assert(dx*dx+dy*dy>0)
    for _,u in ipairs(s.enemies)do
        local x,y=u.v.x-p.x,u.v.y-p.y
        local along=math.max(0,math.min(1,(x*dx+y*dy)/(dx*dx+dy*dy)))
        local clearance=math.sqrt((x-along*dx)^2+(y-along*dy)^2)
        assert(clearance>s.env.GetUnitToUnitDistance(s.bot,u)-32,'route cuts through '..u:GetUnitName())
    end
    -- Explicit engine acknowledgement of the submitted move before continuation.
    s.bot.v.action=s.env.BOT_ACTION_TYPE_MOVE_TO
    local deadline=leg.deadline
    for i=1,3 do
        s.clock=s.clock+1/30
        assert(s.roam.GetDesire()==1.1)
        s.roam.Think()
        assert(#s.movements()==1 and s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
    end
    for _,a in ipairs(s.actions)do assert(a[1]~='attack' and a[1]~='clear') end
end
local function shot(s,deny)
    local c=s.unit{team=deny and 2 or 3,pid=-1,hp=30,x=-6450,y=2350,
        name=deny and 'npc_dota_creep_goodguys_melee' or 'npc_dota_creep_badguys_melee'}
    if deny then s.friendly={c} else s.nearby={c} end
    assert(s.j.HasLaningCreepShot(s.bot,.1,true))
end
local function fog(s)
    s.enemies={s.wk,s.ss}
    s.ss.v.hidden=true
    for _,k in ipairs({'GetLocation','GetMana','GetUnitName','GetAttackDamage','GetAbilityInSlot'})do
        s.ss[k]=forbidden
    end
end
local function turn(s)
    s.ss.v.y,s.dk.v.y=2754,2926
end
local function lowMana(s)s.wk.v.mana=124 end
test('537.233 model matches the public reserve before a further attack',function()
    local s=scene()
    local r,long=budgets(s)
    assert(r.damage==609 and r.heroDamage==609 and r.spellDamage==309 and not r.disengage)
    assert(s.stun:GetManaCost()==125 and s.nuke:GetManaCost()==120)
    assert(s.bot:GetHealth()+3*s.bot:GetHealthRegen()-r.damage<s.bot:GetMaxHealth()*.3)
    assert(long.lethal and long.damage==832)
    assert(not s.bot:WasRecentlyDamagedByAnyHero(2) and not s.bot:GetTarget())
    assert(not s.j.HasLaningCreepShot(s.bot,.1,true))
end)
test('R371 uncommitted walk toward a disabling group needs no lane creep',function()
    local s=scene()
    local exit=pick(s)
    assert(exit.walkOrigin.at==536.867 and exit.walkOrigin.x==-6608 and exit.walkOrigin.y==2571)
    submit(s)
end)
test('two distinct forward threats suffice without the third contact',function()
    local s=scene();s.enemies={s.wk,s.ss};s.bot.v.hp=502
    local r,long=budgets(s);assert(r.damage==491 and not r.lethal and long.lethal)
    pick(s);submit(s)
end)
test('exactly half a second is still fresh',function()
    local s=scene();s.bot.publicLaneThreat.at=s.clock-.5
    pick(s)
end)
test('the lethal primary emergency keeps priority',function()
    local s=scene();s.bot.v.hp=500
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(panic and not r.laneExit and s.roam.GetDesire()==1.25)
end)
for _,case in ipairs({
    {'no movement',function(s)s.bot.publicLaneThreat.x,s.bot.publicLaneThreat.y=-6565,2455 end},
    {'walking away',function(s)s.bot.publicLaneThreat.x,s.bot.publicLaneThreat.y=-6522,2339 end},
    {'only one threat ahead',turn},
    {'one enemy',function(s)s.enemies={s.wk};s.wk.v.damage=260;s.bot.v.hp=370 end},
    {'one hero repeated',function(s)s.enemies={s.wk,s.wk};s.wk.v.damage=180 end},
    {'only two of three contacts threaten and only one of them is ahead',function(s)
        s.ss.v.y=2754;s.dk.v.damage=0;s.bot.v.hp=502
        local r,long=budgets(s)
        assert(r.damage==491 and long.lethal)
    end},
    {'no previous position',function(s)s.bot.publicLaneThreat=nil end},
    {'stale previous position',function(s)s.bot.publicLaneThreat.at=s.clock-.501 end},
    {'time rollback',function(s)s.bot.publicLaneThreat.at=s.clock+.01 end},
    {'displacement exceeds movement speed',function(s)s.bot.publicLaneThreat.x=-7600 end},
    {'pre-TP origin',function(s)s.bot.publicLaneThreat.teleporting=true end},
    {'no movement order',function(s)s.bot.v.action=1 end},
    {'attack command',function(s)s.bot.v.action=4 end},
    {'attack mode',function(s)s.bot.v.mode=s.env.BOT_MODE_ATTACK end},
    {'retreat mode',function(s)s.bot.v.mode=s.env.BOT_MODE_RETREAT end},
    {'mid',function(s)s.bot.v.lane=2 end},
    {'cutoff',function(s)s.clock=600;s.bot.publicLaneThreat.at=599.6 end},
    {'insufficient damage',function(s)s.wk.v.damage,s.ss.v.damage,s.dk.v.damage=10,10,10 end},
    {'survives one more attack',function(s)
        s.bot.v.hp=796
        local r,long=budgets(s)
        assert(796+33-r.damage<252 and not long.lethal)
    end},
    {'thirty percent after regeneration despite a lethal long window',function(s)
        s.bot.v.hp,s.bot.v.interval=828,2.8
        local r,long=budgets(s)
        assert(828+33-r.damage==252 and long.lethal)
    end},
    {'not enough mana for control',function(s)lowMana(s);local r,long=budgets(s);assert(not r.lethal and long.lethal)end},
    {'control not trained',function(s)s.stun.level=0 end},
    {'controller silenced',function(s)s.wk.v.silenced=true end},
    {'magic immunity',function(s)s.bot.v.immune=true end},
    {'one visible enemy',fog},
    {'last hit',function(s)shot(s,false)end},
    {'deny',function(s)shot(s,true)end},
    {'raw target',function(s)s.bot.v.target=s.ss end},
    {'attack target',function(s)s.bot.v.attackTarget=s.ss end},
    {'windup',function(s)s.bot.v.activity=1503 end},
    {'active ability',function(s)s.bot.v.active={IsInAbilityPhase=function()return true end} end},
    {'casting',function(s)s.bot.v.casting=true end},
    {'channeling',function(s)s.bot.v.channel=true end},
    {'queued actions',function(s)s.bot.v.queued=1 end},
    {'rooted',function(s)s.bot.v.rooted=true end},
    {'no safe route',function(s)s.env.IsLocationPassable=function()return false end end},
})do
    test(case[1],function()local s=scene();case[2](s);skip(s) end)
end
for _,case in ipairs({
    {'forward targets disappear',turn},
    {'new last hit',function(s)shot(s,false)end},
    {'new deny',function(s)shot(s,true)end},
    {'new target',function(s)s.bot.v.target=s.ss end},
    {'windup',function(s)s.bot.v.activity=1503 end},
    {'movement stopped outside selected mode',function(s)s.bot.v.mode,s.bot.v.action=1,1 end},
    {'queued',function(s)s.bot.v.queued=1 end},
    {'control lost',lowMana},
    {'fog',fog},
    {'blocked path',function(s)s.env.IsLocationPassable=function()return false end end},
})do
    test('selection to submission '..case[1],function()
        local s=scene();pick(s)
        s.bot.v.mode=s.env.BOT_MODE_TEAM_ROAM
        case[2](s);s.roam.Think()
        assert(#s.actions==0 and not s.bot.publicLaneRetreat)
    end)
end
test('R389 selected walked exposure bridges native Idle and a new bid query',function()
 local s=scene();pick(s);s.clock,s.game=s.clock+.033,s.game+.033
 s.bot.v.mode,s.bot.v.action=16,1
 assert(s.roam.GetDesire()==1.1 and #s.actions==0);submit(s)
end)

-- An actual active-mode query acknowledges this intent before firstThink;
-- it may bridge0.1s, but may not renew original selection/motion/receipt time.
-- The no-admission rejection and half-second observation expiry remain separate.
test('R393 active queries retain original observation and receipt without renewal',function()
 local s=scene();pick(s);local at=s.clock;s.bot.v.mode,s.bot.v.action=16,1
 local receipt
 for _,dt in ipairs({.02,.05,.09,.101})do
  s.game=s.game+(at+dt-s.clock);s.clock=at+dt;assert(s.roam.GetDesire()==1.1)
  local selected=s.bot.publicLaneThreat.risk.laneExit
  assert(selected.pickedAt==at and selected.walkOrigin.at<at)
  if dt==.02 then
   assert(selected.selectionHandoff==nil,'receiver mutated the bid observation')
  else
   if receipt then assert(selected.selectionHandoff==receipt)else receipt=assert(selected.selectionHandoff)end
   assert(receipt.enteredAt==at+.02 and not receipt.used)
  end
 end
 s.roam.Think();assert(#s.movements()==1 and receipt.used)
end)


test('R392 admitted walked exposure survives native133ms with original motion',function()
 local s=scene();pick(s);s.bot.v.mode,s.bot.v.action=16,1;s.roam.OnStart()
 s.clock,s.game=s.clock+.133333,s.game+.133333;assert(s.roam.GetDesire()==1.1);submit(s)
end)
test('R392 admission cannot extend the original half-second motion observation',function()
 local s=scene();pick(s);s.bot.v.mode,s.bot.v.action=16,1;s.roam.OnStart()
 s.clock,s.game=s.clock+.167,s.game+.167;assert(s.roam.GetDesire()==0);s.roam.Think();assert(#s.actions==0)
end)

-- R461 337.567: logged HP, action, two approach distances and hero plans.
-- The angles, summon health before the hit, attack stats and mitigation
-- are model inputs. Use the ordinary budget and TeamRoam writer end to end.
local function summonScene()
    local s=scene()
    local b=s.bot.v
    s.clock,s.game=337.567,494.334
    b.name,b.pid,b.range,b.move,b.hp,b.maxhp='npc_dota_hero_dragon_knight',1,150,355,414,980
    b.x,b.y,b.regen,b.damage,b.point,b.interval=-6099,4309,8,77,.5,1.3
    b.action,b.mode,b.activity=4,s.env.BOT_MODE_ATTACK,1502
    s.bot.publicLaneThreat,s.bot.publicInterruptCasts=nil,nil
    s.enemies={s.wk,s.ss}
    for _,u in ipairs(s.enemies)do
        u.v.x,u.v.y=b.x,b.y+(u==s.wk and 963 or 824)
        u.v.mana,u.v.damage,u.v.move= u==s.wk and 271 or 363,79,u==s.wk and 310 or 285
    end
    s.wk.v.point,s.wk.v.interval=.56,1.434
    s.ss.v.interval=1.38
    s.stun.level,s.nuke.level=1,2
    s.summon=s.unit{team=3,pid=-1,name='npc_dota_wraith_king_skeleton_warrior',
        hp=175,maxhp=175,x=b.x,y=b.y+428,damage=28,move=325}
    b.target=s.summon
    return s
end
local function selectSummon(s)
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(not panic and r.laneExit and r.laneExit.reason=='summon-crossfire',
        'missing summon withdrawal '..r.damage..' '..tostring(panic))
    assert(r.laneExit.crossfireTarget==s.summon)
    assert(s.roam.GetDesire()==1.1 and #s.actions==0)
    s.bot.v.mode=s.env.BOT_MODE_TEAM_ROAM
    s.roam.OnStart()
end
test('R461 pre-contact nonlethal summon attack yields to two heroes',function()
    local s=summonScene()
    selectSummon(s)
    s.roam.Think()
    assert(#s.movements()==1 and s.movements()[1].y<s.bot.v.y)
    assert(s.bot.publicLaneRetreat and s.bot.publicLaneRetreat.sideSafety)
end)
test('R461 native target clearance preserves one safety handoff',function()
    local s=summonScene();selectSummon(s)
    s.bot.v.target,s.bot.v.action=nil,1
    s.clock,s.game=s.clock+.10,s.game+.10
    s.roam.Think()
    assert(#s.movements()==1 and s.bot.publicLaneRetreat)
end)
test('R461 another enemy summon and a different lane actor',function()
    local s=summonScene()
    s.summon.v.name='npc_dota_furion_treant'
    s.bot.v.name,s.bot.v.range,s.summon.v.y='npc_dota_hero_warlock',600,s.bot.v.y+800
    selectSummon(s);s.roam.Think();assert(#s.movements()==1)
end)
test('R461 reject expired bid before admission',function()
    local s=summonScene()
    assert(s.roam.GetDesire()==1.1)
    s.clock,s.game=s.clock+.2,s.game+.2
    s.bot.v.mode=16;s.roam.OnStart();s.roam.Think()
    assert(#s.movements()==0)
end)
test('R461 timely admission still checks live inputs on a late first Think',function()
    local s=summonScene();selectSummon(s)
    s.clock,s.game=s.clock+1,s.game+1
    s.roam.Think()
    assert(#s.movements()==1)
end)
test('R461 budget from observed distances is below reserve but not a panic',function()
    local s=summonScene()
    local r=budgets(s)
    assert(r.damage==271 and not r.disengage and r.heroThreatSources[s.wk] and r.heroThreatSources[s.ss])
    assert(r.damage<s.bot:GetHealth() and s.bot:GetHealth()+3*s.bot:GetHealthRegen()-r.damage<.3*s.bot:GetMaxHealth())
end)
for _,p in ipairs({
    {'unknown reach',function(s)s.summon.GetBoundingRadius=nil end},
    {'lethal with passive',function(s)
        s.summon.v.hp=82
        function s.bot:GetAbilityByName(name)
            if name=='dragon_knight_wyrms_wrath' then
                return {IsTrained=function()return true end,GetSpecialValueFloat=function()return 5 end}
            end
        end
    end},
    {'safe reserve',function(s)s.bot.v.hp=980 end},
    {'one enemy',function(s)s.enemies={s.ss} end},
    {'second enemy hidden',fog},
    {'already in reach',function(s)s.summon.v.y=s.bot.v.y+145 end},
    {'already locked',function(s)s.bot.v.attackTarget=s.summon end},
    {'windup',function(s)s.bot.v.activity=1503;s.bot.v.cycle=.1 end},
    {'lethal hit',function(s)s.summon.v.hp=77 end},
    {'hidden target',function(s)s.summon.v.hidden=true;s.summon.GetUnitName=forbidden end},
    {'dead target',function(s)s.summon.v.dead=true end},
    {'allied summon',function(s)s.summon.v.team=2 end},
    {'siege',function(s)s.summon.v.name='npc_dota_badguys_siege' end},
    {'flagbearer',function(s)s.summon.v.name='npc_dota_creep_badguys_flagbearer' end},
    {'building',function(s)s.summon.v.building=true end},
    {'neutral',function(s)s.summon.v.name='npc_dota_neutral_centaur_khan' end},
    {'ward',function(s)s.summon.v.move=0 end},
    {'courier',function(s)s.summon.IsCourier=function()return true end end},
    {'casting',function(s)s.bot.v.casting=true end},
    {'queued action',function(s)s.bot.v.queued=1 end},
    {'mid',function(s)s.bot.v.lane=2 end},
    {'after ten',function(s)s.clock=600 end},
    {'ready lane hit',function(s)s.nearby={s.unit{team=3,pid=-1,hp=30,x=s.bot.v.x,y=s.bot.v.y+100}} end},
    {'ready deny',function(s)s.friendly={s.unit{team=2,pid=-1,hp=30,x=s.bot.v.x,y=s.bot.v.y+100,name='npc_dota_creep_goodguys_melee'}} end},
})do
    test('R461 keep '..p[1],function()
        local s=summonScene();p[2](s)
        local _,r=s.j.ShouldDisengageLane(s.bot)
        assert(not r.laneExit or r.laneExit.reason~='summon-crossfire')
    end)
end
for _,p in ipairs({
    {'swapped',function(s)s.bot.v.target=s.wk end},
    {'casting',function(s)s.bot.v.casting=true end},
    {'attack locked',function(s)s.bot.v.attackTarget=s.summon end},
    {'new shot',function(s)s.summon.v.hp=40 end},
    {'lost vision',function(s)s.summon.v.hidden=true end},
    {'in reach',function(s)s.summon.v.y=s.bot.v.y+100 end},
    {'enemy left',function(s)s.enemies={s.ss} end},
}) do
    test('R461 recheck '..p[1],function()
        local s=summonScene();selectSummon(s);p[2](s)
        s.clock,s.game=s.clock+.1,s.game+.1
        s.roam.Think();assert(#s.movements()==0)
    end)
end
local function approachingShot(s,damage)
    local u=s.unit{damage=damage,team=2,projectileSpeed=900}
    s.summon.v.projectiles={{caster=u,is_attack=true,location=s.summon:GetLocation()}}
end
test('R461 do not chase a summon already dying to a projectile',function()
    local s=summonScene()
    approachingShot(s,175)
    selectSummon(s);s.roam.Think();assert(#s.movements()==1)
end)
test('R461 preserve a finish set up by an incoming projectile',function()
    local s=summonScene()
    approachingShot(s,100)
    skip(s)
end)
test('R461 repeated polling and same tick Think only write once',function()
    local s=summonScene();selectSummon(s)
    assert(s.roam.GetDesire()==1.1)
    s.roam.Think();s.roam.Think()
    assert(#s.movements()==1)
end)
-- R467 570.6. Logged locations, HP, mana and visible attack profiles.
-- The last observed cycle is at 552.233, same level and inventory. Damage
-- mitigation, forward continuation and actions after the sample are inputs.
local function closingScene()
    local s=scene()
    local b,dk,wl=s.bot.v,s.dk,s.ss
    s.clock,s.game=570.6,721.3667
    b.pid,b.name,b.lane,b.x,b.y,b.hp,b.maxhp=3,'npc_dota_hero_shadow_shaman',3,6181,-5126,438,860
    b.regen,b.range,b.move,b.interval,b.speed,b.projectileSpeed=4.5,400,285,1.3449366,1.264,900
    dk.v.x,dk.v.y,dk.v.mana,dk.v.hp,dk.v.damage,dk.v.move,dk.v.point,dk.v.interval=6404,-4390,241,1165,89,365,.5,1.06667
    wl.v.name,wl.v.pid='npc_dota_hero_warlock',9
    wl.v.x,wl.v.y,wl.v.mana,wl.v.hp,wl.v.damage,wl.v.move,wl.v.range,wl.v.interval=6075,-4106,256,860,71,350,600,1.531532
    s.tail=ability('dragon_knight_dragon_tail')
    local breath=ability('dragon_knight_breathe_fire');breath.level=3
    local word=ability('warlock_shadow_word');word.level=3
    local wrath=ability('dragon_knight_wyrms_wrath');wrath.special={magic_damage=10}
    function dk:GetAbilityByName(name)if name==wrath:GetName() then return wrath end end
    function dk:GetAbilityInSlot(i)if i==1 then return s.tail elseif i==0 then return breath end end
    function wl:GetAbilityInSlot(i)if i==1 then return word end end
    function s.bot:GetActualIncomingDamage(d,k)
        return math.floor(d*(k==s.env.DAMAGE_TYPE_MAGICAL and .695 or .715)+.5)
    end
    s.tail.GetCooldownTimeRemaining=forbidden
    s.enemies={dk,wl}
    s.bot.publicLaneThreat={risk={},at=570.333,x=6113,y=-5161}
    return s
end
local function readyShot(s,deny)
    local c=s.unit{team=deny and 2 or 3,pid=-1,hp=30,x=6230,y=-5100,
        name=deny and 'npc_dota_creep_goodguys_melee' or 'npc_dota_creep_badguys_melee'}
    if deny then s.friendly={c} else s.nearby={c} end
    assert(s.j.HasLaningCreepShot(s.bot,.1,true))
end
test('R467 closing approach uses relative motion and actual spell travel',function()
    local s=closingScene()
    local r,long=budgets(s)
    assert(math.abs(r.damage-380)<3 and not r.lethal and long.lethal, r.damage..'/'..long.damage)
    local key=s.j.GetObservedSourceKey(s.bot,s.dk)
    assert(s.bot.publicInterruptCasts.sources[key])
    local distance=s.env.GetUnitToUnitDistance(s.bot,s.dk)
    local stationary=(distance-182)/365+182/1600
    assert(stationary>s.bot:GetSecondsPerAttack())
    pick(s)
    local risk=s.bot.publicLaneThreat.risk
    assert(risk.channelControl=='dragon_knight_dragon_tail')
    local t=risk.channelArrival-182/1600
    local dx,dy=68/.267,35/.267
    local k=285/math.sqrt(dx*dx+dy*dy)
    assert(math.abs(math.sqrt((223-dx*k*t)^2+(736-dy*k*t)^2)-(182+365*t))<.01)
    submit(s)
end)
test('R467 same movement sampled just one tick apart',function()
    local s=closingScene()
    s.bot.publicLaneThreat={risk={},at=570.56667,x=6172.5,y=-5130.35}
    pick(s);submit(s)
end)
for _,case in ipairs({
    {'last hit',function(s)readyShot(s,false)end},
    {'deny',function(s)readyShot(s,true)end},
    {'mana',function(s)s.dk.v.mana=69 end},
    {'rooted controller',function(s)function s.dk:IsRooted()return true end end},
    {'controller behind',function(s)s.dk.v.x=5400 end},
    {'observed cooldown',function(s)
        budgets(s)
        local h=s.bot.publicInterruptCasts.sources[s.j.GetObservedSourceKey(s.bot,s.dk)]
        h.untilReady[s.tail:GetName()]={at=s.clock+9,level=1,laneOnly=true}
    end},
    {'sideways motion misses deadline',function(s)s.bot.publicLaneThreat.x,s.bot.publicLaneThreat.y=6110,-5135 end},
    {'silence',function(s)s.dk.v.silenced=true end},
    {'cast',function(s)s.bot.v.casting=true end},
    {'windup',function(s)s.bot.v.activity=1503 end},
    {'queue',function(s)s.bot.v.queued=1 end},
    {'turned',function(s)s.bot.publicLaneThreat.x,s.bot.publicLaneThreat.y=6250,-5091 end},
    {'expired',function(s)s.bot.publicLaneThreat.at=570 end},
    {'cycle ends before projectile',function(s)s.bot.v.interval=1.2 end},
    {'slow step',function(s)s.bot.publicLaneThreat.x,s.bot.publicLaneThreat.y=6178,-5124 end},
    {'stable health',function(s)s.bot.v.hp=780 end},
    {'known target',function(s)s.bot.v.target=s.dk end},
    {'single threat',function(s)s.enemies={s.dk} end},
    {'no route',function(s)s.env.IsLocationPassable=function()return false end end},
})do
    test('R467 preserve '..case[1],function()local s=closingScene();case[2](s);skip(s)end)
end
test('R467 accepted handoff retains original sample through mode change',function()
    local s=closingScene();pick(s)
    s.bot.v.mode,s.bot.v.action=16,1;s.roam.OnStart()
    s.clock,s.game=s.clock+.1,s.game+.1
    s.bot.v.x,s.bot.v.y=6206,-5113
    s.roam.Think();assert(#s.movements()==1)
end)
for _,case in ipairs({
    {'new shot',function(s)readyShot(s,false)end},
    {'mana spent',function(s)s.dk.v.mana=0 end},
    {'stopped closing',function(s)s.bot.v.x,s.bot.v.y=6100,-5200 end},
    {'controller hidden',function(s)s.dk.v.hidden=true end},
})do
    test('R467 release on '..case[1],function()
        local s=closingScene();pick(s)
        s.bot.v.mode,s.bot.v.action=16,1;s.roam.OnStart()
        s.clock,s.game=s.clock+.1,s.game+.1
        case[2](s);s.roam.Think();assert(#s.movements()==0)
    end)
end
test('R467 preserve a stationary forecast already inside a longer attack cycle',function()
    local s=closingScene();s.bot.v.interval=1.9
    pick(s);submit(s)
end)
print(string.format('Crossfire walk: %d passed, %d failed',passed,#failed))
assert(#failed==0,table.concat(failed,' / '))
