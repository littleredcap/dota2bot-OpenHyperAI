local fixture=dofile('tests/baseline/rune_fixture.lua')
local function scene(id)
 local s=fixture();local e=s.env
 e.BOT_MODE_RUNE=7
 s.now=240
 s.locations={[0]=e.Vector(5000,5000),[1]=e.Vector(7000,5000),[2]=e.Vector(-5000,-5000),[3]=e.Vector(-7000,-5000)}
 s.locations[id]=e.Vector(0,0);s.statuses={[0]=2,[1]=2,[2]=2,[3]=2};s.statuses[id]=1
 s.bot.x,s.bot.y=600,0
 e.GetTeamPlayers=function()return{0,1}end
 s.other=s.unit(300,0);s.allies={s.bot,s.other}
 local role={GetRuneActionTime=function()return 15 end,CanBeSafeLaneCarry=function(name)return name=='npc_dota_hero_skeleton_king'end}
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
 s:reload()
 return s
end
local passed,failed=0,{}
local function test(name,fn)local ok,why=pcall(fn);if ok then passed=passed+1 else failed[#failed+1]=name..': '..tostring(why)end end
test('a closer channeling ally cannot strand an available bounty',function()
 local s=scene(2);s.other.channel=true
 assert(s.rune.GetDesire()>0,'busy closest actor blocked the available executor')
 s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='move')
end)
test('a nearby carry does not veto the ready mid and create mutual refusal',function()
 local s=scene(0)
 function s.bot:GetAssignedLane()return 2 end
 function s.other:GetAssignedLane()return 3 end
 function s.other:GetUnitName()return'npc_dota_hero_skeleton_king'end
 assert(s.rune.GetDesire()>0,'mid vetoed by carry while carry would yield to mid')
end)
local function bid(s)return s.rune.GetDesire()>0 end
local function mode(u,m,d)
 function u:GetActiveMode()return m end
 function u:GetActiveModeDesire()return d or .9 end
