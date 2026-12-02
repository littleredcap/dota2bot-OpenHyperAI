local function yes() return true end
local function no() return false end
local function v(x) return {x=x,y=0,z=0} end
local function d(a,b) return math.abs(a.x-b.x) end
local function unit(x)
    return {x=x, GetLocation=function(u) return v(u.x) end, CanBeSeen=yes}
end
local function install(file, begin, finish, env)
    local f=assert(io.open(file,'rb'))
    local src=f:read('*a'); f:close()
    local first=assert(src:find(begin,1,true), begin)
    local last=assert(src:find(finish,first+1,true), finish)
    local helper = ''
    if file == 'bots/FunLib/aba_defend.lua' then
        dofile('tests/helpers/action_owner.lua')(env, env.jmz)
        local a=assert(src:find('local function IssueDefendAction(',1,true))
        local b=assert(src:find('local ____dota =',a,true))
        helper=src:sub(a,b-1)
    end
    setfenv(assert(loadstring(helper .. src:sub(first,last-1))),env)()
end
local state={now=415, hp=.95, mp=.70, order=nil}
local bot,tower,creep=unit(-3300),unit(0),unit(1130)
creep.GetUnitName=function() return 'npc_dota_creep_enemy_ranged' end
bot.GetAssignedLane=function() return state.lane or 2 end
bot.GetTeam=function() return 2 end
bot.GetAttackTarget=function() return state.attack end
bot.GetCurrentActionType=function() return state.move and 1 or 0 end
bot.GetCurrentMovementSpeed=function() return 300 end
bot.IsAlive=yes
bot.DistanceFromFountain=function() return state.fountain or 4500 end
bot.WasRecentlyDamagedByAnyHero=function() return state.hit end
bot.WasRecentlyDamagedByTower=no
bot.HasModifier=function(_,name) return name=='modifier_teleporting' and state.tp end
bot.IsUsingAbility=no
bot.IsCastingAbility=no
bot.IsChanneling=no
bot.Action_MoveToLocation=function(_,p) state.order=p end
local J={
    GetPosition=function() return state.role or 2 end, GetHP=function()return state.hp end,
    GetMP=function()return state.mp end, IsValid=yes, IsValidBuilding=function()return not state.down end,
    CanNotUseAction=no, IsDisabled=no, HasPendingLaningLastHit=function()return state.pending end,
    IsFinishingLaningAttack=function()return state.finishing end,
    GetTeamFountain=function()return v(-6800) end,
    AdjustLocationWithOffsetTowardsFountain=function(p,n)return v(p.x-n) end,
    GetLocationToLocationDistance=d,
    GetEnemiesNearLoc=function(_,rad) return state.heroes and {1} or {} end,
    GetLastSeenEnemiesNearLoc=function() return state.lastseen and {1} or {} end,
    CanCommitToLaneTeleport=function()return not state.incoming end,
    GetHighGroundWalkPoint=function(_,stage) return not state.blocked and stage or nil end,
    GetPostFightDuty=function()return state.duty end,
    Customize={TraceEngineDispatch=true},
}
local e=setmetatable({J=J, DotaTime=function()return state.now end,
    LANE_MID=2, TOWER_MID_1=12, BOT_ACTION_TYPE_MOVE_TO=1, UNIT_LIST_ENEMY_CREEPS=1,
    UNIT_LIST_ALLIED_CREEPS=2,
    GetTower=function()return tower end,
    GetUnitToLocationDistance=d, GetUnitToUnitDistance=d,
    IsLocationVisible=function()return not state.fog end,
    GetScriptDirectory=function()return 'bots' end,
    require=function()return {Emit=function(_,_,tag) state.tag=tag end} end,
    IsLocationPassable=yes, GetUnitList=function()return state.noWave and {} or {creep} end,
    GetAmountAlongLane=function()return {distance=state.offLane and 800 or 0} end}, {__index=_G})
install('bots/FunLib/jmz_func.lua','function J.GetRecoveredMidReturnPoint(', 'function J.GetLaningHoldTower(',e)
local run=J.RunRecoveredMidReturn
dofile('tests/helpers/action_owner.lua')(e,J)
local function eligible() return J.GetRecoveredMidReturnPoint(bot,2) ~= nil end
assert(run(bot,2) and state.order.x==-360, 'a healthy displaced mid immediately walks toward the protected rear of T1')
assert(state.tag=='mid-recovery-walk', 'runtime proof tags actual movement orders')
state.order=nil; state.move=true; state.now=415.1
assert(run(bot,2) and not state.order, 'do not churn an in-flight identical move')
bot.x=-1520; state.now=416
assert(eligible(), 'keep progressing after crossing the initial entry distance')
bot.x=-1350
assert(not eligible(), 'hand off to normal laning when approaching tower')
bot.x=-3300
for _,test in ipairs({
    {'hp',.62}, {'mp',.35}, {'fountain',1100}, {'hit',true}, {'tp',true}, {'pending',true},
    {'finishing',true}, {'heroes',true}, {'lastseen',true}, {'fog',true}, {'blocked',true},
    {'incoming',true}, {'duty','cover'}, {'down',true}, {'noWave',true}, {'offLane',true}, {'lane',1}, {'role',3},
}) do
    local key,value=test[1],test[2]
    local old=state[key]; state[key]=value
    assert(not eligible(), 'must not walk with veto '..key)
    state[key]=old
end
creep.CanBeSeen=no
assert(not eligible(), 'hidden wave cannot start a return')
creep.CanBeSeen=yes; bot.x=2400
assert(not eligible(), 'do not cut through the enemy side toward mid')
print('PASS: recovered mid walks to a reachable visible wave; safety, retreat, and urgent jobs retain veto')

