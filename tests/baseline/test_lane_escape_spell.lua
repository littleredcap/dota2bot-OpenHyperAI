-- R375 5:41 to 5:42. The actor submits an escape stun, but the
-- 339.600 hero damage ages out before the native pursuit resumes.
local scene=dofile('tests/baseline/lane_blast_fixture.lua')
local function fitted()
    local s=scene()
    -- Adjacent public observations, including the visible opponent returning
    -- from fog. Physical damage is calibrated after mitigation to reproduce
    -- the logged risk of 267. The initial attack target is an assumption.
    s.clock,s.game=341.100,497.700
    local b,d,l=s.bot.v,s.dk.v,s.wl.v
    b.x,b.y,b.level,b.hp,b.maxhp,b.regen,b.mana=6064,-3999,4,482,1010,5,110
    b.action,b.mode,b.activity,b.target,b.attackTarget,b.queued=2,2,1502,s.wl,nil,0
    b.point,b.speed,b.damage,b.last,b.interval=.56,1.25,78,483.9,1.434
    d.x,d.y,d.hp,d.maxhp,d.mana,d.damage,d.interval=6370,-4198,980,980,69,60,1.25
    l.x,l.y,l.hp,l.maxhp,l.mana,l.damage,l.interval=6209,-3181,395,760,29,52,1.46
    s.stun.level,s.word.level,s.q.level=1,2,2
    s.q.castable=true
    function s.q:GetCooldownTimeRemaining()return s.cooldown or 0 end
    function s.dk:GetManaRegen()return 2.39 end
    function s.dk:GetEstimatedDamageToTarget()return 210 end
    function s.wl:GetEstimatedDamageToTarget()return 170 end
    function s.bot:WasRecentlyDamagedByTower()return false end
    function s.bot:WasRecentlyDamagedByAnyHero(window)return s.lastHit+window>=s.clock end
    function s.bot:WasRecentlyDamagedByHero(u,window)return u==s.dk and self:WasRecentlyDamagedByAnyHero(window)end
    s.lastHit=339.6
    s.env.GetHeroLevel=function()return 4 end
    s.env.BOT_ACTION_TYPE_NONE=0
    s.env.TOWER_BOT_1=6
    s.cover=s.unit{team=2,building=true,tower=true,x=4860,y=-6379,hp=1777,range=700}
    s.env.GetTower=function(team,id)if team==2 and id==6 then return s.cover end end
    s.c.v.x,s.c.v.y,s.c.v.hp=6321,-4281,550
    s.lane=s.unit{team=3,pid=-1,hp=188,maxhp=300,name='npc_dota_creep_badguys_ranged',x=6239,y=-4120}
    s.nearby={s.lane}
    s.ss=s.unit{hero=true,pid=3,team=2,name='npc_dota_hero_shadow_shaman',x=6106,y=-3943,
        hp=533,maxhp=800,range=400,damage=79,activity=1502,mode=2}
    s.allies={s.bot,s.ss}
    function s.ss:GetActiveModeDesire()return .9 end
    s.bot.GetActiveModeDesire=function()return .8 end
    function s:step(at)
        self.game,self.clock=self.game+at-self.clock,at
    end
    function s:release()
        self:step(342.033)
        b.x,b.y,b.hp,b.mana,b.action,b.queued=6092,-3910,487,2,4,0
        d.x,d.y,d.hp,d.mana,d.stunned=6223,-4149,902,70,true
        d.modifiers={modifier_stunned=true,modifier_skeleton_king_hellfire_blast=true}
        l.x,l.y,l.hp,l.mana=6274,-3293,411,31
        s.ss.v.x,s.ss.v.y=6161,-3753
        b.using=false
        self.cooldown,self.q.castable=11.6,false
    end
    return s
end

local passed,errors=0,{}
local function test(name,run)
    local ok,err=pcall(run)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err) end
end
local function count(s,what)
    local n=0
    for _,a in ipairs(s.actions) do if a[1]==what then n=n+1 end end
    return n
