-- Real recovery predicate, consumers and action observer. The stack below is
-- an explicit Push API boundary double, not proof of build7007 native routing.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function cut(s,a,z)
    local i=assert(s:find(a,1,true),a);return s:sub(i,assert(s:find(z,i+#a,true),z)-1)
end
local helper=read('tests/test_side_recovery_handoff_probe.lua')
local fixture,source=assert(loadstring(helper:sub(1,assert(helper:find('\ndo\n',1,true))-1)..'\nreturn fixture,source'))()
local count=0
local function check(v,msg)count=count+1;assert(v,msg)end
local function no()return false end
local function empty()return {}end
local function scene(consumer)
    local s,b,J,e=fixture(source)
    J.Customize.TestSideRecoveryTransit=true;J.Customize.TraceEngineDispatch=false
    s.stack={{kind='native-home'}};s.original=s.stack[1];s.calls={}
    b.NumQueuedActions=function()return math.max(0,#s.stack-1)end
    b.GetQueuedActionType=function(_,i)assert(i>=0 and i<b:NumQueuedActions());return 2 end
    for _,k in ipairs({'IsUsingAbility','IsCastingAbility','IsInvulnerable','IsStunned','IsNightmared','IsSilenced','IsHexed','IsDisarmed'})do
        local key=k;b[key]=function()return s[key]==true end
    end
    b.GetAttackRange=function()return 150 end;b.GetNearbyLaneCreeps=empty;b.GetNearbyHeroes=empty;b.GetNearbyTowers=empty
    local item={GetName=function()return s.name or'item_tango'end}
    b.GetItemInSlot=function()return item end
    b.Action_UseAbilityOnTree=function(_,used,tree)
        check(used==item and tree==42,'same original item and selected tree')
        s.calls[#s.calls+1]='replace';s.stack={{kind='heal'}};s.action=6
    end
    b.ActionPush_UseAbilityOnTree=function(_,used,tree)
        check(used==item and tree==42,'push must keep the literal selected tree')
        s.calls[#s.calls+1]='push';table.insert(s.stack,1,{kind='heal'});s.action=6
    end
    b.Action_MoveToLocation=function()s.calls[#s.calls+1]='new-task';s.stack={{kind='new-task'}}end
    e.GetBot=function()return b end
    setfenv(assert(loadstring(cut(source,'function J.HasQueuedAction(','-- Lane movement ownership:'))),e)()
    dofile('tests/helpers/action_owner.lua')(e,J)
    e.bot=b;e.tangoDesire=1;e.tangoTarget=42;e.tangoSlot=0;e.X={}
    if consumer=='items'then
        setfenv(assert(loadstring(cut(read('bots/ability_item_usage_generic.lua'),
            'function X.SetUseItem(', '\nfunction X.IsWithoutSpellShield('))),e)()
        s.run=function()return e.X.SetUseItem(item,42,'tree')end
    elseif consumer=='roam'then
        setfenv(assert(loadstring(cut(read('bots/mode_roam_generic.lua'),
            'function ThinkIndividualRoaming()', '\n\t-- Heal in Base')..'\nend')),e)()
        s.run=e.ThinkIndividualRoaming
    else
        setfenv(assert(loadstring(cut(read('bots/FunLib/override_generic/mode_laning_generic.lua'),
            'function X.Think()', '\n\t-- Safety: retreat')..'\nend')),e)()
        s.run=e.X.Think
    end
    return s,b,J
end
for _,consumer in ipairs({'items','roam','lane'})do
    for _,name in ipairs({'item_tango','item_tango_single'})do
        local s,b,J=scene(consumer);s.name=name;s.run()
        check(s.calls[1]=='push' and s.stack[2]==s.original,
            'a recovery Tango must retain the existing native walk at every issuer')
        check(J.CurrentActionSubmission(b).method=='ActionPush_UseAbilityOnTree','the real action observer records the requested method')
        table.remove(s.stack,1);s.action=2
        check(s.stack[1]==s.original and J.KeepSideRecoveryTransit(b),'the boundary double resumes the same walk without a new route or lease')
        b:Action_MoveToLocation({})
        check(#s.stack==1 and s.stack[1].kind=='new-task','newer actions replace the stack normally; no stale resume callback exists')
    end
end
for _,kind in ipairs({'no-trip','expired','recovered','local-tower','near-home','switch','missing-api','other-tree-item'})do
    local s,b,J=scene('items')
    if kind=='no-trip'then b.ohaSideRecoveryTransit=nil
    elseif kind=='expired'then s.now=301
    elseif kind=='recovered'then s.hp=.58
    elseif kind=='local-tower'then s.hold=true
    elseif kind=='near-home'then s.home=1100;b.ohaSideRecoveryTransit.distance=1100
    elseif kind=='switch'then J.Customize.TestSideRecoveryTransit=false
    elseif kind=='missing-api'then b.ActionPush_UseAbilityOnTree=nil
    elseif kind=='other-tree-item'then s.name='item_quelling_blade'end
    s.run()
    check(s.calls[1]=='replace','original non-recovery behavior remains for '..kind)
end
for _,consumer in ipairs({'items','roam','lane'})do
    local s,b,J=scene(consumer);table.insert(s.stack,{kind='reserved-work'})
    s.run();check(#s.calls==0,'a pending action cannot be cleared or receive a duplicate heal: '..consumer)
end
for _,kind in ipairs({'channel','tp','cast','using','stunned','dead'})do
    local s,b,J=scene('items')
    if kind=='channel'then s.channel=true
    elseif kind=='tp'then s.tp=true
    elseif kind=='cast'then s.IsCastingAbility=true
    elseif kind=='using'then s.IsUsingAbility=true
    elseif kind=='stunned'then s.IsStunned=true
    elseif kind=='dead'then s.dead=true end
    s.run();check(#s.calls==0,'the shared boundary cannot replace protected '..kind)
end
do
    local s,b,J=scene('items');s.IsSilenced=true;s.run()
    check(s.calls[1]=='push','silence does not forbid an otherwise legal recovery item')
end
print('PASS recovery Tango handoff '..count..' checks')
