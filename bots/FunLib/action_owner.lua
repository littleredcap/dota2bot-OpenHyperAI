-- Submission identity only. Observing an API call never certifies execution.
local M = {}

local function record(actor, method, first, second)
    actor.ohaActionSequence = (actor.ohaActionSequence or 0) + 1
    local receipt = {id=actor.ohaActionSequence, method=method, actor=actor,luaArg1=first,luaArg2=second}
    -- Time of this returned Lua API call, never evidence of engine execution.
    local clock=rawget(_G,'DotaTime')
    if type(clock)=='function' then
        local ok,now=pcall(clock)
        if ok and type(now)=='number' and now==now and math.abs(now)<math.huge then receipt.luaCallClock=now end
    end
    if actor.GetActiveMode then
        local ok, mode=pcall(actor.GetActiveMode,actor)
        if ok then receipt.mode=mode end
    end
    actor.ohaActionSubmission = receipt
    actor.ohaLaneMoveOwner, actor.ohaLaneCreepApproachLastOrder = nil, nil
    return receipt
end

function M.Current(actor) return actor.ohaActionSubmission end
function M.Owns(actor, receipt)
    return receipt ~= nil and receipt.actor == actor and M.Current(actor) == receipt
end

function M.Install(api)
    if not api then return end
    if api.ohaActionObserverInstalled then return end
    local suffixes = {'AttackMove','AttackUnit','ClearActions','Delay','DropItem',
        'MoveDirectly','MovePath','MoveToLocation','MoveToUnit','PickUpItem',
        'PickUpRune','UseAbility','UseAbilityOnEntity','UseAbilityOnLocation',
        'UseAbilityOnTree','UseShrine'}
    for _,prefix in ipairs({'Action_','ActionQueue_','ActionPush_'}) do
        for _,suffix in ipairs(suffixes) do
            local name=prefix..suffix
            local original=api[name]
            if type(original)=='function' then
                api[name]=function(actor,...)
                    local first,second=...
                    -- An installed controller may own a bounded action domain.
                    -- Rejection happens before the real API and therefore gets
                    -- no submission identity. No policy means original behavior.
                    local policy=actor.ohaActionPolicy
                    if type(policy)=='function' then
                        local ok,allowed=pcall(policy,actor,name,first,second)
                        if not ok or allowed~=true then
                            local clock=rawget(_G,'DotaTime')
                            local now
                            if type(clock)=='function' then
                                local timed,value=pcall(clock)
                                if timed then now=value end
                            end
                            actor.ohaActionPolicyRejected={method=name,unknown=not ok,
                                clock=now,submission=type(actor.ohaActionSubmission)=='table'
                                    and actor.ohaActionSubmission.id or nil}
                            return
                        end
                    end
                    local observer = actor.ohaActionSubmissionObserver
                    local before
                    if type(observer)=='function' then
                        local ok, snapshot=pcall(observer,actor,'before',name)
                        if ok then before=snapshot
                        else actor.ohaActionObserverErrors=(actor.ohaActionObserverErrors or 0)+1 end
                    end
                    local function after(...)
                        local receipt=record(actor,name,first,second)
                        if type(observer)=='function' then
                            local ok=pcall(observer,actor,'after',name,before,receipt)
                            if not ok then actor.ohaActionObserverErrors=(actor.ohaActionObserverErrors or 0)+1 end
                        end
                        return ...
                    end
                    return after(original(actor,...))
                end
            end
        end
    end
    api.ohaActionObserverInstalled = true
end

function M.Issue(actor, source, method, ...)
    local before=M.Current(actor)
    actor[method](actor,...)
    local receipt=M.Current(actor)
    -- A call rejected before the observed API boundary acquires no identity.
    if receipt==before then return nil end
    receipt.source=source
    return receipt
end

function M.Cancel(actor, receipt, stop)
    if not M.Owns(actor,receipt) then return false end
    if receipt.mode~=nil and actor.GetActiveMode and actor:GetActiveMode()~=receipt.mode then return false end
    for _,name in ipairs({'IsUsingAbility','IsCastingAbility','IsChanneling'}) do
        if actor[name] and actor[name](actor) then return false end
    end
    if actor.HasModifier and actor:HasModifier('modifier_teleporting') then return false end
    if actor.NumQueuedActions and actor:NumQueuedActions()>0 then return false end
    actor:Action_ClearActions(stop~=false)
    -- Boundary doubles need the same terminal ownership as the client adapter.
    if M.Current(actor)==receipt then actor.ohaActionSubmission=nil end
    return true
end

return M
