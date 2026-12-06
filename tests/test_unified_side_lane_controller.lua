-- Production picker, core ownership, complete risk qualifier and real shared
-- action identity. Tactical forecast/risk values are explicit offline inputs;
-- these fixtures do not pretend to reconstruct a complete safe replay frame.
local function read(path)local f=assert(io.open(path,'rb'));local v=f:read('*a'):gsub('\r\n','\n');f:close();return v end
local source=read('tests/test_lane_tower_local_last_hit.lua')
local scene=assert(loadstring(source:sub(1,assert(source:find('\ndo\n',1,true))-1)..'\nreturn scene'))()
local sharedSource=read('bots/FunLib/jmz_func.lua')
local function sharedSection(first,last)
    local a=assert(sharedSource:find(first,1,true))
    return sharedSource:sub(a,assert(sharedSource:find(last,a+#first,true))-1)
end
local resourceWithDeny=sharedSection('local function LaneAttackDamage(','function J.IsFinishingLaningAttack(')
    ..sharedSection('local function GetLaneAttackers(','function J.GetWardTravelLastHit(')
    ..sharedSection('function J.GetLaningDenyTarget(','-- A non-urgent melee deny')
    ..sharedSection('function J.IsKeyWordUnit(', '\nend')..'\nend\n'
local tradeFirst=assert(sharedSource:find('function J.CanSpendLaneTradeTime(',1,true))
local sharedTrade=sharedSource:sub(tradeFirst,assert(sharedSource:find('-- Use visible, usable inventory',tradeFirst,true))-1)
local n=0
local function check(v,why)n=n+1;assert(v,why)end
local function no()return false end
local function fixture(core)
    local s=scene();local j,b,e=s.j,s.bot,s.env
    s.now,s.lane,s.core,s.harm,s.recentIDs,s.enemies=180,3,core==true,0,{},{}
    b.range=400;b.mode=3;b.action=1;b.hp=1000;b.maxHp=1000
    s.creeps={s.near};s.near.hp=71;s.near.loc=e.Vector(100,0)
    b.IsHero=function()return true end;b.IsIllusion=no;b.IsInvulnerable=no
    b.GetMaxHealth=function()return 1000 end;b.DistanceFromFountain=function()return s.fountain or 4000 end
    b.GetAssignedLane=function()return s.lane end
    b.WasRecentlyDamagedByAnyHero=no
    b.Action_ClearActions=function()s.orders[#s.orders+1]={'clear'};b.action=1;b.target=nil end
    b.ActionQueue_UseAbilityOnLocation=function(_,ability,point)
        s.orders[#s.orders+1]={'spell',ability,point};s.queued=(s.queued or 0)+1
        s.queuedKind=6;if b.action==1 then b.action=6 end
    end
    b.GetQueuedActionType=function()return s.queuedKind end
    b.GetItemInSlot=function()end
    b.GetNearbyTrees=function()return {}end
    j.GetTeamFountain=function()return e.Vector(-5000,0)end
    j.GetLaneOngoingEffectCoverage=function()return {kind=s.effects or 'none',observedAt=s.now}end
    j.AllowsLaneResourceEffectAdmission=function(c)return c.kind=='none' or c.kind=='friendly-only'end
    j.Customize.UnifiedSideLaneController=true;j.Customize.TraceEngineDispatch=false
    b.ohaNativeSideLaneHandoff=false
    j.GetHP=function(u)return u:GetHealth()/u:GetMaxHealth()end
    j.GetPosition=function(u)return u==b and (s.core and 1 or 5) or u.position or (u.core and 1 or 5)end
    j.GetMP=function()return s.mp or 1 end
    j.GetNearbyHeroes=function()return s.enemies end
    j.GetEnemiesAroundAncient=function()return s.baseThreat and 1 or 0 end
    j.Utils=j.Utils or {};j.Utils.IsTeamPushingSecondTierOrHighGround=function()return s.teamMacro==true end
    j.Utils.BuggyHeroesDueToValveTooLazy={}
    j.GetDefenseTeleportDuty=function()return s.accepted end
    j.GetHumanPing=function()return s.human,s.humanPing end
    j.GetPostFightDuty=function()error('unselected proposal must not be consulted as ownership')end
    j.GetSideLaneContactResponse=function()return s.contactKind,s.exitPoint,s.trade end
    j.GetSideLaneYieldPoint=function()return s.exitPoint end
    j.GetSideSupportNonHeroDamage=function()return s.nonhero or 0 end
    j.IsLaningUnderPressure=function()return s.pressure==true end
    j.GetChronosphereAvoidanceLocation=function()return s.areaExit end
    j.GetShrapnelEscapeLocation=function()end
    j.ShouldRetreatFromEnemyReinforcements=function()return s.reinforced==true end
    j.IsLethalChaseStep=function()return s.lethalChase==true end
    j.GetSideLaneReturnPoint=function(_,_,held,_,goal,deadline)
        s.returnCall={held=held,goal=goal,deadline=deadline}
        if s.returnBlocked then return end
        return held or s.returnPoint,nil,nil,nil,nil,1.8,goal or s.returnPoint
    end
    j.ShouldSaveSideDenySwing=no
    setfenv(assert(loadstring(sharedTrade)),e)()
    s.productionTradeBudget=j.CanSpendLaneTradeTime
    j.CanSpendLaneTradeTime=function()return s.canTrade==true end
    j.GetLaningHarassTarget=function()return s.trade end
    j.GetSideLanePressureStep=function()return s.pressurePoint end
    j.GetSideLaneCreepDrag=function()return s.dragTarget,s.dragPoint end
    j.GetSideSupportAdvanceDecision=function()return s.supportDecision end
    -- Restore the real deny producer as well: the tower-only fixture omits it.
    setfenv(assert(loadstring(resourceWithDeny)),e)()
    -- The actual picker/ownership/qualifier/Issue remain production functions.
    j.GetLaningCreepPosition=function()return s.setupPoint end
    e.GetGameMode=function()return 0 end;e.GAMEMODE_MO=23;e.GAMEMODE_1V1MID=21
    s.pointLanes={}
    e.GetAmountAlongLane=function(lane,point)
        return {distance=lane==(s.pointLanes[point] or s.lane) and 0 or 10000,amount=point.x}
    end
    e.BOT_MODE_LANING=1;e.BOT_MODE_ATTACK=2;e.BOT_MODE_RETREAT=4;e.BOT_MODE_ROAM=3;e.BOT_MODE_TEAM_ROAM=9;e.BOT_MODE_FARM=8
    e.BOT_MODE_DEFEND_TOWER_TOP=11;e.BOT_MODE_DEFEND_TOWER_MID=12;e.BOT_MODE_DEFEND_TOWER_BOT=13
    e.BOT_ACTION_TYPE_IDLE=1;e.BOT_ACTION_TYPE_MOVE_TO=2;e.BOT_ACTION_TYPE_MOVE_TO_DIRECTLY=3;e.BOT_ACTION_TYPE_ATTACK=4
    e.TEAM_NEUTRAL=4
    e.Camp={Plan=function()return s.camp end,Think=function(_,p,dispatch)
        s.campCalls=(s.campCalls or 0)+1;return dispatch('Action_MoveToLocation',p.goal)
    end,Cancel=function()b.ohaLaneCamp=nil end}
    local old=e.require;local modules={}
    e.require=function(path)
        if path=='bots/FunLib/lane_camp' then return e.Camp end
        if path:find('bots/FunLib/side_lane_',1,true)==1 or path=='bots/FunLib/lane_plan'
            or path=='bots/FunLib/channel_reposition' or path=='bots/FunLib/team_rune_task'
            or path=='bots/FunLib/team_rune_navigation'
            or path=='bots/FunLib/bounty_pickup' then
            if not modules[path] then modules[path]=setfenv(assert(loadfile(path..'.lua')),e)() end
            return modules[path]
        end
        return old(path)
    end
    e._G=e
    local C=e.require('bots/FunLib/side_lane_controller')
    function s:bid(mode)return C.Bid(j,b,mode or e.BOT_MODE_ROAM,e)end
    function s:run()return C.Think(j,b,b.mode,e)end
    s.controller=C
    return s
end

local function expertPreparation(s)
    local src=read('bots/FunLib/jmz_func.lua')
    local a=assert(src:find('function J.SetQueuePtToINT(',1,true))
    local b=assert(src:find('-- 动力鞋/假腿状态',a,true))
    s.j.IsPTReady=function()return true end
    s.env.ATTRIBUTE_INTELLECT=2
    setfenv(assert(loadstring(src:sub(a,b-1))),s.env)()
    return function()
        s.j.SetQueuePtToINT(s.bot,false)
        s.bot:ActionQueue_UseAbilityOnLocation({},s.env.Vector(200,0))
    end
end

do
    local s=fixture();s.creeps={};s.bot.mode=1;s.bot.action=2
    s:bid(1);s.env.require('bots/FunLib/action_owner').Install(s.bot)
    local cast=expertPreparation(s)
    if s.controller.RunExpert then s.controller.RunExpert(s.j,s.bot,cast,s.env,'hero-ability')else cast()end
    check(#s.orders==2 and s.orders[1][1]=='clear' and s.orders[2][1]=='spell' and s.bot.action==6,
        'shared ability preparation clears the ordinary action before queuing the skill')
    check(s.j.CurrentActionSubmission(s.bot).expert=='hero-ability','actual expert submission is observable without a new identity')
end

do
    local s=fixture();s.creeps={};s.canTrade=true
    s.dragTarget=s.unit('aggro-enemy',300,0);s.dragPoint=s.env.Vector(-300,0);s:run()
    check(s.controller.ProtectsAction(s.j,s.bot,s.env),
        'the accepted fake order is protected from expert preparation during its zero-queue gap')
    check(s.bot.ohaCreepDragNext==185,'aggro retry spacing starts at the accepted fake order')
    s.queued=1;s.queuedKind=s.env.BOT_ACTION_TYPE_ATTACK;s.now=180.4;s:run()
    check(#s.orders==2 and s.orders[2][1]=='move',
        'the owned single fake-attack queue permits its mandatory return instead of protecting a chase')
    check(s.bot.ohaCreepDragNext==185,'returning does not roll the aggro retry boundary')
end

for _,kind in ipairs({'queued-spell','unknown-queue','multiple-queue','cast','teleport','resource-windup'})do
    local s=fixture();local called=false
    if kind=='resource-windup' then s:run();s.bot.target=s.near;s.bot.attacking=true;s.now=180.15
    elseif kind=='cast' then s.bot.casting=true
    elseif kind=='teleport' then s.bot.mods.modifier_teleporting=true
    else
        s.queued=kind=='multiple-queue'and 2 or 1
        if kind~='unknown-queue' then s.queuedKind=6 end
    end
    s.controller.RunExpert(s.j,s.bot,function()called=true end,s.env,'hero-ability')
    check(not called,'expert preparation preserves '..kind)
end

do
    local s=fixture();s.creeps={};s.bot.mode=1;s:bid(1)
    s.env.require('bots/FunLib/action_owner').Install(s.bot)
    s.controller.RunExpert(s.j,s.bot,function()
        s.bot:Action_MoveToLocation(s.env.Vector(200,0))
        s.bot:Action_AttackUnit(s.near,true)
        s.bot:Action_ClearActions(false)
    end,s.env,'hero-ability')
    check(#s.orders==1 and s.orders[1][1]=='clear','expert scope grants preparation Clear, never old ordinary Move/Attack')
    local ok=pcall(s.controller.RunExpert,s.j,s.bot,function()error('expert-fixture-error')end,s.env,'item')
    check(not ok and s.bot.ohaUnifiedSideLane.expert==nil,'expert permission is released even when its callback throws')
    s.bot:Action_ClearActions(false)
    check(#s.orders==1,'expert permission does not survive the callback')
end

-- Run the actual generic callback consumers, not a string-presence assertion.
do
    local s=fixture();s.creeps={};s.bot.mode=1;s.bot.action=2;s:bid(1)
    s.env.require('bots/FunLib/action_owner').Install(s.bot)
    local cast=expertPreparation(s)
    local result,why=s.controller.RunExpert(s.j,s.bot,function()
        -- Native creep windup may start after expert planning, before Clear.
        s.bot.target=s.near;s.bot.attacking=true;s.bot.action=4
        cast()
    end,s.env,'hero-ability')
    check(result==false and why=='expert-preparation-rejected' and #s.orders==0,
        'a newly protected windup rejects both Clear and the following queued skill atomically')
    check(s.bot.ohaUnifiedSideLane.expert==nil,'rejected preparation cannot leave its permission active')
end

for _,kind in ipairs({'item','hero'})do
    local s=fixture();s.creeps={};s.bot.mode=1;s.bot.action=2;s:bid(1)
    local j,b,e=s.j,s.bot,s.env
    e.require('bots/FunLib/action_owner').Install(b)
    local cast=expertPreparation(s);local src=read('bots/ability_item_usage_generic.lua')
    e.J=j;e.bot=b;e.botName='npc_dota_hero_dragon_knight';e.unified=s.controller
    if kind=='item' then
        local a=assert(src:find('function ItemUsageThink()',1,true))
        local z=assert(src:find('function X.TraceDefenseMovement(',a,true))
        e.RefreshBotHandle=no;e.Customize=j.Customize;j.Customize.ThinkLess=0;b.frameProcessTime=0
        j.IsNoItemIllution=no;e.ItemUsageComplement=cast
        setfenv(assert(loadstring(src:sub(a,z-1))),e)();e.ItemUsageThink()
    else
        local a=assert(src:find('\tif BotBuild ~= nil and not J.IsNoAbilityIllution(bot)',1,true))
        local z=assert(src:find('\nfunction BuybackUsageThink()',a,true))
        j.IsNoAbilityIllution=no;e.BotBuild={SkillsComplement=cast}
        setfenv(assert(loadstring('return function()\n'..src:sub(a,z-1))),e)()()
    end
    check(#s.orders==2 and s.orders[1][1]=='clear' and s.orders[2][1]=='spell',
        'actual '..kind..' callback enters the shared atomic preparation boundary')
end

-- R270: bounded Lua providers had no point at an opening rune, across lanes,
-- or with a visible wave beyond their reach. The real arbiter must select a
-- complete executor rather than win Lane with an inert wait.
for _,case in ipairs({'empty-opening','visible-far-wave','post-macro-cross-lane'})do
    local s=fixture();s.bot.mode=1
    if case=='visible-far-wave' then s.near.loc=s.env.Vector(1500,0)
    else s.creeps={} end
    if case=='post-macro-cross-lane' then
        s.accepted={id='finished-defense'};check(s:bid(1)==nil,'accepted work is still delegated')
        s.accepted=nil;s.now=181
    end
    check(s:bid(1)==.74 and s:bid(3)==0,'complete native Lane fallback for '..case)
    check(s.bot.ohaUnifiedSideLane.decision.kind=='nativeLane','no no-op Lua wait for '..case)
    s:run();check(#s.orders==0,'handoff does not manufacture a Lua move/clear for '..case)
end

do
    local s=fixture();s.bot.mode=1;s.creeps={}
    s:bid(1)
    s.bot:Action_MoveToLocation(s.env.Vector(200,0))
    check(#s.orders==0,'native fallback does not reopen retired ordinary Lua writers')
end

do
    local s=fixture();s:run()
    s.now=180.15;s.bot.mode=1;s.bot.attacking=true;s.bot.target=s.near
    check(s:bid(1)==.90 and s:bid(3)==0,'actual native Lane attack keeps its mode during necessary windup')
    s.bot.mode=3
    check(s:bid(3)==.90 and s:bid(1)==0,'actual Lua Roam attack keeps its mode during necessary windup')
end

do
    local s=fixture();s.creeps={};s.canTrade=true
    s.dragTarget=s.unit('aggro-enemy',300,0);s.dragPoint=s.env.Vector(-300,0)
    s:run();check(#s.orders==1 and s.orders[1][1]=='attack','aggro starts with exactly one fake attack')
    local deadline=s.bot.ohaUnifiedSideLane.drag.deadline
    s.dragTarget.hidden=true
    s.dragTarget.GetLocation=function()error('hidden aggro target position')end
    s.dragTarget.GetHealth=function()error('hidden aggro target health')end
    s.now=180.4;s:run()
    check(#s.orders==2 and s.orders[2][1]=='move' and s.bot.ohaUnifiedSideLane.drag.returning,
        'aggro return remains owned after submitting its movement')
    s.now=180.7;s.bot.loc=s.env.Vector(-100,0);s:run()
    check(#s.orders==2 and s.bot.ohaUnifiedSideLane.drag.deadline==deadline,
        'aggro progress is retained without resubmission or a renewed deadline')
    s.now=181;s.bot.loc=s.dragPoint;s.canTrade=false;s:run()
    check(s.bot.ohaUnifiedSideLane.drag==nil and s:bid(1)==.74,
        'actual aggro return arrival hands back to complete native Lane')
end

do
    local s=fixture();s.creeps={};s.bot.hp=200
    s:run();local first=s.bot.ohaUnifiedSideLane.execution.point
    s.now=180.4;s.bot.loc=s.env.Vector(-100,0);s:run()
    check(#s.orders==1 and s.bot.ohaUnifiedSideLane.execution.point==first,
        'a progressing recovery leg retains the original endpoint after fresh path risk checks')
    s.now=180.5;s.harm=900
    check(s:bid(4)==1,'new lethal risk preempts a retained recovery leg')
end

do
    local s=fixture();s.creeps={};s.canTrade=true
    s.dragTarget=s.unit('aggro-enemy',300,0);s.dragPoint=s.env.Vector(-300,0)
    s:run();s.now=180.4;s.effects='ownership-unknown'
    check(s:bid(4)==1,'an unavailable aggro route first delegates to the safe native successor')
    check(s.bot.ohaUnifiedSideLane.drag~=nil,'a bid alone has not transferred the old task')
    s.bot:Action_MoveToLocation(s.env.Vector(1000,0))
    check(#s.orders==1,'a proposal for native Retreat cannot authorize a stale Lua Roam writer')
    s.bot.mode=4;s:bid(4)
    check(s.bot.ohaUnifiedSideLane.drag==nil and s.bot.ohaUnifiedSideLane.execution==nil,
        'actual native Retreat selection retires the Lua subtask without requiring a Lua Think or new receipt')
    s.now=180.5;s.effects='none';s.canTrade=false;s.creeps={s.near}
    check(s:bid(3)==.84 and s:bid(4)==0,
        'cleared danger and a ready resource cannot remain locked in the old aggro retreat')
end

do
    local s=fixture();s.creeps={};s.canTrade=true
    s.dragTarget=s.unit('aggro-enemy',300,0);s.dragPoint=s.env.Vector(-300,0)
    s:run();s.now=s.bot.ohaUnifiedSideLane.drag.deadline+.01;s.canTrade=false
    check(s:bid(1)==.74 and s:bid(4)==0 and s.bot.ohaUnifiedSideLane.drag==nil,
        'expired local aggro work releases to native Lane rather than inventing a new retreat')
end
do
    local s=fixture()
    check(s:bid()==.84 and #s.orders==0,'real ready picker proposes one selected Roam owner without issuing')
    for _,mode in ipairs({1,4,8,9,11,12,13})do check(s:bid(mode)==0,'ordinary competing mode yields: '..mode)end
    s:run()
    check(#s.orders==1 and s.orders[1][1]=='attack' and s.orders[1][2]==s.near,'selected Think uses the original real attack receipt')
    check(s.selectedTarget==s.near,'actual accepted attack publishes the same target to hero skill decisions')
    local work=s.bot.ohaUnifiedSideLane.work
    s:run();check(#s.orders==1,'a second callback protects the unreleased real shot')
    check(s.controller.ProtectsAction(s.j,s.bot,s.env),'hero and item callbacks share that same pending attack')
    check(work.startedAt==180,'continuous wave responsibility starts at its actual first selection')
    s.bot:Action_MoveToLocation(s.env.Vector(-200,0))
    check(#s.orders==1 and s.bot.ohaActionPolicyRejected.method=='Action_MoveToLocation',
        'an old direct movement cannot cross the API boundary during the new owner')
    check(s.j.IssueOwnedAction(s.bot,'legacy-roam','Action_AttackUnit',s.near,true)==nil,
        'a rejected legacy attack cannot acquire a submission identity')
    check(#s.orders==1,'legacy direct and owned API paths share the same exclusion')
end
do
    local s=fixture()
    s:run();s.now=180.4;s:run()
    check(#s.orders==2,'an unconfirmed released shot receives at most one fresh bounded correction')
    s.now=180.8;s:run()
    check(#s.orders==2 and s.bot.ohaUnifiedSideLane.phase=='attack-blocked',
        'repeated API acceptance without a real release is exposed as blocked')
    s.now=181;s:run()
    check(s.bot.ohaUnifiedSideLane.decision.kind=='nativeLane','the unchanged blocked attack cannot reacquire the same work in place')
    s.bot.mode=1;s:bid(1)
    check(s.bot.ohaUnifiedSideLane.execution==nil,'observed native selection retires the old Lua execution')
    s.bot.lastAttack=181;s.now=181.2;s:run()
    check(s.bot.ohaUnifiedSideLane.blocked==nil,'a subsequently observed real release retires the stale blockage evidence')
end
do
    local old=read('tests/test_native_side_lane_reentry.lua')
    local prior=assert(loadstring(old:sub(1,assert(old:find('\ndo\n',1,true))-1)..'\nreturn setup'))()()
    prior.otherDuty={role='clear',lane=prior.lane}
    check(prior.laneBid()<.74,'the actual retained old lane path reproduces the unselected post-fight reentry veto')
    local s=fixture();s.bot.mode=13;s.bot.ohaOuterTowerHoldUntil=999
    check(s:bid()==.84,'the unified owner removes that proposal-only veto at the complete ordinary lane boundary')
end
do
    local src=read('bots/mode_laning_generic.lua')
    local first=assert(src:find('local assignedLane = bot:GetAssignedLane()',1,true))
    local last=assert(src:find('if bot.ohaNativeSideLaneHandoff and J.Customize.TraceNativeSideActions',first,true))
    for _,role in ipairs({1,5,2})do for _,enabled in ipairs({false,true})do
        local s=fixture();local b,j,e=s.bot,s.j,s.env
        j.Customize.NativeSideLaneTaskHandoff=true;j.Customize.UnifiedSideLaneController=enabled
        j.Customize.TraceLaneDecisions=true
        e.print=function(...)s.registration=select(4,...)end
        j.GetPosition=function()return role end
        e.J=j;e.bot=b;e.botAttackRange=150;e.botName='npc_dota_hero_skeleton_king'
        e.local_mode_laning_generic=nil;e.LANE_NONE=0
        b.GetActiveMode=function()error('engine mode queried during initialization')end
        e.ThinkLane=function()end;e.Think=nil
        local tail='\nif not engineMid and not engineSideCore then Think=ThinkLane end\nreturn engineSideCore,Think'
        local native,think=setfenv(assert(loadstring(src:sub(first,last-1)..tail)),e)()
        local expected=role==1 or enabled and role==5
        check(native==expected and (think==nil)==expected,
            'actual native/Lua callback registration role='..role..' enabled='..tostring(enabled))
        check(b.ohaNativeSideLaneHandoff==(role==1 and not enabled),
            'retired stage handoff is paired with the old core configuration')
        if enabled then check(b.ohaUnifiedLaneEligible==(role~=2),'role two cannot accidentally enter the side pilot')end
        if enabled and expected then
            check(s.registration==s.controller.Revision,'actual registration reports the loaded controller revision')
        end
    end end
end
do
    local s=fixture();local b,j,e=s.bot,s.j,s.env
    b.ohaUnifiedSideLaneEnabled=true;b.mode=13
    b.GetUnitName=function()return 'npc_dota_hero_skeleton_king'end
    local previous=e.require
    e.require=function(path)
        if path=='bots/FunLib/aba_defend' then return {
            GetDefendDesire=function()error('retired ordinary defense bidder ran')end,
            DefendThink=function()error('retired ordinary defense executor ran')end,
            OnEnd=function()end}end
        if path=='bots/FunLib/jmz_func' then return j end
        return previous(path)
    end
    setfenv(assert(loadfile('bots/mode_defend_tower_bot_generic.lua')),e)()
    check(e.GetDesire()==0,'the actual own-T1 mode adapter stops the retired ordinary bidder')
    e.Think();check(#s.orders==0,'the actual Defend callback cannot run its old stand-behind-tower executor')
end
do
    local s=fixture()
    check(s.controller.Think(s.j,s.bot,1,s.env) and #s.orders==0,'a stale callback is not an alternative execution entrance')
end
do
    local s=fixture();s.bot.hp=450
    s:run()
    check(#s.orders==1 and s.orders[1][1]=='attack','low body alone does not ban a fully qualified literal in-place resource')
    s=fixture();s.bot.hp=450;s.harm=150;s:run()
    check(#s.orders==0,'the low-body contact still requires the complete current damage budget')
end
do
    local s=fixture();s.creeps={};s.bot.hp=200
    s:run()
    check(#s.orders==1 and s.orders[1][1]=='move' and s.bot.ohaUnifiedSideLane.decision.kind=='recovery',
        'a depleted body has explicit qualified reset work instead of permanent no-resource waiting')
    s=fixture();s.creeps={};s.bot.hp=200;s.effects='ownership-unknown'
    check(s:bid(4)==1 and #s.orders==0,'unknown ongoing effects cannot certify the local recovery route')
end
do
    local s=fixture();s.bot.mode=13
    s.bot._defend={waveClearLane=3};s.bot.ohaOuterTowerHoldUntil=999
    check(s:bid()==.84,'an old same-lane ordinary formation does not own the new resource chain')
    s:run();check(#s.orders==0,'stale selected Defend Think cannot submit a Roam action')
    s.bot.mode=3;s.now=180.1;s:run()
    check(#s.orders==1,'actual Roam selection can immediately consume the same qualified resource')
end
do
    local s=fixture();s.accepted={id='actual-teleport'}
    check(s:bid()==nil,'accepted macro duty returns responsibility to its actual expert')
    check(not s:run() and #s.orders==0,'the common executor never races acquired macro work')
    s.accepted=nil;s.baseThreat=true
    check(s:bid()==nil,'same-frame arbitration is a snapshot rather than callback-order dependent')
    s.now=181;check(s:bid()==nil,'next frame observes new base-defense work')
end
do
    local s=fixture();s.accepted={id='actual-teleport'};s.harm=900
    check(s:bid(4)==1,'an acquired macro cannot suppress immediate lethal-origin survival')
    s=fixture();s.human={};s.humanPing={normal_ping=true,time=179,location=s.env.Vector(-1000,0)}
    check(s:bid()==nil,'a current human assembly command retains its explicit handoff')
    s.now=190;check(s:bid()==.84,'expired human assembly cannot keep the lane occupied')
end
do
    local s=fixture();s.harm=900;s.exitPoint=s.env.Vector(-120,0)
    check(s:bid()==.98 and s:bid(4)==0,'a qualified short escape has one selected executor')
    s:run();check(#s.orders==1 and s.orders[1][1]=='move','lethal visible threat can replace an otherwise ready last hit')
    s.now=181;s.exitPoint=nil
    check(s:bid(4)==1 and s:bid()==0,'unknown short exit delegates the whole survival action to native Retreat')
end
do
    local s=fixture();s.areaExit=s.env.Vector(-250,0)
    s:run();check(#s.orders==1 and s.orders[1][1]=='move','area avoidance formerly owned by Roam remains a real survival action')
    s=fixture();s.reinforced=true
    check(s:bid(4)==1.15,'a real reinforcement emergency retains its original native survival priority')
end
for _,kind in ipairs({'cast','queue','tp','hidden','unsafe','core-owns'})do
    local s=fixture()
    if kind=='cast' then s.bot.casting=true
    elseif kind=='queue' then s.queued=1
    elseif kind=='tp' then s.bot.mods.modifier_teleporting=true
    elseif kind=='hidden' then
        s.near.hidden=true;s.near.GetHealth=function()error('hidden health')end;s.near.GetLocation=function()error('hidden position')end
    elseif kind=='unsafe' then s.harm=300
    else
        s.core=false
        local core=s.unit('partner',110,0);core.team=2;core.core=true;core.damage=100
        s.owners={core}
    end
    s:run();check(#s.orders==0,'normal action is rejected/protected for '..kind)
end
do
    local s=fixture();local hidden=s.unit('hidden-enemy',50,0);hidden.hidden=true
    hidden.GetLocation=function()error('hidden hero geometry')end
    hidden.GetHealth=function()error('hidden hero health')end
    hidden.GetMana=function()error('hidden hero mana')end
    s.enemies={hidden};s:run()
    check(#s.orders==1,'hidden handles are filtered before any new private query')
end
do
    local s=fixture();s.creeps={};s.returnPoint=s.env.Vector(400,0)
    s:run();local state=s.bot.ohaUnifiedSideLane
    check(#s.orders==1 and state.execution.point==s.returnPoint,'return work uses the common execution identity')
    local started=state.work.startedAt
    s.now=180.4;s.bot.loc=s.env.Vector(110,0);s:run()
    check(#s.orders==1,'real progress retains the movement without duplicate API calls')
    s.now=181;s.bot.loc=s.env.Vector(399,0);s.creeps={s.near};s.near.loc=s.env.Vector(450,0)
    s:run()
    check(#s.orders==2 and s.orders[2][1]=='attack','arrival -> ready last hit has no stage expiration/rearm gap')
    check(state.work.startedAt==started,'return, contact and attack are one continuous responsibility')
end
do
    local s=fixture();s.creeps={};s.returnPoint=s.env.Vector(400,0)
    s:run();s.now=180.5;s.bot.loc=s.env.Vector(-150,0);s:run()
    check(s.bot.ohaUnifiedSideLane.execution.lastProgress==180,'movement away from the actual goal is not fulfilled route progress')
end
do
    local s=fixture();s.creeps={};s.returnPoint=s.env.Vector(400,0)
    s:run();s.now=181.3;s:run()
    check(#s.orders==2,'a confirmed stationary move gets one fresh same-endpoint correction')
    s.now=182.6;s:run()
    check(#s.orders==2 and s.bot.ohaUnifiedSideLane.phase=='blocked','a second stall is exposed instead of renewing fictitious progress')
    s.now=183;s:run()
    check(#s.orders<=3 and s.bot.ohaUnifiedSideLane.decision.kind=='nativeLane','the blocked point cannot be reacquired in place')
end
do
    local s=fixture();s.fountain=0;s.bot.hp=500
    s.bot.mods.modifier_fountain_aura_buff=true
    check(s:bid()==.84,'recovery has an explicit owner in the fountain')
    s:run();check(#s.orders==1 and s.orders[1][1]=='clear' and s.bot.ohaUnifiedSideLane.decision.kind=='recovery',
        'selected regeneration explicitly stops old motion instead of inferring physical idle')
    s.now=180.2;s:run();check(#s.orders==1,'observed stationary regeneration does not repeatedly stop')
    s.now=181;s.bot.hp=1000;s.creeps={};s.returnPoint=s.env.Vector(400,0)
    s:run();check(#s.orders==2 and s.orders[2][1]=='move','fresh body readiness starts return without an old Retreat occupancy gate')
end

do
    local s=fixture();s.fountain=500;s.mp=.30
    s:run()
    local state=s.bot.ohaUnifiedSideLane
    check(#s.orders==1 and s.orders[1][1]=='move' and state.decision.reason=='qualified-fountain-contact',
        'near fountain with no real aura must approach rather than wait on natural mana regeneration')
    local point=state.execution.point
    s.now=180.4;s.bot.loc=s.env.Vector(-100,0);s:run()
    check(#s.orders==1 and state.execution.point==point,'fountain contact retains its actual progressing leg')
    s.now=180.6;s.bot.mods.modifier_fountain_aura_buff=true;s:run()
    check(state.decision.reason=='fountain-regeneration','actual aura permits stationary recovery')
    s.now=181;s.mp=1;s.creeps={s.near};s.near.loc=s.env.Vector(0,0);s:run()
    check(state.decision.kind=='lastHit','ready body releases real fountain recovery to current lane work')
    s=fixture();s.fountain=500;s.mp=.30;s.effects='ownership-unknown'
    check(s:bid(4)==1 and #s.orders==0,'unknown fountain route delegates to a complete executor rather than waiting in place')
end

do
    local s=fixture();s.harm=900;s.exitPoint=s.env.Vector(-120,0)
    s.bot.ohaUnifiedSideLane={blocked={point=s.exitPoint,origin=s.bot.loc,at=180}}
    check(s:bid(4)==1,'a blocked qualified short exit must retain a complete native survival successor')
    s=fixture();s.creeps={};s.bot.hp=200;s:run()
    local state=s.bot.ohaUnifiedSideLane
    state.blocked={point=state.execution.point,origin=s.bot.loc,at=180}
    s.now=180.3
    check(s:bid(4)==1,'a blocked necessary reset cannot win no mode and silently wait')
end
do
    local s=fixture();s.core=false;s.creeps={};s.camp={goal=s.env.Vector(-400,0)}
    s:run();check(s.campCalls==1 and #s.orders==1,'qualified support camp work enters only the shared action funnel')
    s.now=180.1;s:run();check(#s.orders==1,'subordinate camp movement does not resubmit its order every Think')
end
do
    local s=fixture();s.creeps={};s.bot.mode=7
    s:bid()
    check(s.controller.OptionalThink(s.j,s.bot,7,s.env)==false,'an empty lane can explicitly hand a tick to optional map work')
    s.bot:Action_MoveToLocation(s.env.Vector(-300,0))
    check(#s.orders==1,'accepted optional work has actual API permission')
    s.now=181;s.creeps={s.near}
    s.bot:Action_MoveToLocation(s.env.Vector(-600,0))
    check(#s.orders==1,'new resource observation revokes stale optional permission before its next raw API call')
end
for _,kind in ipairs({'off','mid','late','override','pre-game'})do
    local s=fixture()
    if kind=='off' then s.j.Customize.UnifiedSideLaneController=false
    elseif kind=='mid' then s.lane=2
    elseif kind=='late' then s.now=900
    elseif kind=='override' then s.bot.ohaUnifiedLaneEligible=false
    else s.now=-10 end
    check(s:bid()==nil and not s:run(),'paired old behavior remains responsible outside new scope: '..kind)
end
-- Complete resource duties share one producer and one selected consumer.
for _,role in ipairs({1,3})do
    local s=fixture(true);s.bot.mode=1;s.j.GetPosition=function()return role end
    check(s:bid(1)==0 and s:bid(3)==.84,'a ready core resource has a selected consumer role='..role)
    check(#s.orders==0,'bidding a ready core resource does not issue an action')
    s.bot.mode=3;s:run()
    check(#s.orders==1 and s.orders[1][1]=='attack' and s.orders[1][2]==s.near,
        'the unified consumer actually submits the core resource role='..role)
    check(s.controller.OptionalBid(s.j,s.bot,7,s.env)==0,'optional map work cannot replace the core resource')
end

do
    local s=fixture(true);s.creeps={};s.allied={s.near};s.near.team=2;s.near.hp=40
    check(s:bid(3)==.84,'a core has a real deny consumer when only allied resources are present')
    s:run();check(#s.orders==1 and s.orders[1][2]==s.near,'the core deny reaches the real action adapter')
end

do
    local s=fixture(true);s.bot.mode=1;s.j.CanSpendLaneTradeTime=s.productionTradeBudget
    s.trade=s.unit('tempting-enemy',300,0)
    check(s:bid(3)==.84,'a concrete core creep opportunity precedes optional hero pressure')
    s.bot.mode=3;s:run();check(#s.orders==1 and s.orders[1][2]==s.near,
        'resource opportunity is consumed rather than merely vetoing the hero trade')
end

do
    local s=fixture(true);s.bot.range=150;s.near.hp=550;s.near.loc=s.env.Vector(300,0);s.setupPoint=s.env.Vector(140,0)
    check(s:bid(3)==.84,'a qualified ordinary contact point is available to the core before a creep is dying')
    s:run();check(#s.orders==1 and s.orders[1][1]=='move','the same core resource duty consumes its contact move')
    s.now=180.3;s.bot.loc=s.env.Vector(139,0)
    check(s:bid(3)==0 and s:bid(1)==.74,'an arrived setup with no ripe shot releases the mode without a no-op lease')
    s.now=180.6;s.near.loc=s.env.Vector(200,0);s.near.hp=71
    check(s:bid(3)==.84,'the next actual core resource starts without a native rearm interval')
    s:run();check(#s.orders==2 and s.orders[2][2]==s.near,'arrival hands directly into the core creep shot')
end

do
    local s=fixture(true);s.bot.mode=3;s.creeps={};s.returnPoint=s.env.Vector(400,0)
    s:run();check(#s.orders==1 and s.orders[1][1]=='move','core still has qualified OHA off-lane return')
    local leg=s.bot.ohaUnifiedSideLane.returnLeg
    s.now=180.2;s.bot.loc=s.env.Vector(100,0);s.returnPoint=s.env.Vector(700,0);s:run()
    check(#s.orders==1 and s.returnCall.held==leg.point and s.returnCall.goal==leg.goal
        and s.returnCall.deadline==leg.deadline and s.bot.ohaUnifiedSideLane.returnLeg.deadline==leg.deadline,
        'moving-wave return intent retains the actual qualified leg and original deadline')
    s.now=180.4;s.bot.loc=s.env.Vector(399,0);s.creeps={s.near};s.near.loc=s.env.Vector(450,0)
    check(s:bid(3)==.84 and #s.orders==1,'visible-wave arrival offers the qualified resource without issuing from a bid')
    s:run()
    check(#s.orders==2 and s.orders[2][2]==s.near and s.bot.ohaUnifiedSideLane.returnLeg==nil,
        'the actual creep successor retires the return leg without a rearm timer')
end
do
    local s=fixture(true);s.creeps={};s.returnPoint=s.env.Vector(400,0);s:run()
    s.now=180.2;s.returnBlocked=true
    check(s:bid(1)==.74 and s:bid(3)==0,'fresh route failure cannot retain a return permission')
    s.bot.mode=1;s:bid(1)
    check(s.bot.ohaUnifiedSideLane.returnLeg==nil,'actual native successor releases the failed return leg')
    s=fixture(true);s.creeps={};s.returnPoint=s.env.Vector(400,0);s:run()
    s.now=182;s.returnPoint=s.env.Vector(700,0);s:bid()
    check(s.returnCall.held==nil and s.returnCall.deadline==nil,'expired return is a fresh qualification, never a rolling continuation')
end
do
    local s=fixture(true);s.bot.mode=1;s.bot.target=s.near;s.bot.attacking=true
    local original=s.j.GetLaningLastHitTarget
    s.j.GetLaningLastHitTarget=function()error('native windup must not query Lua picker')end
    check(s:bid(1)==.90 and s.controller.ProtectsAction(s.j,s.bot,s.env),
        'an actual native core windup keeps both its mode and expert protection')
    s:run();check(#s.orders==0,'native windup cannot be replaced by a setup point')
    s.j.GetLaningLastHitTarget=original
    s.now=180.2;s.bot.attacking=false;s.harm=900;s.exitPoint=s.env.Vector(-120,0);s.bot.mode=3
    s:run();check(#s.orders==1 and s.orders[1][1]=='move','fresh lethal danger still has OHA short exit')
end
do
    local s=fixture(true);s.creeps={};s.canTrade=true
    s.dragTarget=s.unit('core-aggro-enemy',300,0);s.dragPoint=s.env.Vector(-300,0)
    s:run();check(#s.orders==1 and s.orders[1][2]==s.dragTarget,
        'native resource ownership retains the distinct hero fake-aggro expert')
    s.now=180.4;s:run();check(#s.orders==2 and s.orders[2][1]=='move','core fake aggro still returns')
    s=fixture(true);s.creeps={};s.canTrade=true;s.trade=s.unit('core-trade-enemy',300,0)
    s:run();check(#s.orders==1 and s.orders[1][2]==s.trade,
        'shared no-resource-cost trade qualification still permits a core hero shot')
end
do
    local s=fixture();local core=fixture(true);core.bot.core=true;core.bot.range=150
    core.bot.mode=1;core.bot.action=2;core.bot.IsFacingLocation=function()return true end
    local range=s.j.GetAttackRangeToTarget(core.bot,s.near)
    core.bot.loc=s.env.Vector(s.near.loc.x-range-50,0);s.owners={core.bot}
    local evidence={}
    check(not s.j.CanSupportTakeLaneLastHit(s.bot,s.near,evidence) and evidence.nativeApproach==true,
        'support reserves the actual unified native core first reachable lethal shot without the retired task flag')
    core.bot.mode=3
    check(s.j.CanSupportTakeLaneLastHit(s.bot,s.near),
        'a non-Lane core has no fictitious native approach reservation')
    core.bot.mode=1;core.bot.IsFacingLocation=function()return false end
    check(s.j.CanSupportTakeLaneLastHit(s.bot,s.near),'a core walking away does not reserve the support shot')
    core.bot.IsFacingLocation=function()return true end;s.j.Customize.UnifiedSideLaneController=false
    check(s.j.CanSupportTakeLaneLastHit(s.bot,s.near),'disabled unified ownership does not change the old reservation scope')
end
do
    local s=fixture();s.near.loc=s.env.Vector(1100.4,0)
    s.supportDecision={allow=true,now=s.now,dispatchPoint=s.env.Vector(.4,0)}
    check(s:bid(1)==.74 and s:bid(3)==0,
        'an already reached experience point cannot keep the idle Lua mode above native Lane')
    s:run();check(#s.orders==0,'an arrived experience move has no new receipt or action ownership')
    s.supportDecision.dispatchPoint=s.env.Vector(400,0);s.now=180.2;s.supportDecision.now=s.now
    check(s:bid(3)==.84,'a freshly qualified non-arrived experience move remains available')
    s:run();check(#s.orders==1,'a real experience approach still submits its move')
    s.bot.loc=s.env.Vector(399,0);s.near.loc=s.env.Vector(1500,0);s.now=180.5;s.supportDecision.now=s.now
    check(s:bid(1)==.74 and s:bid(3)==0,'arrival releases the mode even when the closest creep remains beyond1100')
end
do
    local s=fixture();s.harm=900;s.exitPoint=s.env.Vector(1,0)
    check(s:bid(4)==1,'an already reached short exit keeps a complete native survival fallback')
    local execute=s.env.require('bots/FunLib/side_lane_execution')
    local receipt,phase=execute.Submit(s.j,s.env,s.bot,{},'Action_MoveToLocation',s.env.Vector(.4,0))
    check(receipt==nil and phase=='arrived' and #s.orders==0,
        'the common executor never creates an accepted movement receipt for an already arrived point')
end
do
    local model=dofile('bots/FunLib/side_lane_wave_context.lua');local lanes={1,2,3}
    check(model.Owner({[1]=100,[2]=2000,[3]=8000},lanes)==1,'nearby top area does not belong to assigned bottom')
    check(model.Owner({[1]=8000,[2]=2000,[3]=1000},lanes)==3,'a pulled wave is not lost behind a fixed centreline cutoff')
    check(model.Owner({[1]=0,[2]=0,[3]=1000},lanes)==nil,'shared route geometry has no invented owner')
    check(model.Owner({[1]=0,[2]=0/0,[3]=1000},lanes)==nil,'unknown route data cannot become permission')
end
for _,core in ipairs({false,true})do
    local s=fixture(core);s.pointLanes[s.near.loc]=s.env.LANE_TOP;s.returnPoint=s.env.Vector(500,0)
    check(s:bid(3)==.84 and s.bot.ohaUnifiedSideLane.decision.kind=='returnLane',
        'foreign local creeps cannot hide a qualified assigned-lane return core='..tostring(core))
    s:run();check(#s.orders==1 and s.orders[1][1]=='move',
        'a completed cross-lane visit cannot acquire a new ordinary Lua foreign shot')
    local snapshot=s.bot.ohaUnifiedSideLane.snapshot
    check(#snapshot.wave==0 and snapshot.foreignWave==1,'observed foreign area is distinct from missing perception')
end
do
    local s=fixture(true);s.creeps={};s.allied={s.near};s.near.team=2
    s.pointLanes[s.near.loc]=s.env.LANE_TOP;s.returnPoint=s.env.Vector(500,0)
    check(s:bid(3)==.84,'foreign allied creeps cannot falsely signal arrival at the core home wave')
    s=fixture();local foreign=s.unit('foreign',20,0);foreign.creep=true;foreign.name=s.near.name;foreign.hp=20
    foreign.GetIncomingTrackingProjectiles=function()return {}end;foreign.GetHealthRegen=function()return 0 end
    s.pointLanes[foreign.loc]=s.env.LANE_TOP;s.creeps={foreign,s.near};s:run()
    check(#s.orders==1 and s.orders[1][2]==s.near,'mixed visible waves retain the actual home-lane resource')
end
do
    local s=fixture();s.near.hidden=true
    s.near.GetLocation=function()error('hidden creep route must not be queried')end
    s:run();check(#s.orders==0,'route classification never observes a hidden creep')
    s=fixture();s.env.GetAmountAlongLane=function()return {distance=0/0}end;s:run()
    check(#s.orders==0 and s.bot.ohaUnifiedSideLane.snapshot.unknownWave==1,
        'unknown geometry leaves a complete native fallback without a Lua farm order')
    s=fixture();s.pointLanes[s.near.loc]=s.env.LANE_TOP;s.accepted={}
    check(s:bid()==nil,'an actually accepted cross-lane defense keeps its complete macro delegation')
    s=fixture(true);s.pointLanes[s.near.loc]=s.env.LANE_TOP;s.nonhero=900;s.exitPoint=s.env.Vector(-120,0)
    s:bid()
    check(s.bot.ohaUnifiedSideLane.decision.kind=='survival' and s.bot.ohaUnifiedSideLane.snapshot.harm==900,
        'foreign resource filtering does not remove the damage from local units')
end
do
    local s=fixture();local core=fixture(true);core.bot.core=true;core.bot.range=400
    core.bot.loc=s.env.Vector(0,0);core.bot.mode=s.env.BOT_MODE_ATTACK;core.bot.action=4
    s.owners={core.bot}
    check(s.j.CanSupportTakeLaneLastHit(s.bot,s.near),
        'a core in hero-combat mode cannot reserve an unobserved hypothetical creep hit')
    core.bot.attacking=true
    check(not s.j.CanSupportTakeLaneLastHit(s.bot,s.near),
        'a real current windup with an unavailable target remains protected as unknown')
    core.bot.attacking=false
    core.bot.target=s.near
    check(not s.j.CanSupportTakeLaneLastHit(s.bot,s.near),
        'the actually observed same-creep attack is protected even in combat mode')
    core.bot.target=nil;core.bot.mode=1
    check(not s.j.CanSupportTakeLaneLastHit(s.bot,s.near),'the native Lane owner keeps its reachable resource reservation')
    core.bot.using=true
    check(s.j.CanSupportTakeLaneLastHit(s.bot,s.near),'a core already using an ability cannot promise a simultaneous future creep attack')
    core.bot.using=false;core.bot.mode=3
    core.bot.ohaNativeSideLaneTask=setmetatable({},{__index=function()error('private allied task must not be probed')end})
    local claim,why=s.controller.CanReserveLastHit(s.j,core.bot,s.near,s.env)
    check(claim==nil and why=='owner-context-unknown' and not s.j.CanSupportTakeLaneLastHit(s.bot,s.near),
        'private macro or micro uncertainty preserves the old claim without probing its lifecycle')
    core.bot.GetCurrentActionType=function()error('unsupported allied action interface')end
    claim,why=s.controller.CanReserveLastHit(s.j,core.bot,s.near,s.env)
    check(claim==nil and why=='owner-observation-unknown','an unsupported allied getter is not a negative commitment observation')
    core.bot.mode=1;s.j.Utils.BuggyHeroesDueToValveTooLazy[core.bot:GetUnitName()]=true
    check(s.controller.CanReserveLastHit(s.j,core.bot,s.near,s.env)==nil
        and not s.controller.OwnsNativeResources(s.j,core.bot,s.env),
        'public registration exclusions cannot be inferred away from missing allied private fields')
end
do
    local s=fixture(true);local snapshot=s.env.require('bots/FunLib/side_lane_snapshot')
    local observed={actor=s.bot,attackTarget=s.near}
    check(snapshot.ObservedAttack(s.j,s.env,observed):find(s.near:GetUnitName(),1,true),
        'actual native attack target observation is distinct from a nil planning target')
    s.near.hidden=true;s.near.GetLocation=function()error('hidden location')end
    check(snapshot.ObservedAttack(s.j,s.env,observed)=='unobserved','hidden actual target getters are never used by diagnostics')
    s.near.hidden=false
    check(snapshot.ObservedAttack(s.j,s.env,observed)=='unknown','stale target observation cannot abort the real callback')
    observed.attackTarget=nil
    check(snapshot.ObservedAttack(s.j,s.env,observed)=='none','no actual target is explicit rather than inferred from the plan')
    check(snapshot.ObservedBody(observed)=='bodyObservation=unknown','unsupported diagnostic body getters remain unknown')
    s.bot.GetAnimActivity=function()return 42 end;s.bot.GetAnimCycle=function()return .25 end
    s.bot.GetAttackPoint=function()return .5 end;s.bot.GetMana=function()return 100 end
    check(snapshot.ObservedBody(observed):find('activity=42 cycle=0.25 attackPoint=0.5',1,true),
        'actual animation is observable independently of intent and old Lua receipts')
    local ability={GetName=function()return 'diagnostic_skill'end}
    observed.submission={method='ActionQueue_UseAbilityOnEntity',luaArg1=ability,luaArg2=s.near}
    s.near.hidden=true
    check(snapshot.ObservedSubmission(s.j,s.env,observed)=='callAbility=diagnostic_skill callTargetNow=unobserved',
        'old requested target handles never reveal their current hidden position')
    observed.submission.luaArg1={GetName=function()error('expired consumed item')end}
    check(snapshot.ObservedSubmission(s.j,s.env,observed)=='callArguments=unknown',
        'expired ability argument cannot change behavior or reuse stale diagnostics')
    observed.submission={method='Action_MoveToLocation',luaArg1={x=10,y=20}}
    check(snapshot.ObservedSubmission(s.j,s.env,observed)=='callPoint=10.0,20.0',
        'last submitted movement arguments are distinct from current body and attack target')
end
do
    local s=fixture(true);local reads=0
    s.bot.GetAnimActivity=function()return 42 end;s.bot.GetAnimCycle=function()return .25 end
    s.bot.GetAttackPoint=function()return .5 end;s.bot.GetMana=function()reads=reads+1;return 100 end
    local old=s.env.require
    s.env.require=function(path)
        if path=='bots/FunLib/engine_probe' then return {Emit=function(_,bot,event)
            bot.ohaEngineProbeTimes=bot.ohaEngineProbeTimes or {};bot.ohaEngineProbeTimes[event]=s.now
        end}end
        return old(path)
    end
    s.j.Customize.TraceEngineDispatch=true;s:bid(1);s:bid(3);s:bid(4)
    check(reads==1,'multiple mode bids collect actual-body diagnostics only once per logger interval')
    s.now=s.now+.8;s:bid(1)
    check(reads==2,'next due trace observes fresh body state without a separate scheduling lease')
end
do
    local s=fixture(true);s.near.hp=550;s.near.loc=s.env.Vector(700,0);s.setupPoint=s.env.Vector(200,0)
    check(s:bid(3)==0 and s.bot.ohaUnifiedSideLane.snapshot.resourceRefusal=='ranged-staging-eligibility',
        'resource migration does not loosen the existing ranged staging qualification')
    check(s.controller.OptionalBid(s.j,s.bot,7,s.env)==0,
        'a core cannot abandon its visible wave for optional map work when a contact point is declined')
    s=fixture(true);s.bot.mode=1
    check(s:bid(3)==.84,'a core resource bid can precede the actual mode handoff')
    s.bot.mode=3;s.bot.target=s.near;s.bot.attacking=true;s.now=180.03
    s:run();check(#s.orders==0 and s.bot.target==s.near,
        'a native attack starting after the resource bid is freshly protected by selected Think')
    s=fixture(true);s.near.hidden=true;s.near.GetLocation=function()error('hidden core resource')end
    s:run();check(#s.orders==0,'the core producer cannot turn hidden creep information into a resource order')
end
print('PASS real unified side-lane pipeline '..n..' checks')
