local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,why=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why)end end
local function setup(name,level)
 local s=fixture('skeleton_king');s.clock=100;s.bot.hp=1000;s.bot.maxhp=1000
 s.enemy=s.unit(165);s.enemy.damage=0;s.enemy.mana=1000;s.enemy.FindItemSlot=function()return -1 end
 s.a=s.ability(name or'dragon_knight_dragon_tail');s.a.level=level or 1;s.a.trained=true
 local owners={dragon_knight_dragon_tail='npc_dota_hero_dragon_knight',skeleton_king_hellfire_blast='npc_dota_hero_skeleton_king',shadow_shaman_voodoo='npc_dota_hero_shadow_shaman',lion_voodoo='npc_dota_hero_lion'}
 s.enemy.name=owners[s.a:GetName()]or'npc_dota_hero_axe'
 s.a.GetCooldown=function()return -1 end;s.a.GetCooldownTimeRemaining=function()error('private remaining cooldown')end
 s.enemy.abilities={[0]=s.a};s.nearby={s.enemy}
 function s:sample()return self.j.GetVisibleThreatBudget(self.bot,3)end
 function s:receipt()
  local state=self.bot.publicInterruptCasts;local h=state and state.sources[self.j.GetObservedSourceKey(self.bot,self.enemy)]
  return h and h.untilReady[self.a:GetName()]
 end
 function s:phase()
  self.a.phase=true;self.enemy.activeAbility=self.a;self:sample()
  self.clock=self.clock+.1;self.a.phase=false;self.enemy.using=true;self:sample()
  self.enemy.activeAbility=nil;self.enemy.using=false
 end
 return s
end
-- Expected deadlines use the CRC-verified build7026 public definitions,
-- independent of the engine's unavailable enemy cooldown API.
local definitions={dragon_knight_dragon_tail={16,14,12,10},skeleton_king_hellfire_blast={14,12,10,8},
 shadow_shaman_voodoo={24,20,16,12},lion_voodoo={24,20,16,12}}
for name,values in pairs(definitions)do
 for level,seconds in ipairs(values)do
  test('public '..name..' rank '..level..' survives engine minus-one',function()
   local s=setup(name,level);s:phase();local r=s:receipt()
   assert(r and math.abs(r.at-(100.1+seconds*.5))<1e-6 and r.level==level,'observed release discarded')
   assert(#s.actions==0)
  end)
 end
end
test('R336 54.200 to54.367 keeps the actual instant-hit receipt despite minus-one',function()
 local s=setup();s.clock=54.2;s.enemy.x=164.929;s.enemy.mana=315;s:sample()
 s.clock=54.367;s.enemy.mana=245;s.bot.modifiers={modifier_stunned=true}
 s.bot.WasRecentlyDamagedByHero=function(_,e,span)return e==s.enemy and span>=.167 end;s:sample()
 assert(s:receipt() and math.abs(s:receipt().at-62.2)<1e-6)
 s.bot.modifiers={};s.clock=56.5;local item=s.ability('item_tpscroll');item.GetChannelTime=function()return 3 end
 assert(s.j.GetTeleportDecision(s.bot,item).canStart,'same spent Tail still denied a survivable short TP')
end)
test('a newly seen Hellfire missile shares the public cooldown resolver',function()
 local s=setup('skeleton_king_hellfire_blast');s:sample();s.clock=100.1
 s.bot.projectiles={{caster=s.enemy,ability=s.a,is_attack=false,location={x=150,y=0}}};s:sample()
 assert(s:receipt() and math.abs(s:receipt().at-107)<1e-6)
end)
test('a valid numeric public API duration keeps the previous behavior',function()
 local s=setup();s.a.GetCooldown=function()return 12 end;s:phase()
 assert(s:receipt() and math.abs(s:receipt().at-106.1)<1e-6)
end)
for label,value in pairs({zero=0,negative=-1,infinite=math.huge,string='unavailable'})do
 test('invalid '..label..' duration uses only a verified public definition',function()
  local s=setup();s.a.GetCooldown=function()return value end;s:phase();assert(s:receipt())
 end)
end
test('an API exception cannot discard a verified public duration or escape the observer',function()
 local s=setup();s.a.GetCooldown=function()error('enemy API unavailable')end;s:phase();assert(s:receipt())
end)
test('a nil API duration is treated as unavailable',function()
 local s=setup();s.a.GetCooldown=function()return nil end;s:phase();assert(s:receipt())
end)
test('NaN cannot become an observed deadline',function()
 local s=setup();s.a.GetCooldown=function()return 0/0 end;s:phase();assert(s:receipt() and s:receipt().at==s:receipt().at)
end)
test('knowing the public base cooldown alone never certifies a cast',function()
 local s=setup();s:sample();assert(not s:receipt());s.clock=100.1;s:sample();assert(not s:receipt())
end)
test('a canceled windup without release evidence gets no public deadline',function()
 local s=setup();s.a.phase=true;s.enemy.activeAbility=s.a;s:sample()
 s.clock=100.1;s.a.phase=false;s.enemy.activeAbility=nil;s:sample();assert(not s:receipt())
end)
test('an unsupported control has no invented fallback',function()
 local s=setup('lion_impale');s:phase();assert(not s:receipt())
end)
test('stolen or transformed control cannot borrow its native owner public duration',function()
 local s=setup();s.enemy.name='npc_dota_hero_rubick';s:phase();assert(not s:receipt())
end)
test('a valid API duration remains usable for a nonnative caster',function()
 local s=setup();s.enemy.name='npc_dota_hero_rubick';s.a.GetCooldown=function()return 12 end;s:phase()
 assert(s:receipt() and math.abs(s:receipt().at-106.1)<1e-6)
end)
test('an unknown future rank has no guessed public base cooldown',function()
 local s=setup(nil,5);s:phase();assert(not s:receipt())
end)
test('an unlearned rank has no fallback deadline',function()
 local s=setup();s.a.level=0;s:phase();assert(not s:receipt())
end)
test('a visible refresher clears the same fallback estimate',function()
 local s=setup();s:phase();assert(s:receipt());s.clock=100.2
 s.enemy.FindItemSlot=function(_,name)return name=='item_refresher'and 0 or -1 end;s:sample();assert(not s:receipt())
end)
test('repeated observations cannot renew the same fallback deadline',function()
 local s=setup();s:phase();local at=s:receipt().at
 s.clock=101;s:sample();s.clock=102;s:sample();assert(s:receipt().at==at)
end)
test('a fallback deadline expires without further cast evidence',function()
 local s=setup();s:phase();s.clock=108.1;s:sample();assert(not s:receipt())
end)
test('fog neither reveals private cooldown nor retains a spent estimate on reappearance',function()
 local s=setup();s:phase();assert(s:receipt());s.enemy.visible=false;s.clock=100.2
 s.a.GetCooldown=function()error('fog cooldown read')end;s.enemy.GetMana=function()error('fog mana read')end
 s:sample();assert(not s:receipt())
end)
test('clock rollback clears the previous timeline rather than renewing it',function()
 local s=setup();s:phase();s.clock=80;s:sample();assert(not s:receipt())
end)
for _,why in ipairs(errors)do io.stderr:write(why,'\n')end
print('Control public cooldown: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'public cooldown regression')
