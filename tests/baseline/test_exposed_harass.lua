-- R408 includes pre-expiry Blast ticks. Synthetic HP boundaries follow the revised budget.
-- R368. WL risk sample at 64.900, after damage at 64.267 and 64.467.
-- 65.000 attack animation, 65.267 projectile, 65.400 hit. The 66.000
-- activity sample is not a second attack. Actor position and HP are from
-- 64.900. Enemy coordinates, mana and wave use nearby replay samples.
-- Input timing, mitigation and the extended budget are modelled. The
-- first stun and channel were already used; the agent has only a public
-- estimate, not access to enemy cooldowns. No guaranteed rescue is implied.
local shared=dofile('tests/baseline/side_safety_assertions.lua')
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local ability=dofile('tests/baseline/patch742_fixture.lua')('shadow_shaman').ability
local function forbidden() error('hidden or private input') end
local function scene()
    local s=opening()
    s.clock,s.game=64.900,220.767
    local e,b=s.env,s.bot.v
    e.GetHeroLevel=function() return 1 end
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT=2,4
    e.BOT_ACTION_TYPE_IDLE,e.BOT_ACTION_TYPE_ATTACK,e.BOT_ACTION_TYPE_NONE=1,4,0
    e.DAMAGE_TYPE_MAGICAL=2
    b.name,b.pid,b.level='npc_dota_hero_warlock',4,1
    b.x,b.y,b.hp,b.maxhp,b.range,b.damage,b.regen=-6164,3335,287,680,600,50,3
    b.point,b.interval,b.speed,b.move,b.projectileSpeed=.3,1.589,1.07,300,1200
    b.mode,b.action,b.activity,b.recentDamage,b.lane=1,1,1500,true,e.LANE_TOP
    b.modifiers={modifier_warlock_shadow_word=true}
    b.modifierDurations={modifier_warlock_shadow_word=5.167}
    function s.bot:GetAssignedLane() return b.lane end
    function s.bot:IsMagicImmune() return b.magicImmune==true end
    function s.bot:GetCurrentActiveAbility() return b.active end
    function s.bot:GetActualIncomingDamage(d,k)
        return k==e.DAMAGE_TYPE_MAGICAL and math.floor(d*.71+.5) or d
    end
    s.j.GetTeamFountain=function() return {x=-7175,y=-6670} end
    s.j.GetLocationTowardDistanceLocation=function(bot,point,step)
        local p=bot:GetLocation()
        local k=step/e.GetUnitToLocationDistance(bot,point)
        return {x=p.x+k*(point.x-p.x),y=p.y+k*(point.y-p.y)}
    end
    s.wk=s.unit{hero=true,team=3,pid=7,name='npc_dota_hero_skeleton_king',level=1,
        x=-6124,y=3750,hp=493,maxhp=720,mana=232,range=150,point=.46,interval=1.52,damage=57}
    s.ss=s.unit{hero=true,team=3,pid=8,name='npc_dota_hero_shadow_shaman',level=1,
        x=-6147,y=3921,hp=613,maxhp=680,mana=328,range=400,point=.25,interval=1.41,damage=61}
    s.blast,s.bind=ability('skeleton_king_hellfire_blast'),ability('shadow_shaman_shackles')
    s.bind.special={AbilityChannelTime=s.bind:GetSpecialValueFloat('channel_time')}
    s.bind.GetCooldownTimeRemaining,s.blast.GetCooldownTimeRemaining=forbidden,forbidden
    for _,u in ipairs({s.wk,s.ss}) do
        function u:GetMana() return self.v.mana end
        function u:IsSilenced() return self.v.silenced==true end
        function u:GetCurrentActiveAbility() return self.v.active end
        function u:GetAbilityTarget() return self.v.target end
    end
    function s.wk:GetAbilityInSlot(i) if i==0 then return s.blast end end
    function s.ss:GetAbilityInSlot(i) if i==2 then return s.bind end end
    s.enemies={s.wk,s.ss}
    s.nearby={}
    s.friendly={s.unit{team=2,pid=-1,x=-6099,y=4230,hp=550,maxhp=550,name='npc_dota_creep_goodguys_melee'}}
    return s
end
local function budget(s)
    local r=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    local extended=s.j.GetVisibleThreatBudget(s.bot,3+s.bot:GetSecondsPerAttack(),nil,true)
    return r,extended
end
local function observedBlast(s)
    local time=s.clock
    s.clock=time-.2
    s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    s.clock=time-.133
    s.bot.v.projectiles={{caster=s.wk,is_attack=false,ability=s.blast,location=s.wk:GetLocation()}}
    s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    s.clock,s.bot.v.projectiles=time,{}
    s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    local id=s.j.GetObservedSourceKey(s.bot,s.wk)
    local h=s.bot.publicInterruptCasts.sources[id]
    assert(h.untilReady[s.blast:GetName()].at>time and not h.flying[s.blast:GetName()])
