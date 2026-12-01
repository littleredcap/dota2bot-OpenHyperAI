-- Exercise the actual farm vote and selected Think prefixes, not a second
-- implementation of the ownership policy.
local file=assert(io.open('bots/mode_farm_generic.lua','rb'))
local source=file:read('*a'):gsub('\r\n','\n'); file:close()
local function slice(a,b)
    local first=assert(source:find(a,1,true))
    return source:sub(first,assert(source:find(b,first+1,true))-1)
end
local now, mode, clears, travel, casting, teleport, duration=87.93,1,0,0,false,false,2
local bot={IsAlive=function() return true end, GetActiveMode=function() return mode end,
    HasModifier=function() return teleport end, IsInvisible=function() return false end,
    GetLevel=function() return 2 end, GetTeam=function() return 2 end,
    Action_ClearActions=function(_,full) assert(full); clears=clears+1 end,
    Action_MoveToLocation=function(_,point) assert(point==11); travel=travel+1 end}
local J={Utils={GameStates={defendPings={pingedTime=0}},IsBotThinkingMeaningfulAction=function() return false end},
    CanNotUseAction=function() return false end, IsTryingtoUseAbility=function() return casting end,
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
print('PASS: farm votes cannot cancel a lane order; selected fresh withdrawal still executes once')
