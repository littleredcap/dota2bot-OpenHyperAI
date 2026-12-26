local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,why=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why)end end
local function distance(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)end
local function setup(x,y,hp,maxhp)
 local s=opening();s.clock=92.333;s.bot.v.name='npc_dota_hero_shadow_shaman'
 s.bot.v.x,s.bot.v.y,s.bot.v.hp,s.bot.v.maxhp=x or 6234,y or -3927,hp or 244,maxhp or 680
 s.env.TOWER_TOP_1,s.env.TOWER_TOP_2,s.env.TOWER_TOP_3=0,1,2
 s.env.TOWER_MID_1,s.env.TOWER_MID_2,s.env.TOWER_MID_3=3,4,5
 s.env.TOWER_BOT_1,s.env.TOWER_BOT_2,s.env.TOWER_BOT_3=6,7,8
 s.env.TEAM_NEUTRAL=4
 s.j.GetTeamFountain=function()return{x=-7175,y=-6670}end
 -- Execute the real production helper: it extends by the requested distance.
 -- Engine vectors implement arithmetic; the test must not silently clamp it.
 local vector,mt
 vector=function(x,y,z)return setmetatable({x=x,y=y,z=z or 0},mt)end
 mt={__add=function(a,b)return vector(a.x+b.x,a.y+b.y,(a.z or 0)+(b.z or 0))end,
  __sub=function(a,b)return vector(a.x-b.x,a.y-b.y,(a.z or 0)-(b.z or 0))end,
  __mul=function(a,b)if type(a)=='number'then a,b=b,a end;return vector(a.x*b,a.y*b,(a.z or 0)*b)end,
  __div=function(a,b)return vector(a.x/b,a.y/b,(a.z or 0)/b)end}
 s.env.Vector=vector
 local makeUnit=s.unit
 local function wrap(unit)local old=unit.GetLocation;unit.GetLocation=function(u)local p=old(u);return vector(p.x,p.y,p.z)end;return unit end
 s.unit=function(v)return wrap(makeUnit(v))end;wrap(s.bot)
 s.j.GetLocationTowardDistanceLocation=assert(s.actualGeometryToward)
 s.enemy=s.unit{hero=true,team=3,x=s.bot.v.x,y=s.bot.v.y+200,range=150,damage=65,interval=1.1}
 s.enemies={s.enemy};s.nearby={s.unit{pid=-1,x=s.bot.v.x+200,y=s.bot.v.y}}
 s.home=s.unit{building=true,tower=true,team=2,x=4860,y=-6379,range=700,hp=1800}
 s.ownTowers={[6]=s.home};s.env.GetTower=function(team,id)assert(team==2);return s.ownTowers[id]end
 function s:point()
  local emergency,r=self.j.ShouldDisengageLane(self.bot)
  assert(emergency or r.laneExit,'scene must actually request withdrawal')
  self.roam.GetDesire();self.roam.Think();return self.movements()[1],r
 end
 return s
end
local function towardsCover(s,p)
 assert(p,'no submitted waypoint');local a=s.bot:GetLocation();local goal=s.home:GetLocation()
 local dx,dy=p.x-a.x,p.y-a.y;local gx,gy=goal.x-a.x,goal.y-a.y
 assert((dx*gx+dy*gy)/math.sqrt((dx*dx+dy*dy)*(gx*gx+gy*gy))>.9,'route still bypasses own tower')
 assert(distance(a,p)<=600.001,'unbounded retreat')
end

