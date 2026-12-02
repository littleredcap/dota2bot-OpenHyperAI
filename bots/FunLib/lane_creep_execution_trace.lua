-- Diagnostic copies only. No policy may consume these records or use them as
-- permission to issue, cancel, retry or extend an engine action.
local M = {}
local field = 'ohaLaneCreepExecutionTrace'
local function finite(v) return type(v)=='number' and v==v and math.abs(v)<math.huge end
function M.Enabled(config)
    return config ~= nil and config.TraceLaneCreepExecution == true
        and config.TraceEngineDispatch == true and config.TraceSideLaneExit == true
end
local function clock()
    local ok,value=pcall(DotaTime)
    if ok and finite(value) and value>=0 and value<150 then return value end
end
local function method(actor,name,...)
    local ok,value=pcall(function(object,key,...) return object[key](object,...) end,actor,name,...)
    if ok and value~=nil then return value end
    return nil,ok and 'nil-result' or tostring(value):sub(1,100)
end
local function vector(point)
    if point==nil then return nil end
    local ok,x,y,z=pcall(function() return point.x,point.y,point.z end)
    if not ok or not finite(x) or not finite(y) then return nil end
    return {x=x,y=y,z=finite(z) and z or nil}
end
local function xy(point)
    if not point then return '-' end
    return string.format('%.3f,%.3f',point.x,point.y)..(point.z~=nil and string.format(',%.3f',point.z) or '')
end
local function show(value) return value==nil and '-' or tostring(value) end
local function bucket(actor)
    local ok,state=pcall(function() return actor and actor[field] end)
    if ok and type(state)=='table' then return state end
end
local function active(state,now)
    local diag=state and state.diag
    if diag and now>=diag.issuedAt and now<diag.expires then return diag end
