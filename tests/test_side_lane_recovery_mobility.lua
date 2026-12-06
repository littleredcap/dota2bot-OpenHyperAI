-- R289 distant local healing and an Idle enum with continuing physical motion.
-- Real return geometry/wrapper, Snapshot/Plan/executor and ActionOwner are used.
local function read(p)local f=assert(io.open(p,'rb'));local v=f:read('*a'):gsub('\r\n','\n');f:close();return v end
local src=read('tests/test_side_lane_local_recovery.lua')
local scene=assert(loadstring(src:sub(1,assert(src:find('\ndo\n',1,true))-1)..'\nreturn scene'))()
local n=0
local function check(v,why)n=n+1;assert(v,why)end
local function distant(core)
    local s=scene();local b,j,e=s.bot,s.j,s.env
    s.core=core==true;b.range=s.core and 150 or 400
    s.now=400;b.loc=e.Vector(-5000,0);s.creeps={};s.allied={};s.regen=12
    e.TOWER_TOP_1=0;e.TOWER_TOP_2=1;e.TOWER_TOP_3=2
    e.TOWER_BOT_1=3;e.TOWER_BOT_2=4;e.TOWER_BOT_3=5
    e.UNIT_LIST_ENEMY_CREEPS=1;e.UNIT_LIST_ALLIED_CREEPS=2
    e.TEAM_RADIANT=2
    e.GetOpposingTeam=function()return 3 end
    local tower=e.GetTower
    e.GetTower=function(team,id)return team==2 and tower(team,id) or nil end
    e.GetLaneFrontLocation=function()return e.Vector(2000,0)end
    j.IsModeTurbo=function()return false end
    local old=e.require;local realReturn
    e.require=function(path)
        if path=='bots/FunLib/side_lane_return'then
            realReturn=realReturn or setfenv(assert(loadfile(path..'.lua')),e)();return realReturn
        end
        return old(path)
    end
    local shared=read('bots/FunLib/jmz_func.lua')
    local a=assert(shared:find('function J.GetSideLaneReturnPoint(',1,true))
    local z=assert(shared:find('\nend',a,true))
    setfenv(assert(loadstring(shared:sub(a,z+3))),e)()
    return s
