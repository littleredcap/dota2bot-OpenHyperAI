local root=assert(arg[1],'instrumented source directory required')
local getenv=os.getenv
local function scene(path,trace)
 os.getenv=function(k)if k=='COMPAT_BOTS'then return path end;return getenv(k)end
 local s=dofile('tests/baseline/opening_trade_fixture.lua')();os.getenv=getenv
 s.clock=410.5;s.game=561.5;s.logs={};s.env.print=function(line)s.logs[#s.logs+1]=line end
 s.bot.xingyiResourceTimingTrace=trace;s.bot.xingyiLaneSafetyTrace=false
 s.bot.v.last=560.1;s.bot.v.range=400;s.bot.v.point=.3;s.bot.v.interval=1.7
 s.creep=s.unit{team=3,x=350,hp=43,maxhp=550,pid=-1,name='npc_dota_creep_badguys_ranged'}
 s.x.CanBeAttacked=function(u)return u==s.creep and not s.invalid end
 s.x.WillBreakInvisible=function()return false end
 s.j.GetLaneTowerLastHit=function()return s.window end
 s.j.IsUnownedLaneCreep=function(u)return u==s.creep and not s.owned end
 s.bot.v.target=nil
 return s
end
local cases={
 {'last hit',function()end,true,true},
 {'deny',function(s)s.creep.v.team=2 end,true,true},
 {'invalid target',function(s)s.invalid=true end,false,false},
 {'disarmed',function(s)s.bot.IsDisarmed=function()return true end end,false,false},
 {'hexed',function(s)s.bot.IsHexed=function()return true end end,false,false},
 {'locked windup',function(s)s.window={locked=true}end,false,false},
 {'expired selection',function(s)s.window={expires=true}end,false,false},
 {'hidden target',function(s)s.creep.CanBeSeen=function()return false end end,true,false},
 {'owned unit',function(s)s.owned=true end,true,false},
 {'before horn',function(s)s.clock=-1 end,true,false},
 {'after window',function(s)s.clock=616 end,true,false},
 {'stale risk',function(s)s.bot.publicLaneThreat={at=410,risk={damage=999}}end,true,true},
 {'fresh risk',function(s)s.bot.publicLaneThreat={at=s.clock,risk={damage=262,heroDamage=230,fieldDamage=32}}end,true,true},
 {'known phase',function(s)s.bot.GetCurrentActiveAbility=function()return {GetName=function()return 'ability'end,IsInAbilityPhase=function()return true end}end end,true,true},
 {'unknown phase',function(s)s.bot.GetCurrentActiveAbility=function()return {}end end,true,true},
 {'error stat',function(s)s.bot.GetLastAttackTime=function()error('failed stat')end end,true,true},
 {'failed observer',function(s)s.bot.GetLocation=function()error('failed observer')end end,true,false},
 {'failed output',function(s)s.env.print=function(line)if line:find('resource%-timing%]')then error('failed output')end;s.logs[#s.logs+1]=line end end,true,false},
}
local passed=0
for _,case in ipairs(cases)do for _,trace in ipairs({false,true})do
 local a,b=scene('bots',trace),scene(root,trace);case[2](a);case[2](b)
 local ra=a.x.SubmitSelectedAttack(a.creep,'selected');local rb=b.x.SubmitSelectedAttack(b.creep,'selected')
 assert(ra==case[3] and rb==ra,case[1]..' changed result')
 assert(#a.actions==#b.actions,case[1]..' changed order count')
 for i,v in ipairs(a.actions)do assert(v[1]==b.actions[i][1] and v[3]==b.actions[i][3],case[1]..' changed original action')end
 local count=0;for _,line in ipairs(b.logs)do if line:find('%[XY resource%-timing%]')then count=count+1 end end
 assert(count==(trace and case[4] and 1 or 0),case[1]..' wrong observation count '..count)
 if trace and case[1]=='last hit'then assert(b.logs[1]:find('hp=43')and b.logs[1]:find('last=560.1')and b.logs[1]:find('game=561.5'))end
 if trace and case[1]=='stale risk'then assert(b.logs[1]:find('risk=not%-current'))end
 if trace and case[1]=='fresh risk'then assert(b.logs[1]:find('risk=262'))end
 passed=passed+1
end end
do
 local s=scene(root,true)
 for i=1,4 do s.x.SubmitSelectedAttack(s.creep,'selected');s.clock=s.clock+.1 end
 assert(#s.actions==4 and #s.logs==2,'trace throttling changed repeated attacks');passed=passed+1
 s.clock=300;s.x.SubmitSelectedAttack(s.creep,'selected');assert(#s.logs==3,'time rollback trace lost');passed=passed+1
 s.bot.xyFrozenResourceTiming.count=2400;s.clock=400;s.x.SubmitSelectedAttack(s.creep,'selected');assert(#s.logs==3 and #s.actions==6,'bounded trace suppressed original');passed=passed+1
end
do local s=scene(root,true);s.x.SubmitSelectedAttack(s.creep,'other');assert(#s.logs==0 and #s.actions==1,'other source modified');passed=passed+1 end
print('Resource timing observer equivalence: '..passed..' passed, 0 failed')
