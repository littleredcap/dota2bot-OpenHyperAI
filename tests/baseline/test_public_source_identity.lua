local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,why=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why)end end
local function copy(v)local n={};for k,x in pairs(v)do n[k]=x end;return n end
local function setID(u,pid)u.GetPlayerID=function()return pid end;return u end
local function key(s,u)return s.j.GetObservedSourceKey and s.j.GetObservedSourceKey(s.bot,u) or u end
local function count(t)local n=0;for _ in pairs(t or {})do n=n+1 end;return n end
local function up(fn,name)
 for i=1,100 do local key,value=debug.getupvalue(fn,i);if key==name then return value end;if not key then break end end
 error('missing actual upvalue '..name)
end
local function control()
 local s=fixture('skeleton_king');s.clock=100;s.bot.hp=1000;s.bot.maxhp=1000
 s.enemy=setID(s.unit(165),6);s.enemy.name='npc_dota_hero_dragon_knight';s.enemy.damage=0;s.enemy.mana=1000
 s.enemy.FindItemSlot=function()return -1 end
 s.a=s.ability('dragon_knight_dragon_tail');s.a.GetCooldown=function()return -1 end;s.a.GetCooldownTimeRemaining=function()error('private cooldown')end
 s.enemy.abilities={[0]=s.a};s.nearby={s.enemy}
 function s:sample()return self.j.GetVisibleThreatBudget(self.bot,3)end
 function s:receipt()local h=self.bot.publicInterruptCasts.sources[key(self,self.enemy)];return h and h.untilReady[self.a:GetName()]end
 function s:phase()
  self.a.phase=true;self.enemy.activeAbility=self.a;self:sample()
  self.clock=self.clock+.1;self.a.phase=false;self.enemy.using=true;self:sample();self.enemy.activeAbility=nil;self.enemy.using=false
 end
 function s:replace()self.enemy=copy(self.enemy);self.nearby={self.enemy};return self.enemy end
 return s
end
local function word(known)
 local s=fixture('skeleton_king');s.clock=177.2;s.bot.hp=800;s.bot.maxhp=800
 s.enemy=setID(s.unit(100),6);s.enemy.team=3;s.enemy.name='npc_dota_hero_warlock';s.enemy.damage=0;s.enemy.mana=200
 s.a=s.ability('warlock_shadow_word');s.a.phase=not known;s.enemy.abilities={[0]=s.a};s.enemy.activeAbility=s.a;s.enemy.using=true;s.enemy.abilityTarget=known and s.bot or nil;s.nearby={s.enemy}
 function s:sample()return self.j.GetVisibleThreatBudget(self.bot,3)end
 function s:effect(count)self.bot.modifiers={modifier_warlock_shadow_word=true};self.bot.modifierCounts={modifier_warlock_shadow_word=count or 1}end
 return s
end
local function tp()
 local s=fixture('skeleton_king');s.clock=559;s.bot.hp=24;s.bot.maxhp=1000
 s.item=s.ability('item_tpscroll');s.item.GetChannelTime=function()return 3 end
 s.enemy=setID(s.unit(100),6);s.enemy.name='npc_dota_hero_dragon_knight';s.enemy.damage=83;s.enemy.mana=0;s.nearby={s.enemy}
 function s:decide()return self.j.GetTeleportDecision(self.bot,self.item)end
 return s
end
local function aimed()
 local s=fixture('sniper');s.clock=536.733;s.bot.hp=209;s.bot.maxhp=800;s.bot.modifiers={modifier_sniper_assassinate=true}
 s.item=s.ability('item_tpscroll');s.item.GetChannelTime=function()return 2 end
 s.a=s.ability('sniper_assassinate');s.a.special={AbilityCastPoint=2,AbilityCastRange=3000,damage=300,projectile_speed=2500};s.a.phase=true
 s.enemy=setID(s.unit(958),5);s.enemy.name='npc_dota_hero_sniper';s.enemy.damage=0;s.enemy.mana=0;s.enemy.activeAbility=s.a;s.enemy.abilities={[0]=s.a};s.nearby={s.enemy}
 s.bot.GetActualIncomingDamage=function(_,n)return n*.75 end
 function s:decide()return self.j.GetTeleportDecision(self.bot,self.item)end
 return s
