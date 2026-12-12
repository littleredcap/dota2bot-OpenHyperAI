-- Real runtime module; input shape is constrained by R304's observed nil
-- enemy target. KV level1 numbers are constructed, not a full replay state.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local function near(a,b)assert(math.abs(a-b)<.01,tostring(a)..' ~= '..tostring(b))end
local function up(fn,key)
    for i=1,80 do local k,v=debug.getupvalue(fn,i);if k==key then return v end;if not k then break end end
    error('missing real upvalue '..key)
end
local function setup()
    local s=fixture('skeleton_king');s.clock=177.2;s.bot.hp=800;s.bot.maxhp=800
    s.bot.GetTarget=function()return nil end;s.bot.NumQueuedActions=function()return 0 end
    s.nearby={};return s
end
local function risk(s,h)return s.j.GetVisibleThreatBudget(s.bot,h or 3)end
local function caster(s,team,known,level)
    local u=s.unit(100);u.team=team;u.damage=0;u.mana=200;u.name='npc_dota_hero_warlock'
    local a=s.ability('warlock_shadow_word');a.level=level or 1;a.phase=not known
    u.abilities={[0]=a};u.activeAbility=a;u.using=true;u.abilityTarget=known and s.bot or nil
    if team==3 then s.nearby[#s.nearby+1]=u else s.allies[#s.allies+1]=u end
    return u,a
end
local function finish(s,u,count)
    s.clock=s.clock+.234;s.bot.modifiers={modifier_warlock_shadow_word=true}
    s.bot.modifierCounts={modifier_warlock_shadow_word=count or 1};u.activeAbility=nil;u.using=false;u.mana=0
end
local function applied(s,team,known)
    local u,a=caster(s,team or 3,known);risk(s);finish(s,u);return u,a
end
test('R304 nil enemy target plus a new own modifier preserves possible damage',function()
    local s=setup();applied(s,3,false);local r=risk(s)
    near(r.dotDamage,0);near(r.possibleDotDamage,45);near(r.damage,45);assert(r.unknownDot and not r.fieldPresent)
end)
test('a readable enemy target remains a known hostile application',function()
    local s=setup();applied(s,3,true);local r=risk(s);near(r.dotDamage,45);near(r.possibleDotDamage,0);assert(not r.unknownDot)
end)
test('known friendly Word shares the modifier without becoming damage',function()
    local s=setup();applied(s,2,true);local r=risk(s);near(r.damage,0);assert(not r.unknownDot and not r.disengage)
end)
test('known friendly Word permits otherwise uncontested flask recovery',function()
    local s=setup();applied(s,2,true);assert(s.j.CanSustainRecovery(s.bot))
end)
test('a modifier without a witnessed cast has uncertainty and no fabricated DPS',function()
    local s=setup();s.bot.hp=10;s.bot.modifiers={modifier_warlock_shadow_word=true};local r=risk(s)
    near(r.damage,0);assert(r.unknownDot and r.unsafe and not r.lethal and not r.disengage)
end)
test('uncertain active Word cannot waste a flask',function()
    local s=setup();s.bot.modifiers={modifier_warlock_shadow_word=true};assert(not s.j.CanSustainRecovery(s.bot))
end)
test('a cast without a resulting modifier has no ongoing-effect budget',function()
    local s=setup();local u=caster(s,3,false);risk(s);u.activeAbility=nil;u.using=false;u.mana=0;s.clock=s.clock+.3
    local r=risk(s);near(r.possibleDotDamage,0);assert(not r.unknownDot)
end)
test('interrupted prephase without an effect expires instead of becoming persistent damage',function()
    local s=setup();local u=caster(s,3,false);risk(s);u.activeAbility=nil;u.using=false;s.clock=s.clock+2
    near(risk(s).possibleDotDamage,0);assert(next(s.bot.publicWordEffects.pending)==nil)
end)
test('an out-of-range nil-target cast cannot attribute someone elses modifier',function()
    local s=setup();local u=caster(s,3,false);u.x=3000;risk(s);finish(s,u);local r=risk(s)
    near(r.possibleDotDamage,0);assert(r.unknownDot)
end)
test('a later modifier outside the short association window is not matched',function()
    local s=setup();local u=caster(s,3,false);risk(s);finish(s,u);s.clock=s.clock+2
    local r=risk(s);near(r.possibleDotDamage,0);assert(r.unknownDot)
end)
test('a visible cast can be followed by caster fog before modifier observation',function()
    local s=setup();local u=caster(s,3,false);risk(s);finish(s,u);u.visible=false
    u.GetMana=function()error('fog mana')end;u.GetLocation=function()error('fog location')end
    u.GetCurrentActiveAbility=function()error('fog cast')end;u.GetSpellAmp=function()error('fog amp')end
    near(risk(s).possibleDotDamage,45)
end)
test('associated possible damage survives absence from the current enemy list',function()
    local s=setup();applied(s,3,false);risk(s);s.nearby={};near(risk(s).possibleDotDamage,45)
end)
test('observed source amp is retained while current target resistance applies',function()
    local s=setup();local u=caster(s,3,false);u.GetSpellAmp=function()return .5 end;risk(s);finish(s,u);risk(s)
    u.visible=false;u.GetSpellAmp=function()error('fog amp')end;s.bot.GetActualIncomingDamage=function(_,d)return d*.5 end
    near(risk(s).possibleDotDamage,33.75)
end)
test('modifier clearance drops all active-effect damage immediately',function()
    local s=setup();applied(s,3,false);risk(s);s.bot.modifiers={};local r=risk(s)
    near(r.possibleDotDamage,0);assert(not r.unknownDot and next(s.bot.publicWordEffects.effects)==nil)
end)
test('death clears the preceding lifes observations',function()
    local s=setup();applied(s,3,false);risk(s);s.bot.dead=true;risk(s);assert(s.bot.publicWordEffects==nil)
end)
test('own remaining effect duration caps possible damage',function()
    local s=setup();applied(s,3,false);s.bot.modifierDurations={modifier_warlock_shadow_word=.5};near(risk(s).possibleDotDamage,7.5)
end)
test('a stale own modifier cannot renew the observed cast forever',function()
    local s=setup();applied(s,3,false);risk(s);s.nearby={};s.clock=s.clock+11;local r=risk(s)
    near(r.possibleDotDamage,0);assert(r.unknownDot)
end)
test('repeated budgets do not extend an applications fixed expiry',function()
    local s=setup();local u=applied(s,3,false);risk(s);local expiry=s.bot.publicWordEffects.effects[s.j.GetObservedSourceKey(s.bot,u)].expires
    s.clock=s.clock+.4;risk(s);assert(s.bot.publicWordEffects.effects[s.j.GetObservedSourceKey(s.bot,u)].expires==expiry)
end)
test('supported possible damage can make low health unsafe without inventing a target',function()
    local s=setup();applied(s,3,false);s.bot.hp=30;local withdraw,r=s.j.ShouldDisengageLane(s.bot)
    assert(withdraw and r.lethal and r.unknownDot);near(r.dotDamage,0);assert(#s.actions==0)
end)
test('the same possible effect does not replace a healthy lane action',function()
    local s=setup();applied(s,3,false);assert(not s.j.ShouldDisengageLane(s.bot));assert(#s.actions==0)
end)
test('a safe nearly completed TP is not canceled by three seconds of following damage',function()
    local s=setup();applied(s,3,false);risk(s);s.bot.hp=30;s.bot.modifiers.modifier_teleporting=true
    s.bot.modifierDurations={modifier_teleporting=.2};local withdraw,r=s.j.ShouldDisengageLane(s.bot)
    assert(not withdraw and r.damage<30)
end)
test('visible prospective Word is not added twice to the same sources ongoing damage',function()
    local s=setup();local u=applied(s,3,false);u.mana=200;local r=risk(s);near(r.damage,45)
end)
test('near effect expiry retains the larger legal future-spell counterexample',function()
    local s=setup();local u=applied(s,3,false);u.mana=200;s.bot.modifierDurations={modifier_warlock_shadow_word=.1}
    near(risk(s).damage,42) --15 DPS for the2.8-second legal future tick window.
end)
test('a readable target that is somebody else does not create our effect history',function()
    local s=setup();local u=caster(s,3,false);u.abilityTarget=s.unit(100);risk(s);finish(s,u)
    local r=risk(s);near(r.possibleDotDamage,0);assert(r.unknownDot)
end)
test('old friendly recovery is not relabelled by a nearby unassociated enemy cast',function()
    local s=setup();applied(s,2,true);risk(s);local u=caster(s,3,false);risk(s);u.activeAbility=nil;u.using=false;u.mana=0;s.clock=s.clock+.3
    local r=risk(s);near(r.damage,0);assert(not r.unknownDot)
end)
test('interrupted enemy prephase cannot relabel an existing friendly modifier',function()
    local s=setup();applied(s,2,true);risk(s);local u=caster(s,3,false);risk(s);u.activeAbility=nil;u.using=false;s.clock=s.clock+2
    local r=risk(s);near(r.dotDamage,0);near(r.possibleDotDamage,0);assert(not r.unknownDot)
    near(r.heroDamage,42) -- Future15-DPS cast after0.2s; active-effect damage remains zero.
end)
test('a second modifier permits simultaneous known healing and possible harm',function()
    local s=setup();applied(s,2,true);risk(s);local u=caster(s,3,false);risk(s);finish(s,u,2)
    local r=risk(s);near(r.dotDamage,0);near(r.possibleDotDamage,45);assert(r.wordCount==2 and r.unknownDot)
end)
test('one own modifier bounds two compatible possible casters rather than summing both',function()
    local s=setup();local a=caster(s,3,false,1);local b=caster(s,3,false,2);risk(s);finish(s,a);b.activeAbility=nil;b.using=false;b.mana=0
    near(risk(s).possibleDotDamage,75)
end)
test('a possible refresh extends its own bounded lifetime without a modifier count rise',function()
    local s=setup();local u,a=applied(s,3,false);risk(s);s.clock=s.clock+4.5;s.bot.modifierDurations={modifier_warlock_shadow_word=5.5};risk(s)
    u.activeAbility=a;u.using=true;u.mana=200;risk(s);s.clock=s.clock+.234;s.bot.modifierDurations.modifier_warlock_shadow_word=10
    u.activeAbility=nil;u.using=false;u.mana=0;local r=risk(s);near(r.possibleDotDamage,45)
    assert(s.bot.publicWordEffects.effects[s.j.GetObservedSourceKey(s.bot,u)].expires>s.clock+9)
end)
test('an ambiguous refresh cannot use an old healing record to certify safety',function()
    local s=setup();applied(s,2,true);risk(s);s.clock=s.clock+4.5;s.bot.modifierDurations={modifier_warlock_shadow_word=5.5};risk(s)
    local u=caster(s,3,false);risk(s);s.clock=s.clock+.234;s.bot.modifierDurations.modifier_warlock_shadow_word=10
    u.activeAbility=nil;u.using=false;u.mana=0;local r=risk(s);near(r.possibleDotDamage,45);assert(r.unknownDot)
end)
test('same-onset healing and nil-target harm with one instance stay ambiguous',function()
    local s=setup();local friend=caster(s,2,true);local enemy=caster(s,3,false);risk(s);finish(s,friend,1)
    enemy.activeAbility=nil;enemy.using=false;enemy.mana=0;local r=risk(s)
    near(r.dotDamage,0);near(r.possibleDotDamage,45);assert(r.unknownDot)
end)
test('conflicting readable sources cannot invent more active instances than observed',function()
    local s=setup();local a=caster(s,3,true,1);local b=caster(s,3,true,2);risk(s);finish(s,a,1)
    b.activeAbility=nil;b.using=false;b.mana=0;local r=risk(s)
    near(r.dotDamage,0);near(r.possibleDotDamage,75);assert(r.unknownDot)
end)
test('illusion casters are rejected before reading cast or mana inputs',function()
    local s=setup();local u=caster(s,3,false);u.illusion=true;u.GetCurrentActiveAbility=function()error('illusion cast')end
    s.bot.modifiers={modifier_warlock_shadow_word=true};near(risk(s).possibleDotDamage,0)
end)
test('hidden handles are rejected before reading cast target, location or mana',function()
    local s=setup();local u=caster(s,3,false);u.visible=false
    for _,k in ipairs({'GetCurrentActiveAbility','GetAbilityTarget','GetLocation','GetMana'})do u[k]=function()error('fog '..k)end end
    s.bot.modifiers={modifier_warlock_shadow_word=true};near(risk(s).possibleDotDamage,0)
end)
test('the real TP submission boundary denies an unattributed active effect',function()
    local s=setup();s:loadGeneric();local x=up(up(s.env.BuybackUsageThink,'ItemUsageComplement'),'X')
    s.bot.modifiers={modifier_warlock_shadow_word=true};local calls=0;s.bot.Action_UseAbilityOnLocation=function()calls=calls+1 end
    x.SetUseItem(s.ability('item_tpscroll'),{x=-6000,y=-6000},'ground');assert(calls==0)
end)
test('observing an active effect emits no movement, attacks or spell actions',function()
    local s=setup();applied(s,3,false);risk(s);risk(s,5);assert(#s.actions==0)
end)
test('mana loss during a canceled friendly prephase cannot certify an old modifier',function()
    local s=setup();s.bot.modifiers={modifier_warlock_shadow_word=true};risk(s)
    local u,a=caster(s,2,true);a.phase=true;risk(s);u.activeAbility=nil;u.using=false;u.mana=0;s.clock=s.clock+.3
    local r=risk(s);assert(r.unknownDot);near(r.dotDamage,0);near(r.possibleDotDamage,0)
end)
test('readable friendly target upgrades after actual observed cast completion',function()
    local s=setup();local u,a=caster(s,2,true);a.phase=true;risk(s)
    s.clock=s.clock+.234;s.bot.modifiers={modifier_warlock_shadow_word=true};u.activeAbility=nil;u.using=false
    local r=risk(s);assert(r.unknownDot);near(r.possibleDotDamage,0)
    s.clock=s.clock+.05;u.activeAbility=a;u.using=true;a.phase=false
    r=risk(s);assert(not r.unknownDot);near(r.damage,0)
end)
test('only an observed active enemy effect contributes a carried damage radius',function()
    for _,team in ipairs({3,2}) do
        local s=setup();local u,a=caster(s,team,team==2)
        local get=a.GetSpecialValueFloat
        a.GetSpecialValueFloat=function(self,key)
            if key=='spell_aoe' then return 250 end
            return get(self,key)
        end
        risk(s);finish(s,u)
        assert(risk(s).carriedDamageRadius==(team==3 and 250 or 0))
        s.bot.modifiers={};s.bot.modifierCounts={}
        assert(risk(s).carriedDamageRadius==0)
    end
end)

for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('R306 Word effects: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'Word input/lifecycle regression')
