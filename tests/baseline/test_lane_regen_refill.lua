-- Replay-derived self-supply inputs exercise the real purchase and courier hooks.
-- No fixture pretends that a purchase or a courier order is actual delivery.
local passed,errors=0,{}
local function test(name,fn)local ok,e=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(e)end end
local setup=dofile('tests/baseline/lane_supply_fixture.lua')

test('R340 WK4min: no held or flying healing stock creates an affordable refill',function()
 local s=setup();s:buy();assert(s:count('item_tango')==1 and s.bot.laneRegenPurchase and s.bot.laneRegenPurchase.at==240)
 assert(s.bot.currentComponentToBuy=='item_boots'and #s.bot.currListItemToBuy==1,'refill consumed equipment work')
end)
test('R340 SS5min: unused gold plus missing stock is not hidden by distant outfit Flask',function()
 local s=setup();s.clock=300;s.bot.hp=592;s.bot.maxhp=760;s.gold=386;s.worth=1201;s.bot.itemToBuy={'item_flask','item_boots'}
 s:buy();assert(s:count('item_tango')==1 and s:count('item_flask')==0)
end)
test('top lane has the same self-stock rule without opponent or hero-name special casing',function()local s=setup();s.lane=1;s:buy();assert(s:count('item_tango')==1)end)
test('mid retains its own ordinary equipment purchase',function()local s=setup();s.lane=2;s.gold=600;s:buy();assert(s:count('item_tango')==0 and s:count('item_boots')==1)end)
test('pregame and post10min do not enter early refill',function()
 for _,t in ipairs({-30,20,600,700})do local s=setup();s.clock=t;s:buy();assert(s:count('item_tango')==0)end
end)
test('dead or fountain-healing actors do not buy unnecessary lane refill',function()
 for _,why in ipairs({'dead','fountain'})do local s=setup();if why=='dead'then s.bot.dead=true else s.bot.fountainDistance=100 end;s:buy();assert(s:count('item_tango')==0)end
end)
test('Turbo and PvN keep their existing shopping',function()for _,k in ipairs({'turbo','pvn'})do local s=setup();s[k]=true;s:buy();assert(s:count('item_tango')==0)end end)
test('full or slightly injured health does not divert economic progression',function()
 for _,hp in ipairs({820,800,700})do local s=setup();s.bot.hp=hp;s:buy();assert(s:count('item_tango')==0)end
end)
test('high self regeneration can cover the small deficit without a purchase',function()local s=setup();s.bot.regen=20;s:buy();assert(s:count('item_tango')==0)end)
test('running own Tango or Flask effect does not immediately trigger more consumables',function()
 for _,mod in ipairs({'modifier_tango_heal','modifier_flask_healing'})do local s=setup();s.bot.modifiers={[mod]=true};s.bot.regen=12;s:buy();assert(s:count('item_tango')==0)end
end)
test('healing-disabled state does not receive a speculative purchase',function()local s=setup();s.bot.modifiers={modifier_ice_blast=true};s:buy();assert(s:count('item_tango')==0)end)
test('held,backpack or stash stock blocks duplicate buying',function()
 for _,slot in ipairs({0,6,8,9,14})do local s=setup();s.slots[slot]=s:item('item_tango',3);s:buy();assert(s:count('item_tango')==0)end
end)
test('a held Salve is stock even when the engine reports zero charges',function()local s=setup();s.slots[0]=s:item('item_flask',0);s:buy();assert(s:count('item_tango')==0)end)
test('two shared Tango singles already provide held reserve',function()local s=setup();s.slots[0]=s:item('item_tango_single',1);s.slots[1]=s:item('item_tango_single',1);s:buy();assert(s:count('item_tango')==0)end)
test('empty bottle or zero Tango charges are not fabricated healing supply',function()
 for _,name in ipairs({'item_tango','item_bottle'})do local s=setup();s.slots[0]=s:item(name,0);s:buy();assert(s:count('item_tango')==1)end
end)
test('an own charged bottle already supplies recovery',function()local s=setup();s.slots[0]=s:item('item_bottle',1);s:buy();assert(s:count('item_tango')==0)end)
test('owned courier health stock is counted before equipment is advanced',function()local s=setup();s.courierSlots[1]=s:item('item_flask',1);s:buy();assert(s:count('item_tango')==0)end)
test('unknown courier cargo cannot be assumed to lack health supplies',function()local s=setup();s.bot.theCourier=nil;s.courierValue=100;s:buy();assert(s:count('item_tango')==0)end)
test('foreign courier is never read as own stock',function()local s=setup();s.foreignCourier=true;s.courierSlots[0]=s:item('item_flask');s:buy();assert(s:count('item_tango')==1)end)
test('the immediate healing component stays in the ordinary queue',function()
 local s=setup();s.bot.currentComponentToBuy='item_tango';s.bot.currListItemToBuy={'item_tango'};s:buy();assert(s:count('item_tango')==1 and not s.bot.laneRegenPurchase)
end)
test('a newly selected top-level Tango is not independently duplicated',function()
 local s=setup();s.bot.currentComponentToBuy=nil;s.bot.currentItemToBuy=nil;s.bot.currListItemToBuy={};s.bot.itemToBuy={'item_tango'};s:buy();assert(s:count('item_tango')==0 and s.bot.currentItemToBuy=='item_tango')
end)
test('no stash space or receive space leaves ordinary shopping untouched',function()
 for _,where in ipairs({'stash','hero'})do local s=setup();local lo,hi=where=='stash'and 9 or 0,where=='stash'and 14 or 8;for i=lo,hi do s.slots[i]=s:item('item_branches')end;s:buy();assert(s:count('item_tango')==0)end
end)
test('insufficient funds or an invalid dynamic cost does not spend',function()
 for _,bad in ipairs({'gold','cost'})do local s=setup();if bad=='gold'then s.gold=1 else s.costs.item_tango=0 end;s:buy();assert(s:count('item_tango')==0)end
end)
test('failed optional purchase backs off and lets the ordinary queue run',function()
 local s=setup();s.gold=1000;s.results={73,0};s:buy();assert(s:count('item_tango')==1 and s:count('item_boots')==1 and not s.bot.laneRegenPurchase)
 s:buy(.1);assert(s:count('item_tango')==1);s.gold=200;s.results={0};s:buy(1.1);assert(s:count('item_tango')==2 and s.bot.laneRegenPurchase)
end)
test('unknown purchase result cannot acquire a successful refill receipt',function()local s=setup();s.unknownResult=true;s:buy();assert(not s.bot.laneRegenPurchase)end)
test('short receipt-to-inventory gap never creates an immediate duplicate',function()local s=setup();s.reflectPurchase=false;s.gold=1000;s:buy();s:buy(.1);assert(s:count('item_tango')==1)end)
test('successful purchase is not a delivery or a healing command',function()local s=setup();s:buy();assert(#s.orders==1 and s.orders[1].type=='purchase'and not s.bot.laneRegenPurchase.delivered)end)
test('actual own in-flight equipment does not block a known absence of healing stock',function()local s=setup();s.courierValue=500;s.courierSlots[0]=s:item('item_boots');s:buy();assert(s:count('item_tango')==1)end)
test('additional recovery remains bounded to three packs after observed depletion',function()
 local s=setup();s.worth=1000
 for i=1,6 do s.slots={};s.gold=1000;s.clock=240+i*20;s:buy()end
 assert(s:count('item_tango')==3,'unbounded optional spending')
end)
test('R3424:50 cash can refill after the first pack despite poor net worth',function()
 local s=setup();s.clock=140.833;s:buy();assert(s:count('item_tango')==1)
 s.clock=290;s.slots={};s.bot.hp=563;s.bot.maxhp=880;s.gold=97;s.worth=1012
 s:buy();assert(s:count('item_tango')==2,'recovery requires income growth before it can restore income')
end)
test('R3425:10 repeat recovery does not consume ordinary recipe work',function()
 local s=setup();s.clock=140;s:buy();s.clock=310;s.slots={};s.bot.hp=493;s.bot.maxhp=930;s.gold=126;s.worth=1041
 s.bot.currentComponentToBuy='item_recipe_magic_wand';s.bot.currListItemToBuy={'item_recipe_magic_wand'}
 s:buy();assert(s:count('item_tango')==2 and s.bot.currentComponentToBuy=='item_recipe_magic_wand')
end)
test('one held charge is current recovery, not proof of a later reserve',function()
 for _,name in ipairs({'item_tango','item_tango_single'})do local s=setup();s.slots[0]=s:item(name,1);s:buy();assert(s:count('item_tango')==1)end
end)
-- R363 5:52.400: one ordinary Tango was already in slot 6 behind six
-- equipment slots. The three delivered charges merged into that same stack.
local function blockedStack()
 local s=setup();s.lane=1;s.clock=352.400;s.bot.hp=858;s.bot.maxhp=1100
 for i,name in ipairs({'item_belt_of_strength','item_gauntlets','item_quelling_blade','item_magic_wand','item_boots','item_gauntlets'})do
  s.slots[i-1]=s:item(name,0)
 end
 s.slots[6]=s:item('item_tango',1)
 return s
end
test('R363 a stranded last ordinary Tango defers extra stock without a receipt',function()
 local s=blockedStack();s:buy();s:buy(.1)
 assert(s:count('item_tango')==0 and not s.bot.laneRegenPurchase and s.gold==149)
end)
test('R360 a previously stranded stack returning to main inventory is reconsidered',function()
 local s=blockedStack();s.clock=376.567;s.bot.hp=857
 s.slots[0],s.slots[1],s.slots[4]=s.slots[4],s.slots[0],s.slots[1]
 s:buy();assert(s:count('item_tango')==0)
 -- The belt and boots combine. Keep the last charge and a real deficit.
 s.slots[0]=s:item('item_power_treads',0);s.slots[1],s.slots[6]=s.slots[6],nil
 s:buy(.1);assert(s:count('item_tango')==1 and s.bot.laneRegenPurchase.at==s.clock)
end)
test('a free main slot permits refill even before a backpack stack moves',function()
 for slot=6,8 do
  local s=blockedStack();s.slots[6]=nil;s.slots[slot]=s:item('item_tango',1)
  s:buy();assert(s:count('item_tango')==0)
  s.slots[5]=nil;s:buy(.1);assert(s:count('item_tango')==1)
 end
end)
test('deferred refill leaves ordinary affordable equipment ahead of speculative stock',function()
 local s=blockedStack();s.gold=600;s.costs.item_gloves=450
 s.bot.currentComponentToBuy='item_gloves';s.bot.currListItemToBuy={'item_gloves'}
 s.bot.currentItemToBuy='item_power_treads';s.bot.itemToBuy={'item_power_treads'}
 s:buy()
 assert(s:count('item_tango')==0 and s:count('item_gloves')==1 and not s.bot.laneRegenPurchase)
end)
test('full main slots alone do not cancel first stock or a distinct shared charge',function()
 for _,held in ipairs({'none','empty','shared'})do
  local s=blockedStack()
  if held=='none'then s.slots[6]=nil
  elseif held=='empty'then s.slots[6]=s:item('item_tango',0)
  else s.slots[6]=s:item('item_tango_single',1)end
  s:buy();assert(s:count('item_tango')==1,held)
 end
end)
test('a requested ordinary Tango remains the sole queued purchase despite the blocked stack',function()
 local s=blockedStack();s.bot.currentComponentToBuy='item_tango';s.bot.currListItemToBuy={'item_tango'}
 s:buy();assert(s:count('item_tango')==1 and not s.bot.laneRegenPurchase)
end)
test('a newly opened slot still respects actual pending delivery and normal health checks',function()
 for _,why in ipairs({'courier','healthy','late'})do
  local s=blockedStack();s:buy();s.slots[2]=nil
  if why=='courier'then s.courierSlots[0]=s:item('item_tango',3)
  elseif why=='healthy'then s.bot.hp=s.bot.maxhp
  else s.clock=600 end
  s:buy(.1);assert(s:count('item_tango')==0,why)
 end
end)
test('last-charge replenishment cannot duplicate a pack already in own stash',function()
 local s=setup();s.slots[0]=s:item('item_tango',1);s.slots[9]=s:item('item_tango',3);s:buy();assert(s:count('item_tango')==0)
end)
test('one actual healing charge in stash or courier is still an in-flight delivery',function()
 for _,where in ipairs({'stash','courier'})do local s=setup();if where=='stash'then s.slots[9]=s:item('item_tango_single',1)else s.courierSlots[0]=s:item('item_tango',1)end;s:buy();assert(s:count('item_tango')==0)end
end)
test('a running Tango insufficient for a large deficit can request its next pack',function()
 local s=setup();s.bot.hp=300;s.bot.maxhp=1000;s.bot.regen=8;s.bot.modifiers={modifier_tango_heal=true};s:buy();assert(s:count('item_tango')==1)
end)
test('adequate running regeneration does not buy reserves just to exhaust the quota',function()
 local s=setup();s.slots[0]=s:item('item_tango',1);s.bot.regen=12;s.bot.modifiers={modifier_tango_heal=true};s:buy();assert(s:count('item_tango')==0)
end)
test('actual purchased stash Tango is dispatched without waiting for Boots money',function()
 local s=setup();s:buy();s.orders={};s:expectDelivery(s.env.COURIER_ACTION_TAKE_STASH_ITEMS)
end)
test('at-base supply dispatch issues one order and does not launch a secret-shop detour',function()
 local s=setup();s:receipt();s.slots[9]=s:item('item_tango');s.bot.SecretShop=true;s:expectDelivery(s.env.COURIER_ACTION_TAKE_STASH_ITEMS)
end)
test('idle carrier with actual refill Tango transfers rather than going home first',function()
 local s=setup();s:receipt();s.courierSlots[0]=s:item('item_tango');s.courierState=s.env.COURIER_STATE_IDLE;s.courier.fountainDistance=2000;s:expectDelivery(s.env.COURIER_ACTION_TRANSFER_ITEMS)
end)
test('a promised purchase without a real item does not dispatch a health delivery',function()local s=setup();s:receipt();s:delivery();assert(#s.orders==0)end)
test('courier danger still wins over urgent supplies',function()
 local s=setup();s:receipt();s.courierSlots[0]=s:item('item_tango');s.courierThreat=true;s:expectDelivery(s.env.COURIER_ACTION_RETURN_STASH_ITEMS)
end)
test('a damaged at-base courier is not forced out',function()local s=setup();s:receipt();s.slots[9]=s:item('item_tango');s.courier.hp=300;s:delivery();assert(#s.orders==0)end)
test('full recipient inventory does not force an impossible urgent delivery',function()
 local s=setup();s:receipt();s.courierSlots[0]=s:item('item_tango');s.courierValue=90;for i=0,8 do s.slots[i]=s:item('item_branches')end;s:delivery();assert(#s.orders==0)
end)
test('dead courier or dead recipient does not dispatch the refill',function()
 for _,why in ipairs({'courier','hero'})do local s=setup();s:receipt();s.slots[9]=s:item('item_tango');if why=='courier'then s.courierState=s.env.COURIER_STATE_DEAD else s.bot.dead=true end;s:delivery();assert(#s.orders==0)end
end)
test('actual stock survives receipt expiry while post10minutes keeps normal dispatch',function()
 for _,why in ipairs({'expired','post'})do local s=setup();s:receipt();s.slots[9]=s:item('item_tango');s.gold=500;if why=='expired'then s.clock=430 else s.clock=600 end;s:delivery();if why=='expired'then assert(#s.orders==1 and s.orders[1].action==s.env.COURIER_ACTION_TAKE_STASH_ITEMS)else assert(#s.orders==0)end end
end)
test('already returning courier keeps the existing non-urgent behavior',function()
 local s=setup();s:receipt();s.slots[9]=s:item('item_tango');s.gold=500;s.courierState=s.env.COURIER_STATE_RETURNING_TO_BASE;s:delivery();assert(#s.orders==0)
end)
test('normal equipment dispatch remains available without refill markers',function()
 local s=setup();s.bot.currListItemToBuy={};s.slots[9]=s:item('item_boots');s:expectDelivery(s.env.COURIER_ACTION_TAKE_STASH_ITEMS)
end)
for _,err in ipairs(errors)do io.stderr:write(err..'\n')end
print('Lane regen refill: '..passed..' passed, '..#errors..' failed');assert(#errors==0)
