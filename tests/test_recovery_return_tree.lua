-- R252 3:32.77: production item admission, real action receipts and selected
-- native-side executor. Queue/position changes are explicit API boundaries.
local function read(path)
 local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function cut(s,a,z)
 local i=assert(s:find(a,1,true),a);return s:sub(i,assert(s:find(z,i+#a,true),z)-1)
end
local count=0
local function check(v,why)count=count+1;assert(v,why)end
local production=read('bots/FunLib/jmz_func.lua')
local transition=read('tests/test_recovery_tree_transition.lua')
local originalScene=assert(loadstring(transition:sub(1,assert(transition:find('\ndo\n',1,true))-1)..'\nreturn scene'))()
do
 local s,b,J,e,bid=originalScene('items')
 s.now,s.mode,s.action,s.hp,s.maxHealth,s.queue=212.77,3,2,534/860,860,{}
 e.BOT_MODE_ROAM=3;J.Customize.NativeSideLaneTaskHandoff=true
 b.ohaNativeSideLaneHandoff=true;b.IsRooted=function()return false end
 b.ohaSideRecoveryTransit=nil
 local order=assert(J.IssueOwnedAction(b,'native-side-rejoin','Action_MoveToLocation',4137))
 s.original=s.stack[1]
 local task={kind='rejoin',recoveryReturn=true,lane=b:GetAssignedLane(),createdAt=211.97,
  order=order,point=4137,arrivalRadius=75,expires=217.63}
 b.ohaNativeSideLaneTask=task;s.calls={}
 local roamBefore,laneBefore,bidBefore=e.ConsiderUseTango(),e.ConsiderTango(),bid()
 s.run()
 check(s.calls[1]=='push','R252: necessary Tango must preserve the accepted recovery return walk')
 check(b.ohaRecoveryTreeItem.trip==task and b.ohaRecoveryTreeItem.walkOrder==order,
  'the actual accepted item identifies this exact return and original walk')
 check(task.order==order and task.expires==217.63,'consumption cannot rewrite the original order or deadline')
 check(roamBefore==0 and laneBefore==0 and bidBefore==0,
  'actual mode candidates defer before the first item even after the home owner has been retired')
end

local native=read('tests/test_native_side_lane_handoff.lua')
local make=assert(loadstring(native:sub(1,assert(native:find('\nlocal function selectRoam(',1,true))-1)..'\nreturn fixture'))()
local function scene()
 local s=make(function(s,b,J,e)
  e.BOT_ACTION_TYPE_USE_ABILITY=6
  J.Customize.TestSideRecoveryTransit=true;J.Customize.NativeSideLaneTaskHandoff=true
  J.KeepSideRecoveryTransit=function()return false end
  J.GetHP=function()return s.hp/1000 end
  s.queue={};s.item={GetName=function()return s.itemName or 'item_tango' end}
  b.IsUsingAbility=function()return s.action==6 end
  b.IsCastingAbility=function()return s.casting==true end
  b.IsChanneling=function()return s.channel==true end
  b.IsStunned=function()return s.stunned==true end;b.IsNightmared=function()return false end
  b.GetItemInSlot=function()return s.item end
  b.NumQueuedActions=function()return #s.queue end
  b.GetQueuedActionType=function(_,i)check(i>=0 and i<#s.queue,'only inspect an actual queue element');return s.queue[i+1]end
  b.Action_UseAbilityOnTree=function(_,item,tree)
   check(item==s.item and tree==42,'same selected consumable and tree')
   s.commands[#s.commands+1]={'replace',tree};s.action,s.queue=6,{6}
  end
  b.ActionPush_UseAbilityOnTree=function(_,item,tree)
   check(item==s.item and tree==42,'same selected consumable and tree')
   s.commands[#s.commands+1]={'push',tree};s.action,s.queue=6,{6,2}
  end
  setfenv(assert(loadstring(cut(production,'function J.HasQueuedAction(',
   'function J.IsTryingtoUseAbility('))),e)()
  setfenv(assert(loadstring(cut(production,'function J.CanNotUseAction(',
   'function J.CanNotUseAbility('))),e)()
  setfenv(assert(loadstring(cut(production,'function J.HasPendingRecoveryTreeItem(',
   'function J.SubmitLaneMove('))),e)()
 end)
 local e,b,J=s.env,s.bot,s.env.J
 local requireBase=e.require
 e.require=function(name)
  if name:find('side_recovery_transit',1,true)then return dofile('bots/FunLib/side_recovery_transit.lua')end
  return requireBase(name)
 end
 setfenv(assert(loadstring(cut(production,'function J.ObserveSideRecoveryTransit(',
  'function J.KeepSideRecoveryTransit('))),e)()
 s.now,s.mode,s.action,s.hp,s.rejoin=212.77,6,1,620,1200
 b.ohaSideLaneReturnUntil=250
 s.handoff.Think(b)
 check(#s.commands==1 and s.commands[1][1]=='move','only the existing selected executor creates the original return')
 local task=assert(b.ohaNativeSideLaneTask)
 check(task.kind=='rejoin' and task.recoveryReturn==true,'fixture starts a real accepted recovery rejoin')
 return s,b,J,task
end
local function consume(s,b,J)
 local receipt=J.IssueRecoveryTreeItem(b,'item-use',s.item,42)
 check(receipt and receipt.method=='ActionPush_UseAbilityOnTree','actual issuer submits the preserving API')
 return receipt
end
local function resumed(s,b,J)
 s.now=s.now+.1;s.action,s.queue=6,{2};J.ObserveSideRecoveryTransit(b)
 s.now=s.now+.1;s.action,s.queue=2,{};J.ObserveSideRecoveryTransit(b)
end
do
 local s,b,J,t=scene();local original,deadline,created=t.order,t.expires,t.createdAt
 check(created==s.now and t.arrivalRadius==75,'accepted task publishes its actual creation and arrival contract')
 local receipt=consume(s,b,J);local commands=#s.commands
 check(J.CurrentActionSubmission(b)==receipt and t.order==original,'the actual last order stays the item; no forged MOVE receipt')
 check(t.recoveryTreeItem==b.ohaRecoveryTreeItem,'one accepted item record links parent continuity and independent deduplication')
 check(J.CanNotUseAction(b),'the real common action guard sees the running item and its queue')
 check(s.handoff.Desire(b)==.84,'the actual bidder preserves this bounded logical task while the necessary item runs')
 s.handoff.Think(b)
 check(#s.commands==commands and b.ohaNativeSideLaneTask==t,'selected Think neither ends the task nor sends another move in USE')
 for _=1,10 do J.GetRecoveryReturnWalk(b);s.handoff.Desire(b)end
 check(t.order==original and t.expires==deadline and t.createdAt==created,'readers cannot refresh the order, creation or deadline')
 resumed(s,b,J)
 check(b.ohaRecoveryTreeItem==nil,'actual item completion retires only its global pending record')
 local held,phase=J.GetRecoveryReturnWalk(b)
 check(held==t and phase=='walking','same proved original walk remains attributable after item cleanup')
 s.handoff.Think(b)
 check(#s.commands==commands and b.ohaNativeSideLaneTask==t,'resumption needs no synthetic resume command or replacement task')
 s.pos,s.action=1200,1;s.now=s.now+.1
 s.handoff.Think(b)
 check(b.ohaNativeSideLaneTask==nil and #s.commands==commands,'arrival releases through the original selected executor without another Move')
end
for _,when in ipairs({'during-item','after-item'})do
 local s,b,J,t=scene();consume(s,b,J)
 if when=='after-item'then resumed(s,b,J)end
 b:Action_MoveToLocation(9000);s.action,s.queue=2,{}
 local newer=J.CurrentActionSubmission(b);local commands=#s.commands
 s.handoff.Think(b)
 check(b.ohaNativeSideLaneTask==nil and J.CurrentActionSubmission(b)==newer,'newer work remains authoritative '..when)
 check(#s.commands==commands,'old recovery never cancels or reissues over newer work '..when)
end
do
 local s,b,J,t=scene();consume(s,b,J);s.now=t.expires
 local commands=#s.commands;s.handoff.Think(b)
 check(b.ohaNativeSideLaneTask==nil and #s.commands==commands,'an active item cannot extend the original return deadline')
 check(J.HasPendingRecoveryTreeItem(b),'a still active accepted item stays unique after parent retirement')
 J.IssueRecoveryTreeItem(b,'duplicate',s.item,42)
 check(#s.commands==commands,'retiring the parent cannot permit duplicate item consumption')
end
do
 local s,b,J,t=scene();consume(s,b,J);resumed(s,b,J)
 J.GetSideLaneReturnPoint=function()return nil end
 local commands=#s.commands;s.handoff.Think(b)
 check(b.ohaNativeSideLaneTask==nil,'fresh return-planner rejection still releases the continued walk')
 check(#s.commands==commands+1 and s.commands[#s.commands][1]=='clear','only the still-owned continued walk can be cancelled')
end
do
 local s,b,J,t=scene();consume(s,b,J);s.now=s.now+.1;s.queue={6};J.ObserveSideRecoveryTransit(b)
 local commands=#s.commands;s.handoff.Think(b)
 check(b.ohaNativeSideLaneTask==t and #s.commands==commands,'running accepted item remains protected even when MOVE is no longer proved')
 s.now=s.now+.1;s.action,s.queue=2,{};J.ObserveSideRecoveryTransit(b);s.handoff.Think(b)
 check(b.ohaNativeSideLaneTask==nil,'a MOVE appearing after explicit loss of the original queue is not continuation authority')
 check(#s.commands==commands,'missing original walk never dispatches a guessed resume')
end
do
 local s,b,J,t=scene();consume(s,b,J);resumed(s,b,J);s.pos,s.action=100,1
 local commands=#s.commands;s.handoff.Think(b)
 check(b.ohaNativeSideLaneTask==nil and #s.commands==commands,'an idle actor far from the original endpoint cannot hold an imaginary walk')
end
do
 local s,b,J,t=scene();consume(s,b,J);resumed(s,b,J)
 local function yes()return true end
 local function no()return false end
 local creep={IsCreep=yes,CanBeSeen=yes,GetLocation=function()return 180 end,
  GetBoundingRadius=function()return 16 end,GetTeam=function()return 3 end}
 b.CanBeSeen=yes;b.GetBoundingRadius=function()return 24 end
 s.enemy.CanBeSeen=yes;s.enemy.IsIllusion=no;s.enemy.IsDisarmed=no;s.enemy.IsRooted=no
 J.CanBeAttacked=yes;J.UsesSideLaneCreepApproach=yes
 J.QualifyLaneCreepApproach=function(_,_,target,point)
  return {allow=s.safe,kind='in-range',target=target,point=point,clock=s.now}
 end
 local E={DotaTime=s.env.DotaTime,BOT_MODE_ROAM=6,BOT_ACTION_TYPE_IDLE=1,BOT_ACTION_TYPE_MOVE_TO=2}
 local R=dofile('bots/FunLib/native_side_resource.lua');local commands=#s.commands
 local shot=R.ShotCandidate(J,E,b,b:GetAssignedLane(),{s.enemy},nil,{target=creep,approach=false},nil,t)
 check(shot and shot.kind=='shot' and shot.target==creep,
  'real resource ownership can hand the continued original Move to a freshly qualified critical creep shot')
 s.safe=false
 check(R.ShotCandidate(J,E,b,b:GetAssignedLane(),{s.enemy},nil,{target=creep,approach=false},nil,t)==nil,
  'movement continuity never replaces fresh shot qualification')
 check(#s.commands==commands,'the real resource observations dispatch nothing')
end
for _,kind in ipairs({'switch','clock','mode','lane','expired','other-task','ordinary-rejoin','stage','wrong-order','root','channel','tp'})do
 local s,b,J,t=scene()
 if kind=='switch'then J.Customize.TestSideRecoveryTransit=false
 elseif kind=='clock'then s.now=t.createdAt-.1
 elseif kind=='mode'then s.mode=4
 elseif kind=='lane'then s.assigned=1
 elseif kind=='expired'then s.now=t.expires
 elseif kind=='other-task'then b.ohaNativeSideLaneTask={kind='rejoin'}
 elseif kind=='ordinary-rejoin'then t.recoveryReturn=false
 elseif kind=='stage'then t.kind='stage'
 elseif kind=='wrong-order'then b:Action_MoveToLocation(9000)
 elseif kind=='root'then s.rooted=true
 elseif kind=='channel'then s.channel=true
 elseif kind=='tp'then s.teleport=true end
 check(J.GetRecoveryReturnWalk(b)==nil,'no new recovery insertion permission from '..kind)
end
do
 local s,b,J,t=scene();local commands=#s.commands
 J.ShouldYieldRecoveryTreeItemMode(b)
 check(#s.commands==commands,'mode deferral is read-only before the first item')
 check(J.ShouldYieldRecoveryTreeItemMode(b),'a mode does not take over solely to consume the return walk Tango')
 local receipt=consume(s,b,J)
 for _=1,3 do J.IssueRecoveryTreeItem(b,'duplicate',s.item,42)end
 check(J.CurrentActionSubmission(b)==receipt and #s.commands==commands+1,'all shared consumers see the same accepted pending item')
end
do
 local s,b,J,e=originalScene('items');s.now=68.8
 b.ohaSideRecoveryTransit={started=68.1,at=68.6,distance=10000,untilTime=70.6}
 J.Customize.TraceEngineDispatch=true;J.Customize.TraceSideRecoveryHandoff=true
 local lines={};e.print=function(line)lines[#lines+1]=line end
 local probe=setfenv(assert(loadfile('bots/FunLib/engine_probe.lua')),e)()
 probe.RecoveryCheck(J.Customize,b,'retreat-bid',true,'homeward-progress',9900,9800,false,.2,.86)
 check(#lines==1 and lines[1]:find('side-recovery-check-retreat-bid',1,true),
  'the existing recovery receipt observes the early departure phase too')
end
print('PASS: recovery return item ownership '..count..' checks')
