-- R368, top, 5:47.000. DK 221/980, 422 from SS, last attack 346.567.
-- 208 three-second risk, 84 from creeps. Nearby unit inputs are fitted
-- from adjacent frames. 110 is a controlled public mana sample between
-- the 109 seen at 346.333 and blast release at 347.133, not a log claim.
local shared=dofile('tests/baseline/side_safety_assertions.lua')
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local ability=dofile('tests/baseline/patch742_fixture.lua')('skeleton_king').ability
local function forbidden() error('private or hidden input') end
local function scene()
    local s=opening()
    s.clock,s.game=347,502.86667
    local e,b=s.env,s.bot.v
    e.BOT_ACTION_TYPE_IDLE=1
    e.GetHeroLevel=function() return 5 end
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT=2,4
    e.BOT_ACTION_TYPE_ATTACK,e.BOT_ACTION_TYPE_NONE,e.DAMAGE_TYPE_MAGICAL=4,0,2
    b.name,b.pid,b.level='npc_dota_hero_dragon_knight',1,5
    b.x,b.y,b.hp,b.maxhp,b.range,b.damage,b.regen=-6081,2808,221,980,150,84,9
    b.point,b.interval,b.speed,b.move,b.last=.43,1.72,1,355,s.game-.433
    b.mode,b.action,b.activity,b.recentDamage=2,4,1502,false
    function s.bot:GetAssignedLane() return e.LANE_TOP end
    function s.bot:IsMagicImmune() return b.magicImmune==true end
    function s.bot:GetCurrentActiveAbility() return b.active end
    function s.bot:GetActualIncomingDamage(d,k) return k==e.DAMAGE_TYPE_MAGICAL and d*.72 or d end
    function s.bot:WasRecentlyDamagedByTower() return false end
    s.j.GetTeamFountain=function() return {x=-7175,y=-6670} end
    s.j.GetLocationTowardDistanceLocation=function(bot,point,step)
        local p=bot:GetLocation()
        local k=step/e.GetUnitToLocationDistance(bot,point)
        return {x=p.x+k*(point.x-p.x),y=p.y+k*(point.y-p.y)}
    end
    s.wk=s.unit{hero=true,team=3,pid=7,name='npc_dota_hero_skeleton_king',level=5,
        x=-6342,y=3150,hp=373,maxhp=1000,mana=110,range=150,point=.46,interval=1.68,damage=52,move=320}
    s.target=s.unit{hero=true,team=3,pid=8,name='npc_dota_hero_shadow_shaman',level=5,
        x=-5770,y=3093,hp=7,maxhp=800,mana=73,range=400,point=.23,interval=1.3,damage=45,disarmed=true,hexed=true}
    s.blast=ability('skeleton_king_hellfire_blast')
    s.blast.level=2
    s.blast.GetCooldownTimeRemaining=forbidden
    for _,u in ipairs({s.wk,s.target}) do
        function u:GetMana() return self.v.mana end
        function u:GetManaRegen() return self.v.manaRegen or 1.2 end
        function u:IsSilenced() return self.v.silenced==true end
        function u:GetCurrentActiveAbility() return self.v.active end
        function u:GetAbilityTarget() return self.v.target end
    end
    function s.wk:GetAbilityInSlot(slot) if slot==0 then return s.blast end end
    s.enemies,b.target={s.wk,s.target},s.target
    local function creep(x,y,hp)
        return s.unit{team=3,pid=-1,x=x,y=y,hp=hp,maxhp=550,attackTarget=s.bot,
            range=100,damage=14,interval=1,point=.3}
    end
    s.nearby={creep(-6182,2702,472),creep(-6174,2907,466)}
    s.attackers=s.nearby
    return s
end

