-- Real selected owner, ordinary geometry and full 2D risk qualification.
-- The moved resource is a controlled boundary, not a recreated replay map.
local f=assert(io.open('tests/test_native_side_lane_reentry.lua','rb'))
local source=f:read('*a'):gsub('\r\n','\n');f:close()
local setup=assert(loadstring(source:sub(1,assert(source:find('\ndo\n',1,true))-1)..'\nreturn setup'))()
local checks=0
local function check(v,why)checks=checks+1;assert(v,why)end
local function scene(team,lane)
    local s=setup();local b,e=s.bot,s.env
    s.lane=lane or 3;b.team=team or 2;s.near.team=b.team==2 and 3 or 2
    s.near.loc=e.Vector(400,0);s.near.hp=300
    b.Action_ClearActions=function()s.orders[#s.orders+1]={'clear'};b.action=1 end
    local score,offer=s.handoff.Desire(b)
    check(score==.82 and offer.purpose=='native-reentry' and #s.orders==0,'acquire the existing released-move owner read-only')
    b.mode=3;s.handoff.Think(b,offer)
    local old=assert(b.ohaNativeSideLaneTask)
    check(#s.orders==1 and old.target==s.near,'the original executor submits the original bounded step')
    s.now=s.now+.3;b.loc=e.Vector(80,0);s.near.loc=e.Vector(280,170)
    local d=s.j.QualifyLaneCreepApproach(b,s.lane,s.near,old.point,nil,s.enemies,'lane-native-reentry')
    check(not d.allow and d.reason=='reentry-not-resource-approach','movement invalidates contact at the literal old point')
    return s,offer,old
end

for _,team in ipairs({2,3})do for _,lane in ipairs({1,3})do
    local s,offer,old=scene(team,lane);local b,j=s.bot,s.j
    local expiry,point,order=old.expires,old.point,old.order
    s.handoff.Think(b,offer)
    local held=b.ohaNativeSideLaneTask
    check(held and held.kind=='stage' and held.purpose=='native-reentry' and held.target==s.near
        and held.point~=point and held.order~=order and #s.orders==2 and s.orders[2][1]=='move',
        'moving resource must keep the original bounded stage through one freshly qualified replacement')
    check(held.expires==expiry and held.order==j.CurrentActionSubmission(b),'replacement retains the original deadline and actual new receipt')
    check(j.GetLocationToLocationDistance(held.point,s.near:GetLocation())<=j.GetAttackRangeToTarget(b,s.near),
        'the replacement reaches the same resource rather than merely following its direction')
    local d=j.QualifyLaneCreepApproach(b,s.lane,s.near,held.point,nil,s.enemies,'lane-native-reentry')
    check(d.allow and d.evaluated.arrivalSeconds<=expiry-s.now,'the unchanged full qualifier and actual arrival budget both pass')
    s.handoff.Think(b,offer)
    check(#s.orders==2 and b.ohaNativeSideLaneTask==held and held.expires==expiry,
        'an unchanged qualified point is neither rolled forward nor reissued')
    b.loc=held.point;s.handoff.Think(b,offer)
    check(#s.orders==2 and b.ohaNativeSideLaneTask==held,'actual contact preserves the original bounded handoff')
    s.now=expiry+.01;s.handoff.Think(b,offer)
    check(not b.ohaNativeSideLaneTask and #s.orders==3 and s.orders[3][1]=='clear','tracking cannot renew the original deadline')
end end

for _,kind in ipairs({'deadline','hidden','dead','danger','control','blocked','no-screen','unknown-risk',
    'unknown-projectile','effects','queue','cast','tp','windup','pressure','defense','new-order','no-model',
    'changed-target','changed-point','stale-decision','unknown-arrival','long-arrival'})do
    local s,offer,old=scene();local b,j,e=s.bot,s.j,s.env
    if kind=='deadline' then s.now=old.expires-.1
    elseif kind=='hidden' then s.near.hidden=true;s.near.GetLocation=function()error('hidden resource position read')end
    elseif kind=='dead' then s.near.invalid=true
    elseif kind=='danger' then s.harm=73
    elseif kind=='control' then s.control=true
    elseif kind=='blocked' then s.blockedAt=function()return true end
    elseif kind=='no-screen' then s.allied={}
    elseif kind=='unknown-risk' then s.heroMissing=true
    elseif kind=='unknown-projectile' then j.GetCreepAttackProjectileWillRealDamage=function()return nil end
    elseif kind=='effects' then b.mods.modifier_warlock_fatal_bonds=true
    elseif kind=='queue' then s.queued=1
    elseif kind=='cast' then b.casting=true
    elseif kind=='tp' then b.mods.modifier_teleporting=true
    elseif kind=='windup' then b.attacking=true
    elseif kind=='pressure' then s.pressure=true;s.yieldPoint=e.Vector(-100,0)
    elseif kind=='defense' then s.defenseDuty={}
    elseif kind=='new-order' then j.IssueOwnedAction(b,'another-duty','Action_MoveToLocation',e.Vector(-100,0))
    elseif kind=='no-model' then j.GetLaneCreepApproach=nil
    else
        local real=j.GetLaneCreepApproach
        j.GetLaneCreepApproach=function(...)
            local p,d=real(...)
            if kind=='changed-target' then d.target=s.other
            elseif kind=='changed-point' then d.point=e.Vector(1,0)
            elseif kind=='stale-decision' then d.clock=s.now-.1
            elseif kind=='unknown-arrival' then d.evaluated.arrivalSeconds=nil
            elseif kind=='long-arrival' then d.evaluated.arrivalSeconds=old.expires-s.now+.1 end
            return p,d
        end
    end
    local before=#s.orders
    s.handoff.Think(b,offer)
    for i=before+1,#s.orders do
        check(s.orders[i][1]~='move' or kind=='pressure' and s.orders[i][2]==s.yieldPoint,
            'no resource replacement can bypass the original boundary: '..kind)
    end
    if b.ohaNativeSideLaneTask then
        check(b.ohaNativeSideLaneTask.expires<=old.expires or kind=='pressure',
            'a rejected replacement cannot extend resource ownership: '..kind)
    end
end

do
    local s,offer,old=scene()
    -- A later target displacement cannot reset the lease after one correction.
    s.handoff.Think(s.bot,offer);s.now=old.expires-.1
    s.near.loc=s.env.Vector(350,230)
    local before=#s.orders;s.handoff.Think(s.bot,offer)
    for i=before+1,#s.orders do check(s.orders[i][1]~='move','repeated target movement cannot purchase another time budget')end
end
print('PASS: '..checks..' bounded moving-resource continuation checks')
