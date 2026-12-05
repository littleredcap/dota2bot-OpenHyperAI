-- Real resource picker/qualifier, plus real selected Roam/action-owner consumer.
-- Enemy risk and future health inputs are explicit fixtures, not replay claims.
local function read(path)
 local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function section(s,a,z)
 local i=assert(s:find(a,1,true));return s:sub(i,assert(s:find(z,i+#a,true))-1)
end
local source=read('tests/test_native_side_critical_shot.lua')
local head=source:sub(1,assert(source:find('\ndo\n',1,true))-1)
local a=assert(source:find('local function nativeAwayScene()',1,true))
local z=assert(source:find('\ndo\n',a,true))
local realScene=assert(loadstring(head..'\n'..source:sub(a,z-1)..'\nreturn nativeAwayScene'))()
local Resource=dofile('bots/FunLib/native_side_resource.lua')
local checks=0
local function check(v,why)checks=checks+1;assert(v,why)end
local function realContact()
 local s=realScene();local b,j,e=s.bot,s.j,s.engine
 s.enemies={};s.near.hp=282;s.near.loc=s.env.Vector(-150,0)
 s.allied[1].loc=s.env.Vector(-100,0);s.allied[2].loc=s.env.Vector(-140,0)
 b.mode=e.BOT_MODE_ROAM
 local point=b:GetLocation()
 local order=j.IssueOwnedAction(b,'native-side-stage','Action_MoveToLocation',point)
 local t={kind='stage',purpose='ordinary-setup',lane=s.lane,point=point,target=s.near,order=order,expires=s.now+1}
 b.ohaNativeSideLaneTask=t;s.task=t
 return s
end
local function plan(s,audit)return Resource.Plan(s.j,s.engine,s.bot,s.lane,s.enemies,nil,s.task,audit)end
do
 local s=realContact();local before=#s.orders
 local d=s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.near,s.task.point,nil,s.enemies,'lane-setup')
 check(d.allow and d.clock==s.now,'the actual complete model grants this safe contact fixture')
 local offer=plan(s,{})
 check(offer and offer.contact==true and not offer.finish,'safe nonlethal contact must retain the existing finite resource owner')
 check(offer.point==s.task.point and offer.target==s.near and #s.orders==before,'contact observation is read-only and preserves the literal original point')
end
for _,kind in ipairs({'danger','unknown-risk','unknown-effects','low-health','hidden','dead','deadline','new-order',
 'foreign-task','foreign-lane','foreign-mode','rejoin','pressure-rear','screen','tower-shot','off','queue','cast','tp','windup',
 'stale','wrong-point','wrong-target','rear-qualification','blocked-path','unseen-path','missing-point'})do
 local s=realContact();local b,j=s.bot,s.j
 if kind=='danger'then s.harm=600
 elseif kind=='unknown-risk'then s.heroMissing=true
 elseif kind=='unknown-effects'then b.mods.modifier_warlock_fatal_bonds=true
 elseif kind=='low-health'then b.hp=300
 elseif kind=='hidden'then s.near.hidden=true
 elseif kind=='dead'then s.near.hp=0;s.near.dead=true;s.near.invalid=true
 elseif kind=='deadline'then s.now=s.task.expires
 elseif kind=='new-order'then j.IssueOwnedAction(b,'new-duty','Action_MoveToLocation',s.env.Vector(700,0))
 elseif kind=='foreign-task'then b.ohaNativeSideLaneTask={}
 elseif kind=='foreign-lane'then s.task.lane=1
 elseif kind=='foreign-mode'then b.mode=1
 elseif kind=='rejoin'then s.task.kind='rejoin'
 elseif kind=='missing-point'then s.task.point=nil
 elseif kind=='pressure-rear'or kind=='screen'or kind=='tower-shot'then s.task.purpose=kind
 elseif kind=='off'then j.Customize.TestSideLaneCreepApproach=false
 elseif kind=='queue'then s.queued=1
 elseif kind=='cast'then b.casting=true
 elseif kind=='tp'then b.mods.modifier_teleporting=true
 elseif kind=='windup'then b.attacking=true;b.target=s.near
 elseif kind=='blocked-path'then s.blockedAt=function()return true end
 elseif kind=='unseen-path'then s.unknownAt=function()return true end
 elseif kind=='stale'or kind=='wrong-point'or kind=='wrong-target'or kind=='rear-qualification'then
  local qualify=j.QualifyLaneCreepApproach
  j.QualifyLaneCreepApproach=function(...)
   local d=qualify(...)
   if kind=='stale'then d.clock=s.now-.1
   elseif kind=='wrong-point'then d.point=s.env.Vector(999,0)
   elseif kind=='wrong-target'then d.target=s.other
   else d.evaluated.pressureRear=true end
   return d
  end
 end
 local before=#s.orders;local offer=plan(s,{})
 check(not offer or not offer.contact,'no retained contact for '..kind)
 check(#s.orders==before,'contact rejection is read-only: '..kind)
end
do
 local s=realContact();s.near.hp=30
 local offer=plan(s,{})
 check(offer and offer.kind=='shot'and offer.target==s.near and offer.purpose=='resource-contact-last-hit',
  'an actual ready uncontested ordinary last hit keeps collection with the existing owner')
 s.j.GetLaningLastHitTarget=function()return nil,false,true end
 offer=plan(s,{})
 check(offer and offer.finish=='resource-contact'and not offer.contact,
  'a native resource reservation cannot be displaced by optional contact time')
 s=realContact();s.near.hp=30;s.enemies={s.enemy}
 offer=plan(s,{})
 check(offer and offer.kind=='shot'and offer.target==s.near,
  'the real picker and full risk model can mature contact into the original contested shot')
end
-- Reuse production consumers without asserting that their API doubles prove
-- native engine behavior. These assertions check ownership, not future motion.
local block=section(source,'local fixture,selectRoam=', '\nfor _,side in ipairs({1,3})do')
local context=setmetatable({read=read,section=section,check=check,
 yes=function()return true end,no=function()return false end,
 prefix=function(path,result)
  local s=read(path);return assert(loadstring(s:sub(1,assert(s:find('\ndo\n',1,true))-1)..'\nreturn '..result))()
 end},{__index=_G})
local dispatchScene,selectRoam=setfenv(assert(loadstring(block..'\nreturn dispatchScene,selectRoam')),context)()
local function selectedContact(side,arrived)
 local s=dispatchScene();local j,b=s.env.J,s.bot;s.assigned=side;s.mode=6;s.pos=arrived and 100 or 80
 s.creep.GetLocation=function()return 180 end
 s.nonlethal=true
 j.GetLaningLastHitTarget=function()if not s.nonlethal then return s.creep,false end end
 j.QualifyLaneCreepApproach=function(_,_,target,point,_,_,purpose)
  return {allow=s.safe,kind='in-range',target=target,point=point,clock=s.now,evaluated={}}
 end
 local order=j.IssueOwnedAction(b,'native-side-stage','Action_MoveToLocation',100)
 local task={kind='stage',purpose='ordinary-setup',lane=side,point=100,target=s.creep,order=order,expires=s.now+1}
 b.ohaNativeSideLaneTask=task;s.task=task
 return s
end
for _,side in ipairs({1,3})do for _,arrived in ipairs({false,true})do
 local s=selectedContact(side,arrived);local task=s.task;local count=#s.commands
 selectRoam(s)
 check(s.bot.ohaNativeSideLaneTask==task and task.expires==s.now+1 and #s.commands==count,
  'contact and arrived share the same finite owner without Clear, Move or early Attack')
 s.now=s.now+.2;selectRoam(s)
 check(s.bot.ohaNativeSideLaneTask==task and #s.commands==count,'repeated contact does not renew or submit')
 s.nonlethal=false;s.now=s.now+.1;selectRoam(s)
 local shot=s.bot.ohaNativeSideLaneTask
 check(shot and shot.kind=='shot'and #s.commands==count+1 and s.commands[#s.commands][1]=='attack',
  'a matured original picker window transfers to exactly one original shot')
 s.last=s.now+.1;s.handoff.Think(s.bot)
 check(not s.bot.ohaNativeSideLaneTask,'real release relinquishes the shot owner')
end end
for _,kind in ipairs({'deadline','unsafe','new-order','queue','cast','tp','windup','pressure'})do
 local s=selectedContact(3,true);local count=#s.commands
 if kind=='deadline'then s.now=s.task.expires
 elseif kind=='unsafe'then s.safe=false
 elseif kind=='new-order'then s.env.J.IssueOwnedAction(s.bot,'new-duty','Action_MoveToLocation',-900);count=#s.commands
 elseif kind=='queue'then s.queued=1
 elseif kind=='cast'then s.channel=true
 elseif kind=='tp'then s.teleport=true
 elseif kind=='windup'then s.windup=true;s.action=3;s.target=s.creep
 elseif kind=='pressure'then s.pressure=true end
 s.handoff.Think(s.bot)
 check(not s.bot.ohaNativeSideLaneTask or kind=='queue'or kind=='cast'or kind=='tp'or kind=='windup',
  'contact yields to existing terminal and protected conditions: '..kind)
 for i=count+1,#s.commands do check(s.commands[i][1]~='attack'and s.commands[i][1]~='move','no new resource order for '..kind)end
 if kind=='new-order'or kind=='queue'or kind=='cast'or kind=='tp'or kind=='windup'then
  check(#s.commands==count,'new or protected action is not cleared: '..kind)
 end
end
print('PASS: '..checks..' finite ordinary resource contact checks')