test('R338 1:32 conditional geometry prefers available bottom cover',function()
 local s=setup();local p=s:point();towardsCover(s,p)
end)
test('R338 4:48 conditional geometry chooses cover rather than west through jungle',function()
 local s=setup(6350,-3737,552,1010);s.enemy.v.damage=150
 local p=s:point();towardsCover(s,p)
end)
test('R338 7:27 conditional geometry preserves tower access',function()
 local s=setup(5799,-5197,466,880);s.enemy.v.damage=130
 local p=s:point();towardsCover(s,p)
end)
test('destination screening is not a new movement writer',function()
 local s=setup();assert(s.roam.GetDesire()>1 and #s.movements()==0)
 assert(not s.bot.publicLaneRetreat,'desire acquired a route')
end)
test('a completed command is remembered only by the existing owner',function()
 local s=setup();local p=s:point();assert(#s.movements()==1 and s.bot.publicLaneRetreat.destination==p)
end)
test('living T2 can cover a destroyed T1',function()
 local s=setup();s.home.v.dead=true
 local t=s.unit{building=true,tower=true,team=2,x=4300,y=-6200,range=700,hp=2500};s.ownTowers[7]=t;s.home=t
 local p=s:point();towardsCover(s,p)
end)
test('missing towers keep the ordinary homeward fallback',function()
 local s=setup();s.ownTowers={};local p=s:point();local old=s.j.GetLocationTowardDistanceLocation(s.bot,s.j.GetTeamFountain(),600)
 assert(distance(p,old)<.01)
end)
test('a visible interceptor must not be crossed on the way to cover',function()
 local s=setup();s.enemy.v.x,s.enemy.v.y=5840,-4420;s.bot.v.hp=180
 local p=s:point();assert(p,'no lateral escape around the blocker')
 local a,b,c=s.bot:GetLocation(),p,s.enemy:GetLocation();local dx,dy=b.x-a.x,b.y-a.y
 local k=math.max(0,math.min(1,((c.x-a.x)*dx+(c.y-a.y)*dy)/(dx*dx+dy*dy)))
 assert(distance({x=a.x+k*dx,y=a.y+k*dy},c)+32>=distance(a,c),'route closes on interceptor')
end)
test('unsafe emergency fallback does not bypass passability',function()
 local s=setup();s.bot.v.hp=10;s.env.IsLocationPassable=function()return false end
 assert(s.roam.GetDesire()==0,'unexecutable movement monopolized the mode')
 s.roam.Think();assert(#s.movements()==0,'executor invented an unchecked homeward point')
end)
test('no point cannot destroy an unrelated queue',function()
 local s=setup();s.bot.v.hp=10;s.bot.v.queued=1;s.env.IsLocationPassable=function()return false end
 s.roam.GetDesire();s.roam.Think();assert(#s.actions==0,'no-point withdrawal cleared unrelated work')
end)
test('an unsafe TP is still cancelled even if every movement point is blocked',function()
 local s=setup();s.bot.v.hp=10;s.bot.v.modifiers={modifier_teleporting=true};s.bot.v.modifierDurations={modifier_teleporting=3};s.env.IsLocationPassable=function()return false end
 assert(s.roam.GetDesire()>1);s.roam.Think()
 assert(#s.movements()==0);assert(s.actions[1] and s.actions[1][1]=='clear','unsafe TP was left running')
end)
test('current creep attack windup is protected from ordinary rerouting',function()
 local s=setup();s.bot.v.activity=s.env.ACTIVITY_ATTACK
 s.roam.GetDesire();s.roam.Think();assert(#s.movements()==0)
end)
test('ordinary rerouting does not break a channel',function()
 local s=setup();s.bot.v.channel=true;s.roam.GetDesire();s.roam.Think();assert(#s.movements()==0)
end)
test('an already executing valid leg is not repeatedly resubmitted',function()
 local s=setup();s:point();s.clock=s.clock+.1;s.bot.v.action=s.env.BOT_ACTION_TYPE_MOVE_TO
 s.roam.GetDesire();s.roam.Think();assert(#s.movements()==1)
end)
test('R334 healthy solo collection is still admitted by native lane',function()
 local s=setup();s.bot.v.hp,s.bot.v.maxhp,s.bot.v.recentDamage=779,860,false;s.allies={}
 assert(s.roam.GetDesire()==0 and #s.movements()==0)
end)
test('R335 hidden contacts alone do not manufacture a withdrawal',function()
 local s=setup();s.bot.v.hp,s.bot.v.maxhp,s.bot.v.recentDamage=379,800,false;s.enemy.v.hidden=true
 s.enemy.GetLocation=function()error('hidden location')end
 assert(s.roam.GetDesire()==0 and #s.movements()==0)
end)
test('hidden source geometry is not read by destination selection',function()
 local s=setup();local enemy=s.enemy;enemy.v.hidden=true;enemy.GetLocation=function()error('private geometry')end
 local r={heroThreatSources={[enemy]=true},carriedDamageRadius=0}
 assert(s.j.GetLaneRetreatDestination(s.bot,r),'no route');assert(#s.actions==0)
end)
test('active ground effect keeps the existing outward direction',function()
 local s=setup();local r={fieldPresent=true,heroThreatSources={},carriedDamageRadius=0}
 local p=s.j.GetLaneRetreatDestination(s.bot,r);local old=s.j.GetLocationTowardDistanceLocation(s.bot,s.j.GetTeamFountain(),600)
 assert(distance(p,old)<.01 and #s.movements()==0)
end)
test('middle lane keeps its original escape direction',function()
 local s=setup();s.bot.GetAssignedLane=function()return 2 end
 local p=s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={}});local old=s.j.GetLocationTowardDistanceLocation(s.bot,s.j.GetTeamFountain(),600)
 assert(distance(p,old)<.01)
end)
test('tower candidate cannot enter a visible hostile tower radius',function()
 local s=setup();local hostile=s.unit{building=true,tower=true,team=3,x=5980,y=-4500,range=700,hp=1800}
 s.bot.GetNearbyTowers=function(_,_,enemy)return enemy and{hostile}or{}end
 local p=s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={},carriedDamageRadius=0})
 assert(p and distance(p,hostile:GetLocation())>732,'entered hostile tower')
end)
test('already aggressive neutral is considered without a carried area effect',function()
 local s=setup();local neutral=s.unit{team=4,x=5980,y=-4470,range=200};neutral.v.attackTarget=s.bot;s.neutrals={neutral}
 local p=s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={},carriedDamageRadius=0})
 assert(p and distance(p,neutral:GetLocation())>232,'walked through a focused neutral')
end)
test('focused neutral with a copied own target remains a route obstacle',function()
 local s=setup();local neutral=s.unit{team=4,x=5980,y=-4470,range=200}
 neutral.v.attackTarget=s.unit(s.bot.v);s.neutrals={neutral}
 local p=s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={},carriedDamageRadius=0})
 assert(p and distance(p,neutral:GetLocation())>232,'copied target hid an aggressive neutral')
end)
test('a passive neutral with no carried area does not ban ordinary retreat',function()
 local s=setup();s.neutrals={s.unit{team=4,x=5980,y=-4470,range=200}}
 local p=s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={},carriedDamageRadius=0});towardsCover(s,p)
end)
test('hidden neutral state is never inspected',function()
 local s=setup();local n=s.unit{team=4,hidden=true};s.neutrals={n};n.GetAttackTarget=function()error('hidden target')end;n.GetLocation=function()error('hidden neutral')end
 assert(s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={},carriedDamageRadius=0}))
end)
test('invalid tower range is not treated as real cover',function()
 local s=setup();s.home.v.range=0
 local p=s:point();local old=s.j.GetLocationTowardDistanceLocation(s.bot,s.j.GetTeamFountain(),600);assert(distance(p,old)<.01)
end)
test('a newly blocked point is rechecked before preserving the walking leg',function()
 local s=setup();local first=s:point();s.clock=s.clock+.1;s.bot.v.action=s.env.BOT_ACTION_TYPE_MOVE_TO
 s.env.IsLocationPassable=function(point)return distance(point,first)>.01 end
 s.roam.GetDesire();s.roam.Think();local moves=s.movements()
 assert(#moves==2 and distance(moves[2],first)>.01,'kept walking toward a now-invalid point')
end)
test('loss of the chosen tower releases that cover route immediately',function()
 local s=setup();local first=s:point();s.clock=s.clock+.1;s.bot.v.action=s.env.BOT_ACTION_TYPE_MOVE_TO
 s.home.v.dead=true;s.ownTowers[7]=s.unit{building=true,tower=true,team=2,x=4000,y=-6300,range=700,hp=2500}
 s.roam.GetDesire();s.roam.Think();local moves=s.movements()
 assert(#moves==2 and distance(moves[2],first)>.01,'dead cover kept its leg')
end)
test('a newly visible interceptor can invalidate an executing route',function()
 local s=setup();local first=s:point();s.clock=s.clock+.1;s.bot.v.action=s.env.BOT_ACTION_TYPE_MOVE_TO
 s.enemy.v.x=(s.bot.v.x+first.x)/2;s.enemy.v.y=(s.bot.v.y+first.y)/2
 s.roam.GetDesire();s.roam.Think();local moves=s.movements()
 assert(#moves==2 and distance(moves[2],first)>.01,'fresh interception was ignored')
end)
test('the shared production helper really extrapolates rather than clamping',function()
 local s=setup();local here=s.bot:GetLocation();local target=s.env.Vector(here.x+100,here.y)
 local p=s.j.GetLocationTowardDistanceLocation(s.bot,target,600)
 assert(math.abs(distance(here,p)-600)<.001 and distance(p,target)>499)
end)
local function shortCover(dx,dy)
 local s=setup();local goal=s.j.GetLocationTowardDistanceLocation(s.home,s.j.GetTeamFountain(),300)
 s.bot.v.x,s.bot.v.y=goal.x+dx,goal.y+dy
 local origin=s.bot:GetLocation();local p=s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={},carriedDamageRadius=0})
 assert(p,'missing short cover candidate')
 assert(distance(origin,p)<=distance(origin,goal)+.001,'planner overshot nearby cover')
 assert(distance(p,goal)<.001,'unobstructed bounded leg did not end at its cover goal')
 return s,p
end
test('near tower cover ahead is a bounded actual leg',function()shortCover(150,0)end)
test('near tower cover behind cannot be overshot toward the enemy',function()shortCover(-150,0)end)
test('near tower cover diagonally keeps the same finite goal',function()shortCover(120,140)end)
test('R3424:59 conditional geometry respects the112-unit cover distance',function()
 local s=setup(4491,-6475,387,930);local goal=s.j.GetLocationTowardDistanceLocation(s.home,s.j.GetTeamFountain(),300)
 local p=s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={},carriedDamageRadius=0})
 assert(distance(s.bot:GetLocation(),p)<=distance(s.bot:GetLocation(),goal)+.001,'conditional close-cover leg still extends600')
