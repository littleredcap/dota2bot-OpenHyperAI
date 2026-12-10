local fixture = dofile('tests/baseline/patch742_fixture.lua')
local passed, errors = 0, {}

local function test(name, run)
    local ok, reason = pcall(run)
    if ok then passed = passed + 1
    else errors[#errors+1] = name..': '..tostring(reason) end
end

local function setup()
    local s = fixture('sniper')
    s.clock = 536.733
    s.bot.hp, s.bot.maxhp, s.bot.regen = 209, 800, 0
    s.bot.modifiers = {modifier_sniper_assassinate=true}
    s.item = s.ability('item_tpscroll')
    s.item.GetChannelTime = function() return s.channelTime or 3 end
    s.aim = s.ability('sniper_assassinate')
    -- Match the current client definition rather than any older fixture rank.
    s.aim.special = {AbilityCastPoint=2, AbilityCastRange=3000, damage=300, projectile_speed=2500}
    s.aim.phase = true
    s.source = s.unit(958)
    s.source.damage = 0
    s.source.abilities = {[0]=s.aim}
    s.source.activeAbility = s.aim
    s.source.mana = 0                    -- a phase already underway does not need an unspent cast budget
    s.nearby = {s.source}
    s.bot.GetActualIncomingDamage = function(_,raw) return raw * .75 end
    function s:decide() return self.j.GetTeleportDecision(self.bot,self.item) end
    function s:continuing(seconds)
        self.bot.modifiers.modifier_teleporting = true
        self.bot.modifierDurations = {modifier_teleporting=seconds}
    end
    return s
end

test('a continuously observed phase keeps the elapsed windup instead of restarting it', function()
    local s=setup()
    s:continuing(2.867)
    s:decide()
    for _,t in ipairs({537.0,537.3,537.6,537.9,538.1}) do
        s.clock=t;s:continuing(539.6-t)
        local decision=s:decide()
        if t==538.1 then
            assert(decision.risk.aimedImpactDamage==225)
            assert(math.abs(decision.risk.aimedImpactSeconds - 1.0162)<.01)
            assert(decision.risk.lethal and not decision.cancel,'an unavoidable lock alone cannot justify walking out of TP')
        end
    end
end)

test('a lethal aimed hit within a fresh channel blocks spending a new scroll', function()
    local s=setup();local decision=s:decide()
    assert(not decision.canStart and decision.reason=='aimed-impact-before-landing')
end)

test('channel completes ahead of the projected impact', function()
    local s=setup();s:continuing(.4)
    local decision=s:decide()
    assert(decision.state=='hold' and decision.risk.damage==0)
    assert(decision.risk.aimedImpactSeconds>2)
end)

test('an aim on somebody else or an ambiguous second source is not attributed', function()
    local s=setup()
    s.source.abilityTarget=s.unit(50)
    assert(s:decide().canStart)
    s.source.abilityTarget=nil
    local other=s.unit(953);other.damage=0;other.mana=0;other.activeAbility=s.aim;other.abilities={[0]=s.aim}
    s.nearby={s.source,other}
    assert(s:decide().canStart)
    s.source.abilityTarget=s.bot
    assert(not s:decide().canStart)
end)

test('a removed mark or observed cancel discards stored timing', function()
    local s=setup();s:decide()
    s.clock=537;s.aim.phase=false
    assert(s:decide().canStart and not s.bot.publicAimedCast)
    s.aim.phase=true;s.bot.modifiers={}
    assert(s:decide().canStart and not s.bot.publicAimedCast)
end)

test('a mark with no visible aiming source does not read fog stats or invent a hit', function()
    local s=setup();s:continuing(2.6);s:decide()
    s.source.visible=false;s.clock=537
    for _,method in ipairs({'GetCurrentActiveAbility','GetAbilityTarget','GetAttackDamage','GetMana','GetLocation','GetSpellAmp'}) do
        s.source[method]=function()error('fog '..method)end
    end
    local decision=s:decide()
    assert(decision.state=='hold' and decision.risk.aimedImpactSeconds==nil)
end)

test('a launched projectile keeps the normal accounting without adding the aiming phase again', function()
    local s=setup();s:continuing(2.5);s:decide()
    s.clock=538.733;s:continuing(.8667);s.aim.phase=false
    s.bot.projectiles={{caster=s.source,ability=s.aim,location={x=700,y=0}}}
    local decision=s:decide()
    assert(decision.risk.projectileDamage==225 and decision.risk.damage==225 and decision.risk.aimedImpactSeconds==nil)
    assert(not decision.cancel)
end)

test('a real projectile arriving after landing replaces a conflicting earlier phase estimate', function()
    local s=setup();s:continuing(1.8);s:decide()
    for _,t in ipairs({537.0,537.3,537.6,537.9,538.1}) do
        s.clock=t;s:continuing(539.7-t);s:decide()
    end
    s.clock=538.2;s:continuing(1.5)
    s.bot.projectiles={{caster=s.source,ability=s.aim,location={x=4000,y=0}}}
    local decision=s:decide()
    assert(decision.risk.projectileDamage==0 and decision.risk.damage==0 and not decision.cancel)
end)

test('unrelated avoidable lethal contact retains the ordinary cancellation path', function()
    local s=setup();s:continuing(2.5)
    local pursuer=s.unit(50);pursuer.damage=300
    s.nearby={s.source,pursuer}
    assert(s:decide().cancel)
end)

for _,error in ipairs(errors) do print('FAIL '..error) end
print(string.format('TP aimed cast timing: %d passed, %d failed',passed,#errors))
assert(#errors==0)
