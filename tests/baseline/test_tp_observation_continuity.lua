-- R313's risk -> zero -> started -> canceled shape. Visibility loss is an
-- explicit counterexample, not a claim about an unrecorded replay source flag.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,e=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(e)end end
local function setup()
 local s=fixture('skeleton_king');s.clock=559;s.bot.hp=24;s.bot.maxhp=1000
 s.item=s.ability('item_tpscroll');s.item.GetChannelTime=function()return 3 end
 s.enemy=s.unit(100);s.enemy.damage=83;s.enemy.mana=0;s.nearby={s.enemy}
 function s:decide()return self.j.GetTeleportDecision(self.bot,self.item)end
 function s:hide()
  self.enemy.visible=false
  for _,method in ipairs({'GetLocation','GetMana','GetAbilityInSlot','GetAttackDamage','GetCurrentMovementSpeed','GetAttackRange','GetSpellAmp','GetHealth'})do
   self.enemy[method]=function()error('private fog getter '..method)end
  end
 end
 return s
end
local function observe(s)assert(not s:decide().canStart)end
local function channel(s,remaining)
 s.bot.modifiers={modifier_teleporting=true};s.bot.modifierDurations={modifier_teleporting=remaining}
end
local function writer(s)
 local function up(fn,key)
  for i=1,80 do local k,v=debug.getupvalue(fn,i);if not k then break end;if k==key then return v end end
  error('missing actual upvalue '..key)
 end
 s:loadGeneric();return up(up(s.env.BuybackUsageThink,'ItemUsageComplement'),'X')
