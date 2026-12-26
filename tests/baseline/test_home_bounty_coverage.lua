-- Real R393-R395 home-point geometry plus controlled counterexamples.
-- This suite verifies admission/ownership/budgets, not live safe travel or income.
local fixture=dofile('tests/baseline/rune_fixture.lua')
local function scene()
 local s=fixture();local e=s.env
 e.BOT_MODE_RUNE,e.BOT_MODE_ATTACK=7,2
 e.GetTeamPlayers=function()return {0,1}end
 s.now=226;s.bot.x,s.bot.y=5000,-4100;s.bot.role='support'
 s.core=s.unit(5400,-4200);s.core.role='carry';s.allies={s.bot,s.core}
 for _,u in ipairs(s.allies)do
  function u:GetAssignedLane()return 3 end
  function u:GetActiveMode()return self.mode or 1 end
  function u:GetTarget()return self.target end
  function u:IsStunned()return self.stunned==true end
  function u:IsHexed()return self.hexed==true end
  function u:IsNightmared()return self.nightmared==true end
  function u:WasRecentlyDamagedByAnyHero()return self.recent==true end
  function u:GetCurrentMovementSpeed()return self.speed or 310 end
 end
 function s.bot:GetUnitName()return'npc_dota_hero_shadow_shaman'end
 function s.core:GetUnitName()return'npc_dota_hero_skeleton_king'end
 s.locations={[0]=e.Vector(-1640,1112),[1]=e.Vector(1180,-1216),[2]=e.Vector(-1000,4800),[3]=e.Vector(595,-4660)}
 s.statuses={[0]=2,[1]=2,[2]=2,[3]=0}
 local role={GetRuneActionTime=function()return 15 end,CanBeSafeLaneCarry=function(name)return name=='npc_dota_hero_skeleton_king'end,
  GetCurrentSuitableRole=function(actor)return actor.role or'carry'end}
 e.require=function(path)
  if path:find('/aba_role',1,true)then return role
  elseif path:find('/jmz_func',1,true)then return{ShouldDisengageLane=function()return s.unsafe end}
  else return{}end
 end
 function s:reload()
  local root=os.getenv('COMPAT_BOTS')or'bots'
  setfenv(assert(loadfile(root..'/mode_rune_generic.lua')),e)()
  self.rune={GetDesire=e.GetDesire,Think=e.Think,OnStart=e.OnStart,OnEnd=e.OnEnd}
 end
 s:reload();return s
