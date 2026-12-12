-- R372, 567.733-568.333. Tail was observed active (277 mana, 70 cost,
-- zero cast point, 150 range) and hit at 167.063. The 300.9 approach is
-- interpolated. Attack timing and net physical damage are synthetic inputs
-- bracketing the third-hit cutoff, not a claim about the live winning plan.
local fixture = dofile('tests/baseline/patch742_fixture.lua')
local passed, errors = 0, {}
local function test(name, fn)
    local ok, why = pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why) end
end

local tail = 'dragon_knight_dragon_tail'
local function scene(distance, name)
    local s = fixture('skeleton_king')
    s.clock,s.bot.hp,s.bot.maxhp = 567.933,691,1070
    local dk = s.unit(distance or 300.9)
    dk.name,dk.damage,dk.mana = 'npc_dota_hero_dragon_knight',58,277
    function dk:GetCurrentMovementSpeed() return 365 end
    function dk:GetAttackPoint() return 0.5 end
    function dk:GetSecondsPerAttack() return 1.0667 end
    function dk:GetManaRegen() return 2.89 end
    function dk:FindItemSlot() return -1 end
    local a = s.ability(name or tail)
    function a:GetCooldownTimeRemaining() error('private cooldown') end
    dk.abilities = {[1]=a}
    s.nearby,s.dk,s.spell = {dk},dk,a
    function s.bot:GetActualIncomingDamage(n,kind)
        if kind==s.env.DAMAGE_TYPE_MAGICAL then return n*44/60 end
        return n
    end
    function s:lane(horizon)
        return self.j.GetVisibleThreatBudget(self.bot,horizon or 3,nil,true)
    end
    return s
end

test('direct stun and third attack both fit',function()
    local s=scene()
    s.dk.activeAbility,s.dk.using=s.spell,true
    local r=s:lane()
    assert(r.heroDamage==218 and r.spellDamage==44,r.heroDamage)
    assert(r.heroPlans[1].path==tail and r.heroPlans[1].cost==70)
    assert(#s.actions==0)
end)
test('observed contact just outside nominal range',function()
    local s=scene(167.063)
    -- Retain the public projectile speed even for a zero cast point.
    assert(s:lane(.10).spellDamage==0)
    assert(s:lane(.11).spellDamage==44)
end)
test('collision allowance counted once',function()
    local s=scene(182)
    assert(s:lane(.114).spellDamage==44)
    s.dk.x=183
    assert(s:lane(.114).spellDamage==0)
end)
test('splash is not direct reach',function()
    local s=scene(350)
    function s.spell:GetAOERadius() return 600 end
    assert(s:lane(.3).spellDamage==0)
end)
test('arrival and damage agree on direct reach despite a larger splash',function()
    local s=dofile('tests/baseline/opening_trade_fixture.lua')()
    local b=s.bot.v
    b.name,b.x,b.y,b.hp,b.maxhp='npc_dota_hero_shadow_shaman',0,0,507,840
    b.recentDamage,b.range,b.interval,b.mode,b.action,b.activity=false,400,1.356,1,4,1502
    s.env.BOT_MODE_ATTACK,s.env.BOT_MODE_RETREAT=2,4
    s.env.BOT_ACTION_TYPE_ATTACK,s.env.DAMAGE_TYPE_MAGICAL=4,2
    function s.bot:IsMagicImmune() return false end
    function s.bot:GetCurrentActiveAbility() return nil end
    local dk=s.unit{hero=true,team=3,pid=6,name='npc_dota_hero_dragon_knight',
        x=390,range=150,point=.3,interval=1.3,damage=65,move=310}
    local a=fixture('skeleton_king').ability(tail)
    function a:GetAOERadius() return 600 end
    function dk:GetMana() return 277 end
    function dk:GetAbilityInSlot(slot) if slot==1 then return a end end
    function dk:GetCurrentActiveAbility() return nil end
    function dk:IsSilenced() return false end
    s.enemies={dk,s.unit{hero=true,team=3,pid=9,name='npc_dota_hero_warlock',
        x=700,range=600,point=.3,interval=1.3,damage=72.6}}
    s.nearby={}
    local _,r=s.j.ShouldDisengageLane(s.bot)
    local eta=(390-182)/310+182/1600
    assert(r.channelControl==tail and math.abs(r.channelArrival-eta)<.00001,tostring(r.channelArrival))
    assert(s.j.GetVisibleThreatBudget(s.bot,eta-.001,nil,true).spellDamage==0)
    assert(s.j.GetVisibleThreatBudget(s.bot,eta+.001,nil,true).spellDamage==60)
end)

test('legacy TP estimate keeps its splash and collision rule',function()
    local s=scene(350)
    function s.spell:GetAOERadius() return 600 end
    assert(s.j.GetVisibleThreatBudget(s.bot,.3,true).spellDamage==44)
end)
test('other callers retain the nominal range',function()
    local s=scene()
    local r=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(r.heroDamage==174 and r.heroPlans[1].path=='attack')
end)
test('ordinary instant spell keeps nominal range',function()
    local s=scene(nil,'ordinary_spell')
    s.spell.special={damage=60,AbilityManaCost=70,AbilityCastRange=150}
    function s.spell:GetTargetTeam() return 2 end
    assert(s:lane().heroDamage==174)
end)
test('nonzero cast point retains existing timing',function()
    local s=scene()
    function s.spell:GetCastPoint() return .01 end
    assert(s:lane().heroDamage==174)
end)
test('same visible geometry a little closer',function()
    assert(scene(270):lane().heroDamage==218)
end)
test('same visible geometry outside the third attack window',function()
    assert(scene(325):lane().heroDamage==160)
end)
test('insufficient mana within the horizon',function()
    local s=scene()
    s.dk.mana=60
    assert(s:lane().heroDamage==174)
end)
test('spent public control cannot return early',function()
    local s=scene()
    s:lane()
    local source=s.j.GetObservedSourceKey(s.bot,s.dk)
    s.bot.publicInterruptCasts.sources[source].untilReady[tail]={at=s.clock+4,level=1,laneOnly=true}
    assert(s:lane().heroDamage==174)
end)
test('a second estimate does not spend mana or issue an order',function()
    local s=scene()
    local a,b=s:lane(),s:lane()
    assert(a.heroDamage==b.heroDamage and s.dk.mana==277 and #s.actions==0)
end)
test('a fresh approach cannot enlarge remembered contact range',function()
    local s=scene()
    local r=s:lane()
    -- Synthetic public radii are16+16. Physical contact is182, but
    -- the instant-control approach allowance must not become remembered reach.
    assert(r.heroObservations[s.dk].reach==182)
    s.dk.x=240;s.clock=s.clock+.033
    assert(s:lane().heroObservations[s.dk].reach==182)
end)
test('a hidden caster is not inspected',function()
    local s=scene()
    s.dk.visible=false
    local function private() error('hidden input') end
    s.dk.GetMana,s.dk.GetLocation,s.dk.GetAbilityInSlot=private,private,private
    assert(s:lane().heroDamage==0)
end)

for _,why in ipairs(errors) do io.stderr:write(why,'\n') end
print('Lane control reach: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'lane control reach regression')
