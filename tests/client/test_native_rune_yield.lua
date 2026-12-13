local fixture=dofile('tests/baseline/rune_fixture.lua')
local passed=0
local function test(n,f)local ok,e=pcall(f);assert(ok,n..': '..tostring(e));passed=passed+1 end
local function scene()
 local s=fixture();s.bot.GetPlayerID=function()return 0 end;s.now=121.1
 s.locations[0]=s.env.Vector(-1640,1112,41.302);s.locations[1]=s.env.Vector(1180,-1216,57.302);s.statuses[0],s.statuses[1]=1,1;s.bot.x,s.bot.y=1180,-1216
 s.env.IsLocationVisible=function()return true end;s.env.GetRuneType=function()error('must not read type')end
 return s
end
test('preposition remains one ordinary move and read-only bids',function()
 local s=scene();s.now=100;s.bot.x=0;assert(s.rune.GetDesire()==1.9 and #s.actions==0);s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='move')
end)
test('at121 bid yields without any pickup, move, stop or queue',function()
 local s=scene();for i=1,50 do assert(s.rune.GetDesire()==0);s.rune.Think()end;assert(#s.actions==0)
end)
test('moving away and missing rune cannot reoccupy during experimental yield',function()
 local s=scene();for i=1,100 do s.now=121.1+i*.5;s.bot.x=1180-i*20;s.statuses[1]=2;assert(s.rune.GetDesire()==0);s.rune.Think()end;assert(#s.actions==0)
end)
test('scout retains vision without picking either water',function()
 local s=scene();s.bot.GetPlayerID=function()return 4 end;s.bot.x,s.bot.y=-1440,1112
 assert(s.rune.GetDesire()==1.9);s.rune.Think();assert(#s.actions==0)
end)
test('no visibility does not fabricate an order',function()
 local s=scene();s.env.IsLocationVisible=function()return false end;assert(s.rune.GetDesire()==0);s.rune.Think();assert(#s.actions==0)
end)
test('ordinary heroes and175 release unchanged',function()
 local s=scene();s.now=175;assert(s.rune.GetDesire()~=1.9);s=scene();s.bot.GetPlayerID=function()return 1 end;assert(s.rune.GetDesire()~=1.9)
end)
print('Native Rune yield probe: '..passed..' passed,0 failed')

