-- The real picker deliberately leaves core approachStep empty: the original
-- Lane caller materializes a position for {hitCreep}. The migrated consumer
-- must perform that complete handoff, even with a nearer healthy creep.
local function read(p)local f=assert(io.open(p,'rb'));local v=f:read('*a'):gsub('\r\n','\n');f:close();return v end
local source=read('tests/test_unified_side_lane_controller.lua')
local fixture=assert(loadstring(source:sub(1,assert(source:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local shared=read('bots/FunLib/jmz_func.lua')
local a=assert(shared:find('function J.GetLaningCreepPosition(',1,true))
local z=assert(shared:find('    local cfg=J.Customize',a,true))
local realPosition=shared:sub(a,z-1)..'\nreturn nil\nend'
local count=0
local function check(v,msg)count=count+1;assert(v,msg)end
local function scene(range)
    local s=fixture(true);local b,j,e=s.bot,s.j,s.env
    b.range=range or 150;s.now=35.6
    local hit=s.near;hit.hp=71;hit.loc=e.Vector(b.range+135,0)
    local healthy=s.unit('near-full-health',80,0);healthy.creep=true;healthy.hp=550
    healthy.name='npc_dota_creep_badguys_melee';healthy.GetHealthRegen=function()return 0 end
    healthy.GetIncomingTrackingProjectiles=function()return {}end
    s.creeps={healthy,hit};s.healthy=healthy
    setfenv(assert(loadstring(realPosition)),e)()
    return s
end
do
    local s=scene();local b,j,e=s.bot,s.j,s.env
    local hit,approach,_,urgent,point=j.GetLaningLastHitTarget(b,s.creeps,nil,j.GetLaningAttackDamage(b),{})
    check(hit==s.near and approach and urgent and point==nil,
        'real core producer returns a selected lethal-on-arrival target and deliberately delegates its position')
    s:bid(3);check(#s.orders==0,'bidding does not materialize an action submission')
    local d=b.ohaUnifiedSideLane.decision
    check(d.kind=='receive'and d.target==s.near and d.proposal.resourcePurpose=='lane-last-hit',
        'the complete consumer retains the selected resource instead of handing back because another creep is already near')
    local calls=0
    check(s.controller.CombatBid(j,b,function()calls=calls+1;return .99 end,e)==0 and calls==0,
        'a fully constructed selected resource excludes generic full Attack fallback')
    s:run();check(#s.orders==1 and s.orders[1][1]=='move'and b.ohaUnifiedSideLane.resourceLeg.target==s.near,
        'only the selected executor submits the selected creep approach')
    local leg=b.ohaUnifiedSideLane.resourceLeg;local point,deadline=leg.point,leg.deadline
    s.now=s.now+.1;b.loc=e.Vector(20,0);s.near.loc=e.Vector(b.range+145,0);s:run()
    check(#s.orders==1 and b.ohaUnifiedSideLane.resourceLeg.point==point and leg.deadline==deadline,
        'target motion cannot slide the accepted original position or deadline')
    b.loc=point;s.now=s.now+.6;s:run()
    check(#s.orders==2 and s.orders[2][1]=='attack'and s.orders[2][2]==s.near,
        'actual approach arrival hands the same still-collectible target to the original attack executor')
end
for _,range in ipairs({150,600})do
    local s=scene(range);s:run()
    check(s.orders[1]and s.orders[1][1]=='move'and s.bot.ohaUnifiedSideLane.decision.target==s.near,
        'the complete selected target construction works for attack range '..range)
end
for _,why in ipairs({'damage','control','unknown-effects','path','height','hidden','casting','queue','native-windup','mid','off'})do
    local s=scene();local b,j,e=s.bot,s.j,s.env
    if why=='damage'then s.harm=500
    elseif why=='control'then s.harm=180;s.control=true;s.enemies={s.unit(7,350,20),s.unit(8,350,-20)}
    elseif why=='unknown-effects'then s.effects='unknown';j.Customize.TestSideLaneOngoingEffects=true
    elseif why=='path'then s.blockedAt=function()return true end
    elseif why=='height'then s.badHeight=true
    elseif why=='hidden'then s.near.hidden=true;s.near.GetLocation=function()error('hidden selected target')end
    elseif why=='casting'then b.casting=true
    elseif why=='queue'then s.queued=1;s.queuedKind=6
    elseif why=='native-windup'then s.near.loc=e.Vector(100,0);b.target=s.near;b.attacking=true
    elseif why=='mid'then s.lane=e.LANE_MID
    else j.Customize.UnifiedSideLaneController=false end
    s:run();check(#s.orders==0 or b.ohaUnifiedSideLane.decision.kind=='survival',
        'constructing a core point cannot bypass existing full action/route protection: '..why)
end
do
    local s=scene();s:bid(3);s.harm=900;s:run()
    check(s.bot.ohaUnifiedSideLane.decision.kind=='survival','selected callback rechecks fresh danger instead of borrowing the position preview')
    s=scene();s:bid(3);s.bot.casting=true;s:run()
    check(#s.orders==0,'new casting commitment after the bid cannot be replaced')
end
for _,why in ipairs({'wrong-target','stale','wrong-point','wrong-purpose','missing-point'})do
    local s=scene();local real=s.j.GetLaningCreepPosition
    s.j.GetLaningCreepPosition=function(bot,lane,creeps,tower,enemies,last,purpose)
        local point,d=real(bot,lane,creeps,tower,enemies,last,purpose)
        if purpose=='lane-last-hit'then
            check(#creeps==1 and creeps[1]==s.near and last==true,'position construction is scoped to the actual selected entity')
            if why=='wrong-target'then d.target=s.healthy
            elseif why=='stale'then d.clock=d.clock-1
            elseif why=='wrong-point'then d.point=s.env.Vector(-500,0)
            elseif why=='wrong-purpose'then d.purpose='lane-setup'
            else return nil end
        end
        return point,d
    end
    s:run();check(#s.orders==0,'position construction cannot borrow a mismatched or missing permission: '..why)
    check(s.bot.ohaUnifiedSideLane.snapshot.resourceApproachRefusal~=nil,'selected construction retains its own refusal: '..why)
end
do
    local s=scene();s.creeps={s.near};s.near.hp=550;s:run()
    local original=s.bot.ohaUnifiedSideLane.resourceLeg
    check(original and original.purpose=='lane-transit','an ordinary setup begins without pretending a last-hit opportunity')
    s.now=original.deadline+.01;s.near.hp=71;s:run()
    check(s.bot.ohaUnifiedSideLane.resourceLeg.purpose=='lane-last-hit',
        'expiry of an ordinary setup cannot veto a newly qualified selected last-hit phase')
    check(s.bot.ohaUnifiedSideLane.resourceLeg.deadline~=original.deadline,
        'new resource phase is explicit; it does not falsify completion or renew the old setup leg')
    local selected=s.bot.ohaUnifiedSideLane.resourceLeg
    s.now=selected.deadline+.01;s:bid(3)
    check(s.bot.ohaUnifiedSideLane.snapshot.resourceRefusal=='resource-contact-expired',
        'the same exhausted timed last-hit approach cannot keep renewing its own deadline')
end
do
    local s=scene();s.near.loc=s.env.Vector(100,0);s:run()
    check(#s.orders==1 and s.orders[1][1]=='attack'and s.orders[1][2]==s.near,
        'ordinary already-in-range last hits retain their original producer/executor')
    s=scene();s.near.hp=550;s:run()
    check(#s.orders==0,'a nearer healthy contact does not grant speculative movement without a selected resource window')
end
print('PASS selected resource approach '..count..' checks')
