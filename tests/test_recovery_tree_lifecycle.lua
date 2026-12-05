-- R248: the real Observe lifecycle must run before all three item candidates.
-- Queue variants are explicit API observations, not a reconstructed unknown frame.
local function read(path)
 local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function cut(s,a,z)
 local i=assert(s:find(a,1,true));return s:sub(i,assert(s:find(z,i+#a,true))-1)
end
local text=read('tests/test_recovery_tree_transition.lua')
local create=assert(loadstring(text:sub(1,assert(text:find('\ndo\n',1,true))-1)..'\nreturn scene'))()
local production=read('bots/FunLib/jmz_func.lua')
local count=0
local function check(v,msg)count=count+1;assert(v,msg)end
local function scene(consumer)
 local s,b,J,e,bid=create(consumer)
 setfenv(assert(loadstring(cut(production,'function J.ObserveSideRecoveryTransit(',
  'function J.KeepSideRecoveryTransit('))),e)()
 s.now,s.maxHealth,s.hp,s.home=503.33,980,377/980,3116
 b.ohaSideRecoveryTransit={started=473.4667,at=503.2667,distance=3118.7,untilTime=503.4667}
 s.run()
 check(#s.calls==1 and s.calls[1]=='push','the actual shared issuer accepts one item in the original valid movement lease')
 return s,b,J,e,bid
end

do
 local s,b,J,e,bid=scene('items');local trip=b.ohaSideRecoveryTransit;local receipt=J.CurrentActionSubmission(b)
 s.now,s.hp,s.home,s.queue=503.6,379/980,3050,{2}
 check(not J.KeepSideRecoveryTransit(b),'the original thirty-second movement deadline still expires')
 s.now=503.93;J.ObserveSideRecoveryTransit(b)
 check(b.ohaSideRecoveryTransit==nil,'the actual production observer cleans the expired parent trip')
 check(J.HasPendingRecoveryTreeItem(b),'parent cleanup must not erase the still pending accepted recovery item')
 check(e.ConsiderUseTango()==0 and e.ConsiderTango()==0
  and e.X.ConsiderItemDesire.item_tango_single(b:GetItemInSlot(0))==0 and bid()==0,
  'all three actual candidates suppress the same item after its parent is gone')
 for _=1,3 do s.run()end
 check(#s.calls==1 and J.CurrentActionSubmission(b)==receipt,'no duplicate request can replace the original accepted item')
 check(not J.KeepSideRecoveryTransit(b) and trip.untilTime==503.4667,'item ownership cannot recreate or renew the expired native walk')
 s.action,s.queue=2,{}
 check(not J.HasPendingRecoveryTreeItem(b) and #s.calls==1,'actual completion releases the item without issuing resume movement')
 J.ObserveSideRecoveryTransit(b)
 check(b.ohaRecoveryTreeItem==nil and #s.calls==1,'the lifecycle owner clears completed receipts without another action')
end
for _,consumer in ipairs({'items','roam','lane'})do
 for _,variant in ipairs({'use-move','use-no-queue','idle-queued-use','use-queued-use'})do
  local s,b,J,e,bid=scene(consumer)
  s.now=503.93;J.ObserveSideRecoveryTransit(b)
  if variant=='use-move'then s.action,s.queue=6,{2}
  elseif variant=='use-no-queue'then s.action,s.queue=6,{}
  elseif variant=='idle-queued-use'then s.action,s.queue=1,{6}
  else s.action,s.queue=6,{6}end
  check(J.HasPendingRecoveryTreeItem(b),'an observed executing/queued item remains unique: '..consumer..'/'..variant)
  check(not J.KeepSideRecoveryTransit(b),'missing parent never owns movement: '..variant)
  check(e.ConsiderUseTango()==0 and e.ConsiderTango()==0
   and e.X.ConsiderItemDesire.item_tango_single(b:GetItemInSlot(0))==0,
   'candidate deduplication does not depend on the original MOVE still being present')
  s.run();check(#s.calls==1,'the actual '..consumer..' consumer cannot issue the R248 duplicate: '..variant)
 end
end
do
 local s,b,J=scene('items');local original=b.ohaSideRecoveryTransit
 b.ohaSideRecoveryTransit={started=503.4,at=503.4,distance=3116,untilTime=505.4}
 s.now,s.queue=503.5,{2}
 check(J.HasPendingRecoveryTreeItem(b),'a replacement recovery task does not erase an actual item')
 check(not J.KeepSideRecoveryTransit(b),'the new trip cannot borrow the old item proof as its MOVE')
 check(original.untilTime==503.4667,'replacement never extends the old trip')
end
for _,kind in ipairs({'new-order','clock-reversed','switch-off','missing-queue-api','different-queue','completed'})do
 local s,b,J=scene('items');s.now=503.93;J.ObserveSideRecoveryTransit(b)
 if kind=='new-order'then b:Action_MoveToLocation({})
 elseif kind=='clock-reversed'then s.now=500
 elseif kind=='switch-off'then J.Customize.TestSideRecoveryTransit=false
 elseif kind=='missing-queue-api'then b.GetQueuedActionType=nil;s.action=1
 elseif kind=='different-queue'then s.action,s.queue=4,{4,2}
 elseif kind=='completed'then s.action,s.queue=1,{}end
 check(not J.HasPendingRecoveryTreeItem(b),'superseded/unknown evidence cannot protect an item: '..kind)
 if kind=='new-order' then
  J.ObserveSideRecoveryTransit(b)
  check(b.ohaRecoveryTreeItem==nil,'a newer actual action releases the old item record')
 end
end
print('PASS: '..count..' actual recovery lifecycle and three-consumer item ownership checks')
