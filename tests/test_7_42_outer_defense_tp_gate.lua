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

-- Exercise the production item-selection boundary rather than reproducing it.
local fd=assert(io.open('bots/ability_item_usage_generic.lua'))
local full=fd:read('*a');fd:close()
local chunk=assert(full:match('(local function ConsiderItemSlot%b().-)local function EmitOuterTP'))
local eligible, canStart, canLand, metadata = true,true,true,true
local observed=0
local item={GetName=function() return 'item_tpscroll' end}
local cfg={TestOuterDefenseTPGate=true}
local context=setmetatable({
    combatItems={},bot={GetItemInSlot=function() return item end},
    J={Customize=cfg,CanCastAbility=function() return true end,
        CanStartTeleportHere=function() return canStart end,CanLandByTeleport=function() return canLand end},
    X={IsItemInStash=function() return false end,
        ConsiderItemDesire={item_tpscroll=function() return eligible and 1 or 0,{},'ground',
            'ordinary',nil,nil,metadata and {source='planned',lane=2} end},
        HoldRedundantOuterDefenseTP=function(_,_,_,_,source)
            assert(source=='planned'); observed=observed+1; return true
        end},
},{__index=_G})
local selectSlot=setfenv(assert(loadstring(chunk..'return ConsiderItemSlot')),context)()
eligible=false
assert(selectSlot(0,false,false)==nil and observed==0,'old route refusal is not a new gate decision')
eligible=true
canStart=false
assert(selectSlot(0,false,false)==nil and observed==0)
canStart=true
canLand=false
assert(selectSlot(0,false,false)==nil and observed==0)
canLand=true
assert(selectSlot(0,false,false)==nil and observed==1,'all legacy checks allowed the scroll')
metadata=false
assert(selectSlot(0,false,false) and observed==1,'non-defense scroll remains unchanged')
metadata=true
cfg.TestOuterDefenseTPGate=false
assert(selectSlot(0,false,false) and observed==1,'rollback preserves original choice')
print('PASS: outer tower trial gate runs only after the original dispatch checks passed')
