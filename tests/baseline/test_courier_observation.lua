-- R393 supply returns: a fresh visible hero must use the existing visible
-- danger/cover policy, rather than being pre-empted by its older800m hint.
-- Replay positions are observational anchors, not exact live visibility proof.
local setup=dofile('tests/baseline/lane_supply_fixture.lua')
local function up(fn,key)
 for i=1,80 do local k,v=debug.getupvalue(fn,i);if not k then break end;if k==key then return v end end
 error('missing upvalue '..key)
end
local function scene()
 local s=setup();s:loadGeneric();s.x=up(up(s.env.CourierUsageThink,'CourierUsageComplement'),'X')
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
local passed,errors=0,{}
local function test(name,fn)local ok,e=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(e)end end
local function forbidden()error('hidden/private source read')end
local function hide(u)
 u.visible=false;u.GetLocation,u.GetPlayerID,u.GetAttackRange,u.GetAttackTarget,u.GetUnitName=forbidden,forbidden,forbidden,forbidden,forbidden
end

test('R393 fresh visible geometry outranks the same player older800m hint',function()
 local s=scene();s.visible={s:enemy(820)};s:memory(5,790);assert(not s:danger())
end)
test('current visible covered melee retains the original cover policy',function()
 local s=scene();s.visible={s:enemy(600)};s:memory(5,600);assert(not s:danger())
end)
test('a fresh source from the nearby pool also supersedes old location',function()
 local s=scene();s.near={s:enemy(820)};s:memory(5,790);assert(not s:danger())
end)
test('unseen recent800m source remains a danger',function()local s=scene();s:memory(5,790);assert(s:danger())end)
test('one fresh source cannot hide another unseen enemy',function()local s=scene();s.visible={s:enemy(1200,5)};s:memory(5,700);s:memory(6,700);assert(s:danger())end)
test('visible real source never needs its private last-seen lookup',function()
 local s=scene();s.visible={s:enemy(1000)};s.env.GetHeroLastSeenInfo=function(id)if id==5 then error('unnecessary old observation')end end
 assert(not s:danger())
end)
test('recent history resumes as soon as a source is no longer visible',function()
 local s=scene();local e=s:enemy(1000);s.visible={e};s:memory(5,700);assert(not s:danger());hide(e);assert(s:danger())
end)
test('an identifiable visible illusion cannot erase unseen real hero memory',function()
 local s=scene();local e=s:enemy(1200);e.illusion=true;s.visible={e};s:memory(5,700);assert(s:danger())
end)
test('a visible illusion in attack range is still physical danger',function()
 local s=scene();local e=s:enemy(100);e.illusion=true;s.visible={e};assert(s:danger())
end)
test('current explicit courier target remains unsafe despite escort',function()
 local s=scene();local e=s:enemy(600);e.target=s.courier;s.visible={e};assert(s:danger())
end)
test('current unescorted close hero remains unsafe',function()local s=scene();s.escort=false;s.visible={s:enemy(600)};assert(s:danger())end)
test('visible weapon range remains unsafe with cover',function()local s=scene();local e=s:enemy(450);e.range=400;s.visible={e};assert(s:danger())end)
test('existing long-range sniper protection remains',function()local s=scene();local e=s:enemy(1100);e.name='npc_dota_hero_sniper';s.visible={e};assert(s:danger())end)
test('the nearby-only unsafe range remains',function()local s=scene();local e=s:enemy(245);s.near={e};assert(s:danger())end)
test('hidden out-of-range memory never supplies private current geometry',function()
 local s=scene();local e=s:enemy(1000);hide(e);s.visible,s.near={e},{e};s:memory(5,1200);assert(not s:danger())
end)
test('hidden near memory is handled by the public hint only',function()
 local s=scene();local e=s:enemy(1000);hide(e);s.visible={e};s:memory(5,700);assert(s:danger())
end)
test('old sightings expire at the original1.8sec boundary',function()local s=scene();s:memory(5,700,1.8);assert(not s:danger())end)
test('dead hero history cannot cause recall',function()local s=scene();s.alive[5]=false;s:memory(5,700);assert(not s:danger())end)
test('dead current body never supplies private geometry',function()
 local s=scene();local e=s:enemy(1200);e.dead=true;e.GetLocation=forbidden;s.visible={e};s.alive[5]=false;assert(not s:danger())
end)
test('damaged courier still outranks all source evaluation',function()local s=scene();s.courier.hp=400;s.env.GetUnitList=forbidden;assert(s:danger())end)
test('healthy courier inside its original fountain cover stays safe',function()local s=scene();s.courier.fountainDistance=899;s.env.GetUnitList=forbidden;assert(not s:danger())end)
test('visible tower actually targeting courier stays unsafe',function()local s=scene();local t=s.unit(1200);t.target=s.courier;s.towers[0]=t;assert(s:danger())end)
test('unseen tower never supplies current target or position',function()local s=scene();local t=s.unit(10);hide(t);s.towers[0]=t;assert(not s:danger())end)
test('creep actually targeting courier stays unsafe',function()local s=scene();local u=s.unit(100);u.hero=false;u.target=s.courier;s.creeps={u};assert(s:danger())end)
test('hidden creep never supplies current target or position',function()local s=scene();local u=s.unit(100);u.hero=false;hide(u);s.creeps={u};assert(not s:danger())end)
test('legacy unescorted high-level creep caution remains',function()local s=scene();s.bot.level=11;s.escort=false;local u=s.unit(700);u.hero=false;s.creeps={u};assert(s:danger())end)
test('threat observation emits no courier or hero orders',function()local s=scene();s.visible={s:enemy(1000)};s:danger();assert(#s.orders==0 and #s.actions==0)end)
test('same callback cannot recall on stale memory of a fresh safe source',function()
 local s=scene();s.visible={s:enemy(820)};s:memory(5,790);s.courierState=5;s.env.COURIER_STATE_DELIVERING_ITEMS=5
 s.env.CourierUsageThink();assert(#s.orders==0)
end)
test('engine-identified illusion cannot suppress real-player history',function()
 local s=scene();local e=s:enemy(1200);e.illusion=true;s.visible={e};s:memory(5,700)
 s.j.IsSuspiciousIllusion=function()return false end;assert(s:danger())
end)
test('an unknown player identity cannot suppress another memory',function()
 local s=scene();s.visible={s:enemy(1200,-1)};s:memory(5,700);assert(s:danger())
end)
test('returned reason belongs to the actual current decision',function()
 local s=scene();s.visible={s:enemy(820)};s:memory(5,790);local danger,why=s:danger();assert(not danger and why=='none')
 s.visible={};danger,why=s:danger();assert(danger and why=='recent-enemy')
end)
test('the sole courier callback still orders one return for actual range danger',function()
 local s=scene();s.visible={s:enemy(200)};s.courierState=5;s.env.COURIER_STATE_DELIVERING_ITEMS=5
 s.env.CourierUsageThink();assert(#s.orders==1 and s.orders[1].action==s.env.COURIER_ACTION_RETURN_STASH_ITEMS)
end)
test('a visible Tempest Double cannot erase the unseen main hero',function()
 local s=scene();local e=s:enemy(1200);e.modifiers={modifier_arc_warden_tempest_double=true};s.visible={e};s:memory(5,700);assert(s:danger())
end)
for _,name in ipairs({'npc_dota_hero_meepo','npc_dota_hero_monkey_king'})do
 test('non-unique hero bodies retain public history '..name,function()
  local s=scene();local e=s:enemy(1200);e.name=name;s.visible={e};s:memory(5,700);assert(s:danger())
 end)
end
for _,e in ipairs(errors)do print(e)end
print('Courier observation: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,table.concat(errors,' / '))
