local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,why=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why)end end
local function up(fn,name,value)for i=1,100 do local k,v=debug.getupvalue(fn,i);if k==name then if value then debug.setupvalue(fn,i,value)end;return v end;if not k then break end end;error('missing actual upvalue '..name)end
local function setup()
 local s=fixture('shadow_shaman');s.clock=227.667;s.mode=1;s.queued=0;s.bot.hp=409;s.bot.maxhp=760;s.bot.level=4
 s.bot.GetPlayerID=function()return 3 end;s.bot.GetTarget=function()return nil end;s.bot.GetAttackTarget=function()return s.windup and s.ally or nil end
 s.bot.GetAssignedLane=function()return 3 end;s.allyLane=3; s.bot.GetActiveMode=function()return s.mode end;s.bot.NumQueuedActions=function()return s.queued end
 s.bot.IsMuted=function()return false end;s.bot.IsHexed=function()return false end;s.bot.IsStunned=function()return false end
 s.bot.GetAnimActivity=function()return s.windup and 1503 or 1500 end;s.bot.GetAnimCycle=function()return .1 end
 s.bot.GetAttackPoint=function()return .3 end;s.bot.DistanceFromFountain=function()return 6000 end
 s.botItems={};s.allyItems={};s.ally=s.unit(151);s.ally.name='npc_dota_hero_skeleton_king';s.ally.team=2;s.ally.hp=535;s.ally.maxhp=880
 s.ally.GetAssignedLane=function()return s.allyLane end;s.ally.GetPlayerID=function()return 2 end;s.ally.GetItemInSlot=function(_,slot)return s.allyItems[slot]end
 s.ally.FindItemSlot=function(_,name)for slot=0,16 do local item=s.allyItems[slot];if item and item:GetName()==name then return slot end end;return -1 end
 s.allies={s.bot,s.ally};s.bot.GetItemInSlot=function(_,slot)return s.botItems[slot]end
 s.bot.GetNearbyTrees=function()return{}end
 s.env.LANE_TOP=1;s.env.LANE_BOT=3;s.env.BOT_MODE_LANING=1;s.env.BOT_MODE_ATTACK=2;s.env.BOT_MODE_RETREAT=4
 s.env.ACTIVITY_ATTACK=1503;s.env.ACTIVITY_ATTACK2=1504
 s.j.Role.fLastGiveTangoTime=-90;s.j.Item.GetEmptyInventoryAmount=function(u)local n=0;for i=0,8 do if not u:GetItemInSlot(i)then n=n+1 end end;return n end
 s.j.Item.GetItemCount=function(u,name)local n=0;for i=0,16 do local a=u:GetItemInSlot(i);if a and a:GetName()==name then n=n+1 end end;return n end
 function s:makeItem(name,charges)
  local a=self.ability(name);a.castable=true;a.GetCurrentCharges=function()return charges or 0 end
  a.IsNull=function()return false end
  a.IsFullyCastable=function(self)return self.castable and (not self.readyAt or s.clock>=self.readyAt)end
  a.GetCastRange=function()return 165 end
  a.GetItemSlotType=function()return 0 end
  return a
 end
 s.item=s:makeItem('item_tango',2);s.botItems[0]=s.item
 for i=0,5 do s.allyItems[i]=s:makeItem(i<2 and'item_branches'or'item_gauntlets',0)end
 s.allyItems[9]=s:makeItem('item_tango',3)
 s.bot.Action_UseAbilityOnEntity=function(_,item,ally)s.actions[#s.actions+1]={'unit',item:GetName(),ally}end
 s.bot.ActionImmediate_SwapItems=function(_,a,b)local x=s.botItems[a];s.botItems[a]=s.botItems[b];s.botItems[b]=x
  if a<6 and b>=6 and s.botItems[a]then s.botItems[a].readyAt=s.clock+6 end
  s.actions[#s.actions+1]={'swap',a,b}end
 s.module.SkillsComplement=function()end;s:loadGeneric();s.x=up(up(s.env.BuybackUsageThink,'ItemUsageComplement'),'X')
 up(s.env.BuybackUsageThink,'BuybackUsageComplement',function()end);up(s.env.BuybackUsageThink,'UseGlyph',function()end)
 s.realStashUpdate=s.x.SetStashItemTimeUpdate;s.realStashCheck=s.x.IsItemInStash
 s.x.SetStashItemTimeUpdate=function()end;s.x.IsItemInStash=function()return false end
 function s:consider()return self.x.ConsiderItemDesire.item_tango(self.item)end
 function s:submit(target)return self.x.SetUseItem(self.item,target or self.ally,'unit','分享队友吃树')end
 function s:receive()
  self.bot.name='npc_dota_hero_skeleton_king';self.bot.hp=500;self.bot.maxhp=900;self.botItems={}
  for i=0,5 do self.botItems[i]=self:makeItem(i==0 and'item_branches'or'item_gauntlets',0)end
  self.gift=self:makeItem('item_tango_single',1);self.botItems[6]=self.gift;self.allies={self.bot}
  self.bot.GetNearbyTrees=function()return{1}end;self.env.GetTreeLocation=function()return{x=50,y=0}end
  self.env.IsLocationVisible=function()return true end;self.env.IsLocationPassable=function()return true end
  self.bot.Action_UseAbilityOnTree=function(_,item,tree)self.actions[#self.actions+1]={'tree',item:GetName(),tree}end
 end
 return s
end

test('R350 pending stash stock and three backpack spaces do not forbid a close useful share',function()
 local s=setup();local d,t,kind=s:consider();assert(d>0 and t==s.ally and kind=='unit','real pending-stock recipient rejected')
end)
test('a genuinely empty main slot remains available even if backpack gear leaves only one total space',function()
 local s=setup();s.allyItems[9]=nil;s.allyItems[5]=nil;for i=6,8 do s.allyItems[i]=s:makeItem('item_branches')end
 assert(s:consider()>0)
end)
test('proposal does not consume the share cooldown',function()local s=setup();s.allyItems={};s:consider();assert(s.j.Role.fLastGiveTangoTime==-90)end)
test('a submitted useful close share consumes the original cooldown',function()local s=setup();assert(s:submit()~=false);assert(#s.actions==1 and s.j.Role.fLastGiveTangoTime==s.clock)end)
test('late full inventory refuses before action and cooldown',function()
 local s=setup();for i=0,8 do s.allyItems[i]=s:makeItem('item_branches')end
 assert(s:submit()==false and #s.actions==0 and s.j.Role.fLastGiveTangoTime==-90)
end)
test('late recipient recovery refuses without consuming the share',function()local s=setup();s.ally.hp=880;assert(s:submit()==false and #s.actions==0)end)
test('a carried Tango blocks another gift while stash Tango does not',function()local s=setup();s.allyItems[6]=s:makeItem('item_tango',1);assert(s:consider()==0)end)
test('a carried shared Tango blocks another gift',function()local s=setup();s.allyItems[6]=s:makeItem('item_tango_single',1);assert(s:consider()==0)end)
test('ongoing recovery is not stocked with a redundant expiring gift',function()local s=setup();s.ally.modifiers={modifier_flask_healing=true};assert(s:consider()==0)end)
test('no distant share acquires a movement order',function()local s=setup();s.ally.x=500;assert(s:consider()==0 and #s.actions==0)end)
test('a candidate leaving actual cast range before submit is released',function()local s=setup();s.ally.x=170;assert(s:submit()==false and #s.actions==0)end)
test('a real donor windup is protected by sharing',function()local s=setup();s.windup=true;assert(s:consider()==0 and s:submit()==false and #s.actions==0)end)
test('queued donor work cannot be replaced with sharing',function()local s=setup();s.queued=1;assert(s:submit()==false and #s.actions==0)end)
test('an injured donor keeps the last full-strength Tango',function()local s=setup();s.item=s:makeItem('item_tango',1);s.botItems[0]=s.item;assert(s:consider()==0)end)
test('a healthy donor may share its final charge',function()local s=setup();s.bot.hp=s.bot.maxhp;s.item=s:makeItem('item_tango',1);s.botItems[0]=s.item;assert(s:consider()>0)end)
test('a same-player copied own body is not a recipient',function()local s=setup();s.ally.GetPlayerID=function()return 3 end;assert(s:consider()==0)end)
test('dead and illusion recipients are rejected',function()for _,why in ipairs({'dead','illusion'})do local s=setup();s.ally[why]=true;assert(s:consider()==0)end end)
test('full-strength pending supply does not create a second purchase or courier writer',function()local s=setup();s:consider();assert(#s.actions==0)end)
test('R364 an otherwise edible gift does not displace an equipped branch',function()
 local s=setup();s:receive();s.env.ItemUsageThink();s.env.BuybackUsageThink()
 assert(#s.actions==0 and s.botItems[6]==s.gift and s.botItems[0]:GetName()=='item_branches')
end)
test('an empty main slot receives a backpack gift without hiding equipment',function()
 local s=setup();s:receive();s.botItems[2]=nil;s.env.BuybackUsageThink();assert(s.botItems[2]==s.gift)
end)
test('promotion preserves an already started tail attack',function()local s=setup();s:receive();s.botItems[2]=nil;s.windup=true;s.env.BuybackUsageThink();assert(not s.actions[1])end)
test('promotion preserves queued spell work',function()local s=setup();s:receive();s.botItems[2]=nil;s.queued=1;s.env.BuybackUsageThink();assert(not s.actions[1])end)
test('without a branch or free main slot no combat equipment is displaced',function()
 local s=setup();s:receive();s.botItems[0]=s:makeItem('item_magic_stick');s.env.BuybackUsageThink();assert(not s.actions[1])
end)
test('a later free slot needs no displaced branch restoration',function()
 local s=setup();s:receive();local branch=s.botItems[0];s.env.BuybackUsageThink()
 s.botItems[2]=nil;s.clock=s.clock+2;s.env.BuybackUsageThink()
 assert(#s.actions==1 and s.botItems[2]==s.gift and s.botItems[0]==branch)
 s.botItems[2]=nil;s.env.BuybackUsageThink();assert(#s.actions==1)
end)
test('the actual backpack cooldown is respected before eating the gift',function()
 local s=setup();s:receive();s.botItems[0]=nil;s.env.BuybackUsageThink();assert(s.botItems[0]==s.gift)
 s.actions={};s.env.BuybackUsageThink();assert(#s.actions==0,'used during backpack cooldown')
 s.clock=s.clock+6.1;s.env.BuybackUsageThink();assert(s.actions[1]and s.actions[1][1]=='tree','ready gift was not eaten')
end)
test('late missing donor charges cannot reserve the cooldown',function()
 local s=setup();s.item.GetCurrentCharges=function()return 0 end
 assert(s:submit()==false and #s.actions==0 and s.j.Role.fLastGiveTangoTime==-90)
end)
test('the same donor cannot spam a second share during the original forty seconds',function()
 local s=setup();s:submit();s.actions={};s.clock=s.clock+1;assert(s:consider()==0 and s:submit()==false and #s.actions==0)
end)
test('hidden recipient statistics are not queried',function()
 local s=setup();s.ally.visible=false
 for _,name in ipairs({'GetHealth','GetMaxHealth','GetPlayerID','GetUnitName','GetItemInSlot'})do s.ally[name]=function()error('hidden recipient '..name)end end
 assert(s:consider()==0 and s:submit()==false)
end)
test('full main inventory without a branch remains ineligible for the delayed route',function()
 local s=setup();for i=0,5 do s.allyItems[i]=s:makeItem('item_magic_stick')end;assert(s:consider()==0)
end)
test('fountain and active recovery preserve the stored received gift',function()
 for _,mod in ipairs({'modifier_flask_healing','modifier_tango_heal'})do local s=setup();s:receive();s.botItems[2]=nil;s.bot.modifiers={[mod]=true};s.env.BuybackUsageThink();assert(#s.actions==0)end
end)
test('a replaced backpack slot cannot displace fresh combat equipment on cleanup',function()
 local s=setup();s:receive();s.botItems[0]=nil;s.env.BuybackUsageThink();s.botItems[0]=nil;s.botItems[6]=s:makeItem('item_magic_stick');s.actions={};s.env.BuybackUsageThink()
 assert(#s.actions==0 and s.botItems[6]:GetName()=='item_magic_stick')
end)
test('the expiring gift can still be readied after crossing ten minutes',function()
 local s=setup();s:receive();s.botItems[0]=nil;s.clock=600.1;s.env.BuybackUsageThink();assert(s.botItems[0]==s.gift)
end)
test('a Tempest Double does not share or rearrange copied consumables',function()
 local s=setup();s.bot.modifiers={modifier_arc_warden_tempest_double=true};assert(s:consider()==0)
 s:receive();s.botItems[0]=nil;s.env.BuybackUsageThink();assert(#s.actions==0)
end)
test('a current ability phase prevents late sharing',function()local s=setup();s.bot.casting=true;assert(s:submit()==false and #s.actions==0)end)
test('a ready original healing item takes priority over preparing a backpack gift',function()
 local s=setup();s:receive();s.botItems[2]=nil;s.botItems[5]=s:makeItem('item_magic_stick',2)
 s.x.ConsiderItemDesire.item_magic_stick=function()return .8,s.bot,'none','ready-healing'end
 s.bot.Action_UseAbility=function(_,item)s.actions[#s.actions+1]={'heal',item:GetName()}end
 s.env.BuybackUsageThink();assert(s.actions[1]and s.actions[1][1]=='heal'and s.botItems[6]==s.gift,'inventory preparation stole a ready item action')
end)
test('another inventory owner undoing the promotion does not create a per-frame swap loop',function()
 local s=setup();s:receive();s.botItems[0]=nil;s.env.BuybackUsageThink();assert(s.botItems[0]==s.gift)
 s.botItems[0],s.botItems[6]=s.botItems[6],s.botItems[0];s.actions={}
 s.env.BuybackUsageThink();s.env.BuybackUsageThink();assert(#s.actions==0,'fought the observed inventory state')
end)
test('a reversed empty-slot promotion also does not loop',function()
 local s=setup();s:receive();s.botItems[2]=nil;s.env.BuybackUsageThink();assert(s.botItems[2]==s.gift)
 s.botItems[2],s.botItems[6]=nil,s.gift;s.actions={};s.env.BuybackUsageThink();s.env.BuybackUsageThink()
 assert(#s.actions==0)
end)

test('R351 a refused Salve cannot block preparation in an actual open slot',function()
 local s=setup();s:receive();s.botItems[0]=nil;s.botItems[1]=s:makeItem('item_flask',1);s.nearby={s.unit(650)}
 assert(s.x.ConsiderItemDesire.item_flask(s.botItems[1])==0,'fixture did not reproduce the real Salve refusal')
 s.env.BuybackUsageThink()
 assert(s.botItems[0]==s.gift and s.botItems[1]:GetName()=='item_flask','held but unusable Salve stranded the expiring gift')
end)

test('R352 submitted withdrawal owns the action ahead of nonurgent sharing',function()
 local s=setup();s.clock=506.5;s.mode=16;s.bot.hp=388;s.ally.hp=217;s.ally.maxhp=1010
 s.bot.publicLaneRetreat={started=505.467,deadline=508.313,completed=false,destination={x=3245,y=-6344}}
 assert(s:consider()==0,'sharing competed with the actual submitted withdrawal')
 assert(s:submit()==false and #s.actions==0 and s.j.Role.fLastGiveTangoTime==-90)
end)

test('a withdrawal acquired after the proposal vetoes the late share submission',function()
 local s=setup();assert(s:consider()>0)
 s.bot.publicLaneRetreat={started=s.clock,deadline=s.clock+2,completed=false}
 assert(s:submit()==false and #s.actions==0 and s.j.Role.fLastGiveTangoTime==-90)
end)

test('an expired withdrawal cannot hold a new ordinary share',function()
 local s=setup();s.bot.publicLaneRetreat={started=s.clock-4,deadline=s.clock-1,completed=false,destination={x=600,y=0}}
 assert(s:consider()>0 and s:submit()~=false and #s.actions==1)
end)

test('a completed withdrawal releases ordinary sharing',function()
 local s=setup();s.bot.publicLaneRetreat={started=s.clock-1,deadline=s.clock+1,completed=true}
 assert(s:consider()>0)
end)

test('a stale safety decision cannot reject an ordinary current share',function()
 local s=setup();s.bot.publicLaneThreat={at=s.clock-.1,risk={disengage=true,laneExit={}}}
 assert(s:consider()>0)
end)

test('the current emergency retreat decision takes priority before its movement is submitted',function()
 local s=setup();s.bot.publicLaneThreat={at=s.clock,risk={disengage=true}}
 assert(s:consider()==0 and s:submit()==false and #s.actions==0)
end)

test('the current selected short withdrawal takes priority before its movement is submitted',function()
 local s=setup();s.bot.publicLaneThreat={at=s.clock,risk={disengage=false,laneExit={reason='trade-survival-reserve'}}}
 assert(s:consider()==0 and s:submit()==false and #s.actions==0)
end)

test('ordinary walking without an owned withdrawal remains eligible for useful sharing',function()
 local s=setup();s.mode=16;s.bot.GetCurrentActionType=function()return 2 end
 s.bot.publicLaneThreat={at=s.clock,risk={disengage=false}}
 assert(s:consider()>0 and s:submit()~=false and #s.actions==1)
end)


test('newly evaluated withdrawal before the next leg blocks a gift',function()
 local s=setup()
 s.j.ShouldDisengageLane=function()return false,{laneExit={reason='lane-reentry-unsafe'}}end
 assert(s:consider()==0 and s:submit()==false and #s.actions==0)
end)

-- R362: the spare branch occupied the next free main slot. A second
-- spare branch in the stash is not an immediate inventory competitor.
local function crowded()
 local s=setup();s.clock=199.567;s.bot.hp=390;s.bot.maxhp=740
 s.ally.hp=533;s.ally.maxhp=860;s.allyItems={}
 for n,name in ipairs({'branches','flask','quelling_blade','magic_stick','gauntlets','circlet'})do
  s.allyItems[n-1]=s:makeItem('item_'..name,name=='flask' and 1 or 0)
 end
 s.allyItems[7]=s:makeItem('item_branches')
 return s
end
test('R362 full hand with another branch in backpack preserves the gift',function()
 local s=crowded()
 assert(s:consider()==0)
 assert(s:submit()==false and #s.actions==0 and s.j.Role.fLastGiveTangoTime==-90)
end)
test('late competition between selection and submission does not spend a charge',function()
 local s=crowded();s.allyItems[7]=nil;assert(s:consider()>0)
 s.allyItems[8]=s:makeItem('item_branches')
 assert(s:submit()==false and #s.actions==0 and s.j.Role.fLastGiveTangoTime==-90)
end)
test('a newly free main slot permits the normal handoff immediately',function()
 local s=crowded();assert(s:consider()==0);s.clock=200;s.allyItems[5]=nil
 assert(s:consider()>0 and s:submit()~=false and #s.actions==1)
end)
test('a filled opening still defers until the competing branch is gone',function()
 local s=crowded()
 for i=1,4 do s.clock=s.clock+.1;assert(s:consider()==0 and s:submit()==false)end
 s.allyItems[9],s.allyItems[7]=s.allyItems[7],nil
 assert(s:consider()>0 and s:submit()~=false and #s.actions==1)
end)
test('unrelated backpack contents are not treated as spare branches',function()
 local s=crowded();s.allyItems[7]=s:makeItem('item_clarity',1)
 assert(s:consider()>0)
end)
test('existing R355 R356 full hand and empty backpack are still eligible',function()
 local s=crowded();s.allyItems[7]=nil
 assert(s:consider()>0 and s:submit()~=false and #s.actions==1)
end)
test('a branch cannot consume the last healing charge of the hurt donor',function()
 local s=crowded();s.allyItems[5]=nil;s.item=s:makeItem('item_tango',1)
 assert(s:consider()==0 and s:submit()==false and #s.actions==0)
end)

-- Every full-hand case is provisional. Donor selection and final submission
-- must agree, but a later natural opening can still make a gift useful.
local function offer()
 local s=setup();s.clock=333.933;s.bot.hp=427;s.bot.maxhp=800
 s.ally.hp=341;s.ally.maxhp=880;s.allyItems={}
 for i,name in ipairs({'gauntlets','branches','quelling_blade','magic_stick','branches','circlet'})do
  s.allyItems[i-1]=s:makeItem('item_'..name)
 end
 s.bot.GetNearbyTrees=function()return{1}end;s.env.GetTreeLocation=function()return{x=90,y=0}end
 s.env.IsLocationVisible=function()return true end;s.env.IsLocationPassable=function()return true end
 return s
end
test('R364 a healing donor still short of its own normal recovery line keeps the charge',function()
 local s=offer();s.bot.modifiers={modifier_tango_heal=true};s.nearby={s.unit(656)}
 assert(s.x.ConsiderItemDesire.item_tango_single(s.item)==0,'active Tango must not be refreshed')
 assert(s:consider()==0 and s:submit()==false and #s.actions==0 and s.j.Role.fLastGiveTangoTime==-90)
end)
test('an actual self-use opportunity wins over an uncertain backpack handoff',function()
 local s=offer();local d,id,kind=s:consider()
 assert(d>0 and id==1 and kind=='tree' and s:submit()==false and #s.actions==0)
end)
test('a donor without an eligible tree has no immediate self-use priority',function()
 local s=offer();s.env.IsLocationVisible=function()return false end
 local d,a,k=s:consider();assert(d>0 and a==s.ally and k=='unit'and s:submit()~=false)
end)
test('a feasible proactive Tango is also protected by the original selector',function()
 local s=offer();s.mode=2;s.bot.hp=700;s.bot.recent=true
 local d,id,k=s:consider();assert(d>0 and id==1 and k=='tree' and s:submit()==false)
end)
test('the donor recovers past the normal threshold while a delayed gift is pending',function()
 for _,name in ipairs({'modifier_tango_heal','modifier_flask_healing'})do
  local s=offer();s.bot.modifiers={[name]=true};s.bot.hp=599
  assert(s:consider()==0 and s:submit()==false)
  s.bot.hp=600;assert(s:consider()>0 and s:submit()~=false)
 end
end)
test('a newly needed self-use vetoes late submission only for an uncertain slot',function()
 local s=offer();s.bot.hp=800;assert(s:consider()>0);s.bot.hp=427
 assert(s:submit()==false and #s.actions==0 and s.j.Role.fLastGiveTangoTime==-90)
 s.allyItems[5]=nil;assert(s:submit()~=false and #s.actions==1)
end)
test('direct gift remains eligible during donor recovery except on the last charge',function()
 local s=offer();s.bot.modifiers={modifier_tango_heal=true};s.allyItems[3]=nil
 local d,a,k=s:consider();assert(d>0 and a==s.ally and k=='unit')
 s.item=s:makeItem('item_tango',1);s.botItems[0]=s.item
 assert(s:submit()==false and #s.actions==0)
end)
test('the favorable recipient stays eligible with no Flask and no donor pressure',function()
 local s=offer();s.bot.hp=800;assert(s:consider()>0 and s:submit()~=false)
end)
test('a changed main slot between proposal and commit rechecks actual donor cost',function()
 local s=offer();local old=s.allyItems[2];s.allyItems[2]=nil
 local d,a,k=s:consider();assert(d>0 and a==s.ally and k=='unit')
 s.allyItems[2]=old;assert(s:submit()==false and #s.actions==0)
end)
test('R355 and R356 retain eventual main-slot activation without guessing when slots open',function()
 for _,slot in ipairs({1,0})do
  local s=setup();s:receive()
  s.x.SetStashItemTimeUpdate=s.realStashUpdate;s.x.IsItemInStash=s.realStashCheck
  s.botItems[1]=s:makeItem('item_flask',1);s.x.ConsiderItemDesire.item_flask=function()return 0 end
  s.clock=212;s.env.BuybackUsageThink();assert(#s.actions==0)
  s.clock=231;s.env.BuybackUsageThink();assert(#s.actions==0)
  s.botItems[slot],s.botItems[6]=s.gift,nil
  s.clock=232;s.env.BuybackUsageThink();assert(#s.actions==0)
  s.clock=237.1;s.env.BuybackUsageThink()
  assert(#s.actions==1 and s.actions[1][1]=='tree'and s.actions[1][2]=='item_tango_single')
 end
end)
test('R364 a cooling main-slot gift cannot mask a ready ordinary Tango',function()
 local s=setup();s:receive();s.botItems[1]=s.item;s.botItems[4],s.botItems[6]=s.gift,nil
 s.j.IsItemAvailable=function(name)if name=='item_tango_single'then return s.gift end end
 s.x.IsItemInStash=function(name)return name=='item_tango_single'end
 s.env.BuybackUsageThink()
 assert(#s.actions==1 and s.actions[1][1]=='tree' and s.actions[1][2]=='item_tango')
end)
test('a gift moved out or disabled after selection is never committed',function()
 for _,failure in ipairs({'moved','stash','empty','disabled'})do
  local s=setup();s:receive();s.botItems[1],s.botItems[6]=s.gift,nil
  local d,id,k=s.x.ConsiderItemDesire.item_tango_single(s.gift);assert(d>0 and k=='tree')
  if failure=='moved'then s.botItems[6],s.botItems[1]=s.gift,nil
  elseif failure=='stash'then s.x.IsItemInStash=function()return true end
  elseif failure=='empty'then s.gift.GetCurrentCharges=function()return 0 end
  else s.gift.castable=false end
  assert(s.x.SetUseItem(s.gift,id,k)==false and #s.actions==0,failure)
 end
end)
test('a rejected empty-slot promotion never chases the same gift across slots',function()
 local s=setup();s:receive();s.botItems[2]=nil;s.env.BuybackUsageThink()
 assert(#s.actions==1 and s.botItems[2]==s.gift)
 s.botItems[2],s.botItems[7]=nil,s.gift
 for i=1,4 do s.clock=s.clock+1;s.env.BuybackUsageThink()end
 assert(#s.actions==1 and s.botItems[7]==s.gift)
end)
test('a second gift entering an earlier backpack slot cannot trigger another promotion of the first',function()
 local s=setup();s:receive();s.botItems[2]=nil;s.env.BuybackUsageThink()
 s.botItems[2],s.botItems[8]=nil,s.gift;s.botItems[6]=s:makeItem('item_tango_single',1)
 s.clock=s.clock+.2;s.env.BuybackUsageThink()
 s.botItems[6]=nil;s.clock=s.clock+.2;s.env.BuybackUsageThink()
 assert(#s.actions==1 and s.botItems[8]==s.gift)
end)
test('the next distinct receipt can still use a free slot',function()
 local s=setup();s:receive();s.botItems[2]=nil;s.env.BuybackUsageThink()
 s.botItems[2]=nil;local nextGift=s:makeItem('item_tango_single',1);s.botItems[6]=nextGift
 s.clock=s.clock+41;s.env.BuybackUsageThink()
 assert(#s.actions==2 and s.botItems[2]==nextGift)
end)
test('the ready shared tree retains priority over an earlier scanned ordinary tree',function()
 local s=setup();s:receive();s.botItems[5]=s.item;s.botItems[1],s.botItems[6]=s.gift,nil
 s.j.IsItemAvailable=function(name)if name=='item_tango_single'then return s.gift end end
 s.env.BuybackUsageThink()
 assert(#s.actions==1 and s.actions[1][1]=='tree'and s.actions[1][2]=='item_tango_single')
end)
test('ordinary donor threshold is unchanged for a real tree',function()
 local s=offer();s.bot.hp=600;local d,a,k=s:consider();assert(d>0 and a==s.ally and k=='unit')
 s.bot.hp=599;assert(s:submit()==false and s.j.Role.fLastGiveTangoTime==-90)
end)
test('observed R355 and R356 donor health examples preserve delayed eligibility',function()
 for _,hp in ipairs({760,530})do
  local s=offer();s.bot.hp=hp;s.bot.maxhp=hp==760 and 760 or 720
  s.allyItems[3]=s:makeItem('item_flask',1);s.nearby={s.unit(650)}
  local d,a,k=s:consider();assert(d>0 and a==s.ally and k=='unit'and s:submit()~=false)
 end
end)
for _,e in ipairs(errors)do io.stderr:write(e..'\n')end
print(string.format('Shared Tango handoff: %d passed, %d failed',passed,#errors));if #errors>0 then os.exit(1)end
