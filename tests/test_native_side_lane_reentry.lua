-- Real Lane/ordinary-Defend consumers, native owner and full 2D qualifier.
-- Forecast and threat values are explicit fixtures, not replay reconstructions.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function section(s,a,b)
    local first=assert(s:find(a,1,true));return s:sub(first,assert(s:find(b,first+#a,true))-1)
end
local source=read('tests/test_lane_tower_local_last_hit.lua')
local scene=assert(loadstring(source:sub(1,assert(source:find('\ndo\n',1,true))-1)..'\nreturn scene'))()
local lane=read('bots/mode_laning_generic.lua')
local laneBranch=section(lane,'\tif bot.ohaNativeSideLaneHandoff then','\tlocal opening, openingRune = GetOpeningLaneDestination')
local defense=section(read('bots/FunLib/aba_defend.lua'),'local function ShouldYieldOrdinarySideDefense(',
    'function ____exports.GetDefendDesireHelper(')
local checks=0
local function check(v,why)checks=checks+1;assert(v,why)end
local function no()return false end
local function setup()
    local s=scene();local b,j,e=s.bot,s.j,s.env
    s.now,s.lane,s.core=180,3,true
    s.near.loc=e.Vector(100,0);s.near.hp=300;s.creeps={s.near};s.owners={}
    b.range=150;b.ohaNativeSideLaneHandoff=true;b.mode=4;b.action=2
    b.GetLevel=function()return 5 end
    b.NumQueuedActions=function()return s.queued or 0 end
    b.GetNearbyHeroes=function()return s.enemies end
    b.GetNearbyLaneCreeps=function(_,_,enemy)return enemy and s.creeps or s.allied end
    j.Customize.NativeSideLaneTaskHandoff=true;j.Customize.TestSideLaneDefenseWalk=true
    j.GetPosition=function()return 1 end
    j.GetEnemiesAroundAncient=function()return 0 end
    j.GetNearbyHeroes=function()return s.enemies end
    j.GetDefenseTeleportDuty=function()return s.defenseDuty end
    j.GetPostFightDuty=function()return s.otherDuty end
    j.KeepSideRecoveryTransit=function()return s.recovering end
    j.IsRetreating=function(u)return u==b and b.mode==4 end
    j.IsLaningUnderPressure=function()return s.pressure==true end
    j.GetSideLaneYieldPoint=function()return s.yieldPoint end
    j.GetSideLaneReturnPoint=function()end
    j.GetSideLaneCreepDrag=function()end
    j.GetSideLaneDuoTrade=function()end
    e.BOT_MODE_LANING=1;e.BOT_MODE_ROAM=3;e.BOT_MODE_NONE=0;e.BOT_MODE_RETREAT=4
    e.BOT_MODE_DESIRE_NONE=0
    e.BOT_MODE_FARM=8;e.BOT_MODE_DEFEND_TOWER_TOP=11;e.BOT_MODE_DEFEND_TOWER_BOT=13
    e.BOT_ACTION_TYPE_IDLE=1;e.BOT_ACTION_TYPE_MOVE_TO=2;e.BOT_ACTION_TYPE_MOVE_TO_DIRECTLY=3;e.BOT_ACTION_TYPE_ATTACK=4
    e.GAMEMODE_MO=23;e.GAMEMODE_1V1MID=21;e.GetGameMode=function()return 0 end
    local old=e.require;local handoff
    e.require=function(path)
        if path=='bots/FunLib/jmz_func' then return j end
        if path=='bots/FunLib/native_side_resource' then return dofile('bots/FunLib/native_side_resource.lua')end
        if path=='bots/FunLib/native_side_lane_handoff' then return handoff end
        if path=='bots/FunLib/opening_rune' then return {Target=function()end}end
        if path=='bots/FunLib/aba_defend' then return {CanHandOrdinarySideDefenseToNative=function()return s.defenseScope~=false end}end
        return old(path)
    end
    handoff=setfenv(assert(loadfile('bots/FunLib/native_side_lane_handoff.lua')),e)();s.handoff=handoff
    e.OrdinaryLaneDesire=function()return .446 end
    s.laneBid=setfenv(assert(loadstring('return function() local cfg=J.Customize;local currentTime=DotaTime();'
        ..'local nInRangeEnemy=J.GetNearbyHeroes(bot,1600,true,0);local nEnemyCreeps=bot:GetNearbyLaneCreeps(1200,true);'
        ..'local botAssignedLane=bot:GetAssignedLane();local botLV=bot:GetLevel();'..laneBranch..' end')),e)()
    e.jmz=j;e.____exports={CanHandOrdinarySideDefenseToNative=function()return s.defenseScope~=false end}
    s.defenseYield=setfenv(assert(loadstring(defense..'\nreturn ShouldYieldOrdinarySideDefense')),e)()
    return s
end

do
    local s=setup()
    check(s.laneBid()==.74,'safe old retreat movement must not suppress an already reachable native wave')
    check(#s.orders==0 and s.bot.ohaNativeSideLaneTask==nil,'re-entry never dispatches or creates a second task')
    s.bot.mode=13
    check(s.laneBid()==.74,'ordinary defense movement uses the same native re-entry eligibility')
    check(s.defenseYield(s.bot,s.lane,'bid'),'the actual defense consumer relinquishes the same qualified wave')
    check(#s.orders==0,'both mode bidders remain read-only')
    s.bot.mode=1
    check(s.laneBid()==.74 and #s.orders==0,'selected native Lane retains normal navigation without a Lua order')
end
for _,team in ipairs({2,3})do
    for _,assigned in ipairs({1,3})do
        for _,mode in ipairs({4,assigned==1 and 11 or 13})do
            local s=setup();s.lane=assigned;s.bot.team=team;s.near.team=team==2 and 3 or 2;s.bot.mode=mode
            check(s.laneBid()==.74,'both teams and side lanes can resume the same real in-contact wave')
            check(#s.orders==0,'mirrored re-entry cannot send an extra action')
        end
    end
end
for _,kind in ipairs({'cast','channel','queue','tp','root','disarm','dead','disabled','attack-action','idle',
    'windup','pending-shot','existing-task','defense-duty','other-duty','recovering','pressure','yield',
    'low-health','no-screen','danger','control','unknown-risk','unknown-projectile','unseen-id',
    'unknown-height','blocked','hidden-target','dead-target','other-team-target','too-far',
    'no-resource','missing-decision','stale-decision','different-target','different-point',
    'unknown-effects','before-40','after-ten','switch-off','model-off','mid','other-role','other-mode'})do
    local s=setup();local b,j,e=s.bot,s.j,s.env
    if kind=='cast' then b.casting=true
    elseif kind=='channel' then b.channeling=true
    elseif kind=='queue' then s.queued=1
    elseif kind=='tp' then b.mods.modifier_teleporting=true
    elseif kind=='root' then b.rooted=true
    elseif kind=='disarm' then b.disarmed=true
    elseif kind=='dead' then b.dead=true
    elseif kind=='disabled' then b.disabled=true
    elseif kind=='attack-action' then b.action=4
    elseif kind=='idle' then b.action=1
    elseif kind=='windup' then b.attacking=true
    elseif kind=='pending-shot' then
        s.near.hp=30
        check(j.IssueLaningAttack(b,s.near),'the original Issue must establish a real pending shot')
    elseif kind=='existing-task' then b.ohaNativeSideLaneTask={kind='stage'}
    elseif kind=='defense-duty' then s.defenseDuty={}
    elseif kind=='other-duty' then s.otherDuty={}
    elseif kind=='recovering' then j.Customize.TestSideRecoveryTransit=true;s.recovering=true
    elseif kind=='pressure' then s.pressure=true
    elseif kind=='yield' then s.yieldPoint=e.Vector(-100,0)
    elseif kind=='low-health' then b.hp=400
    elseif kind=='no-screen' then s.allied={}
    elseif kind=='danger' then s.harm=73
    elseif kind=='control' then s.control=true
    elseif kind=='unknown-risk' then s.heroMissing=true
    elseif kind=='unknown-projectile' then j.GetCreepAttackProjectileWillRealDamage=function()return nil end
    elseif kind=='unseen-id' then s.recentIDs={99}
    elseif kind=='unknown-height' then e.GetHeightLevel=function()return nil end
    elseif kind=='blocked' then s.blockedAt=function()return true end
    elseif kind=='hidden-target' then s.near.hidden=true;s.near.GetLocation=function()error('hidden target geometry read')end
    elseif kind=='dead-target' then s.near.invalid=true
    elseif kind=='other-team-target' then s.near.team=2
    elseif kind=='too-far' then s.near.loc=e.Vector(1100,0)
    elseif kind=='no-resource' then s.creeps={}
    elseif kind=='missing-decision' then j.QualifyLaneCreepApproach=function()end
    elseif kind=='stale-decision' or kind=='different-target' or kind=='different-point' then
        local real=j.QualifyLaneCreepApproach
        j.QualifyLaneCreepApproach=function(...)
            local d=real(...)
            if kind=='stale-decision' then d.clock=s.now-.1
            elseif kind=='different-target' then d.target=s.other
            else d.point=e.Vector(1,0) end
            return d
        end
    elseif kind=='unknown-effects' then
        j.Customize.TestSideLaneOngoingEffects=true
        j.GetLaneOngoingEffectCoverage=function()return {kind='ownership-unknown'}end
        j.AllowsLaneResourceEffectAdmission=function()return true end
    elseif kind=='before-40' then s.now=39.9
    elseif kind=='after-ten' then s.now=600
    elseif kind=='switch-off' then j.Customize.NativeSideLaneTaskHandoff=false
    elseif kind=='model-off' then j.Customize.TestSideLaneCreepApproach=false
    elseif kind=='mid' then s.lane=2
    elseif kind=='other-role' then s.core=false
    elseif kind=='other-mode' then b.mode=7 end
    local before=#s.orders
    check(not s.handoff.NativeLaneReentry(b),'all original duties and full risk observations remain necessary: '..kind)
    check(#s.orders==before,'rejected re-entry cannot clear, replace or issue: '..kind)
end
do
    local s=setup();s.bot.mode=13;s.defenseScope=false
    check(not s.handoff.NativeLaneReentry(s.bot),'ordinary defense must independently permit relinquishing its task')
    s=setup();s.harm=73;s.bot.mode=13
    local laneBid,yields=s.laneBid(),s.defenseYield(s.bot,s.lane,'bid')
    check(laneBid==0 and not yields,
        'the same unsafe wave keeps both native re-entry and ordinary defense handoff closed: lane='
        ..tostring(laneBid)..' defense='..tostring(yields))
    s=setup();check(s.laneBid()==.74,'the first observation is locally safe')
    s.control=true
    check(s.laneBid()==0,'a bid does not retain a certificate after actual control availability changes')
    s=setup();local foes=s.unit(7,500,300);s.enemies={foes};s.recentIDs={7}
    check(s.laneBid()==.74,'a visible modeled opponent is not a blanket ban on re-entry')
    check(s.calls.threat>0 and s.projectileQueries>0,'the full model observes real hero and projectile budgets')
    local at=s.bot:GetLocation()
    check(not s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.near,at,nil,s.enemies,'lane-last-hit').allow,
        'ordinary last-hit callers still cannot bypass the Retreat mode guard')
    check(#s.orders==0,'all complete qualification and mode consumers remain read-only')
end
do
    local s=setup();s.j.Customize.TraceEngineDispatch=true
    check(s.handoff.NativeLaneReentry(s.bot,nil,nil,'lane-bid'),'the real trace observes an allowed opportunity')
    local text=table.concat(s.rows,'\n')
    check(text:find('resource='..tostring(s.near),1,true) and text:find('point=100.0,0.0',1,true),
        'the actual candidate identity and observed point can be associated with its native result')
    s.control=true
    check(not s.handoff.NativeLaneReentry(s.bot,nil,nil,'lane-bid'),'a prior allow diagnostic never authorizes new unsafe work')
    text=table.concat(s.rows,'\n')
    check(text:find('allow=false',1,true),'changed rejection must remain visible inside the same trace interval')
    check(#s.orders==0,'diagnostics are not a second action owner')
end
print('PASS: '..checks..' native side re-entry and shared Lane/Defend checks')
