local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,why=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why)end end
local function setup(mana,distance)
 local s=fixture('skeleton_king');s.clock=100;s.bot.hp=1000;s.bot.maxhp=1000
 s.enemy=s.unit(distance or 0);s.enemy.damage=0;s.enemy.mana=mana or 120;s.enemy.name='npc_dota_hero_dragon_knight'
 s.enemy.GetManaRegen=function()return s.regen or 0 end;s.enemy.GetMaxMana=function()return s.maxMana or 1000 end
 s.enemy.FindItemSlot=function()return -1 end;s.enemy.abilities={};s.nearby={s.enemy}
 function s:spell(slot,damage,cost,point,range,name)
  local a=self.ability(name or('test_burst_'..slot));a.trained=true
  a.GetAbilityDamage=function()return damage end;a.GetManaCost=function()return cost end
  a.GetCastPoint=function()return point or 0 end;a.GetCastRange=function()return range or 800 end
  a.GetAOERadius=function()return 0 end;a.GetCooldownTimeRemaining=function()error('private enemy cooldown')end
  self.enemy.abilities[slot]=a;return a
 end
 function s:sample(seconds)return self.j.GetVisibleThreatBudget(self.bot,seconds or 3)end
 return s
end
test('one visible caster can afford two direct spells in one horizon',function()
 local s=setup();s:spell(0,100,70);s:spell(1,80,50);assert(s:sample().heroDamage==180,'only the strongest single spell was counted')
end)
test('two individually affordable spells cannot both spend the same mana',function()
 local s=setup(119);s:spell(0,100,70);s:spell(1,80,50);assert(s:sample().heroDamage==100)
end)
test('successive cast points occupy successive time',function()
 local s=setup();s:spell(0,100,60,2);s:spell(1,80,60,2);assert(s:sample().heroDamage==100)
end)
test('duplicate slot handles cannot create a second cast of one spell',function()
 local s=setup(1000);local a=s:spell(0,100,0);s.enemy.abilities[1]=a;assert(s:sample().heroDamage==100)
end)
test('zero cost zero windup spells are still each used at most once',function()
 local s=setup(0);for i=0,5 do s:spell(i,1,0)end;assert(s:sample().heroDamage==6)
end)
test('walking closer for a spell is not charged again before followup attacks',function()
 local s=setup(100,600);s.enemy.damage=50;s.enemy.GetSecondsPerAttack=function()return 2 end
 s:spell(0,100,70,.1,150);assert(s:sample().heroDamage==150,'already completed approach charged twice')
end)
test('a projectile in flight does not occupy the caster until impact',function()
 local s=setup(100,600);s.enemy.damage=50;s.enemy.GetSecondsPerAttack=function()return 2 end
 local a=s:spell(0,100,70,.1,600);a.special={projectile_speed=300}
 assert(s:sample().heroDamage==150,'flight hid a feasible followup attack')
end)
test('a missile which cannot land before the horizon contributes no spell damage',function()
 local s=setup(100,600);local a=s:spell(0,100,70,.1,600);a.special={projectile_speed=100};assert(s:sample().spellDamage==0)
end)
test('a shorter horizon cannot fit a second distant cast',function()
 local s=setup(200,600);s:spell(0,100,70,.2,600);s:spell(1,80,50,.2,100)
 assert(s:sample(1).heroDamage==100)
end)
test('the best feasible order need not follow ability slot order',function()
 local s=setup(200,600);s:spell(0,80,50,.1,100);local word=s:spell(1,0,70,0,600,'warlock_shadow_word')
 word.special={damage=20,duration=10};local r=s:sample(3)
 assert(math.abs(r.heroDamage-140)<.001,'early DOT then walking burst order was not evaluated')
end)
test('observed mana regen can fund a later cast without duplicating current mana',function()
 local s=setup(70);s.regen=20;s:spell(0,100,70);s:spell(1,80,50)
 assert(s:sample().heroDamage==180)
end)
test('insufficient time to regenerate the second cost leaves one spell',function()
 local s=setup(70);s.regen=10;s:spell(0,100,70);s:spell(1,80,50);assert(s:sample().heroDamage==100)
end)
test('mana regen cannot bank above the actual max mana',function()
 local s=setup(70);s.regen=200;s.maxMana=100;s:spell(0,100,150);assert(s:sample().spellDamage==0)
end)
test('an observed spent control cannot enter the combination before ready',function()
 local s=setup(200);s:spell(0,100,70);local a=s:spell(1,80,50,0,150,'dragon_knight_dragon_tail')
 s:sample(0);local source=s.j.GetObservedSourceKey(s.bot,s.enemy)
 s.bot.publicInterruptCasts={sampledAt=100,stunned=false,sources={[source]={untilReady={[a:GetName()]={at=104,level=1}},flying={},sampledAt=100,mana=200}}}
 assert(s:sample().heroDamage==100)
end)
test('waiting for an observed control still permits another spell beforehand',function()
 local s=setup(200);s:spell(0,100,70);local a=s:spell(1,80,50,0,150,'dragon_knight_dragon_tail')
 s:sample(0);local source=s.j.GetObservedSourceKey(s.bot,s.enemy)
 s.bot.publicInterruptCasts={sampledAt=100,stunned=false,sources={[source]={untilReady={[a:GetName()]={at=101.5,level=1}},flying={},sampledAt=100,mana=200}}}
 assert(s:sample().heroDamage==180)
end)
test('prospective Shadow Word counts only the ticks inside the horizon',function()
 local s=setup(200);local a=s:spell(0,0,70,1,600,'warlock_shadow_word');a.special={damage=20,duration=10}
 assert(math.abs(s:sample().heroDamage-40)<.001,'DPS treated as one instant tick')
end)
test('prospective Shadow Word duration caps the tick window',function()
 local s=setup(200);local a=s:spell(0,0,70,0,600,'warlock_shadow_word');a.special={damage=20,duration=1}
 assert(s:sample().heroDamage==20)
end)
test('a known active hostile Word is not budgeted again as a fresh copy',function()
 local s=setup(200);local a=s:spell(0,0,70,1,600,'warlock_shadow_word');a.special={damage=20,duration=10}
 s.bot.modifiers={modifier_warlock_shadow_word=true};s.bot.modifierDurations={modifier_warlock_shadow_word=10}
 s:sample(0);local source=s.j.GetObservedSourceKey(s.bot,s.enemy)
 s.bot.publicWordEffects={effects={[source]={hostile=true,possible=false,dps=20,expires=110,castAt=99}},pending={},casts={}}
 local r=s:sample();assert(r.dotDamage==60 and r.heroDamage==0 and r.damage==60)
end)
test('one feasible two-spell burst can change lethal classification',function()
 local s=setup();s.bot.hp=160;s:spell(0,100,70);s:spell(1,80,50);assert(s:sample().lethal)
end)
test('hidden casters are rejected before mana ability or location inspection',function()
 local s=setup();s:spell(0,100,70);s.enemy.visible=false
 s.enemy.GetMana=function()error('fog mana')end;s.enemy.GetLocation=function()error('fog location')end;s.enemy.GetAbilityInSlot=function()error('fog ability')end
 assert(s:sample().heroDamage==0)
end)
test('damage planning never prepares or emits an action',function()
 local s=setup();s:spell(0,100,70);s:spell(1,80,50);s:sample();assert(#s.actions==0)
end)

for _,kind in ipairs({'negative','missing','exception'})do
 test('unavailable max mana '..kind..' does not falsely forbid observed regen',function()
  local s=setup(60);s.regen=20;s:spell(0,100,70)
  s.enemy.GetMaxMana=function()if kind=='exception'then error('API unavailable')elseif kind=='negative'then return -1 end end
  assert(s:sample().heroDamage==100,'unknown maximum was replaced by the empty current pool')
 end)
end
test('regen during a full-bar cast cannot pay the next cast for free',function()
 local s=setup(100);s.maxMana=100;s.regen=100;s:spell(0,100,100,1);s:spell(1,80,100,0)
 assert(s:sample(1.5).heroDamage==100)
end)
test('a preserved isolated channel estimate is labelled as that winner',function()
 local s=setup(200);s:spell(0,30,20,.1);local a=s:spell(1,100,50,.1);a.GetChannelTime=function()return 3 end
 local r=s:sample();assert(r.heroDamage==100 and r.heroPlans[1].path=='channel:test_burst_1','diagnostic labels another losing plan')
end)

for _,why in ipairs(errors)do io.stderr:write(why,'\n')end
print('Visible caster plans: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'visible caster plan regression')
