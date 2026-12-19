-- R377: API MISSING at an unseen point is not proof the witnessed rune vanished.
-- The real selector and sole executor use only the submitted episode's memory.
local fixture=dofile('tests/baseline/rune_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,e=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(e)end end
local function setup()
 local s=fixture();s.now=120.067;s.bot.x,s.bot.y=-156,-1176
 s.bot.GetCurrentMovementSpeed=function()return 285 end
 for id=0,3 do s.locations[id]=s.env.Vector(5000,5000);s.statuses[id]=2 end
 s.locations[1]=s.env.Vector(1180,-1216);s.statuses[1]=1
 s.env.IsLocationVisible=function(loc)assert(loc==s.locations[1]or loc.x==5000);return not s.fog end
 s.env.GetRuneType=function()assert(not s.fog,'hidden rune type read');return nil end
 for i=1,40 do local name,v=debug.getupvalue(s.rune.GetDesire,i);if name=='X'then s.select=v.SelectPostHornRune;break end end
 assert(s.select)
 function s:commit()self.rune.Think();self.deadline=assert(self.select()).deadline end
 function s:lose()self.now=120.7;self.bot.x,self.bot.y=-17,-1288;self.statuses[1]=2;self.fog=true end
 function s:reject()local n=#self.actions;assert(self.rune.GetDesire()==0);self.rune.Think();assert(#self.actions==n)end
 return s
end
test('R377 unseen MISSING retains only the already committed acquisition',function()
 local s=setup();s:commit();s:lose()
 local n=#s.actions;local c=assert(s.select());assert(c.phase=='acquire'and not c.available and c.remembered)
 for i=1,20 do assert(s.rune.GetDesire()>0);assert(s.select().deadline==s.deadline)end
 assert(#s.actions==n);s.rune.Think()
 assert(#s.actions==n+1 and s.actions[#s.actions][1]=='move'and s.actions[#s.actions][2]==s.locations[1])
end)
test('retained evidence expires at the original acquisition deadline without polling renewals',function()
 local s=setup();s:commit();s:lose()
 for i=1,5 do s.now=120.7+i;s.rune.Think();assert(s.select().deadline==s.deadline)end
 s.now=s.deadline+.01;s:reject()
end)
test('visible MISSING immediately yields without another move or pickup',function()
 local s=setup();s:commit();s:lose();s.fog=false;s:reject()
end)
test('unexecuted AVAILABLE proposals cannot create fog ownership',function()
 local s=setup();for i=1,20 do assert(s.rune.GetDesire()>0)end
 s:lose();s.now=124;s:reject()
end)
test('unconfirmed probes never gain the acquisition lifetime',function()
 local s=setup();s.statuses[1]=0;s.now=119;s:commit();assert(s.select().phase=='probe')
 s:lose();s.now=124;s:reject()
end)
test('an unavailable visibility API cannot turn MISSING into retained evidence',function()
 local s=setup();s:commit();s:lose();s.env.IsLocationVisible=nil;s:reject()
end)
test('UNKNOWN under fog follows the same bounded memory contract',function()
 local s=setup();s:commit();s:lose();s.statuses[1]=0
 assert(s.select().remembered);s.rune.Think();assert(s.actions[#s.actions][1]=='move')
end)
test('visible UNKNOWN cannot keep stale evidence alive',function()
 local s=setup();s:commit();s:lose();s.statuses[1]=0;s.fog=false;s:reject()
end)
test('a moved spawn point cannot inherit the old confirmation',function()
 local s=setup();s:commit();s:lose();s.locations[1]=s.env.Vector(1190,-1216);s.now=124;s:reject()
end)
test('new spawn cycles cannot inherit the prior rune memory',function()
 local s=setup();s:commit();s:lose();s.now=244;s:reject()
end)
test('fog retention does not request new paths, blink, use Bottle or issue pickup',function()
 local s=setup();local paths=0;s.env.GeneratePath=function()paths=paths+1 end
 s:commit();s:lose();s.rune.Think();assert(paths==1 and s.actions[#s.actions][1]=='move')
 s.bot.x,s.bot.y=1180,-1216;local n=#s.actions;s.rune.Think();assert(#s.actions==n)
end)
test('visible AVAILABLE unknown South contact now hands off without another order',function()
 local s=setup();s:commit();s:lose();s.rune.Think();s.now=124
 s.fog=false;s.statuses[1]=1;s.bot.x,s.bot.y=1150,-1216;local n=#s.actions;s.rune.Think()
 assert(#s.actions==n and s.rune.GetDesire()==0)
end)
test('the retained task cannot shorten or renew the original deadline across mode handoff',function()
 local s=setup();s:commit();s.rune.OnEnd();s.rune.OnStart();s:lose()
 for i=1,3 do s.now=121+i;s.rune.Think();assert(s.select().deadline==s.deadline)end
end)
test('an available rune takes priority over a nearer remembered rune',function()
 local s=setup();s:commit();s:lose();s.now=124;s.locations[2]=s.env.Vector(1400,-1288);s.statuses[2]=1
 assert(s.select().id==2 and s.select().available)
end)
test('a remembered acquisition takes priority over an unconfirmed spawn check',function()
 local s=setup();s:commit();s:lose();s.locations[0]=s.env.Vector(0,-1288);s.statuses[0]=0
 assert(s.select().id==1 and s.select().remembered)
end)
for _,lock in ipairs({'queued','cast','channel','using'})do
 test('retention preserves an existing action lock: '..lock,function()
  local s=setup();s:commit();s:lose();s.bot[lock]=lock=='queued'and 1 or true
  local n=#s.actions;s.rune.Think();assert(#s.actions==n)
 end)
end
test('retention cannot overwrite a live attack target',function()
 local s=setup();s:commit();s:lose();s.bot.action=1;s.bot.target=s.unit(0,0);s:reject()
end)
test('retention cannot override newly unsafe positioning',function()
 local s=setup();s:commit();s:lose();s.unsafe=true;s:reject()
end)
test('retention cannot give a rooted actor an approach order',function()
 local s=setup();s:commit();s:lose();s.bot.rooted=true;s:reject()
end)
test('an in-flight pickup is retained under fog without replacement',function()
 local s=setup();s.bot.x,s.bot.y=1150,-1216;s.bot.GetActiveMode=function()return s.env.BOT_MODE_RUNE end
 s.env.BOT_MODE_RUNE=7;s.env.J=nil
 -- Known non-Water South still uses the original native Rune monitor.
 s.env.RUNE_DOUBLEDAMAGE=0;s.env.GetRuneType=function()assert(not s.fog);return 0 end
 s:commit() -- do not invoke another controller
 s:lose();s.bot.x,s.bot.y=1111,-1162
 -- monitorPickup needs the real existing admission hooks, supplied by the fixture dependency.
 local j
 for i=1,30 do local k,v=debug.getupvalue(s.select,i);if k=='J'then j=v end end
 assert(j);j.CanNotUseAction=function()return false end;j.IsAttacking=function()return false end
 local n=#s.actions;assert(s.select().remembered and s.select().inFlight);s.rune.Think();assert(#s.actions==n and s.bot.action==3)
end)

test('pre-spawn confirmed acquisition retains its committed upcoming cycle under fog',function()
 local s=setup();s.now=119;s.statuses[1]=0;s:commit();assert(s.select().cycle==1)
 s.now=119.5;s.statuses[1]=1;s.rune.Think();local deadline=s.select().deadline
 s.now=119.7;s.statuses[1]=2;s.fog=true
 assert(s.select().remembered and s.select().cycle==1 and s.select().deadline==deadline)
 s.now=124;assert(s.select().remembered and s.select().deadline==deadline)
end)
-- Native callbacks report only internal edges, not the two connectors.
local function nativePath(s,origin,goal)
 local direct=math.sqrt((origin.x-goal.x)^2+(origin.y-goal.y)^2)
 s.nativeDeadline=s.now+(direct+200)/285+3
 return direct,{s.env.Vector(origin.x,origin.y+100),s.env.Vector(goal.x,goal.y+100)}
end

test('default-disabled callback diagnostics cannot change the accepted route',function()
 local s=setup();local prints=0;s.env.print=function()prints=prints+1 end
 s.env.GeneratePath=function(origin,goal,zones,cb)local length,path=nativePath(s,origin,goal);cb(length,0,path)end
 s:commit();assert(prints==0 and math.abs(s.select().deadline-s.nativeDeadline)<.001)
end)
test('two-argument callback shape is logged once without inventing an accepted path',function()
 local s=setup();s.bot.xingyiLaneSafetyTrace=true;local logs={};s.env.print=function(v)logs[#logs+1]=v end
 s.env.GeneratePath=function(origin,goal,zones,cb)cb(1500,{goal})end
 s:commit();local count=0
 for _,v in ipairs(logs)do if v:find('%[XY rune%-route%-input%]')then
  count=count+1;assert(v:find('argc=2')and v:find('a2=table%[1%]'))end end
 assert(count==1);local deadline=s.deadline;s.now=120.2;s.rune.Think();assert(s.select().deadline==deadline)
end)
test('a failing diagnostic shape cannot block route acceptance or issue extra orders',function()
 local s=setup();s.bot.xingyiLaneSafetyTrace=true
 local key=setmetatable({},{__tostring=function()error('unreadable diagnostic key')end})
 s.env.GeneratePath=function(origin,goal,zones,cb)local length,path=nativePath(s,origin,goal);cb(length,{[key]=1},path)end
 s:commit();assert(#s.actions==1 and s.actions[1][1]=='move'and math.abs(s.select().deadline-s.nativeDeadline)<.001)
end)

for _,e in ipairs(errors)do print(e)end
print(string.format('Rune observation: %d passed, %d failed',passed,#errors))
if #errors>0 then os.exit(1)end

