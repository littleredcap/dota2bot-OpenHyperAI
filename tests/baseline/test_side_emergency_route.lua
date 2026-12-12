-- R378/9139070514, 584.867s: WL at -6056,4471, hp656 and logged
-- lethal budget672, submitted unchecked homeward(-6116,3874).
-- Enemy positions are nearest independently sampled visible replay points.
-- This isolates route admission/execution with the captured lethal decision;
-- it does not claim to replay the whole damage forecast or prove survival.
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local passed,errors=0,{}
local function test(n,f)local ok,e=pcall(f);if ok then passed=passed+1 else errors[#errors+1]=n..': '..tostring(e)end end
local function distance(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)end
local function nearest(origin,point,enemy)
 local dx,dy=point.x-origin.x,point.y-origin.y
 local t=math.max(0,math.min(1,((enemy.x-origin.x)*dx+(enemy.y-origin.y)*dy)/(dx*dx+dy*dy)))
 return distance({x=origin.x+t*dx,y=origin.y+t*dy},enemy)
end
local function scene(name)
 local s=opening();local e,b=s.env,s.bot.v
 s.clock,s.game=584.867,735.667
 b.name,b.pid,b.x,b.y,b.hp,b.maxhp,b.range,b.mode,b.action,b.activity='npc_dota_hero_'..(name or'warlock'),4,-6056,4471,656,940,600,4,2,1502
 b.level,b.lane,b.move=7,1,350
 e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT=2,4
 e.BOT_ACTION_TYPE_IDLE,e.BOT_ACTION_TYPE_ATTACK,e.BOT_ACTION_TYPE_NONE=1,4,0
 e.TEAM_NEUTRAL=4
 e.TOWER_TOP_1,e.TOWER_TOP_2,e.TOWER_TOP_3=0,1,2
 e.TOWER_MID_1,e.TOWER_MID_2,e.TOWER_MID_3=3,4,5
 e.TOWER_BOT_1,e.TOWER_BOT_2,e.TOWER_BOT_3=6,7,8
 s.bot.GetAssignedLane=function()return b.lane end
 s.j.GetTeamFountain=function()return{x=-7175,y=-6670}end
 s.j.GetLocationTowardDistanceLocation=function(u,p,step)
  local a=u:GetLocation();local k=step/distance(a,p)
  return{x=a.x+k*(p.x-a.x),y=a.y+k*(p.y-a.y),z=0}
 end
 local function enemy(id,name,x,y)
  return s.unit{hero=true,pid=id,team=3,name='npc_dota_hero_'..name,x=x,y=y,hp=700,range=400,move=330,damage=60}
 end
 s.ss=enemy(8,'shadow_shaman',-5735.625,4164)
 s.dk=enemy(6,'dragon_knight',-5853.90625,3688.03124)
 s.wl=enemy(9,'warlock',-5706.125,3452.96875)
 s.enemies={s.ss,s.dk,s.wl};s.nearby,s.friendly={},{}
 s.ownTowers={};e.GetTower=function(team,id)assert(team==2);return s.ownTowers[id]end
 s.risk={damage=672,heroDamage=640,minionDamage=32,lethal=true,unsafe=true,disengage=true,
  sideLaneRetreatRouting=name=='skeleton_king'or name=='shadow_shaman',heroThreatSources={[s.ss]=true,[s.dk]=true,[s.wl]=true}}
 s.emergency=true
 s.j.ShouldDisengageLane=function()return s.emergency,s.risk end
 function s:route()return self.j.GetLaneRetreatDestination(self.bot,self.risk)end
 function s:execute()self.roam.GetDesire();self.roam.Think();return self.movements()[1]end
 function s:screen(point)
  assert(point,'missing safe route');local origin=self.bot:GetLocation();assert(distance(origin,point)<=600.001)
  for unit in pairs(self.risk.heroThreatSources)do if unit:CanBeSeen()then
   local p=unit:GetLocation()
   assert(nearest(origin,point,p)>distance(origin,p)-32,'route approaches visible interceptor '..unit:GetUnitName())
  end end
 end
 return s
end
test('R378 real chosen emergency waypoint must not close on visible interceptors',function()
 local s=scene();local old=s.j.GetLocationTowardDistanceLocation(s.bot,s.j.GetTeamFountain(),600)
 assert(math.abs(old.x+6116)<1 and math.abs(old.y-3874)<1)
 assert(nearest(s.bot:GetLocation(),old,s.dk:GetLocation())<distance(s.bot:GetLocation(),s.dk:GetLocation())-32)
 s:screen(s:execute());assert(#s.movements()==1)
end)
for _,name in ipairs({'warlock','dragon_knight','crystal_maiden','dazzle','sniper','skeleton_king','shadow_shaman'})do
 test('all side-lane heroes use the one screened route owner: '..name,function()
  local s=scene(name);s:screen(s:route());local n=#s.actions
  for i=1,8 do assert(s.roam.GetDesire()>1)end
  assert(#s.actions==n and not s.bot.publicLaneRetreat,'proposal acquired/sent movement')
  s.roam.Think();s:screen(s.movements()[1]);assert(#s.movements()==1)
 end)
end
test('safe ordinary homeward withdrawal retains its old endpoint',function()
 local s=scene();s.risk.heroThreatSources={};s.enemies={}
 local old=s.j.GetLocationTowardDistanceLocation(s.bot,s.j.GetTeamFountain(),600)
 assert(distance(old,s:route())<.001)
end)
test('visible blocked routes yield admission when every point is impassable',function()
 local s=scene();s.env.IsLocationPassable=function()return false end
 assert(s.roam.GetDesire()==0,'unexecutable movement monopolized mode')
end)
test('executor never invents a fallback when its fresh route check fails',function()
 local s=scene();assert(s.roam.GetDesire()>1);s.env.IsLocationPassable=function()return false end
 s.roam.Think();assert(#s.movements()==0)
end)
test('no-point refusal leaves an unrelated queue untouched',function()
 local s=scene();s.bot.v.queued=1;s.env.IsLocationPassable=function()return false end
 s.roam.GetDesire();s.roam.Think();assert(#s.actions==0)
end)
test('unsafe TP can still be cancelled when no walking point exists',function()
 local s=scene();s.bot.v.modifiers={modifier_teleporting=true};s.env.IsLocationPassable=function()return false end
 assert(s.roam.GetDesire()>1);s.roam.Think()
 assert(s.actions[1]and s.actions[1][1]=='clear'and #s.movements()==0)
end)
for _,state in ipairs({'casting','using','channel','stunned','rooted'})do
 test('route selection never submits through an existing control/ability lock: '..state,function()
  local s=scene();s.bot.v[state]=true;s:execute();assert(#s.movements()==0)
 end)
end
test('a fresh visible enemy added after selection participates in writer screening',function()
 local s=scene();assert(s.roam.GetDesire()>1)
 s.extra=s.unit{hero=true,team=3,pid=5,x=-6656,y=4471,hp=700}
 s.risk.heroThreatSources[s.extra]=true;s:screen(s:execute())
end)
test('hidden hero locations are never read by the route planner',function()
 local s=scene();for _,u in ipairs(s.enemies)do u.v.hidden=true;u.GetLocation=function()error('fog location')end end
 local old=s.j.GetLocationTowardDistanceLocation(s.bot,s.j.GetTeamFountain(),600)
 assert(distance(old,s:route())<.001)
end)
test('a visible enemy tower blocks an otherwise suitable lateral endpoint',function()
 local s=scene();local p=s:route()
 local tower=s.unit{building=true,tower=true,team=3,x=p.x,y=p.y,range=700,hp=1800}
 s.towers={tower}
 local q=s:route()
 if q then s:screen(q);assert(distance(q,tower:GetLocation())>732)end
end)
test('no route creates a new offensive action when the admission is not unsafe',function()
 local s=scene();s.emergency=false;s.risk.disengage=false;s.risk.lethal=false;s.risk.laneExit=nil
 s.roam.GetDesire();s.roam.Think();assert(#s.movements()==0)
end)
for _,why in ipairs({'time','mid','fountain'})do
 test('unchanged fallback outside the opening side-lane responsibility: '..why,function()
  local s=scene()
  if why=='time'then s.clock=600 elseif why=='mid'then s.bot.v.lane=2 else s.bot.v.fountain=750 end
  local old=s.j.GetLocationTowardDistanceLocation(s.bot,s.j.GetTeamFountain(),600)
  assert(distance(old,s:route())<.001)
 end)
end

test('R378 living Radiant top tower is a goal, not permission to cross its interceptors',function()
 local s=scene()
 s.ownTowers[0]=s.unit{building=true,tower=true,team=2,x=-6336,y=1856,hp=1800,range=700}
 local p=s:execute();s:screen(p)
 assert(s.risk.nextRetreatAnchor==s.ownTowers[0]and s.risk.nextRetreatGoal.kind=='cover')
 assert(p.x<s.bot.v.x and p.y>=s.bot.v.y-32,'first escape step still cuts south')
 print(string.format('R378 screened point %.3f,%.3f; old %.3f,%.3f',p.x,p.y,
  s.j.GetLocationTowardDistanceLocation(s.bot,s.j.GetTeamFountain(),600).x,
  s.j.GetLocationTowardDistanceLocation(s.bot,s.j.GetTeamFountain(),600).y))
end)
test('the opposite side lane shares the same screened emergency scope',function()
 local s=scene();s.bot.v.lane=s.env.LANE_BOT;s:screen(s:execute())
end)

for _,e in ipairs(errors)do print(e)end
print(string.format('Side emergency routes: %d passed, %d failed',passed,#errors))
if #errors>0 then os.exit(1)end