end

test('same visible hero refreshing its table retains a witnessed control cooldown',function()
 local s=control();s:phase();local untilAt=s:receipt().at;s.clock=100.2;s:replace();s:sample()
 assert(s:receipt() and s:receipt().at==untilAt,'ready estimate lost on a new unit table')
end)
test('table refresh between phase and release still confirms the same cast',function()
 local s=control();s.a.phase=true;s.enemy.activeAbility=s.a;s:sample()
 s.clock=100.1;s:replace();s.a.phase=false;s.enemy.using=true;s:sample();assert(s:receipt(),'pending cast was orphaned')
end)
test('spell wrapper refresh between phase and release does not erase its public name and rank',function()
 local s=control();s.a.phase=true;s.enemy.activeAbility=s.a;s:sample()
 s.clock=100.1;s:replace();s.a=copy(s.a);s.a.phase=false;s.enemy.activeAbility=s.a;s.enemy.abilities={[0]=s.a};s.enemy.using=true;s:sample();assert(s:receipt())
end)
test('a new unit table at the instant-hit edge keeps the preceding mana observation',function()
 local s=control();s.enemy.mana=315;s:sample();s.clock=100.167;s:replace();s.enemy.mana=245;s.bot.modifiers={modifier_stunned=true}
 s.bot.WasRecentlyDamagedByHero=function(_,e,span)return e==s.enemy and span>=.167 end;s:sample();assert(s:receipt())
end)
test('a projectile caster wrapper can identify the same currently visible main hero',function()
 local s=control();s.a=s.ability('skeleton_king_hellfire_blast');s.a.GetCooldown=function()return 14 end;s.enemy.name='npc_dota_hero_skeleton_king';s.enemy.abilities={[0]=s.a};s:sample()
 s.clock=100.1;s.bot.projectiles={{caster=copy(s.enemy),ability=copy(s.a),is_attack=false,location={x=150,y=0}}};s:sample();assert(s:receipt())
end)
test('a refreshed controller on cooldown does not falsely veto a safe TP',function()
 local s=control();s:phase();s.clock=100.2;s:replace();local item=s.ability('item_tpscroll');item.GetChannelTime=function()return 3 end
 assert(s.j.GetTeleportDecision(s.bot,item).canStart,'spent control became ready through table replacement')
end)
test('a visible refresher on the replacement table still clears the witnessed estimate',function()
 local s=control();s:phase();s.clock=100.2;s:replace();s.enemy.FindItemSlot=function(_,name)return name=='item_refresher'and 0 or -1 end;s:sample();assert(not s:receipt())
end)
test('real fog retains the existing conservative control-history release rule',function()
 local s=control();s:phase();s.clock=100.2;s.enemy.visible=false
 for _,name in ipairs({'GetPlayerID','GetUnitName','GetTeam','GetMana','GetLocation','IsIllusion','GetCurrentActiveAbility'})do s.enemy[name]=function()error('fog '..name)end end
 s:sample();assert(not s:receipt())
end)
test('same observed Word cast on a replacement table remains one known application',function()
 local s=word(true);s:effect();s:sample();s.clock=s.clock+.1;s.enemy=copy(s.enemy);s.nearby={s.enemy};local r=s:sample()
 assert(count(s.bot.publicWordEffects.effects)==1 and r.dotDamage==45 and r.possibleDotDamage==0,'one Word split into multiple source records')
end)
test('ongoing Word is subtracted from the same visible replacement sources future-spell plan',function()
 local s=word(true);s:sample();s.clock=s.clock+.234;s:effect();s.enemy.activeAbility=nil;s.enemy.using=false;s:sample()
 s.clock=s.clock+.1;s.enemy=copy(s.enemy);s.nearby={s.enemy};local r=s:sample();assert(math.abs(r.damage-45)<.01,'ongoing and prospective damage counted twice')
end)
test('a readable Word target in a new own-unit wrapper remains the actual bot',function()
 local s=word(true);s.enemy.abilityTarget=copy(s.bot);s:sample();s.clock=s.clock+.234;s:effect();s.enemy.activeAbility=nil;s.enemy.using=false
 assert(s:sample().dotDamage==45,'explicit own target became somebody else')
end)
test('two real Word casters remain independent despite sharing a spell name',function()
 local s=word(true);local other=setID(copy(s.enemy),9);s.nearby={s.enemy,other};s:effect(2);local r=s:sample();assert(r.dotDamage==90 and count(s.bot.publicWordEffects.effects)==2)
end)
test('known Word persists through genuine caster fog without private identity reads',function()
 local s=word(true);s:sample();s.clock=s.clock+.234;s:effect();s.enemy.activeAbility=nil;s.enemy.using=false;s:sample();s.enemy.visible=false
 for _,name in ipairs({'GetPlayerID','GetUnitName','GetTeam','GetMana','GetLocation','IsIllusion','GetCurrentActiveAbility'})do s.enemy[name]=function()error('fog '..name)end end
 assert(s:sample().dotDamage==45)
end)
test('visible safe primary replacement clears its own recent TP hazard immediately',function()
 local s=tp();assert(not s:decide().canStart);s.clock=s.clock+.1;s.enemy=copy(s.enemy);s.enemy.x=5000;s.nearby={s.enemy}
 assert(s:decide().canStart,'obsolete wrapper vetoed visibly safe TP')
end)
test('same source replacement cannot multiply a recent TP hazard',function()
 local s=tp();s:decide();s.clock=s.clock+.1;s.enemy=copy(s.enemy);s.nearby={s.enemy};s:decide()
 assert(count(s.bot.publicTeleportAdmission)==1)
end)
test('a different visible owner never clears the original missing TP source',function()
 local s=tp();assert(not s:decide().canStart);local other=setID(copy(s.enemy),9);other.x=5000;s.enemy.visible=false;s.nearby={other};s.clock=s.clock+.1
 assert(not s:decide().canStart)
end)
test('real fog does not acquire identity through a private getter and still expires',function()
 local s=tp();s:decide();s.enemy.visible=false
 for _,name in ipairs({'GetPlayerID','GetUnitName','GetTeam','GetMana','GetLocation','IsIllusion','GetCurrentActiveAbility'})do s.enemy[name]=function()error('fog '..name)end end
 s.clock=559.1;assert(not s:decide().canStart);s.clock=562;assert(s:decide().canStart)
end)
test('continuous aimed phase survives both caster and ability wrapper refreshes',function()
 local s=aimed();s:decide()
 for _,at in ipairs({537,537.3,537.6,537.9,538.1})do
  s.clock=at;s.enemy=copy(s.enemy);s.a=copy(s.a);s.enemy.activeAbility=s.a;s.enemy.abilities={[0]=s.a};s.nearby={s.enemy};s:decide()
 end
 local d=s:decide();assert(math.abs(d.risk.aimedImpactSeconds-1.0162)<.01 and not d.canStart,'fresh wrappers restarted windup')
end)
test('a copied explicit own target still identifies the marked aiming source',function()
 local s=aimed();s.item.GetChannelTime=function()return 3 end;s.enemy.abilityTarget=copy(s.bot)
 assert(not s:decide().canStart)
end)
test('an actual late projectile replaces an earlier phase through a new caster wrapper',function()
 local s=aimed();s:decide()
 for _,at in ipairs({537,537.3,537.6,537.9,538.1})do s.clock=at;s:decide()end
 s.clock=538.2;s.bot.modifiers.modifier_teleporting=true;s.bot.modifierDurations={modifier_teleporting=1.5}
 s.bot.projectiles={{caster=copy(s.enemy),ability=copy(s.a),is_attack=false,location={x=4000,y=0}}}
 local d=s:decide();assert(d.risk.damage==0 and d.risk.aimedImpactSeconds==nil,'launched shot did not supersede same primary phase')
end)

