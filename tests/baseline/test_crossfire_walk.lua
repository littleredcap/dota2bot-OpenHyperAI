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

print(string.format('Crossfire walk: %d passed, %d failed',passed,#failed))
assert(#failed==0,table.concat(failed,' / '))
