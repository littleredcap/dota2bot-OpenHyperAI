-- Real public observer and lane budget. Costs, levels, positions and
-- timing follow R363 and R364. Resistances and attack counts are synthetic.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)
    local ok,why=pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why) end
end
local function forbidden()error('private or hidden read')end
local fire='dragon_knight_breathe_fire'
local tail='dragon_knight_dragon_tail'
local burn='modifier_dragonknight_breathefire_reduction'
local function scene()
    local s=fixture('shadow_shaman')
    s.bot.hp,s.bot.maxhp=632,760
    s.j.IsValidHero=s.actualIsValidHero
    function s:caster(id)
        local dk=self.unit(525.479)
        dk.name,dk.damage,dk.mana='npc_dota_hero_dragon_knight',0,185
        function dk:GetPlayerID()return id end
        function dk:GetManaRegen()return 1.22 end
        function dk:GetMaxMana()return self.capacity or 500 end
        function dk:FindItemSlot()return -1 end
        dk.abilities={[0]=self.ability(fire),[1]=self.ability(tail)}
        for _,a in pairs(dk.abilities) do
            a.level,a.trained=1,true
            a.GetCooldown=function()return -1 end
            a.GetCooldownTimeRemaining=forbidden
        end
        return dk
    end
    s.dk=s:caster(7)
    s.fire,s.tail=s.dk.abilities[0],s.dk.abilities[1]
    s.nearby={s.dk}
    s.bot.modifiers={}
    function s.bot:WasRecentlyDamagedByHero(enemy,since)return s.hit==enemy and since>0 end
    function s:sample(seconds)return self.j.GetVisibleThreatBudget(self.bot,seconds or 3,nil,true)end
    function s:receipt(name)
        local state=self.bot.publicInterruptCasts
        local h=state and state.sources[self.j.GetObservedSourceKey(self.bot,self.dk)]
        return h and h.untilReady[name]
    end
    function s:phase()
        self.clock,self.dk.activeAbility,self.fire.phase,self.dk.using=241.767,self.fire,true,true
        return self:sample()
    end
    function s:release()
        self.clock,self.dk.mana=241.800,95
        self.dk.activeAbility,self.fire.phase,self.dk.using=nil,false,false
        return self:sample()
    end
    function s:impact()
        self.clock,self.hit,self.bot.modifiers[burn]=241.967,self.dk,true
        return self:sample()
    end
    function s:approach()
        self.clock,self.dk.x,self.dk.mana=228.567,210,149
        self.dk.activeAbility,self.dk.using=self.tail,true
        return self:sample()
    end
    function s:stun()
        self.clock,self.dk.x,self.dk.mana=228.600,200.283,79
        self.dk.activeAbility,self.dk.using=nil,false
        self.hit,self.bot.modifiers.modifier_stunned=self.dk,true
        return self:sample()
    end
    return s
end