end
local guards={
 {'channeling',function(s,u)u.channel=true end},
 {'casting',function(s,u)u.cast=true end},
 {'using',function(s,u)u.using=true end},
 {'queued unrelated action',function(s,u)u.queued=1 end},
 {'stunned',function(s,u)function u:IsStunned()return true end end},
 {'nightmared',function(s,u)function u:IsNightmared()return true end end},
 {'dead',function(s,u)u.dead=true end},
 {'illusion',function(s,u)function u:IsIllusion()return true end end},
 {'uncontrollable human',function(s,u)function u:IsBot()return false end end},
 {'tempest double',function(s,u)function u:HasModifier(m)return m=='modifier_arc_warden_tempest_double'end end},
 {'rooted outside contact',function(s,u)u.rooted=true end},
 {'attacking',function(s,u)u.action,u.target=1,s.unit(350,0)end},
 {'urgent retreat',function(s,u)mode(u,4,.9)end},
 {'recently hurt in retreat',function(s,u)mode(u,4,.5);function u:WasRecentlyDamagedByAnyHero()return true end end},
 {'targeted by visible enemy',function(s,u)local enemy=s.unit(350);enemy.target=u;function u:GetNearbyHeroes()return {enemy}end end},
 {'shadow fade',function(s,u)function u:HasModifier(m)return m=='modifier_item_shadow_amulet_fade'end end},
}
for _,row in ipairs(guards)do
 test('available alternative when nearer actor is '..row[1],function()
  local s=scene(2);row[2](s,s.other);assert(bid(s));assert(#s.actions==0)
  s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='move')
 end)
 test('same actor qualification rejects self '..row[1],function()
  local s=scene(2);s.other.dead=true;row[2](s,s.bot)
  assert(not bid(s) and #s.actions==0);s.rune.Think();assert(#s.actions==0)
 end)
end
test('ready closer actor still wins an ordinary bounty',function()
 local s=scene(2);mode(s.other,7);assert(not bid(s)and#s.actions==0)
end)
test('low HP is not an independent bounty exclusion',function()
 local s=scene(2);s.bot.hp=20;s.other.dead=true
 assert(bid(s));s.rune.Think();assert(#s.actions==1)
end)
test('queued movement owned by current Rune mode keeps the actor',function()
 local s=scene(2);mode(s.other,7);s.other.queued=1;s.other.action=2
 assert(not bid(s)and#s.actions==0)
end)
test('queued movement owned by our Rune mode waits instead of clearing',function()
 local s=scene(2);s.other.dead=true;mode(s.bot,7);s.bot.queued=1;s.bot.action=2
 assert(bid(s));s.rune.Think();assert(#s.actions==0)
end)
test('a ready pickup at contact keeps its committed owner',function()
 local s=scene(0);mode(s.other,7);s.other.action=3;s.other.x=40
 function s.other:GetAssignedLane()return 3 end
 assert(not bid(s)and#s.actions==0)
end)
test('mid has one priority over a ready nearer safe-lane carry',function()
 local s=scene(0)
 function s.other:GetAssignedLane()return 3 end
 function s.other:GetUnitName()return'npc_dota_hero_skeleton_king'end
 assert(bid(s));s.rune.Think();assert(#s.actions==1)
end)
test('busy mid yields power rune to the available carry',function()
 local s=scene(0);s.other.channel=true
 function s.bot:GetAssignedLane()return 3 end
 function s.bot:GetUnitName()return'npc_dota_hero_skeleton_king'end
 assert(bid(s))
end)
test('ready mid wins when the caller is the nearer carry',function()
 local s=scene(0);mode(s.other,7);s.bot.x,s.other.x=200,600
 function s.bot:GetAssignedLane()return 3 end
 function s.bot:GetUnitName()return'npc_dota_hero_skeleton_king'end
 assert(not bid(s))
end)
test('a distant mid has no artificial priority beyond the original radius',function()
 local s=scene(0);mode(s.other,7);s.bot.x,s.other.x=1000,1300
 function s.bot:GetAssignedLane()return 1 end
 assert(bid(s))
end)
test('rooted actor at contact can finish a pickup',function()
 local s=scene(2);s.bot.x=40;s.bot.rooted=true;s.other.dead=true
 assert(bid(s));s.rune.Think();assert(s.actions[1][1]=='pickup')
end)
test('all actors unavailable means no invented task or command',function()
 local s=scene(2);s.other.channel=true;s.bot.cast=true
 assert(not bid(s));s.rune.Think();assert(#s.actions==0)
end)
test('the chosen actor becoming busy is rejected by the original Think',function()
 local s=scene(2);s.other.dead=true;assert(bid(s));s.bot.channel=true
 s.rune.Think();assert(#s.actions==0)
end)
test('a new available closer ally can take the next decision',function()
 local s=scene(2);s.other.dead=true;assert(bid(s))
 s.other.dead=false;mode(s.other,7);s.rune.Think();assert(#s.actions==0)
end)
test('proposal polling never submits a movement or clears queues',function()
 local s=scene(2);s.other.channel=true
 for i=1,5 do assert(bid(s))end
 assert(#s.actions==0)
end)
test('no teammate private path or safety-controller mutation',function()
 local s=scene(2);s.other.channel=true
 s.other.GetCurrentMovementSpeed,s.other.GetHealth,s.other.GetMana=function()error('foreign path/health/mana query')end,function()error('foreign health')end,function()error('foreign mana')end
 assert(bid(s)and#s.actions==0)
end)
test('an idle nearer actor cannot reserve a task it never accepted',function()
 local s=scene(2);assert(bid(s));s.rune.Think();assert(#s.actions==1)
end)
test('an active nearer Rune actor owns the next callback',function()
 local s=scene(2);mode(s.other,7);assert(not bid(s))
 mode(s.other,1);assert(bid(s));s.rune.Think();assert(#s.actions==1)
end)
test('private rejection of an idle mid cannot strand a support',function()
 local s=scene(0);s.bot.x,s.other.x=800,300
 function s.bot:GetAssignedLane()return 1 end
 assert(bid(s))
end)
test('two selected actors break a tie by stable player ID',function()
 local s=scene(2);s.bot.x,s.other.x=600,600;mode(s.bot,7);mode(s.other,7)
 assert(bid(s))
 local z=scene(2);z.bot.x,z.other.x=600,600;mode(z.bot,7);mode(z.other,7)
 z.env.GetTeamPlayers=function()return {20,10}end;z:reload();assert(not bid(z))
end)
test('actual claimant becoming busy releases on live recheck',function()
 local s=scene(2);mode(s.other,7);assert(not bid(s))
 s.other.channel=true;assert(bid(s));s.rune.Think();assert(#s.actions==1)
end)
test('unrelated queued move cannot retain a Rune claim',function()
 local s=scene(2);mode(s.other,7);s.other.queued=1;assert(not bid(s))
 mode(s.other,1);assert(bid(s))
end)
for _,queue in ipairs({0,1})do
 test('native Item contact pickup is a real claim, queue '..queue,function()
  local s=scene(0);s.other.x,s.other.action,s.other.queued=40,3,queue;mode(s.other,21)
  function s.other:GetAssignedLane()return 3 end
  assert(not bid(s)and#s.actions==0)
 end)
end
test('a nearby human is respected even after a bot in the roster',function()
 local s=scene(2);s.other.x=1900
 s.env.IsPlayerBot=function(id)return id==0 end
 function s.other:IsBot()return false end
 assert(not bid(s)and#s.actions==0)
end)
for _,normal in ipairs({false,true})do
 test('human ping reservation checks every roster slot,normal '..tostring(normal),function()
  local s=scene(2);s.other.x=3000
  s.env.IsPlayerBot=function(id)return id==0 end
  function s.other:IsBot()return false end
  function s.other:GetMostRecentPing()return {normal_ping=normal,location=s.locations[2],time=s.env.GameTime()}end
  assert(bid(s)==normal and #s.actions==0)
 end)
end
test('hidden enemy attack target is never queried for a teammate',function()
 local s=scene(2);mode(s.other,7)
 local enemy=s.unit(350);function enemy:CanBeSeen()return false end
 function enemy:GetAttackTarget()error('hidden enemy target')end
 function s.other:GetNearbyHeroes()return{enemy}end
 assert(not bid(s)and#s.actions==0)
end)
for _,err in ipairs(failed)do print(err)end
print('Rune actor ownership: '..passed..' passed, '..#failed..' failed')
assert(#failed==0,'rune actor ownership regression')
