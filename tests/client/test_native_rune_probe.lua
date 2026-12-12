local fixture=dofile('tests/baseline/rune_fixture.lua')
local ok,names=0,{}
local function test(name,fn)local pass,e=pcall(fn);if not pass then error(name..": "..tostring(e))end;ok=ok+1;names[#names+1]=name end
local function scene()
 local s=fixture();s.bot.GetPlayerID=function()return 0 end;s.now=121.1
 s.locations[0]=s.env.Vector(-1640,1112,41.302);s.locations[1]=s.env.Vector(1180,-1216,57.302)
 s.statuses[0]=1;s.statuses[1]=1;s.bot.x,s.bot.y=1180,-1216
 s.env.GetRuneType=function()error('probe must not read RuneType')end
 s.env.print=function()end
 return s
end
test('one South literal call while both public runes available',function()
 local s=scene();assert(s.rune.GetDesire()==1.9);s.rune.Think()
 assert(#s.actions==1 and s.actions[1][1]=='pickup'and s.actions[1][2]==1)
end)
test('subsequent outward native movement never causes another probe order',function()
 local s=scene();s.rune.GetDesire();s.rune.Think()
 for i=1,80 do s.now=121.1+i*.4;s.bot.x,s.bot.y=1180-i*20,-1216+i*20;s.rune.GetDesire();s.rune.Think()end
 assert(#s.actions==1)
end)
test('invalid public preconditions never submit native call',function()
 local s=scene();s.statuses[0]=2;s.rune.GetDesire();s.rune.Think();assert(#s.actions==0)
 s.statuses[0]=1;s.bot.x=1000;s.now=122;s.rune.Think();assert(#s.actions==0)
end)
test('another own hero does not enter probe mode',function()
 local s=scene();s.bot.GetPlayerID=function()return 1 end;assert(s.rune.GetDesire()~=1.9)
end)
test('probe ends at175 without unbounded ownership',function()
 local s=scene();s.rune.GetDesire();s.rune.Think();s.now=175;assert(s.rune.GetDesire()~=1.9)
end)
print('Native Rune probe harness: '..ok..' passed,0 failed')
