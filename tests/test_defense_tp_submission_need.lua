-- Real selected item consumer plus the production shared objective adapter.
-- Inputs are counterexamples, not reconstructed R264 visibility frames.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function fixtureFrom(path,stop)
    local s=read(path);local at=assert(s:find(stop,1,true))
    return assert(loadstring(s:sub(1,at-1)..'\nreturn fixture'))()
end
local itemFixture=fixtureFrom('tests/test_defense_tp_submission.lua','\nfor _,role')
local ownerFixture=fixtureFrom('tests/test_defense_tp_owner.lua','\ndo\n')
local checks=0
local function check(v,why)checks=checks+1;assert(v,why)end

-- A valid consideration can become stale before actual item selection. The
-- original follow-up cannot own anything when the final shared check refuses.
for _,kind in ipairs({'post-fight','planned','routine'}) do
    local s,b,plan,tower,rear,consider,submit,env=itemFixture(kind,'clear')
    local d,target,cast,motive,followUp,_,metadata=consider()
    check(d>0,'the existing timely clear candidate remains available')
    env.J.CanSubmitDefenseTeleport=function()return false,'no-live-defense-demand'end
    submit(d,target,cast,motive,followUp)
    check(#s.orders==0 and #s.submissions==0 and b.ohaLaneDefenseTP==nil,
        'selected defense scroll whose live need disappeared must not submit or acquire a task')
    check(metadata.proposal~=nil,'the original proposal travels with all three item choices')
end

for _,kind in ipairs({'post-fight','planned','routine'}) do
    local s,b,_,_,_,consider,submit,env=itemFixture(kind,'clear')
    env.J.CanSubmitDefenseTeleport=function()return false,'clearer-not-inbound-or-near'end
    check(consider()==0 and #s.orders==0 and #s.submissions==0,
        'candidate and final consumer must reject the same current need before writing receipts')
end

