local H = dofile('bots/FunLib/defense_tp_handoff.lua')

local function proposal(overrides)
    local p = {lane=3, building='radiant-bottom-t1', role='cover',
        landing={x=4620,y=-6378}, deadline=492}
    for key,value in pairs(overrides or {}) do p[key]=value end
    return p
end

local function observation(now, overrides)
    local o = {now=now, valid=true, needed=true, alive=true,
        teleporting=false, distance=12000}
    for key,value in pairs(overrides or {}) do o[key]=value end
    return o
end

local function begin(p, now, distance)
    return assert(H.Begin(p or proposal(), now or 479.5, distance or 14470))
end

local function keep(task, o, phase, expectedReason)
    local active,reason=H.Observe(task,o)
    assert(active and active.phase==phase, 'expected '..phase..', got '..tostring(reason))
    if expectedReason then assert(reason==expectedReason, reason) end
    return active
end

local function release(task, o, expectedReason)
    local active,reason=H.Observe(task,o)
    assert(active==nil and reason==expectedReason,
        'expected release '..expectedReason..', got '..tostring(reason))
end

-- R176 DK: the actual 7:59.50 cover TP retains the original bottom target
-- across planner omissions, and observed channel -> 8:02.67 landing transfers
-- the same task to Defend. A proposal disappearing is not a cancellation.
do
    local t=begin()
    assert(t.phase=='submitted' and t.deadline==492)
    t=keep(t,observation(479.7,{teleporting=true,planPresent=false}), 'inflight')
    t=keep(t,observation(481,{teleporting=true,distance=14470,planPresent=false}), 'inflight')
    t=keep(t,observation(482.67,{distance=1,planPresent=false}), 'arrived')
    assert(t.arrivedAt==482.67 and t.channelAt==479.7 and t.lane==3 and t.role=='cover')
    t=keep(t,observation(483,{distance=390,planPresent=false,action='move'}), 'arrived')
    assert(t.firstEffectiveAt==nil and t.completed==nil, 'movement is not effective defense')
    release(t,observation(483.1,{distance=390,needed=false}), 'no-longer-needed')
end

-- R176 SS: 8:35.63 submitted -> 8:38.70 arrived -> Lane attempts ownership
-- at 8:41.87. Neither a mode name nor a replacement plan changes this task.
do
    local t=begin(proposal({lane=1,building='radiant-top-t1',
        landing={x=-6344,y=1616},deadline=530}),515.63,13760)
    t=keep(t,observation(515.8,{teleporting=true,distance=13760}), 'inflight')
    t=keep(t,observation(518.7,{distance=1}), 'arrived')
    t=keep(t,observation(521.87,{distance=1,mode='laning',planPresent=false}), 'arrived')
    assert(t.lane==1 and t.building=='radiant-top-t1' and t.deadline==530)
end

do
    local t=begin()
    keep(t,observation(479.9), 'submitted')
    release(t,observation(480.5), 'channel-not-observed')
    -- A long frame can omit the entire modifier interval. The actual far ->
    -- near-landing displacement still proves arrival, without claiming that
    -- an intermediate channel sample was observed.
    local landed=keep(begin(),observation(482.7,{distance=0}), 'arrived')
    assert(landed.arrivalEvidence=='displacement' and landed.channelAt==nil)
    local active,reason=H.Observe(nil,observation(480))
    assert(active==nil and reason=='no-task')
end

do
    local t=keep(begin(),observation(479.7,{teleporting=true}), 'inflight')
    release(t,observation(480,{distance=12000}), 'channel-ended-away')
    release(t,observation(482.7,{distance=0}), 'channel-ended-away')
    assert(t.phase=='released' and t.releasedAt==480,
        'a released stale reference cannot resurrect without a new submitted order')
    t=keep(begin(),observation(479.7,{teleporting=true,distance=0}), 'inflight')
    assert(t.arrivedAt==nil, 'channel still active cannot be called arrival')
    t=keep(t,observation(482.7,{distance=550}), 'arrived')
    release(t,observation(483,{teleporting=true,distance=0}), 'new-teleport')
    t=keep(begin(),observation(479.7,{teleporting=true}), 'inflight')
    release(t,observation(482.7,{distance=550.01}), 'channel-ended-away')
end

-- Every lifecycle phase retains safety and the original real demand as hard
-- release conditions, rather than protecting an empty tower until timeout.
for _,phase in ipairs({'submitted','inflight','arrived'}) do
    for _,case in ipairs({
        {{alive=false},'dead'}, {{valid=false},'invalid-target'},
        {{unsafe=true},'unsafe'},
        {{highPriorityRetreat=true},'higher-priority-retreat'},
        {{cancelled=true},'cancelled'},
    }) do
        local t=begin()
        local now=479.8
        if phase~='submitted' then t=keep(t,observation(479.6,{teleporting=true}), 'inflight') end
        if phase=='arrived' then
            t=keep(t,observation(482.6,{distance=10}), 'arrived');now=482.8
        end
        release(t,observation(now,case[1]),case[2])
    end