end
test('R313 recent lethal observation cannot become safe on one missing visible frame',function()
 local s=setup();observe(s);s:hide();s.clock=559.067;assert(not s:decide().canStart)
end)
test('the source leaving the catalogue also does not erase its recent danger',function()
 local s=setup();observe(s);s.nearby={};s.clock=559.1;assert(not s:decide().canStart)
end)
test('R313 short clear interval remains pending at the item submission recheck',function()
 local s=setup();observe(s);s:hide();s.clock=559.567
 local d=s:decide();assert(not d.canStart and d.reason=='recent-threat-not-cleared')
 s.clock=559.633;assert(not s:decide().canStart)
end)
test('a hold does not extend its own deadline',function()
 local s=setup();observe(s);s:hide()
 for _,t in ipairs({559.5,560,561,561.9})do s.clock=t;assert(not s:decide().canStart)end
 s.clock=562;assert(s:decide().canStart)
end)
test('a new actual danger observation refreshes the qualification interval',function()
 local s=setup();observe(s);s.clock=561;observe(s);s:hide();s.clock=562.5
 assert(not s:decide().canStart);s.clock=564;assert(s:decide().canStart)
end)
test('a genuinely safe low health TP with no recent danger still starts',function()
 local s=setup();s.nearby={};assert(s:decide().canStart)
end)
test('a never observed fog enemy does not create a danger history',function()
 local s=setup();s:hide();assert(s:decide().canStart)
end)
test('healthy survivable damage is not saved as a lethal history',function()
 local s=setup();s.bot.hp=1000;assert(s:decide().canStart);s:hide();s.clock=559.1
 assert(s:decide().canStart)
end)
test('known visible control also needs a continuous clear interval',function()
 local s=setup();s.bot.hp=1000;s.enemy.damage=0;s.enemy.mana=1000
 s.enemy.abilities={[0]=s.ability('shadow_shaman_voodoo')};observe(s);s:hide();s.clock=559.1
 assert(not s:decide().canStart)
end)
test('a root ending does not manufacture three more seconds of enemy history',function()
 local s=setup();s.nearby={};s.bot.IsRooted=function()return true end;observe(s)
 s.bot.IsRooted=function()return false end;assert(s:decide().canStart)
end)
test('finite lifetime denial is not remembered after that own state clears',function()
 local s=setup();s.nearby={};s.bot.modifiers={modifier_skeleton_king_reincarnation_scepter_active=true}
 s.bot.modifierDurations={modifier_skeleton_king_reincarnation_scepter_active=1};observe(s)
 s.bot.modifiers={};assert(s:decide().canStart)
end)
test('recent admission history cannot cancel an existing safe TP',function()
 local s=setup();observe(s);s:hide();s.clock=559.1;channel(s,.4)
 local d=s:decide();assert(d.state=='hold'and not d.cancel)
end)
test('a truly lethal before-landing observation still cancels an existing TP',function()
 local s=setup();channel(s,1);assert(s:decide().cancel)
end)
test('unknown own remaining TP time is still held instead of invented',function()
 local s=setup();observe(s);channel(s,-1);assert(s:decide().state=='hold-unknown-time')
end)
test('already running channels cannot refresh a fresh-admission history',function()
 local s=setup();observe(s);channel(s,2);s.clock=561;assert(s:decide().cancel)
 s.bot.modifiers={};s:hide();s.clock=562.1;assert(s:decide().canStart)
end)
test('longer tower channels use their real duration for clear qualification',function()
 local s=setup();s.item.GetChannelTime=function()return 6 end;observe(s);s:hide();s.clock=562.1
 assert(not s:decide().canStart);s.clock=565;assert(s:decide().canStart)
end)
test('cast point belongs to the qualification interval',function()
 local s=setup();s.item.GetCastPoint=function()return .4 end;observe(s);s:hide();s.clock=562.1
 assert(not s:decide().canStart);s.clock=562.4;assert(s:decide().canStart)
end)
test('negative or zero channel metadata falls back to the existing three seconds',function()
 local s=setup();s.item.GetChannelTime=function()return 0 end;observe(s);s:hide();s.clock=561.9
 assert(not s:decide().canStart);s.clock=562;assert(s:decide().canStart)
end)
test('missing item preserves the ordinary three second admission decision',function()
 local s=setup();observe(s);s:hide();s.clock=559.1;assert(not s.j.GetTeleportDecision(s.bot).canStart)
end)
test('positive visible evidence of a source too far away releases immediately',function()
 local s=setup();observe(s);s.enemy.x=5000;s.clock=559.1;assert(s:decide().canStart)
end)
test('one unobserved source cannot be cleared by another visible harmless source',function()
 local s=setup();local other=s.unit(200);other.damage=83;other.mana=0;s.nearby={s.enemy,other};observe(s)
 s:hide();other.x=5000;s.clock=559.1;assert(not s:decide().canStart)
end)
test('observing all prior sources safely far away releases immediately',function()
 local s=setup();local other=s.unit(200);other.damage=83;other.mana=0;s.nearby={s.enemy,other};observe(s)
 s.enemy.x=5000;other.x=6000;s.clock=559.1;assert(s:decide().canStart)
end)
test('an actual later unsafe visible position replaces the old observation',function()
 local s=setup();observe(s);s.enemy.x=5000;s.clock=559.1;assert(s:decide().canStart)
 s.enemy.x=100;s.clock=560;observe(s);s:hide();s.clock=562.1;assert(not s:decide().canStart)
end)
test('actual lane danger observation qualifies admission even before TP selection runs',function()
 local s=setup();assert(s.j.GetVisibleThreatBudget(s.bot,3).unsafe)
 s:hide();s.clock=559.1;assert(not s:decide().canStart)
end)
test('a source now visibly dead is positive clearance without extra waiting',function()
 local s=setup();observe(s);s.enemy.dead=true;s.clock=559.1;assert(s:decide().canStart)
end)
test('a later different attacker cannot overwrite an earlier unseen hazard',function()
 local s=setup();observe(s);s:hide();s.clock=559.1
 local other=s.unit(200);other.damage=83;other.mana=0;s.nearby={s.enemy,other}
 assert(s.j.GetVisibleThreatBudget(s.bot,3).unsafe)
 other.x=5000;s.clock=559.2;assert(not s:decide().canStart)
 s.clock=562;assert(s:decide().canStart)
end)
test('separately observed sources expire at their own times',function()
 local s=setup();observe(s);s:hide();s.clock=560
 local other=s.unit(200);other.damage=83;other.mana=0;s.nearby={s.enemy,other}
 assert(s.j.GetVisibleThreatBudget(s.bot,3).unsafe);other.visible=false
 s.clock=562;assert(not s:decide().canStart)
 s.clock=563;assert(s:decide().canStart)
end)
test('nonhero danger ending does not manufacture a hero clearance delay',function()
 local s=setup();s.nearby={};local c=s.unit(100);c.hero=false;c.damage=83;c.range=150;c.target=s.bot
 s.bot.GetNearbyCreeps=function()return{c}end;observe(s)
 s.bot.GetNearbyCreeps=function()return{}end;s.clock=559.1;assert(s:decide().canStart)
end)
test('death clears old admission history before a later resurrection',function()
 local s=setup();observe(s);s.bot.IsAlive=function()return false end;assert(not s:decide().canStart)
 s.bot.IsAlive=function()return true end;s:hide();assert(s:decide().canStart)
end)
test('the ordinary death observer also clears retained admission state',function()
 local s=setup();observe(s);s.bot.IsAlive=function()return false end;s.j.GetVisibleThreatBudget(s.bot,3)
 s.bot.IsAlive=function()return true end;s:hide();assert(s:decide().canStart)
end)
test('a reset game clock cannot keep danger from the future',function()
 local s=setup();observe(s);s:hide();s.clock=-60;assert(s:decide().canStart)
end)
test('the read-only decision cannot emit actions or change targets',function()
 local s=setup();s.bot.SetTarget=function()error('target mutation')end
 local n=#s.actions;observe(s);s:hide();s.clock=559.1;s:decide();assert(#s.actions==n)
end)
test('the real item writer cannot bypass the pending clear interval',function()
 local s=setup();observe(s);s:hide();s.clock=559.567;local x=writer(s);local calls=0
 s.bot.Action_UseAbilityOnLocation=function()calls=calls+1 end
 assert(x.SetUseItem(s.item,{x=-6000,y=-6000},'ground')==false and calls==0)
end)
test('the same item writer admits a safe TP after the finite interval',function()
 local s=setup();observe(s);s:hide();s.clock=562;local x=writer(s);local calls=0
 s.bot.Action_UseAbilityOnLocation=function()calls=calls+1 end
 assert(x.SetUseItem(s.item,{x=-6000,y=-6000},'ground')~=false and calls==1)
end)
for _,e in ipairs(errors)do io.stderr:write(e..'\n')end
print('TP observation continuity: '..passed..' passed, '..#errors..' failed')
assert(#errors==0)
