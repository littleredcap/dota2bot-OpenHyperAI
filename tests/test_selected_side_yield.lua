local function read(path)
    local f = assert(io.open(path, 'rb'))
    local text = f:read('*a'); f:close(); return (text:gsub('\r\n','\n'))
end
local source = read('bots/FunLib/jmz_func.lua')
local first = assert(source:find('function J.KeepSelectedSideYield(', 1, true),
    'selected lane escape has no shared ownership check')
local last = assert(source:find('function J.GetSideLaneReturnScreen(', first, true))
local retreat = read('bots/mode_retreat_generic.lua')
local rf = assert(retreat:find('function GetDesire()', 1, true))
local rl = assert(retreat:find('function GetDesireHelper()', rf, true))
local lane = read('bots/mode_laning_generic.lua')
local lf = assert(lane:find('\t\tif point then\n            IssueSideLaneYield(', 1, true))
local ll = assert(lane:find('\t\tbot.ohaSideLaneYield = nil\n\tend', lf, true))
local yf = assert(lane:find('local function IssueSideLaneYield(',1,true))
local yl = assert(lane:find('-- Main Lane creep approach',yf,true))
local dispatch = assert(loadstring(lane:sub(yf,yl-1)..'return function()\n' .. lane:sub(lf,ll-1) .. '\nend'))

local function fixture()
    -- R172 6:22: a selected 540-unit rearward step still has time to finish.
    local s = {time=382.50, at=0, projected=90, action=2, mode=1, desire=1,
        safe=540, health=.71, enabled=true, dead=false, rooted=false}
    local bot = {ohaSideLaneYield={point=540, expires=384.60, issuedAt=382.23}}
    local cfg = {TestSelectedSideYield=true}
    local J = {Customize=cfg}
    bot.GetAssignedLane=function() return 3 end
    bot.GetActiveMode=function() return s.mode end
    bot.GetCurrentActionType=function() return s.action end
    bot.GetLocation=function() return s.at end
    bot.GetCurrentMovementSpeed=function() return 300 end
    bot.GetExtrapolatedLocation=function() return s.projected end
    bot.GetNearbyHeroes=function() return {} end
    bot.GetNearbyTowers=function() return {} end
    bot.IsAlive=function() return not s.dead end
    bot.IsIllusion=function() return false end
    bot.IsRooted=function() return s.rooted end
    bot.IsUsingAbility=function() return s.casting end
    bot.IsCastingAbility=bot.IsUsingAbility
    bot.IsChanneling=function() return s.channel end
    bot.HasModifier=function(_, name) return name=='modifier_teleporting' and s.tp end
    bot.Action_MoveToLocation=function(_,p)
        if s.settingUp then return end
        if s.moveSink then return s.moveSink(p) end
        error('a bid must not issue movement')
    end
    bot.Action_ClearActions=function() error('a bid must not cancel movement') end
    J.IsDisabled=function() return s.disabled end
    J.GetHP=function() return s.health end
    J.GetLocationToLocationDistance=function(a,b) return math.abs(a-b) end
    J.GetSideLaneYieldPoint=function(unit, enemies, tower, pressure, strict)
        assert(unit==bot and pressure==true and strict==true,
            'the existing point must pass the strict visible corridor check again')
        return s.safe, true
    end
    local env=setmetatable({J=J,bot=bot,SideTowerSafety={},
        DotaTime=function() return s.time end, GetDesireHelper=function() return s.desire end,
        GetUnitToLocationDistance=function(u,p) return math.abs(u:GetLocation()-p) end,
        LANE_TOP=1,LANE_BOT=3,BOT_MODE_LANING=1,BOT_MODE_RETREAT=4,
        BOT_ACTION_TYPE_MOVE_TO=2,BOT_MODE_DESIRE_ABSOLUTE=1,BOT_MODE_DESIRE_NONE=0,
        BOT_MODE_NONE=0,IsLocationVisible=function() return not s.hidden end,
        IsLocationPassable=function() return not s.blocked end,
        TraceLaneDecision=function() end,
        TraceSideTowerApproach=function() end,
    },{__index=_G})
    dofile('tests/helpers/lane_move_owner.lua')(env)
    s.settingUp=true
    bot.ohaSideLaneYield.order=J.SubmitLaneMove(bot,540,'fixture-yield')
    s.settingUp=false
    setfenv(assert(loadstring(source:sub(first,last-1))),env)()
    setfenv(assert(loadstring(retreat:sub(rf,rl-1))),env)()
    return s,bot,J,env,cfg