end
local passed,failed=0,{}
local function test(label,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else failed[#failed+1]=label..' '..tostring(err) end
end
local function danger(s)
    local r,long=budget(s)
    assert(not r.disengage and r.heroDamage>0 and r.minionDamage==0)
    assert(s.bot:GetHealth()-r.damage<s.bot:GetMaxHealth()*.3 and long.lethal)
end
local function pick(s)
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(not panic and not r.sideLaneRetreatRouting)
    assert(r.laneExit and r.laneExit.reason=='control-exposure','missing early exit')
    assert(s.roam.GetDesire()==1.1 and #s.actions==0 and not s.bot.publicLaneRetreat)
    return r
end
local function noExit(s)
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(not panic and #s.actions==0)
    shared.ordinary(s,r) -- rejects the old control admission, checks ordinary safety separately
end
local function submit(s)
    local b=s.bot.v
    b.mode,b.target=s.env.BOT_MODE_TEAM_ROAM,nil
    s.roam.Think()
    local move=assert(s.movements()[1],'no move from selected TeamRoam')
    assert(#s.movements()==1 and not s.bot:GetTarget())
    assert(s.env.GetUnitToLocationDistance(s.ss,move)>s.env.GetUnitToUnitDistance(s.ss,s.bot))
    local leg=assert(s.bot.publicLaneRetreat)
    assert(leg.destination==move)
    local deadline=leg.deadline
    b.action,b.activity=2,1502
    for i=1,3 do
        s.clock=s.clock+1/30
        assert(s.roam.GetDesire()==1.1)
        s.roam.Think()
        assert(#s.movements()==1 and s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
    end
    for _,a in ipairs(s.actions) do assert(a[1]~='attack' and a[1]~='clear') end
end

test('64.900 public inputs and reserve before the next attack',function()
    local s=scene()
    assert(s.bind:GetCooldown()==15 and s.blast:GetCooldown()==14)
    assert(s.bind:GetManaCost()==125 and s.blast:GetManaCost()==95)
    local p=s.env.GetUnitToUnitDistance
    assert(p(s.bot,s.friendly[1])<900 and p(s.bot,s.ss)>s.bind:GetCastRange()+32)
    assert(s.j.HasLaningCreepShot(s.bot,.1,true)==false)
    local r,long=budget(s)
    assert(r.unknownDot and r.wordCount==1 and r.possibleDotDamage==0)
    assert(r.damage==264 and r.heroDamage==264 and r.spellDamage==85)
    assert(long.damage==382 and long.lethal and not r.disengage)
    -- The observer cannot price all future healing from the modifier.
    -- This is the model's admission test, not a measured death at 69.489.
    s.clock,s.bot.v.hp=65.267,296
    s.wk.v.x,s.wk.v.y=-6132,3661
    assert(budget(s).damage==321)
end)
test('64.900 no target, ordinary lane, before the 65.000 windup',function()
    local s=scene()
    danger(s)
    pick(s)
    submit(s)
end)
test('a visible bind can land after a short walk before the next attack',function()
    local s=scene()
    s.wk.v.mana=94
    danger(s)
    local r=pick(s)
    assert(r.channelControl==s.bind:GetName() and r.channelArrival>.30
        and r.channelArrival<s.bot:GetSecondsPerAttack())
    submit(s)
end)
test('one visible stun suffices when the other source lacks mana',function()
    local s=scene()
    s.ss.v.mana=124
    danger(s)
    local r=pick(s)
    assert(r.channelControl==s.blast:GetName())
    submit(s)
end)
test('nonlethal in-range trade before windup survives a mode switch',function()
    local s=scene()
    s.bot.v.target,s.bot.v.action=s.wk,4
    s.ss.v.x,s.ss.v.y=-6135,3720
    danger(s)
    pick(s)
    s.clock,s.bot.v.action=64.933,0
    submit(s)
end)
test('confirmed projectile release blocks a second immediate stun',function()
    local s=scene()
    s.ss.v.mana=124
    observedBlast(s)
    danger(s)
    noExit(s)
end)
test('actual attack already started, no ordinary override',function()
    local s=scene()
    s.clock,s.bot.v.action,s.bot.v.activity,s.bot.v.cycle=65,4,1503,.05
    s.bot.v.attackTarget=s.wk
    noExit(s)
end)
test('an emergency remains in control',function()
    local s=scene()
    s.bot.v.hp=171
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(panic and not r.laneExit and s.roam.GetDesire()==1.25)
end)
local function fog(s)
    s.ss.v.hidden=true
    s.ss.GetLocation,s.ss.GetMana,s.ss.GetAbilityInSlot=forbidden,forbidden,forbidden
end
local function shot(s,deny)
    local c=s.unit{team=deny and 2 or 3,pid=-1,hp=32,x=-6150,y=3600,
        name=deny and 'npc_dota_creep_goodguys_melee' or 'npc_dota_creep_badguys_melee'}
    if deny then s.friendly={c} else s.nearby={c} end
    assert(s.j.HasLaningCreepShot(s.bot,.1,true))
end
local function lethal(s)
    s.bot.v.target,s.bot.v.action=s.wk,4
    s.wk.v.hp=30
    s.ss.v.x,s.ss.v.y=-6135,3720
    assert(s.j.CanKillTarget(s.wk,s.bot:GetAttackDamage(),1))
end
local function poor(s) s.wk.v.mana,s.ss.v.mana=94,124 end
for _,case in ipairs({
    {'no mana for either control',function(s) poor(s);danger(s) end},
    {'no trained control',function(s) s.bind.level,s.blast.level=0,0;danger(s) end},
    {'controls disabled',function(s) s.wk.v.stunned,s.ss.v.silenced=true,true end},
    {'bind cannot land within the attack cycle',function(s)
        s.wk.v.mana,s.ss.v.y,s.ss.v.interval=94,4240,.95
        danger(s)
    end},
    {'only one enemy',function(s) s.enemies={s.wk} end},
    {'fog',fog},
    {'no recent hero damage',function(s) s.bot.v.recentDamage=false end},
    {'no incoming attack from second actor',function(s)
        s.ss.v.damage,s.ss.v.mana=0,124
        s.wk.v.damage=109
        danger(s)
    end},
    {'safe after another attack',function(s)
        s.bot.v.hp=383
        local r,long=budget(s)
        assert(s.bot:GetHealth()-r.damage<204 and not long.lethal)
    end},
    {'another cycle covers raw HP but falls short after natural regeneration',function(s)
        s.bot.v.hp=376
        local r,long=budget(s)
        assert(s.bot:GetHealth()+3*s.bot:GetHealthRegen()-r.damage<204)
        assert(long.damage==382 and long.damage>s.bot:GetHealth() and not long.lethal)
    end},
    {'3 second reserve restored by natural regeneration',function(s)
        s.bot.v.hp=463
        local r=budget(s)
        local remaining=s.bot:GetHealth()-r.damage
        assert(remaining<204 and remaining+3*s.bot:GetHealthRegen()>=204)
    end},
    {'visible regeneration protects the 30 percent reserve',function(s)
        s.bot.v.hp,s.bot.v.regen=569,4
        local r,long=budget(s)
        local hp,regen=s.bot:GetHealth(),s.bot:GetHealthRegen()
        assert(hp+3*regen-r.damage>=204)
        assert(hp-long.damage<204 and hp+(3+s.bot:GetSecondsPerAttack())*regen-long.damage>=204)
    end},
    {'current last hit',function(s) shot(s,false) end},
    {'current deny',function(s) shot(s,true) end},
    {'killable target',lethal},
    {'attacking a creep',function(s) s.bot.v.target,s.bot.v.action=s.friendly[1],4 end},
    {'windup',function(s) s.bot.v.activity=1503 end},
    {'existing engine attack',function(s) s.bot.v.attackTarget=s.wk end},
    {'casting',function(s) s.bot.v.casting=true end},
    {'using ability',function(s) s.bot.v.using=true end},
    {'channel',function(s) s.bot.v.channel=true end},
    {'active ability',function(s) s.bot.v.active={IsInAbilityPhase=function()return true end} end},
    {'queued',function(s) s.bot.v.queued=1 end},
    {'rooted',function(s) s.bot.v.rooted=true end},
    {'immune',function(s) s.bot.v.magicImmune=true end},
    {'no lane creeps',function(s) s.friendly={} end},
    {'no route',function(s) s.env.IsLocationPassable=function() return false end end},
    {'mid',function(s) s.bot.v.lane=2 end},
    {'after cutoff',function(s) s.clock=600 end},
}) do
    test(case[1],function()
        local s=scene()
        case[2](s)
        noExit(s)
    end)
end
for _,case in ipairs({
    {'visibility loss',fog},
    {'new last hit',function(s) shot(s,false) end},
    {'new lethal target',lethal},
    {'mana spent',poor},
    {'queue',function(s) s.bot.v.queued=1 end},
    {'windup',function(s) s.bot.v.activity=1503 end},
}) do
    test('same-frame recheck '..case[1],function()
        local s=scene()
        pick(s)
        s.bot.v.mode=16
        case[2](s)
        s.roam.Think()
        assert(#s.actions==0)
    end)
end
test('R389 selected harass exposure bridges native Idle and a new bid query',function()
 local s=scene();observedBlast(s);danger(s);pick(s)
 s.clock,s.game=s.clock+.033,s.game+.033;s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil
 assert(s.roam.GetDesire()==1.1 and #s.actions==0);submit(s)
end)


test('R392 admitted ordinary ranged harass survives firstThink133ms',function()
 local s=scene();observedBlast(s);danger(s);pick(s);s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil;s.roam.OnStart()
 s.clock,s.game=s.clock+.133333,s.game+.133333;assert(s.roam.GetDesire()==1.1);submit(s)
end)

print(string.format('Exposed harass: %d passed, %d failed',passed,#failed))
assert(#failed==0,table.concat(failed,' / '))