test('another real owner cannot borrow the witnessed control deadline',function()
 local s=control();s:phase();s.clock=100.2;s.enemy=setID(copy(s.enemy),9);s.nearby={s.enemy};s:sample();assert(not s:receipt())
end)
test('a different hero body owned by the same player cannot borrow a deadline',function()
 local s=control();s:phase();s.clock=100.2;s:replace();s.enemy.name='npc_dota_hero_rubick';s:sample();assert(not s:receipt())
end)
test('a canceled phase stays canceled through both wrapper changes',function()
 local s=control();s.a.phase=true;s.enemy.activeAbility=s.a;s:sample();s.clock=100.1;s:replace()
 s.a=copy(s.a);s.a.phase=false;s.enemy.activeAbility=nil;s.enemy.using=false;s:sample();assert(not s:receipt())
end)
test('a new spell rank cannot use the previous ranks cooldown estimate',function()
 local s=control();s:phase();s.clock=100.2;s:replace();s.a=copy(s.a);s.a.level=2;s.enemy.abilities={[0]=s.a}
 local item=s.ability('item_tpscroll');item.GetChannelTime=function()return 3 end
 assert(not s.j.GetTeleportDecision(s.bot,item).canStart)
end)
test('a confirmed phase hit uses saved public numbers instead of a stale ability table',function()
 local s=control();s.a.phase=true;s.enemy.activeAbility=s.a;s:sample();local old=s.a
 s.clock=100.1;s:replace();s.a=copy(s.a);s.a.phase=false;s.enemy.abilities={[0]=s.a};s.enemy.activeAbility=nil
 for _,name in ipairs({'GetName','GetLevel','GetCooldown'})do old[name]=function()error('stale spell '..name)end end
 s.bot.modifiers={modifier_stunned=true};s.bot.WasRecentlyDamagedByHero=function()return true end
 s:sample();assert(s:receipt(),'lost numeric phase receipt')
end)
test('a false own target with another owner cannot identify an active Word',function()
 local s=word(true);s.enemy.abilityTarget=setID(copy(s.bot),4);s:sample();s.clock=s.clock+.234
 s:effect();s.enemy.activeAbility=nil;s.enemy.using=false;local r=s:sample();assert(r.dotDamage==0 and r.unknownDot)
end)
test('a replacement Word wrapper cannot renew its original effect expiry',function()
 local s=word(true);s:effect();s:sample();local expiry
 for _,effect in pairs(s.bot.publicWordEffects.effects)do expiry=effect.expires end
 s.clock=s.clock+.1;s.enemy=copy(s.enemy);s.nearby={s.enemy};s:sample()
 for _,effect in pairs(s.bot.publicWordEffects.effects)do assert(effect.expires==expiry)end
end)
test('clock rollback does not retain a preceding Word timeline',function()
 local s=word(true);s:effect();s:sample();s.clock=100;s.nearby={}
 local r=s:sample();assert(r.dotDamage==0 and r.unknownDot)
end)
test('an illusion replacement cannot clear a missing primary TP hazard',function()
 local s=tp();s:decide();s.enemy.visible=false;local other=copy(s.enemy);other.visible=true;other.illusion=true;other.x=5000
 s.nearby={other};s.clock=559.1;assert(not s:decide().canStart)
end)
test('a Tempest Double replacement cannot clear its original owners hazard',function()
 local s=tp();s.enemy.name='npc_dota_hero_arc_warden';s:decide();s.enemy.visible=false
 local other=copy(s.enemy);other.visible=true;other.modifiers={modifier_arc_warden_tempest_double=true};other.x=5000
 s.nearby={other};s.clock=559.1;assert(not s:decide().canStart)
end)
test('an unproved owner stays instance based rather than certifying clearance',function()
 local s=tp();setID(s.enemy,-1);s:decide();s.clock=559.1;s.enemy=copy(s.enemy);s.enemy.x=5000;s.nearby={s.enemy}
 assert(not s:decide().canStart)
end)
test('simultaneous ordinary same-owner bodies stay two distinct TP histories',function()
 local s=tp();local other=copy(s.enemy);other.x=200;s.nearby={s.enemy,other};s:decide();assert(count(s.bot.publicTeleportAdmission)==2)
 s.clock=559.1;s.enemy.visible=false;other.x=5000;assert(not s:decide().canStart)
end)
test('a real observation gap still restarts the aimed-phase timing',function()
 local s=aimed();s:decide();s.clock=537.4;s.enemy=copy(s.enemy);s.nearby={s.enemy};s:decide()
 assert(s.bot.publicAimedCast.firstSeen==537.4)
end)
test('a changed aimed-spell rank does not inherit another phases start',function()
 local s=aimed();s:decide();s.clock=537;s.a=copy(s.a);s.a.level=2;s.enemy.activeAbility=s.a;s.enemy.abilities={[0]=s.a};s:decide()
 assert(s.bot.publicAimedCast.firstSeen==537)
end)
test('own death clears the source registry and its dependent histories',function()
 local s=control();s:phase();s.bot.dead=true;s:sample()
 assert(not s.bot.publicSourceIdentity and not s.bot.publicInterruptCasts and not s.bot.publicWordEffects)
end)
test('a bound target in another visible wrapper is not a free controller',function()
 local s=control();local visibleControl=up(s.j.GetTeleportDecision,'visibleChannelControl')
 assert(not visibleControl(s.bot,3,copy(s.enemy)),'same bound body vetoed its own channel')
end)
test('a projectile already released by the bound target still threatens the channel',function()
 local s=control();s.bot.projectiles={{caster=copy(s.enemy),ability=s.a,is_attack=false,location={x=150,y=0}}}
 local visibleControl=up(s.j.GetTeleportDecision,'visibleChannelControl')
 assert(visibleControl(s.bot,3,copy(s.enemy))=='dragon_knight_dragon_tail')
end)
test('cached lookup of a witnessed hidden wrapper never calls metadata methods',function()
 local s=control();s:sample();local expected=key(s,s.enemy);s.enemy.visible=false
 for _,name in ipairs({'IsNull','CanBeSeen','GetPlayerID','GetUnitName','GetTeam','GetMana','GetLocation','IsIllusion'})do s.enemy[name]=function()error('lookup '..name)end end
 assert(key(s,s.enemy)==expected)
end)
test('ordinary creep focus recognizes the actual bot through a copied target',function()
 local s=tp();s.nearby={};local creep=s.unit(100);creep.hero=false;creep.name='npc_dota_creep_badguys_melee'
 setID(creep,-1);creep.damage=83;creep.target=copy(s.bot);s.bot.GetNearbyCreeps=function()return{creep}end
 local risk=s.j.GetVisibleThreatBudget(s.bot,3);assert(risk.minionDamage>0 and risk.recoveryChipDamage>0)
end)
test('lethal summon focus cannot disappear through a copied own target',function()
 local s=tp();s.nearby={};local summon=s.unit(100);summon.hero=false;summon.name='npc_dota_warlock_golem'
 summon.damage=83;summon.target=copy(s.bot);s.bot.GetNearbyCreeps=function()return{summon}end
 local risk=s.j.GetVisibleThreatBudget(s.bot,3);assert(risk.lethal and risk.lethalMinionSources[summon])
end)
test('tower focus cannot disappear through a copied own target',function()
 local s=tp();s.nearby={};local tower=s.unit(100);tower.hero=false;tower.damage=83;tower.target=copy(s.bot)
 s.bot.GetNearbyTowers=function()return{tower}end
 local risk=s.j.GetVisibleThreatBudget(s.bot,3);assert(risk.towerDamage>0 and risk.lethal)
end)
test('repeated risk and TP queries do not submit any orders',function()
 local s=tp();s:decide();s.clock=559.1;s.enemy=copy(s.enemy);s.nearby={s.enemy};s:decide()
 assert(#s.actions==0 and not s.cleared)
end)

for _,why in ipairs(errors)do io.stderr:write(why..'\n')end
print(string.format('Public source identity: %d passed, %d failed',passed,#errors));if #errors>0 then os.exit(1)end
