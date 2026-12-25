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

local function blastScene()
 local s=setup(200,600)
 s.enemy.name='npc_dota_hero_skeleton_king'
 s.a=s:spell(0,120,100,.3,600,'skeleton_king_hellfire_blast')
 s.a.level=3
 s.a.special={projectile_speed=0,blast_speed=1200,blast_stun_duration=1.6,blast_dot_duration=2,blast_dot_damage=60}
 function s:lane(t)return self.j.GetVisibleThreatBudget(self.bot,t,nil,true)end
 function s:flight()
  self:lane(3);self.clock=self.clock+.1
  self.bot.projectiles={{caster=self.enemy,ability=self.a,is_attack=false,location={x=600,y=0}}}
  return self:lane(3)
 end
 function s:hit(left)
  self:flight();self.clock=self.clock+.5;self.bot.projectiles={}
  self.bot.modifiers={modifier_skeleton_king_hellfire_blast=true}
  self.bot.modifierDurations={modifier_skeleton_king_hellfire_blast=left}
 end
 return s
end
for _,row in ipairs({{.79,0},{.8,120},{2.39,120},{2.4,180},{3,180},{3.39,180},{3.4,240},{4.4,240}})do
 test('R408 visible Blast horizon '..row[1],function()
  local s=blastScene();local r=s:lane(row[1]);assert(r.heroDamage==row[2] and r.spellDamage==row[2],r.heroDamage)
 end)
end
test('R408 spell mitigation and amp affect each component once',function()
 local s=blastScene();s.enemy.GetSpellAmp=function()return .2 end
 s.bot.GetActualIncomingDamage=function(_,n)return n*.7 end
 assert(math.abs(s:lane(3).damage-151.2)<.01)
end)
test('R408 mana deficit does not fund the tail',function()
 local s=blastScene();s.enemy.mana=99;assert(s:lane(3).damage==0)
end)
test('R408 projectile cannot land in time',function()
 local s=blastScene();s:flight();assert(s:lane(.49).damage==0)
end)
test('R408 visible missile replaces launch without replaying it',function()
 local s=blastScene();local r=s:flight()
 assert(r.heroDamage==0 and r.projectileDamage==180 and r.damage==180,r.damage)
end)
test('R408 no ETA no invented projectile ticks',function()
 local s=blastScene();s:flight();s.bot.projectiles[1].location=nil;assert(s:lane(3).damage==120)
end)
for _,row in ipairs({{3.6,1.59,0},{3.6,1.6,60},{3.6,3,120},{2.1,1,60},{2,1,60},{1.9,.89,0},{1.9,.91,60},{1,1,0},{0,3,0},{-1,3,0},{8,3,0}})do
 test('R408 already hit, left '..row[1]..' horizon '..row[2],function()
  local s=blastScene();s:hit(row[1]);local r=s:lane(row[2])
  assert(r.possibleDotDamage==row[3] and r.damage==row[3],r.damage)
 end)
end
test('R408 no modifier after dispel',function()
 local s=blastScene();s:hit(3.6);s.bot.modifiers={};assert(s:lane(3).damage==0)
end)
test('R408 no stale rank after level-up',function()
 local s=blastScene();s:hit(3.6);s.a.level=4;assert(s:lane(3).possibleDotDamage==0)
end)
test('R408 no unseen source reads',function()
 local s=blastScene();s:hit(3.6);s.enemy.visible=false
 s.enemy.GetSpellAmp=function()error('fog read')end
 assert(s:lane(3).possibleDotDamage==0)
end)
test('R408 no duplication for repeated budgets',function()
 local s=blastScene();s:hit(3.6);assert(s:lane(3).damage==120 and s:lane(3).damage==120 and #s.actions==0)
end)
test('R408 generic non-lane estimate unchanged',function()
 local s=blastScene();assert(s:sample(3).damage==120)
end)
test('R408 no tick with unavailable duration',function()
 local s=blastScene();s.a.special.blast_dot_duration=0;assert(s:lane(3).damage==120)
end)
test('R408 no cast while publicly spent',function()
 local s=blastScene();s:flight();s.bot.projectiles={};assert(s:lane(3).damage==0)
end)
test('R408 no unrelated dot attributed to another ability',function()
 local s=blastScene();s.a.GetName=function()return 'some_other_spell' end;assert(s:lane(3).damage==120)
end)
test('R408 earlier warning without fabricating a guaranteed kill',function()
 local s=blastScene();s.bot.hp=165;s.bot.GetHealthRegen=function()return 0 end
 assert(not s:lane(2.39).lethal and s:lane(2.41).lethal)
end)
test('R408 extra time walking into cast range consumes a tick',function()
 local s=blastScene();s.enemy.x=900;s.enemy.GetCurrentMovementSpeed=function()return 300 end
 assert(s:lane(3).damage==120 and s:lane(3.41).damage==180)
end)
test('R408 additional target does not share the modifier',function()
 local s=blastScene();s:hit(3.6);s.bot.modifiers={modifier_stunned=true}
 assert(s:lane(3).possibleDotDamage==0)
end)
test('R408 duplicate ability handle cannot add two tails',function()
 local s=blastScene();s.enemy.abilities[1]=s.a;s:hit(3.6);assert(s:lane(3).damage==120)
end)
for _,why in ipairs(errors)do io.stderr:write(why,'\n')end
print('Visible caster plans: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'visible caster plan regression')
