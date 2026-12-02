-- HISTORICAL BASELINE ONLY: f953c97ead8754b1db70be5272d68a2d5bad2656.
-- Run from a checkout of that revision, with this evidence file copied in.
-- It expects the old defects and is not a current CI regression.
-- Fixed behavior: tests/test_action_execution_contract.lua.
-- Offline audit only: executes source-extracted production functions against
-- explicit API boundary doubles. It does not emulate or prove engine behavior.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a');f:close();return(s:gsub('\r\n','\n'))
end
local function cut(path,a,b)
    local s=read(path);local i=assert(s:find(a,1,true),a);local j=assert(s:find(b,i+#a,true),b)
    return s:sub(i,j-1)
end
local count=0
local function check(v,msg)count=count+1;assert(v,msg)end
local owner=assert(loadfile('bots/FunLib/lane_move_owner.lua'))()
local function fixture()
    local s={calls={},now=40}
    local bot={}
    s.bot=bot
    for _,key in ipairs({'IsInvulnerable','IsCastingAbility','IsUsingAbility','IsChanneling','IsStunned','IsNightmared','IsSilenced','IsHexed','IsIllusion','HasModifier'})do
        bot[key]=function()return false end
    end
    bot.IsAlive=function()return true end;bot.IsHero=function()return true end
    bot.GetUnitName=function()return 'npc_dota_hero_shadow_shaman' end
    bot.NumQueuedActions=function()return 0 end
    bot.GetPlayerID=function()return 1 end
    bot.GetNearbyHeroes=function()return {} end;bot.GetNearbyTowers=function()return {} end
    bot.GetTarget=function()return s.target end;bot.SetTarget=function(_,v)s.target=v end
    bot.Action_MoveToLocation=function(_,p)s.calls[#s.calls+1]={'move',p}end
    bot.Action_AttackMove=function(_,p)s.calls[#s.calls+1]={'attackmove',p}end
    bot.Action_UseAbilityOnTree=function(_,a,t)s.calls[#s.calls+1]={'cast-tree',a,t}end
    bot.Action_ClearActions=function(_,stop)s.calls[#s.calls+1]={'clear',stop}end
    local env={bot=bot,J={},jmz={},DotaTime=function()return s.now end,GetBot=function()return bot end}
    setmetatable(env,{__index=_G});s.env=env
    assert(setfenv(assert(loadstring(cut('bots/FunLib/jmz_func.lua','function J.HasQueuedAction(','local TempMovableModifierNames ='))),env))()
    env.jmz=env.J
    env.J.IsValid=function(x)return x~=nil end
    function s:newMove()
        self.identity=owner.Submit(bot,{x=100,y=0},'new-ability-approach',self.now)
    end
    return s
end
local function stale(name,path,a,b,prefix,suffix,prepare)
    local s=fixture();s:newMove();if prepare then prepare(s)end
    local source=(prefix or '')..'\n'..cut(path,a,b)..'\n'..suffix
    local fn=assert(setfenv(assert(loadstring(source,name)),s.env))()
    fn()
    check(s.calls[2] and s.calls[2][1]=='clear',name..' must reach actual ClearActions')
    check(owner.Owns(s.bot,s.identity),name..' clears a later move without retiring its identity')
    print('COUNTEREXAMPLE '..name..' later-move -> clear; metadata still owns later identity')
end
stale('farm-stale-flag','bots/mode_farm_generic.lua','local function CancelFarmOrder()','local function MoveToFarm(',
    'local issuedFarmOrder=true','return CancelFarmOrder')
stale('push-stale-flag','bots/FunLib/aba_push.lua','function ____exports.CancelPushOrder(','local function RunOuterTowerPlan(',
    'local ____exports={}','return function() ____exports.CancelPushOrder(bot,1) end',function(s)s.bot._ohaIssuedPushOrder=true end)
stale('bounty-stale-spot','bots/mode_rune_generic.lua','local function CancelBountyMove(','-- A live rune is not evidence',
    'local issuedBountySpot=3;local bountyPickupState={[3]={}};local BountyPickup={Suspend=function()end}',
    'return CancelBountyMove')
stale('river-stale-flag','bots/mode_rune_generic.lua','local function CancelRiverMove()','local function CancelWisdomMove()',
    'local issuedRiverMove=true','return CancelRiverMove')
stale('wisdom-stale-timer','bots/mode_rune_generic.lua','local function CancelWisdomMove()','--------------------------------------------------------------------',
    '', 'return CancelWisdomMove',function(s)s.bot.ohaWisdomMoveUntil=s.now+2 end)
stale('rescue-stale-target','bots/mode_team_roam_generic.lua','local function CancelRescueOrder()','local function CapForLanePush(',
    'local issuedRescueTarget={}','return CancelRescueOrder')
stale('combat-stale-flag','bots/FunLib/override_generic/mode_attack_generic.lua','local function CancelCombatOrder()','BotsInit =',
    'local issuedCombatOrder=true;local botTarget={unit={}}','return CancelCombatOrder')
stale('defend-stale-lane','bots/FunLib/aba_defend.lua','function ____exports.OnEnd(','return ____exports',
    'local ____exports={}','return function() ____exports.OnEnd(bot,1) end',function(s)s.bot.ohaIssuedOuterHold=1 end)
stale('creep-drag-expired','bots/FunLib/jmz_func.lua','function J.RunSideLaneCreepDrag(','function J.GetLaningDenyTarget(',
    '', 'return function() J.RunSideLaneCreepDrag(bot,{},nil,true) end',function(s)
        s.bot.ohaCreepDrag={x=200,y=0};s.bot.ohaCreepDragExpires=s.now-1
    end)
stale('hold-laning-attack','bots/FunLib/jmz_func.lua','function J.HoldLaningAttack(','local function GetLaneAttackers(',
    '', 'return function() J.HoldLaningAttack(bot,{}) end')
do
    local s=fixture();s:newMove();s.bot:Action_MoveToLocation({x=500,y=0})
    check(owner.Cancel(s.bot,s.identity),'unmigrated direct move leaves old identity cancellable')
    check(s.calls[3][1]=='clear','old identity clears unmigrated newer move')
    print('COUNTEREXAMPLE direct-move bypasses migrated identity')
end
-- One zero-based queued action; vary ONLY the undocumented invalid-index behavior.
local meaningful=cut('bots/FunLib/utils.lua','function ____exports.IsBotThinkingMeaningfulAction(','return ____exports')
for _,invalid in ipairs({'error','nil','none'})do
    local s=fixture();local asked={};s.bot.NumQueuedActions=function()return 1 end
    s.bot.GetAnimActivity=function()return 0 end
    s.bot.GetQueuedActionType=function(_,i)
        asked[#asked+1]=i
        if i==0 then return 7 end
        if invalid=='error'then error('index outside [0,N)')end
        if invalid=='none'then return 0 end
    end
    s.env.__TS__ArrayIncludes=function()return false end
    s.env.meaningfulActivities={};s.env.BotActionType={None=0}
    s.env.____exports={GetCachedVars=function()return nil end,SetCachedVars=function()end}
    setfenv(assert(loadstring(meaningful)),s.env)()
    local ok,value=pcall(s.env.____exports.IsBotThinkingMeaningfulAction,s.bot,0,'audit')
    check(asked[1]==1,'production function reads index1 when only index0 exists')
    check(invalid=='error' and not ok or invalid=='nil' and ok and value==true or invalid=='none' and ok and value==false,
        'record actual branch rather than asserting unknown engine invalid-index behavior')
    print('COUNTEREXAMPLE queue-index invalid='..invalid..' ok='..tostring(ok)..' result='..(ok and tostring(value) or 'error'))
end
do
    local s=fixture();local asked={};s.bot.NumQueuedActions=function()return 1 end
    s.bot.GetQueuedActionType=function(_,i)asked[#asked+1]=i;return i==0 and 7 or 0 end
    s.env.____exports={}
    setfenv(assert(loadstring(cut('bots/FunLib/utils.lua','function ____exports.NumActionTypeInQueue(','local humanCountCache ='))),s.env)()
    check(s.env.____exports.NumActionTypeInQueue(s.bot,7)==0 and asked[1]==1,'second shared queue loop also misses first real action')
    s.env.J.Utils=s.env.____exports;s.env.J.GetHP=function()return .8 end
    s.env.GetTargetEnemy=function()return {}end;s.env.BOT_ACTION_TYPE_ATTACK=4
    setfenv(assert(loadstring(cut('bots/mode_roam_generic.lua','function GeneralReactToStackedDebuff(','function MoveAwayFromTarget('))),s.env)()
    local ok,err=pcall(s.env.GeneralReactToStackedDebuff,'fixture-enemy')
    check(not ok and tostring(err):find('number'),'dormant caller passes action enum as the bot argument')
    s.env.J.Utils.NumActionTypeInQueue=function()return 0 end
    ok,err=pcall(s.env.GeneralReactToStackedDebuff,'fixture-enemy')
    check(not ok,'after parameter error, not count <= 2 still compares boolean with number')
    print('COUNTEREXAMPLE dormant queue-count caller: missing bot then boolean/numeric comparison; no active repo caller')
end
do
    local s=fixture();local other={};local enemy={}
    s.env.J.GetFightHardControlRemaining=function()return 0 end
    s.env.J.IsValidHero=function()return true end
    setfenv(assert(loadstring(cut('bots/FunLib/jmz_func.lua','function J.GetFightDisableDelay(','-- Follow-up for a proactive single-target opening'))),s.env)()
    s.env.J.NoteFightDisable(s.bot,enemy,.4)
    check(s.env.J.GetFightDisableDelay(other,enemy)>1,'precast reservation delays a teammate without any actual cast')
    s.now=40.63
    check(s.env.J.GetFightDisableDelay(other,enemy)==0,'phantom reservation is bounded, not an indefinite freeze')
    print('RISK precast control reservation survives cancelled/no cast until expiry; bounded to delay+0.22')
end
do
    local s=fixture();local e=s.env;e.Customize={ThinkLess=0};e.TPScroll=nil
    e.BOT_MODE_DESIRE_NONE=0;e.BOT_MODE_DESIRE_ABSOLUTE=1
    e.ShouldMoveOutsideFountain=true -- retained from the previous decision
    e.ShouldMoveOutsideFountainCheckTime=39;e.MoveOutsideFountainDistance=500
    e.tangoSlot=0;e.ConsiderUseTango=function()return 1,42 end
    e.J.GetChronosphereAvoidanceLocation=function()return nil end
    e.J.GetShrapnelEscapeLocation=function()return nil end
    e.J.GetProperTarget=function()return nil end
    e.J.GetTeamFountain=function()return {x=0,y=0}end
    e.J.GetEnemyFountain=function()return {x=1000,y=1000}end
    e.J.Utils={GetItemFromFullInventory=function()return nil end,
        IsBotThinkingMeaningfulAction=function()return false end,
        GetOffsetLocationTowardsTargetLocation=function()return {x=400,y=400}end}
    s.bot.GetItemInSlot=function()return {}end
    local code=cut('bots/mode_roam_generic.lua','function GetDesireHelper()','local function GetGankControlReach()')
    setfenv(assert(loadstring(code)),e)()
    check(e.GetDesireHelper()==1,'current Tango selection returns before old fountain flag reset')
    check(e.ShouldMoveOutsideFountain==true,'old general decision survives early current decision')
    e.Think()
    check(s.calls[1][1]=='cast-tree' and s.calls[2][1]=='attackmove',
        'real Think runs both real handlers; second action follows Tango in same callback')
    print('COUNTEREXAMPLE roam real selection + real Think: Tango then stale fountain AttackMove')
end
print('PASS offline audit '..count..' assertions; no engine/cancel timing claim')
