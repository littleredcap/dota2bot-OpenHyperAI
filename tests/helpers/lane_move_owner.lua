-- Install the real production J entry points/module in extracted consumers.
-- This supplies dependencies, never a replacement dispatch/ownership result.
return function(env)
    env.GetScriptDirectory=env.GetScriptDirectory or function() return 'bots' end
    local f=assert(io.open('bots/FunLib/jmz_func.lua','rb'))
    local text=f:read('*a');f:close()
    local first=assert(text:find('-- Lane movement ownership:',1,true))
    local last=assert(text:find('local TempMovableModifierNames =',first,true))
    local owner=assert(loadfile('bots/FunLib/lane_move_owner.lua'))()
    local previous=env.require
    env.require=function(path)
        if path=='bots/FunLib/lane_move_owner' then return owner end
        return previous(path)
    end
    setfenv(assert(loadstring(text:sub(first,last-1))),env)()
end
