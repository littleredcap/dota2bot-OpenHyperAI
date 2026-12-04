local function point(x, y) return {x=x, y=y} end
local function distance(p, q)
    return math.sqrt((p.x-q.x)^2 + (p.y-q.y)^2)
end
local function no() return false end
local towerPoint = point(4860, -6379)
local tower = {GetLocation=function() return towerPoint end}
local s = {now=449.83, location=point(-1056,-6176), desire=0, assigned=3}
local function order(_, target)
    s.order = target
    s.orders = (s.orders or 0) + 1
end
local bot = {
    GetAssignedLane=function() return s.assigned end,
    GetLocation=function() return s.location end,
    GetActiveMode=function() return 13 end,
    GetActiveModeDesire=function() return s.desire end,
    GetCurrentMovementSpeed=function() return 300 end,
    GetPlayerID=function() return 3 end,
    GetAttackRange=function() return 150 end,
    GetNearbyHeroes=function() return {} end,
    GetNearbyCreeps=function() return {} end,
    GetCurrentActionType=function() return 1 end,
    WasRecentlyDamagedByAnyHero=no, WasRecentlyDamagedByTower=no,
    IsChanneling=no, IsCastingAbility=no, IsUsingAbility=no, HasModifier=no,
    Action_MoveToLocation=order, Action_AttackMove=order,
    Action_ClearActions=function() error('a declined fallback must not clear another order') end,
}
local config = {TestSideLaneDefenseWalk=true}
local J = {
    Customize=config,
    CanNotUseAction=no, IsValidHero=no, IsModeTurbo=function() return s.turbo end,
    IsValidBuilding=function(b) return b==tower end,
    IsInLaningPhase=function() return not s.late end,
    GetHumanPing=function() return s.ping~=nil,s.ping end,
    IsPingCloseToValidTower=function() return true,s.pingLane end,
    GetLastSeenEnemiesNearLoc=function() return {} end,
    GetEnemiesNearLoc=function() return {} end,
    RandomForwardVector=function() return point(0,0) end,
    RunOuterTowerHold=function() s.held=true end,
    TraceOrdinaryOuterDefenseWalk=function(_, lane, gap, reach, reason)
        assert(lane==3 and gap>0 and reach==2850)
        s.reason=reason
    end,
    Utils={IsBotThinkingMeaningfulAction=no,
        CountEnemyHeroesOnHighGround=function() return s.alarmLane and 2 or 0 end},
}
local exports = {
    GetFurthestBuildingOnLane=function() return {s.furthest or tower,nil,s.tier or 1} end,
    ShouldDefend=no,
}
local env = setmetatable({
    ____exports=exports, jmz=J, Customize={TestSideLaneDefenseWalk=false},
    Lane={Top=1,Mid=2,Bot=3}, nTeam=2, PING_DELTA=5,
    Tower={Top1=1,Bot1=3}, GetTower=function(team,index)
        assert(team==2 and index==(s.assigned==1 and 1 or 3))
        return tower
    end,
    BotMode={None=0}, BotModeDesire={None=0,VeryLow=.1}, SEARCH_RANGE_DEFAULT=1600,
    BotActionDesire={Low=.2,VeryLow=.1,High=.8}, MAX_DESIRE_CAP=.98,
    IsBaseThreatActive=function() return s.base end, IsValidBuildingTarget=J.IsValidBuilding,
    DotaTime=function() return s.now end, GameTime=function() return s.now+100 end,
    GetPrimaryTowerSiege=function() return s.alarmLane end,
    GetLaneFrontLocation=function() return towerPoint end,
    getDefendState=function() return {distanceToLane={},nInRangeEnemy={},nInRangeAlly={}} end,
    GetUnitToLocationDistance=function(actor, loc) return distance(actor:GetLocation(), loc) end,
    add=function(p,q) return point(p.x+q.x,p.y+q.y) end,
    __TS__ArrayForEach=function() end, __TS__ObjectKeys=function() return {} end,
    GetScriptDirectory=function() return 'bots' end,
    require=function(path)
        assert(path=='bots/FunLib/native_side_lane_handoff')
        return {
            HasCommittedDefense=function(actor) assert(actor==bot);return s.committed end,
            OrdinaryDefenseWorkReady=function(actor,lane,phase)
                assert(actor==bot and lane==s.assigned and (phase=='bid' or phase=='think'))
                s.readiness=(s.readiness or 0)+1
                return s.ready
            end,
        }
    end,
    GetDefendLaneDesire=function() return .913 end,
    RemapValClamped=function(value, low, high, a, b)
        return a+(b-a)*math.max(0,math.min(1,(value-low)/(high-low)))
    end,
    ConsiderPingedDefend=function() end,
}, {__index=_G})
J.GetAlliesNearLoc=function() return {bot} end
J.IsAnyAllyDefending=no
J.GetHP=function() return 1 end
J.GetProperTarget=function() end
J.CanCastAbility=no
J.Utils.GetAllyIdsInTpToLocation=function() return {} end
J.Utils.GetItemFromFullInventory=function() end
dofile('tests/helpers/action_owner.lua')(env,J)
local sourceFile = assert(io.open('bots/FunLib/aba_defend.lua','rb'))
local source = sourceFile:read('*a')
sourceFile:close()
local function definitions(first, last)
    local a = source:find(first,1,true)
    return a and source:sub(a,assert(source:find(last,a+1,true))-1) or ''
