local env=setmetatable({GetScriptDirectory=function() return 'bots' end,
    require=function(p) return dofile(p..'.lua') end},{__index=_G})
local gate=setfenv(assert(loadfile('bots/FunLib/outer_defense_tp_gate.lua')),env)()
local key='npc_dota_goodguys_tower2_bot'
local x={enabled=true,known=true,key=key,anchor=key,requester=1,owner=3,
    now=1390.93,at=1390.8,onStation=true,safeOwner=true,impact=1.24,deadline=4}
assert(gate.ShouldHold(x))
for prop,value in pairs({enabled=false,known=false,emergency=true,needsCover=true,requester=3,
    onStation=false,safeOwner=false,anchor='other-tower',at=1390,impact=3,deadline=1}) do
    local old=x[prop]
    x[prop]=value
    assert(not gate.ShouldHold(x),'preserve legacy scroll when '..prop)
    x[prop]=old
end
x.key='npc_dota_goodguys_tower3_bot'
x.anchor=x.key
assert(not gate.ShouldHold(x),'do not intercept high-ground rescue')
print('PASS: only an already-safe independent same-tower clearer can veto a legacy defense scroll')
