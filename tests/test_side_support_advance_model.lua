-- Historical geometry is evidence; complete threat budgets below are fixtures.
-- This test does NOT claim R180 recorded private cooldowns, spell levels,
-- full damage predictions or the visible summon set at these moments.
local M = assert(loadfile('bots/FunLib/side_support_advance.lua'))()
local checks = 0
local function expect(result, kind, allow, why)
    checks = checks + 1
    assert(result.kind == kind and result.allow == allow, why .. ': got ' .. tostring(result.kind))
end
local function point(x, y) return {x=x,y=y} end
local function distance(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
local function risk(damage, control, cover)
    return {known=true,damage=damage,control=control,cover=cover,route=true}
end
local function observation()
    return {enabled=true,now=300,observedAt=300,hp=900,origin=point(0,0),
        current=risk(30,false,false),candidate=point(0,100),
        path={risk(40,false,false),risk(60,false,false)}}
end

-- Actual console8729/12164 geometry, independently distinguishable despite
-- similar point-to-enemy distances. cover is an explicit actor-level oracle,
-- NOT inferred from distance alone by this pure-module test.
do
    local bad = {actor=point(-6237.847168,4202.368164),target=point(-6209.136719,4305.633789),
        core=point(-6241.015625,3941.129883),enemy=point(-6055.113281,4859.621094)}
    local good = {actor=point(-6002.847656,4705.644531),target=point(-5934.440918,4899.687988),
        core=point(-5844.319824,5075.536133),enemy=point(-5741.604004,5446.692383)}
    assert(math.abs(distance(bad.target,bad.enemy)-575)<.01)
    assert(math.abs(distance(good.target,good.enemy)-580)<.01)
    assert(distance(bad.core,bad.enemy)>distance(bad.actor,bad.enemy))
    assert(distance(good.core,good.enemy)<distance(good.actor,good.enemy))
    local o=observation();o.now=340.5;o.observedAt=340.5;o.hp=763
    o.origin=bad.actor;o.candidate=bad.target
    -- Synthetic complete oracle: reachable control, low damage, no realizable cover.
    o.current=risk(70,true,false);o.path={risk(90,true,false),risk(100,true,false)}
    expect(M.Evaluate(o),'reject',false,'historical geometry with synthetic low budget rejects uncovered candidate without forcing current exit')
    -- A candidate must also be rejected before entering the unsafe control window.
    o.current=risk(10,false,false)
    expect(M.Evaluate(o),'reject',false,'safe origin does not authorize an uncovered controlled destination')
    o.now=483.4;o.observedAt=483.4;o.hp=853;o.origin=good.actor;o.candidate=good.target
    -- Another explicit oracle: the front core is currently able to act.
    o.current=risk(50,true,true);o.path={risk(55,true,true),risk(70,true,true)}
    expect(M.Evaluate(o),'enter',true,'a 580-distance trade with actual cover must survive the rewrite')
end

-- A mode-1 label does not overrule measured withdrawal. The actual R180
-- 330.30 -> 330.933 core movement is about 98 units toward its own tower.
do
    local rear=point(-6336,1856)
    local prior={point=point(-6442.452637,3710.570313),at=330.3,mode=4}
    local current=point(-6426.933105,3612.223633)
    assert(M.Withdrawing(prior,current,rear,330.933,1.6,45)==true,
        'core now in mode1 but physically withdrawing cannot certify cover')
    assert(M.Withdrawing(nil,current,rear,330.933,1.6,45)==nil,
        'missing trajectory is unknown, not a stationary or advancing core')
    assert(M.Withdrawing(prior,current,rear,332,1.6,45)==nil,
        'stale withdrawal samples cannot certify any current trend')
    assert(M.Withdrawing(prior,current,rear,330.3,1.6,45)==nil,
        'same-time repeated queries are not a new measured trajectory')
    assert(M.Withdrawing({point=point(0,100),at=10},point(0,150),point(0,0),10.5,1.6,45)==false,
        'measured movement away from the rear is not withdrawal')
    checks=checks+5
end

do
    local o=observation();o.candidate=nil;o.path=nil;o.current=risk(100,true,false)
    expect(M.Evaluate(o),'constrained',true,'potential control without a cue constrains current work without mandatory exit')
    o.hp=1000
    expect(M.Evaluate(o),'constrained',true,'full health does not erase control evidence or turn constraint into strict safety')
    o.current=risk(60,false,false)
    expect(M.Evaluate(o),'continue',true,'independent low-risk harass does not require a nearby core')
    o.candidate=point(0,100);o.path={risk(60,false,false),risk(75,false,false)}
    expect(M.Evaluate(o),'enter',true,'preserve independently safe movement/trade without cover')
end

do
    local o=observation();o.current=risk(10,true,true);o.current.directControl=true
    expect(M.Evaluate(o),'exit',false,'visible control windup aimed at actor cannot be erased by cover')
    o.current=risk(20,false,true);o.current.nonhero=220;o.current.damage=240
    expect(M.Evaluate(o),'exit',false,'visible summons can exceed actor budget without a hero control cue')
    o.current=risk(250,true,true)
    expect(M.Evaluate(o),'exit',false,'real cover never raises the existing 24-percent damage budget')
    o.current=risk(150,true,true);o.current.contacts=2
    expect(M.Evaluate(o),'exit',false,'paired reachable control retains the existing 15-percent actor budget even with cover')
    o.current.damage=120
    expect(M.Evaluate(o),'enter',true,'actual cover below the paired-control budget preserves the safe trade')
    o.current=risk(10,false,false);o.path={risk(20,false,false),risk(250,false,true)}
    expect(M.Evaluate(o),'reject',false,'danger on a later route sample vetoes the same original point')
    o.path={risk(20,false,false)};o.path[1].route=false
    expect(M.Evaluate(o),'reject',false,'a blocked or unobserved route is not safe')
end

-- Unknown inputs are distinct from an explicitly observed safe empty threat set.
for _,missing in ipairs({'current','known','damage','control','actor-age','actor-future','origin'}) do
    local o=observation()
    if missing=='current' then o.current=nil
    elseif missing=='known' then o.current.known=false
    elseif missing=='damage' then o.current.damage=nil
    elseif missing=='control' then o.current.control=nil
    elseif missing=='actor-age' then o.now=o.now+1.61
    elseif missing=='actor-future' then o.observedAt=o.now+.01
    else o.origin=nil end
    expect(M.Evaluate(o),'handoff',false,'missing/stale '..missing..' must not become zero risk or executed peel')
end

do
    local o=observation();o.current=risk(100,true,false);o.protected=true
    expect(M.Evaluate(o),'protected',false,'do not interrupt an already started necessary channel/cast/attack')
    o.protected=false;o.current.directControl=true -- explicit synthetic windup after channel
    expect(M.Evaluate(o),'exit',false,'after channel ends, real current cue still wins before optional deny')
    o.current=risk(15,false,false);o.candidate=nil;o.path=nil
    expect(M.Evaluate(o),'continue',true,'safe optional deny/farm remains eligible after channel')
    o.enabled=false;o.current=risk(900,true,false)
    expect(M.Evaluate(o),'legacy',true,'disabled switch pairs back to the old owner, not a half-enabled veto')
end

-- Qualification queries cannot mint an order or renew its fixed deadline.
-- Only Issued follows the actual original-Lane command; point/origin snapshots
-- are copied so a mutable planner point cannot rewrite an already issued order.
do
    local origin,target=point(2,3),point(4,5)
    local core={pendingCreep=17,attackOrders=0}
    local receipt=assert(M.Issued(nil,'pressure',origin,target,core,300,302,'advance'))
    assert(receipt.core==core and core.pendingCreep==17 and core.attackOrders==0)
    origin.x=900;target.y=900
    assert(receipt.origin.x==2 and receipt.point.y==5,'issued origin/point must be immutable snapshots')
    for _,now in ipairs({300.2,300.5,301.9,302.5}) do
        local o=observation();o.now=now;o.observedAt=now
        expect(M.Evaluate(o),'enter',true,'repeated fresh query is read-only qualification')
        assert(receipt.issuedAt==300 and receipt.deadline==302 and receipt.origin.x==2)
    end
    local same,why=M.Issued(receipt,'pressure',point(20,30),point(4,5),core,301,303,'advance')
    assert(same==receipt and why=='same-order' and same.deadline==302 and same.origin.x==2,
        'reissued same live command cannot prolong its deadline or overwrite the original origin')
    local invalid=M.Issued(receipt,'pressure',point(2,3),point(4,5),core,300,304,'advance')
    assert(invalid==nil,'an actual order cannot claim a receipt beyond the existing three-second bound')
    assert(core.pendingCreep==17 and core.attackOrders==0,'pure model cannot steal or change core LH ownership')
    checks=checks+5
end

print('PASS side-support pure qualification counterexamples ('..checks..' checks); historical geometry is not a full replay oracle')
