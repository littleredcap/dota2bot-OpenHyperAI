-- Real adapter + real cancellation consumers. Doubles describe API boundaries,
-- never navigation/animation or replay success.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a');f:close();return(s:gsub('\r\n','\n'))
end
local function cut(path,a,b)
    local s=read(path);local i=assert(s:find(a,1,true),a);local j=assert(s:find(b,i+#a,true),b)
    return s:sub(i,j-1)
end
local checks=0
local function check(v,msg)checks=checks+1;assert(v,msg)end
local function fixture()
    local s={calls={},now=40,mode=1,queue=0}
    local bot={};s.bot=bot
    for _,key in ipairs({'IsInvulnerable','IsCastingAbility','IsUsingAbility','IsChanneling','IsStunned','IsNightmared','IsSilenced','IsHexed','IsIllusion','HasModifier'})do
        bot[key]=function()return s[key]==true end
    end
    bot.IsAlive=function()return true end;bot.IsHero=function()return true end
    bot.GetActiveMode=function()return s.mode end
    bot.GetUnitName=function()return 'npc_dota_hero_shadow_shaman' end
    bot.NumQueuedActions=function()return s.queue end
    bot.GetPlayerID=function()return 1 end
    bot.GetTarget=function()return s.target end;bot.SetTarget=function(_,v)s.target=v end
    bot.GetNearbyHeroes=function()return {}end;bot.GetNearbyTowers=function()return {}end
    for _,method in ipairs({'Action_MoveToLocation','Action_AttackMove','Action_UseAbilityOnTree','Action_ClearActions','ActionQueue_UseAbility','ActionPush_UseAbility'})do
        local name=method
        bot[name]=function(_,...)s.calls[#s.calls+1]={name,...};return nil,'kept',nil end
    end
    local e={bot=bot,J={},DotaTime=function()return s.now end,GetBot=function()return bot end}
    setmetatable(e,{__index=_G});s.env=e
    e.require=require
    assert(loadfile('tests/helpers/lane_move_owner.lua'))()(e)
    s.owner=e.require('bots/FunLib/action_owner');s.owner.Install(bot)
    e.jmz=e.J;e.J.IsValid=function(x)return x~=nil end
    -- Original guards, not an always-allow policy replacement.
    setfenv(assert(loadstring(cut('bots/FunLib/jmz_func.lua','function J.HasQueuedAction(','-- Lane movement ownership:'))),e)()
    function s:move(source)return self.owner.Issue(bot,source,'Action_MoveToLocation',{x=100,y=0})end
    return s
end

do
    local s=fixture();local a=s:move('old');local b=s:move('new')
    check(not s.owner.Cancel(s.bot,a) and #s.calls==2,'old token cannot cancel newer same-type move')
    check(s.owner.Cancel(s.bot,b) and s.calls[3][1]=='Action_ClearActions','owner cancels own move')
    check(not s.owner.Cancel(s.bot,b),'same cancellation cannot repeat')
end
for _,method in ipairs({'Action_MoveToLocation','Action_AttackMove','Action_UseAbilityOnTree','ActionQueue_UseAbility','ActionPush_UseAbility'})do
    local s=fixture();local a=s:move('old');s.bot[method](s.bot,{})
    check(not s.owner.Cancel(s.bot,a) and #s.calls==2,'unmigrated '..method..' invalidates old cancellation rights')
end
for _,protection in ipairs({'IsUsingAbility','IsCastingAbility','IsChanneling','HasModifier','queue','mode'})do
    local s=fixture();local receipt=s:move('owner')
    if protection=='queue'then s.queue=1 elseif protection=='mode'then s.mode=4 else s[protection]=true end
    check(not s.owner.Cancel(s.bot,receipt) and #s.calls==1,'retain '..protection..' protection')
end
do
    local s=fixture();local api=s.bot.Action_MoveToLocation;s.owner.Install(s.bot)
    check(s.bot.Action_MoveToLocation==api,'observer installation is idempotent')
    local n=select('#',s.bot:Action_MoveToLocation({}))
    check(n==3,'original nil-bearing return arity preserved')
    local current=s.owner.Current(s.bot)
    local original=s.bot.Action_MoveToLocation
    s.bot.Action_MoveToLocation=function()error('original-api-error')end
    local ok,err=pcall(s.move,s,'failure')
    check(not ok and tostring(err):find('original%-api%-error') and s.owner.Current(s.bot)==current,'API error preserves prior receipt and original exception')
    s.bot.Action_MoveToLocation=original
    local other={};check(not s.owner.Owns(other,current),'receipt is actor-local')
end
do
    local owner=assert(loadfile('bots/FunLib/action_owner.lua'))()
    local calls=0
    local api={Action_UseAbility=function()calls=calls+1 end,ActionPush_UseAbility=function()calls=calls+1 end,
        ActionImmediate_Chat=function()return 'chat' end}
    local immediate=api.ActionImmediate_Chat
    local e=setmetatable({CDOTA_Bot_Script=api,GetScriptDirectory=function()return 'bots'end,
        require=function()return owner end,print=function()end},{__index=_G})
    setfenv(assert(loadstring(cut('bots/FunLib/aba_global_overrides.lua',
        '-- Observe below the existing validation wrappers:', '-- local originalAction_AttackUnit'))),e)()
    local actor=setmetatable({},{__index=api})
    local hidden={IsHidden=function()return true end}
    local valid={IsHidden=function()return false end}
    check(owner.Issue(actor,'invalid','Action_UseAbility',hidden)==nil and calls==0 and not owner.Current(actor),
        'real hidden-ability wrapper rejection acquires no identity')
    local receipt=owner.Issue(actor,'valid','Action_UseAbility',valid)
    check(receipt and calls==1,'real wrapper calls original API exactly once')
    check(api.ActionImmediate_Chat==immediate and actor:ActionImmediate_Chat()=='chat' and owner.Current(actor)==receipt,
        'Immediate chat/economy interface does not participate in action ownership')
end

do
    local s=fixture();local e=s.env;local target={};local point={x=-185,y=0}
    e.BOT_ACTION_TYPE_ATTACK=2
    s.action=1
    s.bot.IsRooted=function()return s.rooted==true end
    s.bot.GetAttackTarget=function()return target end
    s.bot.GetCurrentActionType=function()return s.action end
    e.J.ShouldHoldFightApproach=function()return true end
    e.J.IsAttacking=function()return false end
    e.J.GetLocationToLocationDistance=function(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)end
    e.IsLocalFightStep=function()return true end
    e.FindFightApproachHoldPoint=function()return point,{}end
    setfenv(assert(loadstring(cut('bots/FunLib/jmz_func.lua','function J.TryHoldFightApproach(','local function TraceNativeChase('))),e)()
    e.J.TryHoldFightApproach(s.bot,target)
    check(#s.calls==1 and s.bot.ohaFightApproachOrder==s.owner.Current(s.bot),'fresh fight approach owns its actual submission')
    e.J.TryHoldFightApproach(s.bot,target)
    check(#s.calls==1,'unchanged owned fight approach is not resubmitted')
    s:move('another-task')
    e.J.TryHoldFightApproach(s.bot,target)
    check(#s.calls==3 and s.calls[3][1]=='Action_MoveToLocation','covered old approach cache cannot pretend its move is still current')
    point=nil
    e.J.TryHoldFightApproach(s.bot,target)
    check(#s.calls==3,'no hold point plus stale attack target cannot clear current Move')
    s.rooted=true
    e.J.TryHoldFightApproach(s.bot,target)
    check(#s.calls==3,'rooted stale attack target cannot clear current Move')
    s.action=2
    e.J.TryHoldFightApproach(s.bot,target)
    check(#s.calls==4 and s.calls[4][1]=='Action_ClearActions','fresh rooted veto still stops actual attack chase')
    s.rooted=false
    e.J.TryHoldFightApproach(s.bot,target)
    check(#s.calls==5 and s.calls[5][1]=='Action_ClearActions','fresh missing-route veto still stops actual attack chase')
end

local cases={
 {'farm','bots/mode_farm_generic.lua','local function CancelFarmOrder()','local function MoveToFarm(',
  'local issuedFarmOrder=old','return CancelFarmOrder'},
 {'push','bots/FunLib/aba_push.lua','function ____exports.CancelPushOrder(','local function RunOuterTowerPlan(',
  'local ____exports={};bot._ohaIssuedPushOrder=true;bot._ohaPushAction=old','return function() ____exports.CancelPushOrder(bot,1) end'},
 {'bounty','bots/mode_rune_generic.lua','local function CancelBountyMove(','-- A live rune is not evidence',
  'local issuedBountySpot=3;local bountyOrder=old;local bountyPickupState={[3]={}};local BountyPickup={Suspend=function()end}','return CancelBountyMove'},
 {'river','bots/mode_rune_generic.lua','local function CancelRiverMove()','local function CancelWisdomMove()',
  'local issuedRiverMove=true;local riverOrder=old','return CancelRiverMove'},
 {'wisdom','bots/mode_rune_generic.lua','local function CancelWisdomMove()','--------------------------------------------------------------------',
  'bot.ohaWisdomMoveUntil=42;local wisdomOrder=old','return CancelWisdomMove'},
 {'rescue','bots/mode_team_roam_generic.lua','local function CancelRescueOrder()','local function CapForLanePush(',
  'local issuedRescueTarget={};local rescueOrder=old','return CancelRescueOrder'},
 {'combat','bots/FunLib/override_generic/mode_attack_generic.lua','local function CancelCombatOrder()','BotsInit =',
  'local issuedCombatOrder=true;local combatOrder=old;local botTarget={unit={}}','return CancelCombatOrder'},
 {'defend','bots/FunLib/aba_defend.lua','function ____exports.OnEnd(','return ____exports',
  'local ____exports={};bot.ohaIssuedOuterHold=1;bot._ohaDefendAction=old','return function() ____exports.OnEnd(bot,1) end'},
 {'drag','bots/FunLib/jmz_func.lua','function J.RunSideLaneCreepDrag(','function J.GetLaningDenyTarget(',
  'bot.ohaCreepDrag={};bot.ohaCreepDragExpires=39;bot.ohaCreepDragOrder=old','return function() J.RunSideLaneCreepDrag(bot,{},nil,true) end'},
 {'last-hit','bots/FunLib/jmz_func.lua','function J.HoldLaningAttack(','local function GetLaneAttackers(',
  'bot.ohaLaningAttackOrder=old','return function() J.HoldLaningAttack(bot,{}) end'},
 {'tormentor','bots/mode_side_shop_generic.lua','function OnEnd()','function Think()',
  'local tormentorOrder=old;bot.GetAttackTarget=function()return {}end;J.IsTormentor=function()return true end','return OnEnd'}
}
for _,case in ipairs(cases)do
 for _,replace in ipairs({false,true})do
    local s=fixture();s.env.old=s:move('old-task')
    local code=case[5]..'\n'..cut(case[2],case[3],case[4])..'\n'..case[6]
    local cancel=setfenv(assert(loadstring(code,case[1])),s.env)()
    if replace then s:move('new-task')end
    cancel()
    check(#s.calls==2,case[1]..' submits no extra action when stale; own cancel still works')
    check(s.calls[2][1]==(replace and 'Action_MoveToLocation' or 'Action_ClearActions'),case[1]..' exact old/new cancellation boundary')
 end
end

do
    local s=fixture();local e=s.env;local asked={}
    e.____exports={GetCachedVars=function()end,SetCachedVars=function()end}
    e.BotActionType={None=0};e.__TS__ArrayIncludes=function()return false end;e.meaningfulActivities={}
    s.bot.GetAnimActivity=function()return 0 end
    setfenv(assert(loadstring(cut('bots/FunLib/utils.lua','function ____exports.NumActionTypeInQueue(','local humanCountCache ='))),e)()
    setfenv(assert(loadstring(cut('bots/FunLib/utils.lua','function ____exports.IsBotThinkingMeaningfulAction(','return ____exports'))),e)()
    for n=0,3 do
        s.queue=n;asked={}
        s.bot.GetQueuedActionType=function(_,i)check(i>=0 and i<n,'never read invalid queue index');asked[#asked+1]=i;return 7 end
        check(e.____exports.NumActionTypeInQueue(s.bot,7)==n,'count all real queue entries')
        check(e.____exports.IsBotThinkingMeaningfulAction(s.bot,0,'contract')==(n>0),'empty versus meaningful queue')
    end
end
do
    local s=fixture();local e=s.env;e.Customize={ThinkLess=0}
    e.BOT_MODE_DESIRE_NONE=0;e.BOT_MODE_DESIRE_ABSOLUTE=1
    e.ShouldMoveOutsideFountain=true;e.ShouldMoveOutsideFountainCheckTime=39;e.MoveOutsideFountainDistance=500
    e.tangoSlot=0;e.ConsiderUseTango=function()return 1,42 end
    e.J.GetChronosphereAvoidanceLocation=function()end;e.J.GetShrapnelEscapeLocation=function()end
    e.J.GetProperTarget=function()end;e.J.Utils={GetItemFromFullInventory=function()end,IsBotThinkingMeaningfulAction=function()return false end}
    s.bot.GetItemInSlot=function()return {}end
    setfenv(assert(loadstring(cut('bots/mode_roam_generic.lua','function GetDesireHelper()','local function GetGankControlReach()'))),e)()
    check(e.GetDesireHelper()==1,'real selection picks Tango')
    e.Think()
    check(#s.calls==1 and s.calls[1][1]=='Action_UseAbilityOnTree','real Think runs only selected handler despite stale general flag')
    e.ConsiderUseTango=function()return 0 end
    e.Clamp=function(value,low,high)return math.max(low,math.min(high,value))end
    e.TinkerWaitInBaseAndHeal=function()return false end
    e.ConsiderHeroMoveOutsideFountain=function()return false end
    e.ConsiderHeroSpecificRoaming={}
    e.ConsiderGeneralRoamingInConditions=function()e.ShouldBotsSpreadOut=true;return .7 end
    e.J.Utils.SmartSpreadOut=function(actor)actor:Action_MoveToLocation({})end
    check(e.GetDesireHelper()==.7,'next decision can select general roaming')
    e.Think()
    check(#s.calls==2 and s.calls[2][1]=='Action_MoveToLocation','general handler remains active after the selected individual task ends')
end
do
    local env={DotaTime=function()return 17.5 end};env._G=env;setmetatable(env,{__index=_G})
    local owner=setfenv(assert(loadfile('bots/FunLib/action_owner.lua')),env)()
    local calls=0;local bot={Action_MoveToLocation=function()calls=calls+1;return nil,'same',nil end}
    local point={x=100,y=0}
    owner.Install(bot);local a,b,c=bot:Action_MoveToLocation(point)
    check(owner.Current(bot).luaCallClock==17.5 and calls==1 and a==nil and b=='same' and c==nil,
        'Lua submission time does not alter execution count or API returns')
    check(owner.Current(bot).luaArg1==point and owner.Current(bot).luaArg2==nil,
        'diagnostics retain original arguments without substituting or replaying them')
    local first=owner.Current(bot);env.DotaTime=function()error('clock unavailable')end
    bot:Action_MoveToLocation({})
    check(owner.Current(bot)~=first and owner.Current(bot).luaCallClock==nil and calls==2,
        'unavailable diagnostic time neither retains an old time nor prevents the call')
    env.DotaTime=function()return 0/0 end;bot:Action_MoveToLocation({})
    check(owner.Current(bot).luaCallClock==nil and calls==3,'invalid diagnostic time remains unknown')
    bot.ohaActionPolicy=function()return false end;first=owner.Current(bot);bot:Action_MoveToLocation({})
    check(owner.Current(bot)==first and calls==3,'rejected calls acquire neither a new receipt nor a submission timestamp')
end
print('PASS action execution contract '..checks..' assertions')
