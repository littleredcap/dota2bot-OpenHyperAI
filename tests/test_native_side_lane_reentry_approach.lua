-- Real native owner, Lane/Defend consumers and complete path qualification.
-- The native engine owns subsequent navigation; no Lua command is fabricated.
local f=assert(io.open('tests/test_native_side_lane_reentry.lua','rb'))
local text=f:read('*a'):gsub('\r\n','\n');f:close()
local setup=assert(loadstring(text:sub(1,assert(text:find('\ndo\n',1,true))-1)..'\nreturn setup'))()
local checks=0
local function check(value,why)checks=checks+1;assert(value,why)end
local function scene(mode)
    local s=setup();s.bot.mode=mode or 4
    s.near.loc=s.env.Vector(600,0);s.near.hp=300
    return s
end
do
    local s=scene()
    local owns,why=s.handoff.OwnsLaneWork(s.bot)
    check(not owns and why=='other-active-work','the original old movement was not native Lane work')
    check(s.laneBid()==0,'pre-contact approach must not delegate its point to native Lane')
    local ok,reason=s.handoff.NativeLaneReentry(s.bot)
    check(not ok and reason=='qualified-native-approach','the owner distinguishes owned approach from native contact')
    local score,offer=s.handoff.Desire(s.bot)
    check(score==.82 and offer.kind=='stage' and offer.purpose=='native-reentry',
        'the original selected stage executor must hold the safe approach')
    check(#s.orders==0 and s.bot.ohaNativeSideLaneTask==nil,'mode eligibility cannot issue or allocate a second task')
    s.bot.mode=13
    check(s.laneBid()==0 and s.defenseYield(s.bot,s.lane,'bid'),
        'ordinary defense releases the same safe approach to the selected stage executor')
    check(s.defenseYield(s.bot,s.lane,'think'),'the selected defense consumer also checks the fresh approach')
    s.bot.mode=1
    check(s.laneBid()==.74 and #s.orders==0,'selected native Lane retains ordinary navigation without an extra Lua order')
end
for _,team in ipairs({2,3})do
    for _,lane in ipairs({1,3})do
        for _,mode in ipairs({4,lane==1 and 11 or 13})do
            local s=scene(mode);s.bot.team=team;s.lane=lane;s.near.team=team==2 and 3 or 2
            local score,offer=s.handoff.Desire(s.bot)
            check(s.laneBid()==0 and score==.82 and offer.purpose=='native-reentry',
                'safe pre-contact work has one stage owner for either side core and team')
            check(#s.orders==0,'the same handoff remains read-only on both teams')
        end
    end
end
for _,kind in ipairs({'long-route','no-screen','danger','control','unseen','unknown-risk',
    'unknown-projectile','blocked-route','hidden','pressure','yield','queue','cast','tp',
    'windup','pending','defense-duty','other-duty','recovering','existing-task','wrong-defense',
    'changed-clock','changed-target','changed-point','unreachable-point','missing-model'})do
    local s=scene();local b,j,e=s.bot,s.j,s.env
    if kind=='long-route' then s.near.loc=e.Vector(1100,0)
    elseif kind=='no-screen' then s.allied={}
    elseif kind=='danger' then s.harm=73
    elseif kind=='control' then s.control=true
    elseif kind=='unseen' then s.recentIDs={99}
    elseif kind=='unknown-risk' then s.heroMissing=true
    elseif kind=='unknown-projectile' then j.GetCreepAttackProjectileWillRealDamage=function()return nil end
    elseif kind=='blocked-route' then s.blockedAt=function(p)return p.x>50 and p.x<450 end
    elseif kind=='hidden' then s.near.hidden=true;s.near.GetLocation=function()error('hidden geometry read')end
    elseif kind=='pressure' then s.pressure=true
    elseif kind=='yield' then s.yieldPoint=e.Vector(-100,0)
    elseif kind=='queue' then s.queued=1
    elseif kind=='cast' then b.casting=true
    elseif kind=='tp' then b.mods.modifier_teleporting=true
    elseif kind=='windup' then b.attacking=true
    elseif kind=='pending' then
        s.other.loc=e.Vector(100,0);s.other.hp=30
        check(j.IssueLaningAttack(b,s.other),'a real accepted last hit establishes the protected receipt')
    elseif kind=='defense-duty' then s.defenseDuty={}
    elseif kind=='other-duty' then s.otherDuty={}
    elseif kind=='recovering' then j.Customize.TestSideRecoveryTransit=true;s.recovering=true
    elseif kind=='existing-task' then b.ohaNativeSideLaneTask={kind='stage'}
    elseif kind=='wrong-defense' then b.mode=13;s.defenseScope=false
    elseif kind=='missing-model' then j.GetLaneCreepApproach=nil
    else
        local real=j.GetLaneCreepApproach
        j.GetLaneCreepApproach=function(...)
            local p,d=real(...)
            if kind=='changed-clock' then d.clock=s.now-.1
            elseif kind=='changed-target' then d.target=s.other
            elseif kind=='changed-point' then d.point=e.Vector(1,0)
            elseif kind=='unreachable-point' then p=e.Vector(1,0);d.point=p;d.kind='step' end
            return p,d
        end
    end
    local before=#s.orders
    check(not s.handoff.NativeLaneReentry(b),'pre-contact entry preserves its full contract: '..kind)
    check(#s.orders==before,'a rejected handoff cannot clear or replace any order: '..kind)
end
do
    local s=scene(13)
    check(s.defenseYield(s.bot,s.lane,'bid'),'the first defense observation has a qualified successor')
    s.control=true
    check(not s.defenseYield(s.bot,s.lane,'think') and s.laneBid()==0,
        'changed control invalidates both consumers instead of consuming an old certificate')
    check(#s.orders==0,'re-evaluation is never another movement executor')
    s=scene()
    local p,d=s.j.GetLaneCreepApproach(s.bot,s.lane,s.creeps,nil,s.enemies,true,'lane-native-reentry')
    check(p and d.allow and d.kind=='step','the real ordinary generator qualifies a complete approach')
    check(s.j.GetLocationToLocationDistance(p,s.near:GetLocation())<=s.j.GetAttackRangeToTarget(s.bot,s.near),
        'the approved endpoint reaches actual attack contact rather than merely reducing distance')
    check(not s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.near,p,nil,s.enemies,'lane-last-hit').allow,
        'ordinary last-hit callers cannot borrow the native mode-release exception')
end
print('PASS: '..checks..' pre-contact native re-entry checks')
