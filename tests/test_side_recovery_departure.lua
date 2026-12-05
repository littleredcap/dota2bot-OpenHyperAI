-- R251's observed departure, plus controlled successor/no-successor boundaries.
-- Risk planner results below are explicit boundary inputs, not a recreated map.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function cut(s,a,z)
    local i=assert(s:find(a,1,true),a);return s:sub(i,assert(s:find(z,i+#a,true),z)-1)
end
local helper=read('tests/test_side_recovery_handoff_probe.lua')
local create,source=assert(loadstring(helper:sub(1,assert(helper:find('\ndo\n',1,true))-1)
    ..'\nreturn fixture,source'))()
local count=0
local function check(value,why)count=count+1;assert(value,why)end
local function scene()
    local s,b,J,e=create(source)
    local baseRequire=e.require
    e.require=function(name)
        if name:find('lane_navigation_handoff',1,true) then return dofile('bots/FunLib/lane_navigation_handoff.lua') end
        return baseRequire(name)
    end
    J.Customize.TestSideRecoveryTransit=true;J.Customize.TestSideLaneNavigationHandoff=true
    J.Customize.TraceEngineDispatch=false
    J.CanNotUseAction=function()return s.busy==true end
    J.HasPendingLaningLastHit=function()return s.pending==true end
    J.IsAttacking=function()return s.windup==true end
    J.GetSideLaneReturnPoint=function()
        if s.ready then return 4200,false,nil,nil,nil,6,5100 end
    end
    J.IsValid=function(u)return u~=nil end;J.CanBeAttacked=function()return true end
    b.GetAttackRange=function()return s.range or 150 end
    b.GetNearbyLaneCreeps=function(_,radius)
        local range=b:GetAttackRange()
        check(radius==(range<310 and 1200 or math.min(1600,math.max(800,range+300))),
            'recovery admission observes the same literal creep radius as Lane')
        return s.wave and {{CanBeSeen=function()return true end}} or {}
    end
    b.NumQueuedActions=function()return s.queued or 0 end
    e.BOT_ACTION_TYPE_ATTACK=4;e.BOT_ACTION_TYPE_IDLE=1;e.BOT_MODE_ROAM=3
    setfenv(assert(loadstring(cut(source,'local function LaneApproachHealthFloor(',
        'function J.QualifyLaneCreepApproach('))),e)()
    setfenv(assert(loadstring(cut(source,'function J.ObserveSideRecoveryTransit(',
        'function J.KeepSideRecoveryTransit('))),e)()
    b.ohaSideRecoveryTransit=nil
    s.now,s.hp,s.maxHealth,s.mode,s.action,s.home,s.hit=216.5,294/920,920,4,2,11200,true
    return s,b,J,e
end

do
    local s,b,J=scene()
    J.ObserveSideRecoveryTransit(b)
    check(b.ohaSideRecoveryTransit~=nil,
        'R251: a real low-state Lane departure before four minutes must enter the shared recovery owner')
    check(not J.KeepSideRecoveryTransit(b),'the first departure observation alone is not progress')
    s.now,s.home=217.2,11000;J.ObserveSideRecoveryTransit(b)
    check(J.KeepSideRecoveryTransit(b),'actual retreat progress makes the same bounded owner eligible')
    check(J.KeepSideRecoveryDesire(b,-.45)==.86,'routine bid decay cannot strand the observed departure')
    local trip=b.ohaSideRecoveryTransit;local deadline=trip.untilTime
    s.now,s.hp,s.home=217.3,.50,10970
    check(J.KeepSideRecoveryTransit(b),'50 percent alone is not a qualified lane return')
    check(trip.untilTime==deadline,'readers never renew a trip while waiting for a successor')
    s.hp,s.ready=.62,true
    local point=J.GetSideRecoveryReturnPoint(b)
    check(point==4200,'the existing fully qualified return planner supplies the successor')
    local keep,reason=J.KeepSideRecoveryTransit(b)
    check(not keep and reason=='lane-return-ready','Lane and Retreat release to the same real successor')
    check(b.ohaSideRecoveryTransit==trip,'a read-only offer cannot retire a recovery trip')
end
do
    local s,b,J=scene();s.range=600
    J.ObserveSideRecoveryTransit(b)
    check(b.ohaSideRecoveryTransit~=nil,'a ranged departure uses its actual Lane scan')
    s.now,s.home=217.2,11000;J.ObserveSideRecoveryTransit(b)
    J.IsCore=function()return false end;s.now,s.hp,s.ready=217.3,.62,true
    check(J.KeepSideRecoveryTransit(b),'a support uses the same still-unready body gate as its own return planner')
    s.hp=.65
    check(J.GetSideRecoveryReturnPoint(b)==4200,'the qualified support return uses the shared completion gate')
end
do
    local s,b,J=scene();s.hp=.62
    J.ObserveSideRecoveryTransit(b)
    check(b.ohaSideRecoveryTransit==nil,'a body-ready hero never starts a recovery trip merely from an old Retreat mode')
end
do
    local s,b,J=scene();s.lane=1
    J.ObserveSideRecoveryTransit(b);s.now,s.home=217.2,11000;J.ObserveSideRecoveryTransit(b)
    check(J.KeepSideRecoveryTransit(b),'the identical top-lane departure shares the same recovery contract')
end
for _,kind in ipairs({'before-phase','mid','not-retreat','idle','not-hit','visible-wave','navigation-off'})do
    local s,b,J=scene()
    if kind=='before-phase'then s.now=39
    elseif kind=='mid'then s.lane=2
    elseif kind=='not-retreat'then s.mode=13
    elseif kind=='idle'then s.action=1
    elseif kind=='not-hit'then s.hit=false
    elseif kind=='visible-wave'then s.wave=true
    elseif kind=='navigation-off'then J.Customize.TestSideLaneNavigationHandoff=false end
    J.ObserveSideRecoveryTransit(b)
    check(b.ohaSideRecoveryTransit==nil,'no new departure from '..kind)
end
for _,kind in ipairs({'expired','clock-reversed','other-duty','reversal','jump','busy','queue','pending','windup','teleport','dead','local-tower','no-return'})do
    local s,b,J=scene()
    J.ObserveSideRecoveryTransit(b);s.now,s.home=217.2,11000;J.ObserveSideRecoveryTransit(b)
    s.now,s.hp,s.ready=217.3,.62,true
    if kind=='expired'then s.now=247
    elseif kind=='clock-reversed'then s.now=200
    elseif kind=='other-duty'then s.mode=2
    elseif kind=='reversal'then s.home=11056
    elseif kind=='jump'then s.home=10099
    elseif kind=='busy'then s.busy=true
    elseif kind=='queue'then s.queued=1
    elseif kind=='pending'then s.pending=true
    elseif kind=='windup'then s.windup=true
    elseif kind=='teleport'then s.tp=true
    elseif kind=='dead'then s.dead=true
    elseif kind=='local-tower'then s.hold=true
    elseif kind=='no-return'then s.ready=false end
    check(J.GetSideRecoveryReturnPoint(b)==nil,'no successor from '..kind)
end

-- Exercise the actual existing Roam bidder and selected executor too.
local native=read('tests/test_native_side_lane_handoff.lua')
local make=assert(loadstring(native:sub(1,assert(native:find('\nlocal function selectRoam(',1,true))-1)
    ..'\nreturn fixture'))()
local function nativeScene()
    local s=make();local J,e,b=s.env.J,s.env,s.bot
    e.BOT_MODE_RETREAT=4;e.BOT_MODE_FARM=17
    J.Customize.NativeSideLaneTaskHandoff=true;J.Customize.TestSideRecoveryTransit=true
    local trip={started=200,at=217,distance=11000,untilTime=219,departure='lane-state-release'}
    b.ohaSideRecoveryTransit=trip;s.now,s.mode,s.action,s.hp=217.3,4,2,620
    s.returnPoint={x=0,y=4200}
    e.GetUnitToLocationDistance=function(unit,point)
        return math.abs(unit:GetLocation()-(type(point)=='table' and point.y or point))
    end
    J.KeepSideRecoveryTransit=function()return false end
    J.GetSideLaneReturnPoint=function()
        if not s.unavailable then return s.returnPoint,false,nil,nil,nil,6,5100 end
    end
    J.GetHP=function()return s.hp/1000 end
    J.GetTeamFountain=function()return -11000 end
    J.HasPendingLaningLastHit=function()return false end
    J.HasPendingRecoveryTreeItem=function()return false end
    J.GetLaningHoldTower=function()return nil end
    b.IsChanneling=function()return s.channel==true end
    local baseRequire=e.require
    e.require=function(name)
        if name:find('side_recovery_transit',1,true) then return dofile('bots/FunLib/side_recovery_transit.lua') end
        return baseRequire(name)
    end
    setfenv(assert(loadstring(cut(source,'function J.GetSideRecoveryReturnPoint(',
        'function J.KeepSideRecoveryDesire('))),e)()
    return s,trip
end
do
    local s,trip=nativeScene()
    s.env.J.Customize.TraceEngineDispatch=true
    check(s.handoff.Desire(s.bot)==.84,'the confirmed recovery successor can bid from old Retreat')
    check(#s.commands==0 and s.bot.ohaSideRecoveryTransit==trip,'a bid cannot move or clear its predecessor')
    s.mode=6;s.handoff.Think(s.bot)
    check(#s.commands==1 and s.commands[1][1]=='move' and s.commands[1][2]==s.returnPoint,
        'only the existing selected executor submits the qualified lane return')
    check(s.bot.ohaSideRecoveryTransit==nil and s.bot.ohaSideLaneReturnUntil==s.now+50,
        'only actual return submission transfers recovery ownership')
    check(s.bot.ohaNativeSideLaneTask.kind=='rejoin' and s.bot.ohaNativeSideLaneTask.expires==s.now+6,
        'handoff retains the original existing leg budget')
    check(s.probeDetails:find('recoveryFrom=200',1,true) and s.probeDetails:find('departure=lane-state-release',1,true),
        'the actual original order receipt identifies the accepted recovery predecessor')
end
do
    local s,trip=nativeScene();s.mode=6
    s.env.J.IssueOwnedAction=function()return nil end
    s.handoff.Think(s.bot)
    check(#s.commands==0 and s.bot.ohaSideRecoveryTransit==trip,
        'a rejected return submission cannot erase the original recovery owner')
end
do
    local s,trip=nativeScene()
    check(s.handoff.Desire(s.bot)==.84,'candidate exists before selection')
    s.unavailable=true;s.mode=6;s.handoff.Think(s.bot)
    check(#s.commands==0 and s.bot.ohaSideRecoveryTransit==trip,
        'a vanished successor cannot issue or erase the original recovery owner')
end
for _,kind in ipairs({'pressure','yield','queue','channel','teleport','windup','defense'})do
    local s,trip=nativeScene()
    if kind=='pressure'then s.pressure=true
    elseif kind=='yield'then s.yield=-300
    elseif kind=='queue'then s.queued=1
    elseif kind=='channel'then s.channel=true
    elseif kind=='teleport'then s.teleport=true
    elseif kind=='windup'then s.windup=true
    elseif kind=='defense'then s.defense={} end
    local _,offer=s.handoff.Desire(s.bot)
    check(not offer or offer.recoveryTrip~=trip,'necessary work cannot be displaced by recovery return: '..kind)
    check(#s.commands==0 and s.bot.ohaSideRecoveryTransit==trip,'negative bids remain read-only: '..kind)
end
print('PASS: '..count..' real departure and qualified recovery-return ownership checks')