test('R364 confirmed Tail outside direct range',function()
    local s=scene()
    s:approach()
    local r=s:stun()
    local receipt=assert(s:receipt(tail),'missing extended debit')
    assert(receipt.laneOnly and math.abs(receipt.at-236.567)<.001 and r.spellDamage==0)
    s.clock,s.dk.mana,s.bot.modifiers=230.967,171,{}
    assert(s:sample().spellDamage==80)
    local tp=s.j.GetTeleportDecision(s.bot)
    assert(not tp.canStart and tp.risk.tpControl==tail and tp.risk.spellDamage==140)
end)
test('R364 cost, phase and impact switch to remaining affordable Tail',function()
    local s=scene()
    s:phase()
    local r=s:release()
    assert(not s:receipt(fire) and r.spellDamage==80)
    s:impact()
    local receipt=assert(s:receipt(fire),'spent Breathe Fire still in plan')
    assert(receipt.laneOnly and math.abs(receipt.at-248.767)<.001)
    s.clock,s.dk.mana,s.dk.x=243.400,97,55
    local _,risk=s.j.ShouldDisengageLane(s.bot)
    assert(risk.spellDamage==60 and s:sample(4.38).spellDamage==60,'retained the spent cast or erased the alternative')
    assert(s.j.GetVisibleThreatBudget(s.bot,3).spellDamage==80)
    assert(s.j.GetTeleportDecision(s.bot).risk.spellDamage==80)
end)
test('R363 205.633 release, 206.100 hit and 209.733 plan',function()
    local s=scene()
    s.clock,s.dk.mana,s.dk.x=205.600,353,991
    s.dk.activeAbility,s.fire.phase,s.dk.using=s.fire,true,true
    s:sample()
    s.clock,s.dk.mana,s.dk.activeAbility,s.fire.phase,s.dk.using=205.633,263,nil,false,false
    assert(s:sample().spellDamage>0 and not s:receipt(fire))
    s.clock=205.900
    s:sample()
    s.clock,s.hit,s.bot.modifiers[burn]=206.100,s.dk,true
    s:sample()
    s.clock,s.dk.x,s.dk.mana=209.733,435,268
    assert(s:sample().spellDamage==60)
    assert(s.j.GetTeleportDecision(s.bot).risk.spellDamage==140)
    s.clock=212.600
    assert(s:sample().spellDamage==140 and not s:receipt(fire))
end)
test('regular direct Tail still covers TP',function()
    local s=scene()
    s:approach()
    s.clock,s.dk.x,s.dk.mana=228.600,164,79
    s.dk.activeAbility,s.dk.using=nil,false
    s.hit,s.bot.modifiers.modifier_stunned=s.dk,true
    s:sample()
    assert(not s:receipt(tail).laneOnly)
    s.clock,s.bot.modifiers=229,{}
    assert(not s.j.GetTeleportDecision(s.bot).risk.tpControl)
end)
test('fresh Tail use with an explicit public target',function()
    local s=scene()
    s.dk.abilityTarget=s.bot
    s:approach();s:stun()
    assert(s:receipt(tail).laneOnly)
end)
test('edge spell cannot suppress normal cooldown after its deadline',function()
    local s=scene()
    s:approach();s:stun()
    local deadline=s:receipt(tail).at
    s.clock=deadline
    assert(s:sample().spellDamage==60 and not s:receipt(tail))
end)
test('same-frame impact, no inferred control from Breathe Fire',function()
    local s=scene()
    s.dk.abilities[1]=nil
    s:phase()
    s.hit,s.bot.modifiers[burn]=s.dk,true
    s:release()
    assert(s:receipt(fire).laneOnly and not s.j.GetTeleportDecision(s.bot).risk.tpControl)
end)
test('continued polls do not renew or charge a second cooldown',function()
    local s=scene()
    s:phase();s:release();s:impact()
    local receipt=assert(s:receipt(fire))
    for i=1,4 do
        s.clock=242+i/10
        s:sample()
        assert(s:receipt(fire)==receipt)
    end
    s.clock=246
    assert(s:sample().spellDamage==80,'an affordable second cast in the horizon must return')
end)
test('visible recast supersedes the conservative estimate',function()
    local s=scene()
    s:phase();s:release();s:impact()
    assert(s:receipt(fire))
    s.clock,s.dk.activeAbility,s.fire.phase=242,s.fire,true
    assert(s:sample().spellDamage==80 and not s:receipt(fire))
end)
test('fresh visible refresh clears the same source',function()
    local s=scene()
    s:phase();s:release();s:impact()
    assert(s:receipt(fire))
    s.clock=242
    function s.dk:FindItemSlot(key)return key=='item_refresher' and 0 or -1 end
    assert(s:sample().spellDamage==80 and not s:receipt(fire))
end)
test('two near-simultaneous possible hits are not attributed',function()
    local s=scene()
    local other=s:caster(8)
    s.nearby[2]=other
    other.activeAbility,other.abilities[0].phase=other.abilities[0],true
    s:phase()
    other.activeAbility,other.abilities[0].phase,other.mana=nil,false,95
    s:release()
    s.bot.WasRecentlyDamagedByHero=function()return true end
    s:impact()
    for _,h in pairs(s.bot.publicInterruptCasts.sources)do assert(not h.untilReady[fire])end
end)
test('exposure clock cannot carry into the next stage',function()
    local s=scene()
    s.clock,s.dk.activeAbility,s.fire.phase=599.600,s.fire,true
    s:sample()
    s.clock,s.dk.mana,s.dk.activeAbility,s.fire.phase=599.633,95,nil,false
    s:sample()
    s.clock,s.hit,s.bot.modifiers[burn]=599.800,s.dk,true
    assert(s:sample().spellDamage==60)
    s.clock=600
    assert(s:sample().spellDamage==80)
end)
local function duplicateCost(s,value)
    local a=s.ability('shadow_shaman_ether_shock')
    a.special={AbilityManaCost=value}
    s.dk.abilities[2]=a
end
local function fog(s)
    s.dk.visible=false
    s.dk.GetAbilityInSlot,s.dk.GetMana,s.dk.GetMaxMana,s.dk.GetLocation=forbidden,forbidden,forbidden,forbidden
end
local function refresh(s)
    function s.dk:FindItemSlot()return 1 end