end

do
    local pending=keep(begin(),observation(479.7,{needed=false}), 'submitted')
    assert(pending.cancelOnLand,'submitted item remains protected until its original acknowledgement bound')
    release(pending,observation(480.5,{needed=false}), 'channel-not-observed')
    local t=keep(begin(),observation(479.7,{teleporting=true,needed=false}), 'inflight')
    assert(t.cancelOnLand, 'empty defense does not let Lane interrupt a normal active channel')
    t=keep(t,observation(481,{teleporting=true,needed=false}), 'inflight')
    release(t,observation(482.7,{distance=0,needed=false}), 'no-longer-needed')
    t=keep(begin(),observation(479.7,{teleporting=true}), 'inflight')
    t=keep(t,observation(480,{teleporting=true,needed=false}), 'inflight')
    release(t,observation(482.7,{distance=0}), 'no-longer-needed')
end

-- Only an explicitly observed change in the actual TP target cancels the
-- original target. A new planning proposal cannot silently retarget a TP.
for _,case in ipairs({
    {targetLane=1}, {targetBuilding='radiant-top-t1'},
    {targetLanding={x=-6344,y=1616}},
}) do
    release(begin(),observation(479.7,case),'target-changed')
end
do
    keep(begin(),observation(479.7,{targetLane=3,targetBuilding='radiant-bottom-t1',
        targetLanding={x=4620,y=-6378}}), 'submitted')
    release(begin(),observation(479.7,{targetLanding={x=0/0,y=1}}),'invalid-observation')
end

do
    local p=proposal()
    p.hold={x=4600,y=-6300};p.staging={x=4500,y=-6300};p.reach=650
    p.source='post-fight-cover';p.primary='a-different-hero';p.evaluatedAt=479.25
    p.firstActionEvidence={observed=false}
    local t=begin(p)
    assert(t.proposal==p and t.hold==p.hold and t.staging==p.staging and t.reach==650
        and t.source=='post-fight-cover' and t.primary==p.primary
        and t.evaluatedAt==479.25 and t.firstActionEvidence==p.firstActionEvidence)
    p.deadline=999;p.lane=1;p.role='clear';p.landing.x=-999
    assert(t.deadline==492 and t.lane==3 and t.role=='cover' and t.landing.x==4620,
        'proposal mutation cannot stretch or retarget the submitted task')
    t=keep(t,observation(479.6,{teleporting=true}), 'inflight')
    t=keep(t,observation(482.67,{distance=0}), 'arrived')
    for i=1,500 do
        t=keep(t,observation(482.67+i*.01,{distance=100,deadline=999}), 'arrived')
    end
    assert(t.deadline==492, 'observation cannot renew the absolute deadline')
    release(t,observation(492,{distance=100}), 'expired')
    release(begin(),observation(479.4),'clock-regressed')
end

do
    for _,field in ipairs({'lane','building','role','landing','deadline'}) do
        local p=proposal();p[field]=nil
        local t,reason=H.Begin(p,479.5,12000)
        assert(t==nil and reason=='invalid-proposal', 'missing '..field..' cannot own defense')
    end
    for _,distance in ipairs({0,1800,-1,math.huge,0/0}) do
        assert(H.Begin(proposal(),479.5,distance)==nil)
    end
    assert(H.Begin(proposal(),492,12000)==nil, 'cannot submit an expired task')
    assert(H.Begin(proposal({deadline=math.huge}),479.5,12000)==nil)
    assert(H.Begin(proposal({landing={x=0/0,y=0}}),479.5,12000)==nil)
    for _,role in ipairs({'foo','',1,false}) do
        local t,reason=H.Begin(proposal({role=role}),479.5,12000)
        assert(t==nil and reason=='invalid-proposal', 'only real clear/cover roles may own a defense TP')
    end
    assert(begin(proposal({role='clear'})).role=='clear')
    release(begin(),observation(479.7,{distance=0/0}),'invalid-observation')
    local o=observation(479.7);o.teleporting=nil
    release(begin(),o,'invalid-observation')
    o=observation(479.7);o.needed=nil
    release(begin(),o,'unknown-need')
    o=observation(479.7);o.valid=nil
    release(begin(),o,'unknown-target')
end

print('PASS: submitted defense TP has one bounded owner through observed channel and arrival; planner gaps, safety, cancellation and no-op evidence are distinct')
