-- R372, 9137420572. At 567.367 WK targets the allied ranged creep
-- (192) just after Fire. Ticks 21434/21436 bracket DK's approach.
-- The swing started at 21438 and denied at 21452. Mitigation and attack
-- timing below model lane risk, not the TP budget that includes spent Fire.
local scene=dofile('tests/baseline/lane_blast_fixture.lua')
local function forbidden()error('private or hidden input')end
local passed,failures=0,{}
local function test(label,run)
    local ok,why=pcall(run,scene())
    if ok then passed=passed+1 else failures[#failures+1]=label..' '..tostring(why) end
end
local function count(s,kind)
    local n=0
    for _,a in ipairs(s.actions)do if a[1]==kind then n=n+1 end end
    return n
end
local function cast(s,motive)
    s.module.SkillsComplement()
    assert(count(s,'cast')==1 and count(s,'clear')==1 and count(s,'attack')==0,'expected one cover order')
    local a=s.actions[#s.actions]
    assert(a[1]=='cast' and a[2]==s.q and a[3]==s.dk)
    for _,line in ipairs(s.trace)do
        if line:find('[XY WK-cast]',1,true) and line:find('motive='..(motive or 'deny-cover'),1,true)then return end
    end
    error('different nomination')
end
local function pick(s)
    s.bot.v.target=nil
    assert(s.roam.GetDesire()==.97 and s.bot:GetTarget()==s.c,'ranged deny was not selected')
end
local function step(s)
    s.clock,s.game=s.clock+1/30,s.game+1/30
end
local function keep(s)
    s.module.SkillsComplement()
    assert(count(s,'cast')==0 and count(s,'clear')==0,'unexpected spell preparation')
end
local function fog(s)
    s.dk.v.hidden=true
    for _,name in ipairs({'GetTeam','GetUnitName','GetLocation','GetPlayerID','GetAbilityInSlot','GetMana','GetAttackDamage'})do
        s.dk[name]=forbidden
    end
end
test('measured timing with a nonlethal lane forecast',function(s)
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(not panic and not r.laneExit and r.heroThreatSources[s.dk] and r.heroThreatSources[s.wl])
    assert(math.abs(r.damage-365.59)<.01 and math.abs(r.spellDamage-111.59)<.01)
    assert(s.bot:GetHealth()-r.damage>=.3*s.bot:GetMaxHealth())
    assert(s.q:GetManaCost()==125 and s.q:GetCastRange()==525 and s.q:GetCastPoint()==.35)
    assert(s.q:GetSpecialValueFloat('blast_speed')==1200)
    assert(s.stun:GetCastRange()==150 and s.stun:GetCastPoint()==0 and s.stun:GetManaCost()==70)
    assert(math.abs(s.j.GetAttackProDelayTime(s.bot,s.c)-.440945)<.0001)
    assert(s.j.HasLaningCreepShot(s.bot,.1,true))
    local long=s.j.GetVisibleThreatBudget(s.bot,3+s.bot:GetSecondsPerAttack(),nil,true)
    assert(math.abs(long.damage-528.015)<.01 and not long.lethal)
end)
test('one actual coordinator queues the earlier defensive stun',function(s)
    pick(s)
    cast(s)
    s.module.SkillsComplement()
    s.roam.Think()
    assert(count(s,'cast')==1 and count(s,'clear')==1 and count(s,'attack')==0)
end)
for _,motive in ipairs({'interrupt','finish','retreat'})do
    test('preserve '..motive..' priority',function(s)
        if motive=='interrupt' then s.dk.v.channel=true
        elseif motive=='finish' then s.dk.v.hp=12
        else s.bot.v.hp=655 end
        cast(s,motive)
    end)
end
test('the attack writer yields the selected deny without clearing or casting',function(s)
    pick(s)
    s.roam.Think()
    assert(count(s,'attack')+count(s,'cast')+count(s,'clear')==0 and s.bot:GetTarget()==s.c)
    step(s)
    cast(s)
end)
test('a skipped skill callback cannot reserve another attack frame indefinitely',function(s)
    pick(s);s.roam.Think()
    assert(count(s,'attack')==0)
    step(s)
    assert(s.roam.GetDesire()>0 and s.bot:GetTarget()==s.c)
    s.roam.Think()
    assert(count(s,'attack')==1 and count(s,'cast')==0 and count(s,'clear')==0)
end)
test('the skill writer rechecks changed mana after a yield',function(s)
    pick(s);s.roam.Think()
    assert(count(s,'attack')==0)
    step(s);s.dk.v.mana=0
    keep(s);s.roam.Think()
    assert(count(s,'attack')==1)
end)
test('a new last-hit target takes precedence over an obsolete deny',function(s)
    pick(s);s.roam.Think()
    assert(count(s,'attack')==0)
    step(s)
    s.bot.v.target=s.unit{team=3,pid=-1,hp=35,x=6000,y=-4900,name='npc_dota_creep_badguys_ranged'}
    keep(s)
end)
test('a previously released stun is not immediately ready again',function(s)
    s.clock=s.clock-.1
    s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    s.clock=s.clock+.1
    s.bot.v.projectiles={{caster=s.dk,ability=s.stun,is_attack=false,location={x=6100,y=-4650}}}
    s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    step(s);s.bot.v.projectiles={}
    s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    local h=s.bot.publicInterruptCasts.sources[s.j.GetObservedSourceKey(s.bot,s.dk)]
    assert(h.untilReady[s.stun:GetName()].at>s.clock)
    keep(s)
end)
for _,case in ipairs({
    {'exact tie, no earlier hit',function(s)
        -- 480 distance, .750 s to hit either way when casting immediately.
        s.dk.v.x,s.dk.v.y,s.dk.v.move=6414,-4911,298/.75
    end},
    {'already too late to preempt',function(s)s.dk.v.move=440 end},
    {'moving enemy can still be intercepted after denying',function(s)
        -- The slow approach lasts about 1.03 s. A static-distance shot
        -- after the swing takes 1.20 s, but closing shortens it to .96 s.
        s.dk.v.move=300
    end},
    {'attack windup has started',function(s)
        s.bot.v.activity,s.bot.v.cycle,s.bot.v.attackTarget=1503,.12,s.c
    end},
    {'already released the deny',function(s)s.c.v.dead=true end},
    {'ordinary last hit only',function(s)
        s.c.v.team,s.c.v.name=3,'npc_dota_creep_badguys_ranged'
        s.friendly,s.nearby={},{s.c}
    end},
    {'no current target',function(s)s.bot.v.target=nil end},
    {'too far for an immediate deny',function(s)s.c.v.y=s.bot.v.y+260 end},
    {'no fresh hero damage',function(s)s.bot.v.recentDamage=false end},
    {'only the other enemy hit us',function(s)s.recent=s.wl end},
    {'only one attacker',function(s)s.enemies={s.dk} end},
    {'second body cannot do damage',function(s)s.wl.v.damage,s.wl.v.mana=0,0 end},
    {'hidden controller',fog},
    {'no enemy mana',function(s)s.dk.v.mana=0 end},
    {'controller is silenced',function(s)s.dk.v.silenced=true end},
    {'controller cannot be stunned',function(s)s.dk.v.magicImmune=true end},
    {'stun is untrained',function(s)s.stun.level=0 end},
    {'not in hammer range',function(s)s.dk.v.x=6410 end},
    {'own hammer is unavailable',function(s)s.q.castable=false end},
    {'no control risk while immune',function(s)s.bot.v.magicImmune=true end},
    {'committed queue',function(s)s.bot.v.queued=1 end},
    {'already casting',function(s)s.bot.v.casting=true end},
    {'outside opening',function(s)s.clock=601 end},
    {'mid lane',function(s)s.bot.v.lane=2 end},
})do test(case[1],function(s)case[2](s);keep(s)end) end
local function resurrection(s,mana,seconds)
    s.bot.v.level,s.bot.v.mana=6,mana
    local ult=s.bot:GetAbilityByName('skeleton_king_reincarnation')
    ult.level=1
    function ult:GetCooldownTimeRemaining()return seconds end
    assert(ult:GetManaCost()==220 and s.q:GetManaCost()==125)
end
local function spectre(s)
    s.bot.v.modifiers={modifier_skeleton_king_reincarnation_scepter_active=true}
    s.bot.v.modifierDurations={modifier_skeleton_king_reincarnation_scepter_active=3.1}
end
for _,case in ipairs({
    {'level six holding mana for ready Reincarnation',function(s)resurrection(s,150,0)end},
    {'one short of both costs at the reserve deadline',function(s)resurrection(s,344,3)end},
    {'insufficient current mana even with a stale ready flag',function(s)s.bot.v.mana=124 end},
    {'already in the finite-life form',spectre},
})do
    test('do not yield or nominate cover when '..case[1],function(s)
        case[2](s);pick(s);s.roam.Think()
        assert(count(s,'attack')==1 and s.actions[#s.actions][2]==s.c,'empty reservation')
        keep(s)
    end)
end
test('exactly enough mana for both skills permits cover',function(s)
    resurrection(s,345,0);pick(s);cast(s)
end)
test('a later ultimate deadline does not reserve mana now',function(s)
    resurrection(s,150,3.1);pick(s);cast(s)
end)
test('ordinary finishing logic still applies in the finite-life form',function(s)
    spectre(s);s.dk.v.hp=12;cast(s,'finish')
end)
test('an unchanged safe deny still reaches the attack writer immediately',function(s)
    s.dk.v.mana=0
    pick(s);keep(s);s.roam.Think()
    local a=s.actions[#s.actions]
    assert(count(s,'attack')==1 and a[1]=='attack' and a[2]==s.c)
end)

print(string.format('Deny and cover timing: %d passed, %d failed',passed,#failures))
assert(#failures==0,table.concat(failures,' / '))
