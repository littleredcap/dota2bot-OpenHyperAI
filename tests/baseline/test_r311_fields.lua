local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local modifier='modifier_warlock_golem_permanent_immolation_debuff'
local function setup()
    local s=fixture('skeleton_king');s.bot.hp=500;s.bot.maxhp=1000;s.bot.NumQueuedActions=function()return 0 end
    s.bot.GetTarget=function()return nil end;s.bot.modifiers={[modifier]=true}
    local a=s.ability('warlock_golem_permanent_immolation');a.special={aura_damage=30}
    local u=s.unit(250);u.hero=false;u.name='npc_dota_warlock_golem';u.abilities={[0]=a};u.target=nil
    s.golem=u;s.aura=a;s.bot.GetNearbyCreeps=function()return s.creeps or {u}end
    s.bot.GetNearbyNeutralCreeps=function()return s.neutrals or {}end
    s.item=s.ability('item_tpscroll');s.item.special={AbilityChannelTime=3}
    return s
end
test('R309-shaped active aura is budgeted even when Golem attacks another unit',function()
    local s=setup();s.golem.target=s.unit(300);local r=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(r.fieldPresent and not r.unknownField and r.fieldDamage==90 and r.damage==90 and r.minionDamage==0)
end)
test('R310 low live health becomes lethal before the next aura ticks',function()
    local s=setup();s.bot.hp=60;local withdraw,r=s.j.ShouldDisengageLane(s.bot)
    assert(withdraw and r.fieldDamage==90 and r.lethal)
end)
test('a healthy normal fight is not forcibly exited by a valued aura',function()
    local s=setup();local withdraw,r=s.j.ShouldDisengageLane(s.bot);assert(not withdraw and r.fieldDamage==90)
end)
test('physical attacks and passive aura coexist without losing either',function()
    local s=setup();s.golem.target=s.bot;local r=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(r.fieldDamage==90 and r.minionDamage==100 and r.damage==190)
end)
test('aura budget uses actual incoming magical resistance',function()
    local s=setup();s.bot.GetActualIncomingDamage=function(_,n,kind)return kind==2 and n*.75 or n end
    assert(s.j.GetVisibleThreatBudget(s.bot,3).fieldDamage==67.5)
end)
test('caster spell amplification and current aura level are read while visible',function()
    local s=setup();s.aura.special.aura_damage=45;s.golem.GetSpellAmp=function()return .2 end
    assert(s.j.GetVisibleThreatBudget(s.bot,3).fieldDamage==162)
end)
test('seen aura value survives caster fog without hidden getters',function()
    local s=setup();assert(s.j.GetVisibleThreatBudget(s.bot,3).fieldDamage==90)
    s.golem.visible=false;s.golem.GetAbilityByName=function()error('fog ability')end;s.golem.GetSpellAmp=function()error('fog amp')end
    s.golem.GetLocation=function()error('fog location')end
    local r=s.j.GetVisibleThreatBudget(s.bot,3);assert(r.fieldDamage==90 and not r.unknownField)
end)
test('never-seen caster with own aura retains uncertainty instead of reading fog',function()
    local s=setup();s.golem.visible=false;s.golem.GetAbilityByName=function()error('fog ability')end
    local r=s.j.GetVisibleThreatBudget(s.bot,3);assert(r.fieldDamage==0 and r.unknownField and r.disengage)
end)
test('absence of an active own aura does not create prospective Golem damage',function()
    local s=setup();s.bot.modifiers={};s.golem.GetAbilityByName=function()error('unneeded lookup')end
    local r=s.j.GetVisibleThreatBudget(s.bot,3);assert(r.damage==0 and not r.fieldPresent and not r.disengage)
end)
test('cleared own aura removes its cached value before a later unseen reapplication',function()
    local s=setup();s.j.GetVisibleThreatBudget(s.bot,3);s.bot.modifiers={};assert(s.j.GetVisibleThreatBudget(s.bot,3).damage==0)
    s.bot.modifiers={[modifier]=true};s.creeps={};local r=s.j.GetVisibleThreatBudget(s.bot,3);assert(r.unknownField and r.fieldDamage==0)
end)
test('duplicate nearby lists cannot double count the same aura or physical attack',function()
    local s=setup();s.golem.target=s.bot;s.neutrals={s.golem};local r=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(r.damage==190 and r.fieldDamage==90 and r.minionDamage==100)
end)
test('missing value remains unknown rather than guessed30',function()
    local s=setup();s.aura.special.aura_damage=0;local r=s.j.GetVisibleThreatBudget(s.bot,3);assert(r.unknownField and r.fieldDamage==0)
end)
test('dead caster is not used to manufacture a new observed value',function()
    local s=setup();s.golem.dead=true;assert(s.j.GetVisibleThreatBudget(s.bot,3).unknownField)
end)
test('recovery still rejects active aura on an allied target',function()
    local s=setup();s.bot.team=2;local a=s.ability('item_flask');a.special={health_regen=30,buff_duration=13}
    assert(not s.j.CanSustainRecovery(s.bot,a))
end)
test('TP admission and remaining-channel lifecycle share the valued aura',function()
    local s=setup();s.bot.hp=60;assert(not s.j.GetTeleportDecision(s.bot,s.item).canStart)
    s.bot.modifiers.modifier_teleporting=true;s.bot.modifierDurations={modifier_teleporting=.5}
    local d=s.j.GetTeleportDecision(s.bot,s.item);assert(not d.cancel and d.risk.fieldDamage==15)
end)
test('longer actual TP remaining time still includes all incoming aura time',function()
    local s=setup();s.bot.hp=120;s.bot.modifiers.modifier_teleporting=true;s.bot.modifierDurations={modifier_teleporting=5}
    assert(s.j.GetTeleportDecision(s.bot,s.item).cancel)
end)
test('risk observation never gains a movement or target writer',function()
    local s=setup();s.bot.hp=60;s.bot.Action_MoveToLocation=function()error('new movement writer')end
    s.bot.SetTarget=function()error('new target owner')end;assert(s.j.ShouldDisengageLane(s.bot));assert(#s.actions==0)
end)
test('ordinary focused lane-creep damage retains its existing budget',function()
    local s=setup();s.bot.modifiers={};s.golem.name='npc_dota_creep_badguys_melee';s.golem.target=s.bot
    s.golem.GetPlayerID=function()return -1 end;local r=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(r.damage==100 and r.recoveryChipDamage==100 and not r.fieldPresent)
end)
test('visible summoned source available only in enemy-unit catalogue is observed',function()
    local s=setup();s.creeps={};s.env.UNIT_LIST_ENEMIES=8
    s.env.GetUnitList=function(kind)if kind==8 then return{s.golem}elseif kind==1 then return s.allies else return s.nearby end end
    assert(s.j.GetVisibleThreatBudget(s.bot,3).fieldDamage==90)
end)
test('without an active field a nonfocused catalogue source has no aura lookup',function()
    local s=setup();s.bot.modifiers={};s.creeps={};s.env.UNIT_LIST_ENEMIES=8
    local reads=0
    s.golem.GetAbilityByName=function()error('no prospective aura lookup')end
    s.env.GetUnitList=function(kind)if kind==8 then reads=reads+1;return{s.golem}end;return kind==1 and s.allies or s.nearby end
    local r=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(reads==1 and r.damage==0 and not r.fieldPresent)
end)
test('trace samples a zero multiplier once and does not price unknown damage',function()
    local s=setup()
    local seen,reads={},0
    s.env.print=function(line)seen[#seen+1]=line end
    s.bot.xingyiLaneSafetyTrace=true
    s.golem.GetSpellAmp=function()reads=reads+1;return -1 end
    local risk=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(risk.unknownField and risk.disengage and risk.fieldDamage==0 and reads==1)
    assert(#seen==1 and seen[1]:find("raw=30 amp=-1 dps=0 cached=nil",1,true))
    s.j.GetVisibleThreatBudget(s.bot,3)
    assert(#seen==1 and reads==2)
end)
test('a non-numeric amplification result cannot erase uncertainty',function()
    local s=setup()
    s.golem.GetSpellAmp=function()return 0/0 end
    local risk=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(risk.unknownField and risk.disengage and risk.fieldDamage==0)
end)
test('trace does not manufacture a field value or look through fog',function()
    local s=setup()
    s.bot.xingyiLaneSafetyTrace=true
    s.golem.visible=false
    s.golem.GetUnitName=function()error('hidden identity')end
    s.env.print=function()error('hidden source')end
    assert(s.j.GetVisibleThreatBudget(s.bot,3).unknownField)
end)
for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('R311 summoned fields: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'R311 summoned field regression')
