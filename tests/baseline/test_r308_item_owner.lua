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

-- Do not use s:item here. It installs a fake desire, masking missing handlers.
local function mek(hero)
 local s=setup(hero or 'warlock')
 local item=s.ability('item_mekansm')
 item.castable=true
 item.special={heal_radius=1200,heal_amount=250,AbilityManaCost=100}
 function item:IsFullyCastable()return self.castable and s.bot:GetMana()>=self:GetManaCost()end
 s.slots[1]=item;s.mek=item;s.bot.mana=500;s.bot.team=2;s.bot.hp=1160;s.bot.maxhp=1160
 s.allies={s.bot};s.bot.recent=false
 function s:hurt(range,hp,maxhp)
  local u=self.unit(range);u.team=2;u.hp=hp;u.maxhp=maxhp;u.recent=true
  self.allies[#self.allies+1]=u;return u
 end
 function s:check(want)
  self.commands={};self:tick()
  if not want then assert(#self.commands==0,'unexpected command');return end
  assert(#self.commands==1 and self.commands[1][1]=='none' and self.commands[1][2]==want,
   'expected one untargeted '..want)
 end
 return s
end

-- Nearby frame values. Reproduce eligibility, not the outcome of the fight.
test('R503 20:27.93 two allies hurt before enemy area control',function()
 local s=mek();s.bot.hp=967;s.bot.mana=632
 s:hurt(245,946,1430);s:hurt(237,505,1180);s:check('item_mekansm')
end)
test('R504 16:48.33 three allies hurt after our initiation',function()
 local s=mek();s.bot.hp=1053;s.bot.maxhp=1120;s.bot.mana=226
 s:hurt(834,1291,1810);s:hurt(809,448,1490);s:hurt(630,545,1180)
 s:check('item_mekansm')
end)
test('R505 control at 20:41.80 ends before the 20:42.80 heal window',function()
 local s=mek();s.slots[0]=s.mek;s.slots[1]=nil
 s.bot.hp=1040;s.bot.maxhp=1260;s.bot.mana=395
 local k=s:hurt(319,433,1490);local y=s:hurt(326,535,1220)
 s.bot.IsStunned=function()return true end;s:check(nil)
 -- Stun removed at 20:41.933, same item in active slot zero.
 s.bot.IsStunned=function()return false end
 s.bot.hp=964;s.bot.mana=401;k.x=648;k.hp=293;y.x=429;y.hp=371
 s:check('item_mekansm')
end)
test('either support has one Lua writer and does not repeat during cooldown',function()
 for _,hero in ipairs({'shadow_shaman','warlock'})do
  local s=mek(hero);s:hurt(1200,300,1000);s:check('item_mekansm')
  s.mek.castable=false;s:check(nil)
 end
end)
test('group heal is independent of enumeration order',function()
 local s=mek();s:hurt(300,750,1000).recent=false;s:hurt(500,700,1000)
 s:check('item_mekansm');s.allies[2],s.allies[3]=s.allies[3],s.allies[2];s:check('item_mekansm')
end)
test('count the bearer once with or without self in nearby list',function()
 local s=mek();s.bot.hp=750;s.bot.recent=true;s:check(nil)
 s.allies={};s:check(nil);s:hurt(550,720,1000);s:check('item_mekansm')
end)
test('urgent solo tower damage and enough missing HP',function()
 local s=mek();s.bot.hp=300;s.bot.towerAge=1;s:check('item_mekansm')
 s.bot.towerAge=4;s:check(nil)
end)
test('no overheal, no quiet use and no walking after stale targets',function()
 local s=mek();local a=s:hurt(500,751,1000);local b=s:hurt(200,750,1000);s:check(nil)
 a.hp=300;a.recent=false;b.recent=false;s:check(nil)
 a.x=1201;a.recent=true;s:check(nil);a.x=1199;s:check('item_mekansm')
end)
test('read the actual item specials and reject absent parameters',function()
 local s=mek();s:hurt(530,230,600);s.mek.special.heal_radius=500;s:check(nil)
 s.mek.special.heal_radius=600;s.mek.special.heal_amount=400;s:check(nil)
 s.mek.special.heal_amount=250;s:check('item_mekansm');s.mek.special={};s:check(nil)
end)
test('cannot benefit from a second Mek, ice blast or forced death',function()
 for _,mod in ipairs({'modifier_item_mekansm_noheal','modifier_ice_blast','modifier_skeleton_king_reincarnation_scepter_active'})do
  local s=mek();local a=s:hurt(500,230,1000);a.modifiers={[mod]=true};s:check(nil)
  a.modifiers={};s:check('item_mekansm')
 end
end)
test('ignore invalid allies, illusions, invulnerable and opposing units',function()
 local s=mek();local a=s:hurt(100,150,1000)
 a.dead=true;s:check(nil);a.dead=false;a.illusion=true;s:check(nil)
 a.illusion=false;a.team=3;s:check(nil);a.team=2;a.IsInvulnerable=function()return true end;s:check(nil)
end)
test('protect channel, skill queue, cast phase, disabled state and stash',function()
 local s=mek();s:hurt(120,120,1000);s.channel=true;s:check(nil);s.channel=false;s.queued=1;s:check(nil)
 s.queued=0
 for _,k in ipairs({'IsUsingAbility','IsCastingAbility','IsMuted','IsHexed','IsStunned'})do
  s.bot[k]=function()return true end;s:check(nil);s.bot[k]=function()return false end
 end
 s.bot.mana=99;s:check(nil);s.bot.mana=100;s:check('item_mekansm')
 s.slots[6]=s.mek;s.slots[1]=nil;s:check(nil)
end)
test('nonurgent group activation preserves an attack windup',function()
 local s=mek();s:hurt(500,700,1000);s:hurt(1000,650,1000)
 s.j.IsAttacking=function()return true end;s:check(nil)
 s.j.IsAttacking=function()return false end;s:check('item_mekansm')
end)
test('priority and fallthrough stay in the existing item loop',function()
 local s=mek();s:hurt(120,120,1000);s:item('item_magic_wand',4,s.bot,'none')
 s:check('item_magic_wand');s.slots[4]=nil;s:check('item_mekansm')
 s:item('item_magic_stick',0,s.bot,'none');s.mek.castable=false;s:check('item_magic_stick')
end)
test('native item owner does not gain a second path',function()
 local s=mek();s:hurt(70,112,1110)
 if s.x.ConsiderItemDesire.item_mekansm then
  replaceUp(s.x.ConsiderItemDesire.item_mekansm,'bDeafaultItemHero',true)
 end
 s:check(nil)
end)
test('upgrading to Greaves keeps its existing self-heal',function()
 local s=mek();s.slots[1]=s.ability('item_guardian_greaves')
 s.slots[1].castable=true;s.bot.hp=275;s:check('item_guardian_greaves')
end)
test('a queued hero spell wins even at low health',function()
 local s=mek();s:hurt(80,135,1180)
 s.module.SkillsComplement=function()s.queued=1 end
 s:check(nil);assert(s.queued==1)
end)

for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('R308 support item ownership: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'R308 support item ownership regression')
