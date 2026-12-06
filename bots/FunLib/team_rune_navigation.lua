-- Navigation admits only this VM's nominated actor, never chooses team owners
-- and never executes movement.
-- The asynchronous engine response must belong to this origin/target/query.
local M={Revision='team-rune-navigation-v2'}
local function finite(v)return type(v)=='number'and v==v and math.abs(v)<math.huge end
local function point(p)return p~=nil and (type(p)=='table'or type(p)=='userdata')
    and finite(p.x)and finite(p.y)and finite(p.z or 0)end
local function distance(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)end
local function copy(E,p)return E.Vector(p.x,p.y,p.z or 0)end
local function interpolate(E,a,b,t)return E.Vector(a.x+(b.x-a.x)*t,a.y+(b.y-a.y)*t,
    (a.z or 0)+((b.z or 0)-(a.z or 0))*t)end

local function parse(E,origin,target,length,raw,now)
    if not finite(length)or length<0 then return nil,'navigation-unreachable'end
    if type(raw)~='table'or #raw==0 then return nil,'navigation-path-missing'end
    local path={copy(E,origin)}
    for _,p in ipairs(raw)do
        if not point(p)then return nil,'navigation-path-malformed'end
        if distance(path[#path],p)>1 then path[#path+1]=copy(E,p)end
    end
    local terminalGap=distance(path[#path],target)
    if terminalGap>150 then return nil,'navigation-endpoint-mismatch'end
    local measured=0
    for i=2,#path do measured=measured+distance(path[i-1],path[i])end
    if not finite(measured)or measured>0 and length<=0
        or math.abs(measured-length)>math.max(150,length*.30)then return nil,'navigation-length-mismatch',measured end
    return {path=path,length=measured,terminalGap=terminalGap,
        origin=copy(E,origin),target=copy(E,target),readyAt=now},'navigation-ready',measured
end

local function rebase(E,ready,origin,target,now)
    if not ready or now<ready.readyAt or now-ready.readyAt>8
        or distance(ready.target,target)>1 then return nil,'navigation-stale'end
    local best,index,along=math.huge,nil,nil
    for i=2,#ready.path do
        local a,b=ready.path[i-1],ready.path[i]
        local dx,dy=b.x-a.x,b.y-a.y;local n=dx*dx+dy*dy
        local t=n>0 and math.max(0,math.min(1,((origin.x-a.x)*dx+(origin.y-a.y)*dy)/n))or 0
        local at=interpolate(E,a,b,t);local gap=distance(origin,at)
        if gap<best then best,index,along=gap,i,at end
    end
    if not index then
        if distance(origin,target)<=150 then return {path={origin,target},length=distance(origin,target)},'navigation-ready'end
        return nil,'navigation-path-missing'
    end
    if best>180 then return nil,'navigation-origin-diverged'end
    -- A nearby old polyline is not proof that a new connector crosses a
    -- cliff/tree. Keep that short connector only with fresh ground samples.
    if best>1 then
        if type(E.IsLocationPassable)~='function'then return nil,'navigation-connector-unknown'end
        local steps=math.ceil(best/16)
        for i=1,steps do if not E.IsLocationPassable(interpolate(E,origin,along,i/steps))then
            return nil,'navigation-connector-blocked'end end
    end
    local path={copy(E,origin)}
    if distance(origin,along)>1 then path[#path+1]=along end
    for i=index,#ready.path do if distance(path[#path],ready.path[i])>1 then path[#path+1]=ready.path[i]end end
    local length=0;for i=2,#path do length=length+distance(path[i-1],path[i])end
    return {path=path,length=length,terminalGap=ready.terminalGap,readyAt=ready.readyAt},'navigation-ready'
end

function M.ArrivalSeconds(route,speed)
    if route.inRange then return 0 end
    -- A returned endpoint can already be inside pickup radius. Do not append
    -- an unproven final walking segment or subtract that same radius twice.
    return math.max(0,route.length-math.max(0,125-(route.terminalGap or 0)))/math.max(1,speed)
end

function M.Sample(E,route,fraction)
    local left=route.length*math.max(0,math.min(1,fraction))
    for i=2,#route.path do
        local a,b=route.path[i-1],route.path[i];local length=distance(a,b)
        if left<=length then return interpolate(E,a,b,length>0 and left/length or 0)end
        left=left-length
    end
    return route.path[#route.path]
end

-- A bounded FIFO across all candidate keys. Repeated queries for the first
-- hero cannot starve later heroes when an engine callback times out.
local function dispatch(E,state,now)
    if state.pending then return end
    local entry,cacheKey
    for key,candidate in pairs(state.entries)do
        if candidate.want and (not entry or (candidate.lastAttempt or -math.huge)<(entry.lastAttempt or -math.huge)
            or candidate.lastAttempt==entry.lastAttempt and key<cacheKey)then entry,cacheKey=candidate,key end
    end
    if not entry then return end
    local input=entry.want;entry.want=nil;entry.lastAttempt=now
    local request={requestedAt=now,entry=entry,key=cacheKey,origin=input.origin,target=input.target}
    state.pending=request;entry.request=request
    -- R292 actual client ABI: number, number, table. The second engine
    -- metric is diagnostic only; do not invent risk semantics for it.
    local ok,err=pcall(E.GeneratePath,request.origin,request.target,{},function(length,engineMetric,path)
        if state.pending~=request or request.expired or state.entries[cacheKey]~=entry
            or entry.request~=request then return end
        state.pending=nil;entry.request=nil
        local clock=E.DotaTime()
        if not finite(clock)or clock<request.requestedAt or clock-request.requestedAt>1.5 then
            entry.failedAt=finite(clock)and clock or request.requestedAt;entry.reason='navigation-response-stale';return
        end
        local parsed,ready,why,measured
        if finite(engineMetric)and type(path)=='table'then
            parsed,ready,why,measured=pcall(parse,E,request.origin,request.target,length,path,clock)
            if not parsed then ready,why=nil,'navigation-path-malformed'end
        else ready,why=nil,'navigation-callback-shape'end
        state.callbacks=(state.callbacks or 0)+1
        if state.trace then state.trace(why,length,type(path)=='table'and #path or nil,cacheKey,
            type(length)..'/'..type(engineMetric)..'/'..type(path),engineMetric,measured)end
        if ready then entry.ready=ready;entry.failedAt=nil;entry.reason=nil
        else entry.ready=nil;entry.failedAt=clock;entry.reason=why end
    end)
    if not ok then
        if state.pending==request then state.pending=nil end
        request.expired=true;entry.request=nil;entry.failedAt=now;entry.reason='navigation-api-error'
        state.lastError=tostring(err)
    end
end

function M.SetTasks(state,keys)
    for key,entry in pairs(state.entries or {})do
        if not keys[entry.taskKey]then
            if state.pending and state.pending.entry==entry then state.pending.expired=true;state.pending=nil end
            state.entries[key]=nil
        end
    end
end

function M.Query(E,member,target,key,now,state)
    state.entries=state.entries or {}
    if type(E.GeneratePath)~='function'then return nil,'navigation-api-unavailable'end
    local origin=member:GetLocation()
    if not point(origin)or not point(target)or not finite(now)then return nil,'navigation-input-unknown'end
    local cacheKey=member:GetPlayerID()..'/'..key
    local entry=state.entries[cacheKey]or {taskKey=key};state.entries[cacheKey]=entry
    if state.pending and (now<state.pending.requestedAt or now-state.pending.requestedAt>1.5)then
        local expired=state.pending;expired.expired=true;state.pending=nil
        if expired.entry.request==expired then
            expired.entry.request=nil;expired.entry.failedAt=now;expired.entry.reason='navigation-timeout'
            if state.trace then state.trace('navigation-timeout',nil,nil,expired.key)end
        end
    end
    local usable,reason=rebase(E,entry and entry.ready,origin,target,now)
    local refresh=not usable or now-entry.ready.readyAt>=2 or distance(entry.ready.origin,origin)>500
    if entry and entry.failedAt and now>=entry.failedAt and now-entry.failedAt<2 then
        entry.want=nil;dispatch(E,state,now)
        return usable,usable and 'navigation-ready'or entry.reason
    end
    if refresh then
        if not entry.request then entry.want={origin=copy(E,origin),target=copy(E,target)}end
        dispatch(E,state,now)
        -- Some engines/fixtures return the callback synchronously. Never rely
        -- on that: an unfinished request remains an explicit pending result.
        usable,reason=rebase(E,entry.ready,origin,target,now)
    else entry.want=nil end
    if usable then return usable,'navigation-ready'end
    if entry and entry.reason then return nil,entry.reason end
    return nil,state.pending and 'navigation-pending'or reason or 'navigation-pending'
end
return M
