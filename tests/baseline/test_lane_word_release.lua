-- Real public observer and threat planner. R373/R375 phase/mana timing
-- and R373 visible recipient are replay inputs; resistance/other attacks
-- are isolated here. Never read enemy cooldown remaining.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)
 local ok,why=pcall(fn)
 if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why)end
end
local word='warlock_shadow_word'
local modifier='modifier_warlock_shadow_word'
local function forbidden()error('private or hidden read')end
local function scene()
 local s=fixture('skeleton_king')
 s.j.WillMagicKillTarget=s.actualWillMagicKillTarget
 s.clock,s.bot.hp,s.bot.maxhp=47.667,720,720
 s.j.IsValidHero=s.actualIsValidHero
 s.wl=s.unit(374.336)
 s.wl.name,s.wl.mana,s.wl.damage='npc_dota_hero_warlock',399,0
 s.wl.GetPlayerID=function()return 8 end
 s.wl.GetManaRegen=function()return 1.35 end
 s.wl.GetMaxMana=function()return s.capacity or 399 end
 s.wl.FindItemSlot=function()return s.refresher and 0 or -1 end
 s.a=s.ability(word);s.a.level,s.a.trained=1,true
 s.a.GetCooldown=function()return -1 end
 s.a.GetCooldownTimeRemaining=forbidden
 s.a.GetCastPoint=function()return .2 end
 s.a.GetManaCost=function()return s.cost or 110 end
 s.a.GetCastRange=function()return 650 end
 s.a.special={damage=15,duration=10,spell_aoe=250}
 s.wl.abilities={[0]=s.a}
 s.dk=s.unit(400);s.dk.name,s.dk.damage='npc_dota_hero_dragon_knight',0
 s.dk.GetPlayerID=function()return 7 end
 s.dk.GetMana=function()return 0 end
 s.dk.abilities={}
 s.nearby={s.wl,s.dk}
 function s:sample(horizon,lane)
  return self.j.GetVisibleThreatBudget(self.bot,horizon or 3,nil,lane~=false)
 end
 function s:phase()
  self.wl.activeAbility,self.wl.using,self.wl.casting=self.a,true,true
  self.a.phase=true
  return self:sample()
 end
 function s:effect(u,duration)
  u.modifiers={[modifier]=true}
  u.modifierDurations={[modifier]=duration or 10}
 end
 function s:release(u)
  self.clock,self.wl.mana=self.clock+.2,self.wl.mana-(self.cost or 110)
  self.wl.activeAbility,self.wl.using,self.wl.casting=nil,false,false
  self.a.phase=false
  if u then self:effect(u)end
  return self:sample()
 end
 function s:receipt()
  local state=self.bot.publicInterruptCasts
  local history=state and state.sources[self.j.GetObservedSourceKey(self.bot,self.wl)]
  return history and history.untilReady[word]
 end
 return s