end
setfenv(assert(loadstring(
    definitions('local function IssueDefendAction(', 'local ____dota =') ..
    definitions('local function OuterDefenseWalkReach(', 'function ____exports.GetDefendDesireHelper(') ..
    -- Exercise the actual ordinary bid tail after its earlier emergency and
    -- assignment branches. Those branches retain their existing tests.
    'function ____exports.TestOrdinaryBid(bot,lane)\n' ..
    'local ds={distanceToLane={},nInRangeEnemy={},nInRangeAlly={}}\n' ..
    'local hub,furthestBuilding=GetLaneFrontLocation(),____exports.GetFurthestBuildingOnLane(lane)[1]\n' ..
    'local buildingTier,laneAlarm,pingFloor,shouldDef,pos,urgentMul,recentlyHit=1,false,0,true,3,1,false\n' ..
    'local lEnemies={bot,bot}\n' ..
    definitions('    local nDefendDesire = GetDefendLaneDesire(lane)', 'okLoc, Localization = pcall(') ..
    definitions('local function CanRunOrdinaryOuterDefense(', 'function ____exports.DefendThink(') ..
    definitions('function ____exports.DefendThink(', 'function ____exports.OnEnd('))), env)()
local function tick()
    s.order,s.reason,s.held,s.orders=nil,nil,nil,0
    exports.DefendThink(bot,3)
    assert(s.orders<=1, 'a single executor must keep a single order path')
    return s.order
end

bot:Action_MoveToLocation(point(-6800,-6800))
local recovery = J.CurrentActionSubmission(bot)
assert(not tick() and s.reason=='outside-walk-reach', 'R196 7:29.83: zero bid cannot dispatch a 5,920-unit ordinary walk')
assert(J.CurrentActionSubmission(bot)==recovery, 'decline preserves the prior action')
s.desire=.8
assert(not tick(), 'a positive stale bid cannot bypass the current walk envelope')
s.location=point(3000,-6379); s.desire=0
assert(not tick() and s.reason=='inactive-bid', 'an in-range zero bid cannot order a new walk')
s.desire=.8
assert(tick().x==4860, 'a positive bid in range still runs the existing defense executor')
s.location=point(-1056,-6176); s.desire=0
s.ping={time=s.now+99}; s.pingLane=3
assert(tick(), 'a fresh exact human defense ping retains its own eligibility')
s.pingLane=1
assert(not tick(), 'ping on another lane is not authorization')
s.pingLane=3; s.ping.time=s.now+95
assert(not tick(), 'expired ping is not authorization')
s.ping=nil; s.alarmLane=3
assert(tick(), 'real high-ground alarm for this lane retains its eligible fallback')
s.alarmLane=1
assert(not tick(), 'alarm for a different lane is not authorization')
s.alarmLane=nil
bot.ohaMidCover={lane=3,tower=tower,reach=650,expires=s.now+1}
assert(not tick() and s.held, 'existing assigned guard owns the response before the walk gate')
bot.ohaMidCover=nil
s.turbo=true
assert(tick(), 'Turbo uses the old branch')
s.turbo=false; s.assigned=2
assert(tick(), 'mid actor remains outside the side trial')
s.assigned=3; s.now=600
assert(tick(), 'ten-minute scope ends at the cutoff')
s.now=449.83; config.TestSideLaneDefenseWalk=false
assert(tick(), 'off switch restores the original executor')
print('PASS: side outer-defense movement checks current reach and bid before replacing recovery')

