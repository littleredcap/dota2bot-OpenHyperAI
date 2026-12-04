local function no() return false end
local function empty() return {} end
local function distance(unit, point) return math.abs(unit.x - point) end
local bounty1, bounty2, power1, power2 = 0, 1, 2, 3
local missing, available, unknown = 0, 1, 2

local function fixture()
    local state = {time=900, spots={ [bounty1]=-900, [bounty2]=600, [power1]=-5000, [power2]=5000 },
        status={[bounty1]=missing, [bounty2]=available, [power1]=missing, [power2]=missing}}
    local heroes = {{x=0,role=2}, {x=0,role=5}, {x=12500,role=4,human=true}}
    for slot, hero in ipairs(heroes) do
        hero.action, hero.orders = 1, {}
        hero.GetPlayerID = function() return slot end
        hero.GetTeam = function() return 2 end
        hero.IsAlive = function(self) return not self.dead end
        hero.IsBot = function(self) return not self.human end
        hero.GetLocation = function(self) return self.x end
        hero.GetMostRecentPing = function(self) return self.ping end
        hero.GetCurrentMovementSpeed = function() return 300 end
        hero.GetHealth = function() return 1100 end
        hero.GetCurrentActionType = function(self) return self.action end
        hero.GetActiveMode, hero.GetActiveModeDesire = function() return 0 end, function() return 0 end
        hero.GetLevel = function(self) return self.level or 30 end
        hero.GetAttackRange = function() return 600 end
        hero.GetAttackTarget = function(self) return self.attackTarget end
        hero.GetAssignedLane = function(self) return self.role == 2 and 2 or 3 end
        hero.GetNearbyLaneCreeps = function(self) return self.creeps or (self.wave and {{}} or {}) end
        hero.FindItemSlot = function(self) return self.bottle and 0 or -1 end
        hero.IsInvulnerable, hero.IsChanneling, hero.HasModifier = no, no, no
        hero.WasRecentlyDamagedByAnyHero, hero.WasRecentlyDamagedByTower = no, no
        hero.GetNearbyHeroes, hero.GetNearbyTowers, hero.GetNearbyCreeps = empty, empty, empty
        hero.Action_PickUpRune = function(self, id) self.action=2; table.insert(self.orders, {'pick', id}) end
        hero.Action_MoveToLocation = function(self, point) self.action=3; table.insert(self.orders, {'move', point}) end
        hero.Action_ClearActions = function(self) self.action=1; table.insert(self.orders, {'cancel'}) end
        hero.Action_MoveDirectly = function(self, point) table.insert(self.orders, {'wisdom', point}) end
    end
    local j = {IsCore=function(h) return h.role <= 3 end, IsValidHero=function(h) return h and h:IsAlive() end,
        CanLeaveLane=function(member) return member ~= state.stayOnLane end,
        GetHP=function(h) return h.hp or 1 end, GetMP=function() return 1 end,
        GetPosition=function(h) return h.role end, IsRetreating=function(h) return h.retreat end,
        GetEnemiesNearLoc=empty, GetLastSeenEnemiesNearLoc=function(p) return p == state.threat and {7} or {} end,
        GetLocationTowardDistanceLocation=function(h, p) return (h.x + p) / 2 end,
        IsInLaningPhase=function() return state.time < 600 end, GetLaningHoldTower=function(h) return h.hold end,
        GetLanePartner=function() end, IsPushing=no, IsGoingOnSomeone=no, IsDoingRoshan=no, IsDoingTormentor=no,
        IsDefending=no, IsMeepoClone=no, IsInTeamFight=no, IsThereCoreNearby=no, IsEarlyGame=no, IsLateGame=no,
        IsModeTurbo=no, HasPendingLaningLastHit=no,
        GetDistanceFromEnemyFountain=function() return 8000 end,
        CanNotUseAction=function(h, allowInvulnerable)
            return h.blocked or h:IsInvulnerable() and not allowInvulnerable
        end,
        IsValid=function(u) return u ~= nil end,
        IsInRange=function(a,b,radius) return math.abs(a.x-b.x) <= radius end,
        GetDistance=function(a,b) return math.abs(a-b) end,
        Utils={IsTeamPushingSecondTierOrHighGround=no, CountEnemyHeroesNear=function() return state.defend and 2 or 0 end}}
    local modes = {}
    for i=1,2 do
        local hero = heroes[i]
        local env = setmetatable({GetBot=function() return hero end, GetScriptDirectory=function() return 'bots' end,
            GetTeamPlayers=function() return {1,2,3} end, GetTeamMember=function(n) return heroes[n] end,
            GameTime=function() return state.time end, DotaTime=function() return state.time end,
            GetGameMode=function() return 0 end, GAMEMODE_1V1MID=1, GAMEMODE_MO=2,
            GetAncient=function() return {x=9000, GetLocation=function(self) return self.x end} end, GetTeam=function() return 2 end,
            GetTower=function() end, GetOpposingTeam=function() return 3 end,
            GetRuneStatus=function(id) return state.status[id] end, GetRuneType=function(id) return id == power1 and 8 or 0 end,
            GetRuneSpawnLocation=function(id)
                assert(type(id)=='number' and state.spots[id]~=nil, 'the client requires a valid integer rune location')
                return state.spots[id]
            end,
            GetUnitToLocationDistance=distance, IsLocationPassable=function() return true end,
            IsLocationVisible=function() return true end,
            Vector=function(x) return x end, Clamp=function(n,lo,hi) return math.max(lo,math.min(hi,n)) end,
            RemapValClamped=function(n,lo,hi,a,b) return a + (b-a)*math.max(0,math.min(1,(n-lo)/(hi-lo))) end,
            RUNE_BOUNTY_1=bounty1, RUNE_BOUNTY_2=bounty2, RUNE_POWERUP_1=power1, RUNE_POWERUP_2=power2,
            RUNE_STATUS_MISSING=missing, RUNE_STATUS_AVAILABLE=available, RUNE_STATUS_UNKNOWN=unknown, RUNE_WATER=8,
            TEAM_RADIANT=2, TEAM_DIRE=3, LANE_TOP=1, LANE_MID=2, LANE_BOT=3, BOT_MODE_NONE=0, BOT_ACTION_TYPE_IDLE=1,
            BOT_ACTION_TYPE_PICK_UP_RUNE=2, BOT_MODE_DESIRE_NONE=0, BOT_MODE_DESIRE_ABSOLUTE=1,
            BOT_MODE_DESIRE_MODERATE=0.5, BOT_MODE_DESIRE_HIGH=0.75
        }, {__index=_G})
        env.require = function(name)
            if name == 'bots/FunLib/jmz_func' then return j end
            if name == 'bots/FunLib/opening_rune' or name == 'bots/FunLib/bounty_pickup' then return setfenv(assert(loadfile(name .. '.lua')), env)() end
            return {}
        end
    dofile('tests/helpers/action_owner.lua')(env, j)
        local f=assert(io.open('bots/mode_rune_generic.lua','rb'))
        local code=f:read('*a');f:close()
        env.logic=setfenv(assert(loadstring(code..'\nreturn X')),env)()
        modes[i] = env
    end
    return state, heroes, modes, j
