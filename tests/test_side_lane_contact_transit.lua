-- R286's >1200 coarse rejection must not suppress a separately qualified
-- short transit. Geometry is replay-like; danger inputs are explicit fixtures.
local function read(p)local f=assert(io.open(p,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s end
local src=read('tests/test_unified_side_lane_controller.lua')
local fixture=assert(loadstring(src:sub(1,assert(src:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local shared=read('bots/FunLib/jmz_func.lua')
local a=assert(shared:find('function J.GetLaningCreepPosition(',1,true))
local z=assert(shared:find('    local cfg=J.Customize',a,true))
local realPosition=shared:sub(a,z-1)..'\nreturn nil\nend'
local n=0
local function check(v,msg)n=n+1;assert(v,msg)end
local function scene()
 local s=fixture(true);local b,j,e=s.bot,s.j,s.env
 s.creeps={s.near};b.range=150;s.near.loc=e.Vector(1546,0);s.near.hp=550
 s.allied={};s.harm=0;s.enemies={};s.recentIDs={};s.now=53.37
 -- Restore the real scoped production dispatcher; the parent fixture's
 -- injected point is deliberately not an opportunity certificate here.
 setfenv(assert(loadstring(realPosition)),e)()
 return s
end
do
 local s=scene();local b,j,e=s.bot,s.j,s.env
 check(s:bid(3)>.74,'safe visible wave1546 away produces selected transit rather than native idle')
 check(#s.orders==0,'planning cannot submit or clear anything')
 local d=b.ohaUnifiedSideLane.decision
 check(d.kind=='receive'and d.proposal.resourcePurpose=='lane-transit','a short transit has its own movement purpose, not a last-hit permission')
 s:run()
 check(#s.orders==1 and s.orders[1][1]=='move','actual selected consumer submits one qualified transit')
 local leg=b.ohaUnifiedSideLane.resourceLeg;local endpoint=leg.point;local deadline=leg.deadline
 check(endpoint.x>30 and endpoint.x<=b:GetCurrentMovementSpeed()*1.7,'actual selected endpoint keeps the existing full action horizon')
 s.now=s.now+.2;b.loc=e.Vector(30,0);s.near.loc=e.Vector(1520,0);s:run()
 check(#s.orders==1 and b.ohaUnifiedSideLane.resourceLeg.point==endpoint,'moving target cannot slide the accepted endpoint')
 check(b.ohaUnifiedSideLane.resourceLeg.deadline==deadline,'same leg keeps its original deadline')
 b.loc=endpoint;s.now=s.now+1.6;s:run()
 check(#s.orders==2,'observed arrival can acquire the next fresh bounded leg without an idle rearm')
 check(b.ohaUnifiedSideLane.decision.kind=='receive','arrival does not certify a last hit or abandon the wave')
 local second=b.ohaUnifiedSideLane.resourceLeg.point
 b.loc=second;s.now=s.now+1.7;s:run()
 check(#s.orders==3 and s.orders[3][1]=='move','same wave continues to its final actual contact rather than waiting outside range')
 b.loc=b.ohaUnifiedSideLane.resourceLeg.point;s.now=s.now+1.2;s.near.hp=71;s:run()
 check(#s.orders==4 and s.orders[4][1]=='attack'and s.orders[4][2]==s.near,
  'three actual bounded arrivals hand the same now-lethal creep to the real ordinary last-hit executor')
end

do
 local s=scene();local b,j,e=s.bot,s.j,s.env
 local reach=j.GetAttackRangeToTarget(b,s.near);s.near.loc=e.Vector(reach+5,0)
 s:run();check(#s.orders==1 and s.orders[1][1]=='move',
  'a target only5 outside real reach still gets a final step beyond the executor arrival tolerance')
 local farther=s.unit('farther',1400,0);farther.creep=true;farther.hp=550
 s=scene();s.near.loc=s.env.Vector(100,0);s.creeps={s.near,farther};s:run()
 check(#s.orders==0,'already having wave contact cannot become a chase of another distant creep')
 s=scene();s.near.loc=s.env.Vector(100,0);s.near.hp=71;s.bot.target=s.near;s.bot.attacking=true
 s:run();check(#s.orders==0,'a real native creep windup already started before Think is preserved')
end
for _,core in ipairs({true,false})do
 local s=scene();s.core=core;s.bot.range=600;s.near.loc=s.env.Vector(950,0)
 s:run();check(#s.orders==1 and s.orders[1][1]=='move',
  'ranged '..(core and 'core'or 'support')..' uses the same complete risk check without a permanent origin-range rejection')
end
do
 local s=scene();local b,j,e=s.bot,s.j,s.env
 local d=j.QualifyLaneCreepApproach(b,s.lane,s.near,e.Vector(300,0),nil,s.enemies,'lane-transit')
 check(d.allow and d.kind=='stage','qualified short movement does not claim to be an in-range resource action')
 for _,p in ipairs({e.Vector(0,0),e.Vector(-100,0),e.Vector(0,150)})do
  check(not j.QualifyLaneCreepApproach(b,s.lane,s.near,p,nil,s.enemies,'lane-transit').allow,
   'a sideways/zero/away point cannot masquerade as resource progress')
 end
end
for _,why in ipairs({'hidden','path','height','damage','paired','unknownRisk','unseen','projectile','effect','cast','queue','low','mid','off'})do
 local s=scene();local b,j,e=s.bot,s.j,s.env
 if why=='hidden'then s.near.hidden=true;s.near.GetLocation=function()error('hidden target')end
 elseif why=='path'then s.blockedAt=function()return true end
 elseif why=='height'then s.badHeight=true
 elseif why=='damage'then s.harm=500
 elseif why=='paired'then s.harm=180;s.control=true;s.enemies={s.unit(7,600,500),s.unit(8,600,-500)}
 elseif why=='unknownRisk'then s.heroMissing=true
 elseif why=='unseen'then s.recentIDs={99}
 elseif why=='projectile'then s.projectileDamage=500
 elseif why=='effect'then s.effects='unknown';b.mods.modifier_warlock_fatal_bonds=true
 elseif why=='cast'then b.using=true
 elseif why=='queue'then s.queued=1
 elseif why=='low'then b.hp=250;s.mp=.1
 elseif why=='mid'then s.lane=2
 elseif why=='off'then j.Customize.UnifiedSideLaneController=false end
 s:run()
 if why=='low'then
  local d=b.ohaUnifiedSideLane.decision
  check(d.kind=='recovery'and d.proposal.recoveryHome and d.point.x<0,
   'critical low body keeps real recovery instead of a new forward transit')
 else check(#s.orders==0,'transit cannot create a new unsafe/out-of-scope move: '..why)end
end
do
 local s=scene();s:bid(3);s.harm=500;s:run()
 check(#s.orders==0,'same-clock selected risk recheck cannot borrow a safe bid')
 s=scene();s:bid(3);s.bot.using=true;s:run()
 check(#s.orders==0,'a newly started real cast retains its commitment')
 s=scene();s.near.loc=s.env.Vector(100,0);s.near.hp=71;s:run()
 check(#s.orders==1 and s.orders[1][1]=='attack','normal actual in-range lethal resource keeps its existing owner/executor')
end
print('PASS complete ordinary wave transit '..n..' checks')
