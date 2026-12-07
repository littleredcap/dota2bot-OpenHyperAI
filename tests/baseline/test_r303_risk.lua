-- Constructed counterexamples constrained by real 7.42 KV and R302 observations.
-- These are not claimed to be complete replay snapshots or engine receipts.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local function near(a,b)assert(math.abs(a-b)<.01,tostring(a)..' ~= '..tostring(b))end
local function up(fn,key)
    for i=1,80 do local k,v=debug.getupvalue(fn,i);if k==key then return v end;if not k then break end end
    error('missing actual upvalue '..key)
end
local function items(s)
    s:loadGeneric();return up(up(s.env.BuybackUsageThink,'ItemUsageComplement'),'X')
end
local function setup()
    local s=fixture('skeleton_king');s.clock=100;s.bot.hp=800;s.bot.maxhp=800
    s.enemy=s.unit(100);s.enemy.damage=0;s.enemy.mana=0;s.nearby={s.enemy}
    s.bot.GetTarget=function()return nil end;s.bot.NumQueuedActions=function()return 0 end
    return s
end
local function equip(s,names,mana)
    s.enemy.abilities={};s.enemy.mana=mana
    for i,name in ipairs(names)do s.enemy.abilities[i-1]=s.ability(name)end
end
local function risk(s,h,kind)return s.j.GetVisibleThreatBudget(s.bot,h or 3,kind)end
local function word(s,friendly)
    local source=friendly and s.unit(100) or s.enemy
    source.team=friendly and 2 or 3;source.damage=0;source.mana=0
    local a=s.ability('warlock_shadow_word');source.abilities={[0]=a}
    source.activeAbility=a;source.abilityTarget=s.bot;source.using=true
    if friendly then s.allies={s.bot,source}end
    risk(s);s.clock=s.clock+.3;s.bot.modifiers={modifier_warlock_shadow_word=true}
    source.activeAbility=nil;source.using=false
    return source
end
local function creep(s,target)
    local c=s.unit(100);c.hero=false;c.damage=60;c.target=target;c.range=150;return c
end
local function bonds(s,hp)
    equip(s,{'warlock_fatal_bonds'},0)
    s.bot.modifiers={modifier_warlock_fatal_bonds=true}
    local ally=s.unit(0);ally.team=2;ally.hero=false;ally.hp=hp or 800;ally.modifiers={modifier_warlock_fatal_bonds=true}
    local c=creep(s,ally)
    s.bot.GetNearbyCreeps=function(_,_,enemy)return enemy and {c} or {ally}end
    ally.GetNearbyCreeps=function()return{c}end
    return ally,c
