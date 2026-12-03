local f=assert(io.open('bots/FunLib/jmz_func.lua','rb'))
local src=f:read('*a'):gsub('\r\n','\n');f:close()
local first=assert(src:find('local function GetLaneRecoveryBudget(',1,true))
local last=assert(src:find('local function LaneHarassSupplyScore(',first,true))
local env=setmetatable({GetTeam=function() return 2 end},{__index=_G})
local budget=setfenv(assert(loadstring(src:sub(first,last-1)..'\nreturn GetLaneRecoveryBudget')),env)()
local side,visible,ready,slot,charges,queries=3,true,true,0,4,0
local item={IsNull=function() return false end,GetName=function() return 'item_magic_wand' end,
    GetCurrentCharges=function() return charges end,GetSpecialValueInt=function() return 15 end,
    IsFullyCastable=function()
        queries=queries+1
        assert(side==2,'enemy item readiness is private, public supplies must not depend on it')
        return ready
    end}
local unit={CanBeSeen=function() return visible end,HasModifier=function() return false end,
    GetTeam=function() assert(visible);return side end,
    GetItemInSlot=function(_,i) assert(visible);if i==slot then return item end end}
assert(budget(unit)==60 and queries==0,'public enemy charges retain their possible exchange recovery')
side,ready=2,false
assert(budget(unit)==0 and queries==1,'own real cooldown still excludes unavailable supplies')
ready=true
assert(budget(unit)==60,'an actually ready own Wand preserves its ordinary budget')
side,slot=3,6
assert(budget(unit)==0,'backpack charges are not an immediate recovery option')
slot,charges=0,0
assert(budget(unit)==0,'empty charges provide no recovery')
visible=false
assert(budget(unit)==0,'hidden inventory and team are not inspected')
print('PASS: public enemy recovery resources and real own readiness use distinct API contracts')