end)
test('long actual-vector cover approaches remain bounded to600',function()
 local s=setup();local p=s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={}})
 assert(p and distance(s.bot:GetLocation(),p)<=600.001);towardsCover(s,p)
end)
test('being exactly at cover never produces non-finite coordinates',function()
 local s=setup();local goal=s.j.GetLocationTowardDistanceLocation(s.home,s.j.GetTeamFountain(),300)
 s.bot.v.x,s.bot.v.y=goal.x,goal.y
 local p=s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={}})
 if p then assert(p.x==p.x and p.y==p.y and math.abs(p.x)<math.huge and math.abs(p.y)<math.huge)end
end)

-- Replayed public geometry tests the goal handoff, not the engine pathfinder.
-- Only the existing movement owner acknowledges an actual submitted point.
local function routedLeg(s)
 local risk={heroThreatSources={},carriedDamageRadius=0}
 local p=s.j.GetLaneRetreatDestination(s.bot,risk)
 assert(p,'no route point');s.j.NoteLaneRetreatSubmission(s.bot,p,risk)
 return p
end
local function approachR343Cover()
 local s=setup(4952,-6103,216,1010);s.enemies={}
 local p=routedLeg(s);local goal=s.j.GetLocationTowardDistanceLocation(s.home,s.j.GetTeamFountain(),300)
 assert(distance(p,goal)<.01,'conditional approach did not reach tower goal')
 s.bot.v.x,s.bot.v.y=4632,-6334;s.clock=s.clock+1.3
 return s,goal