end
test('DK can afford Tail and Breathe together, not just the larger nuke',function()
    local s=setup();equip(s,{'dragon_knight_dragon_tail','dragon_knight_breathe_fire'},160);near(risk(s).damage,140)
end)
test('one missing mana point excludes an unaffordable two-spell combo',function()
    local s=setup();equip(s,{'dragon_knight_dragon_tail','dragon_knight_breathe_fire'},159);near(risk(s).damage,80)
end)
test('zero mana does not invent an affordable enemy cast',function()
    local s=setup();equip(s,{'dragon_knight_dragon_tail','dragon_knight_breathe_fire'},0);near(risk(s).damage,0)
end)
test('one ability is not cast repeatedly within a combo',function()
    local s=setup();equip(s,{'shadow_shaman_ether_shock'},1000);near(risk(s).damage,125)
end)
test('distant spells cannot land during the commitment window',function()
    local s=setup();equip(s,{'dragon_knight_dragon_tail','dragon_knight_breathe_fire'},1000);s.enemy.x=3000
    local r=risk(s);near(r.damage,0);assert(not r.interrupt)
end)
test('unseen cooldown assumptions never remove a visible enemy combo',function()
    local s=setup();equip(s,{'dragon_knight_dragon_tail','dragon_knight_breathe_fire'},160)
    for _,a in pairs(s.enemy.abilities)do a.GetCooldownTimeRemaining=function()error('enemy cooldown assumption')end end
    near(risk(s).damage,140)
end)
test('SS shock and channelled shackles fit shared mana and three seconds',function()
    local s=setup();equip(s,{'shadow_shaman_ether_shock','shadow_shaman_shackles'},215);near(risk(s).damage,225)
end)
test('shackles damage is bounded by time actually available to channel',function()
    local s=setup();equip(s,{'shadow_shaman_shackles'},125);near(risk(s,1).damage,100*.7/2.4)
end)
test('one second does not fit a long Assassinate cast point',function()
    local s=setup();equip(s,{'sniper_assassinate'},175);near(risk(s,1).damage,0)
end)
test('full-health TP is denied by affordable in-range hex without lethal damage',function()
    local s=setup();equip(s,{'shadow_shaman_voodoo'},120);local r=risk(s,3,'tp')
    assert(r.unsafe and r.interrupt and not r.lethal and r.reason=='channel-interrupt');near(r.damage,0)
end)
test('insufficient hex mana preserves a legal stationary channel',function()
    local s=setup();equip(s,{'shadow_shaman_voodoo'},119);assert(not risk(s,3,'tp').unsafe)
end)
test('unreachable hex does not prohibit every distant TP',function()
    local s=setup();equip(s,{'shadow_shaman_voodoo'},120);s.enemy.x=2000;assert(not risk(s,3,'tp').unsafe)
end)
test('control denial is specific to TP, not automatic healthy lane retreat',function()
    local s=setup();equip(s,{'shadow_shaman_voodoo'},120);local r=risk(s)
    assert(r.interrupt and not r.unsafe and not r.disengage)
end)
test('incoming known stun projectile denies a nonlethal TP',function()
    local s=setup();local a=s.ability('skeleton_king_hellfire_blast');s.bot.projectiles={{caster=s.enemy,ability=a}}
    local r=risk(s,3,'tp');assert(r.interrupt and r.unsafe and not r.lethal)
end)
test('both-team target mask does not discard hostile Shadow Word',function()
    local s=setup();equip(s,{'warlock_shadow_word'},110);near(risk(s).damage,42)
end)
test('wraithfire includes the damage over time after missile arrival',function()
    local s=setup();equip(s,{'skeleton_king_hellfire_blast'},95)
    local r=risk(s);near(r.damage,120);assert(r.interrupt)
end)
test('observed hostile Word continues after the caster leaves visibility',function()
    local s=setup();local e=word(s,false);near(risk(s).dotDamage,45)
    e.visible=false;e.GetMana=function()error('fog mana')end;e.GetAbilityInSlot=function()error('fog skill')end
    e.GetCurrentActiveAbility=function()error('fog cast')end;e.GetSpellAmp=function()error('fog amp')end
    near(risk(s).dotDamage,45)
end)
test('observed Word survives absence from the current enemy unit list',function()
    local s=setup();word(s,false);risk(s);s.nearby={};near(risk(s).dotDamage,45)
end)
test('following Word never acquires ground-field exit ownership',function()
    local s=setup();word(s,false);local r=risk(s);assert(r.hostileWord and not r.fieldPresent and not r.unknownField)
end)
test('friendly Word uses the same modifier without invented enemy damage',function()
    local s=setup();word(s,true);local r=risk(s)
    assert(r.friendlyWord and not r.hostileWord and not r.unknownEffect and not r.unsafe);near(r.damage,0)
end)
test('a known friendly Word does not prohibit safe flask recovery',function()
    local s=setup();word(s,true);assert(s.j.CanSustainRecovery(s.bot))
end)
test('friendly and hostile observed applications are not netted into zero threat',function()
    local s=setup();word(s,true);word(s,false);local r=risk(s)
    assert(r.friendlyWord and r.hostileWord);near(r.dotDamage,45)
end)
test('unattributed Word is uncertain and not fabricated as lethal damage',function()
    local s=setup();s.bot.hp=20;s.bot.modifiers={modifier_warlock_shadow_word=true};local r=risk(s)
    assert(r.unknownEffect and not r.lethal and not r.disengage);near(r.damage,0)
end)
test('unattributed Word denies a new stationary TP until attribution or clearance',function()
    local s=setup();s.bot.modifiers={modifier_warlock_shadow_word=true};assert(risk(s,3,'tp').unsafe)
end)
test('unattributed Word cannot waste a flask',function()
    local s=setup();s.bot.modifiers={modifier_warlock_shadow_word=true};assert(not s.j.CanSustainRecovery(s.bot))
end)
test('cleared Word discards a previous hostile application',function()
    local s=setup();word(s,false);risk(s);s.bot.modifiers={};local r=risk(s)
    assert(not r.hostileWord and not r.unknownEffect);near(r.dotDamage,0)
end)
test('remaining modifier duration caps an observed following effect',function()
    local s=setup();word(s,false);s.bot.modifierDurations={modifier_warlock_shadow_word=.5};near(risk(s).dotDamage,7.5)
end)
test('an interrupted cast with no resulting modifier is not persistent damage',function()
    local s=setup();local e=s.enemy;e.activeAbility=s.ability('warlock_shadow_word');e.abilityTarget=s.bot;e.using=true
    risk(s);e.activeAbility=nil;e.using=false;s.clock=s.clock+2;local r=risk(s)
    assert(next(s.bot.publicWordCasts)==nil and not r.hostileWord);near(r.dotDamage,0)
end)
test('death clears preceding-life effect attribution',function()
    local s=setup();word(s,false);risk(s);s.bot.dead=true;risk(s)
    assert(s.bot.publicWordCasts==nil and s.bot.publicBondsShare==nil)
end)
test('visible creeps damaging a linked ally create Bonds transfer pressure',function()
    local s=setup();bonds(s);near(risk(s).bondDamage,18)
end)
test('public Bonds sharing rate survives caster fog while the effect remains',function()
    local s=setup();bonds(s);risk(s);s.enemy.visible=false;s.enemy.GetAbilityByName=function()error('fog Bonds')end
    near(risk(s).bondDamage,18)
end)
test('Bonds counts the full lethal hit but no later attacks on the dead ally',function()
    local s=setup();bonds(s,10);near(risk(s).bondDamage,9)
end)
test('an allied source is not counted through another teams linked unit',function()
    local s=setup();local ally=bonds(s);ally.team=3;near(risk(s).bondDamage,0)
end)
test('a non-linked ally does not transfer its focused damage',function()
    local s=setup();local ally=bonds(s);ally.modifiers={};near(risk(s).bondDamage,0)
end)
test('unknown Bonds values block stationary commitment without imagined damage',function()
    local s=setup();s.bot.modifiers={modifier_warlock_fatal_bonds=true};local r=risk(s,3,'tp')
    assert(r.unknownEffect and r.unsafe and not r.disengage);near(r.bondDamage,0)
end)
test('cleared Bonds cannot carry a stale sharing rate into a new unknown cast',function()
    local s=setup();bonds(s);risk(s);s.bot.modifiers={};risk(s);s.nearby={};s.bot.modifiers={modifier_warlock_fatal_bonds=true}
    assert(risk(s,3,'tp').unknownEffect)
end)
test('an independent projectile is added to damage from another focused source',function()
    local s=setup();local c=creep(s,s.bot);s.bot.GetNearbyCreeps=function()return{c}end
    local other=creep(s,nil);s.bot.projectiles={{caster=other,is_attack=true}};near(risk(s).damage,180)
end)
test('a duplicate visible hero entry does not double the entire combo',function()
    local s=setup();equip(s,{'dragon_knight_dragon_tail','dragon_knight_breathe_fire'},160);s.nearby={s.enemy,s.enemy};near(risk(s).damage,140)
end)
test('hard control extends the time budget needed to escape, before lethal entry',function()
    local s=setup();equip(s,{'shadow_shaman_voodoo'},120);s.enemy.damage=60;s.bot.hp=150
    assert(not risk(s).lethal);local exit,r=s.j.ShouldDisengageLane(s.bot);assert(exit and r.horizon>3 and r.lethal)
end)
test('a nearly completed safe TP is not canceled by a longer escape budget',function()
    local s=setup();s.enemy.damage=80;s.bot.hp=100;s.bot.modifiers={modifier_teleporting=true}
    s.bot.modifierDurations={modifier_teleporting=.2};assert(risk(s).lethal)
    local exit,r=s.j.ShouldDisengageLane(s.bot);assert(not exit and r.commitment=='tp');near(r.horizon,.2)
end)
test('an active TP is rechecked for a newly observed channel interrupt',function()
    local s=setup();equip(s,{'shadow_shaman_voodoo'},120);s.bot.modifiers={modifier_teleporting=true}
    s.bot.modifierDurations={modifier_teleporting=2};local exit,r=s.j.ShouldDisengageLane(s.bot)
    assert(exit and r.interrupt and not r.lethal)
end)
test('a healthy lane attack is preserved when future pressure remains survivable',function()
    local s=setup();equip(s,{'dragon_knight_dragon_tail','dragon_knight_breathe_fire'},160)
    assert(not s.j.ShouldDisengageLane(s.bot));assert(#s.actions==0)
end)
test('the actual TP writer rejects nonlethal control at final submission',function()
    local s=setup();equip(s,{'shadow_shaman_voodoo'},120);local x=items(s)
    x.SetUseItem(s.ability('item_tpscroll'),{x=-6000,y=-6000},'ground');assert(#s.actions==0)
end)
test('the actual TP writer preserves a legal channel when control lacks mana',function()
    local s=setup();equip(s,{'shadow_shaman_voodoo'},119);local x=items(s)
    s.bot.Action_UseAbilityOnLocation=function(_,a)s.actions[#s.actions+1]={'point',a:GetName()}end
    x.SetUseItem(s.ability('item_tpscroll'),{x=-6000,y=-6000},'ground');assert(#s.actions==1 and s.actions[1][2]=='item_tpscroll')
end)
test('an interrupted phase cannot relabel an existing friendly Word as hostile',function()
    local s=setup();word(s,true);risk(s);local a=s.ability('warlock_shadow_word');a.phase=true
    s.enemy.activeAbility=a;s.enemy.abilityTarget=s.bot;s.enemy.using=true;s.enemy.mana=110;risk(s)
    s.enemy.activeAbility=nil;s.enemy.using=false;s.clock=s.clock+2;local r=risk(s)
    assert(r.friendlyWord and not r.hostileWord)
end)
test('Bonds uses the raw attack and our resistance rather than the linked units armor',function()
    local s=setup();local ally=bonds(s);ally.GetActualIncomingDamage=function(_,damage)return damage*.5 end
    s.bot.GetActualIncomingDamage=function(_,damage)return damage*.8 end;near(risk(s).bondDamage,14.4)
end)
test('a retained ground exit cannot cancel a newly safe nearly complete TP',function()
    local s=setup();s.bot.publicLaneFieldExit=true;s.bot.modifiers={modifier_sniper_shrapnel_slow=true,modifier_teleporting=true}
    s.bot.publicGroundThreat={modifier_sniper_shrapnel_slow=30};s.bot.modifierDurations={modifier_teleporting=.2}
    assert(not s.j.ShouldDisengageLane(s.bot))
end)
test('an existing flight into a linked ally survives loss of its attack focus',function()
    local s=setup();local ally,c=bonds(s);c.target=nil;ally.projectiles={{caster=c,is_attack=true}}
    near(risk(s).bondDamage,9)
end)
test('a linked allies unknown hostile flight denies TP without fog damage reads',function()
    local s=setup();local ally,c=bonds(s);c.target=nil;c.visible=false;c.GetAttackDamage=function()error('fog flight')end
    ally.projectiles={{caster=c,is_attack=true}};local r=risk(s,3,'tp');assert(r.unknownEffect and r.unsafe);near(r.bondDamage,0)
end)
test('observed Wraithfire burn persists after visible caster enters fog',function()
    local s=setup();equip(s,{'skeleton_king_hellfire_blast'},0)
    s.bot.modifiers={modifier_skeleton_king_hellfire_blast=true};near(risk(s).dotDamage,40)
    s.enemy.visible=false;s.enemy.GetAbilityByName=function()error('fog burn')end;near(risk(s).dotDamage,40)
end)
test('following burn uses remaining duration and is never a ground field',function()
    local s=setup();equip(s,{'skeleton_king_hellfire_blast'},0)
    s.bot.modifiers={modifier_skeleton_king_hellfire_blast=true};s.bot.modifierDurations={modifier_skeleton_king_hellfire_blast=.5}
    local r=risk(s);near(r.dotDamage,10);assert(not r.fieldPresent)
end)
test('unknown Wraithfire source denies stationary commitment without fictitious damage',function()
    local s=setup();s.bot.modifiers={modifier_skeleton_king_hellfire_blast=true};local r=risk(s,3,'tp')
    assert(r.unknownEffect and r.unsafe and not r.disengage);near(r.dotDamage,0)
end)
test('clearing the following burn releases its effect ledger immediately',function()
    local s=setup();equip(s,{'skeleton_king_hellfire_blast'},0);s.bot.modifiers={modifier_skeleton_king_hellfire_blast=true};risk(s)
    s.bot.modifiers={};s.nearby={};near(risk(s).dotDamage,0);assert(next(s.bot.publicFollowingThreat)==nil)
end)
test('R303 linked creep never becomes a hero spatial observer',function()
    local s=setup();local ally=bonds(s)
    for _,method in ipairs({'GetNearbyHeroes','GetNearbyCreeps','GetNearbyNeutralCreeps','GetNearbyTowers'})do
        ally[method]=function()error('linked creep cannot own '..method)end
    end
    near(risk(s).bondDamage,18)
end)
test('linked target nil flights remain uncertainty rather than crashing',function()
    local s=setup();local ally=bonds(s);ally.GetIncomingTrackingProjectiles=function()return nil end
    local r=risk(s,3,'tp');near(r.bondDamage,18);assert(r.unknownEffect and r.unsafe)
end)
test('nil linked flights do not become permanent forced retreat',function()
    local s=setup();local ally=bonds(s);ally.GetIncomingTrackingProjectiles=function()return nil end
    local r=risk(s);assert(r.unknownEffect and not r.disengage)
end)
test('nil nearby allied heroes does not truncate the creep-link observation list',function()
    local s=setup();bonds(s);s.bot.GetNearbyHeroes=function()return nil end;near(risk(s).bondDamage,18)
end)
test('nil controlled-hero nearby creep list is an empty observation, not a Lua exception',function()
    local s=setup();s.bot.GetNearbyCreeps=function()return nil end;near(risk(s).damage,0)
end)
test('nil controlled-hero nearby neutral and tower lists are safe API boundaries',function()
    local s=setup();s.bot.GetNearbyNeutralCreeps=function()return nil end;s.bot.GetNearbyTowers=function()return nil end
    near(risk(s).damage,0)
end)
test('nil own tracking-projectile result does not throw away the risk function',function()
    local s=setup();s.bot.GetIncomingTrackingProjectiles=function()return nil end;near(risk(s).damage,0)
end)
test('nil visible-enemy list permits normal risk evaluation without invented foes',function()
    local s=setup();s.env.GetUnitList=function()return nil end;near(risk(s).damage,0)
end)
test('shared snapshot keeps other visible threats when a linked target has no queries',function()
    local s=setup();local ally,c=bonds(s);ally.GetNearbyCreeps=function()return nil end
    local direct=creep(s,s.bot);s.bot.GetNearbyCreeps=function(_,_,enemy)return enemy and {c,direct} or {ally}end
    local r=risk(s);near(r.minionDamage,120);near(r.bondDamage,18);near(r.damage,138)
end)
test('Word diagnostic records missing target input without guessing hostile attribution',function()
    local s=setup();equip(s,{'warlock_shadow_word'},0);s.bot.xingyiLaneSafetyTrace=true
    s.bot.modifiers={modifier_warlock_shadow_word=true};local lines={};s.env.print=function(x)lines[#lines+1]=x end
    local r=risk(s);assert(r.unknownEffect and not r.hostileWord)
    assert(#lines==1 and lines[1]:find('active=nil',1,true) and lines[1]:find('target=nil',1,true))
    risk(s);assert(#lines==1);s.clock=s.clock+1;risk(s);assert(#lines==2)
end)
test('Word diagnostics cannot read a hidden caster input',function()
    local s=setup();equip(s,{'warlock_shadow_word'},0);s.bot.xingyiLaneSafetyTrace=true;s.enemy.visible=false
    s.enemy.GetAbilityTarget=function()error('private target')end;s.enemy.GetCurrentActiveAbility=function()error('private active')end
    s.bot.modifiers={modifier_warlock_shadow_word=true};s.env.print=function()error('no visible Word caster')end
    assert(risk(s).unknownEffect)
end)

for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('R303 risk commitments: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'R303 risk commitment regression')
