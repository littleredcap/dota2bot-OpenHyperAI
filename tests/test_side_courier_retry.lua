local R = dofile('bots/FunLib/side_courier_retry.lua')
local function dist(a,b)
    return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
end
local start={x=-6760,y=-6496}
local function trip(t,x,y,value)
    return {at=t,from=start,to={x=x,y=y},value=value or 150}
end
local state
local function send(x, accepted) state=R.NoteDispatch(state,x,accepted) end
local function recall(t,why,accepted) R.NoteRecall(state,t,why,accepted) end
send(trip(172.03,6297,-4154),true); recall(172.53,'delivery-route',true)
local next=trip(193.03,6224,-4287)
assert(not R.GetHoldUntil(state,next,dist), 'one failed route cannot suppress a new delivery')
send(next,true); recall(193.53,'delivery-route',true)
assert(R.GetHoldUntil(state,trip(199.53,6316,-3699),dist)==203.53,'R160 3:19.53 repeats two recent quick recalls')
assert(not R.GetHoldUntil(state,trip(199.53,6316,-3699,250),dist),'a different cargo load is evaluated anew')
assert(not R.GetHoldUntil(state,trip(199.53,650,-6200),dist),'a moved recipient is eligible immediately')
assert(not R.GetHoldUntil(state,trip(199.53,-4700,-6300),dist),'an inward meeting is eligible immediately')
assert(not R.GetHoldUntil(state,trip(203.53,6316,-3699),dist),'no indefinite hold if position remains unchanged')
assert(not R.GetHoldUntil(state,trip(220.00,6316,-3699),dist),'older recalls are not permanent evidence')
state=nil
send(trip(180,6297,-4154),false); recall(180.5,'delivery-route',true)
assert(not state,'rejected launch cannot create an in-flight route')
send(trip(180,6297,-4154),true); recall(180.5,'delivery-route',false)
assert(state.active and #state.returns==0,'rejected return is not a recall')
recall(182,'recipient-teleport',true)
send(trip(183,6297,-4154),true); recall(183.5,'short-trajectory-contact',true)
send(trip(184,6297,-4154),true); recall(191,'delivery-route',true)
assert(not state.active and #state.returns==0,'real danger, teleport and long dispatches do not train the short route retry window')
print('PASS: ordinary courier retry suppresses repeated short same-cargo aborts, never actual route safety.')
do
    local f=assert(io.open('bots/FunLib/lane_supply.lua','rb'))
    local code=f:read('*a'); f:close()
    local a=assert(code:find('function Supply.GetCourierRecipientVeto',1,true))
    local b=assert(code:find('-- Never changes a delivery route',a,true))
    local now, lane, clear, holds, liveChecks = 172.03, 3, true, 0, 0
    local to, value, teleporting = {x=6297,y=-4154}, 150, false
    local S = {CanDeliverCourier=function(_,_,collect)
        liveChecks=liveChecks+1
        assert(collect==true or collect==false)
        return clear
    end}
    local J = {Customize={TestSideCourierRetryWindow=true},GetLocationToLocationDistance=dist}
    local env = setmetatable({Supply=S,J=J,DotaTime=function() return now end, LANE_TOP=1,LANE_BOT=3,
        trace=function(_,kind) if kind=='courier-retry-hold' then holds=holds+1 end end,
        GetScriptDirectory=function() return 'bots' end,
        require=function(path) assert(path=='bots/FunLib/side_courier_retry'); return R end}, {__index=_G})
    setfenv(assert(loadstring(code:sub(a,b-1))),env)()
    local bot={GetAssignedLane=function() return lane end,GetLocation=function() return to end,
        GetCourierValue=function() return 0 end,GetStashValue=function() return value end}
    bot.IsAlive=function() return true end
    bot.HasModifier=function(_,name) return teleporting and name=='modifier_teleporting' end
    local cour={GetLocation=function() return start end}
    teleporting=true
    assert(not S.GetOrdinaryCourierDispatch(bot,cour,true),'R160: a recipient already teleporting must not launch stash delivery')
    assert(not S.GetOrdinaryCourierDispatch(bot,cour,false),'a recipient already teleporting must not launch carry delivery')
    teleporting=false
    local can,p=S.GetOrdinaryCourierDispatch(bot,cour,true); assert(can)
    S.NoteOrdinaryCourierDispatch(bot,p,true); S.NoteOrdinaryCourierRecall(bot,172.53,'delivery-route',true)
    now,to=193.03,{x=6224,y=-4287}
    can,p=S.GetOrdinaryCourierDispatch(bot,cour,false); assert(can)
    S.NoteOrdinaryCourierDispatch(bot,p,true); S.NoteOrdinaryCourierRecall(bot,193.53,'delivery-route',true)
    now,to=199.53,{x=6316,y=-3699}
    clear=false
    assert(not S.GetOrdinaryCourierDispatch(bot,cour,true) and holds==0,'live danger has priority')
    clear=true
    assert(not S.GetOrdinaryCourierDispatch(bot,cour,true))
    assert(not S.GetOrdinaryCourierDispatch(bot,cour,false) and holds==2,'both ordinary launch paths share the same gate')
    lane=2
    assert(S.GetOrdinaryCourierDispatch(bot,cour,true),'mid is not in this experiment')
    lane=3; J.Customize.TestSideCourierRetryWindow=false
    assert(S.GetOrdinaryCourierDispatch(bot,cour,true) and liveChecks==7,'default off still checks every live route')
end
