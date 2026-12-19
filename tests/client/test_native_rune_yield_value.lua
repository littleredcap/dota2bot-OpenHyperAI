local fixture=dofile('tests/baseline/rune_fixture.lua')
local passed=0
local function test(n,f)local ok,e=pcall(f);assert(ok,n..': '..tostring(e));passed=passed+1 end
local function scene()
 local s=fixture();s.j=s.env.require((os.getenv('COMPAT_BOTS')or'bots')..'/FunLib/jmz_func');s.now=116;s.env.IsLocationVisible=function()return true end;s.bot.GetPlayerID=function()return 0 end
 s.bot.x,s.bot.y=1180,-1216;s.locations[1]=s.env.Vector(1180,-1216);s.statuses[0],s.statuses[1]=1,1
 local a={trained=true,hidden=false,ready=true,cost=50,level=1,passive=false};function a:IsTrained()return self.trained end;function a:IsHidden()return self.hidden end;function a:IsFullyCastable()return self.ready end
 s.bot.GetAbilityByName=function(_,n)assert(n=='sniper_take_aim');return a end
 function a:GetManaCost()return self.cost end;function a:GetLevel()return self.level end;function a:IsPassive()return self.passive end
 s.bot.Action_UseAbility=function(_,spell)assert(spell==a);s.actions[#s.actions+1]={'cast',spell}end;s.a=a;return s
end
test('one actual ordinary spell only',function()local s=scene();s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='cast');for i=1,50 do s.now=116+i/30;s.rune.Think()end;assert(#s.actions==1)end)
test('before116 no spend',function()local s=scene();s.now=115.9;s.rune.Think();assert(#s.actions==0)end)
test('at121 no spend or move',function()local s=scene();s.now=121;assert(s.rune.GetDesire()==0);s.rune.Think();assert(#s.actions==0)end)
test('scout never spends',function()local s=scene();s.bot.GetPlayerID=function()return 4 end;s.bot.x,s.bot.y=200,0;s.locations[0]=s.env.Vector(0,0);s.rune.Think();for _,a in ipairs(s.actions)do assert(a[1]~='cast' and a[1]~='pickup')end end)
for _,v in ipairs({'trained','hidden','ready'})do test('unavailable '..v,function()local s=scene();s.a[v]=v=='hidden';for i=1,30 do s.rune.Think()end;assert(#s.actions==0)end)end
for _,v in ipairs({'queued','cast','using','channel'})do test('protect '..v,function()local s=scene();s.bot[v]=v=='queued'and 1 or true;s.rune.Think();assert(#s.actions==0);s.bot[v]=nil;s.now=117;s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='cast')end)end
test('no ability API does not invent spell',function()local s=scene();s.bot.GetAbilityByName=nil;for i=1,20 do s.rune.Think()end;assert(#s.actions==0)end)
test('zero-cost skill cannot pretend to create a mana deficit',function()local s=scene();s.a.cost=0;s.rune.Think();assert(#s.actions==0)end)
test('passive skill cannot be submitted',function()local s=scene();s.a.passive=true;s.rune.Think();assert(#s.actions==0)end)
test('missing skill cannot be submitted',function()local s=scene();s.bot.GetAbilityByName=function()return nil end;s.rune.Think();assert(#s.actions==0)end)
test('completed first attempt cannot spend twice after next callback',function()local s=scene();s.rune.Think();s.now=120.9;s.rune.Think();assert(#s.actions==1)end)
test('an attack windup is protected before the one spending attempt',function()local s=scene();s.j.IsAttacking=function()return true end;s.rune.Think();assert(#s.actions==0);s.j.IsAttacking=function()return false end;s.now=117;s.rune.Think();assert(#s.actions==1)end)
print('Native yield mana-value probe: '..passed..' passed, 0 failed')