end

test('R343 cover-to-recovery does not reselect the passed tower behind us',function()
 local s=approachR343Cover();local p=routedLeg(s)
 assert(distance(p,s.j.GetTeamFountain())<distance(s.bot:GetLocation(),s.j.GetTeamFountain()))
 s.bot.v.x,s.bot.v.y=3836,-6352;s.clock=s.clock+2.5
 p=routedLeg(s)
 assert(distance(p,s.j.GetTeamFountain())<distance(s.bot:GetLocation(),s.j.GetTeamFountain()),'cover/fountain/cover reversal')
end)

test('an already reached cover goal cannot start a repeated600-unit loop',function()
 local s=setup();s.enemies={};local goal=s.j.GetLocationTowardDistanceLocation(s.home,s.j.GetTeamFountain(),300)
 s.bot.v.x,s.bot.v.y=goal.x,goal.y
 for i=1,4 do
  local origin=s.bot:GetLocation();local p=routedLeg(s)
  assert(distance(p,s.j.GetTeamFountain())<distance(origin,s.j.GetTeamFountain()),'recovery moved back to passed cover')
  s.bot.v.x,s.bot.v.y=p.x,p.y;s.clock=s.clock+2
 end
end)

test('planning a cover transition does not acquire it before dispatch',function()
 local s=approachR343Cover();local previous=s.bot.publicLaneRetreat
 local destination,deadline,anchor=previous.destination,previous.deadline,previous.anchorTower
 for i=1,3 do s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={}})end
 assert(s.bot.publicLaneRetreat==previous and previous.destination==destination and previous.deadline==deadline and previous.anchorTower==anchor,'query committed a new goal')
