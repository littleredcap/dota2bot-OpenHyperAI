-- Exercise the actual baseline purchase entry point, including failure fallthrough.
local root=os.getenv('COMPAT_BOTS')or'bots'
local passed,errors=0,{}
local function test(name,fn)local ok,e=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(e)end end
local SUCCESS,FAIL=0,73
local function setup(opts)
 opts=opts or{};local s={clock=opts.clock or 60,gold=opts.gold or 1000,orders={},owned={},logs={},slots={},results=opts.results or{}}
 local bot={theRole=opts.role or'core'};s.bot=bot
 function bot:GetUnitName()return'npc_dota_hero_test'end
 function bot:IsInvulnerable()return false end
 function bot:IsHero()return true end
 function bot:IsIllusion()return false end
 function bot:IsAlive()return true end
 function bot:HasModifier()return false end
 function bot:GetLevel()return 3 end
 function bot:GetGold()return s.gold end
 function bot:GetNetWorth()return 1000 end
 function bot:GetActiveMode()return 1 end
 function bot:GetAssignedLane()return 2 end
 function bot:GetHealth()return 1000 end
 function bot:GetMaxHealth()return 1000 end
 function bot:GetItemInSlot(slot)return s.slots[slot]end
 function bot:SetNextItemPurchaseValue(value)s.nextCost=value end
 function bot:DistanceFromSecretShop()return opts.heroSecret and 0 or 1000 end
 function bot:DistanceFromFountain()return 5000 end
 function bot:FindItemSlot()return -1 end
 function bot:GetNearbyHeroes()return{}end
 function bot:WasRecentlyDamagedByAnyHero()return false end
 function bot:GetCourierValue()return 0 end
 local costs={item_boots=500,item_clarity=50,item_tpscroll=100,item_aghanims_shard=1400}
 local function buy(owner,name)
  local list=s.results[name];local result=list and table.remove(list,1)or SUCCESS
  if opts.nilResult then result=nil end
  s.orders[#s.orders+1]={owner=owner,item=name,result=result}
  if result==SUCCESS then s.gold=s.gold-(costs[name]or 100);s.owned[name]=true end
  return result
 end
 function bot:ActionImmediate_PurchaseItem(name)return buy('hero',name)end
 local courier={};bot.theCourier=courier;s.courier=courier
 function courier:DistanceFromSecretShop()return opts.courierSecret and 0 or 1000 end
 function courier:ActionImmediate_PurchaseItem(name)return buy('courier',name)end
 local item={HasBuyBoots=function()return true end,GetEmptyInventoryAmount=function()return 6 end,
  GetItemCharges=function(_,name)return name=='item_tpscroll'and 1 or 0 end,HasItem=function()return false end,
  IsItemInHero=function(name)return s.owned[name]==true end,GetBasicItems=function(list)return{list[1]}end}
 local role={supportExist=true,invisEnemyExist=false,IsBanShadow=function()return false end,
  IsPvNMode=function()return opts.pvn==true end,UpdateInvisEnemyStatus=function()end}
 local plan=opts.plan or{'item_boots'}
 local modules={['bots/FunLib/aba_item']=item,['bots/FunLib/aba_role']=role,['bots/BotLib/hero_test']={sBuyList=plan,sSellList={}}}
 local env=setmetatable({GetBot=function()return bot end,GetScriptDirectory=function()return'bots'end,
  require=function(name)return assert(modules[name],name)end,DotaTime=function()return s.clock end,
  GetGameState=function()return 2 end,GAME_STATE_PRE_GAME=1,GAME_STATE_GAME_IN_PROGRESS=2,
  LANE_TOP=1,LANE_MID=2,LANE_BOT=3,
  GetGameMode=function()return opts.turbo and 23 or 1 end,GetItemCost=function(name)return costs[name]or 100 end,
  IsItemPurchasedFromSecretShop=function()return opts.secret==true end,
  GetItemStockCount=function()return opts.stock or 10 end,GetCourierState=function()return 1 end,COURIER_STATE_IDLE=1,
  PURCHASE_ITEM_SUCCESS=SUCCESS,print=function(line)s.logs[#s.logs+1]=line end}, {__index=_G})
 setfenv(assert(loadfile(root..'/item_purchase_generic.lua')),env)();s.env=env
 function s:seed(name)name=name or'item_boots';bot.itemToBuy={name};bot.currentItemToBuy=name;bot.currListItemToBuy={name};bot.currentComponentToBuy=name end
 function s:tick(delta)s.clock=s.clock+(delta or 0);env.ItemPurchaseThink()end
 function s:count(name)local count=0;for _,v in ipairs(s.orders)do if v.item==name then count=count+1 end end;return count end
 return s
end

test('a failed normal purchase is attempted once and retains its queue entry',function()
 local s=setup{results={item_boots={FAIL,SUCCESS}}};s:seed();s:tick()
 assert(#s.orders==1 and not s.owned.item_boots and s.bot.currentComponentToBuy=='item_boots'and #s.bot.currListItemToBuy==1)
end)
test('normal retry consumes exactly the successful result and stops duplicating',function()
 local s=setup{results={item_boots={FAIL,SUCCESS}}};s:seed();s:tick();s:tick(1.1)
 assert(#s.orders==2 and s.owned.item_boots and s.bot.currentComponentToBuy==nil and #s.bot.currListItemToBuy==0)
 s:tick(1.1);assert(#s.orders==2)
end)
test('failure logging reports the same result without buying again',function()
 local s=setup{results={item_boots={FAIL,SUCCESS}}};s:seed();s:tick()
 assert(#s.logs==1 and s.logs[1]:find(tostring(FAIL),1,true)and #s.orders==1)
end)
test('one ordinary success still advances the selected component',function()
 local s=setup();s:seed();s:tick();assert(#s.orders==1 and s.bot.currentComponentToBuy==nil and #s.bot.currListItemToBuy==0)
end)
test('courier secret-shop failure retains work for its later success',function()
 local s=setup{secret=true,courierSecret=true,results={item_boots={FAIL,SUCCESS}}};s:seed();s.bot.SecretShop=true;s:tick()
 assert(#s.orders==1 and s.orders[1].owner=='courier'and s.bot.currentComponentToBuy=='item_boots')
 s:tick(1.1);assert(#s.orders==2 and s.orders[2].owner=='courier'and s.bot.currentComponentToBuy==nil)
end)
test('Turbo success retains its original single purchase path',function()
 local s=setup{turbo=true};s:seed();s:tick();assert(#s.orders==1 and s.bot.currentComponentToBuy==nil)
end)
test('Turbo failure logging also retains a single attempt and its queue',function()
 local s=setup{turbo=true,results={item_boots={FAIL,SUCCESS}}};s:seed();s:tick()
 assert(#s.orders==1 and s.bot.currentComponentToBuy=='item_boots'and not s.owned.item_boots)
 s:tick(1.1);assert(#s.orders==2 and s.bot.currentComponentToBuy==nil)
end)
test('insufficient funds never consume the queued component',function()
 local s=setup{gold=1};s:seed();s:tick();assert(#s.orders==0 and s.bot.currentComponentToBuy=='item_boots')
end)
test('failed bootstrap Clarity remains retryable after bounded delay',function()
 local s=setup{role='support',plan={},results={item_clarity={FAIL,SUCCESS}}};s:tick();assert(s:count('item_clarity')==1)
 s:tick(.1);assert(s:count('item_clarity')==1);s:tick(1.1);assert(s:count('item_clarity')==2 and s.owned.item_clarity)
end)
test('failed or cooling-down Clarity does not starve normal shopping',function()
 local s=setup{role='support',results={item_clarity={FAIL,FAIL}}};s:seed();s:tick()
 assert(s:count('item_clarity')==1 and s:count('item_boots')==1 and s.owned.item_boots)
end)
test('successful Clarity remains a one-time bootstrap after it is used',function()
 local s=setup{role='support',plan={}};s:tick();s.owned.item_clarity=nil;s:tick(20)
 assert(s:count('item_clarity')==1)
end)
test('Clarity still excludes cores,pre30 seconds and PvN',function()
 for _,opts in ipairs({{role='core',plan={}},{role='support',plan={},clock=20},{role='support',plan={},pvn=true}})do
  local s=setup(opts);s:tick();assert(s:count('item_clarity')==0)
 end
end)
test('an unknown Clarity receipt cannot set the completed latch',function()
 local opts={role='support',plan={},nilResult=true};local s=setup(opts);s:tick();opts.nilResult=false;s:tick(1.1)
 assert(s:count('item_clarity')==2 and s.owned.item_clarity)
end)
test('an explicitly queued Shard remains retryable on purchase failure',function()
 local s=setup{gold=5000,results={item_aghanims_shard={FAIL,SUCCESS}}};s:seed('item_aghanims_shard');s:tick();s:tick(.1)
 assert(s:count('item_aghanims_shard')==1 and not s.owned.item_aghanims_shard)
 s:tick(1.1);assert(s:count('item_aghanims_shard')==2 and s.owned.item_aghanims_shard)
end)
test('no explicitly queued Shard keeps default deferred purchasing unchanged',function()
 local s=setup{gold=5000,plan={}};s:tick();s:tick(2);assert(s:count('item_aghanims_shard')==0)
end)
test('full stash preserves ordinary purchase rather than retrying through a log',function()
 local s=setup();s:seed();s.slots[14]={};s:tick();assert(#s.orders==0 and s.bot.currentComponentToBuy=='item_boots')
end)
for _,err in ipairs(errors)do io.stderr:write(err..'\n')end
print('Purchase receipts: '..passed..' passed, '..#errors..' failed');assert(#errors==0)
