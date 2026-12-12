-- R379/9139148157,523.367: original 7 userdata points below, rounded
-- request endpoints from the log. Reported1089.48999 equals internal edges,
-- not full travel. 310 movement speed is a controlled test input.
local fixture=dofile('tests/baseline/rune_fixture.lua')
local passed,errors=0,{}
local function test(n,f)local ok,e=pcall(f);if ok then passed=passed+1 else errors[#errors+1]=n..': '..tostring(e)end end
local function close(a,b)assert(math.abs(a-b)<.002,tostring(a)..' ~= '..tostring(b))end
local function scene(simple)
 local s=fixture();s.now=523.333;s.bot.x,s.bot.y=-918.703,433.441
 s.bot.GetCurrentMovementSpeed=function()return 310 end
 s.bot.xingyiLaneSafetyTrace=true;s.logs={};s.env.print=function(v)s.logs[#s.logs+1]=v end
 for id=0,3 do s.locations[id]=s.env.Vector(9000,9000);s.statuses[id]=2 end
 s.locations[0]=s.env.Vector(-1640,1112,41.302);s.statuses[0]=1
 if simple then s.bot.x,s.bot.y=0,0;s.locations[0]=s.env.Vector(1000,0)end
 s.env.GeneratePath=function(origin,goal,zones,cb)
  assert(type(zones)=='table'and next(zones)==nil)
  assert(not s.request,'duplicate query')
  s.request={origin=origin,goal=goal,cb=cb}
 end
 for i=1,40 do local n,v=debug.getupvalue(s.rune.GetDesire,i);if n=='X'then s.select=v.SelectPostHornRune;break end end
 assert(s.select)
 s.before=assert(s.select()).deadline;s.rune.Think();assert(s.request)
 s.nativePoints={
  {-963.0185546875,321.7666015625,0},{-1091.4208984375,450.1591796875,0},
  {-1219.82421875,578.5517578125,0},{-1348.2265625,706.9443359375,0},
  {-1476.62890625,835.337890625,0},{-1605.03125,963.73046875,0},
  {-1733.43359375,1092.123046875,0}}
 function s:points()local out={};for _,p in ipairs(self.nativePoints)do out[#out+1]=self.env.Vector(p[1],p[2],p[3])end;return out end
 function s:deliver(length,points)self.request.cb(length,0,points)end
 function s:deadline()return assert(self.select()).deadline end
 function s:finish()self.rune.Think()end
 function s:applied()
  for _,v in ipairs(self.logs)do if v:find('event=route%-estimate%-applied')then return true end end
  return false
 end
 return s
end
test('R379 complete scalar/node input adopts both connectors including final height',function()
 local s=scene();s:deliver(1089.4899902344,s:points());s:finish()
 close(s:deadline(),523.333+1313.70693252698/310+3)
 assert(s:applied()and s:deadline()>s.before)
end)
test('the callback and repeated proposals cannot apply the new cost or issue orders',function()
 local s=scene();local count=#s.actions;s:deliver(1089.4899902344,s:points())
 for i=1,12 do s.rune.GetDesire()end
 close(s:deadline(),s.before);assert(#s.actions==count and not s:applied())
 s:finish();assert(s:applied()and #s.actions==count+1)
end)
test('normal internal cost can be shorter than the origin to goal distance',function()
 local s=scene(true);s:deliver(600,{s.env.Vector(200,0),s.env.Vector(800,0)});s:finish()
 assert(s:applied());close(s:deadline(),s.before)
end)
test('ordinary nodes do not need to be within the 64 pickup distance of the goal',function()
 local s=scene(true);s:deliver(700,{s.env.Vector(150,100),s.env.Vector(850,100)});s:finish()
 assert(s:applied());close(s:deadline(),s.now+(700+2*math.sqrt(150*150+100*100))/310+3)
end)
for _,name in ipairs({'negative','nan','infinite','inconsistent-short','inconsistent-long','old-full-scalar','wrong-endpoint','reversed','sparse','metadata','bad-height'})do
 test('malformed native cost is refused without another request/order: '..name,function()
  local s=scene();local p=s:points();local value=1089.4899902344
  if name=='negative'then value=-1
  elseif name=='nan'then value=0/0
  elseif name=='infinite'then value=math.huge
  elseif name=='inconsistent-short'then value=1080
  elseif name=='inconsistent-long'then value=1200
  elseif name=='old-full-scalar'then value=1313.7069
  elseif name=='wrong-endpoint'then p={s.env.Vector(8000,8000),s.env.Vector(8100,8000)};value=100
  elseif name=='reversed'then local a={};for i=#p,1,-1 do a[#a+1]=p[i]end;p=a
  elseif name=='sparse'then p={[1]=s.request.origin,[3]=s.request.goal};value=0
  elseif name=='metadata'then p.label='not a vector array'
  else p[3].z=0/0 end
  local n=#s.actions;s:deliver(value,p);assert(#s.actions==n);s:finish()
  close(s:deadline(),s.before);assert(not s:applied())
 end)
end
test('a single on-segment node may have zero internal length',function()
 local s=scene(true);s:deliver(0,{s.request.goal});s:finish()
 close(s:deadline(),s.before);assert(s:applied())
end)
for _,dim in ipairs({2,3})do
 test('finite height-aware internal cost accepts the native plausible '..dim..'D length',function()
  local s=scene(true);local p={s.env.Vector(100,0,0),s.env.Vector(500,0,100),s.env.Vector(900,0,0)}
  local three=2*math.sqrt(400*400+100*100)
  s:deliver(dim==2 and 800 or three,p);s:finish()
  close(s:deadline(),s.now+(200+three)/310+3);assert(s:applied())
 end)
end
test('later point-table mutation cannot change a received cost',function()
 local s=scene();local p=s:points();s:deliver(1089.4899902344,p);p[1].x=9000
 s:finish();close(s:deadline(),523.333+1313.70693252698/310+3);assert(s:applied())
end)
test('same-cell endpoints without evidence of a longer route preserve the bounded fallback',function()
 local s=scene(true);s:deliver(0,{s.env.Vector(6000,6000)});s:finish()
 close(s:deadline(),s.before);assert(not s:applied())
end)
for _,e in ipairs(errors)do print(e)end
print(string.format('Rune path connectors: %d passed, %d failed',passed,#errors))
if #errors>0 then os.exit(1)end

