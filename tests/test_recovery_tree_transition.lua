-- R245 9:07.83 -> 9:07.93: retain the intermediate USE/queued MOVE frame.
-- Queue contents are explicit API boundary observations, not an engine model.
local function read(path)
 local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function cut(s,a,z)
 local i=assert(s:find(a,1,true),a);return s:sub(i,assert(s:find(z,i+#a,true),z)-1)
end
local text=read('tests/test_recovery_tango_handoff.lua')
local create=assert(loadstring(text:sub(1,assert(text:find("\nfor _,consumer in ipairs({'items','roam','lane'})do",1,true))-1)..'\nreturn scene'))()
local checks=0
local function check(v,msg)checks=checks+1;assert(v,msg)end
local function scene(consumer)
 local s,b,J=create(consumer or'items');local e=getfenv(J.KeepSideRecoveryTransit)
 e.BOT_ACTION_TYPE_USE_ABILITY=6;e.BOT_ACTION_DESIRE_NONE=0;e.BOT_ACTION_DESIRE_HIGH=.75;e.BOT_MODE_DESIRE_ABSOLUTE=1
 s.now,s.hp,s.maxHealth,s.home=547.83,461/1040,1040,3116
 b.ohaSideRecoveryTransit={started=530.20001220703,at=547.40002441406,distance=3269.7661132813,untilTime=549.40002441406}
 s.queue={}
 b.NumQueuedActions=function()return #s.queue end
 b.GetQueuedActionType=function(_,i)check(i>=0 and i<#s.queue,'read only an existing queued action');return s.queue[i+1]end
 b.ActionPush_UseAbilityOnTree=function(_,item,tree)
  check(item==b:GetItemInSlot(0)and tree==42,'same selected item and tree')
  s.calls[#s.calls+1]='push';s.stack={{kind='heal'},s.original};s.action=6;s.queue={6,2}
 end
 b.OriginalGetMaxHealth=function()return 1040 end;b.OriginalGetHealth=function()return s.hp*1040 end
 b.GetNearbyTrees=function()return {42}end
 J.FindItemSlotNotInNonbackpack=function()return 0 end;J.IsAttacking=function()return false end
 J.GetNearbyHeroes=function()return {}end
 e.GetTreeLocation=function()return 3000 end;e.IsLocationVisible=function()return true end
 local roam=read('bots/mode_roam_generic.lua')
 setfenv(assert(loadstring(cut(roam,'function ConsiderUseTango()', 'function ConsiderWaitInBaseToHeal()'))),e)()
 setfenv(assert(loadstring(cut(read('bots/FunLib/override_generic/mode_laning_generic.lua'),
  'function ConsiderTango()', '\nreturn X'))),e)()
 e.X.ConsiderItemDesire={}
 setfenv(assert(loadstring(cut(read('bots/ability_item_usage_generic.lua'),
  'X.ConsiderItemDesire["item_tango_single"] = function', '--经验书'))),e)()
 local bid=setfenv(assert(loadstring('return function()\n'..cut(roam,
  '\ttangoDesire, tangoTarget = ConsiderUseTango()', '\n\tTinkerShouldWaitInBaseToHeal =')..'\nreturn 0 end')),e)()
 return s,b,J,e,bid
end
local function push(consumer)
 local s,b,J,e,bid=scene(consumer);s.run();s.now=547.93;s.hp=463/1040;s.home=3091;s.queue={2}
 return s,b,J,e,bid
end
do
 local s,b,J,e,bid=push()
 check(J.KeepSideRecoveryTransit(b),'a submitted recovery Tango with the original queued walk must retain its intermediate USE ownership')
 check(J.KeepSideRecoveryDesire(b,.22564391791821)==.86,'the same bounded owner still governs the Retreat bid')
 local lease,at=b.ohaSideRecoveryTransit.untilTime,b.ohaSideRecoveryTransit.at
 local receipt=J.CurrentActionSubmission(b)
 for _=1,3 do
  check(J.HasPendingRecoveryTreeItem(b),'the same observed queued walk belongs to the submitted heal')
  check(e.ConsiderUseTango()==0 and e.ConsiderTango()==0 and e.X.ConsiderItemDesire.item_tango_single(b:GetItemInSlot(0))==0,
   'all three real candidates suppress a duplicate of the pending recovery consumption')
  check(bid()==0,'the actual Roam Tango bid cannot steal the same item transition')
  s.run()
 end
 check(#s.calls==1 and J.CurrentActionSubmission(b)==receipt,'candidate reads and duplicate consumers submit no new action')
 check(b.ohaSideRecoveryTransit.untilTime==lease and b.ohaSideRecoveryTransit.at==at,'reads never renew recovery progress or its deadline')
 -- Observe the original native MOVE again; never issue a replacement route.
 s.action,s.queue,s.stack,s.regen=2,{}, {s.original},true
 check(not J.HasPendingRecoveryTreeItem(b)and J.KeepSideRecoveryTransit(b),'a completed item returns to the ordinary observed walk')
 check(#s.calls==1,'completion sends no resume command')
end
for _,consumer in ipairs({'items','roam','lane'})do
 local s,b,J=push(consumer);local before=#s.calls;s.run()
 check(#s.calls==before,'the shared '..consumer..' issuer cannot replace an in-flight recovery consumption')
end
for _,kind in ipairs({'new-order','backward-clock','switch','idle'})do
 local s,b,J=push()
 if kind=='new-order'then b:Action_MoveToLocation({})
 elseif kind=='backward-clock'then s.now=530
 elseif kind=='switch'then J.Customize.TestSideRecoveryTransit=false
 elseif kind=='idle'then s.action=1 end
 check(not J.HasPendingRecoveryTreeItem(b),'missing/stale/superseded evidence is not a pending recovery item: '..kind)
end
for _,kind in ipairs({'no-queue','other-queue','extra-queue','missing-queue-api','queued-not-started'})do
 local s,b,J=push()
 if kind=='no-queue'then s.queue={}
 elseif kind=='other-queue'then s.queue={4,2}
 elseif kind=='extra-queue'then s.queue={6,2,2}
 elseif kind=='missing-queue-api'then b.GetQueuedActionType=nil
 else s.action,s.queue=1,{6,2}end
 check(J.HasPendingRecoveryTreeItem(b),'an observed active/queued item still prevents duplicates: '..kind)
 check(not J.KeepSideRecoveryTransit(b),'unknown/missing MOVE evidence cannot retain the original walk: '..kind)
end
do
 local s,b,J,e=push();local untilTime=b.ohaSideRecoveryTransit.untilTime;s.now=untilTime
 check(not J.KeepSideRecoveryTransit(b),'an item does not extend the original recovery movement deadline')
 check(J.HasPendingRecoveryTreeItem(b)and e.ConsiderUseTango()==0,'an actually pending item still must not be submitted twice after the walk lease expires')
 check(b.ohaSideRecoveryTransit.untilTime==untilTime,'pending-item inspection never renews the expired movement lease')
end
do
 local s,b,J=scene();s.run()
 check(J.HasPendingRecoveryTreeItem(b)and J.KeepSideRecoveryTransit(b),'the immediate observed USE+MOVE stack has the same owner')
end
do
 local s,b,J=scene();local submit=b.ActionPush_UseAbilityOnTree
 b.ActionPush_UseAbilityOnTree=function(...)
  submit(...);b.ohaSideRecoveryTransit={started=547.8,at=547.8,distance=3116,untilTime=549}
 end
 s.run()
 check(b.ohaRecoveryTreeItem and b.ohaRecoveryTreeItem.trip~=b.ohaSideRecoveryTransit,
  'a submission callback keeps item ownership separate from a replacement trip')
 check(J.HasPendingRecoveryTreeItem(b) and not J.KeepSideRecoveryTransit(b),
  'the accepted item stays unique but cannot certify the replacement trip movement')
end
for _,kind in ipairs({'disabled','teleport','channel','recovered','local-tower','near-home','reversal'})do
 local s,b,J=push()
 if kind=='disabled'then s.disabled=true
 elseif kind=='teleport'then s.tp=true
 elseif kind=='channel'then s.channel=true
 elseif kind=='recovered'then s.hp=.58
 elseif kind=='local-tower'then s.hold=true
 elseif kind=='near-home'then s.home=1100;b.ohaSideRecoveryTransit.distance=1100
 elseif kind=='reversal'then s.home=3400 end
 check(not J.KeepSideRecoveryTransit(b),'the item transition cannot bypass an original recovery release: '..kind)
end
do
 local s,b,J,e,bid=scene()
 check(e.ConsiderUseTango()==0 and e.ConsiderTango()==0 and bid()==0,
  'before the first item order, neither mode may steal an already confirmed recovery walk merely to consume Tango')
 s.run()
 check(#s.calls==1 and s.calls[1]=='push','the original item issuer still consumes Tango without changing mode')
end
do
 local s,b,J,e,bid=scene();b.ohaSideRecoveryTransit=nil
 check(e.ConsiderUseTango()>0 and e.ConsiderTango()>0 and bid()==1,'the existing normal nonpending Tango opportunity remains unchanged')
 check(#s.calls==0,'normal consideration also remains read-only')
end
print('PASS: recovery item intermediate ownership '..checks..' checks')