end
for _,core in ipairs({true,false})do
    local s=distant(core);local b,j,e=s.bot,s.j,s.env
    s:bid(3)
    local d=b.ohaUnifiedSideLane.decision
    check(d.kind=='returnLane' and d.proposal.recoveryLocal,'distant healing body evaluates the real return planner: '
        ..tostring(core)..':'..tostring(d.reason)..':'..tostring(b.ohaUnifiedSideLane.snapshot.returnRefusal))
    check(#s.orders==0,'qualification does not acquire a movement')
    local point,deadline=d.point,d.proposal.returnDeadline
    check(e.GetUnitToLocationDistance(b,point)<=510.01 and deadline<=s.now+2.5,'local leg is physically bounded before exposure admission')
    s:run();check(s.orders[1][1]=='move' and j.GetLocationToLocationDistance(s.orders[1][2],point)<=1,
        'sole selected executor submits the actual bounded leg')
    point=b.ohaUnifiedSideLane.returnLeg.point
    check(not b.ohaUnifiedSideLane.recoveryGoal,'moving while healing does not invent a complete fountain task')
    s.now=400.2;b.loc=e.Vector(-4940,0);s:run()
    check(#s.orders==1 and b.ohaUnifiedSideLane.returnLeg.point==point
        and b.ohaUnifiedSideLane.returnLeg.deadline==deadline,'continued local movement retains its exact endpoint and deadline')
    b.loc=point;s.now=401.8;s:run()
    check(#s.orders==2 and s.orders[2][1]=='move' and s.orders[2][2].x>point.x,
        'actual arrival advances to a fresh independently qualified next leg')
end
for _,why in ipairs({'forward-damage','forward-control','unknown-forward-control','forward-nonhero','projectile',
    'hidden-route','blocked-route','unknown-effects','critical','accepted-reset','cast','queue','windup','tp'})do
    local s=distant(false);local b,j,e=s.bot,s.j,s.env
    if why=='forward-damage'then j.GetVisibleThreatAt=function(_,_,p)return p.x> -4990 and 1 or 0,false end
    elseif why=='forward-control'then j.GetVisibleThreatAt=function(_,_,p)return 0,p.x> -4990 end
    elseif why=='unknown-forward-control'then j.GetVisibleThreatAt=function(_,_,p)if p.x> -4990 then return 0,nil end;return 0,false end
    elseif why=='forward-nonhero'then j.GetSideSupportNonHeroDamage=function(_,p)return p.x> -4990 and 1 or 0 end
    elseif why=='projectile'then s.projectile=1;j.GetCreepAttackProjectileWillRealDamage=function()return 1 end
    elseif why=='hidden-route'then e.IsLocationVisible=function(p)return p.x<= -4990 end
    elseif why=='blocked-route'then e.IsLocationPassable=function(p)return p.x<= -4990 end
    elseif why=='unknown-effects'then s.effects='unknown'
    elseif why=='critical'then b.hp=250;s.mp=.2
    elseif why=='accepted-reset'then
        b.hp=250;s.mp=.2;s:run()
        if not b.ohaUnifiedSideLane.recoveryGoal then b.mode=e.BOT_MODE_RETREAT;s:bid(e.BOT_MODE_RETREAT)end
        check(b.ohaUnifiedSideLane.recoveryGoal~=nil,'counterexample acquired an actual reset, not a proposal')
        b.hp=450;s.mp=.5;s.now=401;s.orders={}
    elseif why=='cast'then b.casting=true
    elseif why=='queue'then s.queued=1;s.queuedKind=6
    elseif why=='windup'then s.creeps={s.near};b.target=s.near;b.attacking=true;s.near.loc=b.loc;s.near.hp=71
    else b.mods.modifier_teleporting=true end
    s:run();local d=b.ohaUnifiedSideLane.decision
    check(not(d.kind=='returnLane' and d.proposal.recoveryLocal),'low-body return cannot bypass '..why)
end
do
    local s=scene();local b,e=s.bot,s.env
    b.mode=3;b.action=1
    local clear=b.Action_ClearActions
    b.Action_ClearActions=function(actor,stop)s.actualStop=stop;return clear(actor,stop)end
    s:run();local hold=b.ohaUnifiedSideLane.localHold
    check(s.orders[1] and s.orders[1][1]=='clear' and s.actualStop==true,'Idle still needs an owned explicit Stop when a local hold starts')
    check(not hold.verified and b.ohaUnifiedSideLane.phase=='local-recovery-stop-pending','API acceptance alone is not proof of physical stationarity')
    s.now=180.2;s:run()
    check(#s.orders==1 and hold.verified and b.ohaUnifiedSideLane.phase=='local-recovery-held','observed unchanged physical position confirms hold without repeated Clear')
    s.now=180.4;b.loc=e.Vector(80,0);s:run()
    check(#s.orders==2 and b.ohaUnifiedSideLane.localHold.corrected,'an Idle actor that still moves gets one same-task stop correction')
    s.now=180.6;b.loc=e.Vector(160,0);s:run()
    check(#s.orders==2 and b.ohaUnifiedSideLane.localHold.failed,'continued drift is exposed after one correction, not an endless stop loop')
    s.now=180.7;s:bid(e.BOT_MODE_RETREAT)
    check(b.ohaUnifiedSideLane.decision.action=='native' and b.ohaUnifiedSideLane.decision.mode==e.BOT_MODE_RETREAT,
        'an unresolved hold has an explicit native safety successor')
    b.mode=e.BOT_MODE_RETREAT;s.now=180.8;s:bid(e.BOT_MODE_RETREAT)
    check(b.ohaUnifiedSideLane.decision.mode==e.BOT_MODE_RETREAT,'native selection does not immediately bounce back to the failed hold')
end
do
    local s=distant(false);s.j.Customize.UnifiedSideLaneController=false
    local point=s.j.GetSideLaneReturnPoint(s.bot,s.lane,nil,false,nil,nil,nil)
    check(point==nil,'low-body geometry admission is paired off outside the unified local-recovery owner')
end
do
    local s=distant(false);local b,e=s.bot,s.env
    b.hp=1000;s:run();local old=b.ohaUnifiedSideLane.returnLeg
    check(old and e.GetUnitToLocationDistance(b,old.point)>510,'normal healthy return genuinely has a longer original leg')
    b.hp=450;s.now=400.2;b.loc=e.Vector(-4940,0);s:run()
    local held=b.ohaUnifiedSideLane.returnLeg
    check(held and held.recoveryLocal and e.GetUnitToLocationDistance(b,held.point)<=510.01
        and held.deadline<=s.now+2.5,'losing body readiness replaces the long ordinary leg with a certified short leg and shorter budget')
    local point,deadline=held.point,held.deadline
    s.now=400.4;b.loc=e.Vector(-4880,0);s:run()
    check(b.ohaUnifiedSideLane.returnLeg.point==point and b.ohaUnifiedSideLane.returnLeg.deadline==deadline,
        'the replacement cannot become a rolling local-recovery endpoint or deadline')
end
do
    local s=scene();s.bot.hp=250;s.mp=.2
    s.j.GetVisibleThreatAt=function(_,_,p)if p.x< -1 then return 0,nil end;return 0,false end
    s:run();check(s.bot.ohaUnifiedSideLane.decision.action=='native',
        'unknown control on a recovery route remains unknown even outside the zero-exposure return branch')
end
do
    local s=distant(false);local b,e=s.bot,s.env
    s:run();local state=b.ohaUnifiedSideLane;local point,deadline=state.returnLeg.point,state.returnLeg.deadline
    b.action=e.BOT_ACTION_TYPE_IDLE;b.loc=e.Vector(-4940,0);s.now=400.2;s:run()
    check(#s.orders==1 and state.phase=='moving' and state.execution.progressObserved,
        'Idle enum cannot invalidate measured progress toward the original qualified move endpoint')
    check(state.returnLeg.point==point and state.returnLeg.deadline==deadline,
        'observed movement changes neither original endpoint nor deadline')
end
do
    local s=scene();s:run();check(s.bot.ohaUnifiedSideLane.localHold~=nil,'actual selected hold acquired before the handover')
    s.accepted={id='accepted-defense'};s.now=180.2;s:bid(3)
    check(not s.bot.ohaUnifiedSideLane.localHold,'genuinely delegated macro work retires the old physical hold identity')
end
do
    local s=scene();local b,j,e=s.bot,s.j,s.env
    s.near.loc=e.Vector(100,0);s.near.hp=140;b.action=1
    j.GetTotalAttackWillRealDamage=function(_,seconds)return seconds>.5 and 80 or 40 end
    s:run()
    check(b.ohaUnifiedSideLane.decision.proposal.resourceWindow and s.orders[1][1]=='clear',
        'the same stationary owner stops physical movement for an Idle resource reservation')
    s.now=180.2;s:run();check(#s.orders==1,'resource timing does not cause repeated Stop on a stationary actor')
    s.now=180.4;b.loc=e.Vector(80,0);s:run()
    check(#s.orders==2,'resource hold shares the one physical stop correction')
    s.creeps={};b.loc=e.Vector(160,0);s.now=180.6;s:run()
    check(#s.orders==2 and b.ohaUnifiedSideLane.localHold.failed,
        'changing wait purpose cannot reset the same failed physical stop')
end
do
    local s=scene();local b,j,e=s.bot,s.j,s.env
    s.near.loc=e.Vector(100,0);s.near.hp=140;b.action=1
    j.GetTotalAttackWillRealDamage=function(_,seconds)return seconds>.5 and 80 or 40 end
    j.IssueOwnedAction=function()return nil end
    s:run()
    check(not b.ohaUnifiedSideLane.localHold and not b.ohaUnifiedSideLane.resourceWait,
        'failed stationary submission publishes neither a hold nor an accepted resource wait')
end
print('PASS: '..n..' real local recovery mobility and physical hold checks')