-- Execute the real mid defense entry. The generic fallback must not replace the
-- protected route, and an already assigned guard retains priority.
local defend={}
bot.x=-3300
bot.GetPlayerID=function()return 1 end
bot.GetAttackRange=function()return 550 end
J.Utils={IsBotThinkingMeaningfulAction=no}
J.RunOuterTowerHold=function() state.assigned=true end
defend.GetFurthestBuildingOnLane=function()return {tower,nil,1} end
local de=setmetatable({____exports=defend,jmz=J,Lane={Mid=2},Customize={},nTeam=2,
    SEARCH_RANGE_DEFAULT=1600,IsBaseThreatActive=no,
    getDefendState=function()return {} end,
    GetLaneFrontLocation=function()return v(800) end,
    IsValidBuildingTarget=function(t)return t==tower end,
    __TS__ArrayForEach=function()end,__TS__ObjectKeys=function()return {} end}, {__index=e})
install('bots/FunLib/aba_defend.lua','function ____exports.DefendThink(', 'function ____exports.OnEnd(',de)
state.now,state.order=420,nil
defend.DefendThink(bot,2)
assert(state.order and state.order.x==-360, 'unassigned mid defense issues the same safe recovery order')
bot.ohaMidCover={tower=tower,lane=2,expires=422}
state.now,state.order=421,nil
defend.DefendThink(bot,2)
assert(state.assigned and not state.order, 'assigned mid coverage owns the order')
print('PASS: real mid defense uses the return route without overriding an assigned defender')

-- Exercise the real global callback, not a scripted lane Think that native
-- mids deliberately do not install. Existing safety checks own the route.
local skills=0
local ancientThreat=false
bot.ohaEngineMid=true
bot.IsHero=yes
bot.IsIllusion=no
bot.IsInvulnerable=no
bot.IsRooted=function()return state.rooted end
bot.NumQueuedActions=function()return state.queue or 0 end
bot.GetAttackTarget=function()return state.attack end
bot.ohaMidCover=nil
bot.ohaProbeLoaded=true
bot.frameProcessTime=0
bot.x=-3300
J.IsValid=function(unit)return unit~=nil end
J.IsLaning=function()return not state.otherMode end
J.IsInLaningPhase=yes
J.GetEnemiesAroundAncient=function()return ancientThreat and 2 or 0 end
J.CheckBotIdleState=function()end
J.TrySecureNativeMidLastHit=function()return state.lastHit end
J.IsNoAbilityIllution=no
local ae=setmetatable({
    bot=bot, botName='npc_dota_hero_test', RefreshBotHandle=no, GetGameState=function()return 5 end,
    GAME_STATE_PRE_GAME=4, Customize={ThinkLess=0},
    BotBuild={SkillsComplement=function()skills=skills+1 end}, X={},
}, {__index=e})
install('bots/ability_item_usage_generic.lua','function AbilityUsageThink()', 'function BuybackUsageThink()',ae)
local function tick()
    state.now=(state.now or 420)+0.5
    state.tag,state.order=nil,nil
    ae.AbilityUsageThink()
    return state.order
end
assert(tick() and state.order.x==-360 and state.tag=='mid-recovery-walk' and skills==0,
    'eligible native mid must issue the protected move through the live ability callback')
for _,q in ipairs({
    {'otherMode',true}, {'queue',1}, {'rooted',true}, {'pending',true}, {'lastHit',true},
    {'heroes',true}, {'duty','clear'}, {'hp',.66}, {'tp',true}, {'noWave',true},
}) do
    local key,value=q[1],q[2]
    local old=state[key]
    state[key]=value
    assert(not tick(), 'native return must not override '..key)
    state[key]=old
end
ancientThreat=true
assert(not tick(), 'ancient defense veto')
ancientThreat=false
bot.ohaMidCover={tower=tower,lane=2,expires=state.now+2}
assert(not tick(), 'an active tower role owns the order')
bot.ohaMidCover=nil
bot.ohaEngineMid=false
assert(not tick(), 'scripted laners retain their own route')
print('PASS: native mid dispatches safe recovery without interrupting native last hits, casts, or defense.')

-- R89: preserve an accepted native route across the old 1,100-yard exit.
-- At 5:53 the hero crossed below that cutoff with a safe wave and reversed
-- repeatedly without taking damage. Do not enter or extend an unsafe route.
bot.ohaEngineMid=true
bot.x=-1450
bot.ohaMidReturnUntil=0
assert(not eligible(), 'do not start a fresh return inside the entry margin')
bot.ohaMidReturnUntil=state.now+2
assert(eligible(), 'preserve the accepted native route at the old handoff')
assert(tick() and state.order.x==-360, 'live ability callback carries the route across that seam')
for _,q in ipairs({
    {'heroes',true}, {'lastseen',true}, {'hit',true}, {'pending',true},
    {'fog',true}, {'blocked',true}, {'duty','clear'}, {'noWave',true},
}) do
    local key,value=q[1],q[2]
    local old=state[key]
    state[key]=value
    assert(not tick(), 'nearer native handoff keeps the '..key..' veto')
    state[key]=old
end
bot.ohaMidReturnUntil=state.now+2
bot.x=-665
assert(not eligible(), 'release near the protected point, never chase through tower')
bot.x=-1450
bot.ohaEngineMid=false
assert(not eligible(), 'preserve the original handoff for scripted lanes')
print('PASS: a committed native mid reaches the protected approach while actual danger still cancels.')
