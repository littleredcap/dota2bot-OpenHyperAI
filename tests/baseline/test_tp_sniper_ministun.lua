local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,run)
    local ok,why=pcall(run)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why) end
end
local function setup()
    local s=fixture('sniper');s.clock=490.1
    s.bot.hp,s.bot.maxhp,s.bot.regen=372,1080,3.7
    s.bot.GetActualIncomingDamage=function(_,raw)return raw*0.708333333333 end
    s.item=s.ability('item_tpscroll');s.item.GetChannelTime=function()return s.channel or 3 end
    s.item.GetCastPoint=function()return 0 end
    s.shot=s.ability('sniper_assassinate')
    -- Actual7028 base definition:2s phase,3000range,2500flight,175mana.
    -- Its mandatory mini-stun has no ordinary stun-duration special key.
    s.shot.special={AbilityCastPoint=2,AbilityCastRange=3000,AbilityManaCost=175,damage=300,projectile_speed=2500,
        stun_duration=0,ministun_duration=0,mini_stun_duration=0,min_stun_duration=0}
    s.source=s.unit(722);s.source.name='npc_dota_hero_sniper';s.source.damage=0;s.source.mana=400
    s.source.abilities={[5]=s.shot};s.nearby={s.source}
    function s:decide()return self.j.GetTeleportDecision(self.bot,self.item)end
    function s:blocked()
        local d=self:decide();assert(not d.canStart and d.reason=='visible-control')
        assert(d.risk.tpControl=='sniper_assassinate' and d.risk.tpControlArrival<=d.risk.tpSeconds)
    end
    function s:allowed()assert(self:decide().canStart)end
    return s
end
test('R345 nonlethal shot can still interrupt a newly started3sec TP',function()
    local s=setup();local d=s:decide();assert(not d.risk.lethal and d.risk.damage<s.bot.hp);s:blocked()
end)
test('highHP does not remove the mini-stun interruption',function()
    local s=setup();s.bot.hp=1080;s:blocked()
end)
test('missing175mana and no regeneration cannot invent an interrupt',function()
    local s=setup();s.source.mana=0;s.source.GetManaRegen=function()return 0 end;s:allowed()
end)
test('mana can recover early enough to cast and hit before landing',function()
    local s=setup();s.source.mana=174;s.source.GetManaRegen=function()return 5 end;s:blocked()
end)
test('mana regeneration that is too slow preserves a useful TP',function()
    local s=setup();s.source.mana=170;s.source.GetManaRegen=function()return .1 end;s:allowed()
end)
test('an unlearned ultimate is not an interrupt',function()
    local s=setup();s.shot.level=0;s:allowed()
end)
test('a hidden ability is not a known available interrupt',function()
    local s=setup();s.shot.hidden=true;s:allowed()
end)
test('a fog source is discarded before private combat reads',function()
    local s=setup();s.source.visible=false
    for _,method in ipairs({'GetMana','GetLocation','GetAbilityInSlot','GetSpellAmp','GetAttackDamage'})do
        s.source[method]=function()error('fog combat read')end
    end
    s:allowed()
end)
test('an illusion does not acquire the real ultimate interrupt',function()
    local s=setup();s.source.illusion=true;s:allowed()
end)
test('a nonpiercing mini-stun does not forbid magic-immune TP',function()
    local s=setup();s.bot.IsMagicImmune=function()return true end;s:allowed()
end)
test('walking and flight that cannot reach in time preserve a useful TP',function()
    local s=setup();s.source.x=5000;s:allowed()
end)
test('a channel finishing before the2sec aim is allowed',function()
    local s=setup();s.channel=1;s:allowed()
end)
test('a launched mini-stun projectile blocks even after its mana is spent',function()
    local s=setup();s.source.mana=0;s.source.GetManaRegen=function()return 0 end
    s.bot.projectiles={{caster=s.source,ability=s.shot,location={x=600,y=0}}};s:blocked()
end)
test('a launched projectile arriving after landing does not forbid TP',function()
    local s=setup();s.source.mana=0;s.source.GetManaRegen=function()return 0 end
    s.bot.projectiles={{caster=s.source,ability=s.shot,location={x=10000,y=0}}};s:allowed()
end)
test('this admission correction does not cancel an already running safe channel',function()
    local s=setup();s.bot.modifiers={modifier_teleporting=true};s.bot.modifierDurations={modifier_teleporting=.4}
    assert(s:decide().state=='hold')
end)
test('the mechanic follows a stolen spell rather than opponent hero identity',function()
    local s=setup();s.source.name='npc_dota_hero_rubick';s:blocked()
end)
for _,why in ipairs(errors)do print('FAIL '..why)end
print(string.format('TP Sniper base mini-stun: %d passed, %d failed',passed,#errors))
assert(#errors==0)
