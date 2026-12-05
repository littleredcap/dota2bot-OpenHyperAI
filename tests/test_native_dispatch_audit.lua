-- Real rate-limited Emit and actual Desire/Think wrappers. The planner is an
-- already-computed result: an observer must neither rerun it nor turn it into
-- a permission. This reproduces preview logs hiding the actual callback.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function section(s,a,z)
    local i=assert(s:find(a,1,true));return s:sub(i,assert(s:find(z,i+#a,true))-1)
end
local count=0
local function check(ok,why)count=count+1;assert(ok,why)end
local hand=read('bots/FunLib/native_side_lane_handoff.lua')
local probe=read('bots/FunLib/engine_probe.lua')
local start=hand:find('local function planAudit(',1,true)or assert(hand:find('function M.Desire(',1,true))
local stop=assert(hand:find('function M.End(',start,true))
local now,calls,lines,mode=100,0,{},1
local bot={ohaNativeSideLaneHandoff=true,IsAlive=function()return true end,IsIllusion=function()return false end,
    GetPlayerID=function()return 0 end,GetUnitName=function()return'npc_dota_hero_test'end,
    GetLocation=function()return{x=0,y=0}end,GetActiveMode=function()return mode end,
    GetActiveModeDesire=function()return .74 end,GetCurrentActionType=function()return 2 end,
    NumQueuedActions=function()return 0 end}
local J={Customize={TraceEngineDispatch=true,TraceNativeSideActions=true}}
local offer={kind='stage',point={},nativeMoveEvidence={},releasedMoveEvidence={}}
local env=setmetatable({M={},J=J,bid={stage=.82},BOT_MODE_ROAM=3,DotaTime=function()return now end,
    bot=bot,GetScriptDirectory=function()return'bots'end,trace=function()end,
    print=function(line)lines[#lines+1]=line end},{__index=_G})
local realProbe=setfenv(assert(loadstring(probe:sub(1,assert(probe:find('-- Actual returned bids',1,true))-1)..'\nreturn Probe')),env)()
env.require=function(path)
    if path=='bots/FunLib/engine_probe'then return realProbe end
    if path=='bots/FunLib/native_side_lane_handoff'then return env.M end
    error('unexpected dependency '..path)
end
env.plan=function(actor,audit,selected)
    check(actor==bot,'only the original actor reaches the planner');calls=calls+1
    if mode==3 then check(selected==offer and selected.nativeMoveEvidence==offer.nativeMoveEvidence
        and selected.releasedMoveEvidence==offer.releasedMoveEvidence,
        'Think receives the complete actual selected provenance without dropping either release source')end
    if audit then audit.lastHitStep='candidate';audit.lastHitStepModel='complete' end
    return mode==3 and{kind='stage',keep=true}or offer
end
setfenv(assert(loadstring(hand:sub(start,stop-1)..'\n'..section(hand,'function M.Think(','\nreturn M'))),env)()
local a,selected=env.M.Desire(bot,nil,'lane-preview')
local z,again=env.M.Desire(bot,nil,'roam')
check(a==.82 and z==a and selected==offer and again==offer and calls==2,'source logging preserves the bid and selected object without another plan')
check(#lines==2,'a Lane preview must not consume the actual Roam audit slot')
check(lines[1]:find('native-side-lane-preview',1,true)and lines[2]:find('native-side-work-plan',1,true),
    'the real emitter records both callback sources at the same clock')
check(lines[1]:find('source=lane-preview',1,true)and lines[2]:find('source=roam',1,true),
    'a preview can no longer masquerade as a selected Roam callback')
mode=3;env.M.Think(bot,offer)
check(calls==3 and #lines==3 and lines[3]:find('native-side-think-plan',1,true),
    'actual Think logs its one fresh plan on its own rate key')
check(offer.kind=='stage'and selected==offer,'logging never replaces a selected offer')
mode=4;env.M.Think(bot,offer)
check(calls==3,'a stale mode is observed without planning or issuing')

-- Use the actual outer Roam GetDesire callback, with its already-decided owner.
local roam=read('bots/mode_roam_generic.lua')
env.ThinkGeneralRoaming=function()end;env.ThinkIndividualRoaming=function()end
env.roamExecutor=env.ThinkGeneralRoaming;env.shouldGoBackToFountain=true
env.GetDesireHelper=function()return .82 end
setfenv(assert(loadstring(section(roam,'function GetDesire()','function GetDesireHelper()'))),env)()
local before=calls
check(env.GetDesire()==.82 and calls==before,'observing an earlier general winner does not run a native counter-bid')
check(lines[#lines]:find('native-side-roam-bid-general',1,true)and lines[#lines]:find('home=true',1,true),
    'the actual chosen owner and its existing recovery state remain attributable')
env.GetDesireHelper=function()env.nativeSideTaskSelected=true;env.nativeSideSelectedOffer=offer;return .82 end
check(env.GetDesire()==.82 and calls==before,'native choice logging does not repeat qualification')
check(lines[#lines]:find('native-side-roam-bid-native',1,true)and lines[#lines]:find('selected=true',1,true),
    'changing actual owners does not hide the native selection behind another owner rate key')
print('PASS native dispatch audit provenance '..count..' checks')
