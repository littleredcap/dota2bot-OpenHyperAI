local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a');f:close();return s
end
local code=read('bots/FunLib/lane_creep_execution_trace.lua')
local checks=0
local function check(value,why) checks=checks+1;assert(value,why) end
local function fixture()
    local s={now=30,logs={},calls={},orders={},mode=1,action=2,q=1,queued=2,point={x=0,y=0,z=128}}
    s.config={TraceLaneCreepExecution=true,TraceEngineDispatch=true,TraceSideLaneExit=true}
    local actor={}
    s.bot=actor;s.current=actor
    local function method(name,fn)
        actor[name]=function(...)
            s.calls[name]=(s.calls[name]or 0)+1
            return fn(...)
        end
    end
    method('GetActiveMode',function()return s.mode end)
    method('GetCurrentActionType',function()return s.action end)
    method('NumQueuedActions',function()return s.q end)
    method('GetQueuedActionType',function(_,slot)check(slot==0,'only queued action zero is observed');return s.queued end)
    for _,pair in ipairs({{'IsUsingAbility','using'},{'IsCastingAbility','casting'},
        {'IsChanneling','channel'},{'IsRooted','root'},{'IsStunned','stun'}})do
        local key=pair[2];method(pair[1],function()return s[key]==true end)
    end
    method('HasModifier',function(_,name)check(name=='modifier_teleporting','only own teleport state is queried');return s.tp==true end)
    method('GetLocation',function()return s.point end)
    method('GetPlayerID',function()return 0 end)
    method('GetUnitName',function()return 'npc_dota_hero_skeleton_king' end)
    actor.Action_MoveToLocation=function(_,point)s.orders[#s.orders+1]={'move',point};s.action=2;s.q=1 end
    actor.Action_ClearActions=function()s.orders[#s.orders+1]={'clear'};s.action=1;s.q=0 end
    local env=setmetatable({DotaTime=function()s.calls.clock=(s.calls.clock or 0)+1;return s.now end,
        print=function(message)
            s.calls.print=(s.calls.print or 0)+1
            if s.printError then error('diagnostic print failed')end
            s.logs[#s.logs+1]=message
        end},{__index=_G})
    s.module=setfenv(assert(loadstring(code)),env)()
    s.getActor=function()s.actorGets=(s.actorGets or 0)+1;return s.current end
    function s:authority()
        local hidden=setmetatable({},{__index=function()error('target state must never be read')end})
        local a={issuedAt=self.now,expires=self.now+2.25,purpose='lane-fallback',target=hidden,
            origin={x=0,y=0,z=128},nativePoint={x=43.225,y=0,z=128},requested={x=900,y=0,z=128}}
        self.bot.ohaLaneCreepApproachLastOrder=a
        return a
    end
    function s:register()
        local a=self:authority();self.module.Register(self.config,self.bot,a);return a
    end
    return s
end

-- Test cases. The consumer regression reads this actual fixture prefix only.
do
    local s=fixture();local called=0
    local original=function(...)called=called+1;return ... end
    s.config.TraceLaneCreepExecution=false
    check(s.module.Wrap(s.config,s.getActor,'off',original)==original,'disabled installation retains exact callback identity')
    check(s.module.Wrap(s.config,s.getActor,'nil',nil)==nil,'native missing Think remains nil')
    s.module.Register(s.config,s.bot,s:authority());s.module.BeforeMove(s.config,s.bot)
    check(next(s.calls)==nil and not s.bot.ohaLaneCreepExecutionTrace,'off diagnostic hooks read no new API or state')
    s.config.TraceLaneCreepExecution=true
    local wrapped=s.module.Wrap(s.config,s.getActor,'dynamic',original)
    s.config.TraceLaneCreepExecution=false;s.calls={};s.actorGets=0
    check(wrapped(4)==4 and called==1 and next(s.calls)==nil and s.actorGets==0,'dynamic off bypasses clock, actor and all diagnostic getters')
end
do
    local s=fixture();local calls=0
    local fn=s.module.Wrap(s.config,s.getActor,'no-ticket',function()calls=calls+1;return nil end)
    fn();check(calls==1 and next(s.calls)==nil,'without an actual order even clock/entity APIs are untouched')
    check(not s.bot.ohaLaneCreepExecutionTrace and #s.orders==0,'callback observation cannot mint an order or diag without Register')
end
do
    local s=fixture();local a=s:register();local state=s.bot.ohaLaneCreepExecutionTrace
    local diag=state.diag
    check(diag.expires==a.expires and diag.issuedAt==a.issuedAt,'diagnostic binds actual authority times, never now+2.5')
    check(diag.point~=a.nativePoint and diag.point.x==43.225 and diag.point.z==128,'actual native XYZ is copied without substituting intent')
    check(diag.requested.x==900 and a.nativePoint.x==43.225 and a.expires==32.25,'intent/point and original authority remain unchanged')
    check(#s.orders==0 and #s.logs==1 and s.logs[1]:find('phase=registered',1,true),'registration is observation only')
    local before={};for k,v in pairs(a)do before[k]=v end
    s.module.BeforeMove(s.config,s.bot)
    for k,v in pairs(before)do check(a[k]==v,'BeforeMove must not mutate original authority '..k)end
    local second=s:authority();s.module.Register(s.config,s.bot,second)
    check(state.diag.id==diag.id+1 and state.diag.expires==second.expires,'same-clock real orders get monotonic IDs, not a renewed old ID')
end
do
    local s=fixture();s:register();local calls=0;local argument={};s.logs={}
    local fn=s.module.Wrap(s.config,s.getActor,'all-returns',function(...)
        calls=calls+1;check(select('#',...)==3 and select(1,...)==argument and select(3,...)==false,'original arguments including nil are preserved')
        return false,nil,argument,nil
    end)
    local function inspect(...)
        check(select('#',...)==4 and select(1,...)==false and select(2,...)==nil
            and select(3,...)==argument and select(4,...)==nil,'all return positions including trailing nil are preserved')
    end
    inspect(fn(argument,nil,false));check(calls==1 and #s.orders==0,'the callback runs once with zero observation actions')
    local empty=s.module.Wrap(s.config,s.getActor,'zero-returns',function()end)
    check(select('#',empty())==0,'zero returns are not converted to one nil return')
end
do
    local s=fixture();s:register();local a=s.bot.ohaLaneCreepApproachLastOrder;local expiry=a.expires;s.logs={}
    local calls=0
    local fn=s.module.Wrap(s.config,s.getActor,'clearing',function()
        calls=calls+1;s.action=1;s.q=0;s.bot.ohaLaneCreepApproachLastOrder=nil;return 0
    end)
    check(fn()==0 and calls==1,'a state-changing original callback is invoked exactly once')
    check(#s.logs==2 and s.logs[1]:find('phase=entry',1,true)and s.logs[2]:find('phase=exit',1,true),'changed exit retains this call entry even when the entry was not due')
    local entrySeq=s.logs[1]:match('callSeq=(%d+)');local exitSeq=s.logs[2]:match('callSeq=(%d+)')
    check(entrySeq==exitSeq and s.logs[1]:find('action=2',1,true)and s.logs[2]:find('action=1',1,true),'both snapshots belong to the same original call')
    check(s.logs[1]:find('authority=same',1,true)and s.logs[2]:find('authority=nil',1,true),'real authority release remains observable')
    check(not s.bot.ohaLaneCreepApproachLastOrder and s.bot.ohaLaneCreepExecutionTrace.diag.expires==expiry,'cleared authority does not erase or renew the diagnostic copy')
    s.now=30.6;fn();check(#s.logs==4,'after authority nil, the fixed diagnostic still gives half-second progress')
    s.now=expiry;s.calls={};s.logs={};fn()
    check(#s.logs==0 and not s.calls.GetActiveMode and not s.calls.GetLocation and #s.orders==0,'fixed expiry stops observation without clear/retry/lease mutation')
end
do
    local s=fixture();s:register();s.logs={};local fn=s.module.Wrap(s.config,s.getActor,'moving',function()end)
    local positionReads=s.calls.GetLocation
    for i=1,9 do s.now=30+i*.04;s.point.x=i;fn()end
    check(#s.logs==0 and s.calls.GetLocation==positionReads,'XY and callback/clock changes alone cannot print or sample every tick')
    s.now=30.51;fn();check(#s.logs==2 and s.calls.GetLocation==positionReads+1,'half-second progress captures one position and a paired exit')
    local logCount=#s.logs;s.now=30.55;s.channel=true;fn()
    check(#s.logs==logCount+2 and s.logs[#s.logs]:find('channel=true',1,true),'protected-state changes bypass progress throttling')
end
for _,kind in ipairs({'missing-queue','throw-queue','location','mode','print'})do
    local s=fixture();s:register();s.logs={};local calls=0
    if kind=='missing-queue'then s.bot.GetQueuedActionType=nil
    elseif kind=='throw-queue'then s.bot.GetQueuedActionType=function()error('queue API unavailable')end
    elseif kind=='location'then s.bot.GetLocation=function()error('position unavailable')end
    elseif kind=='mode'then s.bot.GetActiveMode=function()error('mode unavailable')end
    else s.printError=true end
    s.now=30.6
    local fn=s.module.Wrap(s.config,s.getActor,kind,function()calls=calls+1;return 7,nil end)
    check(select('#',fn())==2 and calls==1 and #s.orders==0,'diagnostic '..kind..' failure cannot prevent or duplicate original callback')
    if kind=='missing-queue'or kind=='throw-queue'then
        check(s.logs[1]:find('GetQueuedActionType:',1,true)and s.logs[1]:find('queued0=-',1,true),'unavailable queued API is unknown, not fabricated action zero')
    end
end
do
    local s=fixture();s:register();s.q=0;s.calls={};s.now=30.6
    s.module.Wrap(s.config,s.getActor,'empty-queue',function()end)()
    check(not s.calls.GetQueuedActionType,'an empty queue never queries queued action zero')
    local errorObject={original=true};local calls=0
    local fn=s.module.Wrap(s.config,s.getActor,'throw-original',function()calls=calls+1;error(errorObject)end)
    local ok,value=pcall(fn)
    check(not ok and value==errorObject and calls==1,'the exact original exception propagates, no retry or replacement error')
end
do
    local s=fixture();s:register();s.logs={}
    local newActor=setmetatable({},{__index=function()error('new actor must not be queried under old ID')end})
    local fn=s.module.Wrap(s.config,s.getActor,'refresh',function()s.current=newActor;return false end)
    check(fn()==false and #s.logs==2,'actor refresh preserves callback result and paired old entry')
    check(s.logs[2]:find('actor-replaced',1,true)and s.logs[2]:find('authority=unknown',1,true),'refreshed actor has only an unknown exit under old ID')
    check(s.current==newActor and not rawget(newActor,'ohaLaneCreepExecutionTrace'),'no diagnostic state is attached to the replacement actor')
end
for _,time in ipairs({-1,150,151})do
    local s=fixture();s.now=time
    local a=s:authority();s.module.Register(s.config,s.bot,a)
    check(not s.bot.ohaLaneCreepExecutionTrace and not s.calls.GetLocation,'registration respects [0,150) without entity reads')
end
do
    local s=fixture();s.now=0;s:register();check(s.bot.ohaLaneCreepExecutionTrace~=nil,'the inclusive zero boundary is observable')
    s=fixture();local a=s:authority();a.expires=0/0;s.module.Register(s.config,s.bot,a)
    check(not s.bot.ohaLaneCreepExecutionTrace,'invalid actual expiry never gets a fallback lease')
    s=fixture();a=s:authority();s.bot.ohaLaneCreepApproachLastOrder=nil;s.module.Register(s.config,s.bot,a)
    check(not s.bot.ohaLaneCreepExecutionTrace,'a proposal/foreign receipt is not an actual authority registration')
end
print('PASS lane creep execution trace '..checks..' checks')
