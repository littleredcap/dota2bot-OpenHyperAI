-- R306 constrains the failure shapes (ordinary TP self-cancel, terminal state,
-- nonlethal Hex). Numbers below are explicit counterexamples, not full replay states.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local scene=dofile('tests/baseline/fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local function up(fn,key)
    for i=1,80 do local k,v=debug.getupvalue(fn,i);if not k then break end;if k==key then return v end end
    error('missing real upvalue '..key)
end
local function setup()
    local s=fixture('skeleton_king');s.clock=190.4;s.bot.hp=96;s.bot.maxhp=1000
    s.bot.NumQueuedActions=function()return 0 end;s.bot.GetTarget=function()return nil end
    s.item=s.ability('item_tpscroll')
    return s
end
local function channel(s,remaining)
    s.bot.modifiers={modifier_teleporting=true};s.bot.modifierDurations={modifier_teleporting=remaining}
end
local function attacker(s,damage)
    local c=s.unit(100);c.hero=false;c.damage=damage or 60;c.target=s.bot;c.range=150
    s.bot.GetNearbyCreeps=function()return{c}end;return c
end
local function control(s,name,x)
    local e=s.unit(x or 400);e.damage=0;e.mana=1000
    local a=s.ability(name or 'shadow_shaman_voodoo');e.abilities={[0]=a};s.nearby={e};return e,a
end
local function decide(s)return s.j.GetTeleportDecision(s.bot,s.item)end
local function items(s)
    s:loadGeneric();return up(up(s.env.BuybackUsageThink,'ItemUsageComplement'),'X')
end

test('R306 ordinary started TP uses remaining time without requiring Word',function()
    local s=setup();attacker(s);channel(s,1)
    assert(s.j.GetVisibleThreatBudget(s.bot,3).lethal)
    local withdraw,r=s.j.ShouldDisengageLane(s.bot);assert(not withdraw and r.damage==60 and r.tpState=='hold')
end)
test('ordinary lane keeps its original3second risk window',function()
    local s=setup();attacker(s);assert(s.j.ShouldDisengageLane(s.bot))
end)
test('a TP beginning within the same engine time invalidates cached lane danger',function()
    local s=setup();attacker(s);assert(s.j.ShouldDisengageLane(s.bot));channel(s,1)
    assert(not s.j.ShouldDisengageLane(s.bot))
end)
test('the end of TP invalidates its cached shortened risk window',function()
    local s=setup();attacker(s);channel(s,1);assert(not s.j.ShouldDisengageLane(s.bot))
    s.bot.modifiers={};assert(s.j.ShouldDisengageLane(s.bot))
end)
test('a genuinely lethal hit before landing still cancels the channel',function()
    local s=setup();attacker(s,120);channel(s,1);local d=decide(s)
    assert(d.cancel and d.state=='cancel' and d.reason=='unsafe-before-landing')
end)
test('actual longer tower channel is not truncated to3seconds',function()
    local s=setup();attacker(s,30);s.bot.hp=90;channel(s,6);local d=decide(s)
    assert(d.cancel and d.risk.tpSeconds==6)
end)
test('missing own channel timing waits instead of inventing another3seconds',function()
    local s=setup();attacker(s,120);channel(s,-1);local d=decide(s)
    assert(not d.cancel and d.state=='hold-unknown-time' and d.risk.tpSeconds==-1)
end)
test('zero remaining channel time cannot be replaced with a new full horizon',function()
    local s=setup();attacker(s,120);channel(s,0);assert(decide(s).state=='hold')
end)
test('the read-only TP planner emits no action or target assignment',function()
    local s=setup();control(s);local n=#s.actions;decide(s);assert(#s.actions==n)
end)
test('a normal healthy no-threat TP remains admitted',function()
    local s=setup();assert(decide(s).canStart)
end)
test('R30662health safe TP is not prohibited because of low health alone',function()
    local s=setup();s.bot.hp=62;assert(decide(s).canStart)
end)
test('R3061health finite-life actor cannot begin a channel past its expiry',function()
    local s=setup();s.bot.hp=1;s.bot.modifiers={modifier_skeleton_king_reincarnation_scepter_active=true}
    s.bot.modifierDurations={modifier_skeleton_king_reincarnation_scepter_active=2.8}
    local d=decide(s);assert(not d.canStart and d.reason=='life-before-landing')
end)
test('a recovery TP stops at the item writer if terminal life began after bidding',function()
    local s=setup();local x=items(s);local calls=0;s.bot.Action_UseAbilityOnLocation=function()calls=calls+1 end
    assert(decide(s).canStart);s.bot.modifiers={modifier_skeleton_king_reincarnation_scepter_active=true}
    s.bot.modifierDurations={modifier_skeleton_king_reincarnation_scepter_active=3.25}
    assert(x.SetUseItem(s.item,{x=-6000,y=-6000},'ground')==false and calls==0)
end)
test('an already-running TP cannot outlive its remaining finite-life state',function()
    local s=setup();channel(s,2);s.bot.modifiers.modifier_skeleton_king_reincarnation_scepter_active=true
    s.bot.modifierDurations.modifier_skeleton_king_reincarnation_scepter_active=1
    assert(decide(s).cancel)
end)
test('R316 landing just before terminal expiry cannot justify a new recovery TP',function()
    local s=setup();s.bot.hp=1
    s.bot.modifiers={modifier_skeleton_king_reincarnation_scepter_active=true}
    s.bot.modifierDurations={modifier_skeleton_king_reincarnation_scepter_active=3.25}
    local d=decide(s)
    assert(d.state=='deny' and d.reason=='finite-life' and d.risk.tpLife==3.25 and d.risk.tpSeconds==3)
end)
test('ample terminal life still does not restore a durable reason to start',function()
    local s=setup()
    s.bot.modifiers={modifier_skeleton_king_reincarnation_scepter_active=true}
    s.bot.modifierDurations={modifier_skeleton_king_reincarnation_scepter_active=8}
    assert(not decide(s).canStart)
    s.bot.modifiers={};assert(decide(s).canStart)
end)
test('an existing TP with time to land retains its previous channel protection',function()
    local s=setup();channel(s,1)
    s.bot.modifiers.modifier_skeleton_king_reincarnation_scepter_active=true
    s.bot.modifierDurations.modifier_skeleton_king_reincarnation_scepter_active=3.25
    assert(decide(s).state=='hold')
end)
test('unknown own finite life is not certified as enough time to teleport',function()
    local s=setup();s.bot.modifiers={modifier_skeleton_king_reincarnation_scepter_active=true}
    assert(not decide(s).canStart)
end)
test('cast point belongs to the time required before landing',function()
    local s=setup();s.item.GetCastPoint=function()return .4 end
    s.bot.modifiers={modifier_skeleton_king_reincarnation_scepter_active=true}
    s.bot.modifierDurations={modifier_skeleton_king_reincarnation_scepter_active=3.2}
    assert(not decide(s).canStart)
end)
test('R306 nonlethal visible Hex denies a fresh stationary commitment',function()
    local s=setup();s.bot.hp=800;control(s);local d=decide(s)
    assert(d.risk.damage==0 and not d.canStart and d.risk.tpControl=='shadow_shaman_voodoo')
end)
test('zero-damage Shackles also denies a fresh TP',function()
    local s=setup();s.bot.hp=800;control(s,'shadow_shaman_shackles');assert(not decide(s).canStart)
end)
test('ordinary damage spell without control does not ban a survivable TP',function()
    local s=setup();s.bot.hp=800;control(s,'warlock_shadow_word');assert(decide(s).canStart)
end)
test('current skill stun duration is classified without an opponent-name rule',function()
    local s=setup();s.bot.hp=800;control(s,'dragon_knight_dragon_tail');assert(not decide(s).canStart)
end)
test('a control ability too far to reach before landing does not block TP',function()
    local s=setup();s.bot.hp=800;control(s,'shadow_shaman_voodoo',3500);assert(decide(s).canStart)
end)
test('visible lack of mana prevents an imaginary uncast control spell',function()
    local s=setup();s.bot.hp=800;local e=control(s);e.mana=0;assert(decide(s).canStart)
end)
test('a public incoming disable remains relevant after its mana was spent',function()
    local s=setup();s.bot.hp=800;local e,a=control(s,'skeleton_king_hellfire_blast');e.mana=0
    s.bot.projectiles={{caster=e,ability=a,is_attack=false}};assert(not decide(s).canStart)
end)
test('invisible enemy state is never queried to justify admission',function()
    local s=setup();local e=control(s);e.visible=false;e.GetLocation=function()error('hidden location')end
    e.GetMana=function()error('hidden mana')end;e.GetAbilityInSlot=function()error('hidden skills')end
    assert(decide(s).canStart)
end)
test('a visible illusion does not become a real Hex source',function()
    local s=setup();local e=control(s);e.illusion=true;assert(decide(s).canStart)
end)
test('untrained control does not prohibit TP',function()
    local s=setup();local _,a=control(s);a.level=0;a.trained=false;assert(decide(s).canStart)
end)
test('a friendly-only ability cannot be aimed at the teleporting enemy',function()
    local s=setup();local _,a=control(s);a.GetTargetTeam=function()return 1 end;assert(decide(s).canStart)
end)
test('enemy private cooldown is never used to promise a safe channel',function()
    local s=setup();s.bot.hp=800;local _,a=control(s);a.GetCooldownTimeRemaining=function()error('unobservable cooldown')end
    assert(not decide(s).canStart)
end)
test('nonpiercing Hex cannot interrupt current debuff immunity',function()
    local s=setup();s.bot.hp=800;control(s);s.bot.IsMagicImmune=function()return true end;assert(decide(s).canStart)
end)
test('a known piercing channel control still matters under immunity',function()
    local s=setup();s.bot.hp=800;control(s,'bane_fiends_grip',100);s.bot.IsMagicImmune=function()return true end
    assert(not decide(s).canStart)
end)
test('a potential control spell does not by itself cancel an existing TP',function()
    local s=setup();s.bot.hp=800;control(s);channel(s,.2);assert(decide(s).state=='hold')
end)
test('a fresh control threat is rechecked at the actual item writer',function()
    local s=setup();s.bot.hp=800;local x=items(s);local calls=0
    s.bot.Action_UseAbilityOnLocation=function()calls=calls+1 end;assert(decide(s).canStart);control(s)
    assert(x.SetUseItem(s.item,{x=-6000,y=-6000},'ground')==false and calls==0)
end)
test('the legacy selection fallback cannot bypass the common control guard',function()
    local s=setup();s.bot.hp=800;local x=items(s);control(s)
    assert(x.ConsiderItemDesire.item_tpscroll(s.item)==0)
end)
test('an already-running channel cannot receive a second TP submission',function()
    local s=setup();local x=items(s);channel(s,1);local calls=0
    s.bot.Action_UseAbilityOnLocation=function()calls=calls+1 end
    assert(x.SetUseItem(s.item,{x=-6000,y=-6000},'ground')==false and calls==0)
end)
test('a safe approved item submission emits one existing writer command',function()
    local s=setup();local x=items(s);local calls=0;s.bot.Action_UseAbilityOnLocation=function()calls=calls+1 end
    x.SetUseItem(s.item,{x=-6000,y=-6000},'ground');assert(calls==1)
end)
test('a known projectile arriving after landing does not cancel a short TP',function()
    local s=setup();local c=attacker(s,120);c.x=1000;c.range=100;s.bot.projectiles={{caster=c,is_attack=true,location={x=900,y=0}}}
    channel(s,.1);assert(s.j.GetVisibleThreatBudget(s.bot,.1).lethal)
    assert(decide(s).state=='hold')
end)
test('a projectile arriving before landing retains its lethal damage',function()
    local s=setup();local c=attacker(s,120);c.x=1000;c.range=100;s.bot.projectiles={{caster=c,is_attack=true,location={x=30,y=0}}}
    channel(s,.1);assert(decide(s).cancel)
end)
test('a visible inventory Hex is included and backpack slots are never queried',function()
    local s=setup();s.bot.hp=800;local e=s.unit(100);e.damage=0;e.mana=1000;s.nearby={e}
    local a=s.ability('item_sheepstick');e.GetItemInSlot=function(_,slot)assert(slot<6);return slot==0 and a or nil end
    assert(not decide(s).canStart)
end)
test('rooted actors cannot bypass item admission',function()
    local s=setup();s.bot.IsRooted=function()return true end;assert(not decide(s).canStart)
end)
test('the real TeamRoam executor keeps a safe TP and its existing action',function()
    local s=scene();s.bot.v.hp=96;s.bot.v.channel=true;s.bot.v.modifiers={modifier_teleporting=true}
    s.bot.v.modifierDurations={modifier_teleporting=1}
    local c=s.unit{damage=60,team=3,x=100,range=150,interval=1.5,point=.3,attackTarget=s.bot};s.attackers={c}
    s.roam.GetDesire();s.roam.Think()
    for _,a in ipairs(s.actions)do assert(a[1]~='clear'and a[1]~='move'and a[1]~='attack')end
end)
test('the real selected TeamRoam still owns a genuinely necessary cancellation',function()
    local s=scene();s.bot.v.hp=96;s.bot.v.channel=true;s.bot.v.modifiers={modifier_teleporting=true}
    s.bot.v.modifierDurations={modifier_teleporting=1};s.bot.v.queued=1
    local c=s.unit{damage=120,team=3,x=100,range=150,interval=1.5,point=.3,attackTarget=s.bot};s.attackers={c}
    s.j.GetTeamFountain=function()return{x=-6000,y=-6000}end;s.j.GetLocationTowardDistanceLocation=function()return{x=-600,y=-600}end
    local clear=s.bot.Action_ClearActions;s.bot.Action_ClearActions=function(self,stop)clear(self,stop);s.bot.v.channel=false;s.bot.v.queued=0;s.bot.v.modifiers={}end
    s.roam.GetDesire();s.roam.Think();local clears,moves=0,0
    for _,a in ipairs(s.actions)do if a[1]=='clear'then clears=clears+1 elseif a[1]=='move'then moves=moves+1 end end
    assert(clears==1 and moves==1)
end)

local function observeTailRelease(s,e,a,showTarget)
    e.abilityTarget=showTarget and s.bot or nil
    e.activeAbility=a
    a.phase=true
    s.j.GetVisibleThreatBudget(s.bot,3)
    s.clock=s.clock+.15
    a.phase=false
    e.activeAbility=nil
    s.bot.modifiers={modifier_stunned=true}
    s.bot.WasRecentlyDamagedByHero=function(_,source,window)return source==e and window>=.05 end
    s.j.GetVisibleThreatBudget(s.bot,3)
    s.bot.modifiers={}
end

test('R333 a separately witnessed Dragon Tail cannot be spent again during a short new TP',function()
    local s=setup();s.bot.hp=800
    local e,a=control(s,'dragon_knight_dragon_tail',175)
    a.GetCooldownTimeRemaining=function()error('private cooldown queried')end
    observeTailRelease(s,e,a,false)
    s.clock=s.clock+1.8
    assert(decide(s).canStart,'a witnessed completed cast immediately reappeared as a possible disable')
end)

test('the same visible Dragon Tail still blocks when no release was observed',function()
    local s=setup();s.bot.hp=800
    control(s,'dragon_knight_dragon_tail',175)
    assert(not decide(s).canStart)
end)

test('a canceled windup leaves its control available',function()
    local s=setup();s.bot.hp=800
    local e,a=control(s,'dragon_knight_dragon_tail',175)
    e.activeAbility=a;a.phase=true;decide(s)
    e.activeAbility=nil;a.phase=false;s.clock=s.clock+.15
    assert(not decide(s).canStart)
end)

test('a missed phase or an already present stun is not an observed release',function()
    local s=setup();s.bot.hp=800
    local e,a=control(s,'dragon_knight_dragon_tail',175)
    s.bot.modifiers={modifier_stunned=true}
    s.bot.WasRecentlyDamagedByHero=function()return true end
    e.activeAbility=a;a.phase=true;decide(s)
    e.activeAbility=nil;a.phase=false;s.clock=s.clock+.15
    assert(not decide(s).canStart)
end)

test('a new visible windup overrides the old cooldown estimate',function()
    local s=setup();s.bot.hp=800
    local e,a=control(s,'dragon_knight_dragon_tail',175)
    observeTailRelease(s,e,a,true)
    assert(decide(s).canStart)
    e.activeAbility=a;a.phase=true;s.clock=s.clock+1
    assert(not decide(s).canStart)
end)

test('a visible refresher cannot be ignored because the skill was previously spent',function()
    local s=setup();s.bot.hp=800
    local e,a=control(s,'dragon_knight_dragon_tail',175)
    observeTailRelease(s,e,a,true)
    assert(decide(s).canStart)
    e.FindItemSlot=function(_,name)return name=='item_refresher_shard' and 0 or -1 end
    assert(not decide(s).canStart)
    e.FindItemSlot=function()return -1 end
    s.clock=s.clock+.1
    assert(not decide(s).canStart,'consuming a visible reset revived a stale estimate')
end)

test('a lost enemy observation invalidates its cast estimate before it reappears',function()
    local s=setup();s.bot.hp=800
    local e,a=control(s,'dragon_knight_dragon_tail',175)
    observeTailRelease(s,e,a,true)
    assert(decide(s).canStart)
    e.visible=false;s.clock=s.clock+.05
    e.GetCurrentActiveAbility=function()error('cast observation tried the fog')end
    s.j.GetVisibleThreatBudget(s.bot,3)
    e.visible=true;e.GetCurrentActiveAbility=function()return nil end
    assert(not decide(s).canStart)
end)

test('cooldown can finish in time during a longer channel',function()
    local s=setup();s.bot.hp=800
    local e,a=control(s,'dragon_knight_dragon_tail',175)
    observeTailRelease(s,e,a,true)
    s.item.GetChannelTime=function()return a:GetCooldown()*.5+1 end
    assert(not decide(s).canStart)
end)

test('an observed cooldown does not erase another hero control',function()
    local s=setup();s.bot.hp=800
    local e,a=control(s,'dragon_knight_dragon_tail',175)
    observeTailRelease(s,e,a,true)
    assert(decide(s).canStart)
    local second=s.unit(120);second.mana=1000;second.damage=0;second.abilities={[0]=s.ability('lion_voodoo')}
    s.nearby={e,second}
    assert(not decide(s).canStart)
end)

test('the same observed spent control is shared by TP and ordinary damage budgets',function()
    local s=setup();s.bot.hp=50
    local e,a=control(s,'dragon_knight_dragon_tail',175)
    a.GetAbilityDamage=function()return 100 end
    observeTailRelease(s,e,a,true)
    local d=decide(s)
    assert(d.canStart and d.risk.damage==0,'TP damage forecast spent the same disable twice')
    local ordinary=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(not ordinary.lethal and ordinary.damage==0,'ordinary damage forecast spent the observed control twice')
end)

test('the controller can regenerate missing mana while approaching',function()
    local s=setup();s.bot.hp=800
    local e,a=control(s,'dragon_knight_dragon_tail',450)
    e.mana=a:GetManaCost()-2;e.GetManaRegen=function()return 2 end
    assert(not decide(s).canStart,'a control that regains mana in time was treated as unavailable')
    e.GetManaRegen=function()return .25 end
    assert(decide(s).canStart)
end)

test('a traveling disable is independent of mana, and its earliest arrival is still bounded',function()
    local s=setup();s.bot.hp=800;s.item.GetChannelTime=function()return .5 end
    local e,a=control(s,'skeleton_king_hellfire_blast',2000);e.mana=0
    s.bot.projectiles={{caster=e,ability=a,is_attack=false,location={x=900,y=0}}}
    assert(decide(s).canStart,'a known in-flight stun would land after the short TP')
    s.bot.projectiles[1].location={x=60,y=0}
    assert(not decide(s).canStart,'short in-flight stun was ignored after mana was spent')
end)

local function instantTail(s)
    s.clock=93.4;s.bot.hp=600
    local enemy,tail=control(s,'dragon_knight_dragon_tail',175)
    assert(tail:GetCastPoint()==0 and tail:GetManaCost()==70)
    enemy.mana=315
    s.j.GetVisibleThreatBudget(s.bot,3)
    return enemy,tail
end

local function notifyStun(s, enemy)
    s.clock=93.467
    enemy.mana=245
    s.bot.modifiers={modifier_stunned=true}
    s.bot.WasRecentlyDamagedByHero=function(_,source,interval)return source==enemy and interval>=.033 end
end

test('R334 a zero-windup cast is evidenced by matching new stun, damage and mana',function()
    local s=setup();local enemy=instantTail(s);notifyStun(s,enemy)
    s.j.GetVisibleThreatBudget(s.bot,3)
    s.clock=95.6;s.bot.modifiers={};s.bot.hp=432
    assert(decide(s).canStart,'the instant Dragon Tail was still assumed ready at 95.600')
end)

test('the same visible mana loss without a fresh stun does not qualify',function()
    local s=setup();local enemy=instantTail(s);notifyStun(s,enemy)
    s.bot.modifiers={}
    assert(not decide(s).canStart)
end)

test('an exact mana loss and new stun without damage from the candidate do not qualify',function()
    local s=setup();local enemy=instantTail(s);notifyStun(s,enemy)
    s.bot.WasRecentlyDamagedByHero=function()return false end
    assert(not decide(s).canStart)
end)

test('a second learned skill sharing the cost leaves instant release ambiguous',function()
    local s=setup();local enemy=instantTail(s);notifyStun(s,enemy)
    local alternative=s.ability('dragon_knight_breathe_fire')
    alternative.GetManaCost=function()return 70 end
    enemy.abilities[1]=alternative
    assert(not decide(s).canStart)
end)

test('stale public mana samples cannot certify an instant release',function()
    local s=setup();local enemy=instantTail(s);notifyStun(s,enemy)
    s.clock=93.9
    assert(not decide(s).canStart)
end)

test('a visible incoming Hellfire Blast creates a release receipt without a sampled windup',function()
    local s=setup();s.bot.hp=800
    local enemy,blast=control(s,'skeleton_king_hellfire_blast',300)
    s.j.GetVisibleThreatBudget(s.bot,3)
    s.clock=s.clock+.10
    s.bot.projectiles={{caster=enemy,ability=blast,is_attack=false,location={x=260,y=0}}}
    assert(not decide(s).canStart,'the real incoming projectile must still interrupt a new channel')
    s.clock=s.clock+.30;s.bot.projectiles={}
    assert(decide(s).canStart,'the witnessed projectile was not credited as a release')
end)

test('tracking the same flying control does not renew its cooldown',function()
    local s=setup();s.bot.hp=800
    local enemy,blast=control(s,'skeleton_king_hellfire_blast',300)
    s.j.GetVisibleThreatBudget(s.bot,3)
    s.clock=s.clock+.10
    s.bot.projectiles={{caster=enemy,ability=blast,is_attack=false,location={x=260,y=0}}}
    s.j.GetVisibleThreatBudget(s.bot,3)
    s.clock=s.clock+1.0
    while s.clock<197.5 do
        s.j.GetVisibleThreatBudget(s.bot,3);s.clock=s.clock+.1
    end
    s.bot.projectiles={}
    assert(not decide(s).canStart,'a missile acquired another cooldown while it stayed visible')
end)

test('a projectile already present before the first public source sample gives no release time',function()
    local s=setup();s.bot.hp=800
    local enemy,blast=control(s,'skeleton_king_hellfire_blast',300)
    s.bot.projectiles={{caster=enemy,ability=blast,is_attack=false,location={x=260,y=0}}}
    assert(not decide(s).canStart)
    s.clock=s.clock+.3;s.bot.projectiles={}
    assert(not decide(s).canStart)
end)

for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('R307 TP lifecycle: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'R307 TP lifecycle regression')
