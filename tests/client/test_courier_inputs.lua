-- R393 supply returns: a fresh visible hero must use the existing visible
-- danger/cover policy, rather than being pre-empted by its older800m hint.
-- Replay positions are observational anchors, not exact live visibility proof.
local function up(fn,key)
 for i=1,80 do local k,v=debug.getupvalue(fn,i);if not k then break end;if k==key then return v end end
 error('missing upvalue '..key)
end
local originalGetenv=os.getenv
local function scene(path,trace)
 os.getenv=function(k)if k=="COMPAT_BOTS"then return path end;return originalGetenv(k)end
 local s=dofile('tests/baseline/lane_supply_fixture.lua')();s:loadGeneric();s.x=up(up(s.env.CourierUsageThink,'CourierUsageComplement'),'X');os.getenv=originalGetenv;s.bot.xingyiLaneSafetyTrace=trace
 s.clock=178.333;s.bot.level=3;s.courier.fountainDistance=5000;s.courier.x=0
 s.visible,s.near,s.creeps,s.seen,s.towers={},{},{},{},{};s.escort=true;s.alive={[5]=true,[6]=true}
 s.env.UNIT_LIST_ENEMY_HEROES,s.env.UNIT_LIST_ENEMY_CREEPS=51,52
 s.env.GetUnitList=function(kind)if kind==51 then return s.visible elseif kind==52 then return s.creeps end return{}end
 s.bot.GetNearbyHeroes=function()return s.near end
 s.env.GetTower=function(_,index)return s.towers[index]end
 s.env.GetTeamPlayers=function()return{5,6}end
 s.env.IsHeroAlive=function(id)return s.alive[id]==true end
 s.env.GetHeroLastSeenInfo=function(id)return s.seen[id]end
 s.env.GetUnitToLocationDistance=function(unit,loc)local a=unit:GetLocation();return math.sqrt((a.x-loc.x)^2+(a.y-loc.y)^2)end
 s.j.GetAlliesNearLoc=function()return s.escort and{s.bot}or{}end
 s.j.IsValidHero=function(u)return u and not u:IsNull()and u:CanBeSeen()and u:IsAlive()and u:IsHero()end
 s.j.IsSuspiciousIllusion=function(u)return u.illusion==true end
 local real=dofile('tests/baseline/opening_trade_fixture.lua')().j
 real.IsSuspiciousIllusion=function(u)return s.j.IsSuspiciousIllusion(u)end
 s.j.GetVisiblePrimaryPlayerID=function(u)return real.GetVisiblePrimaryPlayerID(u)end
 s.x.IsEnemyHeroAroundSecretShop=function()return false end
 function s:enemy(x,id)
  local u=self.unit(x);u.range=150;u.name='npc_dota_hero_dragon_knight'
  u.GetPlayerID=function()return id or 5 end
  return u
 end
 function s:memory(id,x,age)self.seen[id]={{location={x=x,y=0},time_since_seen=age or .1}}end
 function s:danger()return self.x.IsCourierTargetedByUnit(self.courier)end
 return s
end

local root=assert(arg[1],'instrumented root required')
local cases={
 {'covered visible',function(s)s.visible={s:enemy(600)}end},
 {'covered nearby',function(s)s.near={s:enemy(600)}end},
 {'actual visible target',function(s)local e=s:enemy(600);e.target=s.courier;s.visible={e}end},
 {'unescorted',function(s)s.escort=false;s.visible={s:enemy(600)}end},
 {'visible range',function(s)s.visible={s:enemy(200)}end},
 {'nearby range',function(s)s.near={s:enemy(200)}end},
 {'visible sniper',function(s)local e=s:enemy(1100);e.name='npc_dota_hero_sniper';s.visible={e}end},
 {'history only',function(s)s:memory(5,700)end},
 {'visible supersedes history',function(s)s:memory(5,700);s.visible={s:enemy(1100)}end},
 {'missing identity',function(s)s.visible={s:enemy(600,-1)}end},
 {'damaged',function(s)s.courier.hp=400 end},
 {'fountain',function(s)s.courier.fountainDistance=100 end},
 {'both actual pools',function(s)local e=s:enemy(600);s.visible,s.near={e},{e}end},
 {'hidden',function(s)local e=s:enemy(200);e.visible=false;e.GetLocation=function()error('hidden position')end;s.visible={e}end},
}
local function spy(s)
 s.reads={};local function wrap(obj,label)
  for k,v in pairs(obj)do if type(v)=='function'then local key,fn=k,v;obj[k]=function(...)s.reads[#s.reads+1]=label..key;return fn(...)end end end
 end
 wrap(s.bot,'bot.');wrap(s.courier,'courier.');wrap(s.env,'api.');wrap(s.j,'j.')
 local seen={};for _,pool in ipairs({s.visible,s.near})do for _,e in ipairs(pool)do if not seen[e]then seen[e]=true;wrap(e,'enemy.')end end end
end
local passed=0
for _,q in ipairs(cases)do for _,trace in ipairs({false,true})do
 local a,b=scene('bots',trace),scene(root,trace);q[2](a);q[2](b);spy(a);spy(b)
 local x,why=a:danger();local y,reason=b:danger()
 assert(x==y and why==reason,q[1]..' classifier changed')
 assert(table.concat(a.reads,',')==table.concat(b.reads,','),q[1]..' query count/order changed')
 assert(#a.actions==0 and #b.actions==0 and #a.orders==0 and #b.orders==0)
 assert(a.bot.xyCourierInputs==nil)
 assert(type(b.bot.xyCourierInputs)==(trace and 'table'or'nil'))
 if trace and q[1]=='covered visible'then
  local row=assert(b.bot.xyCourierInputs[1]);assert(row.pool=='visible'and row.distance==600 and row.player==5 and row.cover==1 and row.target==false and row.range==150)
 elseif trace and q[1]=='unescorted'then
  local row=assert(b.bot.xyCourierInputs[1]);assert(row.cover==0 and row.target==nil,'short-circuited target invented')
 elseif trace and q[1]=='both actual pools'then
  assert(#b.bot.xyCourierInputs==2 and b.bot.xyCourierInputs[1].player==b.bot.xyCourierInputs[2].player)
 end
 passed=passed+1
end end
print('Courier input equivalence: '..passed..' passed, 0 failed')
