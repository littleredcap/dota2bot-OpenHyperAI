local function yes() return true end
local function no() return false end
local owner = dofile('bots/FunLib/action_owner.lua')
local calls, events, markers, now, hidden = 0, {}, {}, 100, false
local target = {CanBeSeen=function() return not hidden end,
    GetUnitName=function() assert(not hidden); return 'npc_dota_creep_badguys_melee' end,
    GetTeam=function() assert(not hidden); return 3 end,
    GetLocation=function() assert(not hidden); return {x=10,y=20} end,
    GetHealth=function() assert(not hidden); return 44 end}
local bot = {IsAlive=yes, IsIllusion=no, GetAttackTarget=function() return target end,
    GetUnitName=function() return 'npc_dota_hero_dragon_knight' end,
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
    Utils={DebugMode=false},
    print=function(value) markers[#markers+1]=value end,
    require=function(path)
        if path=='bots/FunLib/side_lane_return' then return dofile('bots/FunLib/side_lane_return.lua') end
        assert(path=='bots/FunLib/engine_probe')
        return {Emit=function(_,actor,event,_,...)
            actor:GetActiveMode()
            events[#events+1]={event=event,detail=table.concat({...},' ')}
        end}
    end}, {__index=_G})
-- Use the production trace whitelist: an unrecognized prefix is silent.
local printFile=assert(io.open('bots/FunLib/aba_global_overrides.lua','rb'))
local printSource=printFile:read('*a');printFile:close()
local printStart=assert(printSource:find('local orig_print = print',1,true))
local printEnd=assert(printSource:find('local original_GetUnitToUnitDistance',printStart,true))
setfenv(assert(loadstring(printSource:sub(printStart,printEnd-1))),env)()
local probe=setfenv(assert(loadfile('bots/FunLib/native_side_action_probe.lua')),env)()
probe.Install(bot,{TraceEngineDispatch=true})
assert(not bot.ohaActionSubmissionObserver and #events==0)
local a,b,c=bot:Action_AttackUnit(target,true)
assert(a=='returned' and b==nil and c==7 and calls==1)
local modeGetter=bot.GetActiveMode
bot.GetActiveMode=function() error('active mode is not constructed during module load') end
local stamp='round=221 code='..string.rep('a',40)..' behavior='..string.rep('b',40)..' cutoff=600'
probe.Install(bot,{TraceEngineDispatch=true,TraceNativeSideActions=true,ValidationRuntimeStamp=stamp})
assert(#events==0 and markers[1]:find('enabled=true until=180',1,true))
assert(markers[1]:find('returnPolicy=selected-defense-legs-v5',1,true),
    'the safe initialization marker identifies the actual imported return module revision')
assert(markers[2]=='[OHA engine] config-version '..stamp,
    'after draft log rollover the mode installation repeats the immutable trial stamp without querying the mode')
bot.GetActiveMode=modeGetter
bot:Action_AttackUnit(target,true)
assert(calls==2 and events[1].event=='native-side-api')
assert(events[1].detail:find('beforeAttack=68.000',1,true))
assert(events[1].detail:find('beforeTarget=npc_dota_creep_badguys_melee:3:10,20:44',1,true))
local prior=owner.Current(bot)
assert(not pcall(bot.Action_ClearActions,bot) and owner.Current(bot)==prior and #events==1)
hidden=true
bot:Action_AttackUnit(target,true)
assert(events[2].detail:find('beforeTarget=- afterTarget=-',1,true))
now=181
bot:Action_AttackUnit(target,true)
assert(calls==4 and #events==2, 'the diagnostic window is bounded')
bot.ohaActionSubmissionObserver=function() error('observer error') end
a,b,c=bot:Action_AttackUnit(target,true)
assert(a=='returned' and b==nil and c==7 and calls==5, 'diagnostic failure cannot change dispatch or returns')
assert(owner.Current(bot)~=prior)
assert(bot.ohaActionObserverErrors==2, 'both observer failures stay observable without disrupting dispatch')
print('PASS: native Lua action observation, unchanged calls, errors, returns and hidden targets')