end
local function escape(before)
    local s=fitted()
    if before then before(s) end
    s.module.SkillsComplement()
    assert(count(s,'cast')==1 and count(s,'clear')==1 and s.actions[#s.actions][3].v==s.dk.v)
    assert(s.trace[#s.trace]:find('motive=retreat',1,true))
    return s
end
local function ready(before)
    local s=escape(before)
    s:release()
    return s
end
local function pick(s)
    local emergency,r=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and r.laneExit and r.laneExit.reason=='escape-spell-handoff',
        tostring(r.damage)..' '..tostring(r.laneExit and r.laneExit.reason))
    assert(s.roam.GetDesire()==1.10 and not s.bot.publicLaneRetreat)
    assert(count(s,'move')==0)
end
local function stay(s)
    local _,r=s.j.ShouldDisengageLane(s.bot)
    assert(not r or not r.laneExit or r.laneExit.reason~='escape-spell-handoff')
end
local function switch(s)
    s:step(s.clock+1/30)
    s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,0,nil
end
local function finish(s)
    s.roam.Think()
    assert(count(s,'move')==1 and count(s,'clear')==1 and count(s,'cast')==1)
    local leg=assert(s.bot.publicLaneRetreat)
    assert(s.env.GetUnitToLocationDistance(s.bot,leg.destination)>96)
    assert(s.env.GetUnitToLocationDistance(s.cover,leg.destination)<s.env.GetUnitToUnitDistance(s.cover,s.bot),
        'no progress to cover '..leg.destination.x..' '..leg.destination.y)
    assert(not s.bot.publicLaneEscapeSpell and not s.bot:GetTarget())
    assert(s.env.GetUnitToLocationDistance(s.wl,leg.destination)>s.env.GetUnitToUnitDistance(s.bot,s.wl))
    assert(s.env.GetUnitToLocationDistance(s.dk,leg.destination)>s.env.GetUnitToUnitDistance(s.bot,s.dk)-32)
end
test('recreate the risk before the defensive Q',function()
    local s=fitted()
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(not panic and r.damage==267 and r.laneExit.reason=='trade-survival-reserve')
    assert(s.q:GetManaCost()==110 and s.q:GetCastPoint()==.35 and s.stun:GetManaCost()==70)
end)
test('342.033 outside recent hit with two live sources and no attack in progress',function()
    local s=ready()
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(not panic and r.damage==267 and not s.bot:WasRecentlyDamagedByAnyHero(2))
    assert(r.heroThreatSources[s.dk] and r.heroThreatSources[s.wl])
    pick(s)
    finish(s)
end)
test('release survives a change of mode and cleared target',function()
    local s=ready()
    pick(s)
    switch(s)
    stay(s)
    finish(s)
end)
test('a chase target acquired during the cast is still checked',function()
    local s=ready(function(u)u.bot.v.target=nil end)
    s.bot.v.target=s.wl
    pick(s)
end)
test('342.333 keeps checking the budget, not an old destination',function()
    local s=ready()
    s:step(342.333)
    local b=s.bot.v
    b.x,b.y,b.hp=6114,-3820,488
    s.wl.v.x,s.wl.v.y,s.wl.v.hp=6319,-3275,425
    pick(s)
    switch(s)
    finish(s)
end)
test('the same positions without the escape cast keep ordinary selection',function()
    local s=fitted();s:release();stay(s)
end)
test('no movement on a queued action, only after confirmed use',function()
    local s=escape()
    s:step(341.633);s.bot.v.using=true
    stay(s)
    s:release();pick(s)
end)
for _,x in ipairs({
    {'zero cooldown after cancelled Q',function(s)s.cooldown=0 end},
    {'insufficient current threat',function(s)s.bot.v.hp=908 end},
    {'one visible threat',function(s)s.enemies={s.wl}end},
    {'chasing the stunned unit itself',function(s)s.bot.v.target=s.dk end},
    {'unrelated creep target',function(s)s.bot.v.target=s.c end},
    {'one hit finishes',function(s)s.wl.v.hp=30 end},
    {'ordinary last hit',function(s)s.lane.v.hp=22;s.lane.v.x,s.lane.v.y=6110,-3910 end},
    {'near target with no walk',function(s)s.wl.v.x,s.wl.v.y=6120,-3820 end},
    {'no active attack order',function(s)s.bot.v.action=2 end},
    {'first swing has begun',function(s)s.bot.v.activity=1503;s.bot.v.cycle=.1 end},
    {'attack committed',function(s)s.bot.v.attackTarget=s.wl end},
    {'ally channel or personal cast',function(s)s.bot.v.casting=true end},
    {'busy',function(s)s.bot.v.queued=1 end},
    {'unable to move',function(s)s.bot.v.rooted=true end},
    {'stunned',function(s)s.bot.v.stunned=true end},
    {'no path',function(s)s.env.IsLocationPassable=function()return false end end},
    {'not the same lane window',function(s)s.bot.v.lane=2 end},
    {'ten minute boundary',function(s)s:step(600)end},
    {'timeout',function(s)s:step(343) end},
    {'target in fog',function(s)s.wl.v.hidden=true;s.wl.GetLocation=function()error('fog')end end},
    {'spell target now in fog',function(s)s.dk.v.hidden=true;s.dk.GetMana=function()error('fog')end end},
})do test(x[1],function()local s=ready();x[2](s);stay(s)end)end
for _,x in ipairs({
    {'safe on arrival',function(s)s.bot.v.hp=800 end},
    {'revised target',function(s)s.bot.v.target=s.dk end},
    {'the controller disappeared',function(s)s.dk.v.hidden=true end},
    {'the victim disappeared',function(s)s.wl.v.hidden=true end},
    {'changed order',function(s)s.bot.v.action=2 end},
    {'incoming attack',function(s)s.bot.v.attackTarget=s.wl end},
    {'handoff expired',function(s)s:step(s.clock+.1)end},
    {'path closed',function(s)s.env.IsLocationPassable=function()return false end end},
    {'queued on switch',function(s)s.bot.v.queued=1 end},
})do test(x[1],function()
    local s=ready();pick(s);switch(s);x[2](s)
    s.roam.Think()
    assert(count(s,'move')==0 and count(s,'clear')==1)
end)end
test('recheck disappearance before dispatch within the same tick',function()
    local s=ready();pick(s);s.dk.v.hidden=true
    s.roam.Think()
    assert(count(s,'move')==0)
end)
test('R373 141.267 adequate current reserve keeps the chase available',function()
    local s=ready()
    s.bot.v.hp,s.bot.v.maxhp=603,760
    s.dk.v.damage,s.wl.v.damage=81,67
    local _,r=s.j.ShouldDisengageLane(s.bot)
    assert(s.bot:GetHealth()-r.damage>=.3*s.bot:GetMaxHealth())
    stay(s)
end)
test('actual command consumes the handoff even before the engine updates action labels',function()
    local s=ready()
    pick(s)
    finish(s)
    s.roam.Think()
    assert(count(s,'move')==1,'duplicate move after escape')
end)
test('target presented by another wrapper of the same visible body',function()
    local s=ready()
    s.bot.v.target=s.unit(s.wl.v)
    pick(s)
    switch(s)
    finish(s)
end)
test('a refreshed visible spell target wrapper does not change the target of the blast',function()
    local s=ready(function(v)
        local old=v.module.ConsiderQ
        v.module.ConsiderQ=function(...)
            local d,target,m,p=old(...)
            return d,v.unit(target.v),m,p
        end
    end)
    pick(s)
end)
test('cooldown with no submission cannot revive the handoff',function()
    local s=fitted()
    s.j.ShouldDisengageLane(s.bot)
    s:release()
    stay(s)
end)
test('no pending handoff while a spell has not left the queue',function()
    local s=escape()
    s:step(341.667)
    s.bot.v.action=4
    s.lastHit=339
    stay(s)
end)
test('recent-hit expiry shifts without changing the queued spell',function()
    local s=ready(function(x)x.lastHit=339.25 end)
    pick(s)
end)
test('early loss of order in fog is not proof that another enemy was chosen',function()
    local s=ready()
    s.bot.v.target=nil
    stay(s)
end)
test('last hit protected on same-frame recheck',function()
    local s=ready();pick(s)
    s.lane.v.hp=10;s.lane.v.x,s.lane.v.y=6110,-3910
    s.roam.Think()
    assert(not s.bot.publicLaneRetreat and count(s,'move')==0)
end)
test('an ordinary offensive Q must never tag the next pursuit for withdrawal',function()
    local s=fitted()
    local b=s.bot.v
    b.hp,b.mana,s.lastHit=980,338,0
    b.target=s.dk
    b.mode=1
    s.module.SkillsComplement()
    assert(count(s,'cast')==1 and not s.bot.publicLaneEscapeSpell)
    b.mode,b.target=2,s.wl
    s:release()
    stay(s)
end)
test('the same dispatch must not override a natural exit from new received damage',function()
    local s=ready()
    s.lastHit=s.clock-.3
    local emergency,r=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and r.laneExit.reason=='trade-survival-reserve')
end)
test('death invalidates the escape',function()
    local s=ready();s.bot.v.dead=true
    s.j.ShouldDisengageLane(s.bot)
    s.bot.v.dead=false;s:step(s.clock+1/30);stay(s)
end)
test('post-cast risk with a refreshed controller only on one path',function()
    local s=ready()
    -- The enemy can appear under a fresh wrapper after the skill callback.
    local u=s.unit(s.dk.v);setmetatable(u,{__index=s.dk})
    u.GetAbilityInSlot=s.dk.GetAbilityInSlot
    s.enemies={u,s.wl}
    pick(s)
end)
local function withStrike()
    local s=ready()
    local strike=s.bot:GetAbilityByName('skeleton_king_mortal_strike')
    strike.level=1
    function strike:GetCooldownTimeRemaining()return 0 end
    assert(strike:GetSpecialValueInt('crit_mult')==160)
    return s
end
test('a ready critical finish is preserved',function()
    local s=withStrike()
    s.wl.v.hp=104
    stay(s)
end)
test('a ready critical lane hit is preserved',function()
    local s=withStrike()
    s.lane.v.hp,s.lane.v.x,s.lane.v.y=104,6010,-3890
    stay(s)
end)
test('break does not promise a critical finish',function()
    local s=withStrike()
    s.wl.v.hp=104
    function s.bot:PassivesDisabled()return true end
    pick(s)
end)
test('a ready strike is not added to a deny',function()
    local s=withStrike()
    s.c.v.hp,s.c.v.x,s.c.v.y=104,6010,-3890
    pick(s)
end)
-- Actual hero dispatch with two visible enemies. The raw list is deliberately
-- reversed. Replay geometry is retained, while activity and damage are varied.
local function defend(n)
    local s=scene()
    local b,d,l=s.bot.v,s.dk.v,s.wl.v
    b.x,b.y,b.mode,b.action,b.activity,b.target,b.attackTarget=0,0,4,0,1500,nil,nil
    b.hp,b.maxhp,b.mana,b.level,b.last=608,1070,250,5,0
    d.x,d.y,d.mana,d.damage,d.interval,d.range=159.444,0,194,68,1.25,150
    l.x,l.y,l.mana,l.damage,l.interval,l.range=475,0,431,53,1.46,600
    s.clock=449.633
    s.stun.trained,s.word.trained=true,true
    s.stun.level,s.word.level=1,3
    s.allies,s.nearby,s.friendly={s.bot},{},{}
    s.enemies={s.wl,s.dk}
    function s.dk:GetManaRegen()return 1.305 end
    function s.wl:GetManaRegen()return 1.3 end
    function s.bot:WasRecentlyDamagedByHero(u)return u==s.dk or u==s.wl end
    function s.dk:GetEstimatedDamageToTarget()error('opaque threat estimate')end
    function s.wl:GetEstimatedDamageToTarget()error('opaque threat estimate')end
    if n==375 then
        s.clock=327.867
        b.hp,b.maxhp,b.mana,b.level=597,1010,129.38,4
        s.q.level=2
        d.x,d.mana,d.damage=370,6,76
        l.x,l.mana,l.damage=334,88,65
    end
    return s
end
local function chosen(s,want)
    s.module.SkillsComplement()
    local casts=0
    for _,a in ipairs(s.actions)do
        if a[1]=='cast' then casts=casts+1;assert(a[2]==s.q and a[3]==want,'wrong escape target')end
    end
    assert(casts==(want and 1 or 0),'cast count '..casts)
    assert(count(s,'move')==0 and count(s,'attack')==0,'selector changed action owner')
end
test('R374 449.633 geometry picks the closer melee threat',function()
    local s=defend();chosen(s,s.dk)
end)
test('R375 327.867 geometry does not prefer Warlock by array order',function()
    local s=defend(375);chosen(s,s.dk)
end)
test('reversing both public lists keeps the choice',function()
    local s=defend(375);s.enemies={s.dk,s.wl};chosen(s,s.dk)
end)
test('the larger preventable source wins instead of the nearer hero',function()
    local s=defend();s.dk.v.damage,s.wl.v.damage=5,180
    s.wl.v.interval=1.1
    s.stun.trained,s.word.trained=false,false
    chosen(s,s.wl)
end)
test('a harmless nearest hero does not consume the spell',function()
    local s=defend();s.dk.v.damage=0;s.stun.trained=false
    chosen(s,s.wl)
end)
test('already released instantaneous spell stays in the damage budget',function()
    local s=defend()
    s.dk.v.damage,s.wl.v.damage=0,0
    s.word.trained=false
    local r=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    assert(r.heroObservations[s.dk].controlBudget(.5,1.9)==0)
end)
test('a slow new cast can actually be prevented before its release',function()
    local s=defend();s.dk.v.damage=0;s.wl.v.damage=0;s.word.trained=false
    s.stun.GetCastPoint=function()return 1.8 end
    local r=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    local p=r.heroObservations[s.dk]
    assert(p.controlBudget(.5,2.1)>0 and p.controlBudget(2,2.5)==0)
end)
test('one interruption does not reuse its restored mana pool',function()
    local s=defend();s.dk.v.damage=0;s.word.trained=false;s.wl.v.damage=0
    s.dk.v.mana=70
    local a=s.stun
    function s.dk:GetAbilityInSlot(i)if i==0 or i==1 then return a end end
    local r=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    assert(r.heroObservations[s.dk].controlBudget(.5,1.8)==0)
end)
test('private enemy cooldown remains unavailable during ranking',function()
    local s=defend(375)
    function s.dk:GetManaRegen()return 1.305 end
    function s.stun:GetCooldownTimeRemaining()error('private cooldown')end
    function s.word:GetCooldownTimeRemaining()error('private cooldown')end
    chosen(s,s.dk)
end)
test('an already stunned source yields to the other damage source',function()
    local s=defend();s.dk.v.stunned=true
    s.dk.v.modifiers={modifier_stunned=true}
    s.dk.v.modifierDurations={modifier_stunned=2}
    chosen(s,s.wl)
end)
test('disarmed caster may still need an interrupt',function()
    local s=defend()
    s.dk.v.disarmed,s.dk.v.damage,s.wl.v.damage=true,0,0
    s.word.trained=false
    s.stun.GetCastPoint=function()return 1.8 end
    chosen(s,s.dk)
end)
test('hidden source data is never queried for ranking',function()
    local s=defend();s.dk.v.hidden=true
    function s.dk:GetLocation()error('fog location')end
    function s.dk:GetMana()error('fog mana')end
    function s.dk:GetAbilityInSlot()error('fog spells')end
    chosen(s,s.wl)
end)
test('no automatic approach to extend defensive cast range',function()
    local s=defend()
    s.dk.v.x,s.wl.v.x=540,550
    chosen(s)
end)
test('the same score uses impact time as the tie breaker',function()
    local s=defend()
    s.stun.trained,s.word.trained=false,false
    s.dk.v.range,s.wl.v.range=600,600
    s.dk.v.damage,s.wl.v.damage=50,50
    s.dk.v.point,s.wl.v.point=0,0
    s.dk.v.interval,s.wl.v.interval=1,1
    s.dk.v.x,s.wl.v.x=200,300
    chosen(s,s.dk)
end)
test('a disarmed attacker with no spell is not a threat to stun',function()
    local s=defend()
    s.stun.trained,s.word.trained=false,false
    s.dk.v.disarmed,s.wl.v.disarmed=true,true
    chosen(s)
end)
test('available ordinary mana is not preserved at the cost of escape',function()
    local s=defend();s.bot.v.mana=s.q:GetManaCost()+1
    chosen(s,s.dk)
end)
test('casting selection cannot cancel a real last hit windup',function()
    local s=defend();s.bot.v.activity,s.bot.v.cycle=1503,.01
    chosen(s)
end)
test('repeated planning does not mutate the observed cooldown receipt',function()
    local s=defend()
    local r=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    local p=r.heroObservations[s.dk]
    local h=s.bot.publicInterruptCasts.sources[s.j.GetObservedSourceKey(s.bot,s.dk)]
    local mana=h.mana
    local damage=r.damage
    local first=p.controlBudget(.4,1.8)
    assert(p.controlBudget(.4,1.8)==first and mana==h.mana and damage==r.damage and #s.actions==0)
end)
test('unknown control duration cannot fabricate a benefit',function()
    local s=defend();s.q.special={blast_stun_duration=0}
    local result,managed=s.j.GetLaneEscapeTarget(s.bot,s.q,s.enemies)
    assert(managed and not result and #s.actions==0)
end)
test('outside early side lanes the existing owner remains in charge',function()
    local s=defend();s.bot.v.lane=2
    local result,managed=s.j.GetLaneEscapeTarget(s.bot,s.q,s.enemies)
    assert(not result and not managed and #s.actions==0)
end)
test('invisible self does not break invisibility to rank the heroes',function()
    local s=defend();s.bot.v.invisible=true
    local result,managed=s.j.GetLaneEscapeTarget(s.bot,s.q,s.enemies)
    assert(managed and not result)
end)

test('R389 selected escape-spell handoff bridges native Idle and a new bid query',function()
 local s=ready();pick(s);switch(s);s.env.BOT_ACTION_TYPE_IDLE=1;s.bot.v.action=1
 assert(s.roam.GetDesire()==1.10);finish(s)
end)


test('R392 admitted spell release survives firstThink133ms',function()
 local s=ready();pick(s);s.env.BOT_ACTION_TYPE_IDLE=1;s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil
 s.roam.OnStart();s:step(s.clock+.133333);assert(s.roam.GetDesire()==1.1);finish(s)
end)

-- R413: same defensive cast, but native Laning has no attack target
-- to resume. Incoming damage and movement after cast are controlled.
local function laneEscape(action)
 local s=fitted();local b=s.bot.v
 b.mode,b.target,b.attackTarget=1,nil,nil
 s.env.BOT_ACTION_TYPE_IDLE=1
 s.module.SkillsComplement()
 assert(count(s,'cast')==1 and s.trace[#s.trace]:find('motive=retreat',1,true),'no retreat cast')
 s:release();b.mode,b.action,b.target=1,action,nil
 return s
end
test('R413 preserve a lethal swing in reach',function()
 local s=laneEscape(2);s.wl.v.x,s.wl.v.y,s.wl.v.hp=6110,-3910,20
 stay(s)
end)
test('R413 recovered enemy can independently trigger control-before-attack',function()
 local s=laneEscape(2);pick(s);switch(s);s.dk.v.stunned=false
 s.roam.Think();assert(count(s,'move')==1)
 assert(s.bot.publicLaneThreat.risk.laneExit.reason=='control-before-attack')
end)
test('R413 lost blast confirmation cannot reuse the old admission',function()
 local s=laneEscape(2);pick(s);switch(s);s.dk.v.modifiers={}
 s.roam.Think();assert(count(s,'move')==0)
end)
test('R413 visible crossfire may develop after a one-source release frame',function()
 local s=laneEscape(2);s.enemies={s.dk};stay(s)
 s:step(342.167);s.enemies={s.dk,s.wl};pick(s);switch(s);finish(s)
end)
for _,action in ipairs({0,1,2})do
 test('R413 low reserve after landed defensive blast in Lane '..action,function()
  local s=laneEscape(action);pick(s);switch(s);finish(s)
 end)
end
for _,x in ipairs({
 {'cancelled',function(s)s.cooldown=0 end},
 {'active cast',function(s)s.bot.v.casting=true end},
 {'other stun',function(s)s.dk.v.modifiers={} end},
 {'stun over',function(s)s.dk.v.stunned=false end},
 {'not seen',function(s)s.dk.v.hidden=true end},
 {'out of reach',function(s)s.dk.v.x=6800 end},
 {'adequate reserve',function(s)s.bot.v.hp=900 end},
 {'only one threat',function(s)s.enemies={s.dk}end},
 {'queued',function(s)s.bot.v.queued=1 end},
 {'creep target',function(s)s.bot.v.target=s.lane end},
 {'in attack',function(s)s.bot.v.attackTarget=s.lane end},
 {'ready farm',function(s)s.j.HasLaningCreepShot=function()return true end end},
 {'expired',function(s)s:step(345.1)end},
 {'new mode',function(s)s.bot.v.mode=2 end},
})do test('R413 preserve '..x[1],function()local s=laneEscape(2);x[2](s);stay(s)end)end
print(string.format('Escape spell handoff: %d passed, %d failed',passed,#errors))
for _,err in ipairs(errors)do print(err)end
assert(#errors==0)
