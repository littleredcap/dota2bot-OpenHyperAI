-- R372. 568.333 Dragon Tail at 167 units stunned WK (44 damage).
-- The original observer had a 0.333s gap. Public use, debit and active
-- victim are reconstructed below. The intermediate cast samples and
-- ally visibility are conditional, not claimed as complete replay inputs.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err) end
end
local function forbidden()error('hidden or private input')end
local tail='dragon_knight_dragon_tail'
local stun='modifier_stunned'
local function scene(own)
    local s=fixture(own and 'skeleton_king' or 'shadow_shaman')
    s.j.IsValidHero=s.actualIsValidHero
    s.bot.hp,s.bot.maxhp=842,880
    s.bot.modifiers={}
    s.bot.IsStunned=function()return s.bot:HasModifier(stun)end
    s.bot.NumQueuedActions=function()return 0 end
    s.bot.GetTarget=function()return nil end
    function s:caster(id)
        local u=self.unit(own and 167 or 374)
        u.name,u.mana,u.damage='npc_dota_hero_dragon_knight',278,0
        function u:GetPlayerID()return id end
        function u:GetMaxMana()return self.capacity or 500 end
        function u:GetManaRegen()return 2.89 end
        function u:FindItemSlot()return self.refresh and 1 or -1 end
        local spell=self.ability(tail)
        spell.GetCooldown=function()return -1 end
        spell.GetCooldownTimeRemaining=forbidden
        u.abilities={[1]=spell}
        u.activeAbility,u.using=spell,true
        return u
    end
    s.dk=s:caster(6)
    s.tail=s.dk.abilities[1];s.nearby={s.dk}
    s.ally=s.unit(207);s.ally.team=2;s.ally.name='npc_dota_hero_skeleton_king'
    s.ally.GetPlayerID=function()return 2 end
    s.ally.modifiers={}
    s.victim=own and s.bot or s.ally
    s.allies=own and {s.bot} or {s.bot,s.ally}
    function s.victim:WasRecentlyDamagedByHero(enemy,since)
        return self.hit and (enemy==s.dk or s.multiple) and since>0
    end
    function s:sample(at)
        self.clock=at
        return self.j.GetVisibleThreatBudget(self.bot,3,nil,true)
    end
    function s:start()
        self:sample(567.967);self:sample(568)
    end
    function s:edge(at)
        self.clock=at
        self.j.ObserveLaneStunEdge(self.bot)
    end
    function s:gap()
        self.bot.casting=true
        self:edge(568.100);self:edge(568.233)
    end
    function s:hit(at)
        self.dk.mana,self.dk.using,self.dk.activeAbility=self.debit or 209,false,self.activeAtRelease
        self.victim.hit=not self.miss
        self.victim.modifiers[stun]=true
        return self:sample(at or (own and 568.333 or 568.067))
    end
    function s:receipt()
        local m=self.bot.publicInterruptCasts
        local h=m.sources[self.j.GetObservedSourceKey(self.bot,self.dk)]
        return h and h.untilReady[tail]
    end
    function s:none()assert(not self:receipt() and #self.actions==0,'unproved release')end
    function s:accepted()
        local r=assert(self:receipt(),'missing witnessed release')
        assert(r.laneOnly and r.level==1 and math.abs(r.at-576)<.001)
        assert(#self.actions==0)
        return r
    end
    return s
end

test('R372 a bystander sees the ally disabled by the same visible caster',function()
    local s=scene();s:start()
    assert(s:hit().spellDamage==0);s:accepted()
    assert(not s.bot:HasModifier(stun))
end)
test('an explicit target corroborates the same ally',function()
    local s=scene();s.dk.abilityTarget=s.ally;s:start();s:hit();s:accepted()
end)
test('R372 own cast bridges only fresh intermediate use observations',function()
    local s=scene(true);s:start();s:gap()
    local model=s.bot.publicInterruptCasts
    assert(model.sampledAt==568 and not model.stunned and not s:receipt())
    assert(s:hit().spellDamage==0);s:accepted()
end)
test('a newer same-frame observation cannot extend the credited cooldown',function()
    local s=scene();s:start();s:hit();local r=s:accepted()
    s:sample(s.clock);s:edge(s.clock);assert(s:receipt()==r)
    s.victim.modifiers={};s.dk.mana=175
    -- The old half cooldown still falls within a three-second budget,
    -- but not within the next attack cycle that triggers the short exit.
    assert(s:sample(574.533).spellDamage==60 and s:receipt()==r)
    assert(s.j.GetVisibleThreatBudget(s.bot,1.334,nil,true).spellDamage==0)
    assert(s:sample(576).spellDamage==60);s:none()
end)
for _,own in ipairs({false,true})do
    local label=own and 'victim' or 'bystander'
    test(label..' keeps ordinary risk and teleport safety intact',function()
        local s=scene(own);s:start();if own then s:gap()end
        s:hit();s:accepted()
        s.bot.casting=false;s.victim.modifiers={};s.dk.x=150
        assert(s:sample(569).spellDamage==0)
        assert(s.j.GetVisibleThreatBudget(s.bot,3).spellDamage==60)
        local tp=s.j.GetTeleportDecision(s.bot)
        assert(not tp.canStart and tp.risk.tpControl==tail and tp.risk.spellDamage==60)
    end)
    test(label..' forgets the receipt on source loss',function()
        local s=scene(own);s:start();if own then s:gap()end
        s:hit();s:accepted()
        s.dk.visible=false;s.dk.GetLocation,s.dk.GetMana=forbidden,forbidden
        s:sample(569);s:none()
    end)
end
test('an ordinary direct hit keeps its pre-existing TP receipt',function()
    local s=scene(true);s:start();s:hit(568.033)
    local r=assert(s:receipt());assert(not r.laneOnly and r.at==576)
end)
test('a first glance cannot prove a release',function()
    local s=scene();s:sample(568);s:sample(568);s:hit();s:none()
end)
test('the initial use is unique even under repeated same-frame polls',function()
    local s=scene();s:start();s:sample(568);s:hit();s:accepted()
end)
test('a pre-existing stun is not credited to a new spend',function()
    local s=scene();s.ally.modifiers[stun]=true;s:start();s:hit();s:none()
end)
test('a different explicit target cannot be used as evidence',function()
    local s=scene();s.dk.abilityTarget=s.bot;s:start();s:hit();s:none()
end)
test('the target must not switch between observations',function()
    local s=scene();s:sample(567.967);s.dk.abilityTarget=s.ally;s:sample(568);s:hit();s:none()
end)
test('a lost ally cannot identify a later stun',function()
    local s=scene();s:start();s.ally.visible=false;s:sample(568.033)
    s.ally.visible=true;s:hit();s:none()
end)
test('a missed frame with zero elapsed time contributes no extra sample',function()
    local s=scene(true);s:start();s.bot.casting=true;s:edge(568);s:hit();s:none()
end)
test('the original 300 ms limit is not relaxed',function()
    local s=scene(true);s:start();s:hit(568.301);s:none()
end)
test('a gap inside the own-cast evidence remains a gap',function()
    local s=scene(true);s:start();s:gap();s:hit(568.534);s:none()
end)
test('a late callback cannot revive stale evidence',function()
    local s=scene(true);s:start();s.bot.casting=true;s:edge(568.31);s:hit();s:none()
end)
test('same-frame callbacks neither renew nor lose a genuine bridge',function()
    local s=scene(true);s:start();s:gap();s:edge(568.233);s:hit();s:accepted()
end)
test('fresh observations cannot be spliced across a mana capacity change',function()
    local s=scene(true);s:start();s.bot.casting=true;s.dk.capacity=600;s:edge(568.1)
    s.dk.capacity=500;s:edge(568.233);s:hit();s:none()
end)
test('casting observations never read an invisible victim',function()
    local s=scene();s.ally.visible=false
    s.ally.GetTeam,s.ally.GetLocation,s.ally.HasModifier=forbidden,forbidden,forbidden
    s:start();s:hit();s:none()
end)
test('outside the opening no lane witness crosses the deadline',function()
    local s=scene();s:sample(599.9);s:sample(599.95);s:hit(600);s:none()
end)
test('no visible mana at release is not a debit',function()
    -- A full damage budget separately requires GetMana. Exercise only
    -- the original public observer to isolate missing evidence here.
    local s=scene();s:start()
    local observe
    for i=1,30 do
        local name,fn=debug.getupvalue(s.j.ObserveLaneStunEdge,i)
        if name=='observeInterruptCasts' then observe=fn;break end
    end
    function s:sample(at) self.clock=at;assert(observe)(self.bot,self.nearby,{})end
    s.dk.GetMana=nil;s:hit();s:none()
end)
test('ordinary movement cannot advance the lane use snapshot',function()
    local s=scene(true);s:start();s:edge(568.233);s:hit();s:none()
end)
test('different visible victims cannot prove a unique hit',function()
    local s=scene();local a=s.unit(210);a.team=2;a.name='npc_dota_hero_sniper'
    a.GetPlayerID=function()return 4 end;a.WasRecentlyDamagedByHero=function()return true end
    s.allies[3]=a;s:start();a.modifiers={[stun]=true};s:hit();s:none()
end)
test('two possible enemy casters remain ambiguous',function()
    local s=scene();local a=s:caster(7);s.nearby[2]=a;s.multiple=true;s:start()
    a.activeAbility,a.using,a.mana=nil,false,209;s:hit()
    for _,h in pairs(s.bot.publicInterruptCasts.sources)do assert(not h.untilReady[tail])end
end)
test('an ambiguous duplicate cannot take over a primary source',function()
    local s=scene();s:start();s.nearby[2]=s:caster(6);s:hit();s:none()
end)
test('a hidden caster in the casting interval breaks the chain',function()
    local s=scene(true);s:start();s.bot.casting=true;s.dk.visible=false
    local f=s.dk.GetMana;s.dk.GetMana=forbidden;s:edge(568.1)
    s.dk.GetMana,s.dk.visible=f,true;s:edge(568.233);s:hit();s:none()
end)
test('a duplicate during our cast cannot mutate unrelated public records',function()
    local s=scene(true);s:start()
    local model=s.bot.publicInterruptCasts
    local key=s.j.GetObservedSourceKey(s.bot,s.dk)
    local h=assert(model.sources[key])
    local identity=s.bot.publicSourceIdentity
    local token=identity.units[s.dk]
    local pending,flight,flying={seenAt=567},{},{}
    h.pending,h.fireFlight,h.flying=pending,flight,flying
    flight.expires=567
    h.untilReady.test={at=573}
    s.nearby[2]=s:caster(6);s.bot.casting=true;s:edge(568.1)
    assert(s.bot.publicSourceIdentity==identity and identity.units[s.dk]==token)
    assert(s.j.GetObservedSourceKey(s.bot,s.dk)==key and model.sampledAt==568 and h.sampledAt==568)
    assert(h.pending==pending and h.fireFlight==flight and h.flying==flying)
    assert(h.untilReady.test.at==573 and h.mana==278 and not h.laneCast.witness)
    s.nearby[2]=nil;s:hit();s:none()
end)
test('a canceled cast is not rescued by the last frame',function()
    local s=scene(true);s:start();s.bot.casting=true;s.dk.using=false
    s:edge(568.1);s.dk.using=true;s:edge(568.233);s:hit();s:none()
end)
for _,case in ipairs({
    {'wrong damage source',function(s)s.miss=true end},
    {'inexact mana spend',function(s)s.debit=205 end},
    {'no mana spend',function(s)s.debit=278 end},
    {'visible refresh',function(s)s.dk.refresh=true end},
    {'max mana change',function(s)s.dk.capacity=600 end},
    {'level change',function(s)s.tail.level=2 end},
    {'ranged cast',function(s)s.tail.special={AbilityCastRange=400}end},
    {'ambiguous cost',function(s)
        local a=s.ability('dragon_knight_breathe_fire');a.special={AbilityManaCost=70};s.dk.abilities[0]=a
    end},
    {'hidden source',function(s)s.dk.visible=false;s.dk.GetLocation,s.dk.GetMana=forbidden,forbidden end},
    {'source illusion',function(s)s.dk.illusion=true end},
    {'overlapping active spell',function(s)s.activeAtRelease=s.ability('dragon_knight_breathe_fire')end},
})do
    for _,own in ipairs({false,true})do
        test((own and 'own ' or 'ally ')..case[1],function()
            local s=scene(own);s:start();if own then s:gap()end
            case[2](s);s:hit();s:none()
        end)
    end
end
for _,case in ipairs({
    {'outside melee reach',function(s)s.ally.x=191 end},
    {'not alive',function(s)s.ally.dead=true end},
    {'not a hero',function(s)s.ally.hero=false end},
    {'unknown player',function(s)s.ally.GetPlayerID=function()return -1 end end},
    {'not allied',function(s)s.ally.team=3 end},
    {'ally illusion',function(s)s.ally.illusion=true end},
    {'ally invisible',function(s)s.ally.visible=false;s.ally.GetLocation,s.ally.WasRecentlyDamagedByHero=forbidden,forbidden end},
    {'observer far from impact',function(s)s.dk.x,s.ally.x=1900,1750 end},
    {'replacement body',function(s)s.ally.name='npc_dota_hero_sniper'end},
})do
    test('bystander ignores '..case[1],function()
        local s=scene();s:start();case[2](s);s:hit();s:none()
    end)
end
for _,msg in ipairs(errors)do print(msg) end
print(string.format('Lane control witness: %d passed, %d failed',passed,#errors))
if #errors>0 then os.exit(1) end
