local f=assert(io.open('bots/mode_defend_tower_mid_generic.lua','rb'))
local text=f:read('*a'); f:close()
local function v(x,y) return {x=x,y=y} end
local function dist(a,b) return ((a.x-b.x)^2+(a.y-b.y)^2)^0.5 end
local tower={IsNull=function()return false end,IsAlive=function()return true end,
    GetLocation=function()return v(-3008,-2744)end}
local scrolling,tp=false,{}
local bot={GetPlayerID=function()return 1 end,GetCurrentMovementSpeed=function()return 300 end,
    HasModifier=function()return scrolling end, x=-6036,y=-5816,
    ohaOuterTowerHoldUntil=996,
    _defend={waveClearLane=2,waveClearRearTower=tower,waveClearTeleport=v(-3008,-2000),waveClearReach=550}}
local a=assert(text:find('local function MidTask(',1,true))
local b=assert(text:find('function GetDesire()',a+1,true))
local mid=setfenv(assert(loadstring(text:sub(a,b-1)..'\nreturn MidTask')),
    setmetatable({bot=bot,LANE_MID=2,DotaTime=function()return 995.5 end,
        GetIncomingTeleports=function()return tp end,GetUnitToLocationDistance=dist},{__index=_G}))()
local walk=mid(.924)
assert(walk.eta>12 and walk.key=='mid@-3008,-2744','R157: a proposed teleport does not make Sniper a 4.5-second responder')
scrolling=true
tp={{playerid=1,location=v(-2200,-2000),time_remaining=1.33}}
assert(mid(.924).eta==walk.eta,'an unrelated or changed destination is not proof of this arrival')
tp[1].location=v(-3008,-2000)
local incoming=mid(.924)
assert(incoming.eta>1.33 and incoming.eta<3,'include the remaining channel and reach from a matching real landing')
bot._defend.waveClearRearTower=nil
local noTower,reason=mid(.924)
assert(not noTower and reason=='no-live-tower','a stale outer reservation cannot index a missing local guard')
print('PASS: mid shadow distinguishes a ranked TP proposal from a real channel and action range')
