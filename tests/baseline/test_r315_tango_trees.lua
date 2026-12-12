local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local function up(fn,key,replace)
 for i=1,80 do local k,v=debug.getupvalue(fn,i);if not k then break end
  if k==key then if replace then debug.setupvalue(fn,i,replace)end;return v end
 end;error('missing actual callback '..key)
end
local function setup(single)
 local s=fixture('shadow_shaman');s.clock=120;s.bot.hp=400;s.bot.maxhp=800;s.treeOrder={1,2}
 s.env.BOT_MODE_LANING=1;s.env.BOT_MODE_ATTACK=2;s.env.BOT_MODE_RETREAT=3
 s.j.Role.fLastGiveTangoTime=-90;s.bot.GetTarget=function()return s.target end
 s.bot.GetAttackTarget=function()return s.attackTarget end;s.bot.DistanceFromFountain=function()return s.base or 7000 end
 for _,method in ipairs({'IsMuted','IsHexed','IsStunned','IsUsingAbility','IsCastingAbility'})do s.bot[method]=function()return false end end
 s.bot.NumQueuedActions=function()return s.queued or 0 end
 s.bot.GetActiveMode=function()return s.mode or 1 end
 s.trees={[1]={x=100,y=0},[2]={x=300,y=0}};for id,p in pairs(s.trees)do p.tree=id end
 s.env.GetTreeLocation=function(id)return s.trees[id]end
 s.env.IsLocationVisible=function(p)return p and not p.hidden end
 s.env.IsLocationPassable=function(p)return p and not p.blocked end
 s.bot.GetNearbyTrees=function(_,radius)
  local out={};for _,id in ipairs(s.treeOrder)do if s.env.GetUnitToLocationDistance(s.bot,s.trees[id])<=radius then out[#out+1]=id end end;return out
 end
 s.bot.GetNearbyTowers=function(_,_,enemy)return enemy and (s.towers or {})or (s.friendlyTowers or {})end
 s.j.Item.GetItemCount=function(_,name)return name=='item_tango_single'and(s.singleCount or 0)or 0 end
 local name=single and 'item_tango_single'or'item_tango';s.item=s.ability(name);s.item.castable=true
 -- 7022 items.txt: tree/unit-target consumable; no fabricated spell motive.
 s.item.d.AbilityBehavior='DOTA_ABILITY_BEHAVIOR_UNIT_TARGET | DOTA_ABILITY_BEHAVIOR_SUPPRESS_ASSOCIATED_CONSUMABLE'
 s.item.d.AbilityUnitTargetType='DOTA_UNIT_TARGET_TREE | DOTA_UNIT_TARGET_CUSTOM'
 s.item.GetCurrentCharges=function()return 3 end
 s.bot.GetItemInSlot=function(_,slot)return slot==0 and s.item or nil end
 s.bot.Action_UseAbilityOnTree=function(_,item,id)assert(item==s.item and s.trees[id]);s.actions[#s.actions+1]={'tree',id}end
 s.bot.Action_UseAbilityOnEntity=function(_,item,ally)s.actions[#s.actions+1]={'unit',ally}end
 s.module.SkillsComplement=function()end;s:loadGeneric()
 up(s.env.BuybackUsageThink,'BuybackUsageComplement',function()end);up(s.env.BuybackUsageThink,'UseGlyph',function()end)
 s.x=up(up(s.env.BuybackUsageThink,'ItemUsageComplement'),'X')
 s.x.SetStashItemTimeUpdate=function()end;s.x.IsItemInStash=function()return false end
 function s:tick()self.env.ItemUsageThink();self.env.BuybackUsageThink()end
 function s:expect(id)
  self:tick()
  if id then assert(#self.actions==1 and self.actions[1][1]=='tree'and self.actions[1][2]==id,'wrong or missing edible tree')
  else assert(#self.actions==0,'unexpected Tango order')end
 end
 return s
end

test('invisible first tree does not hide the second edible tree',function()
 local s=setup();s.trees[1].hidden=true;s:expect(2)
end)
test('impassable first tree does not hide the second edible tree',function()
 local s=setup();s.trees[1].blocked=true;s:expect(2)
end)
test('first tree near enemy tower does not hide a safer candidate',function()
 local s=setup();s.trees[1].x=500;s.trees[2].x=-300;s.towers={s.unit(950)};s:expect(2)
end)
test('unordered API results still select the closest eligible tree',function()
 local s=setup();s.trees[1].x=700;s:expect(2)
end)
test('ordinary valid first tree remains a normal Tango order',function()
 local s=setup();s:expect(1)
end)
test('all ineligible trees produce no command',function()
 local s=setup();s.trees[1].hidden=true;s.trees[2].blocked=true;s:expect(nil)
end)
test('unchanged health deficit gate prevents wasted healing',function()
 local s=setup();s.bot.hp=800;s:expect(nil)
end)
test('ongoing Salve retains its original exclusion',function()
 local s=setup();s.bot.modifiers={modifier_flask_healing=true};s:expect(nil)
end)
test('ongoing Tango is not refreshed',function()
 local s=setup();s.bot.modifiers={modifier_tango_heal=true};s:expect(nil)
end)
test('fountain recovery does not consume Tango',function()
 local s=setup();s.base=100;s:expect(nil)
end)
test('current target keeps the existing ordinary Tango protection',function()
 local s=setup();s.target=s.unit(100);s:expect(nil)
end)
test('actual current attack target retains its original protection',function()
 local s=setup();s.attackTarget=s.unit(100);s:expect(nil)
end)
test('queued spell cannot be overwritten by a Tango',function()
 local s=setup();s.queued=1;s:expect(nil)
end)
test('ongoing ability cannot be overwritten by a Tango',function()
 local s=setup();s.bot.IsUsingAbility=function()return true end;s:expect(nil)
end)
test('normal close early Tango during attack mode remains available',function()
 local s=setup();s.bot.hp=700;s.mode=2;s.bot.recent=true;s:expect(1)
end)
test('below the existing proactive health deficit there is no cast',function()
 local s=setup();s.bot.hp=750;s.mode=2;s.bot.recent=true;s:expect(nil)
end)
test('near enemy does not allow an ordinary long Tango approach',function()
 local s=setup();s.nearby={s.unit(700)};s.trees[1].x=350;s:expect(nil)
end)
test('tower-side search scans after an invalid first tree',function()
 local s=setup();s.nearby={s.unit(100)};s.friendlyTowers={s.unit(500)}
 s.trees[1].x=320;s.trees[1].blocked=true;s.trees[2].x=350;s:expect(2)
end)
test('shared Tango expiry search also scans the full candidate set',function()
 local s=setup(true);s.clock=300;s.bot.hp=800;s.singleCount=2;s.trees[1].blocked=true;s:expect(2)
end)
test('late single shared Tango retains its existing spare-time use',function()
 local s=setup(true);s.clock=500;s.bot.hp=700;s.singleCount=1;s.trees[1].hidden=true;s:expect(2)
end)
test('shared Tango policy does not start before its original time gate',function()
 local s=setup(true);s.clock=260;s.bot.hp=700;s.singleCount=2;s:expect(nil)
end)
test('the tree search radius is not expanded',function()
 local s=setup();s.trees[1].x=900;s.trees[2].x=1000;s:expect(nil)
end)

test('alternative tree is checked against every nearby enemy tower',function()
 local s=setup();s.treeOrder={1,2,3};s.trees[1].x=500;s.trees[2].x=-300
 s.trees[3]={x=0,y=700,tree=3};s.towers={s.unit(950),s.unit(-1000)};s:expect(3)
end)

test('submission diagnostics stay disabled by default',function()
 local s=setup();local logs={};s.env.print=function(v)logs[#logs+1]=v end;s:expect(1)
 assert(#logs==0)
end)

test('enabled diagnostics identify the submitted tree and stay bounded',function()
 local s=setup();s.trees[1].blocked=true;s.bot.xingyiLaneSafetyTrace=true;local logs={}
 s.env.print=function(v)if v:find('[XY tango-submitted]',1,true)then logs[#logs+1]=v end end
 s:expect(2);assert(#logs==1 and logs[1]:find('tree=2',1,true)and logs[1]:find('distance=300.0',1,true))
 s.clock=s.clock+.1;s:tick();assert(#s.actions==2 and #logs==1)
end)


local function exiting(distance,gift)
 local s=setup(gift);s.clock=467.267;s.bot.hp=108;s.mode=16
 s.env.LANE_BOT=3;s.env.LANE_TOP=1;s.bot.GetAssignedLane=function()return 3 end
 s.item.GetCastRange=function()return 165 end
 s.treeOrder={1};s.trees[1].x=distance
 s.bot.publicLaneRetreat={started=465.8,deadline=468.539,destination={x=-600,y=0}}
 s.friendlyTowers={s.unit(200)};s.nearby={s.unit(424)}
 function s:considerTree()return self.x.ConsiderItemDesire[self.item:GetName()](self.item)end
 function s:issueTree()return self.x.SetUseItem(self.item,1,'tree','吃塔下的树')end
 return s
end
test('R355 distant tower tree cannot divert an active withdrawal',function()
 local s=exiting(500.4);assert(s:considerTree()==0);s:expect(nil)
end)
test('R355 near search radius is not the real in-place cast range',function()
 local s=exiting(278.4);s.friendlyTowers={};s:expect(nil)
end)
test('R354 a received Tango also yields when walking is required',function()
 local s=exiting(277.4,true);s:expect(nil)
end)
test('a committed step still permits a ready in-range tree',function()
 local s=exiting(153.9);s:expect(1)
end)
test('a usable in-range tree after a bad candidate still heals',function()
 local s=exiting(500.4);s.treeOrder={1,2};s.trees[2].x=165;s:expect(2)
end)
test('a tree leaving cast range between selection and order yields',function()
 local s=exiting(120);assert(s:considerTree()>0);s.trees[1].x=166
 assert(s:issueTree()==false and #s.actions==0)
end)
test('no walking for an expiring single during a selected retreat',function()
 local s=exiting(940,true);s.nearby={};s.bot.hp=710;s.singleCount=2;s:expect(nil)
end)
test('a fresh next leg wins before the next movement submission',function()
 local s=exiting(500);s.bot.publicLaneRetreat.completed=true
 s.bot.publicLaneThreat={at=s.clock,risk={disengage=false,laneExit={reason='lane-reentry-unsafe'}}}
 assert(s:considerTree()==0 and s:issueTree()==false and #s.actions==0)
end)
test('a newly calculated exit also wins when the item callback ran first',function()
 local s=exiting(500);s.bot.publicLaneRetreat=nil
 s.j.ShouldDisengageLane=function()return false,{laneExit={reason='trade-survival-reserve'}}end
 assert(s:considerTree()==0 and s:issueTree()==false and #s.actions==0)
end)
test('after withdrawal ends ordinary approaches can resume',function()
 local s=exiting(500);s.bot.publicLaneRetreat=nil;s.j.ShouldDisengageLane=function()return false,{}end
 s:expect(1)
end)
test('active emergency blocks an approach even without a short leg',function()
 local s=exiting(500);s.bot.publicLaneRetreat=nil;s.bot.publicLaneThreat={at=s.clock,risk={disengage=true}}
 s:expect(nil)
end)
test('missing range is not proof of reachability during withdrawal',function()
 local s=exiting(120);s.item.GetCastRange=function()return 0 end;s:expect(nil)
end)
test('a vanished selected tree is not issued',function()
 local s=exiting(120);assert(s:considerTree()>0);s.trees[1]=nil
 assert(s:issueTree()==false and #s.actions==0)
end)
test('a late attack windup keeps its target over a tree',function()
 local s=exiting(120);assert(s:considerTree()>0);s.j.IsAttacking=function()return true end
 assert(s:issueTree()==false and #s.actions==0)
end)

for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('R315 Tango tree selection: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'R315 Tango tree regression')