end
local passed,errors=0,{}
local function test(n,f)local ok,e=pcall(f);if ok then passed=passed+1 else errors[#errors+1]=n..': '..tostring(e)end end
local function bid(s)return s.rune.GetDesire()>0 end
local function quiet(s)local n=#s.actions;s.rune.Think();assert(#s.actions==n,'unexpected action')end
local function expose(s)
 for i=1,40 do local n,v=debug.getupvalue(s.rune.GetDesire,i);if n=='X'then s.select=v.SelectPostHornRune;break end end
 assert(s.select)
end
local function deadline(s)return assert(s.select(),'missing candidate').deadline end
for _,q in ipairs({{226,5000,-4100},{466,5300,-4100}})do
 test('recent south-home geometry '..q[1],function()
  local s=scene();s.now,s.bot.x,s.bot.y=q[1],q[2],q[3]
  assert(bid(s)and #s.actions==0);s.rune.Think()
  assert(#s.actions==1 and s.actions[1][1]=='move'and s.actions[1][2]==s.locations[3])
 end)
end
for _,t in ipairs({0,215,244,600,610})do
 test('no speculative unknown far trip at '..t,function()
  local s=scene();s.now=t;assert(not bid(s));quiet(s)
 end)
end
for _,role in ipairs({'carry','offlaner','midlaner','unknown'})do
 test('no far lane-core nomination: '..role,function()
  local s=scene();s.bot.role=role;assert(not bid(s));quiet(s)
 end)
end
test('support assigned mid keeps ordinary local radius',function()
 local s=scene();function s.bot:GetAssignedLane()return 2 end
 assert(not bid(s));quiet(s)
end)
test('home location is geometrical rather than a fixed rune ID',function()
 local s=scene();s.locations[2],s.locations[3]=s.locations[3],s.locations[2]
 s.statuses[2],s.statuses[3]=0,2;assert(bid(s));s.rune.Think()
 assert(s.actions[1][2]==s.locations[2])
end)
test('enemy-side bounty remains local even when visible and nearby enough to walk',function()
 local s=scene();s.bot.x,s.bot.y=2000,3000;s.core.dead=true;s.now=240
 s.locations[3]=s.env.Vector(5000,4000);s.statuses[3]=1
 assert(not bid(s));quiet(s)
end)
test('a different nearest river point excludes far home work',function()
 local s=scene();s.locations[1]=s.env.Vector(4500,-4100)
 assert(not bid(s));quiet(s)
end)
test('a tied nearest point does not invent a point-specific Rune claim',function()
 local s=scene();s.locations[1]=s.locations[3]
 assert(not bid(s));quiet(s)
end)
test('a closer actor taking another rune cannot block the home actor',function()
 local s=scene();local v=s.env.Vector;s.now=230
 s.locations[3],s.locations[1]=v(100,-200),v(5100,-200)
 s.bot.x,s.bot.y=2400,-2700;s.core.x,s.core.y=2800,-200;s.core.role='support';s.core.mode=7
 assert(bid(s));s.rune.Think();assert(s.actions[1][2]==s.locations[3])
end)
test('actual closer far Rune actor in the exclusive home region owns the task',function()
 local s=scene();local v=s.env.Vector;s.now=230
 s.locations[3],s.locations[1]=v(100,-200),v(5100,-200)
 s.bot.x,s.bot.y=2400,-2700;s.core.x,s.core.y=2000,-200;s.core.role='support';s.core.mode=7
 assert(not bid(s));quiet(s)
end)
test('an idle nearer support cannot reserve unaccepted long work',function()
 local s=scene();s.core.x,s.core.y=4000,-4000;s.core.role='support'
 assert(bid(s));s.rune.Think();assert(#s.actions==1)
end)
test('a local selected owner supersedes an approaching long task',function()
 local s=scene();s.core.x,s.core.y=800,-4660;s.core.role='support';s.core.mode=7
 assert(not bid(s));quiet(s)
end)
for _,mode in ipairs({2,4,8})do
 test('nearby lane core under actual pressure retains support: '..mode,function()
  local s=scene();s.env.BOT_MODE_TEAM_ROAM=8;s.core.mode=mode;s.core.recent=true
  assert(not bid(s));quiet(s)
 end)
end
test('HP alone is not a support or core travel veto',function()
 local s=scene();s.bot.hp,s.core.hp=20,20
 assert(bid(s));s.rune.Think();assert(#s.actions==1)
end)
test('an unpressured core attack does not permanently forbid coverage',function()
 local s=scene();s.core.mode=2;assert(bid(s))
end)
test('a distant same-lane core does not require an imaginary nearby cover',function()
 local s=scene();s.core.mode=4;s.core.recent=true;s.core.x,s.core.y=-4000,4000
 assert(bid(s))
end)
test('a fountain core is not a lane-cover obligation',function()
 local s=scene();s.core.mode=4;s.core.recent=true
 function s.core:DistanceFromFountain()return 20 end
 assert(bid(s))
end)
test('different lane pressure is not borrowed into this lane',function()
 local s=scene();s.core.mode=4;s.core.recent=true
 function s.core:GetAssignedLane()return 1 end
 assert(bid(s))
end)
for _,lock in ipairs({'queued','cast','using','channel','rooted','dead','stunned','attack','unsafe'})do
 test('ordinary action and danger gate protects '..lock,function()
  local s=scene()
  if lock=='queued'then s.bot.queued=1
  elseif lock=='stunned'then function s.bot:IsStunned()return true end
  elseif lock=='attack'then s.bot.action,s.bot.target=1,s.unit(5100,-4100)
  elseif lock=='unsafe'then s.unsafe=true
  else s.bot[lock]=true end
  assert(not bid(s));quiet(s)
 end)
end
test('the final Think rejects pressure arising after a proposal',function()
 local s=scene();assert(bid(s));s.core.mode=4;s.core.recent=true;quiet(s)
end)
for _,speed in ipairs({0,-1,0/0,math.huge,100})do
 test('unusable or too slow direct movement cannot authorize long work: '..tostring(speed),function()
  local s=scene();s.bot.speed=speed;assert(not bid(s));quiet(s)
 end)
end
test('proposal polling has neither lease nor path-query side effects',function()
 local s=scene();local requests=0;s.env.GeneratePath=function()requests=requests+1 end
 for i=1,20 do assert(bid(s))end
 assert(requests==0 and #s.actions==0);s.rune.OnEnd();assert(bid(s))
end)
test('polling and early arrival preserve the upcoming cycle and original deadline',function()
 local s=scene();expose(s);s.rune.Think();assert(deadline(s)==243)
 s.now=227;s.bot.x,s.bot.y=900,-4660
 for i=1,15 do assert(deadline(s)==243)end
 s.rune.Think();assert(s.actions[#s.actions][1]=='move')
 s.now=240;s.statuses[3]=1;s.rune.Think();assert(deadline(s)==243)
end)
test('availability after the probe cutoff cannot renew the long-work budget',function()
 local s=scene();s.rune.Think();s.now=244;s.statuses[3]=1
 assert(not bid(s));quiet(s)
end)
test('a visible rune also has an immutable 23 second maximum',function()
 local s=scene();expose(s);s.statuses[3]=1;s.rune.Think()
 local first=deadline(s);assert(first<=249)
 s.now=first+.01;assert(not bid(s));quiet(s)
end)
test('actual mode exit closes this coverage cycle without reopening from repeated bids',function()
 local s=scene();s.rune.Think();s.rune.OnEnd();s.rune.OnStart()
 assert(not bid(s));quiet(s)
 s.now=466;assert(bid(s));s.rune.Think();assert(#s.actions==2)
end)
test('death closes long work before same-cycle respawn',function()
 local s=scene();s.rune.Think();s.bot.dead=true;quiet(s)
 s.bot.dead=false;assert(not bid(s));quiet(s)
end)
test('a live safety release cannot reacquire the same coverage cycle',function()
 local s=scene();s.rune.Think();s.unsafe=true;quiet(s)
 s.unsafe=false;assert(not bid(s));quiet(s)
end)
test('ordinary local pickup is not restricted by the extra far-core guard',function()
 local s=scene();s.now=240;s.statuses[3]=1;s.bot.x,s.bot.y=620,-4660
 s.core.x,s.core.y=1100,-4660;s.core.mode=4;s.core.recent=true
 assert(bid(s));s.rune.Think();assert(s.actions[1][1]=='pickup')
end)
local function navScene(sync)
 local s=scene();expose(s);s.requests={}
 s.env.GeneratePath=function(a,z,zones,cb)
  assert(a.x==s.bot.x and a.y==s.bot.y and next(zones)==nil)
  local q={a=a,z=z,cb=cb};s.requests[#s.requests+1]=q
  if sync then sync(s,q)end
 end
 return s
end
local function longPath(s,q)
 local v=s.env.Vector
 -- First connector goes away from the goal but remains nearer than the
 -- full direct segment; internal distance is consistent with the nodes.
 local first=v(q.a.x,q.a.y+3000);local last=q.z
 local dx,dy=last.x-first.x,last.y-first.y
 return math.sqrt(dx*dx+dy*dy),{first,last}
end
test('a known synchronous detour that misses the fixed cutoff sends no move',function()
 local s=navScene(function(s,q)local length,p=longPath(s,q);q.cb(length,0,p)end)
 s.rune.Think();assert(#s.requests==1 and #s.actions==0)
 assert(not bid(s));quiet(s)
end)
test('an asynchronous over-budget path cannot issue from its callback or renew work',function()
 local s=navScene();s.rune.Think();assert(#s.requests==1 and #s.actions==1)
 s.now=226.2;local q=s.requests[1];local length,p=longPath(s,q);q.cb(length,0,p)
 assert(#s.actions==1);s.rune.Think();assert(#s.actions==1 and not bid(s))
end)
test('normal route confirmation keeps the original cutoff and one query',function()
 local s=navScene(function(s,q)q.cb(0,0,{q.z})end)
 s.rune.Think();assert(#s.requests==1 and deadline(s)==243)
 s.now=227;s.rune.Think();assert(#s.requests==1 and deadline(s)==243)
end)
for _,bad in ipairs({'missing','throw','invalid','late'})do
 test('unknown route is bounded without manufacturing arrival: '..bad,function()
  local s=navScene()
  if bad=='missing'then s.env.GeneratePath=nil
  elseif bad=='throw'then s.env.GeneratePath=function()error('unavailable')end
  elseif bad=='invalid'then s.env.GeneratePath=function(a,z,zones,cb)cb(-1,0,{})end end
  s.rune.Think();assert(#s.actions==1)
  if bad=='late'then s.now=230;local q=s.requests[1];q.cb(0,0,{q.z})end
  s.now=244;assert(not bid(s));quiet(s)
 end)
end
test('mode exit makes a late path result unable to resurrect the task',function()
 local s=navScene();s.rune.Think();s.rune.OnEnd();s.now=226.2
 local q=s.requests[1];q.cb(0,0,{q.z});assert(#s.actions==1)
 assert(not bid(s));quiet(s)
end)
test('actual replacement by a different selected point closes the former trip',function()
 local s=scene();s.rune.Think();s.now=227
 s.locations[1]=s.env.Vector(4500,-4100);s.statuses[1]=1
 s.rune.Think();assert(s.actions[#s.actions][2]==s.locations[1])
 s.statuses[1]=2;s.locations[1]=s.env.Vector(1180,-1216)
 assert(not bid(s));quiet(s)
end)
test('no foreign path or safety invocation is needed for public actor ranking',function()
 local s=scene();s.core.role='support';s.core.mode=7;s.core.x,s.core.y=5100,-4200
 s.core.GetHealth=function()error('foreign private health test')end
 s.core.GetMana=function()error('foreign private mana test')end
 s.env.GeneratePath=function()error('proposal path request')end
 assert(bid(s)and #s.actions==0)
end)
-- R396 support starts at240.267 while its native-Lane core remains
-- stunned239.733--241.533 and has current hero damage. No HP veto.
test('R396 controlled native-Lane core blocks the real far-bounty geometry',function()
 local s=scene();s.now=240.267;s.bot.x,s.bot.y,s.bot.speed=5970,-4079,285
 s.core.x,s.core.y,s.core.mode,s.core.recent,s.core.stunned=6277,-3516,1,true,true;s.statuses[3]=1
 assert(not bid(s));quiet(s)
end)
for _,control in ipairs({'stunned','hexed','nightmared','rooted'})do
 test('recently hit Lane core needs cover while '..control,function()
  local s=scene();s.core.recent=true;s.core[control]=true;assert(not bid(s));quiet(s)
 end)
 test('control without recent hero pressure does not veto far coverage: '..control,function()
  local s=scene();s.core[control]=true;assert(bid(s))
 end)
 test('new core control after proposal is rechecked before any command: '..control,function()
  local s=scene();assert(bid(s));s.core.recent=true;s.core[control]=true;quiet(s)
  s.core[control]=false;assert(bid(s),'proposal rejection must not spend a lease')
 end)
end
for _,recent in ipairs({false,true})do
 test('native evasive movement already owns cover: '..tostring(recent),function()
  local s=scene();s.env.BOT_MODE_EVASIVE_MANEUVERS=17;s.core.mode=17;s.core.recent=recent
  assert(not bid(s));quiet(s)
 end)
end
test('control arising during a trip closes this cycle without another Rune move',function()
 local s=scene();s.rune.Think();s.core.recent,s.core.stunned=true,true
 quiet(s);s.core.stunned=false;assert(not bid(s));quiet(s)
end)
test('controlled core does not disable ordinary contact pickup',function()
 local s=scene();s.now=240;s.statuses[3]=1;s.bot.x,s.bot.y=620,-4660
 s.core.x,s.core.y,s.core.recent,s.core.stunned=1100,-4660,true,true
 assert(bid(s));s.rune.Think();assert(s.actions[1][1]=='pickup')
end)
for _,where in ipairs({'different-lane','far-away','fountain'})do
 test('controlled core outside this cover obligation: '..where,function()
  local s=scene();s.core.recent,s.core.stunned=true,true
  if where=='different-lane'then function s.core:GetAssignedLane()return 1 end
  elseif where=='far-away'then s.core.x,s.core.y=-4000,4000
  else function s.core:DistanceFromFountain()return 20 end end
  assert(bid(s))
 end)
end

-- R406 native mode/action/geometry are recorded. recent=false is an isolated
-- contract counterexample: the original boolean was not logged in the replay.
test('R406 current uninjured short-retreat core prevents new far work',function()
 local s=scene();s.now=223.433;s.bot.x,s.bot.y,s.bot.speed=5361,-5053,285
 s.core.x,s.core.y,s.core.mode,s.core.action,s.core.recent=5926,-5352,16,2,false
 s.env.BOT_MODE_TEAM_ROAM=16
 assert(not bid(s));quiet(s)
end)
test('R406 current core retreat arising during actual trip stops the original writer',function()
 local s=scene();s.now=221.167;s.bot.x,s.bot.y,s.bot.speed=5937,-5199,285
 s.core.x,s.core.y=6285,-5314;assert(bid(s));s.rune.Think();assert(#s.actions==1)
 expose(s);local limit=deadline(s)
 s.now=223.433;s.bot.x,s.bot.y=5361,-5053;s.core.x,s.core.y=5926,-5352
 s.env.BOT_MODE_TEAM_ROAM=16;s.core.mode,s.core.action,s.core.recent=16,2,false
 quiet(s)
 s.core.mode=1;assert(not bid(s),'closed trip must not acquire another lease in the same cycle');quiet(s)
 assert(limit<=244,'original finite lease changed')
end)
for _,mode in ipairs({4,17})do
 test('current native withdrawal movement needs cover before first damage '..mode,function()
  local s=scene();s.env.BOT_MODE_EVASIVE_MANEUVERS=17;s.core.mode,s.core.action,s.core.recent=mode,2,false
  assert(not bid(s));quiet(s)
 end)
 test('stale withdrawal mode without movement or recent damage can release cover '..mode,function()
  local s=scene();s.env.BOT_MODE_EVASIVE_MANEUVERS=17;s.core.mode,s.core.action,s.core.recent=mode,0,false
  assert(bid(s));s.rune.Think();assert(#s.actions==1)
 end)
end
test('current hero attack before first received hit retains support',function()
 local s=scene();s.core.mode=2;s.core.target=s.unit(5500,-4200)
 function s.core.target:GetTeam()return 3 end
 assert(not bid(s));quiet(s)
end)
test('ordinary creep attack does not create a combat cover obligation',function()
 local s=scene();s.core.mode=2;s.core.target=s.unit(5500,-4200)
 function s.core.target:IsHero()return false end
 function s.core.target:GetTeam()return 3 end
 assert(bid(s))
end)
test('hidden attack target is not read for private identity or team',function()
 local s=scene();s.core.mode=2;s.core.target=s.unit(5500,-4200)
 function s.core.target:CanBeSeen()return false end
 function s.core.target:IsHero()error('hidden hero read')end
 function s.core.target:GetTeam()error('hidden team read')end
 assert(bid(s))
end)
test('ordinary healthy Lane movement remains available for far support work',function()
 local s=scene();s.core.mode,s.core.action=1,2;assert(bid(s))
end)
test('TeamRoam stale idle without current movement is not a phantom safety claim',function()
 local s=scene();s.env.BOT_MODE_TEAM_ROAM=16;s.core.mode,s.core.action=16,0;assert(bid(s))
end)
test('TeamRoam resource target is not borrowed as a no-target withdrawal',function()
 local s=scene();s.env.BOT_MODE_TEAM_ROAM=16;s.core.mode,s.core.action=16,2;s.core.target=s.unit(5500,-4200)
 assert(bid(s))
end)
test('current core work preserves ordinary contact pickup',function()
 local s=scene();s.now=240;s.statuses[3]=1;s.bot.x,s.bot.y=620,-4660
 s.core.x,s.core.y=1100,-4660;s.env.BOT_MODE_TEAM_ROAM=16;s.core.mode,s.core.action=16,2
 assert(bid(s));s.rune.Think();assert(s.actions[1][1]=='pickup')
end)
for _,where in ipairs({'different-lane','far-away','fountain','support','dead','illusion'})do
 test('current core work outside this obligation '..where,function()
  local s=scene();s.env.BOT_MODE_TEAM_ROAM=16;s.core.mode,s.core.action=16,2
  if where=='different-lane'then function s.core:GetAssignedLane()return 1 end
  elseif where=='far-away'then s.core.x,s.core.y=-4000,4000
  elseif where=='fountain'then function s.core:DistanceFromFountain()return 20 end
  elseif where=='support'then s.core.role='support'
  elseif where=='dead'then s.core.dead=true
  else function s.core:IsIllusion()return true end end
  assert(bid(s))
 end)
end
test('fresh core work after bid blocks the received first Think without an extra action',function()
 local s=scene();assert(bid(s));assert(#s.actions==0)
 s.env.BOT_MODE_TEAM_ROAM=16;s.core.mode,s.core.action=16,2
 quiet(s);s.core.mode=1;assert(bid(s),'unaccepted bid must not consume a coverage lease')
end)


test('creep attack target cannot mask a current visible hero intent',function()
 local s=scene();s.core.mode=2;s.core.target=s.unit(5500,-4200)
 function s.core.target:GetTeam()return 3 end
 local creep=s.unit(5450,-4200);function creep:IsHero()return false end
 function s.core:GetAttackTarget()return creep end
 assert(not bid(s));quiet(s)
end)
test('hero attack target cannot be masked by a current creep intent',function()
 local s=scene();s.core.mode=2;s.core.target=s.unit(5500,-4200)
 function s.core.target:IsHero()return false end
 local hero=s.unit(5450,-4200);function hero:GetTeam()return 3 end
 function s.core:GetAttackTarget()return hero end
 assert(not bid(s));quiet(s)
end)
test('hidden attack target cannot mask visible intent or expose private fields',function()
 local s=scene();s.core.mode=2;s.core.target=s.unit(5500,-4200)
 function s.core.target:GetTeam()return 3 end
 local hidden=s.unit(5450,-4200);function hidden:CanBeSeen()return false end
 function hidden:IsAlive()error('hidden life read')end
 function s.core:GetAttackTarget()return hidden end
 assert(not bid(s));quiet(s)
end)
test('dead visible hero target does not leave phantom combat cover',function()
 local s=scene();s.core.mode=2;s.core.target=s.unit(5500,-4200);s.core.target.dead=true
 function s.core.target:GetTeam()return 3 end
 assert(bid(s))
end)
test('friendly hero target does not create enemy combat cover',function()
 local s=scene();s.core.mode=2;s.core.target=s.unit(5500,-4200)
 function s.core.target:GetTeam()return 2 end
 assert(bid(s))
end)

-- R407: the original frame logs action 6 and a Tango submission, but
-- not the IsUsingAbility bit. Vary that bit and the native handle here.
local function probeWithItem()
 local s=scene();expose(s)
 s.now=225.067;s.bot.x,s.bot.y=4460,-6610;s.bot.speed=285
 s.statuses[3]=2
 assert(bid(s));s.rune.Think()
 assert(#s.actions==1 and s.actions[1][1]=='move')
 s.now=232.667;s.bot.x,s.bot.y=3068,-4993;s.bot.mode=7
 s.bot.using=true;s.bot.action=6
 s.active={name='item_tango',IsNull=function(self)return self.removed end,
  GetName=function(self)assert(not self.removed);return self.name end}
 s.bot.GetCurrentActiveAbility=function()return s.active end
 return s
end
test('R407 active tree keeps the original probe without interrupting the item',function()
 local s=probeWithItem()
 assert(bid(s) and deadline(s)==243,'active recovery deleted an admitted journey')
 quiet(s);assert(#s.actions==1)
 s.now=232.867;s.bot.using=false;s.bot.action=0;s.active=nil
 assert(bid(s) and deadline(s)==243);s.rune.Think()
 assert(#s.actions==2 and s.actions[2][1]=='move' and s.actions[2][2]==s.locations[3])
 s.now=242;s.bot.x,s.bot.y=615,-4660;s.statuses[3]=1;s.rune.Think()
 assert(#s.actions==3 and s.actions[3][1]=='pickup')
end)
test('shared tree has the same non-writing hold',function()
 local s=probeWithItem();s.active.name='item_tango_single';assert(bid(s));quiet(s)
end)
test('repeated polling neither writes nor extends the deadline',function()
 local s=probeWithItem();for i=1,8 do assert(deadline(s)==243);quiet(s)end
 s.now=234.5;assert(not bid(s));quiet(s)
end)
test('R407 mode change while healing closes original coverage',function()
 local s=probeWithItem();assert(bid(s));s.rune.OnEnd()
 s.bot.using=false;s.bot.action=0;assert(not bid(s));quiet(s)
end)
test('R407 actual deny still supersedes a far trip',function()
 local s=probeWithItem();s.bot.using=false;s.bot.action=1;s.bot.target=s.unit(3050,-4980)
 assert(not bid(s));s.rune.OnEnd();s.bot.target=nil;s.bot.action=0;assert(not bid(s))
end)
test('action six with no active use is not a stale item lock',function()
 local s=probeWithItem();s.bot.using=false;s.active=nil;assert(bid(s))
end)
test('a fresh far bid cannot borrow an active tree',function()
 local s=probeWithItem();s:reload();assert(not bid(s));quiet(s)
end)
test('a foreign actor with an active item gets no exception',function()
 local s=probeWithItem();s.core.role='support';s.core.mode=7;s.core.using=true
 s.core.x,s.core.y=2700,-4900;s.core.GetCurrentActiveAbility=function()error('foreign item read')end
 assert(bid(s));quiet(s)
end)
for _,case in ipairs({
 {'unsafe',function(s)s.unsafe=true end},
 {'channel',function(s)s.bot.channel=true end},
 {'queue',function(s)s.bot.queued=1 end},
 {'retreat mode',function(s)s.bot.mode=4 end},
 {'no handle',function(s)s.active=nil end},
 {'null handle',function(s)s.active.removed=true end},
 {'other ability',function(s)s.active.name='shadow_shaman_ether_shock'end},
 {'other item',function(s)s.active.name='item_tpscroll'end},
 {'root',function(s)s.bot.rooted=true end},
 {'stun',function(s)s.bot.stunned=true end},
 {'unreachable',function(s)s.bot.speed=150 end},
 {'expired',function(s)s.now=244 end},
 {'core current work',function(s)
   s.env.BOT_MODE_TEAM_ROAM=16;s.core.mode=16;s.core.action=2;s.core.x,s.core.y=3100,-4900 end},
 {'visible but original deadline unreachable',function(s)s.statuses[3]=1;s.bot.speed=150 end},
 {'no item observation API',function(s)s.bot.GetCurrentActiveAbility=nil end},
 {'time before original start',function(s)s.now=224.9 end},
 {'new point',function(s)s.locations[3]=s.env.Vector(700,-4650)end},
 {'not Rune',function(s)s.bot.mode=1 end},
 {'after spawn',function(s)s.now=240.1;s.bot.x,s.bot.y=615,-4660;s.statuses[3]=1 end},
})do
 test('busy actor does not retain an ineligible probe: '..case[1],function()
  local s=probeWithItem();case[2](s);assert(not bid(s));quiet(s)
 end)
end

test('active Tango cast keeps the same bounded probe but no writer',function()
 local s=probeWithItem();s.bot.using=false;s.bot.cast=true;assert(bid(s));quiet(s)
end)
test('local acquisition still excludes all item users',function()
 local s=scene();s.bot.x,s.bot.y=1400,-4660;s.statuses[3]=1;s.rune.Think();assert(#s.actions==1)
 s.bot.mode=7;s.bot.using=true;s.bot.GetCurrentActiveAbility=function()error('must not inspect item during acquisition')end
 assert(not bid(s));quiet(s)
end)
-- R409. Action 6 alone does not prove the active handle at 486.033.
-- Replay the two observations as separate inputs, then vary each gate.
local function approachWithItem()
 local s=scene();expose(s);s.now=485.767
 s.bot.mode=7;s.bot.x,s.bot.y=5063.542,-5920.177;s.bot.speed=325
 s.core.x,s.core.y=5668,-6073;s.statuses[3]=1
 s.env.IsLocationVisible=function()return s.visible==true end
 assert(bid(s));s.rune.Think()
 assert(#s.actions==1 and s.actions[1][1]=='move' and s.actions[1][2]==s.locations[3])
 s.limit=deadline(s);assert(math.abs(s.limit-503.052)<.01)
 s.now=486.033;s.bot.x,s.bot.y=4978,-5917;s.bot.action=6;s.bot.using=true
 s.active={name='item_tango',IsNull=function(self)return self.removed end,
  GetName=function(self)assert(not self.removed);return self.name end}
 s.bot.GetCurrentActiveAbility=function()return s.active end
 return s
end
for _,status in ipairs({0,1,2})do
 test('R409 admitted approach during healing, hidden status '..status,function()
  local s=approachWithItem();s.statuses[3]=status
  for i=1,4 do assert(bid(s) and deadline(s)==s.limit);quiet(s)end
  s.now=487.267;s.bot.using=false;s.bot.action=0;s.active=nil;s.bot.x=4620
  assert(deadline(s)==s.limit);s.rune.Think()
  assert(#s.actions==2 and s.actions[2][1]=='move' and s.actions[2][2]==s.locations[3])
  s.now=502.9;s.bot.x,s.bot.y=610,-4660;s.visible=true;s.statuses[3]=1
  s.rune.Think();assert(#s.actions==3 and s.actions[3][1]=='pickup')
 end)
end
test('R409 shared tango cast with visible bounty',function()
 local s=approachWithItem();s.active.name='item_tango_single';s.visible=true
 s.bot.using=false;s.bot.cast=true;assert(bid(s));quiet(s)
end)
test('R409 missing active bit is not itself a lock',function()
 local s=approachWithItem();s.bot.using=false;s.active=nil;assert(bid(s))
end)
test('R409 item cannot revive an ended trip',function()
 local s=approachWithItem();s.rune.OnEnd();s.bot.using=false;s.bot.action=0;assert(not bid(s));quiet(s)
end)
test('R409 do not resume after a native pickup submission',function()
 local s=approachWithItem();s.bot.using=false;s.bot.action=0
 s.now=501;s.bot.x,s.bot.y=620,-4660;s.rune.Think();assert(s.actions[2][1]=='pickup')
 s.bot.x=700;s.bot.action=6;s.bot.using=true;assert(not bid(s));quiet(s)
end)
for _,case in ipairs({
 {'fresh bid',function(s)s:reload()end},
 {'unsafe',function(s)s.unsafe=true end},
 {'cover',function(s)s.core.mode=4 end},
 {'queued',function(s)s.bot.queued=1 end},
 {'casting other item',function(s)s.active.name='item_tpscroll'end},
 {'casting spell',function(s)s.active.name='shadow_shaman_shackles'end},
 {'missing handle',function(s)s.active=nil end},
 {'invalid handle',function(s)s.active.removed=true end},
 {'wrong mode',function(s)s.bot.mode=1 end},
 {'too slow',function(s)s.bot.speed=244 end},
 {'expired',function(s)s.now=503.2;s.bot.x,s.bot.y=695,-4660 end},
 {'contact',function(s)s.bot.x,s.bot.y=620,-4660 end},
 {'visible missing',function(s)s.statuses[3]=2;s.visible=true end},
 {'visible unknown',function(s)s.statuses[3]=0;s.visible=true end},
 {'no vision API and unknown',function(s)s.statuses[3]=0;s.env.IsLocationVisible=nil end},
 {'deny',function(s)s.bot.action=1;s.bot.target=s.unit(5000,-5900)end},
 {'another point',function(s)s.locations[3]=s.env.Vector(690,-4660)end},
 {'rooted',function(s)s.bot.rooted=true end},
 {'channeling',function(s)s.bot.channel=true end},
 {'stunned',function(s)s.bot.stunned=true end},
})do
 test('R409 release busy approach: '..case[1],function()
  local s=approachWithItem();case[2](s);assert(not bid(s));quiet(s)
 end)
end
-- Use a bent two-segment path with measured length. Only the length
-- and the initial approach geometry are taken from R412.
local function bent(s,q,length)
 local dx,dy=q.z.x-q.a.x,q.z.y-q.a.y
 local d=math.sqrt(dx*dx+dy*dy);local k=math.sqrt(length*length-d*d)/(2*d)
 local mid=s.env.Vector(q.a.x+dx/2-dy*k,q.a.y+dy/2+dx*k)
 q.cb(length,0,{q.a,mid,q.z})
end
local function directTrip(length)
 local s=navScene();s.now=480.1;s.statuses[3]=1
 s.bot.x,s.bot.y,s.bot.speed,s.bot.mode=4893,-6166,330,7
 assert(bid(s));s.rune.Think();s.initial=deadline(s)
 assert(#s.requests==1 and #s.actions==1);s.now=480.3
 bent(s,s.requests[1],length);assert(deadline(s)==s.initial)
 s.rune.Think();return s
end
test('R412 one measured route keeps the pickup margin',function()
 local s=directTrip(5076.2);local cutoff=480.1+5076.2/330+3
 assert(math.abs(deadline(s)-cutoff)<.001 and #s.requests==1)
 s.now=497;s.bot.x,s.bot.y=1035,-4723
 assert(bid(s));s.rune.Think();assert(s.actions[#s.actions][1]=='move')
 s.now=498.32;s.bot.x,s.bot.y=606,-4660;s.rune.Think()
 assert(s.actions[#s.actions][1]=='pickup')
end)
test('R412 expired route cannot be refreshed by polling or another callback',function()
 local s=directTrip(5076.2);local limit=deadline(s)
 bent(s,s.requests[1],5500)
 for i=1,8 do s.now=s.now+1;assert(deadline(s)==limit);s.rune.Think()end
 s.now=limit+.01;assert(not bid(s));quiet(s);assert(#s.requests==1)
end)
test('R412 measured path inside twenty seconds can exceed the straight estimate',function()
 local s=directTrip(6400);assert(bid(s)and deadline(s)<=503.1 and deadline(s)>502)
end)
test('R412 excessive path releases without another move',function()
 local s=directTrip(6670);assert(#s.actions==1 and not bid(s));quiet(s)
end)
test('R412 withdrawal still cancels a measured approach',function()
 local s=directTrip(5076.2);s.unsafe=true;assert(not bid(s));quiet(s)
end)
test('R412 a confirmed probe cannot buy a second route budget',function()
 local s=navScene();s.rune.Think();assert(deadline(s)==243)
 s.now=240.1;s.bot.x,s.bot.y=1200,-4660;s.statuses[3]=1
 s.rune.Think();assert(#s.requests==2)
 bent(s,s.requests[2],710);s.now=240.3;s.rune.Think();assert(deadline(s)==243)
end)
-- R413: a 41-node route was 5764.29 including connectors. At 285
-- the arrival 241.693 was still inside the original 243 probe window.
local function probeRoute(start,length)
 local s=navScene();s.now=start;s.bot.mode=7;s.bot.speed=285
 s.bot.x,s.bot.y=5917.714,-4620.020
 assert(bid(s));s.rune.Think();assert(#s.requests==1 and deadline(s)==243)
 s.now=start+.2;bent(s,s.requests[1],length)
 assert(#s.actions==1);s.rune.Think();return s
end
test('R413 pre-spawn route can use the remaining public window',function()
 local s=probeRoute(221.467,5764.287)
 assert(bid(s)and #s.actions==2 and deadline(s)==243)
 s.now=239.9;s.bot.x,s.bot.y=1105,-4660
 assert(bid(s)and deadline(s)==243);s.rune.Think()
 s.now=241.7;s.statuses[3]=1;s.bot.x=610
 assert(deadline(s)==243);s.rune.Think()
 assert(s.actions[#s.actions][1]=='pickup')
end)
test('R413 same route after late departure cannot meet the spawn cutoff',function()
 local s=probeRoute(222.9,5764.287)
 assert(not bid(s)and #s.actions==1);quiet(s)
end)
test('R413 additional probe scans do not grant a new deadline',function()
 local s=probeRoute(221.467,5764.287)
 for i=1,5 do assert(deadline(s)==243);s.rune.Think()end
 assert(#s.requests==1);s.now=243.01;s.bot.x=620;s.bot.y=-4660
 assert(not bid(s));quiet(s)
end)
test('R413 same trip is rejected when already acquiring and over walk budget',function()
 local s=directTrip(20.22557*330)
 assert(not bid(s)and #s.actions==1);quiet(s)
end)
test('R413 explicit danger still releases the earlier probe',function()
 local s=probeRoute(221.467,5764.287)
 assert(bid(s));s.unsafe=true;assert(not bid(s));quiet(s)
end)
for _,e in ipairs(errors)do print(e)end
print('Home bounty bounded coverage: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'bounded home-bounty coverage regression')