end

do
    local s,bot,J,env,cfg=fixture()
    assert(J.KeepSelectedSideYield(bot,1), 'keep a selected, progressing, newly rechecked short escape')
    assert(env.GetDesire()==0, 'native retreat must not take movement while that lane exit still owns it')
    assert(env.GetDesire()==0, 'evaluation order/repetition does not consume the selected exit')
    assert(bot.ohaSideLaneYield.point==540 and bot.ohaSideLaneYield.expires==384.60,
        'arbitration must neither change destination nor renew the deadline')
    cfg.TestSelectedSideYield=false
    assert(env.GetDesire()==1, 'one switch restores the original retreat bid')
end

do
    local s,bot,J,env=fixture()
    bot.ohaSideLaneYield=nil
    local orders=0
    s.moveSink=function(point) assert(point==540); orders=orders+1 end
    env.point,env.avoidControl=540,true
    local issue=setfenv(dispatch,env)()
    issue()
    local ticket=assert(bot.ohaSideLaneYield)
    assert(orders==1 and ticket.issuedAt==s.time and ticket.expires>s.time,
        'the actual selected Think records dispatch with its move, not from a bid')
    local deadline,issued=ticket.expires,ticket.issuedAt
    assert(env.GetDesire()==0 and orders==1, 'retreat arbitration adds no second movement owner')
    s.time=s.time+.1;issue()
    assert(ticket.expires==deadline and ticket.issuedAt==issued,
        'repeated selected ticks do not renew the same short exit')
end

for _,change in ipairs({
    function(s,b) b.ohaSideLaneYield.issuedAt=nil end,
    function(s,b) b.ohaSideLaneYield=nil end,
    function(s) s.time=384.61 end,
    function(s) s.time=382.1 end,
    function(s) s.at=500; s.projected=535 end,
    function(s) s.action=1 end,
    function(s) s.mode=4 end,
    function(s) s.projected=-100 end,
    function(s) s.safe=nil end,
    function(s) s.safe=600 end,
    function(s) s.desire=1.15 end,
    function(s) s.dead=true end,
    function(s) s.rooted=true end,
    function(s) s.disabled=true end,
    function(s) s.health=.30 end,
    function(s) s.hidden=true end,
    function(s) s.blocked=true end,
    function(s) s.casting=true end,
    function(s) s.channel=true end,
    function(s) s.tp=true end,
    function(s) s.time=600 end,
}) do
    local s,bot,J,env=fixture(); change(s,bot)
    assert(not J.KeepSelectedSideYield(bot,s.desire),
        'missing, expired, replaced, interrupted or unsafe ownership must release immediately')
    assert(env.GetDesire()==s.desire, 'release preserves the existing retreat decision')
end

do
    local s,bot,J,env,cfg=fixture()
    s.health=.47 -- short-yield eligibility and an older critical trip can overlap here.
    cfg.TestSideRecoveryTransit=true
    s.recovery=false
    J.ObserveSideRecoveryTransit=function() s.recovery=true end
    J.KeepSideRecoveryTransit=function() return s.recovery end
    J.KeepSideRecoveryDesire=function(_,value) return value end
    assert(env.GetDesire()==s.desire,
        'refresh recovery before arbitration: lane and retreat cannot both defer to the other owner')
    assert(J.KeepSideRecoveryTransit(bot) and not J.KeepSelectedSideYield(bot,s.desire),
        'the already protected recovery trip has precedence over a short-yield reservation')
    assert(env.GetDesire()==s.desire,'repeated evaluation preserves that precedence')
    s.recovery=false
    J.ObserveSideRecoveryTransit=function() end
    assert(env.GetDesire()==0,'an ended recovery trip releases the existing short exit')
    cfg.TestSideRecoveryTransit=false
    s.recovery=true
    assert(env.GetDesire()==0,'disabling the older owner restores the original selected-exit path')
end
print('PASS: a selected short lane escape has one executor, a fixed deadline, current safety and immediate release')
