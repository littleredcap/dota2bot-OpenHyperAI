local function extract(path,a,b)
    local f=assert(io.open(path,'rb')); local s=f:read('*a'); f:close()
    local x=assert(s:find(a,1,true)); return s:sub(x,assert(s:find(b,x,true))-1)
end
local now, distance, state, flying, exposed, unsafe = 780, 9300, 2, true, false, false
local sent, ready, courierDistance = {}, true, 400
local bot, courier = {}, {}
bot.theCourier = courier
bot.currBuyingBasicItemList = {}
local function yes() return true end
local function no() return false end
courier.IsNull = no
courier.IsAlive = yes
courier.GetHealth = function() return 8 end
courier.GetMaxHealth = courier.GetHealth
courier.DistanceFromFountain = function() return courierDistance end
courier.GetCurrentMovementSpeed = function() return 340 end
courier.GetAbilityByName = function()
    return {IsFullyCastable=function() return ready end}
end
bot.IsAlive = yes
bot.HasModifier = no
bot.GetLevel = function() return 10 end
bot.GetCourierValue = function() return 0 end
bot.GetStashValue = function() return 100 end
bot.ActionImmediate_Courier = function(_, c, action)
    assert(c==courier); sent[#sent+1]=action
    if action==1 then ready=false end
end
local J = {Customize={TestReserveCourierBurst=true}, SetReportMotive=function() end}
local Supply = {ObserveCourier=function() end, IsCourierExposed=function() return exposed end,
    CanDeliverCourier=function() return not unsafe end,
    GetOrdinaryCourierDispatch=function() return not unsafe end,
    GetCourierRecipientVeto=function() end,
    NoteOrdinaryCourierDispatch=function() end, NoteOrdinaryCourierRecall=function() end}
local X = {IsCourierTargetedByUnit=no, IsInvFull=no, GetNumStashItem=function() return 1 end}
local env = setmetatable({bot=bot, J=J, X=X, Supply=Supply, DotaTime=function() return now end,
    GetCourierState=function() return state end, IsFlyingCourier=function() return flying end,
    GetUnitToUnitDistance=function() return distance end,
    GetScriptDirectory=function() return 'bots' end, require=function() return Supply end,
    COURIER_STATE_AT_BASE=2, COURIER_STATE_RETURNING_TO_BASE=8, COURIER_STATE_DEAD=9,
    COURIER_STATE_DELIVERING_ITEMS=4, COURIER_STATE_IDLE=3,
    COURIER_ACTION_BURST=1, COURIER_ACTION_TAKE_STASH_ITEMS=2, COURIER_ACTION_RETURN_STASH_ITEMS=3}, {__index=_G})
setfenv(assert(loadstring(extract('bots/FunLib/lane_supply.lua','function Supply.ShouldReserveOrdinaryCourierBurst','local function deliveryTime'))),env)()
local raw = extract('bots/ability_item_usage_generic.lua','local nCourierLastActionTime = -90','function X.GetBotCourier')
local function build()
    sent,ready,now = {},true,780
    return setfenv(assert(loadstring(raw .. 'return CourierUsageComplement')),env)()
end
local think = build()
think()
assert(#sent==1 and sent[1]==2 and ready, 'long safe stash departure still issued without spending escape burst')
now,state,courierDistance,exposed = 801,4,7400,true
think()
assert(#sent==3 and sent[2]==3 and sent[3]==1, 'actual exposure can still order return and spend preserved burst')
state,courierDistance,exposed = 2,400,false
think=build(); distance=1000; think()
assert(#sent==2 and sent[2]==1, 'safe short flight retains departure burst')
think=build(); distance=9300; J.Customize.TestReserveCourierBurst=false; think()
assert(#sent==2 and sent[2]==1, 'default off preserves old actions')
think=build(); J.Customize.TestReserveCourierBurst=true; unsafe=true; think()
assert(#sent==0, 'reserve cannot bypass the existing route gate')
think=build(); unsafe=false; flying=false; think()
assert(#sent==2 and sent[2]==1, 'non-flying path not reclassified')
print('PASS: courier reserve preserves long-flight escape burst without changing route gating or short sends.')
