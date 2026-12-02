-- Real production functions at explicit API boundaries; no engine emulation.
local function section(path,first,last)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close()
    local a=assert(s:find(first,1,true),first);local b=assert(s:find(last,a+#first,true),last)
    return s:sub(a,b-1)
end
local checks,failures=0,{}
local function check(v,msg)checks=checks+1;assert(v,msg)end
local function group(name,fn)
    local ok,err=pcall(fn)
    if not ok then failures[#failures+1]=name..': '..tostring(err) end
end
local function fixture()
    local s={calls={},now=100};local bot={};s.bot=bot
    for _,name in ipairs({'Action_MoveToLocation','Action_AttackUnit','Action_UseAbility','Action_UseAbilityOnEntity',
        'Action_UseAbilityOnLocation','Action_UseAbilityOnTree','ActionQueue_UseAbility',
        'ActionQueue_UseAbilityOnEntity','Action_ClearActions'})do
        local method=name
        bot[method]=function(_,...)s.calls[#s.calls+1]={method,...} end
    end
    bot.GetLocation=function()return {x=0,y=0}end
    bot.GetActiveMode=function()return 1 end
    bot.GetCurrentActionType=function()return 1 end
    local e=setmetatable({bot=bot,J={},X={},DotaTime=function()return s.now end,
        BOT_ACTION_TYPE_MOVE_TO=1,BOT_ACTION_DESIRE_NONE=0,concealmentFade={}}, {__index=_G})
    s.env=e
    assert(loadfile('tests/helpers/lane_move_owner.lua'))()(e)
    s.owner=e.require('bots/FunLib/action_owner');s.owner.Install(bot)
    return s,e,e.J
end
local function loadLane(s,e)
    e.LaneCreepApproachEnabled=function()return false end
    e.LaneCamp={Cancel=function()s.camp=(s.camp or 0)+1 end}
    e.TraceLaneDecision=function()end
    setfenv(assert(loadstring(section('bots/mode_laning_generic.lua',
        'IssueQualifiedLaneCreepMove = function(', 'local function TryBlockedSideLaneReplan('))),e)()
    e.IssueQualifiedSupportMove=setfenv(assert(loadstring(section('bots/mode_laning_generic.lua',
        'local function IssueQualifiedSupportMove(', '-- Returning to the lane')..'return IssueQualifiedSupportMove')),e)()
end

for _,kind in ipairs({'creep','support'})do
 group(kind..' rejected submission',function()
    local s,e,j=fixture();loadLane(s,e)
    local qualified=0
    local submit=j.SubmitLaneMove
    j.SubmitLaneMove=function()return nil end -- explicit boundary rejection
    local function run()
        if kind=='creep'then
            return e.IssueQualifiedLaneCreepMove({x=100,y=0},{},nil,{},'lane-setup',function()qualified=qualified+1 end)
        end
        return e.IssueQualifiedSupportMove({x=100,y=0},'lane-return',nil,function()qualified=qualified+1 end)
    end
    check(not run() and qualified==0 and #s.calls==0,'rejected API cannot publish submission state or handled success')
    j.SubmitLaneMove=function()error('api-failed')end
    local ok,err=pcall(run)
    check(not ok and tostring(err):find('api%-failed') and qualified==0,'original API error cannot leave submission state behind')
    j.SubmitLaneMove=submit
    check(run() and qualified==1 and #s.calls==1,'normal move still runs its state callback exactly once')
    check(e.J.CurrentActionSubmission(s.bot)==s.bot.ohaLaneModeAction,'normal lane mode saves actual submission identity')
 end)
end

group('pending last-hit identity',function()
    local s,e,j=fixture();local creep={IsCreep=function()return true end}
    e.GameTime=e.DotaTime
    s.bot.GetLastAttackTime=function()return 3 end
    s.bot.GetAttackRange=function()return 150 end
    s.bot.GetAttackTarget=function()end -- New Move need not retain the attack handle.
    j.IsValid=function(unit)return unit~=nil end
    j.IsInRange=function()return true end
    j.GetAttackProDelayTime=function()return 0,.3 end
    setfenv(assert(loadstring(section('bots/FunLib/jmz_func.lua',
        'function J.IssueLaningAttack(', 'function J.HoldLaningAttack('))),e)()
    j.IssueLaningAttack(s.bot,creep,true)
    check(j.HasPendingLaningLastHit(s.bot),'actual new last hit keeps its original pre-animation protection')
    j.SubmitLaneMove(s.bot,{x=-100,y=0},'ability-approach')
    check(not j.HasPendingLaningLastHit(s.bot),'covered last-hit order cannot suppress skills even inside its 0.12-second grace')
end)

group('early stance identity',function()
    local s,e,j=fixture();loadLane(s,e)
    local target={};local point={x=140,y=0}
    j.Customize={TestSideEarlySupportStance=true}
    j.IsCore=function()return false end;j.IsTryingtoUseAbility=function()return false end
    j.HasQueuedAction=function()return false end
    j.GetScreenedSideWaveSetup=function()return point,target end
    j.UsesSideLaneCreepApproach=function()return false end
    e.IssueQualifiedLaneCreepMove({x=100,y=0},target,nil,{},'lane-setup')
    local old=j.CurrentActionSubmission(s.bot)
    s.bot.ohaEarlySupportStance={at=100,target=target,order=old}
    local run=setfenv(assert(loadstring(section('bots/mode_laning_generic.lua',
        'local function TryEarlyScreenedSetup(', 'local function TraceSideTowerApproach(')..'return TryEarlyScreenedSetup')),e)()
    check(run(3,{target},nil,{}) and #s.calls==1,'still-current own stance does not blindly resend')
    j.SubmitLaneMove(s.bot,{x=-100,y=0},'hero-approach')
    check(run(3,{target},nil,{}) and #s.calls==3,'old same-target MOVE stance cannot hide replacement of its actual order')
    check(s.bot.ohaEarlySupportStance.order==j.CurrentActionSubmission(s.bot),'new stance saves the actual post-submit identity')
end)

group('control forecast submission lifetime',function()
    local s,e,j=fixture();local enemy={};local teammate={}
    j.IsValidHero=function(unit)return unit~=nil end
    j.GetFightHardControlRemaining=function()return s.observed or 0 end
    setfenv(assert(loadstring(section('bots/FunLib/jmz_func.lua',
        'function J.GetFightDisableDelay(', '-- Follow-up for a proactive single-target opening'))),e)()
    j.NoteFightDisable(s.bot,enemy,.45,{})
    check(j.GetFightDisableDelay(teammate,enemy)==0,'selection without a submitted control order cannot block teammate')
    local ability={}
    local order=j.IssueOwnedAction(s.bot,'test-disable','ActionQueue_UseAbilityOnEntity',ability,enemy)
    j.NoteFightDisable(s.bot,enemy,.45,ability,order)
    check(j.GetFightDisableDelay(teammate,enemy)>.45,'actual current queued control retains its bounded forecast')
    s.bot:Action_ClearActions(true)
    check(j.GetFightDisableDelay(teammate,enemy)==0,'explicit cancellation releases its old forecast immediately')
    order=j.IssueOwnedAction(s.bot,'test-disable','ActionQueue_UseAbilityOnEntity',ability,enemy)
    j.NoteFightDisable(s.bot,enemy,.45,ability,order)
    j.IssueOwnedAction(s.bot,'replacement','Action_MoveToLocation',{x=0,y=100})
    check(j.GetFightDisableDelay(teammate,enemy)==0,'replaced order releases its old forecast immediately')
    s.observed=1.5
    check(j.GetFightDisableDelay(teammate,enemy)==1.5,'submission replacement cannot erase observed control')
    s.observed=0
    s.bot.GetTeam=function()return 2 end;teammate.GetTeam=s.bot.GetTeam
    local shot={caster=s.bot,ability={GetName=function()return 'test_stun'end},location={x=0,y=0}}
    enemy.GetIncomingTrackingProjectiles=function()return {shot}end
    e.GetUnitToLocationDistance=function()return 100 end
    j.IsStunProjectileSpell=function()return true end
    check(j.GetFightDisableDelay(teammate,enemy)==math.huge,'observed allied projectile survives submission replacement')
end)

for _,producer in ipairs({
    {'bots/BotLib/hero_skeleton_king.lua','wk-blast'},
    {'bots/BotLib/hero_shadow_shaman.lua','ss-hex'},
    {'bots/BotLib/hero_shadow_shaman.lua','ss-shackles'}
})do
 group('real control producer '..producer[2],function()
    local s,e,j=fixture();local enemy={};local ability={GetCastPoint=function()return .25 end,GetSpecialValueInt=function()return 1000 end}
    e.abilityQ,e.abilityW,e.abilityE=ability,ability,ability
    e.castQTarget,e.castWTarget,e.castETarget=enemy,enemy,enemy
    e.GetUnitToUnitDistance=function()return 200 end
    j.IsValidHero=function(unit)return unit~=nil end
    j.GetFightHardControlRemaining=function()return 0 end
    setfenv(assert(loadstring(section('bots/FunLib/jmz_func.lua',
        'function J.GetFightDisableDelay(', '-- Follow-up for a proactive single-target opening'))),e)()
    setfenv(assert(loadstring(section(producer[1],"local disableOrder=J.IssueOwnedAction(bot,'"..producer[2].."'",'\t\treturn\n'))),e)()
    local receipt=j.CurrentActionSubmission(s.bot)
    check(#s.calls==1 and s.calls[1][1]=='ActionQueue_UseAbilityOnEntity' and s.calls[1][2]==ability and s.calls[1][3]==enemy,
        'real producer submits original spell/target exactly once')
    check(enemy.ohaFightDisable and enemy.ohaFightDisable.order==receipt and j.GetFightDisableDelay({},enemy)>.25,
        'real producer publishes the same actual spell submission after the API')
 end)
end

group('meaningful-action cache identity',function()
    local s,e,j=fixture();local reads=0
    e.____exports={GameStates={}};e.BotActionType={None=0};e.meaningfulActivities={}
    e.__TS__ArrayIncludes=function()return false end
    s.bot.GetPlayerID=function()return 1 end
    s.bot.GetAnimActivity=function()reads=reads+1;return 0 end
    s.bot.NumQueuedActions=function()return s.queue end
    s.bot.GetQueuedActionType=function()return 7 end
    setfenv(assert(loadstring(section('bots/FunLib/utils.lua','function ____exports.SetCachedVars(',
        'function ____exports.CleanupCachedVars('))),e)()
    setfenv(assert(loadstring(section('bots/FunLib/utils.lua','function ____exports.IsBotThinkingMeaningfulAction(',
        'return ____exports'))),e)()
    local meaningful=e.____exports.IsBotThinkingMeaningfulAction
    s.queue=1
    check(meaningful(s.bot,10,'farm'),'real queue produces meaningful result')
    check(meaningful(s.bot,10,'farm') and reads==1,'same unchanged submission keeps normal cache reuse')
    s.queue=0;s.bot:Action_ClearActions(true)
    check(not meaningful(s.bot,10,'farm'),'new Clear invalidates stale busy cache before its TTL')
    s.queue=1
    check(meaningful(s.bot,10,'farm'),'native queue after idle still gets fresh evaluation without Lua submission')
    s.queue=0;s.bot:Action_ClearActions(true)
    check(not meaningful(s.bot,10,'farm'),'second clear also releases the busy cache')
    s.queue=1;j.IssueOwnedAction(s.bot,'new-queue','ActionQueue_UseAbility',{})
    check(meaningful(s.bot,10,'farm'),'new queued order invalidates stale idle cache')
end)

group('item dispatch submission result',function()
    local s,e,j=fixture();local x=e.X
    j.TraceLaneTeleport=function()s.traces=(s.traces or 0)+1 end
    e.WalkInsteadOfPursuitReset=function()return false end
    setfenv(assert(loadstring(section('bots/ability_item_usage_generic.lua',
        'function X.SetUseItem(', 'function X.IsWithoutSpellShield('))),e)()
    local use=setfenv(assert(loadstring(section('bots/ability_item_usage_generic.lua',
        'local function UseConsideredItem(', 'local function ItemUsageComplement(')..'return UseConsideredItem')),e)()
    local follow=0
    local choice={name='item_tpscroll',item={},target=0,castType='unit',slot=15,followUp=function()follow=follow+1 end}
    check(use(choice)==0 and #s.calls==0 and follow==0 and not s.traces,'rejected unit target cannot claim TP or trigger its task handoff')
    choice.target={}
    check(use(choice)==16 and #s.calls==1 and follow==1 and s.traces==1,'valid unit item still submits then traces and hands off once')
    check(s.calls[1][1]=='Action_UseAbilityOnEntity','unit item keeps its original API')
    for _,cast in ipairs({'none','ground','tree','twice'})do
        local before=#s.calls;local order=x.SetUseItem({},cast=='tree' and 42 or {},cast)
        check(order~=nil and #s.calls==before+(cast=='twice' and 2 or 1),'valid '..cast..' item returns its actual submission')
    end
    local before=#s.calls
    check(not x.SetUseItem({},nil,'unknown') and #s.calls==before,'unknown cast type acquires no submission')
    e.CDOTA_Bot_Script=s.bot;e.GetScriptDirectory=function()return 'bots'end;e.print=function()end
    setfenv(assert(loadstring(section('bots/FunLib/aba_global_overrides.lua',
        '-- Observe below the existing validation wrappers:', '-- local originalAction_AttackUnit'))),e)()
    local hidden={IsHidden=function()return true end}
    e.concealmentFade.item_glimmer_cape='fade_delay'
    choice.name,choice.castType,choice.item='item_glimmer_cape','none',hidden
    check(use(choice)==0 and #s.calls==before and follow==1 and not s.bot.ohaItemConcealment,
        'real hidden-ability rejection cannot fabricate concealment or trigger follow-up')
    check(not x.SetUseItem(hidden,nil,'twice') and #s.calls==before,'rejected first cast cannot enqueue a second toggle')
    s.bot.Action_UseAbilityOnEntity=function()error('item-api-error')end
    choice.name,choice.castType,choice.item='item_tpscroll','unit',{}
    local ok,err=pcall(use,choice)
    check(not ok and tostring(err):find('item%-api%-error') and follow==1 and s.traces==1,
        'item API errors propagate without claiming TP or task handoff')
end)

for _,failure in ipairs(failures)do io.stderr:write('FAIL '..failure..'\n')end
assert(#failures==0,tostring(#failures)..' execution submission review groups failed')
print('PASS execution submission review '..checks..' checks')
