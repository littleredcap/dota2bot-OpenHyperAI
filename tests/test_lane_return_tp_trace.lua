-- Observe original decisions without a second planner or a relaxed TP gate.
local function read(path)
 local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function cut(s,a,z)
 local i=assert(s:find(a,1,true),a);return s:sub(i,assert(s:find(z,i+#a,true),z)-1)
end
local source=read('bots/FunLib/jmz_func.lua')
local count=0
local function check(v,msg)count=count+1;assert(v,msg)end
local function budgetScene(kind)
 local s={calls=0}
 local b={GetCurrentMovementSpeed=function()s.calls=s.calls+1;return 300 end,
  GetLocation=function()s.calls=s.calls+1;return 0 end,WasRecentlyDamagedByAnyHero=function()return false end}
 local plan={lane=1,hold=6000,deadline=6,primary={onStation=false}}
 local role
 if kind=='none'then plan=nil
 elseif kind=='covered'then plan.primary.onStation=true
 elseif kind=='assigned'then role='clear';plan.deadline=100
 elseif kind=='boundary'then plan.deadline=8.5
 elseif kind=='timely'then plan.deadline=8.50001
 elseif kind=='local'then plan.hold=10000;plan.deadline=2 end
 local j={GetPostFightDuty=function()s.calls=s.calls+1;return role,plan end,
  GetLocationToLocationDistance=function(a,z)s.calls=s.calls+1;return math.abs(a-z)end,
  CanCommitToLaneTeleport=function()s.calls=s.calls+1;return true end,
  VectorTowards=function(a,z,d)return a+(z>a and d or-d)end}
 local e=setmetatable({J=j,GetUnitToLocationDistance=function(_,p)s.calls=s.calls+1;return math.abs(p)end,
  IsLocationVisible=function()return true end,IsLocationPassable=function()return true end},{__index=_G})
 setfenv(assert(loadstring(cut(source,'function J.CanTakePostFightTrip(',
  '-- Safe home waves have a unique owner;'))),e)()
 return s,b,j
end
for _,kind in ipairs({'blocked','none','covered','assigned','boundary','timely','local'})do
 local a,b,j=budgetScene(kind);local diagnostic={};local point=kind=='local'and 400 or 6000
 local allowed=j.CanTakePostFightTrip(b,point,kind~='local',kind=='local',diagnostic)
 local x,y,k=budgetScene(kind);local without=k.CanTakePostFightTrip(y,point,kind~='local',kind=='local')
 check(allowed==without and a.calls==x.calls,'diagnostics preserve the original result and world reads: '..kind)
 check(diagnostic.allowed==allowed and diagnostic.reason~=nil,
  'original return budget decisions must populate the same-call trace')
 local expected=kind=='none'or kind=='covered'or kind=='timely'or kind=='local'
 check(allowed==expected,'the existing budget boundary remains unchanged: '..kind)
 if kind=='blocked'then
  check(diagnostic.reason=='coverage-cost'and diagnostic.role=='unassigned'and diagnostic.lane==1
   and diagnostic.covered==false and diagnostic.deadline==6 and diagnostic.total==8.5,
   'the actual unassigned coverage veto carries its original cost and deadline')
 end
end
do
 local e=setmetatable({IsLocationVisible=function()return true end,GetUnitList=function()return {}end,
  UNIT_LIST_ENEMY_CREEPS=3,GetNonHeroDamageAt=function()return 123 end},{__index=_G})
 e.J={}
 setfenv(assert(loadstring(cut(source,'function J.CanLandByTeleport(',
  'local function IsVisibleEnemyShrapnel('))),e)()
 local b={GetHealth=function()return 100 end,GetHealthRegen=function()return 5 end}
 local detail={};check(not e.J.CanLandByTeleport(b,0,detail)and detail.damage==123 and detail.budget==72,
  'landing diagnostics report the actual unchanged damage threshold')
 e.IsLocationVisible=function()return false end;detail={}
 check(e.J.CanLandByTeleport(b,0,detail)and detail.visible==false and detail.damage==nil,
  'an unobserved landing preserves the original early result without inventing damage')
end
local fixtureSource=read('tests/test_lane_return_tp_handoff.lua')
local make,itemsSource,shared,originalCut=assert(loadstring(fixtureSource:sub(1,
 assert(fixtureSource:find('\ndo\n',1,true))-1)..'\nreturn fixture,source,shared,cut'))()
local itemFactory=setfenv(assert(loadstring(cut(fixtureSource,'local function itemConsumer(s)',
 "\nfor _,kind in ipairs({'normal','unavailable','origin-unsafe','landing-unsafe'})do")..'\nreturn itemConsumer')),
 setmetatable({source=itemsSource,shared=shared,cut=originalCut,check=check,
  no=function()return false end,yes=function()return true end},{__index=_G}))()
local function has(rows,event,word)
 for _,r in ipairs(rows)do if r.event==event then
  for _,v in ipairs(r.values)do if v==word then return true end end
 end end
 return false
end
for _,kind in ipairs({'normal','budget','origin','landing','missing-receipt'})do
 local s=make();local j,e=s.j,s.env;local records={};local previous=e.require
 local probe=assert(loadfile('bots/FunLib/engine_probe.lua'))()
 probe.Emit=function(_,_,event,interval,...)
  records[#records+1]={event=event,interval=interval,values={...}}
 end
 e.require=function(name)
  if name=='bots/FunLib/engine_probe'then return probe end
  return previous(name)
 end
 local consider,submit=itemFactory(s);local item=s.bot:GetItemInSlot(15)
 item.GetCooldownTimeRemaining=function()return 0 end
 j.Customize={TraceEngineDispatch=true,TraceSideLaneExit=true}
 j.GetPostFightDuty=function()
  if kind=='budget'then return nil,{lane=1,hold=1350,deadline=6,primary={onStation=false}}end
 end
 setfenv(assert(loadstring(cut(source,'function J.CanTakePostFightTrip(',
  '-- Safe home waves have a unique owner;'))),e)()
 s.originUnsafe=kind=='origin';s.landingUnsafe=kind=='landing'
 local choice=consider(15,false,false,false)
 check(#s.orders==0,'tracing the actual consumer submits no action')
 if kind=='budget'then
  check(not choice and has(records,'lane-return-consumer','spend=false')
   and has(records,'lane-return-consumer','reason=coverage-cost'),'the actual consumer reports its original budget veto')
  check(not has(records,'lane-return-cast-gates','origin=true'),'a budget rejection never performs later cast checks')
 elseif kind=='origin'then
  check(not choice and has(records,'lane-return-cast-gates','origin=false')
   and has(records,'lane-return-cast-gates','landing=not-evaluated'),'origin rejection retains landing short circuit')
 elseif kind=='landing'then
  check(not choice and has(records,'lane-return-cast-gates','origin=true')
   and has(records,'lane-return-cast-gates','landing=false'),'landing rejection is distinct from a budget rejection')
 else
  check(choice and has(records,'lane-return-consumer','spend=true'),'a safe original choice remains eligible')
  if kind=='missing-receipt'then e.X.SetUseItem=function()return false end end
  submit(choice)
  check(has(records,'lane-return-submit','submitted='..tostring(kind~='missing-receipt')),
   'submission diagnostics do not invent a successful action receipt')
 end
end
do
 local p=assert(loadfile('bots/FunLib/engine_probe.lua'))();local calls={}
 p.Emit=function(_,_,event,interval,...)calls[#calls+1]={event,interval,...}end
 local cfg={TraceEngineDispatch=true,TraceSideLaneExit=true};local actor={}
 p.LaneReturnDecision(cfg,actor,'consumer','false','spend=false')
 p.LaneReturnDecision(cfg,actor,'consumer','false','spend=false')
 p.LaneReturnDecision(cfg,actor,'consumer','true','spend=true')
 p.LaneReturnDecision(cfg,actor,'cast-gates','false','landing=false')
 check(calls[1][2]==0 and calls[2][2]==.7 and calls[3][2]==0 and calls[4][2]==0,
  'changed decisions and distinct stages cannot lose a short-lived approval to the periodic sample limit')
end
print('PASS: '..count..' actual return TP trace and unchanged-budget checks')