end)

test('recovered lane release allows a genuinely new trade to use the tower again',function()
 local s=approachR343Cover();routedLeg(s);s.bot.v.x,s.bot.v.y=3836,-6352;s.clock=s.clock+3
 s.enemies={};s.bot.v.hp,s.bot.v.maxhp,s.bot.v.recentDamage=800,800,false
 local emergency,r=s.j.ShouldDisengageLane(s.bot)
 assert(not emergency and not r.laneExit and not s.bot.publicLaneRetreat,'recovery phase monopolized healthy lane')
 local p=s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={}})
 assert(distance(p,s.home:GetLocation())<distance(s.bot:GetLocation(),s.home:GetLocation()),'new trade could never choose cover again')
end)

test('R3434:10 solo XP collection survives the observed nonlethal risk input',function()
 local s=setup(5601,-5814,422,800);s.allies={};s.enemies={}
 s.j.GetVisibleThreatBudget=function()return{damage=140,heroDamage=140,fieldPresent=false,dotDamage=0,possibleDotDamage=0,heroThreatSources={}}end
 local emergency,r=s.j.ShouldDisengageLane(s.bot)
 assert(not emergency and not r.laneExit and not s.bot.publicLaneRetreat,'profitable solo collection was denied')
end)

test('R3434:30 low-health solo recovery with no current threat keeps native lane',function()
 local s=setup(4491,-6160,295,800);s.allies={};s.enemies={};s.bot.v.recentDamage=false
 assert(s.roam.GetDesire()==0 and #s.movements()==0 and not s.bot.publicLaneRetreat)
end)


test('a carried effect without positional danger releases the completed goal',function()
 local s=approachR343Cover();local p=routedLeg(s)
 s.bot.v.x,s.bot.v.y=p.x,p.y;s.clock=s.clock+3;s.enemies={}
 s.j.GetVisibleThreatBudget=function()return{damage=20,heroDamage=0,fieldPresent=false,dotDamage=20,possibleDotDamage=0,heroThreatSources={}}end
 local emergency,r=s.j.ShouldDisengageLane(s.bot)
 assert(not emergency and not r.laneExit and not s.bot.publicLaneRetreat,'nonlethal carried effect kept the old goal')
end)

test('a field clearing after real cover departure cannot revive the passed tower',function()
 local s=approachR343Cover();local r={fieldPresent=true,heroThreatSources={},carriedDamageRadius=0}
 local p=s.j.GetLaneRetreatDestination(s.bot,r);assert(p);s.j.NoteLaneRetreatSubmission(s.bot,p,r)
 s.bot.v.x,s.bot.v.y=3836,-6352;s.clock=s.clock+3
 p=routedLeg(s)
 assert(distance(p,s.j.GetTeamFountain())<distance(s.bot:GetLocation(),s.j.GetTeamFountain()),'field-clear lost the completed cover visit')
end)


test('a changed approach position still compares nearer live cover',function()
 local s=setup();s.enemies={};routedLeg(s)
 local other=s.unit{building=true,tower=true,team=2,x=3850,y=-6000,range=700,hp=2500}
 s.ownTowers[7]=other;s.bot.v.x,s.bot.v.y=4000,-6000;s.clock=s.clock+10
 local p=s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={}})
 local expected=s.j.GetLocationTowardDistanceLocation(other,s.j.GetTeamFountain(),300)
 assert(p and distance(p,expected)<.01,'old approach goal hid nearer valid cover')
