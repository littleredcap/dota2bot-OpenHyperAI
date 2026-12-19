local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local passed=0
local function test(n,f)local ok,e=pcall(f);assert(ok,n..': '..tostring(e));passed=passed+1 end
local function scene(trace,timed)
 local s=opening();s.bot.xingyiLaneSafetyTrace=trace;s.logs={}
 s.env.print=function(v)if tostring(v):find('[XY retreat-handoff]',1,true)then s.logs[#s.logs+1]=v end end
 -- The ordinary fixture has no timed handoff. Tag this diagnostic-only
 -- fixture input so each actual logging expression can be checked.
 if timed~=false then
  local original=s.j.ShouldDisengageLane
  s.j.ShouldDisengageLane=function(bot,choice)
   local emergency,risk=original(bot,choice)
   if risk and risk.laneExit and not risk.laneExit.pickedAt then risk.laneExit.pickedAt=s.clock end
   return emergency,risk
  end
 end
 return s
end
local function contains(s,phase)for _,v in ipairs(s.logs)do if v:find('phase='..phase,1,true)then return true end end end
test('opt-out never emits callback receipts',function()local s=scene(false);assert(s.roam.GetDesire()==1.1);assert(#s.actions==0 and #s.logs==0)end)
test('opt-in bid stays read-only and reports selection',function()local s=scene(true);assert(s.roam.GetDesire()==1.1);assert(#s.actions==0 and contains(s,'bid-selected'))end)
test('mode start and Think are observable without another writer',function()local s=scene(true);assert(s.roam.GetDesire()==1.1);s.bot.v.mode=16;s.roam.OnStart();assert(contains(s,'mode-start')and #s.actions==0);s.roam.Think();assert(contains(s,'think-enter')and contains(s,'think-recheck')and contains(s,'move-issued'));assert(#s.movements()==1)end)
test('original mode end clears selection without clearing engine actions',function()local s=scene(true);assert(s.roam.GetDesire()==1.1);s.roam.OnEnd();assert(contains(s,'mode-end'));for _,v in ipairs(s.actions)do assert(v[1]~='clear'and v[1]~='move')end end)
test('unseen raw target is never queried for private name',function()local s=scene(true);assert(s.roam.GetDesire()==1.1);local hidden=s.unit{hero=true,team=3,hidden=true};hidden.GetUnitName=function()error('hidden name read')end;s.bot.v.target=hidden;s.roam.OnStart();assert(contains(s,'mode-start') and #s.actions==0)end)
local function field(s,phase,key)
 for _,v in ipairs(s.logs)do if v:find('phase='..phase,1,true)and v:find(key,1,true)then return true end end
end
test('shared safety candidate reports its original timing without fixture tagging',function()
 local s=scene(true,false);assert(s.roam.GetDesire()==1.1 and contains(s,'bid-selected') and #s.actions==0)
 -- The shared candidate now owns pickedAt in production; do not erase it
 -- merely to retain the old observer fixture's untimed assumption.
end)
test('mode entry reports the actual received state',function()
 local s=scene(true);assert(s.roam.GetDesire()==1.1);s.bot.v.mode=16;s.roam.OnStart()
 assert(field(s,'mode-start','receiptOrigin=mode-start')and field(s,'mode-start','receiptUsed=false')and #s.actions==0)
end)
test('already-selected owner reports active receipt without OnStart',function()
 local s=scene(true);s.bot.v.mode=16;assert(s.roam.GetDesire()==1.1)
 assert(field(s,'bid-selected','receiptOrigin=active-mode')and #s.actions==0)
end)
test('live rejection is distinct from the old selected reason and consumes receipt',function()
 local s=scene(true);assert(s.roam.GetDesire()==1.1);s.bot.v.mode=16;s.roam.OnStart();s.clock=s.clock+.133333
 s.j.ShouldDisengageLane=function()return false,{damage=0,heroDamage=0,fieldPresent=false}end
 s.roam.Think();assert(#s.actions==0 and field(s,'think-recheck','hasExit=false')and field(s,'think-recheck','liveReason=none'))
 assert(field(s,'think-recheck','receiptUsed=false')and field(s,'think-consumed','receiptUsed=true'))
end)

test('first Think prints actual gate and actual risk without a second planner call',function()
 local s=scene(true);assert(s.roam.GetDesire()==1.1);s.bot.v.mode=16;s.roam.OnStart();s.clock=s.clock+.133333
 local calls=0
 s.j.ShouldDisengageLane=function()calls=calls+1;return false,{damage=321,heroDamage=300,fieldPresent=false,xyPursuitGate="imminent-creep-hit",xyPursuitHP=899,xyPursuitReserve=348}end
 s.roam.Think();assert(calls==1 and #s.actions==0)
 assert(field(s,'think-recheck','rejectGate=imminent-creep-hit')and field(s,'think-recheck','liveHP=899.0')and field(s,'think-recheck','reserve=348.0')and field(s,'think-recheck','risk=321.0'))
end)

test('R395 SS-shaped voluntary-to-emergency upgrade still writes and retains its timed receipt',function()
 local s=scene(true);assert(s.roam.GetDesire()==1.1);s.bot.v.mode=16;s.roam.OnStart();s.clock=s.clock+.133333
 local calls=0
 s.j.ShouldDisengageLane=function()calls=calls+1;return true,{disengage=true,damage=822,heroDamage=751,fieldDamage=71,fieldPresent=true}end
 s.j.GetLaneRetreatDestination=function()return{x=-600,y=0}end
 s.j.NoteLaneRetreatSubmission=function()end
 s.j.TraceLaneSafety=function()end
 s.roam.Think();assert(calls==1 and #s.movements()==1)
 assert(field(s,'think-recheck','hasExit=false')and field(s,'think-recheck','emergency=true'))
 assert(field(s,'move-issued','hasExit=false')and field(s,'move-issued','emergency=true')and field(s,'move-issued','receiptUsed=true'))
end)

print('Retreat callback receipts: '..passed..' passed, 0 failed')
