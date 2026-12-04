-- Ordinary defense must yield only to work the existing support Lane can do.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function section(s,a,b)
    local at=assert(s:find(a,1,true));return s:sub(at,assert(s:find(b,at+#a,true))-1)
end
local function yes()return true end
local function no()return false end
local checks=0
local function check(v,why)checks=checks+1;assert(v,why)end
local function defense()
    local source=read('tests/test_side_lane_defense_walk.lua')
    local stop=assert(source:find('bot:Action_MoveToLocation(point(-6800,-6800))',1,true))
    return assert(loadstring(source:sub(1,stop-1)..'\nreturn s,bot,J,exports,env,config,tick'))()
end
do
    local s,b,j,x,e,c,tick=defense()
    c.TestSideSupportAdvance=true;j.UsesSideSupportAdvance=yes
    j.IsCore=no;j.IsRetreating=no;j.IsDisabled=no
    j.HasPendingLaningLastHit=yes
    j.CanNotUseAction=no;b.IsDisarmed=no;b.IsRooted=no
    j.GetEnemiesAroundAncient=function()return 0 end;j.Utils.IsTeamPushingSecondTierOrHighGround=no
    b.NumQueuedActions=function()return 0 end
    s.location,s.desire=e.GetLaneFrontLocation(),.88
    local previous=e.require
    e.BOT_MODE_NONE=0
    e.require=function(path)
        if path=='bots/FunLib/ordinary_side_support_work' then
            return dofile('bots/FunLib/ordinary_side_support_work.lua')
        end
        return previous(path)
    end
    check(x.TestOrdinaryBid(b,3)==0,
        'ordinary defense must yield its actual bid to a necessary accepted support lane shot')
    check(not tick(),'stale ordinary defense Think cannot replace the protected support work')
end
local function supportDefense()
    local s,b,j,x,e,c,tick=defense()
    c.TestSideSupportAdvance=true
    j.UsesSideSupportAdvance=function()return c.TestSideSupportAdvance end
    j.IsCore=function()return s.core==true end
    j.IsRetreating=function()return s.retreat==true end
    j.IsDisabled=function()return s.disabled==true end
    j.HasPendingLaningLastHit=function()return true end
    j.CanNotUseAction=function()return s.casting==true end
    j.GetEnemiesAroundAncient=function()return s.ancient and 1 or 0 end
    j.Utils.IsTeamPushingSecondTierOrHighGround=function()return s.pushing==true end
    b.IsDisarmed=function()return s.disarmed==true end
    b.IsRooted=function()return s.rooted==true end
    b.NumQueuedActions=function()return s.queued or 0 end
    s.location,s.desire=e.GetLaneFrontLocation(),.88
    local previous=e.require
    e.require=function(path)
        if path=='bots/FunLib/ordinary_side_support_work' then return dofile(path..'.lua')end
        return previous(path)
    end
    return s,b,j,x,e,c,tick
end
for _,kind in ipairs({'assigned','ping','base','high-ground','other-tower','tier-two','far',
    'walk-off','support-off','after-ten','before-horn','turbo','other-lane','core',
    'queue','casting','rooted','disarmed','disabled','retreat','ancient','pushing'})do
    local s,b,j,x,e,c=supportDefense()
    if kind=='assigned' then s.committed=true
    elseif kind=='ping' then s.ping={time=e.GameTime()};s.pingLane=3
    elseif kind=='base' then s.base=true
    elseif kind=='high-ground' then s.alarmLane=3
    elseif kind=='other-tower' then s.furthest={GetLocation=e.GetLaneFrontLocation}
    elseif kind=='tier-two' then s.tier=2
    elseif kind=='far' then s.location={x=-7000,y=-6400}
    elseif kind=='walk-off' then c.TestSideLaneDefenseWalk=false
    elseif kind=='support-off' then c.TestSideSupportAdvance=false
    elseif kind=='after-ten' then s.now=600
    elseif kind=='before-horn' then s.now=-1
    elseif kind=='turbo' then s.turbo=true
    elseif kind=='other-lane' then s.assigned=1
    elseif kind=='queue' then s.queued=1
    else s[kind]=true end
    check(x.TestOrdinaryBid(b,3)~=0,'ordinary support handoff preserves its original scope and priority: '..kind)
end

local existing=read('tests/test_lane_tower_local_last_hit.lua')
local scene=assert(loadstring(existing:sub(1,assert(existing:find('\ndo\n',1,true))-1)..'\nreturn scene'))()
local Work=dofile('bots/FunLib/ordinary_side_support_work.lua')
local strategy=read('bots/FunLib/jmz_func.lua')
local lane=read('bots/mode_laning_generic.lua')
local function real()
    local s=scene();local b,j,e=s.bot,s.j,s.env
    s.creeps={s.near};j.Customize.TestSideSupportAdvance=true
    j.Utils=j.Utils or {}
    setfenv(assert(loadstring(section(strategy,'function J.UsesSideSupportAdvance(',
        'function J.ObserveSideSupportAdvance('))),e)()
    j.GetNearbyHeroes=function()return s.enemies end
    j.GetEnemiesAroundAncient=function()return s.ancient and 1 or 0 end
    j.Utils.IsTeamPushingSecondTierOrHighGround=function()return s.pushing==true end
    j.GetLaningHoldTower=function()return nil,s.recovering,s.holdReason end
    j.KeepSideRecoveryTransit=function()return s.transit end
    j.IsLaningUnderPressure=function()return s.pressure==true end
    j.GetSideSupportAdvanceDecision=function()return {allow=s.currentSafe~=false,strictSafe=true}end
    local previous=e.require
    e.require=function(path)
        if path=='bots/FunLib/aba_defend' then return {CanHandOrdinarySideDefenseToLane=function()return s.scope~=false end}end
        if path=='bots/FunLib/ordinary_side_support_work' then return Work end
        return previous(path)
    end
    e.local_mode_laning_generic=false
    e.IssueQualifiedLaneCreepMove=setfenv(assert(loadstring(section(lane,
        'local function LaneCreepApproachEnabled(', 'local function TryBlockedSideLaneReplan(')
        ..'\nreturn IssueQualifiedLaneCreepMove')),e)()
    s.query,s.consume,s.bid=setfenv(assert(loadstring(section(lane,
        'local function GetOrdinarySideSupportWork()', '-- Announcer state')
        ..'\nreturn GetOrdinarySideSupportWork,RunOrdinarySideSupportWork,function() '
        ..section(lane,'\tif GetOrdinarySideSupportWork() then return 0.55 end',
            '\tif J.IsInLaningPhase() and not underPressure then')..' end')),e)()
    return s
end
do
    local s=real()
    local offer=s.query()
    check(offer and offer.kind=='shot' and offer.target==s.near and #s.orders==0,
        'real support picker and complete 2D qualification offer the same in-place successor without an order')
    check(s.bid()==.55,'actual Lane bid tail consumes this exact shared work')
    check(s.consume() and #s.orders==1 and s.orders[1][1]=='attack' and s.orders[1][2]==s.near,
        'selected original Lane consumes the same plan through its real Issue receipt')
    check(s.consume() and #s.orders==1,'the accepted necessary shot is kept without repeat orders')
end
for _,kind in ipairs({'core-owner','hidden','dead','immune','no-resource','not-lethal','dies-first',
    'recovery','danger','unknown-risk','unknown-effects','low-health','queue','casting','channeling',
    'tp','pressure','recovering','supply','transit','camp','current-unsafe','switch-off','scope-lost','ancient','pushing'})do
    local s=real();local b,j=s.bot,s.j
    if kind=='core-owner' then
        local owner=s.unit('core',-80,0);owner.team=2;owner.core=true;owner.damage=100;s.owners={owner}
    elseif kind=='hidden' then
        s.near.hidden=true
        s.near.GetHealth=function()error('hidden creep health read')end
        s.near.GetLocation=function()error('hidden creep geometry read')end
    elseif kind=='dead' then s.near.invalid=true
    elseif kind=='immune' then s.near.attackable=false
    elseif kind=='no-resource' then s.creeps={}
    elseif kind=='not-lethal' then s.near.hp=260
    elseif kind=='dies-first' then s.incoming=100
    elseif kind=='recovery' then s.wait=.6
    elseif kind=='danger' then s.harm=700
    elseif kind=='unknown-risk' then s.heroMissing=true
    elseif kind=='unknown-effects' then b.mods.modifier_warlock_fatal_bonds=true
    elseif kind=='low-health' then b.hp=500
    elseif kind=='queue' then s.queued=1
    elseif kind=='casting' or kind=='channeling' then b[kind]=true
    elseif kind=='tp' then b.mods.modifier_teleporting=true
    elseif kind=='pressure' then s.pressure=true
    elseif kind=='recovering' then s.recovering=true
    elseif kind=='supply' then s.holdReason='supply'
    elseif kind=='transit' then j.Customize.TestSideRecoveryTransit=true;s.transit=true
    elseif kind=='camp' then b.ohaLaneCamp={kind='pull'}
    elseif kind=='current-unsafe' then s.currentSafe=false
    elseif kind=='switch-off' then j.Customize.TestSideSupportAdvance=false
    elseif kind=='scope-lost' then s.scope=false end
    if kind=='ancient' or kind=='pushing' then s[kind]=true end
    check(not s.query() and not s.bid() and not s.consume() and #s.orders==0,
        'no empty handoff or new order when the real shared work is rejected: '..kind)
end
do
    local s=real();s.near.loc=s.env.Vector(-450,0)
    local offer=s.query()
    check(offer and offer.kind=='move' and #s.orders==0,'a real reachable support last-hit approach is a read-only successor')
    check(s.consume() and #s.orders==1 and s.orders[1][1]=='move',
        'the selected Lane uses the original qualified movement consumer and receipt')
    local prior=assert(s.bot.ohaLaneCreepApproachLastOrder)
    check(s.consume() and #s.orders==1 and s.bot.ohaLaneCreepApproachLastOrder==prior,
        'holding the accepted support approach must not repeat its Move or replace the original deadline')
    local point,deadline=prior.nativePoint,prior.expires
    s.bot.loc=s.env.Vector(-10,0)
    check(s.query().kind=='keep' and s.consume() and #s.orders==1
        and prior.nativePoint==point and prior.expires==deadline,'progress keeps the original actual endpoint and expiry')
    s.bot.loc=s.env.Vector(-100,0)
    check(s.query().kind=='shot' and s.consume() and #s.orders==2 and s.orders[2][1]=='attack',
        'a fresh in-place lethal shot takes over the completed support approach without an intermediate Clear')
end
print('PASS ordinary side-support work '..checks..' checks')
