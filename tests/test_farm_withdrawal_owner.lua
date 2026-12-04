-- Exercise the actual farm vote and selected Think prefixes, not a second
-- implementation of the ownership policy.
local file=assert(io.open('bots/mode_farm_generic.lua','rb'))
local source=file:read('*a'):gsub('\r\n','\n'); file:close()
local function slice(a,b)
    local first=assert(source:find(a,1,true))
    return source:sub(first,assert(source:find(b,first+1,true))-1)
end
local now, mode, clears, travel, casting, teleport, duration=87.93,1,0,0,false,false,2
local meaningful,blocked=false,false
local bot={IsAlive=function() return true end, GetActiveMode=function() return mode end,
    HasModifier=function() return teleport end, IsInvisible=function() return false end,
    GetLevel=function() return 2 end, GetTeam=function() return 2 end,
    Action_ClearActions=function(_,full) assert(full); clears=clears+1 end,
    Action_MoveToLocation=function(_,point) assert(point==11); travel=travel+1 end}
local J={Utils={GameStates={defendPings={pingedTime=0}},IsBotThinkingMeaningfulAction=function() return meaningful end},
    CanNotUseAction=function() return blocked end, IsTryingtoUseAbility=function() return casting end,
    IsInAllyArea=function() return true end}
local env=setmetatable({bot=bot,J=J,Customize={},Utils={CachedVarsCleanTime=100000},
    DotaTime=function() return now end, GameTime=function() return now end, TEAM_RADIANT=2,
    BOT_MODE_FARM=17, BOT_MODE_DESIRE_ABSOLUTE=1, BOT_MODE_DESIRE_NONE=0, RB=11}, {__index=_G})
local code=[[local preferedCamp,issuedFarmOrder,CleanupCachedVarsTime = {},true,0
local function UpdateCarryLaneRecovery() end
local X={ShouldRun=function() return CurrentDuration() end}
]]..slice('local runStarted, runUntil','if bot.farmLocation')
..slice('function GetDesireHelper()','\n\tif not bInitDone')..'\n return 0\nend\n'
..slice('function Think()','\n\tif ShouldYieldForBaseDefense()')..'\nend\n'
env.CurrentDuration=function() return duration end
setfenv(assert(loadstring(code)),env)()
assert(env.GetDesireHelper()==1.1 and clears==0 and travel==0,
    'R156: a vote near the enemy T1 cannot cancel a just-issued lane shot')
now=88.13; assert(env.GetDesireHelper()==1.1 and clears==0)
env.Think(); assert(clears==0 and travel==0,'a losing or stale callback cannot take over an active lane')
assert(env.GetDesireHelper()==1.1); mode=17; env.Think()
assert(clears==1 and travel==1,'actual farm selection allows emergency withdrawal')
env.Think(); assert(clears==1 and travel==2,'no repeated queue clears during a single selection')
now=90.20; env.Think(); assert(travel==2,'expired bid or lease cannot move')
assert(env.GetDesireHelper()==1.1); now=90.8; env.Think()
assert(clears==1 and travel==2,'discard an offer the executor did not receive promptly')
assert(env.GetDesireHelper()==1.1); casting=true; env.Think(); casting=false
assert(clears==1 and travel==2,'preserve a real spell at execution time')
assert(env.GetDesireHelper()==1.1); teleport=true; env.Think(); teleport=false
assert(clears==1 and travel==2,'do not cancel an in-flight teleport')
mode=1; assert(env.GetDesireHelper()==1.1); duration=0
assert(env.GetDesireHelper()==0); mode=17; env.Think()
assert(clears==1 and travel==2,'new vote withdraws stale intent')

-- Use the actual animation filter. A RUN from the previous chase is not an
-- acknowledgement that the newly selected emergency withdrawal has run.
local uf=assert(io.open('bots/FunLib/utils.lua','rb'));local us=uf:read('*a'):gsub('\r\n','\n');uf:close()
local first=assert(us:find('local meaningfulActivities = {',1,true))
local last=assert(us:find('\nreturn ____exports',first,true))
local activity,queued=7,0
bot.GetAnimActivity=function()return activity end
bot.GetPlayerID=function()return 0 end
bot.NumQueuedActions=function()return queued end
bot.GetQueuedActionType=function()return 2 end
bot.IsUsingAbility,bot.IsCastingAbility,bot.IsChanneling=function()return false end,function()return false end,function()return false end
local utility={GetCachedVars=function()end,SetCachedVars=function()end}
local ue=setmetatable({____exports=utility,BotActionType={None=0},DotaTime=env.DotaTime,ACTIVITY_RUN=7,
 __TS__ArrayIncludes=function(list,v)for _,x in ipairs(list)do if x==v then return true end end;return false end},{__index=_G})
