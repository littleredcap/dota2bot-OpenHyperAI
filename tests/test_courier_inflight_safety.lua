-- Exercise the real supply module and the real courier consumer, not a second
-- courier policy. Optional file arguments support an ignored frozen-old red run.
local supplyPath = arg[1] or 'bots/FunLib/lane_supply.lua'
local genericPath = arg[2] or 'bots/ability_item_usage_generic.lua'
local function read(path)
    local f=assert(io.open(path,'rb')); local s=f:read('*a'); f:close(); return s
end
local supplyCode,genericCode=read(supplyPath),read(genericPath)
local mathCode=read('bots/FunLib/jmz_func.lua')
local function part(s,first,last)
    local a=assert(s:find(first,1,true),first)
    local b=assert(s:find(last,a,true),last)
    return s:sub(a,b-1)
end
local count=0
local function check(value,msg) count=count+1; assert(value,msg) end
local function pos(x,y) return {x=x,y=y,z=0} end
local function distance(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
local function fixture(options)
    local o=options or {}
    local f={now=88,state=o.state or 3,orders={},emits={},enemyScans=0,fullScans=0,
        enemies={},seen={},members={},towers={},creeps={},projectReads=0}
    local c={at=pos(-6657,-5738),project=pos(-6400,-5500),base=599,hp=8,
        IsNull=function()return false end,IsAlive=function()return true end,
        GetMaxHealth=function()return 8 end,GetCurrentMovementSpeed=function()return 300 end,
        FindItemSlot=function()return 0 end}
    function c:GetLocation()return self.at end
    function c:GetHealth()return self.hp end
    function c:GetExtrapolatedLocation(dt)
        f.projectReads=f.projectReads+1; check(dt==.9,'the existing actual .9 trajectory is used')
        if self.projectError then error('projection unavailable') end
        return self.project
    end
    function c:DistanceFromFountain()return self.base end
    function c:GetAbilityByName()return self.burst end
    local b={theCourier=c,at=pos(-221,109),alive=true,level=3,currBuyingBasicItemList={},
        GetLevel=function(self)return self.level end,GetLocation=function(self)return self.at end,
        IsAlive=function(self)return self.alive end,GetTeam=function()return 2 end,
        GetPlayerID=function()return 0 end,GetCourierValue=function()return 310 end,
        GetStashValue=function()return 0 end,GetAssignedLane=function()return 3 end,
        GetActiveMode=function()return 0 end,DistanceFromFountain=function()return 9000 end,
        GetItemInSlot=function()return nil end}
    function b:HasModifier(name)return name=='modifier_teleporting' and self.teleport or false end
    function b:ActionImmediate_Courier(_,action)
        self.actionAccepted=self.actionAccepted~=false
        f.orders[#f.orders+1]=action; return self.actionAccepted
    end
    f.bot,f.courier=b,c
    local J={Customize={TestCourierInflightSafety=o.flag~=false,TraceEngineDispatch=o.trace==true,
            TraceCourierRoute=false},Item={},GetLocationToLocationDistance=distance,
        IsValidHero=function(e)return e~=nil end,IsValid=function(e)return e~=nil end,
        IsSuspiciousIllusion=function()return false end,IsMeepoClone=function()return false end,
        GetAlliesNearLoc=function()return {b} end,SetReportMotive=function()end,
        GetTeamFountain=function()return pos(-7000,-6000) end,
        GetSafeLaneSupplyTower=function()return f.safeTower end,
        GetHeroesTargetingUnit=function()return f.recipientTargeted and {1} or {} end,
        IsInRange=function()return f.underTower~=false end,
        GetLastSeenEnemiesNearLoc=function()return {} end}
    function J.GetHP(unit)return unit.hp/8 end
    function J.GetEnemiesNearLoc(at,radius)
        f.fullScans=f.fullScans+1
        local found={}; for _,e in ipairs(f.enemies) do
            if e.visible and distance(e.at,at)<=radius then found[#found+1]=e end
        end
        return found
    end
    J.Item.GetEmptyInventoryAmount=function()return f.fullInventory and 0 or 2 end
    J.Item.GetEmptyNonBackpackInventoryAmount=function()return 2 end
    local X={IsInvFull=function()return false end,GetNumStashItem=function()return f.stashCount or 0 end,
        IsEnemyHeroAroundSecretShop=function()return false end}
    local env={J=J,X=X,bot=b,DotaTime=function()return f.now end,GetScriptDirectory=function()return 'bots' end,
        COURIER_STATE_DEAD=0,COURIER_STATE_AT_BASE=1,COURIER_STATE_IDLE=2,
        COURIER_STATE_DELIVERING_ITEMS=3,COURIER_STATE_RETURNING_TO_BASE=4,COURIER_STATE_MOVING=5,
        COURIER_ACTION_RETURN_STASH_ITEMS=10,COURIER_ACTION_TRANSFER_ITEMS=11,
        COURIER_ACTION_TAKE_STASH_ITEMS=12,COURIER_ACTION_BURST=13,COURIER_ACTION_SECRET_SHOP=14,
        UNIT_LIST_ENEMY_HEROES=1,UNIT_LIST_ENEMY_CREEPS=2,BOT_MODE_SECRET_SHOP=20,
        GAMEMODE_TURBO=23,LANE_TOP=1,LANE_BOT=3,
        GetGameMode=function()return 0 end,GetCourierState=function()return f.state end,
        GetOpposingTeam=function()return 3 end,
        GetTeamPlayers=function(team)return team==3 and {5} or {0,1} end,
        IsHeroAlive=function()return true end,
        GetHeroLastSeenInfo=function(id)return f.seen[id] or {} end,
        GetTeamMember=function(slot)return f.members[slot] end,
        GetUnitList=function(kind)
            if kind==1 then
                f.enemyScans=f.enemyScans+1
                if f.missingEnemyList then return nil end
                return f.enemies
            end
            return f.creeps
        end,
        GetTower=function(_,i)return f.towers[i] end,
        GetUnitToLocationDistance=function(unit,point)return distance(unit:GetLocation(),point) end,
        GetUnitToUnitDistance=function(a,b)return distance(a:GetLocation(),b:GetLocation()) end}
    setmetatable(env,{__index=_G})
    local probe={Emit=function(_,_,...) f.emits[#f.emits+1]={...} end}
    env.require=function(path)
        if path:find('jmz_func',1,true) then return J end
        if path:find('engine_probe',1,true) then return probe end
        if path:find('lane_supply',1,true) then return f.supply end
        error('unexpected require '..path)
    end
    setfenv(assert(loadstring(part(mathCode,'function J.IsPointWithinFiniteSegment(',
        'function J.GetTowerCoveredLaneCreeps('))),env)()
    f.supply=setfenv(assert(loadstring(supplyCode)),env)()
    setfenv(assert(loadstring(part(genericCode,'function X.IsCourierTargetedByUnit(',
        'function X.IsInvFull('))),env)()
    f.run=setfenv(assert(loadstring(part(genericCode,'local nCourierLastActionTime = -90',
        'function X.GetBotCourier(')..'\nreturn CourierUsageComplement')),env)()
    f.J,f.env=J,env
    function f:enemy(at,visible)
        local e={at=at,visible=visible~=false}
        function e:CanBeSeen()return self.visible end
        function e:GetLocation()check(self.visible,'never read hidden enemy location');return self.at end
        function e:GetAttackRange()check(self.visible,'never read hidden enemy range');return 550 end
        function e:GetCurrentMovementSpeed()check(self.visible,'never read hidden enemy speed');return 300 end
        function e:HasModifier()check(self.visible,'never read hidden enemy modifiers');return false end
        function e:GetPlayerID()return 5 end
        self.enemies[#self.enemies+1]=e; return e
    end
    function f:urgent()
        self.safeTower={}; self.bot.ohaLaneSupply={item='item_flask',deadline=200,waitUntil=200}
    end
    return f
end

local f=fixture();f:enemy(pos(726,631));f.run()
check(#f.orders==0,'R186 remote recipient contact must not recall an already delivering courier on a clear actual short leg')
check(f.enemyScans==1 and f.fullScans==0 and f.projectReads==1,'one actual short review, no second full-route or exposure scan')
check(f.bot.ohaCourierInflightReview.allow==true,'actual review receipt is observational, not a new transfer')

-- Frozen-old run intentionally fails at the real consumer assertion above.
f=fixture({flag=false});f:enemy(pos(726,631));f.run()
check(#f.orders==1 and f.orders[1]==10,'off restores the original full-route recall')
check(f.projectReads==0 and f.enemyScans==0 and f.fullScans==1,'off preserves the original near-base getter path')
check(select('#',f.supply.CanDeliverCourier(f.bot,f.courier,false))==1,'legacy public full-leg API remains single boolean')
f=fixture();f:enemy(pos(-6500,-5550));f.run()
check(#f.orders==1 and f.orders[1]==10,'actual visible short-leg contact recalls')
check(f.bot.ohaCourierInflightReview.source=='visible','real visible source is retained')
f=fixture();f.seen[5]={{time_since_seen=1,location=pos(-6500,-5550)}};f.run()
check(f.orders[1]==10 and f.bot.ohaCourierInflightReview.source=='last-seen','recent actual short contact recalls')
f=fixture();f.seen[5]={{time_since_seen=6,location=pos(-6500,-5550)}};f.run()
check(#f.orders==0,'expired last-seen contact is a normal continuation')
f=fixture();f:enemy(pos(-6500,-5550),false);f.run()
check(#f.orders==0 and f.enemyScans==1,'hidden enemy state is not read')
f=fixture();f.missingEnemyList=true;f.run()
check(f.orders[1]==10 and not f.bot.ohaCourierInflightReview.allow
    and f.fullScans==0,'missing observable list is unknown, never a hidden-reading legacy fallback')
f=fixture();f.members[2]={ohaCourierLoss={time=80,location=pos(-6500,-5550)}};f.run()
check(f.orders[1]==10 and f.bot.ohaCourierInflightReview.source=='courier-loss','same team loss memory protects actual short leg')
f=fixture();f.members[2]={ohaCourierLoss={time=80,location=pos(0,100)}};f.run()
check(#f.orders==0,'far future loss corridor does not recall a clear already launched short leg')
f=fixture();f.bot.ohaCourierLoss={time=-20,location=pos(-6500,-5550)};f.run()
check(#f.orders==0,'expired courier loss is preserved as a normal counterexample')
for _,bad in ipairs({'missing','error','nan'}) do
    f=fixture()
    if bad=='missing' then f.courier.project=nil
    elseif bad=='error' then f.courier.projectError=true
    else f.courier.project=pos(0/0,0) end
    f.run()
    check(f.orders[1]==10 and not f.bot.ohaCourierInflightReview.allow,'unknown actual projection recalls: '..bad)
    check(f.enemyScans==0 and f.fullScans==0,'invalid short geometry performs no risk scan')
end
f=fixture();f.courier.base=1500;f.courier.hp=6;f.courier.burst={IsFullyCastable=function()return true end};f.run()
check(f.orders[1]==10 and f.orders[2]==13,'original already-damaged escape and burst remain')
f=fixture();f.courier.base=599;f.courier.hp=6;f.run()
check(#f.orders==0,'original near-base targeted/health evaluation boundary is retained')
f=fixture();f.courier.base=1500
f.towers[0]={CanBeSeen=function()return true end,GetAttackTarget=function()return f.courier end}
f.run();check(f.orders[1]==10,'actual tower targeting still recalls on original exposure path')
f=fixture();f.courier.base=1500
f.creeps[1]={GetLocation=function()return f.courier.at end,GetAttackTarget=function()return f.courier end,
    GetUnitName=function()return 'enemy_creep' end}
f.run();check(f.orders[1]==10,'actual creep targeting still recalls')
for _,kind in ipairs({'dead','tp'}) do
    f=fixture();if kind=='dead' then f.bot.alive=false else f.bot.teleport=true end
    f.run();check(f.orders[1]==10,'recipient veto remains: '..kind)
    f.now=f.now+.5;f.run();check(#f.orders==1,'original recall cooldown prevents a duplicate RETURN')
end
f=fixture();f.run();f.bot.SShopUser=true;f.run()
check(f.orders[1]==10 and not f.bot.SShopUser,'original special shop task return remains')
f=fixture({state=1});f:enemy(pos(726,631));f.stashCount=1;f.run()
check(#f.orders==0 and f.fullScans==1 and f.projectReads==0,'initial stash dispatch keeps the original full-leg veto')
f=fixture({state=4})
check(f.supply.ReviewCourierInflight(f.bot,f.courier,f.state,f.now)==nil
    and f.projectReads==0 and f.enemyScans==0,'non-delivering review is a zero-read no-op')
f=fixture({flag=false})
check(f.supply.ReviewCourierInflight(f.bot,f.courier,3,f.now)==nil
    and f.projectReads==0 and f.enemyScans==0,'off review is a zero-read no-op')

f=fixture();f:urgent();f:enemy(pos(726,631));f.run()
check(#f.orders==0 and f.fullScans==1 and f.enemyScans==1,'urgent aboard-delivering reuses short review, keeping only recipient exposure query')
check(f.bot.ohaLaneSupply.waitUntil==200,'continuation does not replace or extend urgent deadline')
f=fixture({flag=false});f:urgent();f:enemy(pos(726,631));f.run()
check(f.orders[1]==10,'urgent off retains old full-route recall')
for _,kind in ipairs({'no-tower','inventory','recipient'}) do
    f=fixture();f:urgent()
    if kind=='no-tower' then f.safeTower=nil
    elseif kind=='inventory' then f.fullInventory=true
    else f:enemy(pos(0,109));f.recipientTargeted=true end
    f.run();check(f.orders[1]==10,'urgent non-route requirement remains: '..kind)
end
f=fixture();f:urgent();f.bot.ohaLaneSupply.deadline=87;f.run()
check(#f.orders==0,'expired urgent deadline keeps its original nil result, without inventing a recall')
f=fixture();f:urgent();f.bot.ohaCourierUnsafeUntil=100;f.run()
check(f.orders[1]==10,'urgent original unsafe-until requirement is retained')
f=fixture();f:urgent();f.courier.FindItemSlot=function()return -1 end;f:enemy(pos(726,631));f.run()
check(#f.orders==0 and f.fullScans==0,'item still in stash does not redirect an already delivering courier')
f=fixture();f:urgent()
local delivery=setfenv(assert(loadstring(part(supplyCode,'local function isNearCourierLeg(',
    'local function fountainTime(')..'\nreturn deliveryTime')),setmetatable({Supply=f.supply,Item=f.J.Item},{__index=f.env}))()
-- An unchanged planning estimate has no shared actual-consumer review and must
-- still evaluate the complete cargo route, even if the current engine state is delivering.
f:enemy(pos(726,631))
local eta,why=delivery(f.bot,f.courier,true,f.safeTower)
check(eta==nil and why=='delivery-route' and f.fullScans==1,'planning without a consumer review retains its full-leg gate')
f=fixture();f:urgent()
local action,handling=f.supply.CourierAction(f.bot,f.courier,3,{allow=true})
check(action==10 and handling==true,'urgent inflight must not accept a foreign or missing review certificate')
f=fixture();f:urgent()
local review=f.supply.ReviewCourierInflight(f.bot,f.courier,3,f.now)
f.now=f.now+.01
action,handling=f.supply.CourierAction(f.bot,f.courier,3,review)
check(action==10 and handling==true,'urgent cannot reuse a previous-time inflight review')
f=fixture({trace=true});f.J.Customize.TraceCourierRoute=true;f.run()
local reviews=0
for _,e in ipairs(f.emits) do if e[1]=='courier-inflight-review' then reviews=reviews+1 end end
check(reviews==1 and f.projectReads==1,'inflight diagnostics consume the existing review, not another projection')
print('PASS: courier inflight safety '..count..' checks')
