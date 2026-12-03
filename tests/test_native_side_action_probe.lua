local function yes() return true end
local function no() return false end
local owner = dofile('bots/FunLib/action_owner.lua')
local calls, events, now, hidden = 0, {}, 100, false
local target = {CanBeSeen=function() return not hidden end,
    GetUnitName=function() assert(not hidden); return 'npc_dota_creep_badguys_melee' end,
    GetTeam=function() assert(not hidden); return 3 end,
    GetLocation=function() assert(not hidden); return {x=10,y=20} end,
    GetHealth=function() assert(not hidden); return 44 end}
local bot = {IsAlive=yes, IsIllusion=no, GetAttackTarget=function() return target end,
    GetLocation=function() return {x=0,y=0} end, GetActiveMode=function() return 1 end,
    GetCurrentActionType=function() return 4 end, GetAnimActivity=function() return 8 end,
    GetAnimCycle=function() return 0.1 end, GetLastAttackTime=function() return 68 end}
function bot:Action_AttackUnit(unit, once)
    assert(unit==target and once==true)
    calls=calls+1
    return 'returned',nil,7
end
function bot:Action_ClearActions() error('native error') end
owner.Install(bot)
local env=setmetatable({DotaTime=function() return now end,GetScriptDirectory=function() return 'bots' end,
    require=function(path)
        assert(path=='bots/FunLib/engine_probe')
        return {Emit=function(_,_,event,_,...)
            events[#events+1]={event=event,detail=table.concat({...},' ')}
        end}
    end}, {__index=_G})
local probe=setfenv(assert(loadfile('bots/FunLib/native_side_action_probe.lua')),env)()
probe.Install(bot,{TraceEngineDispatch=true})
assert(not bot.ohaActionSubmissionObserver and #events==0)
local a,b,c=bot:Action_AttackUnit(target,true)
assert(a=='returned' and b==nil and c==7 and calls==1)
probe.Install(bot,{TraceEngineDispatch=true,TraceNativeSideActions=true})
assert(events[1].event=='native-side-audit-config')
bot:Action_AttackUnit(target,true)
assert(calls==2 and events[2].event=='native-side-api')
assert(events[2].detail:find('beforeAttack=68.000',1,true))
assert(events[2].detail:find('beforeTarget=npc_dota_creep_badguys_melee:3:10,20:44',1,true))
local prior=owner.Current(bot)
assert(not pcall(bot.Action_ClearActions,bot) and owner.Current(bot)==prior and #events==2)
hidden=true
bot:Action_AttackUnit(target,true)
assert(events[3].detail:find('beforeTarget=- afterTarget=-',1,true))
now=181
bot:Action_AttackUnit(target,true)
assert(calls==4 and #events==3, 'the diagnostic window is bounded')
bot.ohaActionSubmissionObserver=function() error('observer error') end
a,b,c=bot:Action_AttackUnit(target,true)
assert(a=='returned' and b==nil and c==7 and calls==5, 'diagnostic failure cannot change dispatch or returns')
assert(owner.Current(bot)~=prior)
assert(bot.ohaActionObserverErrors==2, 'both observer failures stay observable without disrupting dispatch')
print('PASS: native Lua action observation, unchanged calls, errors, returns and hidden targets')
