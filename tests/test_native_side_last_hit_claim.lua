-- Joint test of the actual core planner, support owner, ordinary picker and
-- selected support consumer. Risk/forecast values are explicit fixtures.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function section(s,a,b)
    local first=assert(s:find(a,1,true));return s:sub(first,assert(s:find(b,first+#a,true))-1)
end
local source=read('tests/test_lane_tower_local_last_hit.lua')
local scene=assert(loadstring(source:sub(1,assert(source:find('\ndo\n',1,true))-1)..'\nreturn scene'))()
local Work=dofile('bots/FunLib/ordinary_side_support_work.lua')
local lane=read('bots/mode_laning_generic.lua')
local checks=0
local function check(v,why)checks=checks+1;assert(v,why)end
local function yes()return true end
local function no()return false end
local function setup()
    local s=scene();local b,j,e=s.bot,s.j,s.env
    s.now,s.lane,s.core=350,3,false
    s.creeps={s.near};s.near.hp=30
    b.range=400
    local core=s.unit('core',-100,0);core.team=2;core.core=true;core.damage=100
    core.ohaNativeSideLaneHandoff=true
    core.GetActiveMode=function()return s.coreMode or 7 end
    core.GetCurrentActionType=function()return s.coreAction or 1 end
    core.GetNearbyLaneCreeps=function(_,_,enemy)return enemy and s.creeps or {} end
    core.GetNearbyHeroes=function()return {} end
    core.NumQueuedActions=function()return s.coreQueue or 0 end
    core.GetAssignedLane=function()return s.lane end
    b.NumQueuedActions=function()return 0 end
    s.owners={core};s.owner=core
    j.Customize.NativeSideLaneTaskHandoff=true
    j.Customize.TestSideSupportAdvance=true
    j.Customize.TestSideLaneDefenseWalk=true
    j.GetPosition=function(u)return u==core and 1 or 5 end
    j.Utils=j.Utils or {};j.Utils.BuggyHeroesDueToValveTooLazy={}
    j.Utils.IsTeamPushingSecondTierOrHighGround=no
    j.GetEnemiesAroundAncient=function()return 0 end
    j.GetDefenseTeleportDuty=function(u)return u.defense end
    j.GetNearbyHeroes=function()return {} end
    j.GetMP=function()return 1 end
    j.GetLaningHoldTower=function()return nil,false end
    j.KeepSideRecoveryTransit=function(u)return u.recovering end
    j.IsLaningUnderPressure=function(u)return u.pressure==true end
    j.IsRetreating=function(u)return u==core and s.coreMode==4 or false end
    j.GetSideSupportAdvanceDecision=function()return {allow=true,strictSafe=true}end
    j.GetScreenedSideWaveSetup=function()end
    j.GetSideLaneYieldPoint=function()end
    j.GetSideLaneReturnPoint=function()end
    j.GetSideLaneCreepDrag=function()end
    j.GetSideLaneDuoTrade=function()end
    j.CanNotUseAction=function(u)return u.using or u.casting or u.channeling end
    j.UsesSideSupportAdvance=function(u)return u==b end
    e.BOT_MODE_LANING=1;e.BOT_MODE_ROAM=3;e.BOT_MODE_NONE=0;e.BOT_MODE_RUNE=7
    e.BOT_MODE_RETREAT=4;e.BOT_MODE_FARM=8;e.BOT_MODE_DEFEND_TOWER_TOP=11;e.BOT_MODE_DEFEND_TOWER_BOT=13
    e.BOT_ACTION_TYPE_IDLE=1;e.BOT_ACTION_TYPE_ATTACK=4;e.BOT_ACTION_TYPE_MOVE_TO=2;e.BOT_ACTION_TYPE_MOVE_TO_DIRECTLY=3
    e.GAMEMODE_MO=23;e.GAMEMODE_1V1MID=21;e.GetGameMode=function()return 0 end
    local old=e.require;local handoff
    e.require=function(path)
        if path=='bots/FunLib/jmz_func' then return j end
        if path=='bots/FunLib/defense_selection' then return dofile('bots/FunLib/defense_selection.lua')end
        if path=='bots/FunLib/native_side_resource' then return dofile('bots/FunLib/native_side_resource.lua')end
        if path=='bots/FunLib/native_side_lane_handoff' then return handoff end
        if path=='bots/FunLib/opening_rune' then return {Target=function()return s.rune end}end
        if path=='bots/FunLib/aba_defend' then return {
            CanHandOrdinarySideDefenseToNative=function()return s.ordinaryDefense==true end,
            CanHandOrdinarySideDefenseToLane=function()return s.scope~=false end}end
        if path=='bots/FunLib/ordinary_side_support_work' then return Work end
        if path=='bots/FunLib/engine_probe' then return {Emit=function(_,actor,event,interval,...)
            s.logs=s.logs or {};s.logs[#s.logs+1]={actor=actor,event=event,interval=interval,detail=table.concat({...},' ')}
        end}end
        return old(path)
    end
    handoff=setfenv(assert(loadfile('bots/FunLib/native_side_lane_handoff.lua')),e)()
    s.handoff=handoff
    s.work=function()return Work.Plan(j,e,b,s.lane)end
    e.local_mode_laning_generic=false
    s.consume=setfenv(assert(loadstring(section(lane,'local function GetOrdinarySideSupportWork()',
        '-- Announcer state')..'\nreturn RunOrdinarySideSupportWork')),e)()
    return s
end

do
    local s=setup()
    check(not s.handoff.Desire(s.owner),'the actual core planner cannot acquire lane work while doing the rune task')
    check(s.j.CanSupportTakeLaneLastHit(s.bot,s.near),
        "a core excluded by the actual resource planner must not reserve a support's reachable last hit")
    local work=s.work()
    check(work and work.kind=='shot' and work.target==s.near,
        'the actual support picker and full qualification must accept the released in-place resource')
    check(#s.orders==0,'both qualification paths remain read-only')
    check(s.consume() and #s.orders==1 and s.orders[1][1]=='attack' and s.orders[1][2]==s.near,
        'the existing selected support executor consumes one original Issue receipt after the core releases its claim')
    check(s.consume() and #s.orders==1,'the accepted support shot is not repeated or replaced')
end
for _,failed in ipairs({false,true})do
    local s=setup();s.j.Customize.TraceEngineDispatch=true;s.j.Customize.TraceSideLaneExit=true
    if failed then s.j.IssueOwnedAction=function()end end
    s.consume()
    local released,consumed
    for _,r in ipairs(s.logs or {})do
        if r.event=='side-core-claim-released' then released=r end
        if r.event=='side-core-claim-consumed' then consumed=r end
    end
    check(released and released.actor==s.bot and released.detail:find('reason=other-mode',1,true)
        and released.detail:find('coreMode=7',1,true),'record the actual core entry veto and visible resource')
    check(failed and not consumed or not failed and consumed and consumed.detail:find('order=',1,true),
        'only the real successful original support submission emits a consumed receipt')
    check(failed and #s.orders==0 or not failed and #s.orders==1,'diagnostic linking never manufactures an attack')
end
do
    local s=setup();s.near.hp=300
    s.j.Customize.TraceEngineDispatch=true;s.j.Customize.TraceSideLaneExit=true
    s.j.CanSupportTakeLaneLastHit(s.bot,s.near)
    check(not s.logs or #s.logs==0,
        'a core that never had an old hypothetical reservation is not logged as a changed ownership decision')
end

for _,mode in ipairs({7,22,28,8,11,13})do
    local s=setup();s.coreMode=mode
    check(not s.handoff.Desire(s.owner),'actual core planner has no ordinary lane successor in rejected mode '..mode)
    local claim,reason=s.handoff.CanReserveLastHit(s.owner,s.near)
    check(claim==false and reason=='other-mode','the same entry refusal releases only hypothetical ownership: '..mode)
    check(s.j.CanSupportTakeLaneLastHit(s.bot,s.near) and s.work()~=nil and #s.orders==0,
        'the original support path may collect after the actual core entry refusal: '..mode)
end
for _,kind in ipairs({'queue','root','committed-defense','unavailable','disabled','pressure'})do
    local s=setup();s.coreMode=3
    if kind=='queue' then s.coreQueue=1
    elseif kind=='root' then s.owner.rooted=true
    elseif kind=='committed-defense' then
        s.owner.ohaOuterTowerHoldUntil=s.now+1;s.owner._defend={waveClearLane=3}
        s.coreMode=13;s.ordinaryDefense=true
    elseif kind=='unavailable' then s.owner.using=true
    elseif kind=='disabled' then s.owner.disabled=true
    elseif kind=='pressure' then s.owner.pressure=true end
    local claim=s.handoff.CanReserveLastHit(s.owner,s.near)
    check(claim==false,'an unavailable unstarted core cannot claim this resource: '..kind)
    check(s.j.CanSupportTakeLaneLastHit(s.bot,s.near),'the actual owner passes the released resource: '..kind)
    check(s.work() and #s.orders==0,'the support still passes its own complete qualification: '..kind)
end
for _,kind in ipairs({'defense','recovery'})do
    local s=setup();s.coreMode=3
    local task={deadline=s.now+5,phase='submitted',untilTime=s.now+2,traceKey='unchanged'}
    if kind=='defense' then
        s.owner.ohaDefenseTPTask=task
        s.j.GetDefenseTeleportDuty=function()error('teammate owner query must not advance or release defense lifecycle')end
    else
        s.j.Customize.TestSideRecoveryTransit=true;s.owner.ohaSideRecoveryTransit=task
        s.j.KeepSideRecoveryTransit=function()error('teammate owner query must not change recovery trace/lease state')end
    end
    local claim,reason=s.handoff.CanReserveLastHit(s.owner,s.near)
    check(claim==nil and reason=='owner-lifecycle-unknown','leave private lifecycle to its actual owner: '..kind)
    check(not s.j.CanSupportTakeLaneLastHit(s.bot,s.near),'unknown lifecycle retains the previous core preference')
    check(task.phase=='submitted' and task.untilTime==s.now+2 and task.traceKey=='unchanged' and #s.orders==0,
        'the support ownership query never alters another task or issues an action')
end
for _,kind in ipairs({'root','queue','pressure'})do
    local s=setup();s.coreMode=1
    if kind=='root' then s.owner.rooted=true
    elseif kind=='queue' then s.coreQueue=1
    else s.owner.pressure=true end
    check(s.handoff.CanReserveLastHit(s.owner,s.near)==true,
        'a Lua planner veto is not proof native Lane cannot complete its current resource: '..kind)
    check(not s.j.CanSupportTakeLaneLastHit(s.bot,s.near) and not s.consume() and #s.orders==0,
        'preserve actual native ownership until another task really acquires the core: '..kind)
end
for _,mode in ipairs({0,1,3,13})do
    local s=setup();s.coreMode=mode;s.ordinaryDefense=mode==13
    check(s.handoff.CanReserveLastHit(s.owner,s.near)==true,'preserve valid core entry '..mode)
    check(not s.j.CanSupportTakeLaneLastHit(s.bot,s.near) and not s.work() and not s.consume(),
        'a ready in-range core retains normal farm priority without an invented target pointer: '..mode)
    check(#s.orders==0,'preserving ownership never orders or cancels either hero')
end
do
    local s=setup();s.owner.attacking=true;s.owner.target=s.near
    check(s.handoff.CanReserveLastHit(s.owner,s.near)==true,'an actual necessary windup survives a new-task mode refusal')
    check(not s.j.CanSupportTakeLaneLastHit(s.bot,s.near) and not s.consume() and #s.orders==0,
        'the support cannot steal or interrupt a core swing already in progress')
end
do
    local s=setup();s.coreMode=1
    local core=s.owner;local owner=dofile('bots/FunLib/action_owner.lua')
    core.Action_AttackUnit=function(_,target)
        s.coreOrders=(s.coreOrders or 0)+1;s.coreAction=4;core.target=target
    end
    owner.Install(core)
    local receipt=s.j.IssueLaningAttack(core,s.near,true)
    check(receipt and s.j.HasPendingLaningLastHit(core),'use a real original Issue receipt for the accepted core shot')
    s.coreMode=7
    check(s.handoff.CanReserveLastHit(core,s.near)==true and not s.j.CanSupportTakeLaneLastHit(s.bot,s.near),
        'a necessary accepted shot retains its original deadline across a mode change')
    check(s.coreOrders==1 and #s.orders==0,'the claim query never repeats or cancels the core order')
    s.now=s.now+.4
    check(s.j.CanSupportTakeLaneLastHit(s.bot,s.near),'an expired core order cannot reserve a new shot during the rune duty')
end
for _,laneId in ipairs({1,3})do for _,team in ipairs({2,3})do
    local s=setup();s.lane=laneId;s.bot.team=team;s.owner.team=team;s.near.team=team==2 and 3 or 2
    -- No promise that another bot's Lua userdata fields are shared.
    s.owner.ohaNativeSideLaneHandoff=nil
    check(s.j.CanSupportTakeLaneLastHit(s.bot,s.near),
        'a public mode refusal does not require cross-bot private metadata')
    check(s.consume() and #s.orders==1 and s.orders[1][2]==s.near,
        'the same existing support owner works on both lanes and teams without hero/opponent exceptions')
end end
do
    local s=setup()
    s.near.GetIncomingTrackingProjectiles=function()
        return {{is_attack=true,caster=s.owner,location=s.near:GetLocation()}}
    end
    s.owner.GetActiveMode=function()error('released lethal projectile must retain ownership before querying a new-task gate')end
    check(not s.j.CanSupportTakeLaneLastHit(s.bot,s.near) and #s.orders==0,
        'a real released lethal projectile keeps the original ownership path')
end
for _,kind in ipairs({'unknown-farm','unknown-defense','trial','disabled','after-ten','override','mid'})do
    local s=setup()
    if kind=='unknown-farm' or kind=='unknown-defense' then
        s.owner.ohaNativeSideLaneHandoff=nil;s.coreMode=kind=='unknown-farm' and 8 or 13
    elseif kind=='trial' then s.j.Customize.TestNativeSideLaneCores=true
    elseif kind=='disabled' then s.j.Customize.NativeSideLaneTaskHandoff=false
    elseif kind=='after-ten' then s.now=600
    elseif kind=='override' then s.j.Utils.BuggyHeroesDueToValveTooLazy[s.owner:GetUnitName()]=true
    elseif kind=='mid' then s.owner.GetAssignedLane=function()return 2 end end
    check(not s.j.CanSupportTakeLaneLastHit(s.bot,s.near) and #s.orders==0,
        'unknown/special/out-of-scope ownership retains the legacy decision: '..kind)
end
for _,kind in ipairs({'danger','unknown-risk','hidden','queue','channel','tp','not-lethal','dies-first'})do
    local s=setup()
    check(s.j.CanSupportTakeLaneLastHit(s.bot,s.near),'the core entry is unavailable before checking support safety')
    if kind=='danger' then s.harm=700
    elseif kind=='unknown-risk' then s.heroMissing=true
    elseif kind=='hidden' then s.near.hidden=true
    elseif kind=='queue' then s.bot.NumQueuedActions=function()return 1 end
    elseif kind=='channel' then s.bot.channeling=true
    elseif kind=='tp' then s.bot.mods.modifier_teleporting=true
    elseif kind=='not-lethal' then s.near.hp=300
    elseif kind=='dies-first' then s.incoming=100 end
    check(not s.work() and not s.consume() and #s.orders==0,
        'core unavailability never bypasses the support own prediction and safety: '..kind)
end
do
    local s=setup()
    check(s.work()~=nil,'the core entry refusal initially exposes this shot')
    s.coreMode=1
    check(not s.consume() and #s.orders==0,'final selected support callback rechecks restored core eligibility')
end

print('PASS: '..checks..' joint native core and support resource-claim checks')
