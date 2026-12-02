-- Add only the real execution adapter dependencies to a tactical fixture.
return function(env, j, owner)
    env.J=j or env.J or env.jmz
    env.GetScriptDirectory=env.GetScriptDirectory or function()return 'bots'end
    owner=owner or assert(loadfile('bots/FunLib/action_owner.lua'))()
    local previous=env.require or require
    env.require=function(path)
        if path=='bots/FunLib/action_owner'then return owner end
        return previous(path)
    end
    local f=assert(io.open('bots/FunLib/jmz_func.lua','rb'));local s=f:read('*a');f:close()
    local a=assert(s:find('function J.IssueOwnedAction(',1,true))
    local b=assert(s:find('function J.SubmitLaneMove(',a,true))
    setfenv(assert(loadstring(s:sub(a,b-1))),env)()
    -- Install the same production API observer on each boundary-double actor.
    -- No fabricated receipt or always-success dispatcher is substituted.
    for _,name in ipairs({'IssueOwnedAction','CurrentActionSubmission','SubmitLaneMove','SubmitLaneMoveToUnit'})do
        local original=env.J[name]
        if original then
            env.J[name]=function(actor,...)
                owner.Install(actor)
                return original(actor,...)
            end
        end
    end
    return owner
end
