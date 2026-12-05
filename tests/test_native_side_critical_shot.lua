-- Real resource prediction/qualification, then the actual selected Roam and
-- Lane consumers. Risk budgets are fixtures, never invented replay evidence.
local function read(path)
    local f=assert(io.open(path,'rb'));local text=f:read('*a'):gsub('\r\n','\n');f:close();return text
end
local function section(text,first,last)
    local a=assert(text:find(first,1,true),first)
    return text:sub(a,assert(text:find(last,a+#first,true),last)-1)
end
local function prefix(path,result)
    local text=read(path)
    return assert(loadstring(text:sub(1,assert(text:find('\ndo\n',1,true))-1)..'\nreturn '..result))()
end
local checks=0
local function check(v,why)checks=checks+1;assert(v,why)end
local function yes()return true end
local function no()return false end
local Resource=dofile('bots/FunLib/native_side_resource.lua')
local scene,attack,picker=prefix('tests/test_lane_tower_local_last_hit.lua','scene,attack,picker')
local denyPicker=section(read('bots/FunLib/jmz_func.lua'),'function J.GetLaningDenyTarget(',
    '-- A non-urgent melee deny')
local function realScene()
    local s=scene();local b,j=s.bot,s.j
    s.core=true;b.range=150;b.ohaNativeSideLaneHandoff=true
    j.Customize.NativeSideLaneTaskHandoff=true
    j.GetScreenedSideWaveSetup=function()end
    j.GetLaningResourceStep=function()end
    j.IsKeyWordUnit=function(word,u)return u:GetUnitName():find(word,1,true)~=nil end
    b.GetBoundingRadius=function()return 24 end
    s.near.GetBoundingRadius=function()return 16 end
    s.near.loc=s.env.Vector(-188,0);s.creeps={s.near}
    local enemy=s.unit(7,-220,100)
    s.enemies={enemy};s.enemy=enemy
    s.engine={BOT_ACTION_TYPE_IDLE=1,DotaTime=s.env.DotaTime}
    return s
end
local function proposal(s,audit)
    return Resource.Plan(s.j,s.engine,s.bot,s.lane,s.enemies,nil,nil,audit)
end

do
    local s=realScene()
    local audit={}
    local shot,work=proposal(s,audit)
    check(shot and shot.kind=='shot' and shot.target==s.near and work,
        'a qualified idle contested last hit must have an executable shot owner: '..tostring(audit.shot)..' '..tostring(audit.lastHit))
    check(#s.orders==0 and not s.bot.ohaNativeSideLaneTask,'the real prediction and full safety bid are read-only')
    local d=s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.near,s.bot:GetLocation(),nil,s.enemies,'lane-last-hit')
    check(d.allow and d.kind=='in-range' and d.clock==s.now,'the complete model accepts real physical contact')
end
for _,kind in ipairs({'no-enemy','hidden-enemy','disabled-enemy','disarmed-enemy','illusion-enemy',
    'rooted-away','late-enemy','unknown-eta','move','attack','windup','out-of-range','hidden-creep',
    'not-lethal','dies-first','recovery','danger','unknown-risk','unknown-effects','low-health',
    'queue','cast','channel','tp','disabled-switch','approach-switch','support','mid','after-ten','before-horn'}) do
    local s=realScene();local b,j=s.bot,s.j
    if kind=='no-enemy' then s.enemies={}
    elseif kind=='hidden-enemy' then
        s.enemy.hidden=true;s.enemy.GetLocation=function()error('hidden enemy geometry read')end
    elseif kind=='disabled-enemy' then s.enemy.disabled=true
    elseif kind=='disarmed-enemy' then s.enemy.disarmed=true
    elseif kind=='illusion-enemy' then s.enemy.IsIllusion=yes
    elseif kind=='rooted-away' then s.enemy.rooted=true;s.enemy.loc=s.env.Vector(-600,0)
    elseif kind=='late-enemy' or kind=='unknown-eta' then
        local timing=j.GetAttackProDelayTime
        j.GetAttackProDelayTime=function(actor,...)
            local args={...}
            if actor==s.enemy then if kind=='late-enemy' then return 20 end;return nil end
            return timing(actor,unpack(args))
        end
    elseif kind=='move' then b.action=2
    elseif kind=='attack' then b.action=4
    elseif kind=='windup' then b.attacking=true;b.target=s.near
    elseif kind=='out-of-range' then s.near.loc=s.env.Vector(-210,0)
    elseif kind=='hidden-creep' then s.near.hidden=true
    elseif kind=='not-lethal' then s.near.hp=260
    elseif kind=='dies-first' then s.incoming=72
    elseif kind=='recovery' then s.wait=.6
    elseif kind=='danger' then s.harm=600
    elseif kind=='unknown-risk' then s.heroMissing=true
    elseif kind=='unknown-effects' then b.mods.modifier_warlock_fatal_bonds=true
    elseif kind=='low-health' then b.hp=500
    elseif kind=='queue' then s.queued=1
    elseif kind=='cast' then b.casting=true
    elseif kind=='channel' then b.channeling=true
    elseif kind=='tp' then b.mods.modifier_teleporting=true
    elseif kind=='disabled-switch' then j.Customize.NativeSideLaneTaskHandoff=false
    elseif kind=='approach-switch' then j.Customize.TestSideLaneCreepApproach=false
    elseif kind=='support' then s.core=false
    elseif kind=='mid' then s.lane=2
    elseif kind=='after-ten' then s.now=600
    elseif kind=='before-horn' then s.now=-1 end
    local shot=proposal(s)
    local ordinaryIdle=kind=='no-enemy' or kind=='hidden-enemy' or kind=='disabled-enemy'
        or kind=='disarmed-enemy' or kind=='illusion-enemy' or kind=='rooted-away'
        or kind=='late-enemy' or kind=='unknown-eta'
    if ordinaryIdle then
        -- Contest is no longer the only reason an idle core needs a last-hit
        -- executor. Hidden/unusable opponents still cannot bypass real safety.
        local decision=j.QualifyLaneCreepApproach(b,s.lane,s.near,b:GetLocation(),nil,s.enemies,'lane-last-hit')
        check((shot~=nil)==(decision.allow==true and decision.kind=='in-range'),
            'ordinary idle work must use the unchanged complete qualification: '..kind)
        check(not shot or shot.purpose=='native-idle-last-hit' and shot.urgentResource==false,
            'ordinary collection preserves its own scope and distinct contest urgency: '..kind)
    else
        check(not shot or shot.kind~='shot','the real model/picker must not grant a critical shot for '..kind)
    end
    check(#s.orders==0,'rejected resource observations stay read-only: '..kind)
end
do
    local s=realScene()
    setfenv(assert(loadstring(attack..'\n'..picker..'\n'..denyPicker)),s.env)()
    s.creeps={};s.allied={s.near};s.near.team=2;s.near.hp=30
    s.near.name='npc_dota_creep_goodguys_ranged'
    local shot=proposal(s)
    check(shot and shot.kind=='shot' and shot.purpose=='contested-deny',
        'the actual urgent ranged-deny picker passes the complete safety model')
    s.near.name='npc_dota_creep_goodguys_melee'
    local ordinary,work=proposal(s)
    check(not ordinary and work,'an actual nonurgent melee deny stays with native Lane')
    s.creeps={s.other};s.other.loc=s.env.Vector(-180,0);s.other.hp=30
    s.other.GetBoundingRadius=function()return 16 end
    s.near.name='npc_dota_creep_goodguys_ranged'
    shot=proposal(s)
    check(shot and shot.target==s.other and shot.purpose=='contested-last-hit',
        'the actual own last-hit picker wins over an available valuable deny')
end

-- Reuse the existing real handoff/Roam/action-owner fixture, with the original
-- IssueLaningAttack receipt implementation rather than a fabricated task.
local fixture,selectRoam=prefix('tests/test_native_side_lane_handoff.lua','fixture,selectRoam')
local issue=section(read('bots/FunLib/jmz_func.lua'),'function J.IssueLaningAttack(', 'function J.HoldLaningAttack(')
local function dispatchScene()
    local s=fixture();local b,j,e=s.bot,s.env.J,s.env
    s.now,s.action=180,1
    b.IsDisarmed=no
    e.GameTime=e.DotaTime
    j.Customize.NativeSideLaneTaskHandoff=true;j.Customize.TestSideLaneCreepApproach=true
    b.CanBeSeen=yes;b.GetBoundingRadius=function()return 24 end
    j.IsCore=yes;j.UsesSideLaneCreepApproach=function(_,lane)return lane==1 or lane==3 end
    j.CanBeAttacked=function(u)return u.attackable~=false end
    s.enemy.CanBeSeen=function()return not s.hiddenEnemy end
    s.enemy.IsIllusion,s.enemy.IsDisarmed,s.enemy.IsRooted=no,no,no
    local creep={IsCreep=yes,CanBeSeen=function()return not s.hiddenCreep end,
        GetLocation=function()return 180 end,GetBoundingRadius=function()return 16 end,
        GetTeam=function()return s.team==3 and 2 or 3 end}
    s.creep=creep
    b.GetNearbyLaneCreeps=function(_,_,enemy)return enemy and (s.deny and {} or {creep}) or (s.deny and {creep} or {})end
    j.GetLaningLastHitTarget=function()
        if s.hold then return nil,false,true end
        if not s.deny then return creep,false end
    end
    j.GetLaningDenyTarget=function()if s.deny then return creep,false,s.denyUrgent end end
    j.QualifyLaneCreepApproach=function(_,_,target,point,_,_,purpose)
        check(target==creep and purpose=='lane-last-hit','the final qualifier uses the literal current shot target')
        return {allow=s.safe,kind='in-range',target=target,point=point,clock=s.now}
    end
    setfenv(assert(loadstring(issue)),e)()
    return s
end
for _,side in ipairs({1,3})do for _,team in ipairs({2,3})do
    local s=dispatchScene();s.assigned,s.team=side,team
    local owns,reason=s.handoff.OwnsLaneWork(s.bot)
    check(not owns and reason=='qualified-lua-work' and #s.commands==0,
        'only the actual complete critical-shot planner may displace idle native work')
    selectRoam(s)
    local task=assert(s.bot.ohaNativeSideLaneTask)
    check(task.kind=='shot' and #s.commands==1 and s.commands[1][1]=='attack',
        'the selected existing Roam executor submits one real last-hit command')
    check(task.order==s.owner.Current(s.bot) and task.order==s.bot.ohaLaningAttackOrder
        and task.attackAt==s.last and task.expires==s.bot.ohaLaningAttackUntil,
        'the task holds only the original receipt and original Issue release deadline')
    check(s.handoff.OwnsShot(s.bot) and s.handoff.ProtectsWindup(s.bot)
        and s.env.J.HasPendingLaningLastHit(s.bot),'a newly accepted first-frame shot is protected before animation')
    local expires=task.expires
    s.now=s.now+.05;selectRoam(s)
    check(#s.commands==1 and s.bot.ohaNativeSideLaneTask==task and task.expires==expires,
        'repeated callbacks never renew or repeat the pending shot')
    s.windup=true;s.now=s.now+.05;selectRoam(s)
    check(#s.commands==1 and s.bot.ohaNativeSideLaneTask==task,'the real swing retains its selected owner')
    s.last=s.now;s.windup=false;s.handoff.Think(s.bot)
    check(s.bot.ohaNativeSideLaneTask==nil and #s.commands==1,'actual attack release ends ownership without cancelling the shot')
    s.action=1;s.hiddenEnemy=true
    s.env.J.GetLaningLastHitTarget=function()return nil,false,true end
    check(s.handoff.OwnsLaneWork(s.bot),'normal native work resumes after the critical shot')
end end
do
    local s=dispatchScene();s.deny=true;s.denyUrgent=true
    selectRoam(s)
    check(s.bot.ohaNativeSideLaneTask.purpose=='contested-deny' and s.commands[1][2]==s.creep,
        'an urgent original deny uses the same single shot executor')
    s=dispatchScene();s.deny=true
    check(not s.handoff.HasReadyShot(s.bot) and s.handoff.OwnsLaneWork(s.bot),
        'a nonurgent deny remains native work')
    s=dispatchScene();s.deny=true;s.denyUrgent=true;s.hold=true
    check(not s.handoff.HasReadyShot(s.bot),'a native own-last-hit reservation prevents a Lua deny takeover')
end
for _,kind in ipairs({'move','attack','native-windup','queue','cast','tp','root','pressure','defense',
    'recovery-transit','rune','unsafe','unknown-safety','missing-receipt'})do
    local s=dispatchScene();local b,j=s.bot,s.env.J
    if kind=='move' then s.action=2
    elseif kind=='attack' then s.action=3
    elseif kind=='native-windup' then s.windup=true;s.target=s.creep
    elseif kind=='queue' then s.queued=1
    elseif kind=='cast' then s.channel=true
    elseif kind=='tp' then s.teleport=true
    elseif kind=='root' then s.rooted=true
    elseif kind=='pressure' then s.pressure=true
    elseif kind=='defense' then s.defense={}
    elseif kind=='recovery-transit' then
        j.Customize.TestSideRecoveryTransit=true;j.KeepSideRecoveryTransit=yes
    elseif kind=='rune' then s.now=3;s.rune={}
    elseif kind=='unsafe' then s.safe=false
    elseif kind=='unknown-safety' then s.hiddenEnemy=true;s.safe=false
    elseif kind=='missing-receipt' then j.IssueOwnedAction=function()end end
    local desire=s.handoff.Desire(b)
    check(#s.commands==0 and not b.ohaNativeSideLaneTask,'bid must not submit or lease: '..kind)
    s.mode=6;s.handoff.Think(b)
    check(#s.commands==0 and not b.ohaNativeSideLaneTask,'priority/refused receipts prevent any shot: '..kind)
    if kind=='missing-receipt' then check(desire==.82 and not b.ohaLaningAttackOrder,'failed Issue has no pending ownership')end
end
do
    local s=dispatchScene();check(s.handoff.Desire(s.bot)==.82,'a fresh safe shot is offered')
    s.safe=false;s.mode=6;s.handoff.Think(s.bot)
    check(#s.commands==0 and not s.bot.ohaNativeSideLaneTask,'selected Think must reject safety changed after the bid')
end
for _,kind in ipairs({'newer-order','native-new-target','deadline','necessary-windup','lethal-threat'})do
    local s=dispatchScene();selectRoam(s);local task=s.bot.ohaNativeSideLaneTask
    if kind=='newer-order' then s.env.J.IssueOwnedAction(s.bot,'new-duty','Action_MoveToLocation',-500)
    elseif kind=='native-new-target' then s.target={IsCreep=yes,CanBeSeen=yes}
    elseif kind=='deadline' then s.now=task.expires+.01
    elseif kind=='necessary-windup' then s.now=task.expires+.01;s.windup=true
    elseif kind=='lethal-threat' then s.harm=1000;s.pressure=true end
    local count=#s.commands
    s.handoff.Think(s.bot)
    check(not s.bot.ohaNativeSideLaneTask,'a shot task cannot survive its release boundary: '..kind)
    if kind=='deadline' or kind=='lethal-threat' then
        check(#s.commands==count+1 and s.commands[#s.commands][1]=='clear','only its own unsafe or expired attack is cancelled')
    else check(#s.commands==count,'newer work and necessary actual windups are never cleared')end
end

-- Reuse the established public-engine Defend fixture around this shot scene;
-- its production scope and reciprocal Defend callbacks remain unmodified.
local defenseFixture=setfenv(assert(loadstring(section(read('tests/test_native_side_lane_handoff.lua'),
    'local function ordinaryDefenseFixture(side)', '\nfor _,side in ipairs({1,3}) do')..'\nreturn ordinaryDefenseFixture')),
    setmetatable({ordinarySetupFixture=function(side,now)
        local s=dispatchScene();s.assigned,s.now=side,now;return s
    end,read=read,section=section,no=no,none=function()end,empty=function()return {}end,
    distance=function(a,b)return math.abs(a-b)end},{__index=_G}))()
for _,side in ipairs({1,3})do for _,rearming in ipairs({false,true})do
    local s=defenseFixture(side)
    if rearming then s.bot.ohaNativeSideLaneRearmAt=s.now+1 end
    check(s.handoff.OrdinaryDefenseWorkReady(s.bot,side) and s.handoff.Desire(s.bot)==.82
        and #s.commands==0,'ordinary Defend must see the same executable shot even during optional rearm')
    s.mode=6;s.handoff.Think(s.bot)
    local task=assert(s.bot.ohaNativeSideLaneTask)
    check(task.kind=='shot' and s.handoff.OrdinaryDefenseWorkReady(s.bot,side),
        'ordinary Defend cannot reclaim an accepted unreleased shot')
    s.defense={}
    check(not s.handoff.OrdinaryDefenseWorkReady(s.bot,side),'a committed defense duty still takes priority')
end end

-- The real native Lane callback must yield both before Issue and throughout
-- the selected Lua swing. A stronger native windup bid would undo ownership.
local laneFixture=prefix('tests/test_7_42_laning_decisions.lua','fixture')
do
    local st,ev,target,enemy,b=laneFixture(true,false,false,'handoff')
    local j=ev.J;local mode,action=1,1
    st.time,st.creepHP,st.enemies=420,30,{enemy};target.x=180
    target.GetLocation=function(u)return u.x end;target.CanBeSeen=yes
    target.GetBoundingRadius=function()return 16 end
    b.GetActiveMode=function()return mode end;b.GetCurrentActionType=function()return action end
    b.GetAttackRange=function()return 150 end;b.GetBoundingRadius=function()return 24 end
    b.CanBeSeen=yes
    b.GetAttackPoint=function()return .3 end
    b.GetNearbyHeroes=function()return {}end
    j.GetNearbyHeroes=function()return {enemy}end
    j.GetDefenseTeleportDuty=function()end;j.GetSideLaneYieldPoint=function()end
    j.IsLaningUnderPressure=no;j.UsesSideLaneCreepApproach=yes
    j.Customize.TestSideLaneCreepApproach=true
    j.QualifyLaneCreepApproach=function(_,_,u,p)
        return {allow=true,kind='in-range',target=u,point=p,clock=st.time}
    end
    enemy.CanBeSeen,enemy.IsIllusion,enemy.IsDisarmed,enemy.IsRooted=yes,no,no,no
    st.enemyEta,st.enemyRelease=.3,.18
    local handoff=ev.require('bots/FunLib/native_side_lane_handoff')
    local hit,approach=j.GetLaningLastHitTarget(b,{target},nil,j.GetLaningAttackDamage(b),{enemy})
    check(hit==target and not approach,
        'the actual Lane fixture has an immediate physical-contact last hit')
    check(ev.GetDesire()==0 and handoff.Desire(b)==.82 and #st.orders==0,
        'the actual Lane callback yields idle native work only to an executable critical shot')
    mode=6;handoff.Think(b)
    local task=assert(b.ohaNativeSideLaneTask)
    check(#st.orders==1 and task.kind=='shot','the actual producer and selected handoff submit the one real shot')
    action=4;st.attackTarget=target;st.attacking=true
    check(handoff.ProtectsWindup(b) and ev.GetDesire()==0 and handoff.Desire(b)==.82,
        'Lane cannot outbid its own selected Lua shot by treating it as a native windup')
    handoff.Think(b)
    check(#st.orders==1 and b.ohaNativeSideLaneTask==task,'actual Lane/shot arbitration preserves the same order')
    st.previousShot=st.time;st.attacking=false;action=1;st.enemies={};st.creepHP=300
    j.GetNearbyHeroes=function()return {}end
    handoff.Think(b)
    check(b.ohaNativeSideLaneTask==nil and ev.GetDesire()==.74 and #st.orders==1,
        'after actual release the normal native work bid is restored without cancelling')
end
local function runeConsumer(s)
    local b,j=s.bot,s.env.J
    b.IsBot=yes;b.GetLevel=function()return 10 end;b.FindItemSlot=function()return -1 end
    b.GetActiveModeDesire=function()return .82 end
    b.IsChanneling=no
    b.GetPlayerID=function()return 0 end
    s.creep.GetHealth=function()return 30 end
    s.creep.GetUnitName=function()return 'npc_dota_creep_badguys_melee'end
    s.creep.GetActualIncomingDamage=function(_,damage)return damage end
    j.GetHP=function()return .9 end;j.GetMP=function()return 1 end;j.GetPosition=function()return 1 end
    j.IsMeepoClone,j.IsInTeamFight,j.IsDoingTormentor,j.IsDoingRoshan,j.IsDefending=no,no,no,no,no
    j.IsRealInvisible=no;j.CanLeaveLane=yes
    j.Utils.IsTeamPushingSecondTierOrHighGround=no
    j.Utils.CountEnemyHeroesNear=function()return 0 end
    local valid=j.IsValidHero;j.IsValidHero=function(u)return u==b or valid(u)end
    setfenv(assert(loadstring(section(read('bots/FunLib/jmz_func.lua'),
        'local function LaneAttackDamage(', 'function J.IssueLaningAttack('))),s.env)()
    local e=setmetatable({GetTeam=function()return 2 end,
        GetTeamPlayers=function()return {1}end,GetTeamMember=function(i)if i==1 then return b end end,
        GetAncient=function()end,Vector=function(x)return x+7200 end,
        RemapValClamped=function(n,lo,hi,a,z)return a+(z-a)*math.max(0,math.min(1,(n-lo)/(hi-lo)))end,
        Clamp=function(n,lo,hi)return math.max(lo,math.min(hi,n))end,
        RUNE_BOUNTY_1=0,RUNE_BOUNTY_2=1,RUNE_POWERUP_1=2,RUNE_POWERUP_2=3,
        RUNE_STATUS_MISSING=0,RUNE_STATUS_AVAILABLE=1,RUNE_STATUS_UNKNOWN=2,
        GetRuneStatus=function()return 0 end,GetRuneType=function()return 0 end,
        GetRuneSpawnLocation=function(id)return ({[0]=-900,[1]=600,[2]=-5000,[3]=5000})[id]end,
        TEAM_DIRE=3,BOT_MODE_DESIRE_ABSOLUTE=1}, {__index=s.env})
    local previous=e.require
    e.require=function(path)
        if path=='bots/Customize/general' then return j.Customize end
        if path=='bots/FunLib/bounty_pickup' then return dofile('bots/FunLib/bounty_pickup.lua')end
        return previous(path)
    end
    e.runeLogic=setfenv(assert(loadstring(read('bots/mode_rune_generic.lua')..'\nreturn X')),e)()
    return e
end

do
    local s=dispatchScene();s.now=421;selectRoam(s)
    local task=assert(s.bot.ohaNativeSideLaneTask);local order=task.order
    local rune=runeConsumer(s)
    check(rune.GetDesire()==0 and #s.commands==1 and s.owner.Current(s.bot)==order,
        'a selected unreleased side-lane shot must not be outbid by optional Wisdom collection')
    check(rune.runeLogic.GetWisdomAlly(-748.152344)==nil,'a protected collector must not reserve Wisdom from another ally')
    s.now=s.now+.16;s.target=nil
    check(s.env.J.HasPendingLaningLastHit(s.bot) and s.handoff.OwnsShot(s.bot),
        'generic lane protection must retain the accepted unreleased native task after the no-target grace')
    check(rune.GetDesire()==0 and s.bot.ohaNativeSideLaneTask==task,
        'Rune and generic consumers share the actual native task release protection')
    s.last=s.now;s.action=1
    check(rune.GetDesire()>=.9 and #s.commands==1,'actual release restores ordinary Wisdom bidding without a stale-target block')
    s.handoff.Think(s.bot)
    s.mode=7;rune.Think()
    check(#s.commands==2 and s.commands[2][1]=='move','the original Wisdom consumer still dispatches normally after release')
end
do
    local s=dispatchScene();selectRoam(s)
    local j=s.env.J;local task=assert(s.bot.ohaNativeSideLaneTask)
    s.now=s.now+.16;s.target=nil
    setfenv(assert(loadstring(section(read('bots/FunLib/jmz_func.lua'),
        'function J.CanSpendLaneTradeTime(', '-- Use visible, usable inventory only.'))),s.env)()
    j.GetLaningLastHitTarget=function()error('an accepted necessary shot must stop optional trade before selecting a new creep')end
    local count=#s.commands
    check(not j.CanSpendLaneTradeTime(s.bot,nil,{s.enemy},.4),
        'actual trade-time qualification cannot offer an optional spell while the same shot is unreleased')
    check(#s.commands==count and s.owner.Current(s.bot)==task.order,'the shared pending query neither issues nor changes ownership')
end
for _,kind in ipairs({'released','expired','newer-order','other-target','hidden','other-lane'})do
    local s=dispatchScene();selectRoam(s)
    local b,j=s.bot,s.env.J;local task=assert(b.ohaNativeSideLaneTask)
    s.now=s.now+.16;s.target=nil
    if kind=='released' then s.last=s.now
    elseif kind=='expired' then s.now=task.expires+.01
    elseif kind=='newer-order' then j.IssueOwnedAction(b,'urgent-work','Action_MoveToLocation',-400)
    elseif kind=='other-target' then s.target=s.enemy
    elseif kind=='hidden' then s.hiddenCreep=true
    elseif kind=='other-lane' then s.assigned=1 end
    local before=#s.commands
    check(not j.HasPendingLaningLastHit(b),'a stale native shot must not block ordinary work: '..kind)
    check(#s.commands==before,'pending release is observation only: '..kind)
end
do
    local s=dispatchScene();local j=s.env.J
    j.IssueLaningAttack(s.bot,s.creep,true)
    check(j.HasPendingLaningLastHit(s.bot),'ordinary accepted Lua shots keep their existing protection without a native task')
    s.now=s.now+.16;s.target=nil
    check(not j.HasPendingLaningLastHit(s.bot),'an ordinary untracked shot still uses its original no-target grace')
end
do
    local s=dispatchScene();selectRoam(s)
    local b,j=s.bot,s.env.J;local previous=b.ohaNativeSideLaneTask
    s.now=s.now+.16
    j.IssueLaningAttack(b,s.creep,true)
    check(b.ohaLaningAttackOrder~=previous.order and j.HasPendingLaningLastHit(b),
        'stale task metadata cannot hide a newer ordinary accepted lane shot')
    b.ohaLaningAttackOrder=nil
    check(not j.HasPendingLaningLastHit(b),'metadata without an accepted order cannot create pending work')
end

do
    local s=dispatchScene();s.now=421
    local rune=runeConsumer(s)
    check(rune.GetDesire()>=.9,'a normal available Wisdom collector retains its original opportunity')
    selectRoam(s)
    local task=assert(s.bot.ohaNativeSideLaneTask);s.now=s.now+.16;s.target=nil;s.mode=7
    rune.Think()
    check(#s.commands==1 and s.owner.Current(s.bot)==task.order,
        'a necessary shot created after the Rune bid survives its real final Think without Move or Clear')
end
do
    local s=dispatchScene();s.now=421;s.mode=1;s.windup=true;s.target=s.creep
    local rune=runeConsumer(s)
    check(rune.GetDesire()==0 and #s.commands==0,'a necessary actual native creep swing also keeps Rune from taking over')
    s.windup=false
    check(rune.GetDesire()>=.9,'an idle native core may still take the same normally eligible Wisdom trip')
end
do
    local s=dispatchScene();s.now=421
    local rune=runeConsumer(s)
    check(rune.GetDesire()>=.9,'the original Wisdom move can start before later lane work')
    s.mode=7;rune.Think()
    check(#s.commands==1 and s.commands[1][1]=='move','the real old Rune order is present for cleanup')
    s.mode,s.action,s.target=1,1,nil;selectRoam(s)
    local task=assert(s.bot.ohaNativeSideLaneTask);local count=#s.commands
    rune.OnEnd()
    check(s.owner.Current(s.bot)==task.order and #s.commands==count,
        'actual Rune OnEnd cannot clear the newer accepted lane shot through its obsolete move identity')
end
local function contactMoveScene(kind,baseScene)
    local s=baseScene or dispatchScene();local j=s.env.J
    kind=kind or 'stage'
    if kind=='rejoin' then s.rejoin=1000 end
    s.resourceX,s.resourcePoint=395,265
    s.creep.GetLocation=function()return s.resourceX end
    s.creep.GetTeam=function()return s.deny and 2 or 3 end
    j.GetLaningLastHitTarget=function()
        if s.hold then return nil,false,true end
        if s.deny then return end
        if math.abs(s.pos-s.resourceX)>190 then return s.creep,true,false,true,s.resourcePoint end
        return s.creep,false
    end
    selectRoam(s)
    check(s.bot.ohaNativeSideLaneTask.kind==kind and #s.commands==1,
        'the contact fixture owns a real qualified resource Move before the shot opens')
    s.pos,s.now=215,s.now+.1
    return s
end
do
    local s=contactMoveScene();local previous=s.bot.ohaNativeSideLaneTask
    selectRoam(s)
    local shot=s.bot.ohaNativeSideLaneTask
    check(shot and shot.kind=='shot' and #s.commands==2 and s.commands[2][1]=='attack',
        'qualified contact must transfer the owned move directly to one shot before native handback')
    check(shot.order~=previous.order and shot.order==s.bot.ohaLaningAttackOrder
        and shot.expires==s.bot.ohaLaningAttackUntil,'the transition holds the real new shot receipt and original Issue deadline')
    s.now=s.now+.05;selectRoam(s)
    check(#s.commands==2 and s.bot.ohaNativeSideLaneTask==shot,'a completed Move cannot renew or repeat its successor shot')
end
for _,kind in ipairs({'rejoin','arrived','direct'})do
    local s=contactMoveScene(kind=='rejoin' and 'rejoin' or 'stage')
    if kind=='arrived' then s.pos=s.resourcePoint
    elseif kind=='direct' then
        local previous=s.bot.ohaNativeSideLaneTask
        previous.order=s.env.J.IssueOwnedAction(s.bot,'native-side-stage','Action_MoveDirectly',s.resourcePoint)
        s.action=5
    end
    local count=#s.commands;selectRoam(s)
    check(s.bot.ohaNativeSideLaneTask and s.bot.ohaNativeSideLaneTask.kind=='shot'
        and #s.commands==count+1 and s.commands[#s.commands][1]=='attack',
        'the same completed resource owner must cover '..kind)
end
do
    local s=contactMoveScene();s.deny,s.denyUrgent=true,true
    selectRoam(s)
    check(s.bot.ohaNativeSideLaneTask and s.bot.ohaNativeSideLaneTask.kind=='shot'
        and s.bot.ohaNativeSideLaneTask.purpose=='contested-deny' and #s.commands==2,
        'an original urgent deny may be the real immediate successor to an owned resource Move')
end
do
    local s=contactMoveScene();s.pos=s.resourcePoint;s.pressure=true
    s.handoff.Think(s.bot)
    for i=2,#s.commands do check(s.commands[i][1]~='attack',
        'an arrived resource point must not bypass the existing pressure veto')end
end
do
    local s=contactMoveScene();local previous=s.creep
    local other=setmetatable({gone=false},{__index=previous})
    previous.gone=true
    s.env.J.IsValid=function(u)return u~=nil and not u.gone end
    s.env.J.GetLaningLastHitTarget=function()return other,false end
    s.env.J.QualifyLaneCreepApproach=function(_,_,u,p)
        check(u==other,'a gone old target cannot grant a cached resource permission')
        return {allow=true,kind='in-range',target=u,point=p,clock=s.now}
    end
    selectRoam(s)
    check(s.bot.ohaNativeSideLaneTask and s.bot.ohaNativeSideLaneTask.kind=='shot'
        and s.bot.ohaNativeSideLaneTask.target==other and #s.commands==2,
        'a disappeared old resource can hand over only to the new freshly qualified actual target')
end
do
    local s=contactMoveScene();s.hiddenEnemy=true;s.env.J.GetNearbyHeroes=function()return {}end
    selectRoam(s)
    check(s.bot.ohaNativeSideLaneTask and s.bot.ohaNativeSideLaneTask.kind=='shot'
        and s.bot.ohaNativeSideLaneTask.purpose=='resource-contact-last-hit' and #s.commands==2,
        'the same owned approach collects a fully qualified ordinary tail without an enemy contest')
end
for _,kind in ipairs({'unsafe','reserved','queue','cast','tp','native-windup','deadline','newer-order','switch-off'})do
    local s=contactMoveScene();local j=s.env.J
    if kind=='unsafe' then s.safe=false
    elseif kind=='reserved' then s.hold=true
    elseif kind=='queue' then s.queued=1
    elseif kind=='cast' then s.channel=true
    elseif kind=='tp' then s.teleport=true
    elseif kind=='native-windup' then s.windup=true;s.target=s.creep;s.action=3
    elseif kind=='deadline' then s.now=s.bot.ohaNativeSideLaneTask.expires+.01
    elseif kind=='newer-order' then j.IssueOwnedAction(s.bot,'new-duty','Action_MoveToLocation',-500)
    elseif kind=='switch-off' then j.UsesSideLaneCreepApproach=no end
    local before=#s.commands
    s.handoff.Think(s.bot)
    for i=before+1,#s.commands do check(s.commands[i][1]~='attack','no completion shot for '..kind)end
    if kind=='queue' or kind=='cast' or kind=='tp' or kind=='native-windup' or kind=='newer-order' then
        check(#s.commands==before,'completion cleanup must preserve necessary/newer work: '..kind)
    end
end
do
    local s=contactMoveScene();s.env.J.IssueOwnedAction=function()end
    s.handoff.Think(s.bot)
    check(not s.bot.ohaNativeSideLaneTask and not s.bot.ohaLaningAttackOrder
        and #s.commands==2 and s.commands[2][1]=='clear',
        'a rejected transition releases only its old Move and never fabricates a shot task')
end
do
    local s=contactMoveScene();local issue=s.env.J.IssueOwnedAction
    s.env.J.IssueOwnedAction=function(actor,source,method,...)
        if method=='Action_AttackUnit' then issue(actor,'new-duty','Action_MoveToLocation',-600);return end
        return issue(actor,source,method,...)
    end
    s.handoff.Think(s.bot)
    check(not s.bot.ohaNativeSideLaneTask and #s.commands==2 and s.commands[2][1]=='move'
        and s.owner.Current(s.bot).source=='new-duty',
        'transition failure cannot clear work submitted after the old resource Move')
end
for _,side in ipairs({1,3})do
    local s=contactMoveScene('stage',defenseFixture(side))
    check(s.handoff.OrdinaryDefenseWorkReady(s.bot,side) and #s.commands==1,
        'ordinary defense sees the same actual shot successor before a resource Move is handed back')
    selectRoam(s)
    check(s.bot.ohaNativeSideLaneTask.kind=='shot' and s.handoff.OrdinaryDefenseWorkReady(s.bot,side)
        and #s.commands==2,'ordinary defense cannot reopen the completion gap around the new shot')
end
local function realMoveObservation(kind)
    local s=realScene();local b,j,e=s.bot,s.j,s.engine
    b.mode=6;e.BOT_MODE_ROAM=6;e.BOT_ACTION_TYPE_MOVE_TO=2;e.BOT_ACTION_TYPE_MOVE_TO_DIRECTLY=5
    local point=s.env.Vector(-100,0)
    local order=j.IssueOwnedAction(b,'native-side-'..kind,'Action_MoveToLocation',point)
    local task={kind=kind,lane=s.lane,point=point,target=kind=='stage' and s.near or nil,
        order=order,expires=s.now+100/b:GetCurrentMovementSpeed()+.8}
    b.ohaNativeSideLaneTask=task;s.task=task
    local _,_,_,_,_,_,observation=Resource.NativeWork(j,b,s.creeps,s.enemies,nil)
    s.observation=observation
    return s
end
for _,kind in ipairs({'stage','rejoin'})do
    local s=realMoveObservation(kind)
    local shot=Resource.ShotCandidate(s.j,s.engine,s.bot,s.lane,s.enemies,nil,s.observation,nil,s.task)
    check(shot and shot.kind=='shot' and #s.orders==1,
        'the actual picker and complete 2D qualifier accept the owned-move handoff in real Roam mode: '..kind)
end
for _,kind in ipairs({'unknown-risk','unsafe','unknown-effects','low-health','native-action','unowned',
    'other-mode','expired','wrong-method','wrong-actor','other-duty','receipt-mode'})do
    local s=realMoveObservation('stage')
    if kind=='unknown-risk' then s.heroMissing=true
    elseif kind=='unsafe' then s.harm=600
    elseif kind=='unknown-effects' then s.bot.mods.modifier_warlock_fatal_bonds=true
    elseif kind=='low-health' then s.bot.hp=500
    elseif kind=='native-action' then s.bot.action=4
    elseif kind=='unowned' then s.bot.ohaNativeSideLaneTask=nil
    elseif kind=='other-mode' then s.bot.mode=1
    elseif kind=='expired' then s.now=s.task.expires
    elseif kind=='wrong-method' then s.task.order.method='Action_AttackUnit'
    elseif kind=='wrong-actor' then s.task.order.actor={}
    elseif kind=='other-duty' then s.task.kind='yield'
    elseif kind=='receipt-mode' then s.task.order.mode=1 end
    local shot=Resource.ShotCandidate(s.j,s.engine,s.bot,s.lane,s.enemies,nil,s.observation,nil,s.task)
    check(not shot and #s.orders==1,'real owned-move qualification cannot borrow permission for '..kind)
end
local function nativeAwayScene()
    local s=realScene();local b,j,e=s.bot,s.j,s.env
    b.mode,b.action=1,2
    b.GetActiveMode=function()return b.mode end
    b.IsAlive=yes;b.GetCurrentMovementSpeed=function()return 300 end
    b.GetExtrapolatedLocation=function()return e.Vector(s.forward and -180 or 180,0)end
    s.engine.BOT_MODE_LANING=1;s.engine.BOT_ACTION_TYPE_MOVE_TO=2;s.engine.BOT_ACTION_TYPE_MOVE_TO_DIRECTLY=3
    s.engine.BOT_MODE_ROAM=e.BOT_MODE_ROAM or 3
    dofile('tests/helpers/action_owner.lua')(e,j)
    local text=read('bots/FunLib/jmz_func.lua');local a=assert(text:find('function J.IsMoving( bot )',1,true))
    local z=assert(text:find('\nfunction J.',a+30,true))
    e.GetUnitToLocationDistance=function(u,p)return j.GetLocationToLocationDistance(u:GetLocation(),p)end
    setfenv(assert(loadstring(text:sub(a,z-1))),e)()
    return s
end
do
    local s=nativeAwayScene()
    check(s.j.IsMoving(s.bot),'the fixture uses actual self-motion detection')
    local shot=proposal(s)
    check(shot and shot.kind=='shot' and #s.orders==0,
        'a qualified imminent shot must not disappear merely because native Lane is walking away')
end
for _,reason in ipairs({'other-mode','other-task','other-target','windup','queue','channel',
    'unsafe','unknown-risk','hidden-creep','not-lethal','off','expired'})do
    local s=nativeAwayScene();local b,j=s.bot,s.j
    if reason=='other-mode' then b.mode=3
    elseif reason=='other-task' then b.ohaNativeSideLaneTask={}
    elseif reason=='other-target' then b.target=s.enemy
    elseif reason=='windup' then b.attacking=true;b.target=s.near
    elseif reason=='queue' then s.queued=1
    elseif reason=='channel' then b.channeling=true
    elseif reason=='unsafe' then s.harm=600
    elseif reason=='unknown-risk' then s.heroMissing=true
    elseif reason=='hidden-creep' then s.near.hidden=true
    elseif reason=='not-lethal' then s.near.hp=260
    elseif reason=='off' then j.Customize.NativeSideLaneTaskHandoff=false
    elseif reason=='expired' then s.now=600 end
    check(not proposal(s) and #s.orders==0,'native movement retains ownership for '..reason)
end
do
    local s=nativeAwayScene();s.enemies={}
    check(proposal(s) and #s.orders==0,
        'an observed native retreat from a legal tail does not need an enemy hero to make collection necessary')
end
for _,idle in ipairs({false,true})do
    local s=nativeAwayScene();local initial=assert(proposal(s))
    s.bot.mode=s.engine.BOT_MODE_ROAM
    s.engine.nativeMoveEvidence=initial.nativeMoveEvidence
    if idle then s.bot.action=1 end
    local next=proposal(s)
    check(next and next.kind=='shot' and next.target==s.near and #s.orders==0,
        'the full 2D production qualifier must accept the same fresh resource after native-to-Roam selection')
end
do
    local s=dispatchScene();s.action=2
    s.bot.GetExtrapolatedLocation=function()return s.pos-180 end
    s.env.J.IsMoving=yes
    check(not s.handoff.OwnsLaneWork(s.bot),'native ownership and the qualified successor must agree')
    selectRoam(s)
    check(s.bot.ohaNativeSideLaneTask and s.bot.ohaNativeSideLaneTask.kind=='shot' and #s.commands==1,
        'the native moving-away successor must survive actual Roam selection and submit once')
end
local function movingDispatch()
    local s=dispatchScene();s.action=2
    s.bot.GetExtrapolatedLocation=function()return s.pos-180 end
    s.env.J.IsMoving=yes
    return s
end

-- A selected native approach is requalified a second time after the navigation
-- certificate. Both observations need the same original, still-current proof.
-- Previously the second plan silently lost it and no move was submitted.
for _,side in ipairs({1,3})do
    for _,changed in ipairs({'none','newer-order','hidden','unsafe','queue','clock'})do
        local s=movingDispatch();local b,j=s.bot,s.env.J
        s.assigned=side;s.resourceAt,s.resourcePoint=395,265
        s.creep.GetLocation=function()return s.resourceAt end
        j.GetNearbyHeroes=function()return {}end
        j.GetLaningCreepPosition=function()end
        j.GetLaningLastHitTarget=function()
            return s.creep,true,false,true,s.resourcePoint
        end
        j.Customize.TestSideLanePreciseResourceMove=true
        local precisionCalls=0
        j.GetLaneResourcePrecisionMethod=function(_,point)
            precisionCalls=precisionCalls+1
            check(point==265,'the navigation certificate uses the qualified literal point')
            if changed=='newer-order' then b:Action_MoveToLocation(-700)
            elseif changed=='hidden' then s.hiddenCreep=true
            elseif changed=='unsafe' then s.safe=false
            elseif changed=='queue' then s.queued=1
            elseif changed=='clock' then s.now=600 end
            return 'Action_MoveDirectly',true
        end
        check(s.env.GetDesireHelper()==.82 and #s.commands==0,'the native approach selection remains read-only')
        s.mode,s.action=s.env.BOT_MODE_ROAM,1
        s.env.Think()
        local task=b.ohaNativeSideLaneTask
        if changed=='none' then
            check(task and task.kind=='stage' and task.purpose=='native-away-last-hit'
                and #s.commands==1 and s.commands[1][1]=='direct' and s.commands[1][2]==265,
                'a selected native approach must retain its proof through the precision recheck')
        else
            check(not task and #s.commands==(changed=='newer-order' and 1 or 0),
                'precision revalidation must still reject changed '..changed)
        end
        check(precisionCalls==1,'qualification does not loop or renew the navigation certificate')
    end
end
for _,reason in ipairs({'newer-order','lane-change','hidden','unsafe','channel','queue','clock','switch'})do
    local s=movingDispatch()
    check(s.env.GetDesireHelper()==.82 and #s.commands==0,'the selected offer is read-only')
    s.mode=s.env.BOT_MODE_ROAM
    if reason=='newer-order' then s.bot:Action_MoveToLocation(-700)
    elseif reason=='lane-change' then s.assigned=1
    elseif reason=='hidden' then s.hiddenCreep=true
    elseif reason=='unsafe' then s.safe=false
    elseif reason=='channel' then s.channel=true
    elseif reason=='queue' then s.queued=1
    elseif reason=='clock' then s.now=600
    elseif reason=='switch' then s.env.J.Customize.NativeSideLaneTaskHandoff=false end
    local before=#s.commands
    s.env.Think()
    check(not s.bot.ohaNativeSideLaneTask and #s.commands==before,
        'actual selected-mode revalidation cannot use the earlier native observation after '..reason)
end
for _,idle in ipairs({false,true})do
    local s=movingDispatch()
    check(s.env.GetDesireHelper()==.82)
    s.mode=s.env.BOT_MODE_ROAM
    if idle then s.action=1 end
    check(s.env.GetDesireHelper()==.82,'a fresh Roam bid preserves its selected native provenance before dispatch')
    s.env.Think()
    check(s.bot.ohaNativeSideLaneTask and #s.commands==1,'actual dispatch survives a second bid or native stop')
end
do
    local s=movingDispatch();local b,j,e=s.bot,s.env.J,s.env
    s.resourceAt,s.resourcePoint=395,265
    s.creep.GetLocation=function()return s.resourceAt end
    j.GetNearbyHeroes=function()return {}end
    j.GetLaningLastHitTarget=function()
        return s.creep,math.abs(s.resourceAt-s.pos)>190,false,true,s.resourcePoint
    end
    selectRoam(s)
    local old=assert(b.ohaNativeSideLaneTask)
    check(old.kind=='stage' and old.purpose=='native-away-last-hit' and #s.commands==1,
        'a native backstep can transfer only the original qualified urgent approach')
    s.pos,s.now=265,s.now+.1
    selectRoam(s)
    check(b.ohaNativeSideLaneTask and b.ohaNativeSideLaneTask.kind=='shot' and #s.commands==2,
        'the same necessary approach completes into a fresh legal shot without requiring a new visible contest or clearing first')
end
-- R236 had urgent native-Move observations but no actual successor orders.
-- Explain the guard that really ran without extra unit/API reads or changing
-- the result. A diagnostic preview cannot create its own second safety path.
for _,case in ipairs({
    {'away','candidate',true},
    {'toward','not-moving-away',false},
    {'stationary','not-moving-away',false},
    {'different-target','different-attack-target',false},
    {'hidden-target','no-live-urgent-target',false},
    {'casting','action-unavailable',false},
    {'queued','queued-action',false},
}) do
    local function observe(withAudit)
        local s=nativeAwayScene();local b,j=s.bot,s.j
        if case[1]=='toward' then s.forward=true
        elseif case[1]=='stationary' then b.GetExtrapolatedLocation=function()return s.env.Vector(0,0)end
        elseif case[1]=='different-target' then b.GetAttackTarget=function()return s.other end
        elseif case[1]=='hidden-target' then s.near.hidden=true
        elseif case[1]=='casting' then b.casting=true
        elseif case[1]=='queued' then s.queued=1 end
        local observation={target=s.near,approach=false,urgent=true}
        local calls={}
        for _,entry in ipairs({
            {b,{'GetActiveMode','GetCurrentActionType','GetExtrapolatedLocation','GetLocation',
                'GetAttackTarget','NumQueuedActions','IsDisarmed','IsRooted','HasModifier'}},
            {j,{'IsMoving','CanNotUseAction','IsDisabled','IsAttacking','HasPendingLaningLastHit',
                'CurrentActionSubmission','GetLocationToLocationDistance','IsValid'}},
            {s.near,{'CanBeSeen','GetLocation','IsCreep'}},
        }) do
            for _,name in ipairs(entry[2]) do
                local owner,fn,label=entry[1],entry[1][name],name
                if fn then owner[name]=function(...)
                    calls[#calls+1]=label
                    return fn(...)
                end end
            end
        end
        local audit=withAudit and {} or nil
        local accepted=Resource.CanOfferNativeMoveSuccessor(j,s.engine,b,observation,audit)
        check(#s.orders==0 and not b.ohaNativeSideLaneTask,'native-motion explanations never issue or reserve work')
        return accepted,table.concat(calls,','),audit
    end
    local quiet,quietReads=observe(false)
    local traced,tracedReads,audit=observe(true)
    check(quiet==traced and traced==case[3],'motion audit preserves acceptance for '..case[1])
    check(quietReads==tracedReads,'motion audit reads exactly the same inputs for '..case[1])
    check(audit.nativeMove==case[2],'a silent urgent-Move rejection must retain its evaluated cause for '..case[1])
    if case[1]=='away' or case[1]=='toward' or case[1]=='stationary' then
        check(audit.nativeMoveDistance~=nil,'only existing self-to-visible-resource geometry explains motion direction')
    else
        check(audit.nativeMoveDistance==nil,'a refused target/action cannot cause extra geometry reads')
    end
end
for _,confirmed in ipairs({false,true}) do
    local s=movingDispatch()
    s.env.J.Customize.TraceEngineDispatch,s.env.J.Customize.TraceNativeSideActions=true,true
    if not confirmed then s.bot.GetExtrapolatedLocation=function()return s.pos end end
    s.handoff.Desire(s.bot)
    check(s.probeEvent=='native-side-work-plan' and s.probeDetails:find(
        'nativeMove=candidate',1,true),
        'the real emitted plan carries its evaluated native-motion cause')
    check(#s.commands==0,'actual plan logging cannot submit an order')
end
do
    -- Production deny prediction returns (nil,false,false) for a healthy
    -- allied wave. Unit fakes that silently accept false hid this boundary.
    local s=nativeAwayScene();local b,j,e=s.bot,s.j,s.env
    s.creeps={};s.allied={s.near};s.near.hp,s.near.maxhp=1000,1000
    s.near.team=2;s.near.IsBuilding=no;s.near.IsAlive=yes;s.near.IsNull=no
    local valid=section(read('bots/FunLib/jmz_func.lua'),'function J.IsValid( nTarget )',
        'function J.IsValidTarget(')
    setfenv(assert(loadstring(attack..'\n'..picker..'\n'..denyPicker..'\n'..valid)),e)()
    local _,_,_,_,_,_,observation=Resource.NativeWork(j,b,s.creeps,{},nil)
    check(observation.target==nil and observation.deny==nil and observation.denyUrgent==false,
        'the real healthy-wave pickers must reproduce their nil/false return contract')
    local ok,accepted=pcall(Resource.CanOfferNativeMoveSuccessor,j,s.engine,b,observation,{})
    check(ok and accepted==false,
        'a healthy allied wave without a last-hit target must not pass boolean false as a unit')
    for _,missing in ipairs({
        {holds=true,denyUrgent=false},
        {target=s.near,approach=true,urgent=false,denyUrgent=false},
        {deny=s.near,denyUrgent=false},
    }) do
        local audit={}
        local safe,value=pcall(Resource.CanOfferNativeMoveSuccessor,j,s.engine,b,missing,audit)
        check(safe and value==false and audit.nativeMove=='no-live-urgent-target',
            'reservations and nonurgent work cannot turn false picker flags into a unit')
    end
    check(#s.orders==0 and not b.ohaNativeSideLaneTask,'missing targets cannot dispatch or reserve lane work')
end
do
    local s=nativeAwayScene()
    s.bot.GetExtrapolatedLocation=function()return s.env.Vector(60,0)end
    check(not s.j.IsMoving(s.bot),'the real legacy movement predicate excludes a slow but nonzero away projection')
    local shot=proposal(s)
    check(shot and shot.kind=='shot' and shot.purpose=='native-away-last-hit' and #s.orders==0,
        'a safe immediate shot must not require retreat motion to exceed the legacy speed fraction')
end
print('PASS native side critical-shot ownership '..checks..' checks')
