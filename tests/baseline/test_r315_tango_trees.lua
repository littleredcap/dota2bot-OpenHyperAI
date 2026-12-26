local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local function up(fn,key,replace)
 for i=1,80 do local k,v=debug.getupvalue(fn,i);if not k then break end
  if k==key then if replace then debug.setupvalue(fn,i,replace)end;return v end
 end;error('missing actual callback '..key)
end
local function setup(single,hero)
 local s=fixture(hero or 'shadow_shaman');s.clock=120;s.bot.hp=400;s.bot.maxhp=800;s.treeOrder={1,2}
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

-- R359 462.533-462.600. The two projectile positions are a reconstruction,
-- not unlogged combat facts. Vary both arrivals and the submit-time state.
local function towerTree(single)
 local s=setup(single,'skeleton_king')
 local b=s.bot
 s.clock=462.600;s.env.GameTime=function()return s.clock+152.06668 end
 s.env.LANE_BOT=3;s.env.LANE_TOP=1;s.env.BOT_MODE_TEAM_ROAM=16
 b.GetAssignedLane=function()return 3 end
 b.hp=808;b.maxhp=1010;b.damage=78;b.range=150;b.level=4
 b.GetAttackPoint=function()return .446 end
 b.GetCurrentMovementSpeed=function()return 310 end
 s.treeOrder={1};s.trees[1].x=-699.2
 s.item.GetCastRange=function()return 165 end
 local c,t=s.unit(89.3),s.unit(-600)
 c.name='npc_dota_creep_badguys_melee';c.hp=218;c.maxhp=550;c.regen=1.5;c.hero=false
 c.GetPlayerID=function()return -1 end
 c.GetActualIncomingDamage=function(_,raw)return raw*8/9 end
 t.team=2;t.hero=false;t.damage=90;t.target=c
 t.IsTower=function()return true end;t.IsBuilding=t.IsTower
 t.IsStunned=function()return false end;t.GetAttackProjectileSpeed=function()return 750 end
 s.friendlyTowers={t};s.tower=t;s.creep=c
 function s:shots(...)
  c.projectiles={}
  for _,eta in ipairs({...})do c.projectiles[#c.projectiles+1]={caster=t,is_attack=true,location={x=c.x-eta*750,y=0}}end
 end
 s:shots(.20,1.02)
 s.risk={damage=43,unsafe=false,disengage=false}
 function s:sample()
  b.publicLaneThreat={at=s.clock,hp=b.hp,x=0,y=0,teleporting=false,risk=self.risk}
 end
 s:sample()
 function s:considerTree()return self.x.ConsiderItemDesire[self.item:GetName()](self.item)end
 function s:issueTree()return self.x.SetUseItem(self.item,1,'tree','test')end
 return s
end
test('R359 a later public tower projectile makes a long Tango approach costly',function()
 local s=towerTree()
 local hit=s.j.GetLaneTowerLastHit(s.bot,s.creep,s.bot.damage)
 assert(hit.towerDamage==90 and not hit.canLastHit and not hit.expires)
 assert(s:considerTree()==0,'distant tree selected despite tower window')
 assert(s:issueTree()==false and #s.actions==0,'distant Tango reached the writer')
 s:expect(nil)
end)
test('a second tower projectile appearing before item submission wins',function()
 local s=towerTree();s:shots(.2);assert(s:considerTree()>0)
 s:shots(.2,1.02);assert(s:issueTree()==false and #s.actions==0)
end)
test('the current tower-assisted last hit also takes precedence',function()
 local s=towerTree();s.creep.hp=139;s:expect(nil)
end)
test('first impact enters the window before the second one kills',function()
 local s=towerTree();s.creep.hp=139;s:shots(.60,1.42);s:expect(nil)
end)
test('a short Tango walk entirely covered by attack cooldown needs no wait',function()
 local s=towerTree();s.trees[1].x=200;s.creep.hp=139
 s.bot.GetLastAttackTime=function()return s.env.GameTime()-.2 end
 s:shots(.20);s:expect(1)
end)
test('received Tango uses the same tree boundary',function()towerTree(true):expect(nil)end)
test('retry stays read only and releases when the opportunity disappears',function()
 local s=towerTree();s:expect(nil);s:expect(nil);assert(not s.cleared and s.bot:GetTarget()==nil)
 s:shots();s:expect(1)
end)
test('a tree in cast range remains available',function()
 local s=towerTree();s.treeOrder={1,2};s.trees[2].x=165;s:expect(2)
end)
test('a short approach that finishes before the window is fine',function()
 local s=towerTree();s.trees[1].x=200;s:expect(1)
end)
test('an unlaunched future tower shot is not invented',function()
 local s=towerTree();s:shots(.2);s:expect(1)
end)
test('tower kills before the earliest attack',function()
 local s=towerTree();s.creep.hp=60;s:expect(1)
end)
test('too healthy to last hit after both shots',function()
 local s=towerTree();s.creep.hp=s.creep.maxhp;s:expect(1)
end)
test('never move into danger to reserve a tower hit',function()
 local s=towerTree();s.creep.x=151;s:shots(.2,1.02);s:expect(1)
end)
test('no visible tower',function()
 local s=towerTree();s.tower.visible=false
 s.tower.GetAttackTarget=function()error('fogged tower')end;s:expect(1)
end)
test('no vision of target',function()
 local s=towerTree();s.creep.visible=false
 s.creep.GetTeam=function()error('fogged creep')end;s:expect(1)
end)
test('no selected tower target',function()
 local s=towerTree();s.tower.target=nil;s:expect(1)
end)
test('summons do not claim a tower window',function()
 local s=towerTree();s.creep.name='npc_dota_warlock_golem';s:expect(1)
end)
test('urgent recovery remains available',function()
 local s=towerTree();s.bot.hp=210;s:sample();s:expect(1)
end)
test('danger before the next trade takes priority over farm',function()
 local s=towerTree();s.risk.damage=550;s:expect(1)
end)
test('active retreat retains its original no-walk rule',function()
 local s=towerTree();s.risk.laneExit={};s.creep.hp=550;s:expect(nil)
end)
test('disarmed hero has no tower last hit',function()
 local s=towerTree();s.bot.IsDisarmed=function()return true end;s:expect(1)
end)
test('ordinary late game untouched',function()
 local s=towerTree();s.clock=600;s:expect(1)
end)
test('mid untouched',function()
 local s=towerTree();s.bot.GetAssignedLane=function()return 2 end;s:expect(1)
end)
test('bounded log identifies one decision without creating an attack bid',function()
 local s=towerTree();s.bot.xingyiLaneSafetyTrace=true;local lines={}
 s.env.print=function(line)if line:find('[XY tango-tree-yield]',1,true) then lines[#lines+1]=line end end
 s:expect(nil);s:expect(nil);assert(#lines==1 and lines[1]:find('reason=tower-hit',1,true))
 assert(s.bot.publicTowerHitTrace==nil)
end)

-- R365. Distances and health are measured. Directions use adjacent
-- motion samples, since the command did not log exact tree coordinates.
local function underFire(single)
 local s=setup(single,'dragon_knight')
 s.clock,s.bot.hp,s.bot.maxhp,s.bot.recent=58.900,399,720,true
 s.env.LANE_TOP,s.env.LANE_BOT=1,3
 function s.bot:GetAssignedLane()return 1 end
 function s.item:GetCastRange()return 165 end
 s.j.IsValidHero=s.actualIsValidHero
 s.j.GetLocationTowardDistanceLocation=function(u,p,walk)
  local a=u:GetLocation()
  local k=walk/s.env.GetUnitToLocationDistance(u,p)
  return {x=a.x+(p.x-a.x)*k,y=a.y+(p.y-a.y)*k}
 end
 function s:tree(distance,x,y)
  local k=distance/math.sqrt(x*x+y*y)
  self.trees[1].x,self.trees[1].y=x*k,y*k
 end
 function s:enemy(x,y)
  local u=self.unit(x)
  function u:GetLocation()return {x=self.x,y=y}end
  self.nearby[#self.nearby+1]=u
  return u
 end
 function s:consider()return self.x.ConsiderItemDesire[self.item:GetName()](self.item)end
 function s:submit()return self.x.SetUseItem(self.item,1,'tree','test')end
 s.treeOrder={1}
 s:tree(683.2,-175,189)
 return s
end
test('R365 58.900 writer rejects a walk back through enemy contact',function()
 local s=underFire()
 s:enemy(-40,216);s:enemy(40,603)
 assert(s:submit()==false and #s.actions==0 and not s.cleared)
end)
test('R365 145.733 geometrical clearance alone cannot override low reserve',function()
 local s=underFire()
 s.clock,s.bot.hp=145.733,333
 s:tree(514.4,-74,-34)
 s:enemy(55,284);s:enemy(37,585)
 s.friendlyTowers={s.unit(570)}
 assert(s:consider()==0)
 s:expect(nil)
end)
test('eligible search also rejects movement toward visible contact',function()
 local s=underFire()
 s:enemy(-780,828)
 assert(s:consider()==0 and #s.actions==0)
 s:expect(nil)
end)
test('tower-side search cannot bypass the approach check',function()
 local s=underFire()
 s:enemy(-40,216)
 s.friendlyTowers={s.unit(390)}
 assert(s:consider()==0 and s:submit()==false and #s.actions==0)
end)
test('the same visible enemy on a safe route permits a long walk',function()
 local s=underFire()
 s:tree(683.2,175,-189);s:enemy(-780,828)
 s:expect(1)
end)
test('a short move through the attacker is unsafe even with a farther endpoint',function()
 local s=underFire(true)
 s:tree(265,1,0);s:enemy(40,0)
 s:expect(nil)
end)
test('a ready tree under fire never needs a new movement order',function()
 local s=underFire()
 s:tree(165,1,0);s:enemy(140,0)
 s.env.GetUnitList=function()error('no walk')end
 s:expect(1)
end)
test('margin is measured to the first cast position, not to the tree',function()
 local s=underFire()
 s:tree(190,1,0);s:enemy(200,0)
 s:expect(1)
end)
test('a safe second candidate remains available',function()
 local s=underFire()
 s.treeOrder={1,2};s:tree(222,1,0);s.trees[2].x=-260
 s:enemy(300,0)
 s:expect(2)
end)
test('do not walk toward the second of two visible enemies',function()
 local s=underFire()
 s:tree(270,1,0);s:enemy(-190,0);s:enemy(300,0)
 s:expect(nil)
end)
test('new contact after selection is checked again at the writer',function()
 local s=underFire()
 assert(s:consider()>0)
 s:enemy(-40,216)
 assert(s:submit()==false and #s.actions==0)
end)
test('blocked route can be reconsidered when contact ends',function()
 local s=underFire()
 s:enemy(-780,828);s:expect(nil)
 s.bot.recent=false
 s:expect(1)
end)
test('the nearest tree remains an ordinary order without a recent hit',function()
 local s=underFire()
 s:tree(275,1,0);s:enemy(200,0);s.bot.recent=false
 s:expect(1)
end)
test('mid and late game retain existing choice',function()
 local s=underFire()
 s:tree(260,1,0);s:enemy(200,0)
 s.bot.GetAssignedLane=function()return 2 end;s:expect(1)
 s.actions={};s.bot.GetAssignedLane=function()return 1 end;s.clock=600;s:expect(1)
end)
test('hidden contact cannot veto a tree or disclose its location',function()
 local s=underFire()
 local hidden=s:enemy(-40,216)
 hidden.visible=false
 hidden.GetLocation=function()error('fogged position')end
 hidden.GetTeam=function()error('fogged team')end
 s.bot.GetNearbyHeroes=function(_,_,enemy)return enemy and {} or s.allies end
 s:expect(1)
end)
test('false contacts cannot block an otherwise valid retreat-side tree',function()
 local s=underFire()
 s:tree(240,1,0)
 s:enemy(200,0).team=2;s:enemy(210,0).illusion=true;s:enemy(220,0).dead=true
 s:expect(1)
end)
test('trace gives the route veto once across repeated checks',function()
 local s=underFire()
 s:enemy(-780,828);s.bot.xingyiLaneSafetyTrace=true
 local lines={}
 s.env.print=function(v)if v:find('[XY tango-tree-yield]',1,true)then lines[#lines+1]=v end end
 s:expect(nil);s:expect(nil)
 assert(#lines==1 and lines[1]:find('reason=approach-enemy',1,true))
end)

-- R403: Warlock emergency owns movement without an ordinary pilot leg.
local function emergencyNonPilot()
 local s=setup(false,'warlock');s.clock=505.533;s.bot.hp=93;s.bot.maxhp=840;s.mode=16
 s.env.LANE_TOP=1;s.env.LANE_BOT=3;s.bot.GetAssignedLane=function()return 1 end
 s.item.GetCastRange=function()return 165 end;s.treeOrder={1};s.trees[1].x=523.6
 s.friendlyTowers={s.unit(200)};s.nearby={s.unit(-700)};s.bot.recent=true
 s.j.GetLocationTowardDistanceLocation=function(_,_,distance)return{x=distance,y=0}end
 s.bot.publicLaneRetreat=nil
 s.bot.publicLaneThreat={at=505.4,hp=199,x=0,y=0,teleporting=false,risk={disengage=true,damage=468}}
 s.queryCount=0;s.j.ShouldDisengageLane=function()
  s.queryCount=s.queryCount+1;return true,{disengage=true,damage=468}
 end
 return s
end
test('nonpilot emergency must be refreshed before selecting a walking Tango',function()
 local s=emergencyNonPilot();local d=s.x.ConsiderItemDesire.item_tango(s.item)
 assert(d==0,'earlier emergency was ignored after the callback clock advanced')
 assert(s.queryCount>0,'own current decision never refreshed')
end)
test('nonpilot emergency must be refreshed again by the original Tango writer',function()
 local s=emergencyNonPilot();assert(s.x.SetUseItem(s.item,1,'tree','near tower')==false and #s.actions==0,
  'Tango native approach replaced the active emergency move')
 assert(s.queryCount>0,'submit gate ignored own current emergency')
end)

test('DragonKnight emergency uses the same item action claim',function()
 local s=emergencyNonPilot();s.bot.name='npc_dota_hero_dragon_knight'
 assert(s.x.SetUseItem(s.item,1,'tree','tree')==false and #s.actions==0 and s.queryCount>0)
end)
test('mid Sniper emergency uses the same item action claim',function()
 local s=emergencyNonPilot();s.bot.name='npc_dota_hero_sniper';s.bot.GetAssignedLane=function()return 2 end
 assert(s.x.SetUseItem(s.item,1,'tree','tree')==false and #s.actions==0 and s.queryCount>0)
end)
test('a valid existing leg is not renewed or re-estimated by an item query',function()
 local s=emergencyNonPilot();local leg={started=505,deadline=507,destination={x=-500,y=0}};s.bot.publicLaneRetreat=leg
 s.j.ShouldDisengageLane=function()error('active fixed leg resampled')end
 assert(s.x.SetUseItem(s.item,1,'tree','tree')==false and s.bot.publicLaneRetreat==leg and leg.deadline==507)
end)
test('an old unsafe snapshot cannot hold movement after the live danger clears',function()
 local s=emergencyNonPilot();s.j.ShouldDisengageLane=function()s.queryCount=s.queryCount+1;return false,{}end
 assert(s.x.SetUseItem(s.item,1,'tree','tree')~=false and #s.actions==1 and s.queryCount>0)
end)
test('a newly dangerous submit rejects a previously valid long tree',function()
 local s=emergencyNonPilot();local danger=false
 s.j.ShouldDisengageLane=function()return danger,{disengage=danger}end
 assert(s.x.ConsiderItemDesire.item_tango(s.item)>0);danger=true
 assert(s.x.SetUseItem(s.item,1,'tree','tree')==false and #s.actions==0)
end)
test('cleared danger may release the original item writer without a new timer',function()
 local s=emergencyNonPilot();assert(s.x.ConsiderItemDesire.item_tango(s.item)==0)
 s.j.ShouldDisengageLane=function()return false,{}end
 assert(s.x.SetUseItem(s.item,1,'tree','tree')~=false and #s.actions==1)
end)
test('in-place healing still works during a nonpilot emergency',function()
 local s=emergencyNonPilot();s.trees[1].x=165
 assert(s.x.SetUseItem(s.item,1,'tree','tree')~=false and #s.actions==1 and s.actions[1][1]=='tree')
end)
test('an unknown range cannot certify in-place healing during emergency',function()
 local s=emergencyNonPilot();s.trees[1].x=100;s.item.GetCastRange=function()return 0 end
 assert(s.x.SetUseItem(s.item,1,'tree','tree')==false and #s.actions==0)
end)
test('a committed queue remains protected before claim refresh',function()
 local s=emergencyNonPilot();s.queued=1
 assert(s.x.SetUseItem(s.item,1,'tree','tree')==false and #s.actions==0 and s.queryCount==0)
end)
test('a committed attack remains protected before claim refresh',function()
 local s=emergencyNonPilot();s.j.IsAttacking=function()return true end
 assert(s.x.SetUseItem(s.item,1,'tree','tree')==false and #s.actions==0 and s.queryCount==0)
end)
test('an ongoing spell still prevents the real item hooks from casting Tango',function()
 local s=emergencyNonPilot();s.bot.IsUsingAbility=function()return true end;s:tick()
 assert(#s.actions==0)
end)
test('foreign actor queries cannot mutate another actors withdrawal state',function()
 local s=emergencyNonPilot();local ally=s.unit(100);s.j.ShouldDisengageLane=function()error('foreign actor refreshed')end
 assert(not s.j.LaneWithdrawalActive(ally) and ally.publicLaneThreat==nil)
end)
test('dead actor cannot retain an item claim',function()
 local s=emergencyNonPilot();s.bot.dead=true;s.bot.publicLaneRetreat={started=505,deadline=507}
 s.j.ShouldDisengageLane=function()error('dead actor refreshed')end;assert(not s.j.LaneWithdrawalActive(s.bot))
end)
test('a leg expiring now must use the live decision',function()
 local s=emergencyNonPilot();s.bot.publicLaneRetreat={started=504,deadline=s.clock}
 assert(s.x.SetUseItem(s.item,1,'tree','tree')==false and s.queryCount>0)
end)
test('completed legs cannot block a live safe approach',function()
 local s=emergencyNonPilot();s.bot.publicLaneRetreat={started=505,deadline=507,completed=true}
 s.j.ShouldDisengageLane=function()return false,{}end
 assert(s.x.SetUseItem(s.item,1,'tree','tree')~=false and #s.actions==1)
end)
test('a clock rollback does not activate a future leg',function()
 local s=emergencyNonPilot();s.bot.publicLaneRetreat={started=506,deadline=507}
 s.j.ShouldDisengageLane=function()return false,{}end
 assert(s.x.SetUseItem(s.item,1,'tree','tree')~=false and #s.actions==1)
end)
test('ordinary safe Warlock walking recovery remains available',function()
 local s=emergencyNonPilot();s.bot.publicLaneThreat=nil;s.j.ShouldDisengageLane=function()return false,{}end;s:expect(1)
end)
test('original short-exit reason alone is still a real current claim',function()
 local s=emergencyNonPilot();s.j.ShouldDisengageLane=function()return false,{laneExit={reason='control-exposure'}}end
 assert(s.x.SetUseItem(s.item,1,'tree','tree')==false and #s.actions==0)
end)


-- R406 ordinary Tango travelled1065 units. The original native result list
-- and motive were not recorded; these are isolated overbroad-query inputs,
-- not a claim that the replay proves a native API implementation bug.
local function broad(s)
 s.treeQueries={}
 s.bot.GetNearbyTrees=function(_,radius)
  s.treeQueries[#s.treeQueries+1]=radius
  local out={};for _,id in ipairs(s.treeOrder)do out[#out+1]=id end;return out
 end
end
test('R406 overbroad800query does not admit1065unit ordinary tree',function()
 local s=setup();s.treeOrder={1};s.trees[1].x=1065;broad(s);s:expect(nil)
end)
test('out of radius first result does not hide valid tree',function()
 local s=setup();s.trees[1].x=1065;s.trees[2].x=120;broad(s);s:expect(2)
end)
for _,x in ipairs({800,800.01,1065})do
 test('ordinary800 exact measured boundary '..x,function()
  local s=setup();s.treeOrder={1};s.trees[1].x=x;broad(s);s:expect(x<=800 and 1 or nil)
 end)
end
test('short280 fallback rejects an out of radius native result',function()
 local s=setup();s.treeOrder={1};s.trees[1].x=-400;broad(s)
 local enemy=s.unit(600);s.bot.GetNearbyHeroes=function(_,_,hostile)return hostile and {enemy}or{}end
 s.j.TangoApproachesEnemy=function()return false end
 s:expect(nil)
end)
test('short280 fallback keeps valid nearby recovery',function()
 local s=setup();s.treeOrder={1};s.trees[1].x=-250;broad(s)
 local enemy=s.unit(600);s.bot.GetNearbyHeroes=function(_,_,hostile)return hostile and {enemy}or{}end
 s.j.TangoApproachesEnemy=function()return false end
 s:expect(1)
end)
test('tower subtree search obeys its smaller derived radius',function()
 local s=setup();s.treeOrder={1};s.trees[1].x=-850;broad(s);s.friendlyTowers={s.unit(300)}
 local enemy=s.unit(600);s.bot.GetNearbyHeroes=function(_,_,hostile)return hostile and {enemy}or{}end
 s.j.TangoApproachesEnemy=function()return false end
 s:expect(nil)
end)
test('negative tower subtree radius is never submitted to native tree query',function()
 local s=setup();s.treeOrder={1};s.trees[1].x=-350;s.friendlyTowers={s.unit(1200)}
 s.treeQueries={};s.bot.GetNearbyTrees=function(_,radius)
  s.treeQueries[#s.treeQueries+1]=radius
  return radius<0 and {1}or{}
 end
 s:expect(nil);for _,v in ipairs(s.treeQueries)do assert(v>=0,'negative tree query')end
end)
test('legitimate1200 shared-Tango recovery still admits1065',function()
 local s=setup(true);s.clock=500;s.singleCount=2;s.treeOrder={1};s.trees[1].x=1065;broad(s);s:expect(1)
end)
for _,x in ipairs({1200,1200.01})do
 test('shared1200 exact measured boundary '..x,function()
  local s=setup(true);s.clock=500;s.singleCount=2;s.treeOrder={1};s.trees[1].x=x;broad(s);s:expect(x<=1200 and 1 or nil)
 end)
end
test('bounds preserve the original ordinary in-range recovery',function()
 local s=setup();broad(s)
 s:expect(1)
end)
test('an unavailable tree remains rejected rather than clamped to radius',function()
 local s=setup();s.treeOrder={1};s.trees[1].x=1065;s.trees[1].hidden=true;broad(s);s:expect(nil)
end)

-- R406 407.067 geometry. Projectile arrivals are controlled inputs, not
-- a claim that both were observable to WK on the original item callback.
local function recoveryWindow(single)
 local s=towerTree(single)
 s.clock=407.067;s.mode=16;s.bot.hp=450;s.creep.hp=135;s.creep.x=314
 s.trees[1].x=-508.3;s.risk.damage=0;s:sample();s:shots(.60,1.30)
 return s
end
test('safe low-health approach can land before the tree walk finishes',function()
 local s=recoveryWindow()
 local eta=s.j.GetAttackProDelayTime(s.bot,s.creep)
 local now=s.j.GetLaneTowerLastHit(s.bot,s.creep,s.bot.damage,eta,{})
 assert(eta<1 and now.canLastHit and not now.expires)
 assert(s.j.GetLaneTowerLastHit(s.bot,s.creep,s.bot.damage,eta+1.1,{}).expires)
 s:expect(nil)
end)
test('writer rechecks a new short tower window after selection',function()
 local s=recoveryWindow();s:shots(.60);assert(s:considerTree()>0)
 s:shots(.60,1.30);assert(s:issueTree()==false and #s.actions==0)
end)
test('safe shared tree respects identical walk cost',function()recoveryWindow(true):expect(nil)end)
test('in reach below half and safe with a closing window',function()
 local s=recoveryWindow();s.creep.x=125;s:shots(.2,1.30);s:expect(nil)
end)
test('healthy bot can protect the same short approach',function()
 local s=recoveryWindow();s.bot.hp=760;s:sample();s:expect(nil)
end)
test('no target claim and no retained wait after the shot changes',function()
 local s=recoveryWindow();s:expect(nil);assert(not s.cleared and not s.bot:GetTarget())
 s:shots(.6);s:expect(1)
end)
test('no wait if unknown damage',function()
 local s=recoveryWindow();s.risk.unsafe=true;s:expect(1)
end)
test('no wait if damage forecast is missing',function()
 local s=recoveryWindow();s.risk.damage=nil;s:expect(1)
end)
test('avoid walking with outstanding incoming pressure',function()
 local s=recoveryWindow();s.risk.damage=45;s:expect(1)
end)
test('do not defer healing during recent hero damage',function()
 local s=recoveryWindow();s.bot.recent=true;s:expect(1)
end)
test('nearby enemy prevents extended reservation',function()
 local s=recoveryWindow();s.nearby={s.unit(850)};s:expect(1)
end)
test('preserve healing when reserve is breached',function()
 local s=recoveryWindow();s.bot.hp=302;s:sample();s:expect(1)
end)
test('no wait beyond common short pickup range',function()
 local s=recoveryWindow();s.creep.x=351;s:shots(.6,1.3);s:expect(1)
end)
test('no wait when tower already wins the race',function()
 local s=recoveryWindow();s:shots(.3,.7);s:expect(1)
end)
test('without a closing tower hit do not speculate',function()
 local s=recoveryWindow();s:shots(.6);s:expect(1)
end)
test('shorter recovery route can finish before a walk-up hit',function()
 local s=recoveryWindow();s.trees[1].x=-350;s:expect(1)
end)
test('no future bid when first attack would be too early',function()
 local s=recoveryWindow();s:shots(.9,1.30);s:expect(1)
end)
test('a second in-range tree can still be used immediately',function()
 local s=recoveryWindow();s.treeOrder={1,2};s.trees[2].x=160;s:expect(2)
end)
test('no tower target visibility means no claim',function()
 local s=recoveryWindow();s.creep.visible=false
 s.creep.GetTeam=function()error('hidden target')end;s:expect(1)
end)

test('do not delay healing for a pickup ceded to a human',function()
 local s=recoveryWindow();local ally=s.unit(700);ally.team=2;ally.IsBot=function()return false end
 s.allies={ally};s:expect(1)
end)
test('nearby bot alone does not forbid an ordinary pickup',function()
 local s=recoveryWindow();local ally=s.unit(700);ally.team=2;ally.IsBot=function()return true end
 s.allies={ally};s:expect(nil)
end)
test('release the window if a threat appears at submission',function()
 local s=recoveryWindow();assert(s:considerTree()==0)
 s.risk.damage=70;assert(s:issueTree()~=false and #s.actions==1)
end)
local function runeTrip(gift)
 local s=setup(gift);s.env.BOT_MODE_RUNE=7;s.mode=7;s.clock=480.4;s.bot.hp=472
 s.item.GetCastRange=function()return 165 end
 s.treeOrder={1};s.trees[1].x=574.9
 return s
end
for _,gift in ipairs({false,true})do
 test('R412 no second walk to a tree during Rune '..tostring(gift),function()
  local s=runeTrip(gift);s:expect(nil)
 end)
 test('R412 nearby tree still heals '..tostring(gift),function()
  local s=runeTrip(gift);s.treeOrder={1,2};s.trees[2].x=165;s:expect(2)
 end)
 test('R412 mode changed before tree submission '..tostring(gift),function()
  local s=runeTrip(gift);s.mode=1;assert(s.x.ConsiderItemDesire[s.item:GetName()](s.item)>0)
  s.mode=7;assert(s.x.SetUseItem(s.item,1,'tree','test')==false and #s.actions==0)
 end)
 test('R412 normal walk after release '..tostring(gift),function()
  local s=runeTrip(gift);s:expect(nil);s.mode=1;s:expect(1)
 end)
 test('R412 unknown range does not authorize a detour '..tostring(gift),function()
  local s=runeTrip(gift);s.item.GetCastRange=function()return 0 end;s:expect(nil)
 end)
end
for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('R315 Tango tree selection: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'R315 Tango tree regression')
