local M=dofile('bots/FunLib/lane_plan.lua')
local n=0
local function check(v,why)n=n+1;assert(v,why)end
local actor={}
local function scene()
    return {active=true,alive=true,clock=180,observedAt=180,actor=actor,lane=3,ownershipKnown=true,proposals={}}
end
local function add(s,kind,priority,action,key)
    local p={clock=s.clock,actor=s.actor,lane=s.lane,eligible=true,kind=kind,priority=priority,
        action=action or 'wait',workKey=key or 'wave:3',mode=1,bid=.74}
    s.proposals[#s.proposals+1]=p;return p
end
do
    local s=scene();add(s,'pressure',40);add(s,'receive',60);add(s,'lastHit',80);add(s,'survival',100)
    check(M.Choose(s).kind=='survival','one common priority order must win regardless of mode evaluation order')
    s.proposals[4].eligible=false
    check(M.Choose(s).kind=='lastHit','normal resources beat optional pressure and setup')
    check(M.ModeBid(M.Choose(s),1)==.74 and M.ModeBid(M.Choose(s),4)==0,'all ordinary mode bids share one winner')
end
for _,bad in ipairs({'clock','actor','lane','eligible','priority','workKey'})do
    local s=scene();local p=add(s,'lastHit',80)
    p[bad]=bad=='priority' and 0/0 or bad=='workKey' and 99 or nil
    check(M.Choose(s).kind=='observe','malformed/stale proposal cannot acquire: '..bad)
end
for _,action in ipairs({'attack','move','cast','drag','camp','native'})do
    local s=scene();local p=add(s,'receive',60,action)
    if action=='attack' then p.target={};p.targetVisible=true
    elseif action=='move' then p.point={x=1,y=1};p.routeKnown=true
    elseif action=='cast' then p.target={};p.targetVisible=true;p.ability={}
    elseif action=='drag' then p.target={};p.targetVisible=true;p.point={x=1,y=1}
    elseif action=='camp' then p.camp={} end
    check(M.Choose(s).kind=='receive','qualified leaf action can be selected: '..action)
end
do
    local s=scene();add(s,'lastHit',80)
    s.macro={actor=actor,lane=3,clock=180,accepted=false,reason='post-fight-proposal'}
    check(M.Choose(s).kind=='lastHit','an unselected post-fight proposal is not acquired ownership')
    s.macro.accepted=true
    check(M.Choose(s).kind=='delegate','actual accepted macro work takes over explicitly')
    check(M.ModeBid(M.Choose(s),1)==nil,'delegation returns old expert responsibility, not a fake zero bid')
    s.macro.clock=179
    check(M.Choose(s).kind=='lastHit','stale macro cannot hold the lane')
end
do
    local s=scene();add(s,'lastHit',80)
    s.commitment={actor=actor,lane=3,clock=180,current=true,actual=true,receipt={},mode=1,bid=.90}
    check(M.Choose(s).kind=='protect','real unreleased resource attack retains its commitment')
    s.mustEscape=true;add(s,'survival',100)
    check(M.Choose(s).kind=='survival','an immediate lethal escape can preempt an ordinary swing')
    s.commitment.hard=true
    check(M.Choose(s).kind=='protect','a current channel/cast/queue is not cancelled by movement')
    s.commitment.actual=false
    check(M.Choose(s).kind=='survival','a submission or a log alone does not prove execution')
end
do
    local s=scene();add(s,'lastHit',80)
    s.commitment={actor=actor,lane=3,clock=180,current=true,actual=false,receipt={},mode=1,bid=.90,
        pending=true,pendingUntil=180.10,reason='resource-submission-grace'}
    check(M.Choose(s).reason=='resource-submission-grace','a short submission grace is explicitly different from actual windup')
    s.commitment.pendingUntil=181
    check(M.Choose(s).kind=='lastHit','a rolling or excessive submission grace cannot keep fake execution alive')
end
do
    local s=scene();local p=add(s,'receive',60,'move');p.point={x=2,y=2};p.routeKnown=true
    local a=M.Choose(s);local work,phase=M.Advance(nil,a)
    check(phase=='selected' and work.startedAt==180,'new work acquires once')
    s.clock=181;s.observedAt=181;p.clock=181;p.kind='lastHit';p.priority=80;p.action='attack';p.target={};p.targetVisible=true
    local b=M.Choose(s);local nextWork,nextPhase=M.Advance(work,b)
    check(nextPhase=='continued' and nextWork.startedAt==180,'arrival -> shot keeps one wave responsibility without rearm')
    check(nextWork.target==p.target,'the continuing wave keeps the current target, not its old approach target')
    p.mode=3
    nextWork,nextPhase=M.Advance(nextWork,M.Choose(s))
    check(nextPhase=='continued','engine mode changes cannot silently release a continuous work item')
    local stopped,why=M.Advance(nextWork,{clock=182,actor=actor,lane=3,kind='delegate'})
    check(stopped==nil and why=='delegated','actual macro takeover releases the complete work responsibility')
end
do
    local s=scene();add(s,'lastHit',80);s.ownershipKnown=false
    check(M.Choose(s).kind=='observe','unknown ownership does not invent permission')
    s.ownershipKnown=true;s.observedAt=179
    check(M.Choose(s).kind=='observe','stale snapshot cannot dispatch')
end
print('PASS unified lane decision/lifecycle '..n..' checks')
