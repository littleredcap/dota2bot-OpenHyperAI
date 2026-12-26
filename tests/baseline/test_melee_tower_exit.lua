-- Bounded melee pursuit: R362 tower protection and R388 visible crossfire.\n-- R362 top lane 9:51.6-9:53.633. Positions, HP, 3s totals and the two
-- visible spell choices follow samples. Attacks, regen and damage split
-- are synthetic. No private cooldown or exact engine path is assumed.
local shared=dofile('tests/baseline/side_safety_assertions.lua')
local opening = dofile('tests/baseline/opening_trade_fixture.lua')
local ability = dofile('tests/baseline/patch742_fixture.lua')('dragon_knight').ability
local function scene()
    local s = opening()
    s.clock,s.game=591.600,742
    s.env.BOT_MODE_ATTACK,s.env.BOT_MODE_RETREAT=2,4
    s.env.BOT_ACTION_TYPE_ATTACK,s.env.DAMAGE_TYPE_MAGICAL,s.env.BOT_ACTION_TYPE_NONE=4,2,0
    function s.bot:IsMagicImmune()return self.v.magicImmune==true end
    local b = s.bot.v
    b.name,b.pid='npc_dota_hero_dragon_knight',3
    b.x,b.y,b.hp,b.maxhp,b.range,b.damage,b.regen=-5765,5267,585,1240,150,85,5
    b.mode,b.action,b.activity=2,4,1502
    function s.bot:GetAssignedLane()return 1 end
    function s.bot:WasRecentlyDamagedByTower()return false end
    s.tower=s.unit{team=3,tower=true,building=true,x=-5275,y=6036,range=700}
    s.towers={s.tower}
    s.nearby={s.unit{pid=-1,team=3,x=-5714,y=5272,hp=251}}
    s.j.GetTeamFountain=function()return {x=-7175,y=-6670}end
    s.j.GetLocationTowardDistanceLocation=function(bot,point,step)
        local loc=bot:GetLocation()
        local k=step/s.env.GetUnitToLocationDistance(bot,point)
        return {x=loc.x+k*(point.x-loc.x),y=loc.y+k*(point.y-loc.y)}
    end
    local function caster(pid,name,x,y,hp,range,spell,cost,damage)
        local u=s.unit{hero=true,team=3,pid=pid,x=x,y=y,hp=hp,range=range,interval=4,
            damage=60,point=.3,name='npc_dota_hero_'..name,mana=270}
        local a=ability(spell)
        -- The injected 155 is the entire spell budget, not the impact.
        a.special={blast_dot_duration=0,damage=damage,AbilityDamage=damage,AbilityManaCost=cost,AbilityCastRange=700,
            AbilityCastPoint=.3,projectile_speed=range==150 and 1000 or 0}
        function a:GetCooldownTimeRemaining()error('private cooldown')end
        function u:IsSilenced()return self.v.silenced==true end
        function u:GetMana()return self.v.mana end
        function u:GetAbilityInSlot(slot)if slot==0 then return a end end
        return u
    end
    s.wk=caster(7,'skeleton_king',-5818,5289,1044,150,'skeleton_king_hellfire_blast',125,155)
    s.target=caster(8,'shadow_shaman',-5377,5464,302,400,'shadow_shaman_ether_shock',105,140)
    s.enemies={s.wk,s.target}
    b.target=s.target
    function s:budget(total)self.wk.v.damage=total-295-self.target.v.damage end
    s:budget(457)
    return s
end
local function late()
    local s=scene()
    local b=s.bot.v
    s.clock=592.567
    b.x,b.y,b.hp=-5518,5396,469
    s.target.v.x,s.target.v.y,s.target.v.hp=-5344,5467,250
    s:budget(606)
    return s
end