end
local function snapshot(actor,diag,now)
    local s={clock=now,errors={}}
    local function get(name,kind,...)
        local value,reason=method(actor,name,...)
        if (kind=='number' and not finite(value)) or (kind=='boolean' and type(value)~='boolean') then
            s.errors[#s.errors+1]=name..':'..(reason or 'invalid-value');return nil
        end
        return value
    end
    s.mode=get('GetActiveMode','number')
    s.action=get('GetCurrentActionType','number')
    s.q=get('NumQueuedActions','number')
    if s.q and s.q>0 then s.queued=get('GetQueuedActionType','number',0)
    elseif s.q==0 then s.queued='none' end
    s.using=get('IsUsingAbility','boolean')
    s.casting=get('IsCastingAbility','boolean')
    s.channel=get('IsChanneling','boolean')
    s.tp=get('HasModifier','boolean','modifier_teleporting')
    s.root=get('IsRooted','boolean')
    s.stun=get('IsStunned','boolean')
    local ok,authority=pcall(function() return actor.ohaLaneCreepApproachLastOrder end)
    s.authority=not ok and 'unknown' or authority==nil and 'nil' or authority==diag.authority and 'same' or 'replaced'
    s.authorityRef=ok and authority and tostring(authority) or '-'
    -- Clock, callback, callSeq and XY deliberately do not trigger a state event.
    s.key=table.concat({show(s.mode),show(s.action),show(s.q),show(s.queued),s.authority,s.authorityRef,
        show(s.using),show(s.casting),show(s.channel),show(s.tp),show(s.root),show(s.stun),table.concat(s.errors,',')},'|')
    return s
end
local function position(actor,s,diag)
    local point,reason=method(actor,'GetLocation')
    s.point=vector(point);s.positionEvaluated=true
    if s.point then
        local dx,dy=s.point.x-diag.point.x,s.point.y-diag.point.y
        s.distance=math.sqrt(dx*dx+dy*dy)
    else s.positionError=reason or 'invalid-point' end
end
local function emit(diag,s,name,phase,seq)
    -- Format from this captured snapshot. Probe.Emit would query current actor
    -- state again and could make a saved entry look like a different frame.
    pcall(function()
        print(string.format('[OHA engine] %.2f p=%s %s lane-creep-execution mode=%s desire=- action=%s q=%s pos=%s %s',
            s.clock,show(diag.player),diag.hero,show(s.mode),show(s.action),show(s.q),
            s.point and string.format('%.3f,%.3f',s.point.x,s.point.y) or '-,-',
            table.concat({'TraceLaneCreepExecution=true','id='..diag.id,'callback='..name,'phase='..phase,
                'callSeq='..show(seq),'issuedAt='..diag.issuedAt,'deadline='..diag.expires,
                'purpose='..diag.purpose,'target='..diag.target,'origin='..xy(diag.origin),
                'moveMethod='..show(diag.method),
                'actualPoint='..xy(diag.point),'requested='..xy(diag.requested),
                'authority='..s.authority,'authorityRef='..s.authorityRef,'queued0='..show(s.queued),
                'using='..show(s.using),'casting='..show(s.casting),'channel='..show(s.channel),
                'tp='..show(s.tp),'root='..show(s.root),'stun='..show(s.stun),
                'positionEvaluated='..tostring(s.positionEvaluated==true),'xy='..xy(s.point),
                'distance='..show(s.distance),'positionError='..show(s.positionError),
                'getterErrors='..(#s.errors>0 and table.concat(s.errors,',') or '-')},' ')))
    end)
end
local function capture(actor,diag,now,force)
    local s=snapshot(actor,diag,now)
    local changed=s.key~=diag.lastKey
    local progress=diag.lastPositionAt==nil or now<diag.lastPositionAt or now-diag.lastPositionAt>=0.5
    if force or changed or progress then position(actor,s,diag) end
    return s,force or changed or progress
end
local function remember(diag,s)
    diag.lastKey=s.key
    if s.positionEvaluated then diag.lastPositionAt=s.clock end
end

function M.BeforeMove(config,actor)
    if not M.Enabled(config) then return end
    pcall(function()
        local state=bucket(actor)
        if not state or not state.diag then return end
        local now=clock();local diag=now and active(state,now)
        if not diag then return end
        local s=capture(actor,diag,now,true)
        emit(diag,s,'IssueQualifiedLaneCreepMove','before-next-move',nil);remember(diag,s)
    end)
end

function M.Register(config,actor,authority)
    if not M.Enabled(config) then return end
    pcall(function()
        local now=clock()
        if not now or type(authority)~='table' or not finite(authority.issuedAt)
            or not finite(authority.expires) or authority.issuedAt<0 or authority.expires<=authority.issuedAt
            or now<authority.issuedAt or now>=authority.expires or type(authority.purpose)~='string' then return end
        if actor.ohaLaneCreepApproachLastOrder~=authority then return end
        local point,origin=vector(authority.nativePoint),vector(authority.origin)
        if not point or not origin then return end
        local state=bucket(actor) or {nextId=0,callSeq=0}
        state.nextId=state.nextId+1
        local diag={id=state.nextId,authority=authority,issuedAt=authority.issuedAt,expires=authority.expires,
            purpose=authority.purpose,target=show(authority.target),origin=origin,point=point,
            requested=vector(authority.requested),player=method(actor,'GetPlayerID'),hero=method(actor,'GetUnitName') or '-'}
        diag.method=authority.moveOwner and authority.moveOwner.method
        state.diag=diag;actor[field]=state
        local s=capture(actor,diag,now,true)
        emit(diag,s,'IssueQualifiedLaneCreepMove','registered',nil);remember(diag,s)
    end)
end

local function entry(config,getActor,name)
    if not M.Enabled(config) then return nil end
    local ok,token=pcall(function()
        local actor=getActor() -- The caller supplies its existing local, never GetBot/Refresh.
        local state=bucket(actor)
        if not state or not state.diag then return nil end
        local now=clock();local diag=now and active(state,now)
        if not diag then return nil end
        state.callSeq=state.callSeq+1
        local s,wanted=capture(actor,diag,now,false)
        local t={actor=actor,state=state,diag=diag,seq=state.callSeq,snapshot=s,name=name,printed=wanted}
        if wanted then emit(diag,s,name,'entry',t.seq);remember(diag,s) end
        return t
    end)
    if ok then return token end
end
local function leave(config,getActor,token)
    if not token or not M.Enabled(config) then return end
    pcall(function()
        local now=clock()
        if not now then return end
        local actor=getActor()
        local s,wanted
        if actor~=token.actor then
            s={clock=now,authority='unknown',authorityRef='-',errors={'actor-replaced'},key='actor-replaced'}
            wanted=true -- Never read or attach the new actor to the old diagnostic order.
        else
            if now<token.diag.issuedAt or now>=token.diag.expires then return end
            s,wanted=capture(actor,token.diag,now,false)
            wanted=wanted or s.key~=token.snapshot.key
        end
        if wanted or token.printed then
            if not token.printed then emit(token.diag,token.snapshot,token.name,'entry',token.seq) end
            emit(token.diag,s,token.name,'exit',token.seq);remember(token.diag,s)
        end
    end)
end

function M.Wrap(config,getActor,name,original)
    if not M.Enabled(config) or type(original)~='function' then return original end
    return function(...)
        if not M.Enabled(config) then return original(...) end
        local token=entry(config,getActor,name)
        local function after(...)
            leave(config,getActor,token)
            return ...
        end
        -- No pcall around the original callback: execute once, preserve all nil
        -- returns, and let the exact original exception propagate naturally.
        return after(original(...))
    end
end
return M
