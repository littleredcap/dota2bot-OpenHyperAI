-- Public linear API packets and real common observer/planner. No private
-- cooldown or future damage is an input. Geometry/resistance here are isolated.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,why=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why)end end
local function forbidden()error('private or hidden read')end
local fire='dragon_knight_breathe_fire'
local burn='modifier_dragonknight_breathefire_reduction'
local function scene()
 local s=fixture('shadow_shaman');s.clock=319.967
 s.bot.hp,s.bot.maxhp=600,800;s.j.IsValidHero=s.actualIsValidHero
 s.dk=s.unit(600);s.dk.name,s.dk.damage,s.dk.mana='npc_dota_hero_dragon_knight',0,0
 s.dk.GetPlayerID=function()return 7 end;s.dk.GetManaRegen=function()return 0 end
 s.dk.GetMaxMana=function()return 500 end;s.dk.FindItemSlot=function()return -1 end
 s.a=s.ability(fire);s.a.level,s.a.trained=2,true
 s.a.GetCooldown=function()return -1 end;s.a.GetCooldownTimeRemaining=forbidden
 s.a.GetCaster=function()return s.dk end
 s.a.GetCastPoint=function()return .2 end;s.a.GetManaCost=function()return 95 end
 s.a.special={damage=160,range=750,speed=1050,end_radius=250}
 s.dk.abilities={[0]=s.a};s.nearby={s.dk}
 s.p={ability=s.a,location={x=300,y=0},velocity={x=-1050,y=0},radius=150,handle=22}
 s.linear={s.p}
 function s.bot:WasRecentlyDamagedByHero(u)return s.hit==u end
 function s:sample(h,landing)return self.j.GetVisibleThreatBudget(self.bot,h or 3,landing,true)end
 function s:history()
  local c=self.bot.publicInterruptCasts
  return c and c.sources[self.j.GetObservedSourceKey(self.bot,self.dk)]
 end
 function s:move(dt)
  self.clock=self.clock+dt
  self.p.location={x=self.p.location.x+self.p.velocity.x*dt,y=self.p.location.y+self.p.velocity.y*dt}
 end
 function s:impact()
  self:move(.15)
  self.hit=self.dk;self.bot.modifiers={[burn]=true};self.bot.modifierDurations={[burn]=9}
  return self:sample()
 end
 return s