end)

-- A new withdrawal must not forget physical progress when the last
-- movement finished, native Retreat took over, or a DoT tick re-admitted it.
local function recovering(x,y,hp)
 local s=setup(x,y,hp,1010);s.enemies={};s.bot.v.name='npc_dota_hero_skeleton_king'
 s.bot.v.recentDamage=true
 return s
end
local function progresses(s,p)
 local f=s.j.GetTeamFountain()
 assert(p and distance(p,f)<distance(s.bot:GetLocation(),f),'reselected passed outer cover')
end
test('R413 510.067 a fresh low-health retreat after a Word tick',function()
 local s=recovering(4026,-6367,48)
 progresses(s,s.j.GetLaneRetreatDestination(s.bot,{damage=0,heroThreatSources={},dotUnknown=true}))
end)
test('R414 435.967 renewed after linked loss uses the deeper live tower',function()
 local s=recovering(2611,-6172,111)
 local inner=s.unit{building=true,tower=true,team=2,x=-360,y=-6257,range=700,hp=2200}
 s.ownTowers[7]=inner
 local r={damage=0,heroThreatSources={},linkedHealthLossAge=.533}
 local p=s.j.GetLaneRetreatDestination(s.bot,r)
 progresses(s,p);assert(r.nextRetreatAnchor==inner,'skipped usable homeward tower')
end)
test('R414 437.8 a second order without any prior route still retreats',function()
 local s=recovering(3145,-6231,115)
 local p=s:point();progresses(s,p)
 assert(#s.movements()==1,'another movement writer')
end)
test('a recovery goal is recomputed after a previous cover leg expires',function()
 local s=recovering(5432,-6041,135);routedLeg(s)
 s.bot.v.x,s.bot.v.y=2960,-6180;s.clock=s.clock+10
 progresses(s,routedLeg(s))
end)
test('a previously useful tower cannot pull a quiet recovering actor back during recheck',function()
 local s=recovering(2611,-6172,111);s.bot.v.hp=810
 local p=routedLeg(s);towardsCover(s,p)
 s.bot.v.hp=111;s.clock=s.clock+.1
 local leg=s.bot.publicLaneRetreat
 local risk={heroThreatSources={},damage=0,heroDamage=0,towerDamage=0,fieldPresent=false}
 s.j.GetVisibleThreatBudget=function()return risk end
 local _,r=s.j.ShouldDisengageLane(s.bot)
 assert(r.laneExit,'lost retreat');progresses(s,r.laneExit.destination)
 assert(s.bot.publicLaneRetreat==leg and leg.destination==p,'query changed dispatch')
end)
test('an actual pursuer behind the actor can still justify reaching outward cover',function()
 local s=recovering(4026,-6367,48)
 s.enemy.v.x,s.enemy.v.y=3780,-6367;s.enemies={s.enemy}
 local p=s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={[s.enemy]=true},damage=220})
 towardsCover(s,p)
end)
test('low health does not exclude still-homeward cover',function()
 local s=recovering(5320,-5700,111)
 towardsCover(s,s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={},damage=0}))
end)
test('healthy new trade can choose the outer tower after natural recovery',function()
 local s=recovering(4026,-6367,800)
 towardsCover(s,s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={},damage=0}))
end)
test('both factions compare progress relative to their own fountain',function()
 local s=recovering(-4026,6367,48)
 s.home.v.x,s.home.v.y=-4860,6379
 s.j.GetTeamFountain=function()return{x=7175,y=6670}end
 progresses(s,s.j.GetLaneRetreatDestination(s.bot,{heroThreatSources={},damage=0}))
end)

