-- Real top-level item hooks and real common item loop, not only SetUseItem.
-- The engine's native scheduling itself remains a live verification requirement.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local function up(fn,key)
 for i=1,80 do local k,v=debug.getupvalue(fn,i);if not k then break end;if k==key then return v end end
 error('missing real upvalue '..key)
end
local function replaceUp(fn,key,value)
 for i=1,80 do local k=debug.getupvalue(fn,i);if not k then break end;if k==key then debug.setupvalue(fn,i,value);return end end
 error('missing real top-level upvalue '..key)
end
local function setup(hero)
 local s=fixture(hero);s.clock=295;s.bot.hp=760;s.bot.maxhp=800;s.commands={};s.slots={}
 for _,method in ipairs({'IsMuted','IsHexed','IsStunned','IsUsingAbility','IsCastingAbility'})do
  s.bot[method]=function()return false end
 end
 s.bot.NumQueuedActions=function()return s.queued or 0 end
 s.bot.IsChanneling=function()return s.channel==true end
 s.bot.GetItemInSlot=function(_,slot)return s.slots[slot]end
 s.bot.Action_UseAbility=function(_,item)s.commands[#s.commands+1]={'none',item:GetName()}end
 s.bot.Action_UseAbilityOnEntity=function(_,item,target)s.commands[#s.commands+1]={'unit',item:GetName(),target}end
 s.bot.Action_UseAbilityOnLocation=function(_,item,target)s.commands[#s.commands+1]={'ground',item:GetName(),target}end
 s.module.SkillsComplement=function()end -- Isolate items; hero spell selection is unchanged by this migration.
 s:loadGeneric();s.itemLoop=up(s.env.BuybackUsageThink,'ItemUsageComplement');s.x=up(s.itemLoop,'X')
 replaceUp(s.env.BuybackUsageThink,'BuybackUsageComplement',function()end)
 replaceUp(s.env.BuybackUsageThink,'UseGlyph',function()end)
 s.x.SetStashItemTimeUpdate=function()end;s.x.WillBreakInvisible=function()return false end
 s.x.IsItemInStash=function()return false end
 function s:item(name,slot,target,cast)
  local item=self.ability(name);item.IsFullyCastable=function()return true end;self.slots[slot]=item
  -- Motive is an explicit input. Actual top-level dispatch and final safety guard stay real.
  self.x.ConsiderItemDesire[name]=function()return .8,target,cast end;return item
 end
 function s:tick()
  assert(type(self.env.ItemUsageThink)=='function','native item hook still left open for '..hero)
  self.env.ItemUsageThink();self.env.BuybackUsageThink()
 end
 return s
end
local function each(fn)for _,hero in ipairs({'shadow_shaman','warlock'})do fn(setup(hero),hero)end end
local function hex(s)
 local e=s.unit(400);e.damage=0;e.mana=1000;e.abilities={[0]=s.ability('shadow_shaman_voodoo')};s.nearby={e}
end

test('both public hooks yield one safe TP writer command for each support',function()
 each(function(s)
  s:item('item_tpscroll',15,{x=-6000,y=-6000},'ground');s:tick()
  assert(#s.commands==1 and s.commands[1][2]=='item_tpscroll')
 end)
end)
test('zero-damage control cannot be bypassed by a second native item hook',function()
 each(function(s)
  hex(s);s:item('item_tpscroll',15,{x=-6000,y=-6000},'ground');s:tick();assert(#s.commands==0)
 end)
end)
test('the actual TP motive selection also rejects control in the shared loop',function()
 each(function(s)
  hex(s);local a=s.ability('item_tpscroll');a.IsFullyCastable=function()return true end;s.slots[15]=a
  s:tick();assert(#s.commands==0)
 end)
end)
test('unknown active damage cannot receive a support flask through another hook',function()
 each(function(s)
  s.bot.hp=100;s.bot.modifiers={modifier_sniper_shrapnel_slow=true}
  s:item('item_flask',5,s.bot,'unit');s:tick();assert(#s.commands==0)
 end)
end)
test('healthy stationary recovery still uses one support flask through the real loop',function()
 each(function(s)
  s.bot.hp=100;s:item('item_flask',5,s.bot,'unit');s:tick()
  assert(#s.commands==1 and s.commands[1][2]=='item_flask' and s.commands[1][3]==s.bot)
 end)
end)
test('a support can still heal an eligible ally through the shared writer',function()
 each(function(s)
  local ally=s.unit(0);ally.team=2;ally.hp=100;s.allies={s.bot,ally}
  s:item('item_flask',5,ally,'unit');s:tick();assert(#s.commands==1 and s.commands[1][3]==ally)
 end)
end)
test('denied recovery leaves the next usable wand available in the same loop',function()
 each(function(s)
  s.bot.hp=100;s.bot.modifiers={modifier_sniper_shrapnel_slow=true}
  s:item('item_flask',5,s.bot,'unit');s:item('item_magic_wand',4,s.bot,'none');s:tick()
  assert(#s.commands==1 and s.commands[1][2]=='item_magic_wand')
 end)
end)
test('a selected finite-life TP cannot bypass the final support writer check',function()
 each(function(s)
  s.bot.modifiers={modifier_skeleton_king_reincarnation_scepter_active=true}
  s.bot.modifierDurations={modifier_skeleton_king_reincarnation_scepter_active=2.5}
  s:item('item_tpscroll',15,{x=-6000,y=-6000},'ground');s:tick();assert(#s.commands==0)
 end)
end)
test('an ongoing channel survives both item hooks with no replacement command',function()
 each(function(s)
  s.channel=true;s.bot.modifiers={modifier_teleporting=true};s.bot.modifierDurations={modifier_teleporting=1}
  s:item('item_tpscroll',15,{x=-6000,y=-6000},'ground');s:tick();assert(#s.commands==0)
 end)
end)
test('already queued work is not cleared or replaced by item migration',function()
 each(function(s)
  s.queued=1;s:item('item_magic_wand',4,s.bot,'none');s:tick();assert(#s.commands==0 and not s.cleared)
 end)
end)
test('depleted inventory produces no action through either support hook',function()
 each(function(s)s:tick();assert(#s.commands==0)end)
end)
test('denied recovery does not hide an allied glimmer or force-staff action',function()
 for _,item in ipairs({'item_glimmer_cape','item_force_staff'})do
  each(function(s)
   local ally=s.unit(0);ally.team=2;ally.hp=100;s.allies={s.bot,ally}
   s.bot.modifiers={modifier_sniper_shrapnel_slow=true}
   s:item('item_flask',5,s.bot,'unit');s:item(item,4,ally,'unit');s:tick()
   assert(#s.commands==1 and s.commands[1][2]==item and s.commands[1][3]==ally)
  end)
 end
end)
test('the existing arcane-boots item action retains its single top-level writer',function()
 each(function(s)
  s:item('item_arcane_boots',4,s.bot,'none');s:tick()
  assert(#s.commands==1 and s.commands[1][2]=='item_arcane_boots')
 end)
end)
test('the three existing core owners retain their one-writer behavior',function()
 for _,hero in ipairs({'sniper','dragon_knight','skeleton_king'})do
  local s=setup(hero);s:item('item_tpscroll',15,{x=-6000,y=-6000},'ground');s:tick();assert(#s.commands==1)
 end
end)

for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('R308 support item ownership: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'R308 support item ownership regression')