end
test('R373 phase debit and newly healed visible DK opens a bounded window',function()
 local s=scene();s:phase();local r=s:release(s.dk)
 local receipt=assert(s:receipt(),'healing use did not become a public release')
 assert(receipt.laneOnly and math.abs(receipt.at-55.167)<.001)
 assert(r.heroDamage==0 and (r.wordAreaDamage or 0)>0 and r.possibleDotDamage==0 and r.damage==r.wordAreaDamage,'spent Word or existing aura was misbudgeted')
 assert(#s.actions==0)
end)
test('R375 release timing also closes prospective Word after visible heal',function()
 local s=scene();s.clock=68.667;s:phase();s:release(s.dk)
 assert(math.abs(assert(s:receipt()).at-76.167)<.001)
end)
test('Word can be confirmed when the caster heals itself',function()
 local s=scene();s:phase();s:release(s.wl);assert(s:receipt())
end)
test('visible area effect on another friendly hero can prove release',function()
 local s=scene();local ally=s.unit(20);ally.name,ally.team='npc_dota_hero_shadow_shaman',2
 ally.GetPlayerID=function()return 1 end;s.allies={s.bot,ally}
 s:phase();s:release(ally);assert(s:receipt())
end)
test('a confirmed hostile Word remains a damage source throughout cooldown',function()
 local s=scene();s.wl.abilityTarget=s.bot
 s:phase();local r=s:release(s.bot)
 local ongoing=r.dotDamage+r.possibleDotDamage
 assert(s:receipt() and ongoing>40 and r.damage>=ongoing,'cooldown erased current harm')
end)
test('without release evidence a cast remains potentially ready',function()
 local s=scene();assert(s:sample().spellDamage>40 and not s:receipt())
end)
test('cancelled phase with no debit and no effect grants no cooldown',function()
 local s=scene();s:phase();s.clock=s.clock+.2
 s.wl.activeAbility,s.wl.using,s.wl.casting,s.a.phase=nil,false,false,false
 s:sample();assert(not s:receipt())
end)
test('a mana debit alone is insufficient',function()
 local s=scene();s:phase();s:release();assert(not s:receipt() and s:sample().spellDamage>40)
end)
test('a new modifier without the matching debit is insufficient',function()
 local s=scene();s:phase();s.clock=s.clock+.2
 s.wl.activeAbility,s.wl.using,s.wl.casting,s.a.phase=nil,false,false,false
 s:effect(s.dk);s:sample();assert(not s:receipt())
end)
test('a release not witnessed in phase is insufficient',function()
 local s=scene();s:sample();s:release(s.dk);assert(not s:receipt())
end)
test('a preexisting modifier with unknown lifetime proves no new cast',function()
 local s=scene();s:effect(s.dk);s.dk.modifierDurations={}
 s:phase();s:release(s.dk);s.dk.modifierDurations={};assert(not s:receipt())
end)
test('a continuing known modifier proves no new cast',function()
 local s=scene();s:effect(s.dk,5);s:phase()
 s:release();s.dk.modifierDurations[modifier]=4.8;s:sample()
 assert(not s:receipt())
end)
test('a refreshed known modifier can certify a fresh release',function()
 local s=scene();s:effect(s.dk,2);s:phase();s:release(s.dk);assert(s:receipt())
end)
test('effect one frame after the debit can complete the same receipt',function()
 local s=scene();s:phase();s:release();assert(not s:receipt())
 s.clock=s.clock+.033;s:effect(s.dk);s:sample();assert(s:receipt())
end)
test('a delayed effect outside the observation bound cannot complete receipt',function()
 local s=scene();s:phase();s:release();s.clock=s.clock+.2;s:effect(s.dk);s:sample()
 assert(not s:receipt())
end)
test('a long sample gap cannot fabricate a release',function()
 local s=scene();s:phase();s.clock=s.clock+.4;s:release(s.dk);assert(not s:receipt())
end)
test('a lost recipient is rejected before its modifiers are read',function()
 local s=scene();s:phase();s.dk.visible=false;s.dk.NumModifiers=forbidden
 s:release();assert(not s:receipt())
end)
test('an unseen caster loses the old candidate and has no hidden reads',function()
 local s=scene();s:phase();s.wl.visible=false
 s.wl.GetMana,s.wl.GetAbilityInSlot,s.wl.GetLocation=forbidden,forbidden,forbidden
 s.clock=s.clock+.2;s:effect(s.dk);s:sample();assert(not s:receipt())
end)
test('a recipient first visible after phase is not a modifier transition',function()
 local s=scene();s.nearby={s.wl};s:phase();s.nearby={s.wl,s.dk}
 s:release(s.dk);assert(not s:receipt())
end)
test('ambiguous equal-cost trained spells grant no release credit',function()
 local s=scene();local other=s.ability('test_same_cost');other.GetManaCost=function()return 110 end
 s.wl.abilities[1]=other;s:phase();s:release(s.dk);assert(not s:receipt())
end)
test('changing mana capacity cannot look like a spell debit',function()
 local s=scene();s:phase();s.capacity=300;s:release(s.dk);assert(not s:receipt())
end)
test('unavailable mana capacity grants no release credit',function()
 local s=scene();s.wl.GetMaxMana=function()return -1 end
 s:phase();s:release(s.dk);assert(not s:receipt())
end)
test('rank change invalidates the old phase witness',function()
 local s=scene();s:phase();s.a.level=2;s:release(s.dk);assert(not s:receipt())
end)
test('a visible refresher prevents use of inferred cooldown',function()
 local s=scene();s.refresher=true;s:phase();s:release(s.dk);assert(not s:receipt())
end)
test('clock rollback drops release evidence',function()
 local s=scene();s:phase();s:release(s.dk);s.clock=40;s:sample();assert(not s:receipt())
end)
test('cooldown credit expires at the conservative half-duration',function()
 local s=scene();s:phase();s:release(s.dk);s.clock=55.168
 assert(s:sample().spellDamage>40 and not s:receipt())
end)
test('new visible phase overrides even an unexpired inferred cooldown',function()
 local s=scene();s:phase();s:release(s.dk);s.clock=s.clock+.1;s:phase()
 assert(not s:receipt() and s:sample().spellDamage>40)
end)
test('early lane receipt does not relax general nonlane risk',function()
 local s=scene();s:phase();s:release(s.dk);assert(s:receipt())
 assert(s:sample(3,false).spellDamage>40)
end)
test('after ten minutes releases do not create lane-only cooldowns',function()
 local s=scene();s.clock=601;s:phase();s:release(s.dk);assert(not s:receipt())
end)
test('an unmodified hero receives no early-pilot observation extension',function()
 local s=scene();s.bot.name='npc_dota_hero_sniper';s:phase();s:release(s.dk);assert(not s:receipt())
end)
test('duplicate observations cannot extend a pending window',function()
 local s=scene();s:phase();s:release()
 for i=1,4 do s:sample()end
 s.clock=s.clock+.2;s:effect(s.dk);s:sample();assert(not s:receipt())
end)
test('continuing phase keeps its original pre-effect snapshot',function()
 local s=scene();s:phase();s.clock=s.clock+.1;s:phase();s:release(s.dk);assert(s:receipt())
end)
test('current wrappers can change without reading old ability or hero tables',function()
 local s=scene();s:phase()
 local oldA,oldDK,oldWL=s.a,s.dk,s.wl
 local a=s.ability(word);a.GetCooldown=function()return -1 end;a.GetCooldownTimeRemaining=forbidden
 a.GetManaCost=function()return 110 end;a.GetCastPoint=function()return .2 end;a.special={damage=15,duration=10,spell_aoe=250}
 local w=s.unit(374);w.name,w.damage,w.mana='npc_dota_hero_warlock',0,399
 w.GetPlayerID=function()return 8 end;w.GetManaRegen=function()return 1.35 end
 w.GetMaxMana=function()return 399 end;w.FindItemSlot=function()return -1 end;w.abilities={[0]=a}
 local d=s.unit(400);d.name,d.damage='npc_dota_hero_dragon_knight',0;d.GetPlayerID=function()return 7 end;d.abilities={}
 s.a,s.dk,s.wl=a,d,w;s.nearby={w,d}
 for _,u in ipairs({oldDK,oldWL})do u.GetMana,u.GetLocation,u.NumModifiers,u.GetUnitName=forbidden,forbidden,forbidden,forbidden end
 oldA.GetCooldown,oldA.GetName,oldA.GetLevel=forbidden,forbidden,forbidden
 s:release(d);assert(s:receipt())
end)
for rank,cooldown in ipairs({15,14,13,12})do
 test('public Word cooldown rank '..rank,function()
  local s=scene();s.a.level=rank;s.cost=100+10*rank;s:phase();s:release(s.dk)
  assert(math.abs(assert(s:receipt()).at-(47.667+cooldown*.5))<.001)
 end)
end

test('a later rank change does not carry the old cooldown into the new rank',function()
 local s=scene();s:phase();s:release(s.dk);s.clock=s.clock+.033;s.a.level=2
 assert(s:sample().spellDamage>40)
end)
test('losing caster vision invalidates its earlier cooldown receipt',function()
 local s=scene();s:phase();s:release(s.dk);assert(s:receipt())
 s.wl.visible=false;s.clock=s.clock+.033;s:sample();assert(not s:receipt())
 s.wl.visible=true;s.clock=s.clock+.033;assert(s:sample().spellDamage>40)
end)
test('another currently active spell cannot complete a cancelled Word phase',function()
 local s=scene();s:phase();local other=s.ability('test_other')
 s.clock=s.clock+.2;s.wl.mana=289;s.wl.activeAbility=other;s:effect(s.dk)
 s:sample();assert(not s:receipt())
end)
test('a second visible Word phase makes recipient attribution ambiguous',function()
 local s=scene();local w=s.unit(300);w.name,w.damage,w.mana='npc_dota_hero_warlock',0,399
 w.GetPlayerID=function()return 9 end;w.GetManaRegen=function()return 1.35 end;w.GetMaxMana=function()return 399 end
 w.FindItemSlot=function()return -1 end
 local a=s.ability(word);a.GetCooldownTimeRemaining=forbidden;a.GetCooldown=function()return -1 end
 a.GetManaCost=function()return 110 end;a.GetCastPoint=function()return .2 end;a.phase=true
 w.activeAbility,w.using,w.casting,w.abilities=a,true,true,{[0]=a}
 s.nearby={s.wl,s.dk,w};s:phase();s:release(s.dk);assert(not s:receipt())
end)
test('an existing receipt is invalidated by newly visible refresh equipment',function()
 local s=scene();s:phase();s:release(s.dk);s.clock=s.clock+.033;s.refresher=true
 assert(s:sample().spellDamage>40 and not s:receipt())
end)
test('a longer horizon can still plan a recast after the witnessed window',function()
 local s=scene();s:phase();s:release(s.dk)
 assert(s:sample(12).spellDamage>40,'cooldown erased all future damage')
end)
test('ordinary controls remain ready when Word alone was spent',function()
 local s=scene();local tail=s.ability('dragon_knight_dragon_tail')
 tail.GetCooldownTimeRemaining=forbidden;tail.GetManaCost=function()return 70 end;tail.GetCastRange=function()return 800 end
 tail.GetAbilityDamage=function()return 80 end;tail.GetCastPoint=function()return 0 end
 s.dk.GetMana=function()return 100 end;s.dk.abilities={[0]=tail}
 s:phase();local r=s:release(s.dk)
 assert(s:receipt() and r.spellDamage>=80,'healing receipt incorrectly removed another caster threat')
end)

test('a healed enemy carrier hurts us without a modifier on our own hero',function()
 local s=scene();s.dk.x=200;s:phase();local r=s:release(s.dk)
 assert(not s.bot:HasModifier(modifier) and r.possibleDotDamage==45 and r.damage>=45)
end)
test('a nearby carrier keeps a low-health bot lethal despite no fresh Word cast',function()
 local s=scene();s.dk.x=200;s.bot.hp=44;s:phase();local r=s:release(s.dk)
 assert(r.lethal and r.possibleDotDamage==45)
end)
test('a distant carrier contributes only reachable time inside the horizon',function()
 local s=scene();s.dk.x=1000;s:phase();local r=s:release(s.dk)
 assert(math.abs((r.wordAreaDamage or 0)-7.5)<.001 and r.possibleDotDamage==0)
end)
test('an unreachable carrier does not invent immediate aura damage',function()
 local s=scene();s.dk.x=2000;s:phase();local r=s:release(s.dk)
 assert(r.possibleDotDamage==0 and r.damage==0)
end)
test('carrier damage ends at the remaining effect lifetime',function()
 local s=scene();s.dk.x=200;s:phase();s:release()
 s:effect(s.dk,.5);s.clock=s.clock+.033;local r=s:sample()
 assert(math.abs(r.possibleDotDamage-7.5)<.001)
end)
test('a dispelled visible carrier stops causing damage',function()
 local s=scene();s.dk.x=200;s:phase();s:release(s.dk)
 s.clock=s.clock+.033;s.dk.modifiers={};assert(s:sample().possibleDotDamage==0)
end)
test('a hidden caster cannot erase an already observed damaging carrier',function()
 local s=scene();s.dk.x=200;s:phase();s:release(s.dk)
 s.wl.visible=false;s.wl.GetMana,s.wl.GetAbilityInSlot,s.wl.GetLocation=forbidden,forbidden,forbidden
 s.clock=s.clock+.033;local r=s:sample()
 assert(r.possibleDotDamage==45 and not r.unknownDot)
end)
test('a hidden carrier retains a bounded numeric hazard without hidden reads',function()
 local s=scene();s.dk.x=200;s:phase();s:release(s.dk)
 s.dk.visible=false;s.dk.GetLocation,s.dk.NumModifiers,s.dk.GetCurrentMovementSpeed=forbidden,forbidden,forbidden
 s.clock=s.clock+.033;local r=s:sample()
 assert(r.wordAreaDamage==45 and r.possibleDotDamage==0 and r.unknownDot)
end)
test('a hidden carrier cannot keep its effect alive indefinitely',function()
 local s=scene();s.dk.x=200;s:phase();s:release(s.dk)
 s.dk.visible=false;s.clock=58.5;local r=s:sample()
 assert(r.possibleDotDamage==0 and not r.unknownDot)
end)
test('the primary victim is not charged both a direct DOT and its own aura',function()
 local s=scene();s.wl.abilityTarget=s.bot;s:phase();local r=s:release(s.bot)
 assert(r.dotDamage+r.possibleDotDamage==45,'primary damage was duplicated')
end)
test('duplicate observations cannot duplicate a carrier instance',function()
 local s=scene();s.dk.x=200;s:phase();s:release(s.dk)
 for i=1,5 do assert(s:sample().possibleDotDamage==45)end
end)
test('current aura damage survives even in nonlane and teleport-style budgets',function()
 local s=scene();s.dk.x=200;s:phase();s:release(s.dk)
 assert(s:sample(3,false).possibleDotDamage==45)
 local r=s.j.GetVisibleThreatBudget(s.bot,3,true,false)
 assert(r.possibleDotDamage==45)
end)
test('unknown public area values cannot certify a risk-reducing cooldown',function()
 local s=scene();s.a.special.spell_aoe=0;s:phase();s:release(s.dk)
 assert(not s:receipt())
end)

test('observed Word recovery can invalidate an apparent magic kill',function()
 local s=scene();s.dk.x,s.dk.hp=200,100
 s.dk.GetMagicResist=function()return 0 end
 s:phase();s:release(s.dk)
 assert(not s.j.WillMagicKillTarget(s.bot,s.dk,110,1),'known heal ignored in lethal estimate')
 assert(s.j.WillMagicKillTarget(s.bot,s.dk,116,1),'known heal forbade sufficient damage')
end)
test('observed recovery on another nearby carrier also protects its teammate',function()
 local s=scene();s.dk.x,s.dk.hp=200,100;s.wl.x=300
 s.dk.GetMagicResist=function()return 0 end
 s:phase();s:release(s.wl)
 assert(not s.j.WillMagicKillTarget(s.bot,s.dk,110,1))
end)
test('distant observed recovery does not heal an unrelated target',function()
 local s=scene();s.dk.x,s.dk.hp=200,100;s.wl.x=1000
 s.dk.GetMagicResist=function()return 0 end
 s:phase();s:release(s.wl)
 assert(s.j.WillMagicKillTarget(s.bot,s.dk,110,1))
end)
test('a dispelled visible Word no longer protects its former recipient',function()
 local s=scene();s.dk.x,s.dk.hp=200,100;s.dk.GetMagicResist=function()return 0 end
 s:phase();s:release(s.dk);s.dk.modifiers={}
 assert(s.j.WillMagicKillTarget(s.bot,s.dk,110,1))
end)
test('a low maximum missing health caps observed healing reserve',function()
 local s=scene();s.dk.x,s.dk.hp,s.dk.maxhp=200,100,105;s.dk.GetMagicResist=function()return 0 end
 s:phase();s:release(s.dk)
 assert(s.j.WillMagicKillTarget(s.bot,s.dk,106,1))
end)

test('a visibly dead carrier cannot remain a damaging aura',function()
 local s=scene();s.dk.x=200;s:phase();s:release(s.dk)
 s.dk.dead=true;s.clock=s.clock+.033
 assert(s:sample().possibleDotDamage==0)
end)
test('public death removes a carrier even while its body is hidden',function()
 local s=scene();s.dk.x=200;s:phase();s:release(s.dk)
 s.dk.visible=false;s.env.IsHeroAlive=function(pid)return pid~=7 end
 s.clock=s.clock+.033;local r=s:sample()
 assert(r.possibleDotDamage==0 and not r.unknownDot)
end)

for _,why in ipairs(errors)do io.stderr:write(why,'\n')end
print('Public lane Word releases: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'public lane Word release regression')
