-- Reuse the existing real engine-adapter fixture, not a stub qualification.
local function read(path) local f=assert(io.open(path,'rb'));local x=f:read('*a');f:close();return x end
local fixtureText=read('tests/test_side_support_advance.lua')
local boundary=assert(fixtureText:find('-- Whole production adapter',1,true))
local fixture=assert(loadstring(fixtureText:sub(1,boundary-1)..'\nreturn fixture'))()
local checks=0
local function check(value,why) checks=checks+1;assert(value,why) end
local function exposed()
 local s=fixture();s.now=176.53;s.bot.loc=s.vector(-6304.176,2934.972)
 s.core.loc=s.vector(-6250.774,2920.601);s.foe.loc=s.vector(-6351,3774);s:sample()
 return s
end
-- R181: a low-damage potential-control boundary is not a mandatory retreat.
do
 local s=exposed();s.harm=0
 local d=s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'lane-think-current')
 check(d.kind=='constrained' and d.allow==true and d.knownUnsafe~=true and d.strictSafe==false,
   'R181 zero-damage potential CC/no cover must permit constrained current work without claiming strict safety or ABS')
 check(d.current.control==true,'constrained retains the potential control evidence')
 local target=s.vector(-6299.450,3010.707)
 local entry=s.j.GetSideSupportAdvanceDecision(s.bot,target,s.enemies,nil,'last-hit-position')
 check(entry.kind=='reject' and not entry.allow,'current permission must not bypass candidate path control veto')
end
-- A short approach has no point whose rolling forecast is shorter than current.
do
 local s=exposed();s.control=false;s.harm=0
 local budgets={};local evaluate=s.j.GetVisibleThreatAt
 s.j.GetVisibleThreatAt=function(bot,enemies,point,seconds,...)
  budgets[#budgets+1]=seconds;return evaluate(bot,enemies,point,seconds,...)
 end
 local d=s.j.GetSideSupportAdvanceDecision(s.bot,s.vector(s.bot.loc.x,s.bot.loc.y+120),s.enemies,nil,'after-yield-step')
 check(d.allow,'normal no-control short wave access remains usable')
 for _,seconds in ipairs(budgets) do check(seconds>=1.6,'short-step forecast must never use the old sub-current arrival+.8 window') end
end
-- R180-style long safe recovery is rolling route qualification, not a promise
-- that the complete 11429-unit trip fits a 2.5-second contact action window.
do
 local s=fixture();s:sample();s.control=false;s.harm=0;s.enemies={};s.bot.disarmed=true
 local target=s.vector(s.bot.loc.x+11429,s.bot.loc.y)
 local d=s.j.GetSideSupportAdvanceDecision(s.bot,target,s.enemies,nil,'lane-return')
 check(d.allow and d.horizonKind=='rolling-route','safe disarmed long recovery keeps original route with explicit rolling scope')
end
print('PASS support-advance sequential qualification '..checks..' checks')

-- Bounded optional contact must not silently truncate a needed action horizon.
do
 local s=exposed();s.control=false;s.harm=0
 local d=s.j.GetSideSupportAdvanceDecision(s.bot,s.vector(s.bot.loc.x,s.bot.loc.y+700),s.enemies,nil,'side-pressure-step')
 check(not d.allow and d.reason=='full-action-horizon','over-cap optional contact is rejected rather than certified with a truncated window')
 s.cue='windup'
 check(s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'lane-think-current').knownUnsafe==true,'real windup remains mandatory at zero damage estimate')
 s.cue=nil;s.harm=300;s.now=s.now+.01
 check(s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'lane-think-current').knownUnsafe==true,'actual damage budget still forces exit')
 s.lastSeen={99}
 local unknown=s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'lane-think-current')
 check(unknown.kind=='handoff' and unknown.knownUnsafe~=true,'unknown does not become either safe or mandatory')
end
-- Use real Probe.Emit: current cannot starve the same-clock candidate sample.
do
 local s=fixture();s:sample();s.control=false;s.harm=0
 s.bot.IsIllusion=function() return false end;s.bot.GetUnitName=function() return 'npc_dota_hero_warlock' end
 s.bot.GetActiveModeDesire=function() return .5 end;s.bot.NumQueuedActions=function() return 0 end
 local lines={};s.env.print=function(x) lines[#lines+1]=x end
 local chunk=assert(loadfile('bots/FunLib/engine_probe.lua'));setfenv(chunk,s.env)
 local probe=chunk();s.env.GetScriptDirectory=function() return 'bots' end
 s.env.require=function(name) assert(name=='bots/FunLib/engine_probe');return probe end
 s.j.Customize.TraceEngineDispatch=true;s.j.Customize.TraceSideLaneExit=true
 local target=s.vector(s.bot.loc.x,s.bot.loc.y+120)
 s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'lane-think-current')
 s.j.GetSideSupportAdvanceDecision(s.bot,target,s.enemies,nil,'after-yield-step')
 check(#lines==2 and lines[1]:find('support-advance-owner-current',1,true)
   and lines[2]:find('support-advance-owner-candidate-after-yield-step',1,true)
   and not lines[2]:find('path=-',1,true),'same-clock current and candidate produce separate bounded real probe samples')
 s.j.RecordSideSupportAdvance(s.bot,'after-yield-step',s.bot.loc,target,'advance')
 local receipt=s.bot.ohaSupportAdvanceReceipt
 check(receipt.qualification and receipt.qualification.now==s.now and receipt.qualification.point.y==target.y,
   'actual order records the matching already-calculated point/clock proof without recomputation')
 s.bot.ohaSupportAdvanceReceipt=nil;s.bot.loc=s.vector(s.bot.loc.x+1,s.bot.loc.y)
 s.j.RecordSideSupportAdvance(s.bot,'after-yield-step',s.bot.loc,target,'advance')
 check(not s.bot.ohaSupportAdvanceReceipt.qualification,'same-clock same-point qualification from a different origin is honestly missing')
 s.bot.ohaSupportAdvanceReceipt=nil
 s.j.RecordSideSupportAdvance(s.bot,'lane-return',s.bot.loc,target,'advance')
 check(not s.bot.ohaSupportAdvanceReceipt.qualification,'another source cannot borrow an old point qualification')
end
print('PASS support-advance bounded contact and observations '..checks..' cumulative checks')
