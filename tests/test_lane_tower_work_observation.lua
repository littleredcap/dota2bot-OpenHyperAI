local function read(path)
 local f=assert(io.open(path));local s=f:read('*a');f:close();return s
end
local mode=read('bots/mode_laning_generic.lua')
local start=assert(mode:find('\t\tlocal towerHoldDistance =',1,true))
local finish=assert(mode:find('\t\treturn\n\tend\n\tlocal attackTarget',start,true))
local fallback=mode:sub(start,finish-1)
local checks=0
local function check(v,message) checks=checks+1;assert(v,message) end
local function fixture(on,travel,current)
 local s={now=163,prints={},orders={},queries=0,private=0}
 local hold={x=4563,y=-6375};local origin={x=4563+travel,y=-6375}
 local tower={GetLocation=function() return {x=4860,y=-6379} end}
 local visible={}
 function visible:CanBeSeen() return true end
 function visible:IsNull() return false end
 function visible:GetLocation() return {x=5400,y=-5770} end
 function visible:GetUnitName() return 'npc_dota_creep_badguys_flagbearer' end
 function visible:GetHealth() return 190 end
 local hidden={CanBeSeen=function() return false end}
 local function private() s.private=s.private+1;error('hidden wave state must not be read') end
 hidden.IsNull,hidden.GetLocation,hidden.GetUnitName,hidden.GetHealth=private,private,private,private
 s.units={visible,hidden}
 local bot={ohaLaneModeAction={}}
 function bot:GetLocation() return origin end
 function bot:GetAssignedLane() return s.lane or 3 end
 function bot:GetNearbyLaneCreeps(radius,enemy)
  check(radius==1600 and enemy==true,'diagnostic uses one explicitly bounded opposing-wave snapshot')
  s.queries=s.queries+1;return s.units
 end
 function bot:IsAlive() return true end
 function bot:IsIllusion() return false end
 function bot:GetPlayerID() return 4 end
 function bot:GetUnitName() return 'npc_dota_hero_fixture' end
 function bot:GetActiveMode() return 1 end
 function bot:GetActiveModeDesire() return .902 end
 function bot:GetCurrentActionType() return 1 end
 function bot:NumQueuedActions() return 0 end
 local cfg={TraceEngineDispatch=on,TraceSideLaneExit=on}
 local env=setmetatable({DotaTime=function() return s.now end,LANE_TOP=1,LANE_BOT=3,
  print=function(line) s.prints[#s.prints+1]=line end}, {__index=_G})
 local probe=setfenv(assert(loadstring(read('bots/FunLib/engine_probe.lua'))),env)()
 local jj={Customize=cfg,IsValid=function(unit) return unit~=nil end}
 jj.SubmitLaneMove=function(_,point,owner) s.orders[#s.orders+1]={'move',point,owner};return 'order' end
 jj.CancelOwnedAction=function(_,order) s.orders[#s.orders+1]={'cancel',order} end
 env.J,env.bot,env.hold,env.holdTower=jj,bot,hold,tower
 env.wave,env.towerWave={},{}
 env.covered,env.coveredRecovery,env.underPressure=false,nil,false
 env.creep,env.approach,env.reserve=nil,false,false
 env.current=current and visible or nil
 env.GetUnitToLocationDistance=function() return travel end
 env.GetScriptDirectory=function() return 'bots' end
 env.require=function(name) check(name=='bots/FunLib/engine_probe','original selected Lane calls only the diagnostics module');return probe end
 env.TraceLaneDecision=function() error('no recovery override expected') end
 s.run=setfenv(assert(loadstring('return function() '..fallback..' end')),env)()
 s.bot,s.probe,s.cfg,s.env,s.hold,s.visible=bot,probe,cfg,env,hold,visible
 return s
end
for _,case in ipairs({{0,false,'idle'},{300,false,'move'},{0,true,'cancel'}}) do
 local off=fixture(false,case[1],case[2]);off.run()
 local on=fixture(true,case[1],case[2]);on.run()
 check(#off.orders==#on.orders,'observation preserves the actual old '..case[3]..' action count')
 if case[3]=='move' then
  check(on.orders[1][1]=='move' and on.orders[1][2]==on.hold and on.orders[1][3]=='hold-tower',
   'original executor and exact hold point remain the only movement authority')
 elseif case[3]=='cancel' then check(on.orders[1][1]=='cancel','original owned cancellation is preserved') end
 check(off.queries==0 and #off.prints==0,'disabled diagnostics have zero extra API reads')
 check(on.queries==1 and on.private==0,'one visible snapshot never reads private hidden state')
 check(#on.prints==1 and on.prints[1]:find('[OHA engine]',1,true)
  and on.prints[1]:find('scope=observed-snapshot-not-planner-or-command',1,true),
  'production prefix records the actual fallback without claiming a new order')
 check(on.prints[1]:find('raw=0 filtered=0',1,true)
  and on.prints[1]:find('visible=1 unobserved=1',1,true)
  and on.prints[1]:find('raw=false,filtered=false',1,true),
  'an observed wave outside the original working set stays distinct from no visible resource')
end
do
 local s=fixture(true,0,false);s.run();s.now=s.now+.2;s.run()
 check(s.queries==1 and #s.prints==1,'steady fallback is sampled at the fixed bounded interval')
 s.now=s.now+1.5;s.run()
 check(s.queries==2 and #s.prints==2,'a later snapshot can show the next wave')
 check(not s.bot.ohaLaneSupply and not s.bot.ohaSupportAdvanceReceipt and #s.orders==0,
  'diagnostic creates no supply task, support admission, move or new work owner')
end
for _,kind in ipairs({'before-horn','after-cutoff','mid','partial-config'}) do
 local s=fixture(true,0,false)
 if kind=='before-horn' then s.now=-1 elseif kind=='after-cutoff' then s.now=600
 elseif kind=='mid' then s.lane=2 else s.cfg.TraceSideLaneExit=false end
 s.run();check(s.queries==0 and #s.prints==0 and #s.orders==0,kind..' does not enter side-lane diagnostics')
end
do
 local s=fixture(true,0,false);s.units={}
 for i=1,12 do s.units[i]=s.visible end
 s.run();check(s.prints[1]:find('visible=8',1,true),'visible output is capped instead of growing with the wave')
end
print('PASS real tower fallback observation '..checks..' checks')
