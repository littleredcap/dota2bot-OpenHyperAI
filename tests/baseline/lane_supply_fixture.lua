-- Shared real purchase/courier callback fixture for replay-derived supply tests.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local root=os.getenv('COMPAT_BOTS')or'bots'
local function up(fn,key)
 for i=1,80 do local k,v=debug.getupvalue(fn,i);if not k then break end;if k==key then return v end end
 error('missing real upvalue '..key)
end
return function(opts)
 opts=opts or{};local s=fixture('skeleton_king');s.clock=240;s.gold=149;s.worth=1214;s.orders={};s.slots={};s.logs={};s.courierSlots={}
 s.bot.hp=599;s.bot.maxhp=820;s.bot.regen=2;s.lane=3;s.bot.theRole='core';s.bot.level=4;s.courierValue=0
 s.bot.GetAssignedLane=function()return s.lane end
 s.bot.GetGold=function()return s.gold end;s.bot.GetNetWorth=function()return s.worth end
 s.bot.GetItemInSlot=function(_,n)return s.slots[n]end;s.bot.GetCourierValue=function()return s.courierValue end
 s.bot.GetStashValue=function()return s.stashValue or 0 end
 s.bot.SetNextItemPurchaseValue=function(_,v)s.nextCost=v end
 s.bot.FindItemSlot=function()return-1 end;s.bot.DistanceFromSecretShop=function()return 1000 end
 s.bot.WasRecentlyDamagedByAnyHero=function()return false end
 s.env.LANE_TOP=1;s.env.LANE_MID=2;s.env.LANE_BOT=3
 s.env.COURIER_STATE_IDLE=1;s.env.COURIER_STATE_AT_BASE=2;s.env.COURIER_STATE_RETURNING_TO_BASE=3;s.env.COURIER_STATE_DEAD=4
 s.env.COURIER_ACTION_RETURN_STASH_ITEMS=10;s.env.COURIER_ACTION_TAKE_STASH_ITEMS=11;s.env.COURIER_ACTION_TRANSFER_ITEMS=12
 s.env.COURIER_ACTION_SECRET_SHOP=13;s.env.COURIER_ACTION_BURST=14;s.env.BOT_MODE_SECRET_SHOP=99
 local costs={item_tango=90,item_boots=500,item_tpscroll=100,item_clarity=50,item_aghanims_shard=1400}
 s.costs=costs;s.env.GetItemCost=function(name)return costs[name]or 100 end
 s.env.IsItemPurchasedFromSecretShop=function()return false end;s.env.GetItemStockCount=function()return 10 end
 s.env.PURCHASE_ITEM_SUCCESS=0;s.env.print=function(v)s.logs[#s.logs+1]=v end
 s.env.GetGameMode=function()return s.turbo and 23 or 1 end
 function s:item(name,charges)
  return {GetName=function()return name end,GetCurrentCharges=function()return charges or 1 end,IsNull=function()return false end}
 end
 s.courier=s.unit(0);s.courier.hp=500;s.courier.maxhp=500;s.courier.fountainDistance=0
 s.courier.GetItemInSlot=function(_,n)return s.courierSlots[n]end
 s.courier.GetPlayerID=function()return s.foreignCourier and 1 or 0 end
 s.bot.theCourier=s.courier;s.courierState=s.env.COURIER_STATE_AT_BASE
 s.env.GetCourierState=function()return s.courierState end
 s.bot.ActionImmediate_PurchaseItem=function(_,name)
  local result=s.results and table.remove(s.results,1)or 0
  if s.unknownResult then result=nil end
  s.orders[#s.orders+1]={type='purchase',item=name,result=result}
  if result==0 then
   s.gold=s.gold-s.env.GetItemCost(name)
   if s.reflectPurchase~=false then for i=9,14 do if not s.slots[i]then s.slots[i]=s:item(name,3);break end end end
  end
  return result
 end
 s.bot.ActionImmediate_Courier=function(_,courier,action)assert(courier==s.courier);s.orders[#s.orders+1]={type='courier',action=action}end
 local item={HasBuyBoots=function()return true end,GetEmptyInventoryAmount=function()return 6 end,GetItemCharges=function(_,name)return name=='item_tpscroll'and 1 or 0 end,
  HasItem=function()return false end,IsItemInHero=function()return false end,GetBasicItems=function(list)return{list[1]}end}
 local role={supportExist=true,invisEnemyExist=false,IsBanShadow=function()return false end,IsPvNMode=function()return s.pvn==true end,UpdateInvisEnemyStatus=function()end}
 local prior=s.env.require;s.env.require=function(name)
  if name==root..'/FunLib/aba_item'then return item end
  if name==root..'/FunLib/aba_role'then return role end
  if name==root..'/BotLib/hero_skeleton_king'then return s.module end
  return prior(name)
 end
 s.module.sBuyList={'item_boots'};s.module.sSellList={}
 setfenv(assert(loadfile(root..'/item_purchase_generic.lua')),s.env)()
 s.bot.itemToBuy={'item_boots'};s.bot.currentItemToBuy='item_boots';s.bot.currListItemToBuy={'item_boots'};s.bot.currentComponentToBuy='item_boots'
 function s:buy(delta)s.clock=s.clock+(delta or 0);self.env.ItemPurchaseThink()end
 function s:count(name)local n=0;for _,o in ipairs(s.orders)do if o.item==name then n=n+1 end end;return n end
 function s:delivery()
  if not self.loadedGeneric then
   self:loadGeneric();self.x=up(up(self.env.CourierUsageThink,'CourierUsageComplement'),'X')
   self.x.IsCourierTargetedByUnit=function()return self.courierThreat==true end
   self.x.IsEnemyHeroAroundSecretShop=function()return false end
   self.j.Item.GetEmptyInventoryAmount=function(unit)local n=0;for i=0,8 do if unit:GetItemInSlot(i)==nil then n=n+1 end end;return n end
   self.loadedGeneric=true
  end
  self.env.CourierUsageThink()
 end
 function s:receipt()self.bot.laneRegenPurchase={item='item_tango',at=self.clock}end
 function s:expectDelivery(action)
  self:delivery();assert(#self.orders==1 and self.orders[1].type=='courier'and self.orders[1].action==action,'wrong or missing courier intent')
 end
 return s
end
