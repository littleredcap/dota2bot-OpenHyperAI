local fixture=dofile('tests/baseline/rune_fixture.lua')
local passed=0
local expectedArgument=tonumber(os.getenv('XY_PROBE_EXPECTED_ARG')or'1')
local function test(name,fn)local ok,e=pcall(fn);assert(ok,name..": "..tostring(e));passed=passed+1 end
local function scene()
 local s=fixture();s.bot.GetPlayerID=function()return 0 end;s.now=121.1
 s.locations[0]=s.env.Vector(-1640,1112,41.302);s.locations[1]=s.env.Vector(1180,-1216,57.302)
 s.statuses[0],s.statuses[1]=1,1;s.bot.x,s.bot.y=1180,-1216
 s.env.IsLocationVisible=function()return true end
 s.env.GetRuneType=function()error('probe must not read RuneType')end;s.env.print=function()end
 return s
end
test('bids never issue even preposition',function()
 local s=scene();s.now=100;s.bot.x=0;for i=1,20 do assert(s.rune.GetDesire()==1.9)end;assert(#s.actions==0)
end)
test('public preposition walks before the test without picking an opening rune',function()
 local s=scene();s.now=100;s.bot.x=0;s.rune.GetDesire();s.rune.Think()
 assert(#s.actions==1 and s.actions[1][1]=='move'and s.actions[1][2].x==1180)
end)
test('one South call only after both points publicly visible and available',function()
 local s=scene();s.rune.GetDesire();s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='pickup'and s.actions[1][2]==expectedArgument)
end)
test('native outward path is not stopped, repositioned or retried',function()
 local s=scene();s.rune.GetDesire();s.rune.Think()
 for i=1,100 do s.now=121.1+i*.4;s.bot.x,s.bot.y=1180-i*20,-1216+i*20;s.rune.GetDesire();s.rune.Think()end
 assert(#s.actions==1)
end)
test('no public north vision leaves no false native opportunity',function()
 local s=scene();s.env.IsLocationVisible=function(v)return v.x>0 end;s.rune.GetDesire();s.rune.Think();assert(#s.actions==0)
end)
test('scout walks off the point and never picks',function()
 local s=scene();s.bot.GetPlayerID=function()return 4 end;s.now=75;s.bot.x,s.bot.y=-4000,3000
 s.rune.GetDesire();s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='move'and s.actions[1][2].x==-1440)
 s.bot.x,s.bot.y=-1440,1112;s.now=121;s.rune.Think();assert(#s.actions==1)
end)
test('both temporary roles yield at175 and other heroes never enter',function()
 local s=scene();s.now=175;assert(s.rune.GetDesire()~=1.9);s.now=121;s.bot.GetPlayerID=function()return 1 end;assert(s.rune.GetDesire()~=1.9)
end)
print('Native Rune walking probe: '..passed..' passed,0 failed')
