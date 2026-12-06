-- R284 DK: MP .42 passes ordinary TP (.35), but the accepted home reset
-- requires .70. Exercise the real producer, final item consumer, controller
-- and API observer; never equate a Lua receipt with actual teleport arrival.
local function read(p)local f=assert(io.open(p,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s end
local function section(s,a,z)local i=assert(s:find(a,1,true));return s:sub(i,assert(s:find(z,i+#a,true))-1)end
local src=read('tests/test_unified_side_lane_controller.lua')
local fixture=assert(loadstring(src:sub(1,assert(src:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local shared=read('bots/FunLib/jmz_func.lua');local itemSrc=read('bots/ability_item_usage_generic.lua')
local n=0
local function check(v,msg)n=n+1;assert(v,msg)end
local function scenario()
    local s=fixture(true);local b,j,e=s.bot,s.j,s.env
    for _,method in ipairs({'Action_UseAbilityOnLocation','ActionQueue_UseAbilityOnLocation',
        'ActionPush_UseAbilityOnLocation','Action_UseAbilityOnEntity'})do
        b[method]=function(_,ability,target)
            if s.castError then error('actual-api-error')end
            s.orders[#s.orders+1]={'cast',ability,target}
            s.mp=s.mp-.2
        end
    end
    e.LaneTeleportPolicy=dofile('bots/FunLib/lane_teleport_policy.lua')
    e.IsLocationPassable=function()return true end
    j.CanCommitToLaneTeleport=function()return not s.landingUnsafe end
    setfenv(assert(loadstring(section(shared,'function J.CanReturnToLaneByTeleport(',
        'function J.TraceLaneTeleport('))),e)()
    e.bot=b;e.X={};e.concealmentFade={};e.bDebugMode=false;e.BOT_ACTION_DESIRE_NONE=0
    setfenv(assert(loadstring(section(itemSrc,'function X.SetUseItem(',
        'function X.IsWithoutSpellShield('))),e)()
    s.consume=setfenv(assert(loadstring(section(itemSrc,'local function UseConsideredItem(',
        'local function ItemUsageComplement(')..'\nreturn UseConsideredItem')),e)()
    s.creeps={};b.hp=200;s.mp=.2;s:run()
    check(b.ohaUnifiedSideLane.recoveryGoal~=nil,'real selected recovery acquires the original home goal')
    s.orders={};s.now=181;b.hp=950;s.mp=.42;s.fountain=500
    b.mods.modifier_fountain_aura_buff=true
    s.destination=e.Vector(0,2000)
    s.scroll={GetName=function()return 'item_tpscroll'end}
    function s:cast(ability,target,method)
        return self.controller.RunExpert(j,b,function()
            return j.IssueOwnedAction(b,'item-use',method or 'Action_UseAbilityOnLocation',ability or self.scroll,target or self.destination)
        end,e,'item')
    end
    return s
end

do
    local s=scenario();local goal=s.bot.ohaUnifiedSideLane.recoveryGoal
    check(not s.j.CanReturnToLaneByTeleport(s.bot,nil,0),'a missing return destination is never a departure permission')
    check(not s.j.CanReturnToLaneByTeleport(s.bot,s.destination,0),
        'R284 actual return predicate refuses .42 MP while the .70 reset is held')
    check(s.bot.ohaUnifiedSideLane.recoveryGoal==goal and #s.orders==0,
        'return consideration does not finish or replace the accepted goal')
    local receipt=s.j.CurrentActionSubmission(s.bot);s:cast()
    check(#s.orders==0 and s.j.CurrentActionSubmission(s.bot)==receipt,
        'direct scroll cannot bypass unfinished recovery at the real API boundary')
end
do
    local s=scenario();local before=s.j.CurrentActionSubmission(s.bot)
    s.controller.RunExpert(s.j,s.bot,function()
        s.bot:Action_UseAbilityOnLocation({GetName=function()return 'furion_teleportation'end},s.destination)
    end,s.env,'hero-ability')
    check(#s.orders==0 and s.j.CurrentActionSubmission(s.bot)==before,
        'raw hero API calls obey the same globally installed action boundary')
end
do
    local s=scenario();local home=s.j.GetTeamFountain()
    local ally={CanBeSeen=function()return true end,GetLocation=function()return home end}
    s:cast({GetName=function()return 'item_travel_boots_2'end},ally,'Action_UseAbilityOnEntity')
    check(#s.orders==1 and s.bot.ohaUnifiedSideLane.recoveryGoal~=nil,
        'a visible home ally landing remains available for unit-targeted travel')
end
for _,name in ipairs({'furion_teleportation','item_travel_boots','item_travel_boots_2'})do
    local s=scenario();s:cast({GetName=function()return name end})
    check(#s.orders==0 and s.bot.ohaUnifiedSideLane.recoveryGoal~=nil,
        'the same unfinished reset gates '..name)
end
for _,method in ipairs({'ActionQueue_UseAbilityOnLocation','ActionPush_UseAbilityOnLocation'})do
    local s=scenario();s:cast(nil,nil,method)
    check(#s.orders==0,'queued/pushed travel does not bypass the same departure owner: '..method)
end
do
    local s=scenario();local goal=s.bot.ohaUnifiedSideLane.recoveryGoal
    s:cast(nil,s.j.GetTeamFountain())
    check(#s.orders==1 and s.bot.ohaUnifiedSideLane.recoveryGoal==goal,
        'a real home teleport stays available without falsely completing recovery')
end
do
    local s=scenario();s:cast({GetName=function()return 'warlock_shadow_word'end})
    check(#s.orders==1 and s.bot.ohaUnifiedSideLane.recoveryGoal~=nil,
        'ordinary healing/items are not blanket-blocked during recovery')
end
for _,mp in ipairs({.70,.90})do
    local s=scenario();s.mp=mp
    local goal=s.bot.ohaUnifiedSideLane.recoveryGoal
    check(s.j.CanReturnToLaneByTeleport(s.bot,s.destination,0),
        'the shared completed body allows ordinary return')
    check(s.bot.ohaUnifiedSideLane.recoveryGoal==goal,'a qualified proposal alone does not mutate ownership')
    s:cast();check(#s.orders==1 and s.bot.ohaUnifiedSideLane.recoveryGoal==nil,
        'selected expert observes body completion before the real cast spends mana')
    s.now=182;s.fountain=4000;s.bot.mods.modifier_fountain_aura_buff=nil;s.bot.loc=s.destination;s:bid(3)
    check(s.bot.ohaUnifiedSideLane.recoveryGoal==nil and s.bot.ohaUnifiedSideLane.decision.reason~='qualified-body-reset',
        'after actual arrival, the spent TP mana cannot resurrect the completed home goal')
end
do
    local s=scenario();s.mp=.70;s:cast()
    s.now=182;s:bid(3)
    check(s.bot.ohaUnifiedSideLane.recoveryGoal==nil,
        'a canceled cast at fountain does not resurrect a reset whose body already completed')
end
do
    local s=scenario();s.mp=.70;s.castError=true
    local old=s.j.CurrentActionSubmission(s.bot);local ok=pcall(function()s:cast()end)
    check(not ok and #s.orders==0 and s.j.CurrentActionSubmission(s.bot)==old,
        'a failed actual API call creates no teleport receipt')
    check(s.bot.ohaUnifiedSideLane.recoveryGoal==nil,
        'observed body completion is independent of whether the later transport succeeds')
end
do
    local s=scenario();s.mp=.9
    local choice={name='item_tpscroll',item=s.scroll,target=s.destination,castType='ground',motive='出去发育',slot=15}
    check(s.j.CanReturnToLaneByTeleport(s.bot,s.destination,0),'initial return is qualified')
    s.mp=.42;s.consume(choice)
    check(#s.orders==0 and s.bot.ohaUnifiedSideLane.recoveryGoal~=nil,
        'real final item consumer rechecks a stale choice before preparation/submission')
end
do
    local s=scenario();s.j.GetMP=function()return 0/0 end;s:cast()
    check(#s.orders==0 and s.bot.ohaUnifiedSideLane.recoveryGoal~=nil,
        'unknown body data neither permits departure nor completes recovery')
end
do
    local s=scenario();local hidden={CanBeSeen=function()return false end,
        GetLocation=function()error('hidden landing')end}
    s:cast(nil,hidden,'Action_UseAbilityOnEntity')
    check(#s.orders==0,'hidden entity landing is not read or used to bypass recovery')
end
do
    local s=scenario();s.accepted={id='accepted-emergency-defense'};s:cast()
    check(#s.orders==1 and s.bot.ohaUnifiedSideLane.recoveryGoal==nil,
        'an actually accepted macro takeover retains its explicit recovery handoff')
end
for _,kind in ipairs({'no-goal','feature-off','mid','phase-exit'})do
    local s=scenario()
    if kind=='no-goal'then s.bot.ohaUnifiedSideLane.recoveryGoal=nil
    elseif kind=='feature-off'then s.j.Customize.UnifiedSideLaneController=false
    elseif kind=='mid'then s.bot.ohaEngineMid=true
    else s.now=901 end
    check(s.j.CanReturnToLaneByTeleport(s.bot,s.destination,0),
        'legacy .35 MP return remains unchanged for '..kind)
end
do
    local s=scenario();local ally=setmetatable({}, {__index=function()error('teammate private state')end})
    check(s.controller.AllowsRecoveryDeparture(s.j,ally,s.env),
        'allied return planning cannot inspect another VM recovery goal')
end
print('side lane recovery departure: '..n..' checks passed')