setfenv(assert(loadstring(us:sub(first,last-1))),ue)()
J.Utils.IsBotThinkingMeaningfulAction=utility.IsBotThinkingMeaningfulAction
assert(J.Utils.IsBotThinkingMeaningfulAction(bot,0,'farm'),'the real existing guard classifies a RUN animation as meaningful')
mode,now,duration=17,100,2
assert(env.GetDesireHelper()==1.1)
env.Think()
assert(clears==2 and travel==3,'selected fresh withdrawal must supersede the old RUN before ordinary farm suppression')
env.Think();assert(clears==2 and travel==4,'accepted withdrawal does not clear repeatedly during a RUN')
now=103;assert(env.GetDesireHelper()==1.1);blocked=true
env.Think();assert(clears==2 and travel==4,'hard action protection still precedes selected withdrawal')
blocked=false;casting=true;env.Think();casting=false
assert(clears==2 and travel==4,'a real spell still prevents start even with a RUN animation')
assert(env.GetDesireHelper()==1.1);teleport=true;env.Think();teleport=false
assert(clears==2 and travel==4,'an in-flight TP still prevents the selected start')
now=106;duration=0;assert(env.GetDesireHelper()==0)
env.Think();assert(clears==2 and travel==4,'without a withdrawal the ordinary RUN filter still suppresses farm work')
-- The original common hard guard must still win over the actual RUN filter.
local jf=assert(io.open('bots/FunLib/jmz_func.lua','rb'));local js=jf:read('*a'):gsub('\r\n','\n');jf:close()
local ja=assert(js:find('function J.HasQueuedAction(',1,true))
local jz=assert(js:find('function J.CanNotUseAbility(',ja,true))
env.GetBot=function()return bot end
setfenv(assert(loadstring(js:sub(ja,jz-1))),env)()
local stun,channel,invulnerable=false,false,false
bot.IsInvulnerable=function()return invulnerable end
bot.IsStunned=function()return stun end
bot.IsNightmared=function()return false end
bot.IsChanneling=function()return channel end
bot.IsCastingAbility=function()return casting end
bot.HasModifier=function(_,name)return teleport and name=='modifier_teleporting' end
for i,kind in ipairs({'queue','stun','cast','channel','invulnerable','tp'})do
 now,duration=110+i*3,2;assert(env.GetDesireHelper()==1.1)
 if kind=='queue'then queued=1
 elseif kind=='stun'then stun=true
 elseif kind=='cast'then casting=true
 elseif kind=='channel'then channel=true
 elseif kind=='invulnerable'then invulnerable=true
 elseif kind=='tp'then teleport=true end
 env.Think()
 assert(clears==2 and travel==4,'actual common action/TP guard preserves '..kind..' before selected RUN override')
 queued,stun,casting,channel,invulnerable,teleport=0,false,false,false,false,false
end
now=150;assert(env.GetDesireHelper()==1.1);env.Think()
assert(clears==3 and travel==5,'actual hard guard plus actual RUN filter allow a fresh selected escape once unblocked')
local observed={}
J.Customize={TraceEngineDispatch=true,TraceSideLaneExit=true}
env.GetScriptDirectory=function()return 'bots' end
env.require=function(path)
 assert(path=='bots/FunLib/engine_probe')
 return {Emit=function(_,actor,event,interval,detail)
  assert(actor==bot and interval==.7);observed[#observed+1]={event,detail,clears,travel}
 end}
end
env.RB={x=11,y=22}
bot.Action_MoveToLocation=function(_,point)assert(point==env.RB);travel=travel+1 end
now=154;assert(env.GetDesireHelper()==1.1);env.Think()
assert(observed[1][1]=='farm-withdraw-started'and observed[1][3]==4,
 'start receipt follows the actual selected clear')
assert(observed[2][1]=='farm-withdraw-issued'and observed[2][4]==6
 and observed[2][2]:find('point=11,22',1,true),'issued receipt follows the actual move and records its literal point')
queued=1;now=154.2;env.Think();queued=0
assert(observed[3][1]=='farm-withdraw-blocked-action'and clears==4 and travel==6,
 'the real blocked guard produces evidence without cancelling or moving')
teleport=true;now=154.4;env.Think();teleport=false
assert(clears==4 and travel==6,'an already active withdrawal cannot overwrite a newly started TP before its channel flag appears')
print('PASS: farm votes cannot cancel a lane order; selected fresh withdrawal still executes once')