config.TestSideLaneDefenseWalk,config.NativeSideLaneTaskHandoff=true,true
bot.ohaNativeSideLaneHandoff=true
s.location,s.desire,s.ready=point(3000,-6379),.913,true
assert(exports.CanHandOrdinarySideDefenseToNative(bot,3))
assert(exports.TestOrdinaryBid(bot,3)==0 and not tick() and s.readiness==2,
    'qualified native work releases both the real ordinary bid and the final defense action boundary')
s.ready=false
assert(exports.TestOrdinaryBid(bot,3)>0 and tick(),
    'no qualified successor keeps the original ordinary defense bid and executor')
s.ready=true
assert(exports.TestOrdinaryBid(bot,3)==0)
s.ready=false
assert(tick(), 'Think must recheck readiness rather than borrow the earlier bid permission')

for _,reason in ipairs({'off','native-off','non-native','wrong-lane','mid','late-phase','negative',
    'cutoff','turbo','remote','tier','other-building','base','ping','alarm','committed'}) do
    s.ready,s.now,s.assigned,s.readiness=true,449.83,3,0
    if reason=='off' then config.TestSideLaneDefenseWalk=false end
    if reason=='native-off' then config.NativeSideLaneTaskHandoff=false end
    if reason=='non-native' then bot.ohaNativeSideLaneHandoff=false end
    if reason=='wrong-lane' then s.assigned=1 end
    if reason=='mid' then s.assigned=2 end
    if reason=='late-phase' then s.late=true end
    if reason=='negative' then s.now=-1 end
    if reason=='cutoff' then s.now=600 end
    if reason=='turbo' then s.turbo=true end
    if reason=='remote' then s.location=point(-1056,-6176) end
    if reason=='tier' then s.tier=2 end
    if reason=='other-building' then s.furthest={} end
    if reason=='base' then s.base=true end
    if reason=='ping' then s.ping,s.pingLane={time=s.now+99},3 end
    if reason=='alarm' then s.alarmLane=3 end
    if reason=='committed' then s.committed=true end
    assert(not exports.CanHandOrdinarySideDefenseToNative(bot,3)
        and exports.TestOrdinaryBid(bot,3)>0 and s.readiness==0,
        'outside the complete ordinary scope must not surrender defense: '..reason)
    config.TestSideLaneDefenseWalk,config.NativeSideLaneTaskHandoff=true,true
    bot.ohaNativeSideLaneHandoff=true
    s.location,s.tier,s.furthest=point(3000,-6379),nil,nil
    s.late,s.turbo,s.base,s.ping,s.pingLane,s.alarmLane,s.committed=nil,nil,nil,nil,nil,nil,nil
end
print('PASS: ordinary side defense bid and Think share qualified native handoff and preserve emergencies')

s.assigned,s.now=1,449.83
assert(exports.CanHandOrdinarySideDefenseToNative(bot,1) and exports.TestOrdinaryBid(bot,1)==0,
    'the same production scope and bid consumer work for the top assigned outer tower')
local ts=assert(io.open('typescript/bots/FunLib/aba_defend.ts','rb'))
local tsSource=ts:read('*a');ts:close()
assert(tsSource:find('export function CanHandOrdinarySideDefenseToNative(',1,true)
    and tsSource:find('ShouldYieldOrdinarySideDefense(bot, lane, "bid")',1,true)
    and tsSource:find('ShouldYieldOrdinarySideDefense(bot, lane, "think")',1,true),
    'the TypeScript source must retain both matching generated-Lua consumers without a build')