end
test('a visible released Fire still threatens when its caster has zero mana',function()
 local s=scene();local r=s:sample()
 assert(r.linearSpellDamage==160 and r.spellDamage==0 and r.damage==160,'paid projectile vanished')
 assert(#s.actions==0)
end)
test('the zero-mana projectile can make the current position lethal',function()
 local s=scene();s.bot.hp=100;assert(s:sample().lethal)
end)
test('a blue bar below the next cost does not remove the old projectile',function()
 local s=scene();s.dk.mana=64;assert(s:sample().linearSpellDamage==160)
end)
test('a second affordable Fire is not invented during the witnessed flight',function()
 local s=scene();s.dk.mana=95;local r=s:sample()
 assert(r.spellDamage==0 and r.linearSpellDamage==160 and r.damage==160)
end)
test('native release credit also applies to a teleport damage budget',function()
 local s=scene();s.dk.mana=95;local r=s:sample(3,true)
 assert(r.spellDamage==0 and r.linearSpellDamage==160 and r.damage==160)
end)
test('another spell can still be paid by remaining mana while old Fire flies',function()
 local s=scene();s.dk.mana=80
 local tail=s.ability('dragon_knight_dragon_tail')
 tail.GetManaCost=function()return 70 end;tail.GetAbilityDamage=function()return 60 end
 tail.GetCooldownTimeRemaining=forbidden;s.dk.abilities[1]=tail
 local r=s:sample();assert(r.spellDamage==60 and r.linearSpellDamage==160 and r.damage==220)
end)
test('ordinary attacks remain independent of the already paid Fire',function()
 local s=scene();s.dk.x,s.dk.damage=0,50
 assert(s:sample().damage>=210,'an emitted spell consumed time needed for future attacks')
end)
test('a harmless shot travelling away does not invent incoming damage',function()
 local s=scene();s.dk.mana=200;s.p.velocity.x=1050
 local r=s:sample()
 assert(r.linearSpellDamage==0 and r.spellDamage==0 and r.damage==0 and not r.unknownProjectile)
end)
test('an off-axis shot leaves a clean opportunity after its public release',function()
 local s=scene();s.dk.mana=200;s.p.location.y=400
 local r=s:sample();assert(r.damage==0 and not r.unknownProjectile)
end)
test('a shot which arrives after the requested window does not cancel it',function()
 local s=scene();s.p.location.x=700
 local r=s:sample(.1,true);assert(r.linearSpellDamage==0 and r.damage==0 and not r.unknownProjectile)
end)
test('unknown direction cannot certify a safe stationary action nearby',function()
 local s=scene();s.p.velocity=nil
 assert(s:sample().unknownProjectile)
end)
test('an unsupported nearby linear skill is left unknown',function()
 local s=scene();s.p.ability=s.ability('unmodelled_linear_spell')
 s.p.ability.GetCaster=function()return s.dk end
 local r=s:sample();assert(r.unknownProjectile and r.linearSpellDamage==0)
end)
test('an unsupported shot which cannot approach does not block the whole map',function()
 local s=scene();s.p.ability=s.ability('unmodelled_linear_spell')
 s.p.ability.GetCaster=function()return s.dk end;s.p.velocity.x=1050
 assert(not s:sample().unknownProjectile)
end)
test('a friendly visible projectile cannot become an enemy threat',function()
 local s=scene();s.dk.team=2;s.nearby={};s.allies={s.bot,s.dk}
 assert(s:sample().damage==0 and not s:sample().unknownProjectile)
end)
test('an unseen source is rejected before its current stats are read',function()
 local s=scene();s.dk.visible=false
 s.dk.GetMana,s.dk.GetSpellAmp,s.dk.GetUnitName,s.dk.GetAbilityInSlot=forbidden,forbidden,forbidden,forbidden
 s.a.GetLevel,s.a.GetAbilityDamage,s.a.GetSpecialValueFloat=forbidden,forbidden,forbidden
 local r=s:sample();assert(r.unknownProjectile and r.linearSpellDamage==0)
end)
test('a previously known friendly source in fog remains friendly from cached identity',function()
 local s=scene();s.dk.team=2;s.allies={s.bot,s.dk};s.nearby={};s:sample()
 s:move(.033);s.dk.visible=false
 s.dk.GetMana,s.dk.GetSpellAmp,s.dk.GetUnitName,s.dk.GetAbilityInSlot=forbidden,forbidden,forbidden,forbidden
 s.dk.GetTeam=forbidden
 assert(not s:sample().unknownProjectile)
end)
test('an already released shot survives the visible death of its caster',function()
 local s=scene();s.dk.dead=true
 assert(s:sample().linearSpellDamage==160)
end)
test('identical references in the public packet list are not multiple shots',function()
 local s=scene();s.linear={s.p,s.p};assert(s:sample().linearSpellDamage==160)
end)
test('two wrappers of the same native handle are not two shots',function()
 local s=scene();s.linear[2]={ability=s.a,location=s.p.location,velocity=s.p.velocity,radius=150,handle=22}
 assert(s:sample().linearSpellDamage==160)
end)
test('the documented four-field packet needs no caster or handle extension',function()
 local s=scene();s.p.handle=nil;local r=s:sample();assert(r.linearSpellDamage==160)
 assert(s:history().untilReady[fire])
end)
test('handle-less repeated packets do not renew the cooldown credit',function()
 local s=scene();s.p.handle=nil;s:sample();local first=s:history().untilReady[fire].at
 s:move(.1);s:sample();assert(s:history().untilReady[fire].at==first)
end)
test('a persistent visible handle never renews the credited release time',function()
 local s=scene();s:sample();local first=s:history().untilReady[fire].at
 s:move(.1);s:sample();assert(s:history().untilReady[fire].at==first)
end)
test('an observed hit consumes this projectile damage exactly once',function()
 local s=scene();s:sample();local r=s:impact()
 assert(r.linearSpellDamage==0 and r.damage==0,'already received Fire was counted again')
 s:move(.033);assert(s:sample().linearSpellDamage==0)
end)
test('an existing unassigned burn cannot falsely prove the new shot was consumed',function()
 local s=scene();s.bot.modifiers={[burn]=true};s.bot.modifierDurations={[burn]=5}
 local r=s:sample();assert(r.linearSpellDamage==160 and r.unknownProjectile)
end)
test('a fresh matching burn and hit at first visibility can consume that shot',function()
 local s=scene();s.linear={};s:sample();s:move(.15)
 s.linear={s.p};s.hit=s.dk;s.bot.modifiers={[burn]=true};s.bot.modifierDurations={[burn]=9}
 assert(s:sample().linearSpellDamage==0)
end)
test('a missing same-source hit cannot prove the projectile was consumed',function()
 local s=scene();s:sample();s:move(.033)
 s.bot.modifiers={[burn]=true};s.bot.modifierDurations={[burn]=9}
 assert(s:sample().linearSpellDamage==160)
end)
test('a known projectile can remain bounded when its public packet disappears',function()
 local s=scene();s:sample();s:move(.033);s.linear={}
 local r=s:sample();assert(r.linearSpellDamage==160 and r.unknownProjectile)
end)
test('a departed shot whose cached path misses remains harmless',function()
 local s=scene();s.p.location.y=400;s:sample();s:move(.033);s.linear={}
 local r=s:sample();assert(r.linearSpellDamage==0 and not r.unknownProjectile)
end)
test('disappeared projectile state expires without creating a permanent hazard',function()
 local s=scene();s:sample();s:move(1);s.linear={}
 local r=s:sample();assert(r.linearSpellDamage==0 and not r.unknownProjectile)
end)
test('a consumed projectile stays consumed across a temporary visibility gap',function()
 local s=scene();s:sample();s:impact();s:move(.033);s.linear={};s:sample()
 s:move(.033);s.linear={s.p};assert(s:sample().linearSpellDamage==0)
end)
test('visible reset equipment prevents cooldown credit and preserves actual flight damage',function()
 local s=scene();s.dk.FindItemSlot=function()return 0 end
 local r=s:sample();assert(r.linearSpellDamage==160 and not s:history().untilReady[fire])
end)
test('another observed Fire phase is not denied by an old projectile credit',function()
 local s=scene();s.dk.mana=200;s:sample();s:move(.033)
 s.dk.activeAbility,s.dk.using,s.a.phase=s.a,true,true
 local r=s:sample();assert(r.linearSpellDamage==160 and not s:history().untilReady[fire])
end)
test('clock rollback cannot reuse a future hit flag or hide the present shot',function()
 local s=scene();s:sample();s:impact();s.clock=100
 s.bot.modifiers={};s.hit=nil
 assert(s:sample().linearSpellDamage==160)
end)
test('a real teleport decision cancels before the incoming shot kills us',function()
 local s=scene();s.bot.hp=100
 s.bot.modifiers={modifier_teleporting=true};s.bot.modifierDurations={modifier_teleporting=.05}
 local d=s.j.GetTeleportDecision(s.bot);assert(d.cancel and d.risk.linearSpellDamage==160)
end)
test('a real teleport decision continues if the shot cannot arrive before landing',function()
 local s=scene();s.bot.hp=100;s.p.location.x=700
 s.bot.modifiers={modifier_teleporting=true};s.bot.modifierDurations={modifier_teleporting=.05}
 local d=s.j.GetTeleportDecision(s.bot);assert(not d.cancel and d.risk.linearSpellDamage==0)
end)
test('phase plus spend before the first native packet remains unresolved',function()
 local s=scene();s.linear={};s.dk.mana=100;s.dk.activeAbility,s.dk.using,s.a.phase=s.a,true,true
 s:sample();s.clock=s.clock+.2;s.dk.mana=5;s.dk.activeAbility,s.dk.using,s.a.phase=nil,false,false
 local r=s:sample();assert(r.unknownProjectile and not s:history().untilReady[fire])
 s:move(.033);s.linear={s.p};local after=s:sample()
 assert(after.linearSpellDamage==160 and s:history().untilReady[fire])
end)
test('witnessed phase bounds the physical release credit more closely',function()
 local s=scene();s.linear={};s.dk.mana=100;s.dk.activeAbility,s.dk.using,s.a.phase=s.a,true,true
 s:sample();local first=s.clock
 s.clock=s.clock+.2;s.dk.mana=5;s.dk.activeAbility,s.dk.using,s.a.phase=nil,false,false;s:sample()
 s:move(.033);s.linear={s.p};s:sample()
 assert(math.abs(s:history().untilReady[fire].at-(first+6.5))<.001)
end)
test('an early hit witnessed during our own cast still consumes native flight',function()
 local s=scene();s:sample()
 s:move(.1);s.hit=s.dk;s.bot.modifiers={[burn]=true};s.bot.modifierDurations={[burn]=9}
 s.j.ObserveLaneStunEdge(s.bot)
 s:move(.25)
 assert(s:sample().linearSpellDamage==0)
end)
test('multiple different physical shots are not certified as one release',function()
 local s=scene();s.linear[2]={ability=s.a,location={x=400,y=0},velocity=s.p.velocity,radius=150,handle=23}
 local r=s:sample()
 assert(r.linearSpellDamage==320 and r.unknownProjectile and not s:history().untilReady[fire])
end)
test('spell amplification is applied to the released damage',function()
 local s=scene();s.dk.GetSpellAmp=function()return .25 end
 assert(s:sample().linearSpellDamage==200)
end)
test('source damage changes cannot lower the remembered in-flight estimate',function()
 local s=scene();s.dk.GetSpellAmp=function()return .25 end;s:sample()
 s:move(.033);s.dk.GetSpellAmp=function()return 0 end
 assert(s:sample().linearSpellDamage==200)
end)
test('the conservative control credit cannot be lengthened by repeated native packets',function()
 local s=scene();s:sample();local ready=s:history().untilReady[fire].at
 s:move(.4);s:sample()
 assert(s:history().untilReady[fire].at==ready)
end)
test('hostile hit consumption does not suppress another caster projectile',function()
 local s=scene();local other=s.unit(650);other.name,other.damage,other.mana='npc_dota_hero_dragon_knight',0,0
 other.GetPlayerID=function()return 8 end;other.GetManaRegen=function()return 0 end
 other.GetMaxMana=function()return 500 end;other.FindItemSlot=function()return -1 end
 local a=s.ability(fire);a.level=2;a.special={damage=160,range=750,speed=1050,end_radius=250}
 a.GetCaster=function()return other end;a.GetCooldown=function()return -1 end
 a.GetCooldownTimeRemaining=forbidden;other.abilities={[0]=a}
 local p={ability=a,location={x=500,y=0},velocity={x=-1050,y=0},radius=150,handle=33}
 s.linear={s.p,p};s.nearby={s.dk,other};s:sample();local r=s:impact()
 assert(r.linearSpellDamage>=160,'one caster hit erased both independent shots')
end)

test('a remote observed phase and mana debit do not freeze the opposite lane',function()
 local s=scene();s.linear={};s.dk.x=8000;s.dk.mana=100
 s.dk.activeAbility,s.dk.using,s.a.phase=s.a,true,true;s:sample()
 s.clock=s.clock+.2;s.dk.mana=5;s.dk.activeAbility,s.dk.using,s.a.phase=nil,false,false
 local r=s:sample();assert(not r.unknownProjectile and r.damage==0)
end)
test('a nearby cached pending cast expires even if its first public packet never arrives',function()
 local s=scene();s.linear={};s.dk.mana=100
 s.dk.activeAbility,s.dk.using,s.a.phase=s.a,true,true;s:sample()
 s.clock=s.clock+.2;s.dk.mana=5;s.dk.activeAbility,s.dk.using,s.a.phase=nil,false,false;s:sample()
 s.clock=s.clock+2;assert(not s:sample().unknownProjectile)
end)

test('an actual released shot still counts after the early-lane window',function()
 local s=scene();s.clock=901;assert(s:sample().linearSpellDamage==160)
end)
for _,bad in ipairs({-1,22.5,4294967295})do
 test('unavailable or noninteger handle '..bad..' cannot merge two shots',function()
  local s=scene();s.p.handle=bad
  s.linear[2]={ability=s.a,location={x=400,y=0},velocity=s.p.velocity,radius=150,handle=bad}
  assert(s:sample().linearSpellDamage==320)
 end)
end
test('a recent attack from another caster cannot consume its distant Fire',function()
 local s=scene();local other=s.unit(650);other.name,other.damage,other.mana='npc_dota_hero_dragon_knight',0,0
 other.GetPlayerID=function()return 8 end;other.GetManaRegen=function()return 0 end
 other.GetMaxMana=function()return 500 end;other.FindItemSlot=function()return -1 end
 local a=s.ability(fire);a.level=2;a.special={damage=160,range=750,speed=1050,end_radius=250}
 a.GetCaster=function()return other end;a.GetCooldown=function()return -1 end
 a.GetCooldownTimeRemaining=forbidden;other.abilities={[0]=a}
 local p={ability=a,location={x=500,y=0},velocity={x=-1050,y=0},radius=150,handle=33}
 s.linear={s.p,p};s.nearby={s.dk,other};s:sample()
 s:move(.15);p.location.x=p.location.x-1050*.15
 function s.bot:WasRecentlyDamagedByHero()return true end
 s.bot.modifiers={[burn]=true};s.bot.modifierDurations={[burn]=9}
 assert(s:sample().linearSpellDamage==160,'an unrelated recent attack hid the second incoming Fire')
end)
test('two overlapping Fire shots with one shared modifier stay unresolved',function()
 local s=scene();s:sample();s:move(.15)
 s.linear[2]={ability=s.a,location=s.p.location,velocity=s.p.velocity,radius=150,handle=23}
 s.hit=s.dk;s.bot.modifiers={[burn]=true};s.bot.modifierDurations={[burn]=9}
 local r=s:sample();assert(r.linearSpellDamage==320 and r.unknownProjectile)
end)

test('identical geometry without native identifiers cannot collapse two physical packets',function()
 local s=scene();s.p.handle=nil
 s.linear[2]={ability=s.a,location=s.p.location,velocity=s.p.velocity,radius=150}
 local r=s:sample();assert(r.linearSpellDamage==320 and r.unknownProjectile)
end)

for _,why in ipairs(errors)do io.stderr:write(why,'\n')end
print('Visible linear Fire: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'released linear spell regression')