end

-- A nearby/scout candidate must not bypass the support's lane obligation.
do
    local s, h, m, j = fixture()
    s.time, h[1].x, s.stayOnLane = 210, -6500, h[2]
    assert(m[2].GetDesire() == 0, 'a confirmed rune must not bypass CanLeaveLane via the nearby candidate')
    m[2].Think()
    assert(#h[2].orders == 0, 'Think must agree with assignment')
    s.stayOnLane, h[2].creeps = nil, {{x=150}}
    assert(m[2].GetDesire() == 0, 'a support with no collector for the visible wave cannot leave')
    h[1].x, h[1].role = 150, 1
    j.GetLanePartner = function(member) if member == h[2] then return h[1] end end
    assert(m[2].GetDesire() > 0, 'a ready core can cover that same wave')
    h[2].ohaWaveClaim = {expires = s.time + 2}
    assert(m[2].GetDesire() == 0, 'the fallback cannot ignore an active wave claim')
    h[2].x = s.spots[bounty2] - 20
    j.HasPendingLaningLastHit = function(member) return member == h[2] end
    assert(m[2].GetDesire() == 0, 'a nearby pickup may not interrupt a pending last hit')
    j.HasPendingLaningLastHit = no
    assert(m[2].GetDesire() > 0, 'a confirmed rune within pickup range needs no departure')
    m[2].Think()
    assert(h[2].orders[1] and h[2].orders[1][1] == 'pick', 'the nearby exception really picks')
end

do
    local s, h, m = fixture()
    s.time, h[1].x, s.stayOnLane, s.status[bounty2] = 211, -6500, h[2], unknown
    assert(m[2].GetDesire() == 0, 'an early scout cannot bypass the same lane check')
end

local function order(hero, kind, target)
    local last = hero.orders[#hero.orders]
    assert(last and last[1] == kind and last[2] == target, 'expected ' .. kind .. ' ' .. tostring(target))
end

do
    local s, h, m = fixture()
    s.time, h[1].x = -50, -6500
    local opening = m[1].require('bots/FunLib/opening_rune')
    assert(opening.Walk(h[1], opening.Target(h[1])))
    order(h[1], 'move', s.spots[power1])
    m[1].Think()
    assert(#h[1].orders == 1, 'the mode shares the opening order issued outside mode arbitration')
end

do
    local s, h, m = fixture()
    s.time, h[1].x = -65, -6300
    h[1].IsInvulnerable = function() return true end
    assert(m[1].GetDesire() > 0.72, 'the opening rune starts at the fountain without waiting for spawn status')
    h[1].blocked = true
    m[1].Think()
    assert(#h[1].orders == 0, 'the pregame move still respects an unavailable action')
    h[1].blocked = false
    m[1].Think()
    order(h[1], 'move', s.spots[power1])
    assert(m[2].GetDesire() > 0.72)
    m[2].Think()
    order(h[2], 'move', s.spots[bounty2])
    s.time, h[1].x, h[2].x, h[2].role = -4, -5020, -4790, 2
    assert(m[1].GetDesire() > 0.72, 'hold the actual rune position through the last five seconds')
    m[1].Think()
    assert(#h[1].orders == 1, 'standing at the destination issues no random movement')
    s.time, s.status[power1], s.status[bounty2] = 0, available, missing
    h[1].IsInvulnerable = no
    assert(m[1].GetDesire() > 0.90 and m[2].GetDesire() == 0, 'the nearest assigned bot claims the first rune')
    m[1].Think()
    order(h[1], 'pick', power1)
    s.status[power1] = missing
    m[1].Think()
    order(h[1], 'cancel')
    h[1].rune.normal.location = nil
    m[1].Think()
    assert(#h[1].orders == 3, 'an uninitialized regular target causes no engine lookup or new order')
    assert(m[1].GetDesire() == 0, 'release the lane as soon as the rune is gone')
end

do
    local s, h, m = fixture()
    h[1].x, h[1].wave = 200, true
    assert(m[1].GetDesire() == 0 and m[2].GetDesire() == 0.78, 'an unoccupied nearby support collects the visible rune while mid takes the wave')
    m[2].Think()
    order(h[2], 'move', s.spots[bounty2])
    h[2].x = s.spots[bounty2] - 80
    assert(m[2].GetDesire() == 0.86, 'finish the nearby safe collection without relinquishing walking orders')
    m[2].Think()
    order(h[2], 'pick', bounty2)
    h[1].x, h[1].wave, s.status[bounty1] = -800, false, available
    assert(m[1].GetDesire() > 0 and m[2].GetDesire() > 0)
    m[1].Think(); m[2].Think()
    order(h[1], 'pick', bounty1); order(h[2], 'pick', bounty2)
    assert(#h[2].orders == 2, 'the second bot keeps its existing request')
    s.defend = true
    m[2].Think()
    order(h[2], 'cancel')
    assert(m[1].GetDesire() == 0, 'base defense preempts collection')
end

do
    local s, h, m = fixture()
    h[1].wave, h[2].x = true, s.spots[bounty2] - 20
    assert(m[2].GetDesire() == 0.86)
    m[2].Think()
    order(h[2], 'pick', bounty2)
    s.time = s.time + 1
    m[2].Think()
    assert(#h[2].orders == 1, 'give a still-pending pickup time to complete')
    s.time = s.time + 0.35
    m[2].Think()
    assert(#h[2].orders == 1, 'do not restart an observed pickup action')
    h[2].action = 1
    m[2].Think()
    order(h[2], 'pick', bounty2)
    for i=1,3 do
        s.time = s.time + 0.7
        h[2].action = 1
        m[2].Think()
    end
    assert(#h[2].orders == 2, 'idle status does not create an unlimited retry')
    s.time = s.time + 0.7
    m[2].Think()
    order(h[2], 'cancel')
    assert(h[2].ohaBountyTask == nil and (h[2].ohaBountyPickupBackoff[bounty2] or 0) > s.time)
    s.threat = s.spots[bounty2]
    m[2].Think()
    assert(#h[2].orders == 3)
end

do
    local s, h, m = fixture()
    s.time, s.status[bounty2], h[1].wave = 1442, unknown, true
    assert(m[2].GetDesire() == 0.70, 'check the near home spot soon after a scheduled spawn')
    h[2].wave = true
    assert(m[2].GetDesire() < 0.70, 'do not replace nearby wave duties with the scouting bonus')
    h[2].wave, s.threat = false, s.spots[bounty2]
    assert(m[2].GetDesire() == 0, 'recent enemy presence still vetoes the scout')
end

do
    local s, h, m, j = fixture()
    s.time, s.status[bounty2], h[1].wave = 176, missing, true
    h[1].role = 1
    assert(m[2].GetDesire() == 0, 'normal matches have no three-minute spawn')
    s.time = 236
    assert(m[2].GetDesire() == 0.70 and m[1].GetDesire() == 0)
    m[2].Think()
    order(h[2], 'move', s.spots[bounty2])
    h[2].x = s.spots[bounty2] - 70
    m[2].Think()
    assert(#h[2].orders == 1, 'wait at the nearby spawn without ordering a pickup before it exists')
    s.time, s.status[bounty2] = 241, available
    assert(m[2].GetDesire() == 0.86)
    m[2].Think()
    order(h[2], 'pick', bounty2)
    j.CanTakePostFightTrip = no
    assert(m[2].GetDesire() == 0, 'a rune does not take the last timely defender away')
end

do
    local s, h, m = fixture()
    s.time, s.spots[bounty2], s.status[bounty2], h[1].wave = 217, 4450, missing, true
    assert(m[2].GetDesire() == 0, 'no long pre-position before it would help')
    s.time, s.stayOnLane = 222, h[2]
    assert(m[2].GetDesire() == 0, 'a core still needing help vetoes the longer departure')
    s.stayOnLane, s.threat = nil, 2225
    assert(m[2].GetDesire() == 0, 'a longer departure respects known enemies on the way')
    s.threat = nil
    assert(m[2].GetDesire() == 0.76 and m[1].GetDesire() == 0,
        'an unoccupied support can leave early if the trip fits the real spawn')
    m[2].Think()
    order(h[2], 'move', s.spots[bounty2])
    h[2].x, s.time, s.status[bounty2] = 4350, 241, available
    assert(m[2].GetDesire() == 0.86)
    m[2].Think()
    order(h[2], 'pick', bounty2)
end

do
    local s, h, m, j = fixture()
    s.time, s.spots[bounty2], s.status[bounty2] = 225, 4450, missing
    h[1].role, h[1].x, h[2].x = 1, 300, 200
    h[1].wave, h[2].creeps = true, {{x=420}}
    j.GetLanePartner = function(member) return member == h[2] and h[1] or nil end
    assert(m[2].GetDesire() == 0.76, 'prepare for the home bounty while a healthy same-lane core can already collect the wave')
    h[2].creeps[1].x = 1080
    assert(m[2].GetDesire() == 0, 'stay when the partner cannot reach the wave')
    h[2].creeps[1].x, h[1].hp = 420, 0.60
    assert(m[2].GetDesire() == 0, 'do not leave a core in need of cover')
end

do
    local s, h, m, j = fixture()
    s.time, s.status[bounty2], h[1].x, h[1].level = 1265, missing, -6800, 17
    assert(m[1].GetDesire() > 0.8)
    m[1].Think()
    order(h[1], 'move', -7948.152344)
    j.CanTakePostFightTrip = no
    m[1].Think()
    order(h[1], 'cancel')
    assert(m[1].GetDesire() == 0, 'release a remote Wisdom order when defense needs the bot')
    j.CanTakePostFightTrip = nil
    h[1].ohaIdleReplanUntil = s.time + 1
    assert(m[1].GetDesire() == 0, 'an unstarted stalled shrine approach loses its claim')
end

do
    local s, h, m = fixture()
    h[1].role = 5
    assert(m[2].GetDesire() == 0 and m[1].GetDesire() > 0, 'both bots resolve an exact tie to the same collector')
    m[1].Think()
    order(h[1], 'move', s.spots[bounty2])
    h[2].x = 200
    assert(m[1].GetDesire() > 0 and m[2].GetDesire() == 0, 'a safe trip keeps the same owner when another bot becomes slightly closer')
    h[1].x = s.spots[bounty2] - 80
    m[1].Think()
    order(h[1], 'pick', bounty2)
    h[2].retreat, s.status[bounty1], s.status[bounty2] = true, available, missing
    assert(m[1].GetDesire() > 0)
    m[1].Think()
    assert(h[1].orders[#h[1].orders-1][1] == 'cancel', 'cancel the old pickup even after selection moved to the other spot')
    order(h[1], 'move', s.spots[bounty1])
    s.status[bounty1] = missing
    m[1].Think()
    order(h[1], 'cancel')
end

do
    local s, h, m = fixture()
    s.spots[bounty2], h[1].wave = 2200, true
    assert(m[2].GetDesire() > 0)
    m[2].Think()
    order(h[2], 'move', s.spots[bounty2])
    m[2].OnEnd()
    order(h[2], 'cancel')
    s.time = s.time + 0.5
    assert(m[2].GetDesire() == 0.81, 'resume a still-safe collection after a short interruption')
    s.threat = s.spots[bounty2]
    assert(m[2].GetDesire() == 0, 'a retained collection still loses to a new threat')
end

do
    local s, h, m = fixture()
    s.status[bounty1], s.status[bounty2] = unknown, unknown
    assert(m[2].GetDesire() > 0 and m[1].GetDesire() == 0)
    m[2].Think()
    order(h[2], 'move', s.spots[bounty2])
    h[2].x = s.spots[bounty2] - 80
    m[2].Think()
    order(h[2], 'cancel')
    assert(m[2].GetDesire() == 0 and m[1].GetDesire() == 0, 'nobody immediately rechecks an unconfirmed spot')
    s.status[bounty2] = available
    assert(m[2].GetDesire() > 0)
    m[2].Think()
    order(h[2], 'pick', bounty2)
    h[3].ping = {normal_ping=true, time=s.time, location=s.spots[bounty2]}
    m[2].Think()
    order(h[2], 'cancel')
    assert(m[1].GetDesire() == 0, 'respect the human claim')
end

do
    local s, h, m = fixture()
    s.spots[bounty1], s.spots[bounty2] = 700, -600
    s.status[bounty1], s.status[bounty2] = unknown, unknown
    assert(m[2].GetDesire() > 0)
    m[2].Think()
    order(h[2], 'move', s.spots[bounty1])
end

do
    local s, h, m = fixture()
    s.spots[bounty2], s.threat = 1600, 800
    assert(m[2].GetDesire() == 0 and m[1].GetDesire() == 0, 'avoid the unsafe midpoint despite a clear rune spot')
    s.threat, h[2].hp = nil, 0.25
    assert(m[1].GetDesire() > 0 and m[2].GetDesire() == 0, 'a healthy core can collect if the support needs to reset')
    s.time, h[2].hp, h[2].hold, h[1].wave = 185, 1, true, true
    assert(m[2].GetDesire() == 0 and m[1].GetDesire() == 0, 'do not vacate the side lane or a core last hit for a distant rune')
    s.status[power1], s.spots[power1], h[1].bottle = available, 40, true
    assert(m[1].GetDesire() > 0)
    m[1].Think()
    order(h[1], 'pick', power1)
end

do
    local s, h, m = fixture()
    s.time, h[1].x, h[2].x, h[2].level = 420, -7000, -100, 6
    assert(m[2].GetDesire() > 0)
    m[2].Think()
    order(h[2], 'move', s.spots[bounty2])
end
do
    local s, h, m = fixture()
    s.status[bounty1], s.spots[bounty1], s.spots[bounty2] = available, 100, 2300
    h[1].role, h[2].x = 5, -1500
    assert(m[1].GetDesire() > 0 and m[2].GetDesire() > 0)
    m[1].Think(); m[2].Think()
    order(h[1], 'move', s.spots[bounty2]); order(h[2], 'move', s.spots[bounty1])
end
print('PASS: independent bots assign, release and reassign bounty runes while preserving lane and objective duties')

do
    local s, h, m = fixture()
    s.time, s.spots[bounty2], s.status[bounty2] = 1210, 1450, unknown
    s.spots[bounty1] = -4000
    assert(m[2].GetDesire() > 0 and m[1].GetDesire() == 0, 'a free support can scout its unseen bounty a short walk away')
    m[2].Think()
    order(h[2], 'move', s.spots[bounty2])
    h[2].ohaWaveClaim = {expires = 1215}
    assert(m[2].GetDesire() == 0, 'a support already collecting a wave does not leave it to scout')
end

for _, clock in ipairs({549.43, 708.73}) do
    local s, h, m, j = fixture()
    s.time, h[1].x, h[2].x = clock, s.spots[bounty2] - 435, -4500
    local rival = {x=s.spots[bounty2]+940, GetPlayerID=function() return 8 end,
        GetCurrentMovementSpeed=function() return 300 end}
    j.GetEnemiesNearLoc = function(point, radius)
        return distance(rival, point) <= radius and {rival} or {}
    end
    j.GetLastSeenEnemiesNearLoc = function(point, radius)
        if s.otherRival then return {8, 9} end
        return distance(rival, point) <= radius and {8} or {}
    end
    j.GetVisibleThreatAt = function() return s.damage or 40, s.control end
    h[1].GetNearbyHeroes = function(_, _, hostile) return hostile and {rival} or {} end
    assert(m[1].GetDesire() == 0.86, '11:48: a safe short walk beats the one approaching rival to the home rune')
    m[1].Think()
    order(h[1], 'move', s.spots[bounty2])
    s.control = true
    assert(m[1].GetDesire() == 0, 'reachable control can cancel a committed short pickup')
    s.control, s.otherRival = false, true
    assert(m[1].GetDesire() == 0, 'do not race a rival past another recently seen enemy')
    s.otherRival, rival.x = false, s.spots[bounty2] + 180
    assert(m[1].GetDesire() == 0, 'the faster rival is already close enough to win')
    rival.x, h[1].x = s.spots[bounty2] + 840, s.spots[bounty2]
    assert(m[1].GetDesire() == 0.86)
    m[1].Think()
    order(h[1], 'pick', bounty2)
end

do
    local s, h, m = fixture()
    s.time, s.spots[bounty1], s.spots[bounty2], s.status[bounty2] = 940, -5000, 1600, unknown
    h[1].x = -6500
    assert(m[2].GetDesire() == 0.70, 'a free support can scout the home rune early')
    m[2].Think()
    order(h[2], 'move', s.spots[bounty2])
    assert(h[2].ohaBountyTask.expires >= 963, 'the trip lasts through the upcoming spawn')
    s.time, h[2].x = 948, s.spots[bounty2] - 80
    assert(m[2].GetDesire() == 0.76, 'arriving early keeps the safe assignment through the spawn')
    m[2].Think()
    s.time, s.status[bounty2] = 961, available
    assert(m[2].GetDesire() == 0.86)
    m[2].Think()
    order(h[2], 'pick', bounty2)
    s.threat = s.spots[bounty2]
    assert(m[2].GetDesire() == 0, 'a new threat can cancel even a retained trip')
end

do
    local s, h, m = fixture()
    s.time, s.spots[bounty1], s.spots[bounty2], s.status[bounty2] = 944, -5000, 4450, unknown
    h[1].x, h[2].role = -6500, 3
    assert(m[2].GetDesire() == 0.76, 'start the safe walk to the next home bounty before it spawns')
    m[2].Think()
    order(h[2], 'move', s.spots[bounty2])
    s.time, h[2].x = 960.5, 2750
    assert(m[2].GetDesire() == 0.76, 'an assigned core can finish its safe walk while the new rune status is unknown')
    m[2].Think()
    order(h[2], 'move', s.spots[bounty2])
    s.time, h[2].x = 961, 4395
    m[2].Think()
    assert(#h[2].orders == 2, 'hold the prepared position briefly for the actual status update')
    s.time, s.status[bounty2] = 962, available
    assert(m[2].GetDesire() == 0.86)
    m[2].Think()
    order(h[2], 'pick', bounty2)
    s.status[bounty2] = missing
    assert(m[2].GetDesire() == 0, 'release the rune when the visible spot is empty')
end

do
    local s, h, m = fixture()
    s.time, s.spots[bounty1], s.spots[bounty2], s.status[bounty2] = 961, -5000, 1600, unknown
    h[1].x = -6500
    h[2].ohaBountyChecked = {spot=bounty2, time=951}
    assert(m[2].GetDesire() > 0, 'the previous spawn check does not suppress a new rune')
    h[2].ohaBountyChecked.time = 960
    assert(m[2].GetDesire() == 0, 'avoid repeated checks in the same spawn window')
end

do
    local s, h, m = fixture()
    h[2].x = -1000
    assert(m[1].GetDesire() > 0 and m[2].GetDesire() == 0)
    m[1].Think()
    order(h[1], 'move', s.spots[bounty2])
    for _ = 1, 5 do
        s.time = s.time + 1
        m[1].GetDesire()
        m[1].Think()
    end
    order(h[1], 'cancel')
    assert(m[1].GetDesire() == 0, 'release the collector that is stationary outside pickup range')
    assert(m[2].GetDesire() > 0, 'another bot can take the same still-available rune')
    m[2].Think()
    order(h[2], 'move', s.spots[bounty2])
end

do
    local s, h, m = fixture()
    h[2].x = -1000
    assert(m[1].GetDesire() > 0)
    m[1].Think()
    for step = 1, 6 do
        s.time = s.time + 1
        h[1].x = -step * 50
        m[1].GetDesire()
        m[1].Think()
        order(h[1], 'move', s.spots[bounty2])
    end
    h[1].x = s.spots[bounty2] - 100
    s.time = s.time + 1
    assert(m[1].GetDesire() > 0, 'a detour that actually moves is not a stalled route')
    m[1].Think()
    order(h[1], 'pick', bounty2)
end

do
    local s, h, m = fixture()
    h[2].x = -1000
    m[1].GetDesire()
    m[1].Think()
    h[1].blocked, s.time = true, s.time + 8
    m[1].Think()
    h[1].blocked = false
    m[1].GetDesire()
    m[1].Think()
    order(h[1], 'move', s.spots[bounty2])
    assert(m[1].GetDesire() > 0, 'unavailable action time is not a persistent blocked path')
end
do
    local s, h, m = fixture()
    h[1].role, h[1].x, h[2].x = 4, -1200, -1700
    assert(m[1].GetDesire() > 0 and m[2].GetDesire() == 0)
    m[1].Think()
    order(h[1], 'move', s.spots[bounty2])
    s.time, h[2].x = s.time + 1, -600
    assert(m[1].GetDesire() > 0 and m[2].GetDesire() == 0,
        'the moving collector keeps a modest preference instead of thrashing')
    m[1].OnEnd()
    order(h[1], 'cancel')
    assert(m[1].GetDesire() == 0 and m[2].GetDesire() > 0,
        'a canceled route cannot keep its active-trip priority over the faster free collector')
    m[2].Think()
    order(h[2], 'move', s.spots[bounty2])
    h[2].x = s.spots[bounty2] - 80
    m[2].GetDesire()
    m[2].Think()
    order(h[2], 'pick', bounty2)
end

do
    local s, h, m = fixture()
    h[1].x, h[2].x = s.spots[bounty2] - 70, -6500
    local start = s.time
    m[1].GetDesire()
    m[1].Think()
    order(h[1], 'pick', bounty2)
    for i = 1, 2 do
        s.time, h[1].action = start + i * 0.33, 1
        m[1].GetDesire()
        m[1].Think()
    end
    assert(#h[1].orders == 1, 'do not reissue a pickup every callback while the same rune stays available')
    m[1].OnEnd()
    order(h[1], 'cancel')
    s.time = start + 0.70
    m[1].GetDesire()
    m[1].Think()
    assert(#h[1].orders == 2, 'mode churn cannot bypass the recently issued same-spot pickup cooldown')
    s.time = start + 1.40
    m[1].GetDesire()
    m[1].Think()
    order(h[1], 'pick', bounty2)
    assert(#h[1].orders == 3, 'one retry remains eligible after mode churn')
end

do
    local s, h, m = fixture()
    h[1].x, h[2].x = s.spots[bounty2] - 70, -6500
    local start = s.time
    m[1].GetDesire()
    m[1].Think()
    order(h[1], 'pick', bounty2)
    s.time = start + 0.50
    m[1].OnEnd()
    order(h[1], 'cancel')
    s.time = start + 4.10
    assert(m[1].GetDesire() > 0)
    m[1].Think()
    order(h[1], 'pick', bounty2)
    assert(#h[1].orders == 3, 'the only free collector can retry after a valid interruption exceeds four wall-clock seconds')
    s.time, h[1].action = start + 7.70, 2
    m[1].GetDesire()
    m[1].Think()
    assert(#h[1].orders == 3, 'briefly preserve a still-active engine pickup at the ordinary stall deadline')
    s.time = start + 9.70
    m[1].GetDesire()
    m[1].Think()
    order(h[1], 'cancel')
    assert(h[1].ohaBountyPickupBackoff[bounty2] > s.time, 'a permanently stuck engine action is still bounded')
end

do
    local s, h, m = fixture()
    h[1].x, h[2].x = s.spots[bounty2] - 70, -6500
    local start = s.time
    m[1].GetDesire()
    m[1].Think()
    s.time = start + 0.10
    m[1].OnEnd()
    s.time = start + 12.10
    m[1].GetDesire()
    m[1].Think()
    assert(#h[1].orders == 2 and h[1].ohaBountyPickupBackoff[bounty2] > s.time,
        'old interrupted attempts cannot extend past their absolute budget')
end

print('PASS: release a stationary bounty approach without canceling moving, interrupted, or pickup orders')

do
    local s, h, m, j = fixture()
    h[1].role, h[1].x, h[2].x = 4, s.spots[bounty2] - 200, s.spots[bounty2] - 750
    assert(m[1].GetDesire() > 0 and m[2].GetDesire() == 0, 'the nearer eligible support wins')
    m[1].Think()
    order(h[1], 'move', s.spots[bounty2])
    assert(h[1].ohaBountyTask ~= nil, 'exercise a retained trip, not just a fresh assignment')
    h[1].ohaIdleRecoveryUntil = s.time + 15
    assert(m[1].GetDesire() == 0 and m[2].GetDesire() == 0.78,
        'a recovering holder must not reserve the visible bounty against an eligible teammate')
    m[1].Think()
    order(h[1], 'cancel')
    j.CanTakePostFightTrip = function(member) return member ~= h[2] end
    assert(m[2].GetDesire() == 0, 'do not reassess a required defender as free')
    j.CanTakePostFightTrip = nil
    assert(m[2].GetDesire() == 0.78)
    m[2].Think()
    order(h[2], 'move', s.spots[bounty2])
    h[2].x = s.spots[bounty2] - 80
    assert(m[2].GetDesire() == 0.86)
    m[2].Think()
    order(h[2], 'pick', bounty2)
end

for _, impediment in ipairs({'root', 'teleport'}) do
    local s, h, m = fixture()
    h[1].role, h[1].x, h[2].x = 4, s.spots[bounty2] - 200, s.spots[bounty2] - 750
    h[1].IsRooted = function() return impediment == 'root' end
    h[1].HasModifier = function(_, name) return impediment == 'teleport' and name == 'modifier_teleporting' end
    assert(m[1].GetDesire() == 0 and m[2].GetDesire() == 0.78,
        'an immobilized ally out of pickup range must not reserve a bounty: ' .. impediment)
    h[1].x = s.spots[bounty2] - 80
    assert(m[1].GetDesire() == 0.86 and m[2].GetDesire() == 0, 'an otherwise legal in-range pickup is not a walk')
    m[1].Think()
    order(h[1], 'pick', bounty2)
end
print('PASS: reassign a visible bounty from a recovering or immobilized collector without diverting defense')

do
    local b = dofile('bots/FunLib/bounty_pickup.lua')
    local s, outcome = b.Step(nil, 10, true, false, true)
    assert(outcome == 'submit')
    s, outcome = b.Step(s, 10.8, nil, false, true)
    assert(s.orders == 1 and outcome == 'await-receipt', 'fog does not confirm the pickup')
    s, outcome = b.Step(s, 11.5, true, true, true)
    assert(outcome == 'pending-engine-action')
    s, outcome = b.Step(s, 11.8, false, false, true)
    assert(not s and outcome == 'status-changed', 'do not claim a personal pickup from spot status')
    s, outcome = b.Step(s, 11.9, true, false, true)
    assert(s.orders == 1 and outcome == 'submit', 'newly observed rune starts a new episode')
end
print('PASS: a seen spot transition resets the bounded pickup budget; unknown status does not')

do
    local s,h,m = fixture()
    s.time, h[1].x, h[2].x = 421, -7900, -7000
    h[1].level, h[2].level = 30, 10
    assert(m[2].GetDesire() >= 0.9, 'a level-30 closest bot must not reserve Wisdom')
    m[2].Think()
    order(h[2], 'move', -7948.152344)
end

do
    local s,h,m,j = fixture()
    s.time, h[1].x, h[2].x = 421, -7900, -7000
    h[1].level, h[2].level = 10, 10
    j.IsDefending=function(hero) return hero == h[1] end
    h[1].GetActiveModeDesire=function() return 0.9 end
    assert(m[2].GetDesire() >= 0.9, 'an engaged defender cannot lock the shrine')
    j.IsDefending=no
    m[2].Think()
    assert(#h[2].orders==0, 'the executor must recheck a changed assignment before moving')
    assert(m[1].GetDesire() >= 0.9)
    m[1].Think()
    order(h[1], 'move', -7948.152344)
end

do
    local s,h,m = fixture()
    s.time, h[1].x, h[2].x = 421, -7900, -7000
    h[1].level, h[2].level = 10, 10
    h[1].IsRooted=function() return true end
    assert(m[2].GetDesire() >= 0.9, 'a rooted candidate cannot reserve Wisdom')
    h[3].x=-7948
    assert((m[2].GetDesire() or 0) < 0.9, 'respect the nearby human before dispatch')
end
print('PASS: Wisdom uses one eligibility rule for assignment, voting and revalidation')

-- During lanes an unoccupied core is still a laner, not a bounty courier.
for _, role in ipairs({1,2,3}) do
    local s,h,m=fixture()
    s.time,s.spots[bounty1]=549.43,-10000
    h[1].role,h[1].x,h[2].x=role,-101,-900
    assert(m[1].GetDesire()==0 and m[2].GetDesire()>0,
        'a 701-unit lane core must leave the routine bounty trip to an eligible support')
    assert(#h[1].orders==0 and #h[2].orders==0,'role allocation remains read-only')
    s.stayOnLane=h[2]
    assert(m[1].GetDesire()==0 and m[2].GetDesire()==0,
        'an unavailable support does not automatically send a distant core or abandon its protected lane')
    s.stayOnLane=nil
    assert(m[2].GetDesire()>0,'the newly available support receives a fresh selected vote')
    m[1].Think();m[2].Think()
    assert(#h[1].orders==0 and #h[2].orders==1 and h[2].orders[1][1]=='move',
        'only the assigned eligible support executes the routine trip')
end

do
    local s,h,m,j=fixture()
    s.time,s.spots[bounty1],h[1].x,h[2].x=549.43,-10000,500,-6500
    assert(m[1].GetDesire()>0,'a core already beside the available bounty retains a local exception')
    j.HasPendingLaningLastHit=function(member) return member==h[1] end
    m[1].Think()
    assert(#h[1].orders==0,'a new native last-hit commitment after the local vote prevents pickup')
    j.HasPendingLaningLastHit=no
    assert(m[1].GetDesire()>0)
    m[1].Think()
    assert(h[1].orders[1][1]=='pick' and h[1].orders[1][2]==bounty2,
        'the same eligible local exception still executes once the real last hit clears')
end

do
    local s,h,m=fixture()
    s.time,s.spots[bounty1],h[1].x,h[2].x,s.status[bounty2]=477,-10000,500,-6500,missing
    h[1].role=1
    assert(m[1].GetDesire()==0,'a lane core does not turn the local exception into pre-spawn scouting')
end
print('PASS: lane bounties use supports, with protected local core and safe contested exceptions')

do
    local s,h,m,j=fixture()
    s.time,h[1].x,h[2].x=421,-7000,-6500
    h[1].level,h[2].level=10,10
    j.HasPendingLaningLastHit=function(member)return member==h[1]end
    assert(m[1].GetDesire()==0 and m[2].GetDesire()>=.9,
        'both bot views must release a protected Wisdom collector and elect an executable alternative')
    m[2].Think();order(h[2],'move',-7948.152344)
    j.HasPendingLaningLastHit=no
    assert(m[1].GetDesire()>=.9,'normal Wisdom assignment resumes after the necessary shot releases')
end

do
    local s,h,m,j=fixture()
    s.time,h[1].x=421,-7000;h[1].level=10
    assert(m[1].GetDesire()>=.9)
    h[1].rune.wisdom[7].time=s.time;h[1].rune.location=-7948.152344
    j.HasPendingLaningLastHit=function(member)return member==h[1]end
    assert(m[1].GetDesire()==0,'the recent-Wisdom cached bid cannot bypass a new pending last hit')
    m[1].Think()
    assert(#h[1].orders==0,'the cached path cannot submit or clear an action after protection appears')
    j.HasPendingLaningLastHit=no
    assert(m[1].GetDesire()==1,'the same short Wisdom receipt remains usable after actual shot protection ends')
end

do
    local s,h,m,j=fixture()
    s.time,h[1].x,h[2].x=421,-7000,-6500;h[1].level,h[2].level=10,10
    h[1].attackTarget={IsCreep=function()return true end}
    j.IsFinishingLaningAttack=function(member)return member==h[1]end
    assert(m[1].GetDesire()==0 and m[2].GetDesire()>=.9,
        'a native necessary creep swing without a Lua pending receipt also releases Wisdom assignment')
    j.IsFinishingLaningAttack=no
    assert(m[1].GetDesire()>=.9,'a stale native target without a finishing swing grants no reservation')
    h[3].x=-7940
    j.HasPendingLaningLastHit=function(member)return member==h[3]end
    assert(m[1].logic.GetWisdomAlly(-7948.152344)==h[3],
        'script shot qualification cannot revoke an existing nearby human reservation')
end

do
    local s,h,m,j=fixture()
    s.time,h[1].x,h[2].x=421,0,300
    j.HasPendingLaningLastHit=function(member)return member==h[1]end
    assert(not m[1].logic.IsTheClosestAlly(h[1],0) and m[2].logic.IsTheClosestAlly(h[2],0),
        'a protected river collector must not block the other executable nearest bot')
    j.HasPendingLaningLastHit=no
    assert(m[1].logic.IsTheClosestAlly(h[1],0),'ordinary distance ownership returns after the shot')
end

for _,clock in ipairs({480,539,839.9,840,900})do
    local s,h,m=fixture()
    s.time,h[1].x=clock,-7000;h[1].level=10
    local cycle=math.floor(clock/420)*7
    assert(m[1].logic.GetCurrentWisdomTime()==cycle,
        'a callback skipped during the spawn minute must still discover the current Wisdom cycle')
    assert(m[1].GetDesire()>=.9 and h[1].rune.wisdom[cycle],
        'the current unclaimed Wisdom remains executable after delayed eligibility')
end
print('PASS: rune assignment and actual dispatch preserve necessary shots and delayed Wisdom eligibility')

do
    local s,h,m=fixture()
    s.time,s.spots[bounty1],h[1].x=549.43,-10000,-6500
    assert(m[2].GetDesire()>0,'support vote has an eligible routine trip')
    h[2].role=1
    m[2].Think()
    assert(#h[2].orders==0,'selected Think rechecks the role gate before a stale distant-core move')
end