do
    local s,b,_,_,_,consider,submit,env=itemFixture('post-fight','cover')
    local d,target,cast,motive,followUp=consider()
    check(d>0,'qualified cover remains available')
    env.J.CanSubmitDefenseTeleport=nil
    submit(d,target,cast,motive,followUp)
    check(#s.orders==0 and #s.submissions==0,'missing final owner cannot send a defense scroll')
end

for _,change in ipairs({'point','cast'}) do
    local s,b,_,_,_,consider,submit,env=itemFixture('post-fight','clear')
    local d,target,cast,motive,followUp=consider()
    if change=='point' then target=target+500 else cast='unit' end
    submit(d,target,cast,motive,followUp)
    check(#s.orders==0 and #s.submissions==0,'changed '..change..' cannot borrow the selected proposal qualification')
end

local function setup()
    local s,b,tower,J,env,commit,actor=ownerFixture()
    J.GetDefenseTeleportActionDelay=function()return 4.5 end
    local primary=actor(0,{x=-7000,y=-6200,z=0})
    local p={lane=3,building=tower,role='cover',landing=tower.location,deadline=s.now+12,
        primary={hero=primary,reach=650},reach=650,source='post-fight',firstActionEvidence={eta=4.5,evaluatedAt=s.now}}
    return s,b,tower,J,env,commit,primary,p,actor
end

do
    local s,b,tower,J,env,commit,primary,p=setup()
    local ok,why=J.CanSubmitDefenseTeleport(b,p)
    check(not ok and why=='clearer-not-inbound-or-near',
        'a nominated distant uncommitted clearer cannot justify a cover scroll')
    primary.location=tower.location
    check(J.CanSubmitDefenseTeleport(b,p),'a real nearby clearer and visible hero threat retain cover')
    s.sight.count=0
    ok,why=J.CanSubmitDefenseTeleport(b,p)
    check(not ok and why=='no-visible-cover-threat','a creep-only wave does not create cover need')
    p.role='clear'
    check(J.CanSubmitDefenseTeleport(b,p),'the same creep-only demand still permits its clearer')
    s.sight={waveSize=0,count=0,eta=0,underAttack=false,heroAttacking=false}
    check(not J.CanSubmitDefenseTeleport(b,p),'an empty tower cannot justify either role')
end

for _,cause in ipairs({'expired','too-late','initial-action-budget','invalid-delay','missing-action-budget',
    'dead','low-hp','urgent-retreat','invalid-building'}) do
    local s,b,tower,J,env,commit,primary,p=setup();p.role='clear'
    if cause=='expired'then p.deadline=s.now
    elseif cause=='too-late'then p.deadline=s.now+4.5
    elseif cause=='initial-action-budget'then p.deadline=s.now+5;p.firstActionEvidence.eta=5.5
    elseif cause=='invalid-delay'then J.GetDefenseTeleportActionDelay=function()return 0/0 end
    elseif cause=='missing-action-budget'then p.firstActionEvidence=nil
    elseif cause=='dead'then b.alive=false
    elseif cause=='low-hp'then b.hp=.49
    elseif cause=='urgent-retreat'then b.retreat=true
    elseif cause=='invalid-building'then tower.valid=false end
    check(not J.CanSubmitDefenseTeleport(b,p),cause..' must fail before actual TP submission')
end

do
    local s,b,tower,J,env,commit,primary,p,actor=setup()
    local clear=commit('clear');p.primary.hero=b
    -- Use another real fixture actor; actual matching task/channel proves
    -- inbound need under the original adapter's contract.
    local cover=actor(5,{x=-7400,y=1600,z=0})
    check(J.CanSubmitDefenseTeleport(cover,p),'an actual matching clear submission retains its original short grace')
    s.now=s.now+.2;b.teleporting=true
    check(J.CanSubmitDefenseTeleport(cover,p),'a matching real inbound clear channel retains cover')
    b.ohaDefenseTPTask.deadline=s.now
    check(not J.CanSubmitDefenseTeleport(cover,p),'an expired clearer cannot be revived by a channel modifier')
end

-- Once the actual item has been submitted, the modifier can lag one frame.
-- A vanished need finishes on landing, not before its original acknowledgement
-- window; there is no extra grace, task renewal or movement command.
do
    local s,b,tower,J,env,commit=setup()
    local task=commit('clear');local original=task.deadline
    s.sight={waveSize=0,count=0,underAttack=false,heroAttacking=false}
    s.now=s.now+.1
    check(J.GetDefenseTeleportDuty(b)=='clear' and task.phase=='submitted' and task.cancelOnLand,
        'an issued scroll must keep its bounded acknowledgement owner before the modifier appears')
    check(s.laneDesire()==0 and s.laneThink()==nil,'both Lane consumers defer to the acknowledged item boundary')
    s.now=s.now+.1;b.teleporting=true
    check(J.GetDefenseTeleportDuty(b)=='clear' and task.phase=='inflight','real channel preserves cancellation-on-land')
    s.now=s.now+3;b.teleporting=false;b.location=tower.location
    check(J.GetDefenseTeleportDuty(b)==nil and task.releaseReason=='no-longer-needed' and task.deadline==original,
        'empty landing releases the same original deadline without forcing a tower action')
end

do
    local s,b,tower,J,env,commit=setup();local task=commit('clear')
    s.sight={waveSize=0,count=0,underAttack=false};s.now=s.now+1
    check(J.GetDefenseTeleportDuty(b)==nil and task.releaseReason=='channel-not-observed',
        'no modifier and no displacement still end at the original one-second acknowledgement bound')
end

do
    local s,b,tower,J,env,commit,primary,p=setup()
    J.Customize.TestDefenseTPHandoff=false
    env.DotaTime=function()error('disabled gate reads no current time')end
    J.GetOuterTowerThreat=function()error('disabled gate reads no extra demand')end
    check(J.CanSubmitDefenseTeleport(b,p),'disabled pilot preserves its old item selection')
end
print('PASS: '..checks..' selected TP demand, shared owner and original acknowledgement checks')
