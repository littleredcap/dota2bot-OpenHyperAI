-- A qualified recovery route must not become idle optional work at an
-- intermediate leg endpoint. Production route/Farm/Roam consumers are used;
-- visibility and risk are explicit fixtures, never replay safety permission.
local function read(path)
 local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function section(s,a,z)
 local i=assert(s:find(a,1,true));return s:sub(i,assert(s:find(z,i+#a,true))-1)
end
local source=read('tests/test_native_side_lane_handoff.lua')
local head=source:sub(1,assert(source:find('\ndo\n',1,true))-1)
local first=section(source,'local function firstWave(side)', '\ndo\n')
local localScene=section(source,'local function localReturn(side,team)', '\nfor _,side in ipairs({1,3})do')
local scene,selectRoam=assert(loadstring(head..'\n'..first..'\n'..localScene..'\nreturn recoveryFarm,selectRoam'))()
local checks=0
local function check(v,why)checks=checks+1;assert(v,why)end
local function farmConsumers(s)
 local f=read('bots/mode_farm_generic.lua')
 local helper=section(f,'local function NativeRecoveryReturnReady()', 'local LaneResourceWindow =')
 local bid=section(f,'\tif bot.ohaNativeSideLaneHandoff and NativeRecoveryReturnReady() then return BOT_MODE_DESIRE_NONE end','\tRefreshFarmCamps()')
 local thinkAt=assert(f:find('function Think()',1,true));local t=f:sub(thinkAt)
 local think=section(t,'\tif bot.ohaNativeSideLaneHandoff and NativeRecoveryReturnReady() then return end','\tif shelterFarmActive and shelterFarmTask then')
 return setfenv(assert(loadstring(helper..'\nreturn function() '..bid..'return .76 end,function() '..think..'return "farm" end')),s.env)()
end
local function boundary(side,team)
 local s=scene(side,team);selectRoam(s)
 local original=assert(s.bot.ohaNativeSideLaneTask)
 local direction=original.point>0 and 1 or -1
 s.now,s.pos=s.now+2.4,original.point-direction*50
 s.bot.DistanceFromFountain=function()return math.abs(s.pos)+200 end
 return s,original,direction
end

do
 local s=boundary(3,2)
 check(s.action==2,'the original accepted Move is still running inside the ordinary arrival margin')
 check(s.handoff.HasReadyRecoveryReturn(s.bot),
  'an intermediate recovery leg must keep its qualified next leg before Farm can acquire the still-moving actor')
end
for _,lane in ipairs({1,3})do for _,team in ipairs({2,3})do
 local s,original,direction=boundary(lane,team);local bid,think=farmConsumers(s)
 local parent=assert(original.returnDeadline)
 check(bid()==0 and think()==nil and #s.commands==1,'actual Farm bid and stale Think both yield without dispatch')
 selectRoam(s)
 local next=assert(s.bot.ohaNativeSideLaneTask)
 check(next.kind=='rejoin' and next.recoveryReturn and #s.commands==2 and next.order~=original.order,
  'the sole selected Roam executor atomically advances the completed recovery leg')
 check(direction*(next.point-original.point)>0 and next.returnDeadline==parent,
  'the next fresh qualified point advances the route without extending its original recovery deadline')
 check(next.expires>original.expires and next.expires<=parent,
  'a newly submitted leg gets only its own arrival budget, capped by the fixed original recovery deadline')
 local order,point,expires=next.order,next.point,next.expires
 s.now=s.now+.05;selectRoam(s)
 check(#s.commands==2 and s.bot.ohaNativeSideLaneTask.order==order
  and s.bot.ohaNativeSideLaneTask.point==point and s.bot.ohaNativeSideLaneTask.expires==expires,
  'ordinary progress never rolls the held endpoint, renews its lease or duplicates the order')
 for n=1,3 do
  local held=s.bot.ohaNativeSideLaneTask;s.pos=held.point-direction*50;s.now=s.now+2.4
  check(s.handoff.HasReadyRecoveryReturn(s.bot) and bid()==0,'the next endpoint has the same reciprocal ownership')
  selectRoam(s)
  check(s.bot.ohaNativeSideLaneTask.returnDeadline==parent,'multiple real legs preserve the first recovery deadline')
  check(s.bot.ohaSideLaneReturnUntil==parent,'the shared original recovery commitment cannot roll forward at leg boundaries')
 end
 s.pos=s.anchor-direction*400;s.now=s.now+.1
 s.handoff.Think(s.bot)
 check(not s.bot.ohaNativeSideLaneTask,'actual lane/tower contact ends the trip rather than requesting another leg')
end end

do
 local s,old=boundary(3,2);old.returnDeadline=s.now+2
 s.bot.ohaSideLaneReturnUntil=old.returnDeadline
 selectRoam(s)
 local next=assert(s.bot.ohaNativeSideLaneTask)
 check(next.order~=old.order and next.expires<=old.returnDeadline,
  'the next actual leg must use the remaining original trip budget')
 check(math.abs(next.point-s.pos)>225 and math.abs(next.point-s.pos)<900,
  'a final short parent budget acquires a genuinely shorter qualified leg, not an impossible long order')
end

for _,failure in ipairs({'next-danger','next-unseen','blocked','no-wave-route','parent-expired','leg-expired',
 'parent-too-short','new-order','changed-lane','queue','cast','teleport','windup','pressure','defense','native-resource','no-recovery'})do
 local s,old=boundary(3,2);local b,j=s.bot,s.env.J
 if failure=='next-danger'then j.GetEnemiesNearLoc=function(point)return math.abs(point-s.pos)>100 and {s.enemy}or{}end
 elseif failure=='next-unseen'then s.env.IsLocationVisible=function(point)return math.abs(point-s.pos)<100 end
 elseif failure=='blocked'then s.env.IsLocationPassable=function(point)return math.abs(point-s.pos)<100 end
 elseif failure=='no-wave-route'then j.GetSideLaneReturnPoint=function()return nil,nil,nil,nil,'no-route'end
 elseif failure=='parent-expired'then old.returnDeadline=s.now
 elseif failure=='parent-too-short'then old.returnDeadline=s.now+.5
 elseif failure=='leg-expired'then s.now=old.expires
 elseif failure=='new-order'then j.IssueOwnedAction(b,'other','Action_MoveToLocation',-200)
 elseif failure=='changed-lane'then s.assigned=1
 elseif failure=='queue'then s.queued=1
 elseif failure=='cast'then s.channel=true
 elseif failure=='teleport'then s.teleport=true
 elseif failure=='windup'then s.windup=true;s.target={IsCreep=function()return true end}
 elseif failure=='pressure'then s.pressure=true
 elseif failure=='defense'then s.defense={}
 elseif failure=='native-resource'then j.GetLaningLastHitTarget=function()return nil,false,true end
 elseif failure=='no-recovery'then old.recoveryReturn=false end
 local before=#s.commands;s.handoff.Think(b)
 local moves=0
 for i=before+1,#s.commands do if s.commands[i][1]=='move'then moves=moves+1 end end
 check(moves==0,'no new recovery leg bypasses '..failure)
end
print('native recovery leg handoff checks: '..checks)
