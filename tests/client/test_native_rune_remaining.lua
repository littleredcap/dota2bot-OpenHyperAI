local fixture=dofile('tests/baseline/rune_fixture.lua')
local passed=0
local function test(name,fn)local ok,e=pcall(fn);assert(ok,name..': '..tostring(e));passed=passed+1 end
local function scene(who)
 local s=fixture();s.bot.GetPlayerID=function()return who or 0 end;s.now=121.1
 s.locations[0]=s.env.Vector(-1640,1112,41.302);s.locations[1]=s.env.Vector(1180,-1216,57.302)
 s.statuses[0],s.statuses[1]=1,1;s.bot.x,s.bot.y=1180,-1216
 s.env.IsLocationVisible=function()return true end
 s.env.GetRuneType=function()error('never read type')end
 return s
end
test('candidate evaluation is read only',function()
 local s=scene();for i=1,20 do assert(s.rune.GetDesire()==1.9)end;assert(#s.actions==0)
end)
test('primary waits without submitting while North also exists',function()
 local s=scene();s.rune.Think();assert(#s.actions==0)
end)
test('one South1 only when North MISSING and South AVAILABLE visible at contact',function()
 local s=scene();s.statuses[0]=2;s.rune.Think()
 assert(#s.actions==1 and s.actions[1][1]=='pickup'and s.actions[1][2]==1)
 for i=1,90 do s.now=121.1+i*.5;s.bot.x=1180-i*30;s.rune.Think()end;assert(#s.actions==1)
end)
test('unknown or unseen North is not confirmed removal',function()
 for _,status in ipairs({0,1})do local s=scene();s.statuses[0]=status;s.rune.Think();assert(#s.actions==0)end
 local s=scene();s.statuses[0]=2;s.env.IsLocationVisible=function(v)return v.x>0 end;s.rune.Think();assert(#s.actions==0)
end)
test('scout once submits0 and then never moves or retries',function()
 local s=scene(4);s.bot.x,s.bot.y=-1440,1112;s.rune.Think()
 assert(#s.actions==1 and s.actions[1][1]=='pickup'and s.actions[1][2]==0)
 for i=1,90 do s.now=121.1+i*.5;s.bot.x=-1440+i*5;s.rune.Think()end;assert(#s.actions==1)
end)
test('scout does not prematurely pick or pick without both available and visible',function()
 local s=scene(4);s.bot.x,s.bot.y=-1440,1112;s.now=120.9;s.rune.Think();assert(#s.actions==0)
 s.now=121.1;s.statuses[1]=2;s.rune.Think();assert(#s.actions==0)
 s.statuses[1]=1;s.env.IsLocationVisible=function(v)return v.x<0 end;s.rune.Think();assert(#s.actions==0)
end)
test('normal preposition and distance requirement retained',function()
 local s=scene();s.now=100;s.bot.x=0;s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='move')
 s=scene();s.statuses[0]=2;s.bot.x=1000;s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='move')
end)
test('other heroes and175 release untouched',function()
 local s=scene(1);assert(s.rune.GetDesire()~=1.9);s=scene();s.now=175;assert(s.rune.GetDesire()~=1.9)
end)
print('Native Rune single-remaining: '..passed..' passed,0 failed')

