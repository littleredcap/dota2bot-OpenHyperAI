-- A screen is an approach condition, not ownership of a stationary last hit.
-- Real production picker, full qualifier, resource planner and Issue receipt.
-- Risk observations are explicit fixtures, not reconstructed replay vision.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local source=read('tests/test_native_side_critical_shot.lua')
local first=assert(source:find('\ndo\n',1,true))
local create,proposal=assert(loadstring(source:sub(1,first-1)..'\nreturn realScene,proposal'))()
local checks=0
local function check(value,why) checks=checks+1;assert(value,why) end
local function scene()
    local s=create()
    s.allied={}
    s.near.loc=s.env.Vector(-100,0)
    return s
end

do
    local s=scene();local audit={}
    local shot,work=proposal(s,audit)
    check(shot and shot.kind=='shot' and shot.target==s.near and work,
        'a stationary fully qualified last hit must not require an allied creep screen')
    check(audit.shot=='candidate-no-screen' and #s.orders==0,'the read-only audit distinguishes the original no-screen input')
    local qualified=s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.near,s.bot:GetLocation(),nil,s.enemies,'lane-last-hit')
    check(qualified.allow and qualified.kind=='in-range' and #qualified.evaluated.path==2
        and qualified.evaluated.stationaryShotWithoutScreen==true,
        'the existing full damage, projectile and location model still qualifies both samples')
    check(s.j.IssueLaningAttack(s.bot,shot.target), 'the existing Issue accepts one real attack')
    check(#s.orders==1 and s.orders[1][1]=='attack' and s.orders[1][2]==s.near
        and s.bot.ohaLaningAttackOrder~=nil,'the original dispatcher and receipt own the shot')
    check(not proposal(s) and #s.orders==1,'the pending shot cannot be proposed or submitted twice')
end

for _,reason in ipairs({'advance','setup','native-reentry','low-health','danger','paired-control','focused-creep',
    'unknown-risk','unknown-projectile','unknown-effects','unseen-id','blocked','hidden-target',
    'not-lethal','dead-before-impact','recovery','windup','queue','cast','tp','switch-off'}) do
    local s=scene();local b,j,e=s.bot,s.j,s.env
    local point,purpose=b:GetLocation(),'lane-last-hit'
    if reason=='advance' then point=e.Vector(-20,0)
    elseif reason=='setup' then purpose='lane-setup'
    elseif reason=='native-reentry' then purpose='lane-native-reentry'
    elseif reason=='low-health' then b.hp=500
    elseif reason=='danger' then s.harm=600
    elseif reason=='paired-control' then
        s.enemies[#s.enemies+1]=s.unit(8,-220,30);s.control=true;s.harm=b:GetHealth()*.16
    elseif reason=='focused-creep' then
        s.near.target=b;s.near.damage=800;s.near.period=.5;s.nonheroes={s.near}
    elseif reason=='unknown-risk' then s.heroMissing=true
    elseif reason=='unknown-projectile' then s.projectileDamage=nil
    elseif reason=='unknown-effects' then b.mods.modifier_warlock_fatal_bonds=true
    elseif reason=='unseen-id' then s.recentIDs={42}
    elseif reason=='blocked' then s.blockedAt=function()return true end
    elseif reason=='hidden-target' then s.near.hidden=true
    elseif reason=='not-lethal' then s.near.hp=260
    elseif reason=='dead-before-impact' then s.incoming=72
    elseif reason=='recovery' then s.wait=.6
    elseif reason=='windup' then b.attacking=true;b.target=s.near
    elseif reason=='queue' then s.queued=1
    elseif reason=='cast' then b.casting=true
    elseif reason=='tp' then b.mods.modifier_teleporting=true
    elseif reason=='switch-off' then j.Customize.TestSideLaneCreepApproach=false end
    if reason=='advance' or reason=='setup' or reason=='native-reentry' then
        local d=j.QualifyLaneCreepApproach(b,s.lane,s.near,point,nil,s.enemies,purpose)
        check(not d.allow,'only the stationary last hit may omit the approach screen: '..reason)
    else
        check(not proposal(s),'the same existing shot boundaries still reject: '..reason)
    end
    check(#s.orders==0 and b.ohaLaningAttackOrder==nil,'refusal must not create orders or receipts: '..reason)
end

for _,distance in ipairs({190,191}) do
    local s=scene();s.near.loc=s.env.Vector(-distance,0)
    local d=s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.near,s.bot:GetLocation(),nil,s.enemies,'lane-last-hit')
    check(d.allow==(distance==190),'physical reach with both hulls, not the preview padding, bounds stationary contact')
end

for _,lane in ipairs({1,3}) do for _,team in ipairs({2,3}) do
    local s=scene();s.lane=lane;s.bot.team=team;s.near.team=team==2 and 3 or 2
    local shot=proposal(s)
    check(shot and shot.kind=='shot' and #s.orders==0,'stationary contact is independent of team and side lane')
end end

do
    local text=read('tests/test_native_side_lane_reentry.lua')
    local at=assert(text:find('\ndo\n',1,true))
    local setup=assert(loadstring(text:sub(1,at-1)..'\nreturn setup'))()
    local s=setup();local b=s.bot
    s.allied={};s.near.hp=30;b.mode=1;b.action=1
    check(s.handoff.Desire(b)==.82 and #s.orders==0,
        'the actual handoff bidder sees the same fully qualified screenless shot without dispatching')
    b.mode=3;s.handoff.Think(b)
    local task=assert(b.ohaNativeSideLaneTask)
    check(task.kind=='shot' and task.target==s.near and #s.orders==1
        and task.order==b.ohaLaningAttackOrder,'selected Roam owns the sole real screenless shot receipt')
    local expires=task.expires
    s.now=s.now+.05;s.handoff.Think(b)
    check(b.ohaNativeSideLaneTask==task and task.expires==expires and #s.orders==1,
        'repeat Think protects the first-frame shot without resubmitting or renewing')
    b.lastAttack=s.now;s.handoff.Think(b)
    check(b.ohaNativeSideLaneTask==nil and #s.orders==1,
        'actual release returns control without a competing clear or move')
end

print('PASS: stationary side-core contact without an allied screen, '..checks..' checks')