local passed,failed=0,{}
local function test(name,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else failed[#failed+1]=name..': '..tostring(err) end
end
test('only the third hero can hurt us',function()
    local s=scene()
    assert(math.abs(s.env.GetUnitToUnitDistance(s.bot,s.target)-422)<1)
    assert(s.blast:GetManaCost()==110 and s.wk:GetMana()==110)
    assert(s.j.CanKillTarget(s.target,s.bot:GetAttackDamage(),s.env.DAMAGE_TYPE_PHYSICAL))
    local r=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(r.damage==208 and r.minionDamage==84 and r.heroDamage==124,
        r.damage..'/'..r.minionDamage..'/'..r.heroDamage)
    assert(not r.disengage and r.heroThreatSources[s.wk] and not r.heroThreatSources[s.target])
    assert(not s.j.HasLaningCreepShot(s.bot,.1,true))
end)
local function pick(s)
    local emergency,risk=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and not risk.sideLaneRetreatRouting)
    assert(risk.laneExit and risk.laneExit.reason=='control-exposure','missing melee exit')
    assert(risk.channelControl=='skeleton_king_hellfire_blast' and risk.channelArrival>0)
    assert(s.roam.GetDesire()==1.10 and #s.actions==0 and not s.bot.publicLaneRetreat)
end
local function step(s,d)
    s.clock,s.game=s.clock+d,s.game+d
end
local function switch(s,action)
    step(s,.033)
    s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,action,nil
end
for _,action in ipairs({4,0,1}) do
    test('handoff action '..action,function()
        local s=scene()
        pick(s)
        switch(s,action)
        assert(not select(2,s.j.ShouldDisengageLane(s.bot)).laneExit)
        s.roam.Think()
        local leg=assert(s.bot.publicLaneRetreat)
        assert(#s.movements()==1 and s.movements()[1]==leg.destination and not s.bot:GetTarget())
        assert(s.env.GetUnitToLocationDistance(s.wk,leg.destination)>s.env.GetUnitToUnitDistance(s.wk,s.bot))
        local deadline=leg.deadline
        s.bot.v.action=s.env.BOT_ACTION_TYPE_MOVE_TO
        for frame=1,5 do
            step(s,1/30)
            assert(s.roam.GetDesire()==1.10)
            s.roam.Think()
            assert(#s.movements()==1 and s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
        end
        step(s,.3)
        s.bot.v.x,s.bot.v.y=leg.destination.x,leg.destination.y
        local r=shared.pending(s,leg)
        assert(r.laneExit and leg.completed and #s.movements()==1)
        for _,order in ipairs(s.actions) do assert(order[1]=='move' or order[1]=='target') end
    end)
end
local function fog(u)
    u.v.hidden=true
    u.GetHealth,u.GetMana,u.GetLocation,u.GetAbilityInSlot=forbidden,forbidden,forbidden,forbidden
end
local function noExit(s)
    local emergency,risk=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and not risk.laneExit and not s.bot.publicLaneRetreat and #s.actions==0)
end
local function fastHit(s)
    s.target.v.x,s.target.v.y=s.bot.v.x+220,s.bot.v.y
    s.bot.v.last=s.game-3
end
local guards={
    {'no creep focus',function(s) s.attackers={} end},
    {'no wave',function(s) s.nearby={} end},
    {'low exposure',function(s) s.bot.v.hp=700 end},
    {'unseen controller',function(s) fog(s.wk) end},
    {'unseen target',function(s) fog(s.target) end},
    {'needs mana now',function(s) s.wk.v.mana=109 end},
    {'in melee reach',function(s) s.target.v.x,s.target.v.y=s.bot.v.x+150,s.bot.v.y end},
    {'kill beats blast',fastHit},
    {'own windup',function(s) s.bot.v.activity=1503 end},
    {'attack started',function(s) s.bot.v.attackTarget=s.target end},
    {'cast pending',function(s) s.bot.v.active=ability('dragon_knight_dragon_tail');s.bot.v.active.phase=true end},
    {'casting',function(s) s.bot.v.casting=true end},
    {'channeling',function(s) s.bot.v.channel=true end},
    {'queued',function(s) s.bot.v.queued=1 end},
    {'stunned controller',function(s) s.wk.v.stunned=true end},
    {'silenced controller',function(s) s.wk.v.silenced=true end},
    {'spell immunity',function(s) s.bot.v.magicImmune=true end},
    {'control out of range',function(s) s.wk.v.x=-6850 end},
    {'controller casting elsewhere',function(s)
        s.wk.v.active,s.wk.v.target,s.blast.phase=s.blast,s.unit{team=2,pid=4,hero=true},true
    end},
    {'no control',function(s) s.blast.level=0 end},
    {'unrelated attack target',function(s) s.bot.v.attackTarget=s.nearby[1] end},
    {'rooted',function(s) s.bot.v.rooted=true end},
    {'no path',function(s) s.env.IsLocationPassable=function() return false end end},
    {'ordinary move',function(s) s.bot.v.action=2 end},
    {'current last hit',function(s)
        s.nearby[1].v.hp=35
        assert(s.j.HasLaningCreepShot(s.bot,.1,true))
    end},
    {'current deny',function(s)
        s.friendly={s.unit{pid=-1,team=2,x=-6150,y=2820,hp=35,name='npc_dota_creep_goodguys_melee'}}
        assert(s.j.HasLaningCreepShot(s.bot,.1,true))
    end},
    {'spell interrupt underway',function(s)
        s.target.v.channel,s.target.v.modifiers=true,{modifier_teleporting=true}
        s.bot.v.active,s.bot.v.casting=ability('dragon_knight_dragon_tail'),true
    end},
    {'mid',function(s) s.bot.GetAssignedLane=function() return 2 end end},
    {'after lanes',function(s) s.clock=600 end},
}
for _,case in ipairs(guards) do
    test(case[1],function()
        local s=scene()
        case[2](s)
        noExit(s)
    end)
    test('recheck '..case[1],function()
        local s=scene()
        pick(s)
        switch(s,0)
        case[2](s)
        s.roam.Think()
        assert(#s.actions==0 and not s.bot.publicLaneRetreat)
    end)
end
for _,case in ipairs({
    {'changed target',function(s) s.bot.v.target=s.wk end},
    {'expired',function(s) step(s,.15) end},
}) do
    test(case[1],function()
        local s=scene()
        pick(s)
        switch(s,0)
        case[2](s)
        s.roam.Think()
        assert(#s.actions==0 and not s.bot.publicLaneRetreat)
    end)
end
-- The sample before the blocked hit: 345.967 target distance 244;
-- 346.033 attack action with no windup; 346.333 WK mana 109.375.
-- Hexed SS was protected to 346.867. The actual 346.567 attack did
-- not damage SS. Test one visible target, never resolve the real chicken.
local fowl='modifier_shadow_shaman_fowl_play_damage_reduction'
local function protected()
    local s=scene()
    local b,t,w=s.bot.v,s.target.v,s.wk.v
    step(s,-.967)
    b.x,b.y,b.hp,b.last=-6095,2776,224,500.7
    t.x,t.y,t.hp=-6002,3002,3
    t.modifiers,t.modifierDurations={[fowl]=true},{[fowl]=.834}
    w.x,w.y,w.mana,w.manaRegen,w.damage=-6459,3294,109,1.2,46
    s.nearby[1].v.damage,s.nearby[2].v.damage=9,10
    s.nearby[1].v.interval,s.nearby[2].v.interval=1.5,1.5
    return s
end
test('blocked attack, visible approach and mana recovery',function()
    local s=protected()
    assert(s.wk:GetMana()<s.blast:GetManaCost())
    assert(s.env.GetUnitToUnitDistance(s.bot,s.wk)>s.blast:GetCastRange()+32)
    local hit=s.j.GetAttackProDelayTime(s.bot,s.target)
    assert(hit<s.j.GetModifierTime(s.target,fowl))
    local r=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(r.damage==156 and r.minionDamage==38,r.damage..'/'..r.minionDamage..'/'..r.heroDamage)
    pick(s)
    local _,r=s.j.ShouldDisengageLane(s.bot)
    assert(r.channelArrival>hit and r.channelArrival<3)
    switch(s,4)
    s.roam.Think()
    assert(#s.movements()==1)
end)
for _,case in ipairs({
    {'no mana recovery',function(s) s.wk.v.manaRegen=0 end},
    {'more than three seconds',function(s) s.wk.v.mana=105 end},
    {'unprotected',function(s) s.target.v.modifiers={} end},
    {'no public duration',function(s) s.target.v.modifierDurations={} end},
    {'block expires before impact',function(s) s.target.v.modifierDurations[fowl]=.3 end},
    {'not a hero',function(s) s.bot.v.target=s.nearby[1] end},
    {'allied hero',function(s) s.target.v.team=2 end},
    {'suspicious target',function(s) s.target.v.modifiers.modifier_illusion=true end},
    {'in windup',function(s) s.bot.v.activity=1503 end},
    {'visible controller cannot walk in time',function(s) s.wk.v.move=15 end},
}) do
    test('protected '..case[1],function()
        local s=protected()
        case[2](s)
        noExit(s)
    end)
end
test('block ends between vote and submission',function()
    local s=protected()
    pick(s)
    switch(s,4)
    s.target.v.modifiers={}
    s.roam.Think()
    assert(#s.actions==0 and not s.bot.publicLaneRetreat)
end)
for _,factory in ipairs({scene,protected}) do
    test('observed missile blocks re-use of stun',function()
        local s=factory()
        step(s,-.066)
        s.j.GetVisibleThreatBudget(s.bot,3)
        step(s,.033)
        s.bot.v.projectiles={{caster=s.wk,ability=s.blast,is_attack=false,location=s.wk:GetLocation()}}
        s.j.GetVisibleThreatBudget(s.bot,3)
        step(s,.033)
        s.bot.v.projectiles={}
        noExit(s)
        local key=s.j.GetObservedSourceKey(s.bot,s.wk)
        local record=s.bot.publicInterruptCasts.sources[key].untilReady.skeleton_king_hellfire_blast
        assert(record and record.at>s.clock+3)
    end)
end
test('attack recovery and approach overlap',function()
    local s=scene()
    fastHit(s)
    -- 0.20s walking and 0.20s recovery. A serial calculation gives
    -- 0.83s, but contact takes only 0.63s, before the 0.71s blast.
    s.target.v.x=s.bot.v.x+271
    s.bot.v.last=s.game-(s.bot.v.interval-s.bot.v.point-.2)
    noExit(s)
end)
test('emergency still owns the first move',function()
    local s=scene()
    s.bot.v.hp=110
    local emergency,r=s.j.ShouldDisengageLane(s.bot)
    assert(emergency and not r.laneExit and s.roam.GetDesire()==1.25)
end)
test('attacker has no separate controller',function()
    local s=scene()
    s.bot.v.target=s.wk
    noExit(s)
end)
test('enemy actually starts targeted cast',function()
    local s=scene()
    s.wk.v.active,s.wk.v.target,s.blast.phase=s.blast,s.bot,true
    pick(s)
end)
for _,err in ipairs(failed) do print(err) end

test('R392 admitted melee control exposure survives firstThink133ms',function()
 local s=scene();pick(s);s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil;s.roam.OnStart()
 step(s,.133333);assert(s.roam.GetDesire()==1.1);s.roam.Think();assert(#s.movements()==1)
end)

print(string.format('Exposed pursuit: %d passed, %d failed',passed,#failed))
assert(#failed==0)
