-- Production bid/Think tails with R195's observed reset facts. These fixtures
-- do not pretend to reconstruct the replay's full visibility/damage forecast.
local function read(path)
    local f=assert(io.open(path,'rb'));local value=f:read('*a');f:close();return (value:gsub('\r\n','\n'))
end
local lane=read('bots/mode_laning_generic.lua')
local jcode=read('bots/FunLib/jmz_func.lua')
local function section(text,first,last)
    local a=assert(text:find(first,1,true),'missing production start: '..first)
    local b=assert(text:find(last,a,true),'missing production end: '..last)
    return text:sub(a,b-1)
end
local checks=0
local function check(value,why)checks=checks+1;assert(value,why)end
local model=assert(loadfile('bots/FunLib/lane_navigation_handoff.lua'))()
local function fixture()
    local s={now=251.8,hp=372/950,range=150,calls={},moves={},clears=0,lane=1}
    local bot={loc={x=-6075,y=3244},mode=1}
    local function called(name)s.calls[name]=(s.calls[name]or 0)+1 end
    function bot:GetAttackRange()called('range');return s.range end
    function bot:WasRecentlyDamagedByAnyHero()error('R195 last hit was over five seconds earlier; no new recency threshold')end
    function bot:GetActiveMode()return self.mode end
    function bot:IsUsingAbility()return s.using or false end
    function bot:IsCastingAbility()return s.casting or false end
    function bot:IsChanneling()return s.channel or false end
    function bot:NumQueuedActions()return s.queue or 0 end
    function bot:HasModifier(name)check(name=='modifier_teleporting','only teleport protection queried');return s.tp or false end
    function bot:Action_ClearActions()s.clears=s.clears+1 end
    function bot:Action_MoveToLocation(point)s.moves[#s.moves+1]=point end
    local action=assert(loadfile('bots/FunLib/action_owner.lua'))();action.Install(bot)
    local j={Customize={TestSideLaneNavigationHandoff=true},GetCoresAverageNetworth=function()return 5000 end}
    j.GetHP=function()called('health');return s.hp end
    j.IsValid=function(x)called('valid');return x.alive~=false end
    j.CanBeAttacked=function(x)called('attackable');return x.attackable~=false end
    j.CancelOwnedAction=action.Cancel
    j.SubmitLaneMove=function(actor,point,source)return action.Issue(actor,source,'Action_MoveToLocation',point)end
    j.HoldLaningAttack=function()s.held=(s.held or 0)+1 end
    local env=setmetatable({J=j,bot=bot,DotaTime=function()called('clock');return s.now end,
        GetScriptDirectory=function()return 'bots'end,LANE_TOP=1,LANE_BOT=3,
        BOT_MODE_DESIRE_NONE=0,GAMEMODE_1V1MID=21,GAMEMODE_MO=23,
        GetGameMode=function()return 1 end,botLV=5,botAssignedLane=s.lane,nEnemyCreeps={},
        target_loc={x=-6205,y=5174},nInRangeEnemy={},
        SideTowerSafety={PlanLaneFront=function(_,_,_,point)return point end},
        GetUnitToLocationDistance=function(actor,point)return math.sqrt((actor.loc.x-point.x)^2+(actor.loc.y-point.y)^2)end,
        TraceSideTowerApproach=function()end,
        require=function(name)check(name=='bots/FunLib/lane_navigation_handoff','no new risk/API provider');return model end}, {__index=_G})
    setfenv(assert(loadstring(section(jcode,'local function LaneApproachHealthFloor(range)','function J.QualifyLaneCreepApproach('))),env)()
    local bid=setfenv(assert(loadstring(section(lane,'local function OrdinaryLaneDesire(', 'function GetDesire()')
        ..'return function()\n'..section(lane,
        '\tif local_mode_laning_generic and local_mode_laning_generic.GetDesire ~= nil then',
        '-- Diagnostic wrapper covers every early return'))),env)()
    local think=setfenv(assert(loadstring('return function()\n'..section(lane,
        '\tif not setup then\n\t\tlocal requested = target_loc',
        '-- Omitting this callback lets the engine time lane attacks and denies.'))),env)()
    function s:bid()env.currentTime=self.now;env.botAssignedLane=self.lane;return bid()end
    function s:think()env.botAssignedLane=self.lane;think()end
    function s:creep(visible,alive)
        return {alive=alive,CanBeSeen=function()return visible end}
    end
    s.j,s.bot,s.env,s.action=j,bot,env,action
    return s
end

do
    local s=fixture()
    check(s:bid()==0,'R195 default Lane must yield instead of reclaiming with 0.446')
    s:think();check(#s.moves==0 and s.clears==0,'R195 no-wave Think cannot send the rejected northbound legacy move')
    check(s.bot.ohaSideRecoveryTransit==nil,'no fabricated recovery task or lease')
    for _=1,20 do check(s:bid()==0,'repeated observation preserves the same release')end
    check(#s.moves==0 and s.clears==0,'bids issue no commands')
end
do
    local s=fixture();s.j.Customize.TestSideLaneNavigationHandoff=false
    check(s:bid()==0.446,'paired off restores old default bid');s:think()
    check(#s.moves==1 and next(s.calls)==nil,'paired off restores exact final Move and adds no actor/clock queries')
end
do
    local s=fixture();s.env.engineSideCore=true
    check(s:bid()==0.446 and next(s.calls)==nil,'native side controller has no migrated Think, so its bid stays paired-off')
end
for _,change in ipairs({function(s)s.hp=0.8 end,
    function(s)s.env.nEnemyCreeps={s:creep(true,true)}end})do
    local s=fixture();change(s);check(s:bid()==0.446,'normal ready/quiet/resource default retained')
    s:think();check(#s.moves==1,'normal final navigation still executes once')
end
for _,c in ipairs({{false,true},{true,false}})do
    local s=fixture();s.env.nEnemyCreeps={s:creep(c[1],c[2])}
    check(s:bid()==0,'hidden or dead unit cannot manufacture a resource owner')
    if not c[1]then check(not s.calls.valid and not s.calls.attackable,'no hidden target state queried')end
end
for _,scope in ipairs({{time=-1,lane=1},{time=600,lane=1},{time=251.8,lane=2}})do
    local s=fixture();s.now=scope.time;s.lane=scope.lane
    check(not s.j.ShouldDeferOrdinaryLaneNavigation(s.bot,s.lane,{},'bid'),'scope leaves mid/pre/post trial untouched')
    check(not s.calls.health and not s.calls.range and not s.calls.recent,'out of scope does not inspect actor')
end
do
    local s=fixture();s.range=600;s.hp=0.60
    check(s:bid()==0,'ranged shares the existing 65 percent entry state')
    s.hp=0.65;check(s:bid()==0.446,'ranged equality remains eligible')
    s.range=150;s.hp=0.52;check(s:bid()==0.446,'melee equality remains eligible')
    check(not s.calls.recent,'no recency dependency can reopen the same unsafe reentry')
end
do
    local s=fixture();s.bot.ohaLaneModeAction=s.action.Issue(s.bot,'lane-front-fallback','Action_MoveToLocation',s.env.target_loc)
    s:think();check(s.clears==1 and #s.moves==1,'release only cancels the current old ordinary Lane move, with no replacement')
    s:think();check(s.clears==1,'stale receipt cannot cancel twice')
end
for _,protection in ipairs({'using','casting','channel','tp','queue'})do
    local s=fixture();s.bot.ohaLaneModeAction=s.action.Issue(s.bot,'lane-front-fallback','Action_MoveToLocation',s.env.target_loc)
    s[protection]=protection=='queue'and 1 or true;s:think()
    check(s.clears==0,'existing '..protection..' protection keeps the current action')
end
do
    local s=fixture();s.bot.ohaLaneModeAction=s.action.Issue(s.bot,'lane-front-fallback','Action_MoveToLocation',s.env.target_loc)
    s.action.Issue(s.bot,'native-retreat','Action_MoveToLocation',{x=-6336,y=1856});s:think()
    check(s.clears==0 and #s.moves==2,'later survival submission cannot be cancelled by an old Lane receipt')
    local s2=fixture();s2.bot.ohaLaneModeAction=s2.action.Issue(s2.bot,'support-yield','Action_MoveToLocation',{x=-6336,y=1856});s2:think()
    check(s2.clears==0,'another Lane duty is not the ordinary front navigation')
end
do
    local s=fixture();s.hp=0/0;check(s:bid()==0,'unknown own health cannot authorize default advance')
    s=fixture();s.range=nil;check(s:bid()==0,'unknown range cannot create an entry floor')
    s=fixture();s.env.nEnemyCreeps=nil;check(s:bid()==0,'missing resource observation is explicitly unknown')
    local release,reason=model.Decide({active=true,clock=1,observedAt=0})
    check(release and reason=='observation-unknown','stale explicit model sample releases')
end
print('PASS: no-wave navigation handoff '..checks..' checks')
