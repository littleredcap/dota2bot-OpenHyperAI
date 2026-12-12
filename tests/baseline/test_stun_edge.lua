-- R363. Both heroes saw 295 -> 225 mana at 481.467 and took Dragon
-- Tail damage. Treads changed the public value to 173 before the normal
-- 481.600 observation. Recreate the actual observer and Buyback callback.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)
    local ok,why=pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why) end
end
local function replace(fn,key,value)
    for i=1,80 do
        local k=debug.getupvalue(fn,i)
        if not k then break end
        if k==key then debug.setupvalue(fn,i,value);return end
    end
    error('missing '..key)
end
local function forbidden()error('unexpected hidden or private read')end
local function scene(primary)
    local s=fixture(primary and 'shadow_shaman' or 'skeleton_king')
    s.j.IsValidHero=s.actualIsValidHero
    s.clock=primary and 481.433 or 481.400
    s.dk=s.unit(primary and 173.382 or 184.400)
    s.dk.name,s.dk.mana='npc_dota_hero_dragon_knight',295
    function s.dk:GetPlayerID()return 7 end
    function s.dk:GetManaRegen()return self.manaRegen or 2.89 end
    function s.dk:FindItemSlot()return -1 end
    s.tail=s.ability('dragon_knight_dragon_tail')
    s.tail.level,s.tail.trained=1,true
    s.tail.GetCooldown=function()return -1 end
    s.tail.GetCooldownTimeRemaining=forbidden
    s.dk.abilities={[1]=s.tail}
    s.nearby={s.dk}
    local d,a,r=184.4,61.52,173.382
    local x=(d*d+a*a-r*r)/(2*d)
    s.ally=s.unit(x)
    s.ally.y,s.ally.team=math.sqrt(a*a-x*x),2
    s.ally.name='npc_dota_hero_shadow_shaman'
    function s.ally:GetPlayerID()return 4 end
    function s.ally:GetLocation()return {x=self.x,y=self.y}end
    s.allies=primary and {s.bot} or {s.bot,s.ally}
    local function damage(u,enemy,since)
        return u.hit and enemy==s.dk and since>=.033
    end
    s.bot.WasRecentlyDamagedByHero,s.ally.WasRecentlyDamagedByHero=damage,damage
    s.bot.IsStunned=function()return s.engineStunned==true end
    function s:sample()return self.j.GetVisibleThreatBudget(self.bot,3)end
    function s:receipt()
        local model=self.bot.publicInterruptCasts
        local h=model and model.sources[self.j.GetObservedSourceKey(self.bot,self.dk)]
        return h and h.untilReady.dragon_knight_dragon_tail
    end
    function s:stun()
        self.clock,self.dk.mana,self.engineStunned=481.467,225,true
        self.bot.modifiers,self.ally.modifiers={modifier_stunned=true},{modifier_stunned=true}
        self.bot.hit,self.ally.hit=true,true
    end
    s.module.SkillsComplement=function()s.atSkills=s:receipt()end
    s:loadGeneric()
    for _,key in ipairs({'ItemUsageComplement','BuybackUsageComplement','UseGlyph'}) do
        replace(s.env.BuybackUsageThink,key,function()end)
    end
    return s
end

