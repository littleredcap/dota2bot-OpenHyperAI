-- Diagnostic equivalence of the actual extracted function body.
-- Controlled dependencies isolate every exit gate; whole-module regressions run separately.
-- This cannot reconstruct the missing live inputs from R395.
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local originalGetenv=os.getenv
local root=assert(arg[1],'instrumented Bot directory required')
local function actualBody(path)
 local f=assert(io.open(path..'/FunLib/jmz_func.lua','r'));local text=f:read('*a');f:close()
 local modern=text:find('local function pursuitSafetyCandidate(bot,risk,at,selected)',1,true)
 local a=modern or assert(text:find('local function meleePursuitExit(bot,risk,at,previous,selected)',1,true))
 local z=assert(text:find('-- Earliest possible uncommitted melee hit.',a,true))
 return text:sub(a,z-1)..'\nreturn '..(modern and 'pursuitSafetyCandidate' or 'meleePursuitExit'),modern~=nil
end
local function scene(path,trace,change)
 os.getenv=function(k)if k=='COMPAT_BOTS'then return path end;return originalGetenv(k)end
 local s=opening();os.getenv=originalGetenv
 local b,e=s.bot.v,s.env
 e.BOT_MODE_ATTACK=2;e.BOT_ACTION_TYPE_ATTACK=4;e.BOT_ACTION_TYPE_IDLE=1
 b.name,b.mode,b.action,b.activity,b.hp,b.maxhp,b.range='npc_dota_hero_dragon_knight',2,4,1502,200,1000,150
 b.fountain,b.recentDamage=6000,true
 s.target=s.unit{hero=true,team=3,x=500,hp=800};b.target=s.target
 function s.bot:GetCurrentActiveAbility()return b.active end
 s.bot.xingyiLaneSafetyTrace=trace
 s.flags={side=true,fresh=true,exposure=true,lane=true,creep=false,passable=true,route=true}
 s.risk={damage=500,heroDamage=500,disengage=false}
 s.selected={meleePursuit=true,pursuitTarget=s.target,pickedAt=s.clock-.033}
 s.destination={x=-600,y=0}
 e.J=s.j;e.laneTradeHealthReserve=.3;e.laneRetreatArrivalDistance=96
 e.eligibleForTradeRetreat=function()return s.flags.pilot==true end
 e.inSideLaneWindow=function()return s.flags.side end
 e.freshRetreatSelection=function()return s.flags.fresh end
 e.meleePursuitExposure=function()return s.flags.exposure and 'crossfire-pursuit'or false end
 e.initialLaneTradeExitReason=function()return s.flags.lane and 'trade-survival-reserve'or nil end
 e.selectLaneRetreatWaypoint=function()s.reads[#s.reads+1]='route-query';return s.flags.route and s.destination or nil end
 e.clearedRetreatHandoff=function(mode,action,picked)return picked and mode==16 and(action==0 or action==1)end
 local body,modern=actualBody(path);s.modern=modern
 s.fn=setfenv(assert(loadstring(body,'@isolated-actual-pursuit-admission')),e)()
 s.j.HasLaningCreepShot=function()s.reads[#s.reads+1]='creep-query';return s.flags.creep end
 e.IsLocationPassable=function()s.reads[#s.reads+1]='passability-query';return s.flags.passable end
 s.reads={}
 if change then change(s)end
 for key,value in pairs(s.bot)do
  if type(value)=='function'then
   local saved,method=value,key
   s.bot[key]=function(...)s.reads[#s.reads+1]=method;return saved(...)end
  end
 end
 return s
end
local cases={
 {'accepted',nil,'accepted'},
 {'ranged tower',function(s)s.bot.v.range=600;s.env.meleePursuitExposure=function()return 'tower-pursuit'end end,'accepted'},
 {'no hero tower',function(s)s.risk.heroDamage=0;s.env.meleePursuitExposure=function()return 'tower-pursuit'end end,'accepted'},
 {'not recently hit tower',function(s)s.bot.v.recentDamage=false;s.env.meleePursuitExposure=function()return 'tower-pursuit'end end,'accepted'},
 {'mode',function(s)s.bot.v.mode=1 end,'mode'},
 {'side window',function(s)s.flags.side=false end,'side-lane-window'},
 {'ranged',function(s)s.bot.v.range=600 end,'non-tower-pursuit-ineligible'},
 {'no hero damage',function(s)s.risk.heroDamage=0 end,'non-tower-pursuit-ineligible'},
 {'not recently hit',function(s)s.bot.v.recentDamage=false end,'non-tower-pursuit-ineligible'},
 {'queued action',function(s)s.bot.v.queued=1 end,'action-locked'},
 {'rooted',function(s)s.bot.v.rooted=true end,'rooted'},
 {'windup',function(s)s.bot.v.activity=1503;s.bot.v.cycle=0 end,'committed-windup'},
 {'ability',function(s)s.bot.v.active={IsInAbilityPhase=function()return true end} end,'active-ability'},
 {'committed attack target',function(s)s.bot.v.attackTarget=s.target end,'committed-attack-target'},
 {'reserve restored',function(s)s.bot.v.hp=900 end,'reserve-restored'},
 {'freshness',function(s)s.flags.fresh=false end,'selection-not-fresh'},
 {'target changed',function(s)s.bot.v.target=s.unit{hero=true,team=3}end,'selected-target-changed'},
 {'cleared first Think',function(s)s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil end,'accepted'},
 {'unrelated cleared action',function(s)s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,2,nil end,'unrelated-handoff-action'},
 {'unrelated attack action',function(s)s.bot.v.action=2 end,'unrelated-attack-action'},
 {'exposure disappeared',function(s)s.flags.exposure=false end,'no-live-exposure'},
 {'lane economy',function(s)s.flags.lane=false end,'lane-economy-admission'},
 {'new imminent tail hit',function(s)s.flags.creep=true end,'imminent-creep-hit'},
 {'route rejected',function(s)s.flags.route=false end,'no-screened-route'},
}
local function leg(s)
 s.previous={meleePursuit=true,started=399,deadline=401,destination=s.destination}
 s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,2,nil
end
local legs={
 {'retained leg',nil,'accepted-leg'},
 {'different leg',function(s)s.previous.meleePursuit=false end,'different-retreat-leg'},
 {'backwards clock',function(s)s.previous.started=401 end,'leg-clock-reversed'},
 {'expired leg',function(s)s.previous.deadline=400 end,'leg-expired'},
 {'arrived leg',function(s)s.destination.x=-50 end,'leg-arrived'},
 {'new leg action',function(s)s.bot.v.action=1 end,'leg-action-changed'},
 {'new leg target',function(s)s.bot.v.target=s.target end,'leg-target-changed'},
 {'unpassable',function(s)s.flags.passable=false end,'leg-unpassable'},
 {'leg tail hit',function(s)s.flags.creep=true end,'imminent-creep-hit'},
 {'leg route changed',function(s)s.flags.route=false end,'leg-route-recheck'},
}
local source,modern=actualBody('bots')
if source:find('local entryOnly=',1,true) then
 for _,q in ipairs(cases)do
  if q[3]=='reserve-restored' then q[3]='no-entry-threat' end
 end
 cases[#cases+1]={'healthy approach recheck',function(s)
  s.bot.v.hp=900;s.risk.heroThreatSources={[s.target]=true};s.flags.exposure=false
 end,'no-live-exposure'}
end
if modern then
 cases[#cases+1]={'proactive pilot policy',function(s)s.flags.pilot=true end,'proactive-pilot-policy'}
end
for _,q in ipairs(modern and {} or legs)do
 local change=q[2];cases[#cases+1]={q[1],function(s)leg(s);if change then change(s)end end,q[3]}
end
local function check(q,trace)
 local a,b=scene('bots',trace,q[2]),scene(root,trace,q[2])
 local function run(s)
  if s.modern then return s.fn(s.bot,s.risk,s.clock,s.selected) end
  return s.fn(s.bot,s.risk,s.clock,s.previous,s.selected)
 end
 local x,y=run(a),run(b)
 assert((x==nil)==(y==nil),q[1]..' decision changed')
 if x then
  assert(x.reason==y.reason and x.pickedAt==y.pickedAt and x.meleePursuit==y.meleePursuit)
  assert(x.destination.x==y.destination.x and x.destination.y==y.destination.y)
 end
 assert(table.concat(a.reads,',')==table.concat(b.reads,','),q[1]..' added/reordered engine or predicate queries')
 assert(#a.actions==0 and #b.actions==0,'diagnostic issued an action')
 assert(a.risk.xyPursuitGate==nil)
 assert(b.risk.xyPursuitGate==(trace and q[3]or nil),q[1]..': '..tostring(b.risk.xyPursuitGate))
end
local count=0
for _,q in ipairs(cases)do for _,trace in ipairs({false,true})do check(q,trace);count=count+1 end end
local s=scene(root,true);s.selected=nil
assert(s.fn(s.bot,s.risk,s.clock,nil,nil)and not s.risk.xyPursuitGate)
count=count+1
print('Retreat rejection equivalence: '..count..' passed, 0 failed')