local function testFirst()
    local s=scene()
    local emergency,risk=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and risk.damage==457 and risk.towerDamage==0 and #risk.heroPlans==2, risk.damage)
    assert(s.roam.GetDesire()==1.10,'591.600 no retreat before first tower release')
    assert(not s.bot.publicLaneRetreat and #s.actions==0 and not risk.sideLaneRetreatRouting)
    s.clock,s.bot.v.mode,s.bot.v.target=591.633,16,nil
    s.roam.Think()
    local leg=assert(s.bot.publicLaneRetreat)
    assert(#s.movements()==1 and s.movements()[1]==leg.destination and s.bot:GetTarget()==nil)
    assert(s.env.GetUnitToLocationDistance(s.tower,leg.destination)>s.env.GetUnitToUnitDistance(s.tower,s.bot))
    assert(s.j.LaneWithdrawalActive(s.bot),'active withdrawal lost item claim'); assert(not s.bot.publicLaneThreat.risk.sideLaneRetreatRouting,'ordinary trade pilot expanded')
end

local function follow()
    local s=late()
    local b=s.bot.v
    assert(s.roam.GetDesire()==1.25 and not s.bot.publicLaneRetreat)
    s.clock,b.mode,b.target=592.600,16,nil
    -- A separate callback can sample the targetless frame before Think.
    local emergency,pre=s.j.ShouldDisengageLane(s.bot)
    assert(emergency and not pre.laneExit and not s.bot.publicLaneRetreat)
    s.roam.Think()
    assert(#s.movements()==1)
    local leg=assert(s.bot.publicLaneRetreat,'592.600 submitted step forgotten')
    local d=leg.destination
    -- The emergency now shares the screened router. Verify its complete
    -- segment instead of requiring the historical unchecked fountain ray.
    local origin=s.bot:GetLocation()
    assert(s.env.GetUnitToLocationDistance(s.bot,d)<=600.001)
    for _,enemy in ipairs(s.enemies)do
        local p=enemy:GetLocation();local dx,dy=d.x-origin.x,d.y-origin.y
        local k=math.max(0,math.min(1,((p.x-origin.x)*dx+(p.y-origin.y)*dy)/(dx*dx+dy*dy)))
        local x,y=p.x-origin.x-k*dx,p.y-origin.y-k*dy
        assert(x*x+y*y>(s.env.GetUnitToUnitDistance(s.bot,enemy)-32)^2,'intercepted emergency segment')
    end
    -- Counterfactual movement follows the selected safe segment, not the old\n    -- replay endpoint. Synthetic intervening 30 Hz turn/walk includes frames
    -- with an active order but no displacement and the WK still alongside.
    local deadline=leg.deadline
    b.action=s.env.BOT_ACTION_TYPE_MOVE_TO
    for i=1,21 do
        local progress=math.max(0,i-3)/19*.4
        s.clock,b.x,b.y=592.600+i/30,origin.x+(d.x-origin.x)*progress,origin.y+(d.y-origin.y)*progress
        assert(s.roam.GetDesire()==1.25)
        s.roam.Think()
        assert(#s.movements()==1 and s.bot.publicLaneRetreat==leg and leg.deadline==deadline,'reissued at '..s.clock)
    end
    s.clock,b.x,b.y,b.hp=593.333,origin.x+(d.x-origin.x)*.4,origin.y+(d.y-origin.y)*.4,472
    s.target.v.x,s.target.v.y,s.target.v.hp=-5185,5496,203
    s.wk.v.x,s.wk.v.y=-5610,5339
    s:budget(483)
    return s,leg
end

local function testFinish()
    local s,leg=follow()
    local deadline=leg.deadline
    local emergency,risk=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and risk.damage==483 and risk.laneExit and risk.laneExit.reason=='finish-retreat-leg')
    for i=1,3 do
        assert(s.roam.GetDesire()==1.10)
        s.roam.Think()
        assert(#s.movements()==1 and s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
        local d=leg.destination
        s.clock,s.bot.v.x,s.bot.v.y,s.bot.v.hp=593.633,-5518+(d.x+5518)*.6,5396+(d.y-5396)*.6,475
        s:budget(434)
    end
    s.clock,s.bot.v.x,s.bot.v.y=594,leg.destination.x,leg.destination.y
    local r=shared.pending(s,leg)
    assert(r.laneExit and leg.completed and #s.movements()==1)
end
local passed,failures=0,{}
local function test(name,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else failures[#failures+1]=name..': '..tostring(err) end
end
-- R388 isolates admission with observed HP/3s total and nearby replay
-- geometry. It does not pretend to replay private cooldowns or exact damage.
local function r388()
 local s=scene();local b=s.bot.v;s.clock=565.467
 b.x,b.y,b.hp,b.maxhp,b.mode,b.action,b.target=-4965,5114,878,1240,2,4,s.target
 s.target.v.x,s.target.v.y,s.target.v.hp=-4951,5406,352
 s.wk.v.x,s.wk.v.y=-4860,5300
 local risk=s.j.GetVisibleThreatBudget(s.bot,3)
 risk.damage,risk.heroDamage,risk.towerDamage,risk.minionDamage,risk.projectileDamage=510,510,0,0,0
 risk.lethal,risk.disengage=false,false
 s.j.GetVisibleThreatBudget=function()return risk end
 s.r388risk=risk;return s
end

test('R388 visible crossfire reserves a short exit outside tower protection',function()
 local s=r388();assert(s.roam.GetDesire()==1.10,'unprotected pursuit spent the survival reserve')
 assert(#s.actions==0 and not s.bot.publicLaneRetreat)
 s.clock=s.clock+.033;s.bot.v.mode,s.bot.v.target=16,nil;s.roam.Think()
 assert(#s.movements()==1 and s.bot.publicLaneRetreat)
 assert(s.j.LaneWithdrawalActive(s.bot),'active withdrawal lost item claim'); assert(not s.bot.publicLaneThreat.risk.sideLaneRetreatRouting,'ordinary trade pilot expanded')
end)

test('early break',testFirst)
test('late move preserved',testFinish)
test('592.033 confirmed uncommitted approach',function()
    local s=scene()
    s.clock,s.bot.v.x,s.bot.v.y=592.033,-5666,5334
    assert(s.roam.GetDesire()==1.10)
    s.roam.Think()
    assert(#s.movements()==1 and s.bot.publicLaneRetreat)
end)
test('fresh mode switch with cleared action',function()
    local s=scene()
    assert(s.roam.GetDesire()==1.10)
    s.clock,s.bot.v.mode,s.bot.v.action,s.bot.v.target=591.633,16,0,nil
    local _,pre=s.j.ShouldDisengageLane(s.bot)
    assert(not pre.laneExit and not s.bot.publicLaneRetreat)
    s.roam.Think()
    assert(#s.movements()==1 and s.bot.publicLaneRetreat)
end)
test('other side and hero',function()
    local s=scene()
    s.bot.GetAssignedLane=function()return 3 end
    s.bot.v.name='npc_dota_hero_axe'
    assert(s.roam.GetDesire()==1.10)
end)
test('projected attack exactly in range',function()
    local s=scene()
    local point=s.j.GetLocationTowardDistanceLocation(s.bot,s.target:GetLocation(),
        s.env.GetUnitToUnitDistance(s.bot,s.target)-s.bot:GetAttackRange())
    s.tower.v.range=s.env.GetUnitToLocationDistance(s.tower,point)
    assert(s.roam.GetDesire()==1.10)
end)
test('observed missile cooldown removes spell from risk',function()
    local s=scene()
    s.bot.v.hp=750
    assert(s.roam.GetDesire()==1.10)
    s.clock=591.633
    s.bot.v.projectiles={{caster=s.wk,ability=s.wk:GetAbilityInSlot(0),is_attack=false,location=s.wk:GetLocation()}}
    s.j.GetVisibleThreatBudget(s.bot,3)
    s.clock,s.bot.v.projectiles=591.667,{}
    local _,risk=s.j.ShouldDisengageLane(s.bot)
    local src=s.bot.publicInterruptCasts.sources[s.j.GetObservedSourceKey(s.bot,s.wk)]
    assert(src.untilReady.skeleton_king_hellfire_blast and risk.damage==302 and risk.spellDamage==140 and not risk.laneExit)
end)
local function forbidden()error('hidden or private input')end
local function fogTarget(s)
    s.target.v.hidden=true
    s.target.GetTeam,s.target.GetHealth,s.target.GetLocation,s.target.GetMana=forbidden,forbidden,forbidden,forbidden
end
local function fogTower(s)
    s.tower.v.hidden=true
    s.tower.GetTeam,s.tower.GetLocation,s.tower.GetAttackRange=forbidden,forbidden,forbidden
end
local negatives={
    {'no tower',function(s)s.towers={}end,'crossfire-pursuit'},
    {'unseen tower',fogTower,'crossfire-pursuit'},
    {'ruined tower',function(s)s.tower.v.dead=true end,'crossfire-pursuit'},
    {'friendly tower',function(s)s.tower.v.team=2 end,'crossfire-pursuit'},
    {'tower hull contact on approach',function(s)s.tower.v.range=650 end,'tower-pursuit'},
    {'target outside tower',function(s)s.target.v.y=5300 end,'crossfire-pursuit'},
    {'no creep wave',function(s)s.nearby={}end},
    {'displaced wave',function(s)s.env.GetAmountAlongLane=function()return {distance=601}end end},
    {'no safe point',function(s)s.env.IsLocationPassable=function()return false end end},
    {'mid',function(s)s.bot.GetAssignedLane=function()return 2 end end},
    {'600 seconds',function(s)s.clock=600 end},
    {'ranged form',function(s)s.bot.v.range=326 end},
    {'tower approach before first hero hit',function(s)s.bot.v.recentDamage=false end,'tower-pursuit'},
    {'reserve boundary',function(s)s.bot.v.hp=829 end},
    {'no spell mana',function(s)s.bot.v.hp,s.wk.v.mana=750,124 end},
    {'safe one-shot',function(s)s.target.v.hp=85 end},
    {'in-range uncommitted tower exposure',function(s)s.bot.v.x,s.bot.v.y=-5550,5400 end,'tower-pursuit'},
    {'no hostile target',function(s)s.bot.v.target=nil end},
    {'hidden target',fogTarget},
    {'suspected illusion',function(s)s.target.v.modifiers={modifier_illusion=true}end},
    {'laning',function(s)s.bot.v.mode=1 end},
    {'unrelated roam',function(s)s.bot.v.mode=16 end},
    {'ordinary walk',function(s)s.bot.v.action=2 end},
    {'actual attack target',function(s)s.bot.v.attackTarget=s.target end},
    {'hero windup',function(s)s.bot.v.activity=1503 end},
    {'creep attack',function(s)s.bot.v.attackTarget=s.nearby[1]end},
    {'visible imminent last hit',function(s)s.nearby[1].v.hp=40 end},
    {'creep target',function(s)s.bot.v.target=s.nearby[1] end},
    {'spell',function(s)s.bot.v.casting=true end},
    {'pre-cast',function(s)s.bot.GetCurrentActiveAbility=function()return {IsInAbilityPhase=function()return true end}end end},
    {'channel',function(s)s.bot.v.channel=true end},
    {'using',function(s)s.bot.v.using=true end},
    {'queue',function(s)s.bot.v.queued=1 end},
    {'rooted',function(s)s.bot.v.rooted=true end},
}
for _,case in ipairs(negatives)do
    test(case[1],function()
        local s=scene()
        case[2](s)
        local emergency,risk=s.j.ShouldDisengageLane(s.bot)
        assert(not emergency and not s.bot.publicLaneRetreat and #s.actions==0)
        if case[3] then assert(risk.laneExit and risk.laneExit.reason==case[3])
        else shared.ordinary(s,risk) end -- no pursuit admission; ordinary survival is independent
    end)
end
for _,case in ipairs({
    {'same-frame hero windup',function(s)s.bot.v.activity=1503 end},
    {'same-frame new spell',function(s)s.bot.v.casting=true end},
    {'same-frame queue',function(s)s.bot.v.queued=1 end},
    {'same-frame low target',function(s)s.target.v.hp=50 end},
    {'same-frame target lost',fogTarget},
    {'different target',function(s)s.bot.v.target=s.wk end},
    {'unrelated order',function(s)s.bot.v.action=2 end},
    {'expired selection',function(s)s.clock=591.900 end},
    {'time reversal',function(s)s.clock=591.567 end},
})do
    test(case[1],function()
        local s=scene()
        assert(s.roam.GetDesire()==1.10)
        s.bot.v.mode,s.bot.v.target=16,nil
        case[2](s)
        s.roam.Think()
        assert(#s.actions==0 and not s.bot.publicLaneRetreat)
    end)
end
for _,case in ipairs({
    {'deadline',function(s,leg)s.clock=leg.deadline end},
    {'completion radius',function(s,leg)s.bot.v.x,s.bot.v.y=leg.destination.x+96,leg.destination.y end},
    {'loss of movement',function(s)s.bot.v.action=0 end},
    {'new target',function(s)s.bot.v.target=s.target end},
    {'safe again',function(s)s.bot.v.hp=900 end},
    {'contact gone',function(s)s.enemies={}end},
    {'blocked route',function(s)s.env.IsLocationPassable=function()return false end end},
    {'new spell',function(s)s.bot.v.casting=true end},
}) do
    test(case[1],function()
        local s,leg=follow()
        case[2](s,leg)
        local r=shared.pending(s,leg)
        assert(#s.movements()==1)
        if s.j.CanNotUseAction(s.bot) or s.bot:IsRooted() or s.j.IsAttacking(s.bot) or s.bot:GetCurrentActiveAbility() then
            local n=#s.actions;s.roam.Think();assert(#s.actions==n)
        end
    end)
end
test('emergency owns one shared safety leg without a pursuit victim',function()
    local s=late()
    s.bot.v.target=nil
    assert(s.roam.GetDesire()==1.25)
    s.roam.Think()
    assert(#s.movements()==1 and s.bot.publicLaneRetreat.sideSafety)
end)
test('losing tower sight does not erase a still visible crossfire exit',function()
 local s=scene();assert(s.roam.GetDesire()==1.10);s.bot.v.mode,s.bot.v.target=16,nil
 fogTower(s);s.roam.Think();assert(#s.movements()==1 and s.bot.publicLaneRetreat.meleePursuit)
end)

local pursuitNegatives={
 {'one current threat',function(s)s.r388risk.heroThreatSources={[s.target]=true}end},
 {'second threat hidden',function(s)
   s.wk.v.hidden=true;s.wk.GetTeam,s.wk.GetLocation,s.wk.GetHealth=forbidden,forbidden,forbidden
 end},
 {'source aliases not two heroes',function(s)s.j.GetObservedSourceKey=function()return 'one-source'end end},
 {'reserve equality',function(s)s.bot.v.hp=882 end},
 {'enough remaining reserve',function(s)s.r388risk.damage=400 end},
 {'one-hit victim',function(s)s.target.v.hp=85 end},
 {'already in reach',function(s)s.target.v.x,s.target.v.y=s.bot.v.x+180,s.bot.v.y end},
 {'ranged form',function(s)s.bot.v.range=326 end},
 {'committed creep shot',function(s)s.bot.v.attackTarget=s.nearby[1]end},
 {'attack windup',function(s)s.bot.v.activity=1503 end},
 {'own cast',function(s)s.bot.v.casting=true end},
 {'own channel',function(s)s.bot.v.channel=true end},
 {'own queue',function(s)s.bot.v.queued=1 end},
 {'rooted',function(s)s.bot.v.rooted=true end},
 {'no lane wave',function(s)s.nearby={}end},
 {'no safe segment',function(s)s.env.IsLocationPassable=function()return false end end},
 {'middle lane',function(s)s.bot.GetAssignedLane=function()return 2 end end},
 {'opening expired',function(s)s.clock=600 end},
 {'no actual recent harm',function(s)s.bot.v.recentDamage=false end},
 {'ordinary laning mode',function(s)s.bot.v.mode=1 end},
}
for _,case in ipairs(pursuitNegatives)do
 test('R388 crossfire boundary '..case[1],function()
  local s=r388();case[2](s);local emergency,risk=s.j.ShouldDisengageLane(s.bot)
  assert(not emergency and #s.actions==0);shared.ordinary(s,risk)
  assert(not s.bot.publicLaneRetreat) -- querying cannot create a lease
 end)
end

test('R388 second visible source can disappear before selected Think',function()
 local s=r388();assert(s.roam.GetDesire()==1.10)
 s.bot.v.mode,s.bot.v.target=16,nil;s.wk.v.hidden=true
 s.wk.GetTeam,s.wk.GetLocation,s.wk.GetHealth=forbidden,forbidden,forbidden
 s.roam.Think();assert(#s.actions==0 and not s.bot.publicLaneRetreat)
end)

test('R388 fresh selected pursuit cannot replace a different target',function()
 local s=r388();assert(s.roam.GetDesire()==1.10)
 s.bot.v.mode,s.bot.v.target=16,s.wk
 s.roam.Think();assert(#s.actions==0 and not s.bot.publicLaneRetreat)
end)

local function startR388()
 local s=r388();assert(s.roam.GetDesire()==1.10)
 s.clock=s.clock+.033;s.bot.v.mode,s.bot.v.target=16,nil;s.roam.Think()
 assert(#s.movements()==1);s.bot.v.action=2;return s,assert(s.bot.publicLaneRetreat)
end

test('R388 active leg polling neither reissues nor renews its original deadline',function()
 local s,leg=startR388();local deadline=leg.deadline
 s.clock=s.clock+.1
 for i=1,5 do assert(s.roam.GetDesire()==1.10);s.roam.Think();assert(#s.movements()==1 and leg.deadline==deadline)end
end)

test('R388 expired pursuit leg rechecks common survival without renewing the bid',function()
 local s,leg=startR388();s.clock=leg.deadline
 local r=shared.pending(s,leg)
 assert(r.reentryLeg=='expired' and r.laneExit and #s.movements()==1)
end)

test('R388 real arrival rechecks common survival before release',function()
 local s,leg=startR388();s.clock=s.clock+.1;s.bot.v.x,s.bot.v.y=leg.destination.x,leg.destination.y
 local r=shared.pending(s,leg)
 assert(r.reentryLeg=='arrived' and r.laneExit and #s.movements()==1)
end)

test('R389 selected engine Idle action reaches the original retreat writer',function()
 local s=r388();s.env.BOT_ACTION_TYPE_IDLE=1;assert(s.roam.GetDesire()==1.10)
 s.clock=s.clock+.033;s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil
 if s.roam.OnStart then s.roam.OnStart()end
 s.roam.Think();assert(#s.movements()==1,'selected native Idle1 discarded retreat')
end)

test('an extra bid query after cleared target cannot erase a fresh selected retreat',function()
 local s=r388();assert(s.roam.GetDesire()==1.10)
 s.clock=s.clock+.033;s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,0,nil
 if s.roam.OnStart then s.roam.OnStart()end
 assert(s.roam.GetDesire()==1.10,'query erased the fresh selection')
 assert(#s.actions==0);s.roam.Think();assert(#s.movements()==1)
end)

test('actual active queries retain original handoff and receipt times',function()
 local s=r388();local at=s.clock;assert(s.roam.GetDesire()==1.10)
 s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,0,nil
 local receipt
 for _,dt in ipairs({.02,.05,.09,.101})do
  s.clock=at+dt;assert(s.roam.GetDesire()==1.10)
  local selected=s.bot.publicLaneThreat.risk.laneExit;assert(selected.pickedAt==at)
  if dt==.02 then
   assert(selected.selectionHandoff==nil,'receiver mutated the bid observation')
  else
   if receipt then assert(selected.selectionHandoff==receipt)else receipt=assert(selected.selectionHandoff)end
   assert(receipt.enteredAt==at+.02 and not receipt.used)
  end
 end
 s.roam.Think();assert(#s.movements()==1 and receipt.used)
end)

test('R389 cold Idle has no borrowed pursuit selection',function()
 local s=r388();s.env.BOT_ACTION_TYPE_IDLE=1;s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil
 assert(s.roam.GetDesire()==0);s.roam.Think();assert(#s.actions==0)
end)
test('R389 unrelated movement cannot be replaced by a pending handoff',function()
 local s=r388();assert(s.roam.GetDesire()==1.10)
 s.clock=s.clock+.033;s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,2,nil
 assert(s.roam.GetDesire()==0);s.roam.Think();assert(#s.actions==0)
end)
for _,change in ipairs({
 {'queue',function(s)s.bot.v.queued=1 end},
 {'cast',function(s)s.bot.v.casting=true end},
 {'windup',function(s)s.bot.v.activity=1503 end},
})do
 test('R389 re-queried Idle handoff protects new '..change[1],function()
  local s=r388();s.env.BOT_ACTION_TYPE_IDLE=1;assert(s.roam.GetDesire()==1.10)
  s.clock=s.clock+.033;s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil
  assert(s.roam.GetDesire()==1.10);change[2](s);s.roam.Think();assert(#s.actions==0)
 end)
end
test('R389 fresh retreat state can qualify independently of an old pursuit selection',function()
 local s=r388();assert(s.roam.GetDesire()==1.10)
 s.clock=s.clock+.033;s.bot.v.mode,s.bot.v.action,s.bot.v.target=4,0,nil
 assert(s.roam.GetDesire()==1.1);shared.ordinary(s,s.bot.publicLaneThreat.risk)
 assert(#s.actions==0);s.roam.Think();assert(#s.movements()==1)
end)


-- R392 native evidence: selection and OnStart share a game clock,
-- first selected Think may follow0.133s later. No timeout increase.
local function receivedR392()
 local s=r388();s.env.BOT_ACTION_TYPE_IDLE=1;assert(s.roam.GetDesire()==1.10)
 s.receivedAt=s.clock;s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil
 s.roam.OnStart();return s
end
test('R392 receipt survives actual firstThink133ms without changing selection time',function()
 local s=receivedR392();s.clock=s.receivedAt+.133333;s.roam.Think()
 assert(#s.movements()==1 and s.bot.publicLaneRetreat,'native firstThink lost the received selection')
end)
test('R392 receipt survives extra bid before firstThink at133ms',function()
 local s=receivedR392();s.clock=s.receivedAt+.133333;assert(s.roam.GetDesire()==1.10)
 assert(s.bot.publicLaneThreat.risk.laneExit.pickedAt==s.receivedAt)
 s.roam.Think();assert(#s.movements()==1)
end)
test('R392 receipt cannot be fabricated by calling OnStart after old freshness expired',function()
 local s=r388();s.env.BOT_ACTION_TYPE_IDLE=1;assert(s.roam.GetDesire()==1.10)
 s.clock=s.clock+.133333;s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil
 s.roam.OnStart();s.roam.Think();assert(#s.actions==0)
end)
test('R392 receipt missing actual OnStart retains old stale rejection',function()
 local s=r388();assert(s.roam.GetDesire()==1.10);s.clock=s.clock+.133333
 s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil;assert(s.roam.GetDesire()==0);s.roam.Think();assert(#s.actions==0)
end)
test('R392 receipt consumed by blocked firstThink cannot retry after queue clears',function()
 local s=receivedR392();s.clock=s.receivedAt+.133333;s.bot.v.queued=1;s.roam.Think();assert(#s.actions==0)
 s.bot.v.queued=0;s.clock=s.clock+.033333;s.roam.Think();assert(#s.actions==0 and not s.bot.publicLaneRetreat)
end)
test('R392 receipt cannot survive mode end',function()
 local s=receivedR392();s.roam.OnEnd();s.clock=s.receivedAt+.133333;s.roam.Think()
 for _,a in ipairs(s.actions)do assert(a[1]~='move'and a[1]~='clear')end
end)
for _,entry in ipairs({
 {'new target',function(s)s.bot.v.target=s.wk end},
 {'new move',function(s)s.bot.v.action=2 end},
 {'new cast',function(s)s.bot.v.casting=true end},
 {'attack windup',function(s)s.bot.v.activity=1503 end},
 {'hidden second source',function(s)s.wk.v.hidden=true;s.wk.GetLocation,s.wk.GetHealth=forbidden,forbidden end},
 {'unsafe route',function(s)s.env.IsLocationPassable=function()return false end end},
})do
 test('R392 receipt still rechecks '..entry[1],function()
  local s=receivedR392();s.clock=s.receivedAt+.133333;entry[2](s);s.roam.Think();assert(#s.actions==0 and not s.bot.publicLaneRetreat)
 end)
end


test('R392 receipt stays consumed after blocked firstThink and a fresh bid query',function()
 local s=receivedR392();s.clock=s.receivedAt+.133333;s.bot.v.queued=1;s.roam.Think();s.bot.v.queued=0
 s.clock=s.clock+.033333;assert(s.roam.GetDesire()==0);s.roam.Think();assert(#s.actions==0)
end)
test('R392 OnStart outside actual selected mode cannot mint receipt',function()
 local s=r388();assert(s.roam.GetDesire()==1.1);s.roam.OnStart();s.clock=s.clock+.133333
 s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil;s.roam.Think();assert(#s.actions==0)
end)
test('R392 OnStart receives a private copy and cannot renew it by repeated entry',function()
 local s=r388();assert(s.roam.GetDesire()==1.1);local original=s.bot.publicLaneThreat.risk.laneExit;local at=s.clock
 s.env.BOT_ACTION_TYPE_IDLE=1;s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil;s.roam.OnStart()
 assert(original.selectionHandoff==nil and original.pickedAt==at)
 s.clock=at+.133333;s.roam.OnStart();assert(s.roam.GetDesire()==1.1)
 local token=s.bot.publicLaneThreat.risk.laneExit.selectionHandoff
 assert(token.enteredAt==at and token.pickedAt==at and not token.used)
 s.roam.Think();assert(token.used and #s.movements()==1)
end)
test('R392 admitted tower pursuit also survives firstThink133ms',function()
 local s=scene();assert(s.roam.GetDesire()==1.1);s.env.BOT_ACTION_TYPE_IDLE=1
 s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil;s.roam.OnStart();s.clock=s.clock+.133333;s.roam.Think();assert(#s.movements()==1)
end)

test('R392 dead firstThink consumes admission before any later live callback',function()
 local s=receivedR392();s.clock=s.receivedAt+.133333;s.bot.v.dead=true;s.roam.Think();assert(#s.actions==0)
 s.bot.v.dead=false;s.clock=s.clock+.033333;s.roam.Think();assert(#s.actions==0 and not s.bot.publicLaneRetreat)
end)

-- R403 502.633: recorded own position/HP/max/range, target distance,
-- total risk and tower origin/range. Exact same-tick actor action and target
-- coordinates were not logged: uncommitted ATTACK is a counterfactual input
-- consistent with earlier498/500 actor samples; target is placed east at the
-- recorded507.235 distance. Damage split/route/cooldown are not a replay.
local function r403Tower()
 local s=scene();local b=s.bot.v;s.clock=502.633;s.game=653.700
 b.name,b.pid='npc_dota_hero_warlock',4
 b.x,b.y,b.hp,b.maxhp,b.range,b.damage=-5025,5551,594,840,600,65
 b.mode,b.action,b.activity,b.recentDamage=2,4,1502,false
 s.target=s.unit{hero=true,team=3,pid=7,name='npc_dota_hero_skeleton_king',x=-4517.765,y=5551,hp=271,maxhp=1010,range=150,damage=79}
 b.target=s.target;s.enemies={s.target};s.nearby={s.unit{pid=-1,team=3,x=-5100,y=5500,hp=251}}
 local risk=s.j.GetVisibleThreatBudget(s.bot,3)
 risk.damage,risk.heroDamage,risk.towerDamage,risk.minionDamage,risk.projectileDamage=409,135,223,51,74
 risk.lethal,risk.disengage=false,false
 s.realBudget=s.j.GetVisibleThreatBudget;s.j.GetVisibleThreatBudget=function()return risk end;s.r403risk=risk
 return s
end
test('R403 ranged tower pressure exits before first hero hit',function()
 local s=r403Tower();assert(s.env.GetUnitToUnitDistance(s.target,s.tower)>s.tower:GetAttackRange())
 assert(s.roam.GetDesire()==1.10,'ranged in-range tower pursuit spent survival reserve')
 assert(s.bot.publicLaneThreat.risk.laneExit.reason=='tower-pursuit' and #s.actions==0)
end)
test('R403 melee tower pressure also ignores victim protection and recent hero hit',function()
 local s=r403Tower();s.bot.v.range=150
 assert(s.roam.GetDesire()==1.10,'melee tower pursuit waited for a hero hit')
 assert(s.bot.publicLaneThreat.risk.laneExit.reason=='tower-pursuit')
end)

for _,range in ipairs({150,326,400,600})do
 test('R403 tower pressure accepts attack range '..range,function()
  local s=r403Tower();s.bot.v.range=range;assert(s.roam.GetDesire()==1.10)
 end)
end
test('R403 tower pressure does not require any hero damage',function()
 local s=r403Tower();s.r403risk.heroDamage=0;assert(s.roam.GetDesire()==1.10)
end)
test('tower target lock loss cannot erase an already dangerous pursuit',function()
 local s=r403Tower();s.r403risk.towerDamage=0
 assert(s.roam.GetDesire()==1.10 and s.bot.publicLaneThreat.risk.laneExit.reason=='tower-pursuit')
end)
test('R403 repeated selection cannot issue or extend a leg',function()
 local s=r403Tower();for i=1,4 do assert(s.roam.GetDesire()==1.10)end
 assert(#s.actions==0 and not s.bot.publicLaneRetreat)
end)
test('R403 firstThink receives and executes through the original writer once',function()
 local s=r403Tower();assert(s.roam.GetDesire()==1.10)
 s.env.BOT_ACTION_TYPE_IDLE=1;s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil;s.roam.OnStart()
 s.clock=s.clock+.133333;s.roam.Think();local leg=assert(s.bot.publicLaneRetreat)
 assert(#s.movements()==1 and leg.meleePursuit and not s.bot.publicLaneThreat.risk.sideLaneRetreatRouting)
 local deadline=leg.deadline;s.bot.v.action=2
 for i=1,3 do s.clock=s.clock+.033333;assert(s.roam.GetDesire()==1.10);s.roam.Think()end
 assert(#s.movements()==1 and s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
end)
test('tower approach segment cannot cross danger between two safe endpoints',function()
 local s=r403Tower();s.bot.v.x,s.bot.v.y=-900,0;s.tower.v.x,s.tower.v.y=0,0
 s.target.v.x,s.target.v.y=1400,0;s.nearby[1].v.x,s.nearby[1].v.y=-850,0
 local point=s.j.GetLocationTowardDistanceLocation(s.bot,s.target:GetLocation(),1700)
 assert(s.env.GetUnitToLocationDistance(s.tower,point)>732 and s.env.GetUnitToUnitDistance(s.tower,s.bot)>732)
 assert(s.roam.GetDesire()==1.10)
end)
test('tower physical hull contact boundary belongs to exposure',function()
 local s=r403Tower();s.bot.v.x,s.bot.v.y=-5275,5304
 s.target.v.x,s.target.v.y=-4775,5304
 assert(s.env.GetUnitToUnitDistance(s.tower,s.bot)==732 and s.roam.GetDesire()==1.10)
end)
local towerNegatives={
 {'outside actual contact boundary',function(s)s.bot.v.x,s.bot.v.y=-5275,5303;s.target.v.x,s.target.v.y=-4775,5303 end},
 {'unknown hull falls back to panel range',function(s)s.bot.v.x,s.bot.v.y=-5275,5320;s.target.v.x,s.target.v.y=-4775,5320;s.tower.GetBoundingRadius=nil end},
 {'recent hero hit alone cannot broaden ranged crossfire',function(s)s.towers={};s.r403risk.towerDamage=0;s.bot.v.recentDamage=true end},
 {'reserve boundary',function(s)s.bot.v.hp=661 end},
 {'safe one-shot',function(s)s.target.v.hp=65 end},
 {'no wave',function(s)s.nearby={}end},
 {'displaced wave',function(s)s.env.GetAmountAlongLane=function()return{distance=601}end end},
 {'no passable withdrawal',function(s)s.env.IsLocationPassable=function()return false end end},
 {'no tower',function(s)s.towers={}end},
 {'hidden tower',fogTower},
 {'destroyed tower',function(s)s.tower.v.dead=true end},
 {'friendly tower',function(s)s.tower.v.team=2 end},
 {'hidden target',fogTarget},
 {'illusion',function(s)s.target.v.modifiers={modifier_illusion=true}end},
 {'ordinary move',function(s)s.bot.v.action=2 end},
 {'actual attack target',function(s)s.bot.v.attackTarget=s.target end},
 {'attack windup',function(s)s.bot.v.activity=1503 end},
 {'imminent creep shot',function(s)s.nearby[1].v.hp=40 end},
 {'casting',function(s)s.bot.v.casting=true end},
 {'channeling',function(s)s.bot.v.channel=true end},
 {'item in use',function(s)s.bot.v.using=true end},
 {'queued action',function(s)s.bot.v.queued=1 end},
 {'pre-cast',function(s)s.bot.GetCurrentActiveAbility=function()return{IsInAbilityPhase=function()return true end}end end},
 {'root',function(s)s.bot.v.rooted=true end},
 {'mid',function(s)s.bot.GetAssignedLane=function()return 2 end end},
 {'deadline600',function(s)s.clock=600 end},
}
for _,case in ipairs(towerNegatives)do
 test('R403 preserves '..case[1],function()
  local s=r403Tower();case[2](s);local emergency,risk=s.j.ShouldDisengageLane(s.bot)
  assert(not emergency and #s.actions==0);shared.ordinary(s,risk)
 end)
end

-- R410: the 576.033 attack handle was live, activity 1500, not a windup.
-- The second budget is a controlled alternative, not a recorded future.
local function r410()
 local s=r403Tower();local b=s.bot.v
 s.clock,s.game=576.033,726.600
 b.x,b.y,b.hp,b.maxhp,b.range,b.activity=-5329,5509,798,880,600,1500
 b.last,b.interval,b.point,b.speed,b.regen=725.8,1.518,.3,1,5
 b.attackTarget=s.target;s.target.v.x,s.target.v.y,s.target.v.hp=-4987,5509,287
 s.nearby[1].v.x,s.nearby[1].v.y=-5460,5510
 local z=s.r403risk
 z.damage,z.heroDamage,z.towerDamage,z.minionDamage,z.projectileDamage=518,221,219,78,0
 s.alternative={damage=591,towerDamage=292}
 s.j.GetVisibleThreatBudget=function(bot,window,aim,lane)
  if window<=3 then return z end
  assert(lane and not aim);s.window=window;return s.alternative
 end
 return s
end
test('R410 actual budget charges a distinct additional tower shot',function()
 local s=r410();s.j.GetVisibleThreatBudget=s.realBudget
 s.tower.v.attackTarget=s.bot;s.tower.v.damage=73;s.tower.v.point=.6;s.tower.v.interval=.9/1.1
 s.target.v.range=400;s.target.v.damage=145;s.target.v.interval=1.4;s.target.v.point=.4
 local short=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
 local long=s.j.GetVisibleThreatBudget(s.bot,3.718,nil,true)
 assert(short.towerDamage==219 and long.towerDamage==292,short.towerDamage..'/'..long.towerDamage)
 assert(short.damage<=534 and long.damage>538,short.damage..'/'..long.damage)
 assert(s.roam.GetDesire()==1.10 and s.bot.publicLaneThreat.risk.laneExit.reason=='tower-pursuit')
end)
test('R410 withdraw during cooldown with locked hero and tower',function()
 local s=r410();assert(s.roam.GetDesire()==1.10)
 assert(math.abs(s.window-3.718)<.001 and s.bot.publicLaneThreat.risk.laneExit.reason=='tower-pursuit')
 assert(#s.actions==0 and s.r403risk.damage==518)
end)
test('R410 clear on mode entry then issue one screened withdrawal',function()
 local s=r410();assert(s.roam.GetDesire()==1.10)
 s.env.BOT_ACTION_TYPE_IDLE=1;s.bot.v.mode,s.bot.v.action,s.bot.v.target,s.bot.v.attackTarget=16,1,nil,nil
 s.roam.OnStart();s.clock=s.clock+.1;s.game=s.game+.1;s.roam.Think()
 assert(#s.movements()==1 and s.bot.publicLaneRetreat)
end)
for _,case in ipairs({
 {'reversed clock',function(s)s.clock=s.clock-.2;s.game=s.game-.2 end},
 {'new target',function(s)s.bot.v.target=s.wk end},
 {'tower gone',function(s)s.tower.v.dead=true end},
 {'recovery ended',function(s)s.bot.v.last=s.game-2 end},
 {'hero gone',function(s)s.target.v.hidden=true end},
 {'new spell',function(s)s.bot.v.casting=true end},
 {'new attack windup',function(s)s.bot.v.activity=1503;s.bot.v.cycle=0 end},
 {'healed before move',function(s)s.bot.v.hp=876 end},
 {'no further tower shot',function(s)s.alternative.towerDamage=219 end},
})do
 test('R410 release before first move: '..case[1],function()
  local s=r410();assert(s.roam.GetDesire()==1.10)
  s.env.BOT_ACTION_TYPE_IDLE=1;s.bot.v.mode,s.bot.v.action,s.bot.v.target,s.bot.v.attackTarget=16,1,nil,nil
  s.roam.OnStart();s.clock=s.clock+.1;s.game=s.game+.1;case[2](s);s.roam.Think()
  assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
 end)
end
test('R410 stale before OnStart does not create a new receipt',function()
 local s=r410();assert(s.roam.GetDesire()==1.10)
 s.clock=s.clock+.133333;s.game=s.game+.133333
 s.env.BOT_ACTION_TYPE_IDLE=1;s.bot.v.mode,s.bot.v.action,s.bot.v.target,s.bot.v.attackTarget=16,1,nil,nil
 s.roam.OnStart();s.roam.Think();assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
end)
test('R410 delayed first Think rechecks the actual attack clock',function()
 local s=r410();assert(s.roam.GetDesire()==1.10)
 s.env.BOT_ACTION_TYPE_IDLE=1;s.bot.v.mode,s.bot.v.action,s.bot.v.target,s.bot.v.attackTarget=16,1,nil,nil
 s.roam.OnStart();s.clock=s.clock+1;s.game=s.game+1
 s.roam.Think();assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
end)
test('R410 recheck genuine focus loss before first move',function()
 local s=r410();assert(s.roam.GetDesire()==1.10)
 s.env.BOT_ACTION_TYPE_IDLE=1;s.bot.v.mode,s.bot.v.action,s.bot.v.target,s.bot.v.attackTarget=16,1,nil,nil
 s.roam.OnStart();s.r403risk.towerDamage=0;s.clock=s.clock+.1;s.game=s.game+.1;s.roam.Think()
 assert(#s.movements()==0)
end)
for _,case in ipairs({
 {'real windup',function(s)s.bot.v.activity=1503;s.bot.v.cycle=0 end},
 {'no additional shot',function(s)s.alternative.towerDamage=219 end},
 {'longer budget remains safe',function(s)s.alternative.damage=530 end},
 {'regen protects boundary',function(s)s.alternative.damage=537 end},
 {'no current focus',function(s)s.r403risk.towerDamage=0 end},
 {'no hostile hero damage',function(s)s.r403risk.heroDamage=0 end},
 {'no recovery',function(s)s.bot.v.last=710 end},
 {'future clock',function(s)s.bot.v.last=730 end},
 {'zero attack speed',function(s)s.bot.v.speed=0 end},
 {'invisible target',fogTarget},
 {'hidden tower',fogTower},
 {'missing target',function(s)s.bot.v.target=nil end},
 {'different attack',function(s)s.bot.v.attackTarget=s.nearby[1]end},
 {'no committed followup',function(s)s.bot.v.attackTarget=nil end},
 {'kill shot',function(s)s.target.v.hp=35 end},
 {'ready creep',function(s)s.nearby[1].v.hp=30 end},
 {'ability',function(s)s.bot.v.casting=true end},
 {'channel',function(s)s.bot.v.channel=true end},
 {'queue',function(s)s.bot.v.queued=1 end},
 {'rooted',function(s)s.bot.v.rooted=true end},
 {'outside range',function(s)s.target.v.x=-4400 end},
 {'no safe route',function(s)s.env.IsLocationPassable=function()return false end end},
})do
 test('R410 protect '..case[1],function()
  local s=r410();case[2](s);local emergency,risk=s.j.ShouldDisengageLane(s.bot)
  assert(not emergency and #s.actions==0);shared.ordinary(s,risk)
 end)
end

-- R424 199.067. Positions and HP are sampled. Synthetic attack and
-- public control data model a healthy solo approach, not exact cooldowns.
local function solo424()
 local s=scene()
 s.clock=199.067
 local b=s.bot.v
 b.x,b.y,b.hp,b.maxhp,b.target=-5968,5111,847,920,s.wk
 b.recentDamage=false
 s.wk.v.x,s.wk.v.y,s.wk.v.hp=-5645,5709,442
 s.wk.v.boundRadius,b.boundRadius=24,24
 s.wk:GetAbilityInSlot(0).special.AbilityCastRange=525
 s.enemies={s.wk}
 s.friendly=s.nearby;s.nearby={}
 s.friendly[1].v.team,s.friendly[1].v.x,s.friendly[1].v.y=2,-5878,5240
 return s
end
test('R424 recognize exposed first contact while healthy',function()
 local s=solo424()
 local panic,r=s.j.ShouldDisengageLane(s.bot)
 assert(not panic and r.towerDamage==0 and 847-r.damage>276)
 assert(r.laneExit and r.laneExit.reason=='tower-pursuit' and #s.actions==0)
end)
test('R424 recheck and submit once after mode handoff',function()
 local s=solo424()
 assert(s.roam.GetDesire()==1.10)
 s.clock,s.bot.v.mode,s.bot.v.target=199.1,16,nil
 s.roam.Think()
 assert(#s.movements()==1 and s.bot.publicLaneRetreat)
end)
test('R424 no stale move after losing mana at handoff',function()
 local s=solo424()
 assert(s.roam.GetDesire()==1.10)
 s.clock,s.bot.v.mode,s.bot.v.target,s.wk.v.mana=199.1,16,nil,0
 s.roam.Think()
 assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
end)
for _,case in ipairs({
 {'no control mana',function(s)s.wk.v.mana=0 end},
 {'slower control',function(s)s.wk:GetAbilityInSlot(0).special.AbilityCastPoint=3 end},
 {'stunned defender',function(s)s.wk.v.stunned=true end},
 {'tower out of reach',function(s)s.tower.v.y=6500 end},
 {'healthy already inside',function(s)s.tower.v.range=1200 end},
 {'visible ally',function(s)s.allies={s.unit{team=2,hero=true,pid=4,x=-6000,y=5150}} end},
 {'two hits',function(s)s.wk.v.hp=170 end},
 {'creep in reach',function(s)s.nearby={s.unit{pid=-1,team=3,x=-5968,y=5120,hp=20}} end},
 {'locked',function(s)s.bot.v.attackTarget=s.wk end},
 {'windup',function(s)s.bot.v.activity=1503;s.bot.v.cycle=.01 end},
 {'queued',function(s)s.bot.v.queued=1 end},
 {'cast',function(s)s.bot.v.casting=true end},
 {'no wave',function(s)s.friendly={} end},
 {'no route',function(s)s.env.IsLocationPassable=function()return false end end},
 {'fog tower',fogTower},
 {'hidden victim',function(s)s.target=s.wk;fogTarget(s)end},
 {'ranged',function(s)s.bot.v.range=400 end},
 {'observed release',function(s)
    s.j.GetVisibleThreatBudget(s.bot,3)
    s.clock=199.083
    s.bot.v.projectiles={{caster=s.wk,ability=s.wk:GetAbilityInSlot(0),is_attack=false,location=s.wk:GetLocation()}}
    s.j.GetVisibleThreatBudget(s.bot,3)
    s.clock,s.bot.v.projectiles=199.1,{}
    s.j.GetVisibleThreatBudget(s.bot,3)
    assert(s.bot.publicInterruptCasts.sources[s.j.GetObservedSourceKey(s.bot,s.wk)].untilReady.skeleton_king_hellfire_blast)
 end},
}) do
 test('R424 protect '..case[1],function()
  local s=solo424();case[2](s)
  local panic,r=s.j.ShouldDisengageLane(s.bot)
  assert(not panic and not r.laneExit and #s.actions==0)
 end)
end

-- R449: the upper tower is already shooting, but the visible victim
-- cannot be reached even if it stops. Enemy positions between samples,
-- tower geometry and the split of the observed 190 budget are synthetic.
local function farWalk()
 local s=r403Tower()
 local b=s.bot.v
 s.clock,s.game=230.933,381.700
 b.name,b.x,b.y,b.hp,b.maxhp,b.move,b.range='npc_dota_hero_dragon_knight',-5752,5335,920,920,310,150
 s.target.v.x,s.target.v.y,s.target.v.hp=-3881,5335,354
 s.tower.v.attackTarget=s.bot
 s.env.BOT_ACTION_TYPE_IDLE=1
 local r=s.r403risk
 r.damage,r.heroDamage,r.towerDamage,r.minionDamage,r.projectileDamage=190,0,190,0,126
 r.heroThreatSources={};r.heroPlans={}
 return s
end
local function chosen(s)
 assert(s.roam.GetDesire()==1.10,'no tower withdrawal')
 local x=s.bot.publicLaneThreat.risk.laneExit
 assert(x and x.reason=='unreachable-pursuit' and x.lostTarget==s.target)
 assert(#s.actions==0)
 s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil
 s.roam.OnStart();s.clock=s.clock+.1;s.game=s.game+.1
end
test('R449 retreat under tower before waiting for low HP',function()
 local s=farWalk();chosen(s);s.roam.Think()
 assert(#s.movements()==1 and s.bot.publicLaneRetreat)
 assert(s.env.GetUnitToLocationDistance(s.tower,s.movements()[1])>s.env.GetUnitToUnitDistance(s.tower,s.bot))
end)
test('R449 hold only while still targeted then resume a nearby shot',function()
 local s=farWalk();chosen(s);s.roam.Think()
 local leg=assert(s.bot.publicLaneRetreat)
 s.bot.v.x=s.bot.v.x-45;s.bot.v.action=2
 s.clock=s.clock+.15;s.game=s.game+.15
 s.nearby[1].v.x,s.nearby[1].v.y,s.nearby[1].v.hp=s.bot.v.x+70,s.bot.v.y,30
 s.roam.GetDesire()
 assert(s.bot.publicLaneRetreat==leg and s.r403risk.laneExit)
 s.tower.v.attackTarget=nil;s.r403risk.towerDamage=0;s.r403risk.damage=0
 s.clock=s.clock+.15;s.game=s.game+.15
 s.roam.GetDesire()
 assert(not s.bot.publicLaneRetreat and s.r403risk.reentryOutcome=='release-ready-creep')
end)
test('R449 second reversal',function()
 local s=farWalk()
 s.bot.v.x,s.bot.v.y,s.bot.v.hp=-5380,5301,709
 s.target.v.x,s.target.v.y,s.target.v.hp=-3783,5617,264
 chosen(s);s.roam.Think();assert(#s.movements()==1)
end)
test('R449 one unit beyond optimistic contact',function()
 local s=farWalk();s.target.v.x=s.bot.v.x+1131;chosen(s)
end)
test('R449 actual tower damage budget',function()
 local s=farWalk();s.j.GetVisibleThreatBudget=s.realBudget
 s.tower.v.damage,s.tower.v.point,s.tower.v.interval=63,.6,.83
 s.bot.v.x,s.bot.v.y=-5500,5410
 chosen(s)
end)
for _,c in ipairs({
 {'real windup',function(s)s.bot.v.activity=1503;s.bot.v.cycle=.01 end},
 {'ready last hit',function(s)s.nearby[1].v.x,s.nearby[1].v.y,s.nearby[1].v.hp=s.bot.v.x+70,s.bot.v.y,30 end},
 {'tower now on ally',function(s)s.tower.v.attackTarget=s.nearby[1]end},
 {'projectiles only',function(s)s.r403risk.towerDamage=0 end},
 {'tower hidden',function(s)s.tower.v.hidden=true end},
 {'walking away',function(s)s.target.v.x=-7800 end},
 {'contact in current horizon',function(s)s.target.v.x=s.bot.v.x+1130 end},
 {'allied ranged support in reach',function(s)s.bot.v.range=600;s.target.v.x=s.bot.v.x+625 end},
 {'local target',function(s)s.target.v.x=s.bot.v.x+130 end},
 {'target coming closer',function(s)s.target.v.x=s.bot.v.x+385 end},
 {'cast started',function(s)s.bot.v.casting=true end},
 {'queued interrupt',function(s)s.bot.v.queued=1 end},
 {'different attack lock',function(s)s.bot.v.attackTarget=s.nearby[1] end},
 {'already withdrawing',function(s)s.bot.v.mode=17 end},
 {'not attacking',function(s)s.bot.v.action=2 end},
 {'unknown move speed',function(s)s.bot.v.move=0 end},
 {'not a hero',function(s)s.bot.v.target=s.nearby[1] end},
 {'after lanes',function(s)s.clock=601 end},
}) do
 test('R449 preserve '..c[1],function()
  local s=farWalk();c[2](s);s.roam.GetDesire()
  local r=s.bot.publicLaneThreat
  assert(not r or not r.risk.laneExit or r.risk.laneExit.reason~='unreachable-pursuit')
 end)
end
for _,c in ipairs({
 {'retarget',function(s)s.bot.v.target=s.wk end},
 {'lost vision',function(s)s.target.v.hidden=true end},
 {'tower broke lock',function(s)s.tower.v.attackTarget=nil;s.r403risk.towerDamage=0 end},
 {'target reached',function(s)s.target.v.x=s.bot.v.x+123 end},
 {'queued spell',function(s)s.bot.v.queued=1 end}
}) do
 test('R449 recheck '..c[1],function()
  local s=farWalk();chosen(s);c[2](s);s.roam.Think()
  assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
 end)
end

-- R456 360.6 / 361.3. Match positions, distance to victim, 183 tower
-- budget and 61 projectile budget. The intervening lock gap is a
-- controlled input, not a claim about the exact release tick.
local function gap456(fog)
 local s=farWalk();local b=s.bot.v
 s.clock,s.game,b.pid=361.133,516.133,3
 b.x,b.y,b.hp,b.maxhp,b.move=-5790,5355,924,980,355
 s.target.v.x,s.target.v.y=-4102,5355
 local r=s.r403risk;r.damage,r.towerDamage,r.minionDamage,r.projectileDamage=267,183,84,0
 s.nearby={}
 if fog then
  s.target.v.hidden=true;b.action=2
  assert(s.roam.GetDesire()==1.10)
  assert(s.bot.publicLaneThreat.risk.laneExit.reason=='lost-pursuit')
  b.mode,b.action,b.target=16,1,nil;s.roam.OnStart()
 else chosen(s) end
 s.roam.Think()
 local leg=assert(s.bot.publicLaneRetreat)
 assert(#s.movements()==1)
 b.action,b.activity,b.x,b.y=2,1502,-5791,5344
 s.tower.v.attackTarget=nil
 r.damage,r.towerDamage,r.projectileDamage=145,0,61
 s.clock,s.game=s.clock+.2,s.game+.2
 return s,leg
end
local function keepsLeg(s,leg)
 local deadline=leg.deadline
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(s.bot.publicLaneRetreat==leg and r.laneExit and r.laneExit.reason=='finish-retreat-leg','premature release')
 assert(leg.deadline==deadline and #s.movements()==1)
end
local function releaseLeg(s)
 s.j.ShouldDisengageLane(s.bot)
 assert(not s.bot.publicLaneRetreat,'unnecessary hold')
end
for _,fog in ipairs({false,true})do
 local prefix=fog and 'lost ' or 'far '
 for _,change in ipairs({
  {'between shots',function()end},
  {'no projectile',function(s)s.r403risk.damage,s.r403risk.projectileDamage=84,0 end},
  {'unobserved tower',function(s)s.towers={}end},
  {'hidden tower',function(s)
    s.tower.v.hidden=true
    s.tower.GetAttackTarget=function()error('private focus')end
    s.tower.GetLocation=function()error('private tower location')end
   end},
  {'unrelated tower',function(s)
    s.towers={s.unit{tower=true,building=true,team=3,x=-4011,y=5433,attackTarget=s.unit{team=2}}}
   end},
  {'other target hidden',function(s)
    local u=s.unit{team=2,hidden=true};u.IsAlive=function()error('private target')end
    s.tower.v.attackTarget=u
   end},
  {'other target dead',function(s)
    local u=s.unit{team=2};u.IsAlive=function()return false end
    s.tower.v.attackTarget=u
   end},
  {'live focus returns',function(s)
    s.tower.v.attackTarget=s.bot;s.r403risk.towerDamage=183
   end},
  {'sideways progress only',function(s)s.bot.v.x,s.bot.v.y=-5680,5241 end},
 })do
  test('R456 keep '..prefix..change[1],function()
   local s,leg=gap456(fog);change[2](s);keepsLeg(s,leg)
  end)
 end
 for _,change in ipairs({
  {'visible creep tank',function(s)s.tower.v.attackTarget=s.unit{team=2}end},
  {'visible ally tank with refreshed tower',function(s)
    s.towers={s.unit{tower=true,building=true,team=3,x=-5275,y=6036,attackTarget=s.unit{team=2,hero=true,pid=4}}}
   end},
  {'cleared edge',function(s)s.bot.v.y=5030;s.towers={}end},
  {'arrived',function(s,l)s.bot.v.x,s.bot.v.y=l.destination.x,l.destination.y end},
  {'deadline',function(s,l)s.clock=l.deadline end},
  {'ready last hit',function(s)s.nearby={s.unit{pid=-1,team=3,x=-5730,y=5344,hp=20}} end},
 })do
  test('R456 release '..prefix..change[1],function()
   local s,leg=gap456(fog);change[2](s,leg);releaseLeg(s)
  end)
 end
end
test('R456 no duplicate writer while walking',function()
 local s,leg=gap456()
 local at,deadline=leg.started,leg.deadline
 for i=1,3 do
  s.clock=s.clock+.1;s.game=s.game+.1
  assert(s.roam.GetDesire()==1.10);s.roam.Think()
  assert(s.bot.publicLaneRetreat==leg and leg.deadline==deadline and leg.started==at)
 end
 assert(#s.movements()==1)
end)
test('R456 new attack cannot overwrite leg in tower gap',function()
 local s,leg=gap456();local b=s.bot.v
 b.mode,b.action,b.target=2,4,s.target
 assert(s.roam.GetDesire()==1.10)
 b.mode,b.action=16,1;s.roam.OnStart();s.roam.Think()
 assert(#s.movements()==2 and s.bot.publicLaneRetreat==leg and not b.target)
end)
test('R456 a live lock that moved to another tower still holds',function()
 local s,leg=gap456()
 s.tower.v.attackTarget=s.unit{team=2}
 local t=s.unit{tower=true,building=true,team=3,x=-5350,y=5850,attackTarget=s.bot}
 s.towers={s.tower,t};s.r403risk.towerDamage=183
 keepsLeg(s,leg)
end)
test('R456 the second of two firing towers still has no visible tank',function()
 local s=farWalk()
 local t=s.unit{tower=true,building=true,team=3,x=-5350,y=5850,range=700,attackTarget=s.bot}
 s.towers={s.tower,t};chosen(s);s.roam.Think()
 local leg=assert(s.bot.publicLaneRetreat)
 s.tower.v.attackTarget=s.unit{team=2};t.v.attackTarget=nil
 s.r403risk.towerDamage=0;s.clock=s.clock+.1
 keepsLeg(s,leg)
 t.v.attackTarget=s.unit{team=2};s.clock=s.clock+.1;releaseLeg(s)
end)
test('R456 visible destroyed source releases',function()
 local s=gap456()
 s.tower.IsAlive=function()return false end
 s.tower.GetAttackTarget=function()error('dead source')end
 releaseLeg(s)
end)
test('R456 returning own focus under a fresh wrapper is not a tank',function()
 local s,leg=gap456()
 local b=s.bot.v
 s.tower.v.attackTarget=s.unit{hero=true,team=2,pid=b.pid,name=b.name,x=b.x,y=b.y}
 keepsLeg(s,leg)
end)
test('R456 visible transfer while still in danger cannot release',function()
 local s,leg=gap456()
 s.tower.v.attackTarget=s.unit{team=2};s.r403risk.damage=851
 keepsLeg(s,leg)
end)
test('R456 no cancel of committed spell during clearance',function()
 local s,leg=gap456();s.bot.v.casting=true
 s.roam.Think();assert(s.bot.publicLaneRetreat==leg and #s.movements()==1)
end)
test('R456 no cancel of last hit windup during clearance',function()
 local s,leg=gap456();s.bot.v.activity,s.bot.v.cycle=1503,.01
 s.roam.Think();assert(s.bot.publicLaneRetreat==leg and #s.movements()==1)
end)
print(string.format('Melee pursuit exit: %d passed, %d failed',passed,#failures))
assert(#failures==0,table.concat(failures,' / '))