local function replay(primary,trace)
    local s=scene(primary)
    s.bot.xingyiControlInputTrace=trace
    local expected=s.clock+8
    assert(s.tail:GetCastRange()==150 and s.tail:GetManaCost()==70 and s.tail:GetSpecialValueFloat('aoe')==50)
    s:sample()
    s:stun()
    s.env.BuybackUsageThink()
    assert(s.atSkills and math.abs(s.atSkills.at-expected)<1e-6,'first public 70 mana debit missed')
    local receipt=s:receipt()
    s.clock,s.dk.mana,s.dk.manaRegen=481.533,173,2.39
    s.env.BuybackUsageThink()
    assert(s.bot.publicInterruptCasts.sampledAt==481.467 and s:receipt()==receipt)
    s.clock=481.600
    s:sample()
    assert(s:receipt()==receipt and #s.actions==0)
    s.clock,s.bot.modifiers,s.dk.mana=483.700,{},157
    assert(s.j.GetTeleportDecision(s.bot).canStart,'the already spent Tail still blocks TP in isolation')
    s.clock=expected
    s:sample()
    assert(not s:receipt() and not s.j.GetTeleportDecision(s.bot).canStart,'a stale cooldown masks a threat')
end
test('R363 direct victim',function()replay(true,false)end)
test('R363 adjacent victim',function()replay(false,false)end)
test('R363 trace independent',function()replay(false,true)end)
test('same observer on a normal decision',function()
    local s=scene()
    s:sample();s:stun();s:sample()
    assert(s:receipt())
end)
test('direct boundary needs no ally',function()
    local s=scene(true)
    s.dk.x=182
    s:sample();s:stun()
    s.bot.GetNearbyHeroes=forbidden
    s.env.BuybackUsageThink()
    assert(s:receipt())
end)
test('second victim at the public area boundary',function()
    local s=scene()
    s.dk.x,s.ally.x,s.ally.y=232,82,0
    s:sample();s:stun();s.env.BuybackUsageThink()
    assert(s:receipt())
end)
test('the regular observer cannot renew the deadline on the same tick',function()
    local s=scene()
    s:sample();s:stun();s.env.BuybackUsageThink()
    local receipt=assert(s:receipt())
    s:sample();s.env.BuybackUsageThink()
    assert(s:receipt()==receipt)
end)
test('early receipt is released with lost vision',function()
    local s=scene()
    s:sample();s:stun();s.env.BuybackUsageThink()
    assert(s:receipt())
    s.clock,s.dk.visible=481.567,false
    s.dk.GetMana=forbidden
    s:sample()
    assert(not s:receipt())
end)
test('no new sampling without a fresh onset',function()
    local s=scene()
    s:sample()
    s.env.GetUnitList=forbidden
    s.clock=481.467
    s.env.BuybackUsageThink()
    s:stun()
    s.clock=481.400
    s.env.BuybackUsageThink()
    s.clock=481.399
    s.env.BuybackUsageThink()
    s.clock=481.701
    s.env.BuybackUsageThink()
    assert(s.bot.publicInterruptCasts.sampledAt==481.400 and not s:receipt())
end)
test('no model is not evidence',function()
    local s=scene()
    s:stun()
    s.env.GetUnitList=forbidden
    s.env.BuybackUsageThink()
    assert(not s.bot.publicInterruptCasts)
end)
test('no public spend when the only observed debit is 122',function()
    local s=scene()
    s:sample();s:stun()
    s.clock,s.dk.mana=481.600,173
    s:sample()
    assert(not s:receipt())
end)
test('two plausible casters remain ambiguous',function()
    local s=scene(true)
    local other=s.unit(160)
    other.name,other.mana,other.abilities=s.dk.name,295,s.dk.abilities
    function other:GetPlayerID()return 9 end
    s.nearby={s.dk,other}
    s:sample();s:stun()
    other.mana=225
    s.bot.WasRecentlyDamagedByHero=function()return true end
    s.env.BuybackUsageThink()
    for _,h in pairs(s.bot.publicInterruptCasts.sources) do assert(not next(h.untilReady)) end
end)
local negatives={
    {'self only',function(s)s.allies={s.bot}end},
    {'no allied stun',function(s)s.ally.modifiers={}end},
    {'ally hit by another caster',function(s)s.ally.hit=false end},
    {'no damage to self',function(s)s.bot.hit=false end},
    {'stun flag without modifier',function(s)s.bot.modifiers={}end},
    {'not a hero',function(s)s.ally.hero=false end},
    {'unrelated unit',function(s)s.ally.team=3 end},
    {'dead ally',function(s)s.ally.dead=true end},
    {'fake ally',function(s)s.ally.illusion=true end},
    {'ally outside impact area',function(s)s.ally.x,s.ally.y=82.01,0 end},
    {'ally outside cast reach',function(s)s.ally.x,s.ally.y=1,0 end},
    {'caster outside possible impact',function(s)s.dk.x,s.ally.x,s.ally.y=232.01,82,0 end},
    {'no public area',function(s)s.tail.special={aoe=0}end},
    {'invalid area',function(s)s.tail.special={aoe=0/0}end},
    {'unbounded area',function(s)s.tail.special={aoe=math.huge}end},
    {'hidden ally',function(s)
        s.ally.visible=false
        s.ally.GetLocation,s.ally.GetTeam,s.ally.WasRecentlyDamagedByHero=forbidden,forbidden,forbidden
    end},
    {'hidden enemy',function(s)
        s.dk.visible=false
        s.dk.GetLocation,s.dk.GetMana,s.dk.GetAbilityInSlot=forbidden,forbidden,forbidden
    end},
    {'unchanged mana',function(s)s.dk.mana=295 end},
    {'other debit',function(s)s.dk.mana=173 end},
    {'inactive ability',function(s)s.tail.trained,s.tail.level=false,0 end},
    {'non-instant spell',function(s)s.tail.special={AbilityCastPoint=.3}end},
    {'same cost on another trained slot',function(s)
        local other=s.ability('dragon_knight_breathe_fire')
        other.special,other.trained={AbilityManaCost=70},true
        s.dk.abilities[0]=other
    end},
    {'refresher visible',function(s)s.dk.FindItemSlot=function()return 1 end end},
    {'dead observer',function(s)s.bot.dead=true end},
    {'stun already observed',function(s)s.bot.publicInterruptCasts.stunned=true end},
    {'out of window',function(s)s.clock=600;s.bot.publicInterruptCasts.sampledAt=599.933 end},
}
for _,case in ipairs(negatives) do
    test(case[1],function()
        local s=scene()
        s:sample();s:stun()
        case[2](s)
        s.env.BuybackUsageThink()
        assert(not s:receipt() and not s.atSkills and #s.actions==0 and not s.cleared)
    end)
end
for _,why in ipairs(errors) do io.stderr:write(why,'\n') end
print('Stun edge: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'stun edge regression')