end
local tailCases={
    {'no observed reach order',function(s)s.dk.activeAbility=nil;s:sample()end},
    {'no witnessed use',function(s)s.dk.using=false;s:sample()end},
    {'explicit other target',function(s)s.dk.abilityTarget=s.unit(50);s:sample()end},
    {'out of public effect reach',function(s)
        s.clock,s.dk.x,s.dk.mana,s.dk.activeAbility=228.600,232.01,79,nil
        s.hit,s.bot.modifiers.modifier_stunned=s.dk,true
        s:sample()
    end,true},
    {'no damage by this source',function(s)s.bot.WasRecentlyDamagedByHero=function()return false end end},
    {'ambiguous cost',function(s)duplicateCost(s,70)end},
    {'no mana spend',function(s)s.dk.mana=79;s:sample()end},
    {'stale witness',function(s)s.clock=228.1;s:sample()end},
    {'clock rollback',function(s)s.clock=229;s:sample()end},
    {'same mana delta with changed max',function(s)s.dk.capacity=620 end},
    {'unknown capacity',function(s)s.dk.GetMaxMana=function()return nil end end},
    {'refresh',refresh},
    {'fog',fog},
    {'mismatched owner',function(s)s.dk.name='npc_dota_hero_rubick' end},
    {'no visible area',function(s)s.tail.special={aoe=0}end},
    {'ordinary spell active on previous tick',function(s)s.dk.activeAbility=s.fire;s:sample()end},
}
for _,case in ipairs(tailCases) do
    test('Tail '..case[1],function()
        local s=scene()
        s:approach();case[2](s)
        if not case[3] then s:stun() end
        assert(not s:receipt(tail) and #s.actions==0)
    end)
end
local fireCases={
    {'no visible phase',function(s)s.fire.phase=false;s:sample()end},
    {'cancelled without spend',function(s)s.dk.mana=95;s:sample()end},
    {'another cost',function(s)s.dk.mana=165;s:sample()end},
    {'duplicate mana cost',function(s)duplicateCost(s,90)end},
    {'Treads change',function(s)s.dk.capacity=380 end},
    {'unknown max',function(s)s.dk.GetMaxMana=function()return 0 end end},
    {'stale phase',function(s)s.clock=241.499;s:sample()end},
    {'already burning',function(s)s.bot.modifiers[burn]=true;s:sample()end},
    {'rank change',function(s)s.fire.level=2 end},
    {'crossed caster',function(s)s.dk=s:caster(8);s.nearby={s.dk} end},
    {'no matching self hit',function(s)s.bot.WasRecentlyDamagedByHero=function()return false end end},
    {'fog before release',fog},
    {'refresh before release',refresh},
    {'unlearned spell',function(s)s.fire.level=0;s.fire.trained=false end},
    {'no known flight speed',function(s)s.fire.special={speed=0}end},
    {'fog before impact',fog,true},
    {'lost source before impact',function(s)
        s.clock=241.900;s.nearby={};s:sample();s.nearby={s.dk}
    end,true},
    {'refresh before impact',refresh,true},
    {'late unrelated impact',function(s)
        s.clock=243.800;s:sample()
        s.clock,s.hit,s.bot.modifiers[burn]=243.900,s.dk,true
        s:sample()
    end,true,true},
}
for _,case in ipairs(fireCases) do
    test('Fire '..case[1],function()
        local s=scene()
        s:phase()
        if not case[3] then case[2](s) end
        s:release()
        if case[3] then case[2](s) end
        if not case[4] then s:impact() end
        assert(not s:receipt(fire) and #s.actions==0)
    end)
end
-- R365 direct victims, observed costs and hit distances. Consecutive
-- pre-hit samples are explicit inputs; the match trace was throttled.
local function useTail(s,at)
    s.clock=at
    s.dk.activeAbility,s.dk.using=s.tail,true
    s:sample()
end
local function hitTail(s,at)
    s.clock=at
    s.dk.activeAbility,s.dk.using,s.dk.mana=nil,false,s.dk.mana-70
    s.hit,s.bot.modifiers.modifier_stunned=s.dk,true
    return s:sample()
end
for _,row in ipairs({{333.100,316.798,168},{359.333,313.826,79},{375.400,279.986,76}}) do
    test('R365 consecutive visible Tail uses followed by impact at '..row[1],function()
        local s=scene()
        local at=row[1]
        s.dk.x,s.dk.mana=row[2],row[3]
        useTail(s,at-.066);useTail(s,at-.033)
        s:sample() -- repeated poll on the second frame is not a new witness
        hitTail(s,at)
        local r=assert(s:receipt(tail),'missing witnessed debit')
        assert(r.laneOnly and math.abs(r.at-(at-.033+8))<.001 and #s.actions==0)
        s.clock,s.dk.x,s.dk.mana,s.bot.modifiers=at+.1,120,168,{}
        assert(s:sample().spellDamage==80,'only the spent stun should be absent')
        assert(s.j.GetVisibleThreatBudget(s.bot,3).spellDamage==140)
        local tp=s.j.GetTeleportDecision(s.bot)
        assert(not tp.canStart and tp.risk.tpControl==tail and tp.risk.spellDamage==140)
    end)
end
local chainCases={
    {'one frame even with repeated polls',function(s)s.clock=333.034;s:sample()end,true},
    {'prior ability no longer in use',function(s)s.dk.using=false;s:sample()end},
    {'other explicit target between frames',function(s)s.dk.abilityTarget=s.unit(30);s:sample();s.dk.abilityTarget=nil end},
    {'visible source loss',function(s)s.nearby={};s:sample();s.nearby={s.dk}end},
    {'different caster',function(s)s.dk=s:caster(8);s.tail=s.dk.abilities[1];s.dk.x=315;s.nearby={s.dk}end},
    {'stale first sample',function(s)s.clock=332.71;s:sample()end},
    {'new mana pool',function(s)s.dk.capacity=650 end},
    {'ambiguous spend',function(s)duplicateCost(s,70)end},
    {'refresh before impact',refresh},
    {'wrong source of damage',function(s)s.bot.WasRecentlyDamagedByHero=function()return false end end},
    {'pre-existing stun',function(s)s.bot.modifiers.modifier_stunned=true end},
}
for _,case in ipairs(chainCases)do
    test('distant Tail rejects '..case[1],function()
        local s=scene()
        s.dk.x,s.dk.mana=316.798,168
        useTail(s,333.034)
        case[2](s)
        if not case[3] then useTail(s,333.067) end
        hitTail(s,333.100)
        assert(not s:receipt(tail) and #s.actions==0)
    end)
end
test('a confirmed distant Tail needs a fresh impact even after continuous approach',function()
    local s=scene();s.dk.x=313.826
    useTail(s,359.267);useTail(s,359.300);hitTail(s,359.601)
    assert(not s:receipt(tail))
end)
test('distant Tail must still witness a new matching stun',function()
    local s=scene();s.dk.x=279.986
    useTail(s,375.334);useTail(s,375.367)
    s.clock,s.dk.mana,s.hit,s.dk.activeAbility,s.dk.using=375.4,115,s.dk,nil,false
    s:sample();assert(not s:receipt(tail))
end)
test('two possible distant casters make the release ambiguous',function()
    local s=scene();local other=s:caster(8)
    s.nearby[2]=other;other.activeAbility,other.using=other.abilities[1],true
    useTail(s,333.034);useTail(s,333.067)
    other.activeAbility,other.using,other.mana=nil,false,115
    s.bot.WasRecentlyDamagedByHero=function()return true end
    hitTail(s,333.1)
    for _,h in pairs(s.bot.publicInterruptCasts.sources)do assert(not h.untilReady[tail])end
end)
test('fresh distant cast is superseded by actual visible refresh',function()
    local s=scene();useTail(s,333.034);useTail(s,333.067);hitTail(s,333.100)
    assert(assert(s:receipt(tail),'missing prior Tail receipt').laneOnly)
    refresh(s);s.clock=333.2;s:sample();assert(not s:receipt(tail))
end)
-- R365 294.467 to 294.800 had no intermediate full risk sample.
-- An earlier item hook observing this impact is a counterfactual input.
local function releasedFire(s)
    s.clock,s.dk.mana,s.dk.x=294.300,190,488
    s.dk.activeAbility,s.fire.phase,s.dk.using=s.fire,true,true
    s:sample()
    s.clock,s.dk.mana,s.dk.activeAbility,s.fire.phase,s.dk.using=294.333,100,nil,false,false
    s:sample()
    s.clock,s.dk.mana=294.467,206 -- visible Wand after the release
    s:sample()
end
local function earlyBurn(s)
    s.clock,s.hit,s.bot.modifiers[burn]=294.533,s.dk,true
    s.j.ObserveLaneStunEdge(s.bot)
end
local function nextSample(s)
    s.clock,s.hit,s.bot.modifiers[burn]=294.800,nil,true
    return s:sample()
end
test('R365 a unique in-flight Fire with a witnessed hit survives the delayed risk poll',function()
    local s=scene();releasedFire(s);earlyBurn(s)
    assert(s.bot.publicInterruptCasts.sampledAt==294.467 and not s:receipt(fire))
    local r=nextSample(s)
    local stamp=assert(s:receipt(fire),'missed early public hit')
    assert(stamp.laneOnly and math.abs(stamp.at-301.300)<.001 and r.spellDamage==60)
    assert(s.j.GetTeleportDecision(s.bot).risk.spellDamage==140)
    assert(#s.actions==0)
end)
test('R365 the unobserved gap itself cannot establish a hit',function()
    local s=scene();releasedFire(s)
    s.clock,s.hit,s.bot.modifiers[burn]=294.800,s.dk,true
    s:sample();assert(not s:receipt(fire))
end)
test('missing source during a gap forbids bridging even after it returns',function()
    local s=scene();releasedFire(s)
    s.clock,s.nearby=294.5,{};s.j.ObserveLaneStunEdge(s.bot)
    s.nearby={s.dk};earlyBurn(s);nextSample(s)
    assert(not s:receipt(fire))
end)
test('a post-hit visibility interruption cannot bridge into the next risk sample',function()
    local s=scene();releasedFire(s);earlyBurn(s)
    s.clock,s.nearby=294.600,{};s.j.ObserveLaneStunEdge(s.bot)
    s.nearby={s.dk};nextSample(s);assert(not s:receipt(fire))
end)
test('a second fire in flight prevents the isolated early receipt',function()
    local s=scene();local other=s:caster(8);s.nearby[2]=other
    other.activeAbility,other.abilities[0].phase=other.abilities[0],true
    local before=s.sample
    function s:sample()
        if self.clock==294.333 then other.mana,other.activeAbility,other.abilities[0].phase=95,nil,false end
        return before(self)
    end
    releasedFire(s);earlyBurn(s);nextSample(s)
    for _,h in pairs(s.bot.publicInterruptCasts.sources)do assert(not h.untilReady[fire])end
end)
test('an early Fire sample cannot invent a missing matching hit or modifier',function()
    for _,proof in ipairs({'modifier','damage','source','stale-first','stale-next','late','refresh','hidden','recast'})do
        local s=scene();releasedFire(s)
        s.clock,s.hit,s.bot.modifiers[burn]=294.533,s.dk,true
        if proof=='modifier'then s.bot.modifiers[burn]=nil
        elseif proof=='damage'then s.hit=nil
        elseif proof=='source'then s.hit=s.unit(40)
        elseif proof=='stale-first'then s.clock=294.768
        elseif proof=='stale-next'then s.clock=294.47
        elseif proof=='late'then s.clock=296
        elseif proof=='refresh'then refresh(s)
        elseif proof=='hidden'then fog(s)
        elseif proof=='recast'then s.dk.activeAbility,s.fire.phase=s.fire,true end
        s.j.ObserveLaneStunEdge(s.bot)
        if proof~='late'then nextSample(s)end
        assert(not s:receipt(fire),proof)
    end
end)
test('a visible burn without same-source damage is not completed by a later unrelated attack',function()
    local s=scene();releasedFire(s)
    s.clock,s.bot.modifiers[burn]=294.500,true
    s.j.ObserveLaneStunEdge(s.bot)
    earlyBurn(s);nextSample(s)
    assert(not s:receipt(fire))
end)
test('a lost early modifier cannot be revived by a later impact',function()
    local s=scene();releasedFire(s);earlyBurn(s)
    s.clock,s.bot.modifiers[burn]=294.600,nil
    s.j.ObserveLaneStunEdge(s.bot)
    nextSample(s);assert(not s:receipt(fire))
end)
test('an expired flight cannot be extended by early observations',function()
    local s=scene();releasedFire(s)
    local h=s.bot.publicInterruptCasts.sources[s.j.GetObservedSourceKey(s.bot,s.dk)]
    assert(h.fireFlight);h.fireFlight.expires=294.620
    earlyBurn(s);nextSample(s);assert(not s:receipt(fire))
end)
test('a newly invisible source cannot be used at the next risk sample',function()
    local s=scene();releasedFire(s);earlyBurn(s);fog(s)
    nextSample(s);assert(not s:receipt(fire))
end)
test('an early hit must not move the general stun and mana clock',function()
    local s=scene();releasedFire(s);earlyBurn(s)
    s.dk.x,s.dk.mana=150,136
    s.clock,s.bot.modifiers.modifier_stunned=294.800,true
    s:sample();assert(not s:receipt(tail) and assert(s:receipt(fire),'missing observed early impact').laneOnly)
end)
for _,why in ipairs(errors) do io.stderr:write(why,'\n')end
print('Observed lane cast: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'cast observations')
