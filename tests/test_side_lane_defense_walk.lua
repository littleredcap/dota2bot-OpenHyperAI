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
    GetFurthestBuildingOnLane=function() return {tower,nil,1} end,
    ShouldDefend=no,
}
local env = setmetatable({
    ____exports=exports, jmz=J, Customize={TestSideLaneDefenseWalk=false},
    Lane={Top=1,Mid=2,Bot=3}, nTeam=2, PING_DELTA=5,
    BotMode={None=0}, BotModeDesire={None=0}, SEARCH_RANGE_DEFAULT=1600,
    IsBaseThreatActive=no, IsValidBuildingTarget=J.IsValidBuilding,
    DotaTime=function() return s.now end, GameTime=function() return s.now+100 end,
    GetPrimaryTowerSiege=function() return s.alarmLane end,
    GetLaneFrontLocation=function() return towerPoint end,
    getDefendState=function() return {distanceToLane={},nInRangeEnemy={},nInRangeAlly={}} end,
    GetUnitToLocationDistance=function(actor, loc) return distance(actor:GetLocation(), loc) end,
    add=function(p,q) return point(p.x+q.x,p.y+q.y) end,
    __TS__ArrayForEach=function() end, __TS__ObjectKeys=function() return {} end,
}, {__index=_G})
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
