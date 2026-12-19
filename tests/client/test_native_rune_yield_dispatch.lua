local fixture=dofile('tests/baseline/rune_fixture.lua')
local passed=0
local function test(n,f)local ok,e=pcall(f);assert(ok,n..': '..tostring(e));passed=passed+1 end
local function scene()
 local s=fixture();s.env.IsLocationVisible=function()return true end;s.bot.GetPlayerID=function()return 0 end;s.now=100
 s.locations[0]=s.env.Vector(-1640,1112,41.302);s.locations[1]=s.env.Vector(1180,-1216,57.302);s.statuses[0],s.statuses[1]=1,1
 return s
end
for _,entry in ipairs({{'queue',function(s)s.bot.queued=1 end},{'cast',function(s)s.bot.cast=true end},{'using',function(s)s.bot.using=true end},{'channel',function(s)s.bot.channel=true end},{'windup',function(s)s.env.require((os.getenv('COMPAT_BOTS')or'bots')..'/FunLib/jmz_func').IsAttacking=function()return true end end}})do
 test('setup protects '..entry[1],function()local s=scene();entry[2](s);assert(s.rune.GetDesire()==1.9);s.rune.Think();assert(#s.actions==0)end)
end
test('ordinary setup issues one normal move',function()local s=scene();assert(s.rune.GetDesire()==1.9);s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='move' and s.actions[1][2]==s.locations[1])end)
test('at121 even still away never issues probe movement or pickup',function()local s=scene();s.now=121;assert(s.rune.GetDesire()==0);s.rune.Think();assert(#s.actions==0)end)
test('repeat121..175 does not renew or reissue',function()local s=scene();for i=0,100 do s.now=121+i*.5;assert(s.rune.GetDesire()==0);s.rune.Think()end;assert(#s.actions==0)end)
print('Native yield normal-dispatch guard: '..passed..' passed, 0 failed')