-- R422 near 550.467, snapshot geometry with fitted public contact
-- membership, hulls and passability. Keep the actual route planner.
local function surrounded()
 local s=setup(-5973,5169,679,1240)
 s.clock=550.333;s.bot.v.name='npc_dota_hero_dragon_knight'
 s.bot.GetAssignedLane=function()return 1 end
 s.home.v.x,s.home.v.y=-6336,1856
 s.ownTowers={[0]=s.home}
 s.towers={s.unit{team=3,tower=true,building=true,x=-5275,y=6036,range=700}}
 s.enemies={}
 s.risk={damage=577,heroDamage=577,heroThreatSources={}}
 for i,p in ipairs({{-5917,5335,150,'skeleton_king'},{-6152,5181,150,'dragon_knight'},{-5760,4765,600,'warlock'}})do
    local u=s.unit{team=3,hero=true,hp=815,maxhp=1100,pid=4+i,x=p[1],y=p[2],range=p[3],name='npc_dota_hero_'..p[4]}
    function u:GetBoundingRadius()return 24 end
    s.enemies[i]=u;s.risk.heroThreatSources[u]=true
 end
 function s.bot:GetBoundingRadius()return 24 end
 function s:escape()return self.j.GetLaneRetreatDestination(self.bot,self.risk)end
 return s
end
test('R422 escape opens distance to all three while heading home',function()
 local s=surrounded();local p=s:escape();assert(p,'no exit from crossfire')
 local a=s.bot:GetLocation();local f=s.j.GetTeamFountain()
 assert(distance(p,f)<distance(a,f) and distance(p,a)<=600.01 and #s.actions==0)
 for _,u in ipairs(s.enemies)do
    local c=u:GetLocation();assert(distance(p,c)>distance(a,c))
    for k=0,100 do
        local step={x=a.x+(p.x-a.x)*k/100,y=a.y+(p.y-a.y)*k/100}
        assert(distance(step,c)>=math.max(96,.75*distance(a,c)))
    end
 end
end)
test('R422 without hull methods do not invent enlarged melee reach',function()
 local s=surrounded();s.bot.GetBoundingRadius=nil
 local p=s:escape()
 if p then
    local a=s.bot:GetLocation()
    for k=0,100 do
        local step={x=a.x+(p.x-a.x)*k/100,y=a.y+(p.y-a.y)*k/100}
        assert(distance(step,s.enemies[2]:GetLocation())>150)
    end
 end
end)
for name,edit in pairs({
 healthy=function(s)s.bot.v.hp=1240 end,
 stale=function(s)s.bot.v.recentDamage=false end,
 impassable=function(s)s.env.IsLocationPassable=function()return false end end,
 enemyTower=function(s)s.towers[2]=s.unit{team=3,tower=true,building=true,x=-6230,y=4860,range=700}end,
 camp=function(s)
    s.risk.carriedDamageRadius=400
    s.neutrals={s.unit{team=4,x=-6230,y=4860,range=250}}
 end,
 noContact=function(s)for _,u in ipairs(s.enemies)do u.v.range=10 end end,
})do
 test('no extra route when '..name,function()
    local s=surrounded();edit(s);assert(not s:escape())
 end)
end
test('R422 no private data from an unseen fourth attacker',function()
 local s=surrounded()
 local hidden=s.unit{team=3,hero=true,pid=9,hidden=true}
 function hidden:GetLocation()error('fog position')end
 function hidden:GetAttackRange()error('fog attack range')end
 s.risk.heroThreatSources[hidden]=true
 assert(s:escape()~=nil)
end)
test('R422 confirmed three contacts but two identities cannot open a new gap',function()
 local s=surrounded()
 function s.j.GetObservedSourceKey(_,u)return u==s.enemies[3] and 'caster' or 'same'end
 assert(not s:escape())
end)
test('R422 real Roam hands the escape to one movement writer',function()
 local s=surrounded()
 s.bot.v.mode=s.env.BOT_MODE_ATTACK
 s.bot.v.target=s.enemies[1];s.bot.v.attackTarget=s.enemies[1]
 s.nearby={};s.friendly={}
 function s.j.GetVisibleThreatBudget()return s.risk end
 assert(s.roam.GetDesire()>1 and #s.movements()==0)
 s.bot.v.mode=s.env.BOT_MODE_TEAM_ROAM
 s.roam.Think()
 assert(#s.movements()==1,'missing escape move')
 local dest=s.movements()[1]
 s.clock=s.clock+.067
 s.bot.v.action=s.env.BOT_ACTION_TYPE_MOVE_TO
 assert(s.roam.GetDesire()>1);s.roam.Think()
 assert(#s.movements()==1 and s.bot.publicLaneRetreat.destination==dest,'reissued the same leg')
end)
for _,why in ipairs(errors)do io.stderr:write(why,'\n')end
print('Retreat destinations: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'retreat destination regression')
