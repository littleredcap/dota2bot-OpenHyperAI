local P = dofile('bots/FunLib/lane_teleport_policy.lua')
do
    local f=assert(io.open('bots/FunLib/jmz_func.lua','rb'));local src=f:read('*a');f:close()
    local a=assert(src:find('function J.GetHighGroundResponseTeleport(',1,true))
    local z=assert(src:find('-- Explicit, conservative roster knowledge.',a,true))
    local bot={GetCurrentMovementSpeed=function()return 300 end,GetLocation=function()return -10000 end,
        WasRecentlyDamagedByAnyHero=function()return false end}
    local first={GetLocation=function()return 1000 end}
    local second={GetLocation=function()return 1400 end}
    local j={Customize={TestDefenseTPHandoff=true},GetHP=function()return 1 end,
        CanCommitToLaneTeleport=function()return true end,IsValidBuilding=function()return true end,
        AdjustLocationWithOffsetTowardsFountain=function(p,d)return p-d end,
        GetLocationToLocationDistance=function(p,q)return math.abs(p-q)end,
        GetDefenseTeleportActionDelay=function(_,point)return point==760 and 6.5 or 4.5 end,
        CanHoldDefenseLandingUntilArrival=function()return true end}
    local env=setmetatable({J=j,GetUnitToLocationDistance=function(b,p)return math.abs(b:GetLocation()-p)end,
        GetHighGroundPathThreats=function()return{}end,IsLocationPassable=function()return true end,
        HighGroundSegmentClear=function()return true end},{__index=_G})
    setfenv(assert(loadstring(src:sub(a,z-1))),env)()
    local point,anchor=j.GetHighGroundResponseTeleport(bot,0,{first,second})
    assert(anchor==second and point==1160,
        'anchor choice must compare fresh stacking channel budgets rather than fixed four-second estimates')
    j.Customize.TestDefenseTPHandoff=false
    assert(select(2,j.GetHighGroundResponseTeleport(bot,0,{first,second}))==first,
        'the off switch retains the old anchor choice')
end
assert(P.DefenseChannel(0)==4.5 and P.DefenseChannel(1)==6.5 and P.DefenseChannel(2)==7,
    'ordinary defense uses one stacking channel allowance without extending a task deadline')
assert(P.RecentTeleport(100,75.01) and not P.RecentTeleport(100,75) and not P.RecentTeleport(100,101),
    'recent teleport timing expires at the mechanic window and rejects future observations')
do
    local f=assert(io.open('bots/FunLib/jmz_func.lua','rb'));local src=f:read('*a');f:close()
    local a=assert(src:find('function J.GetDefenseTeleportActionDelay(',1,true))
    local z=assert(src:find('function J.CanTakeLaneDefenseTeleport(',a,true))
    local function scene()
        local s={now=100,incoming={},reads=0}
        local scroll={IsNull=function()return false end,GetName=function()return 'item_tpscroll'end}
        local bot={GetTeam=function()return 2 end,GetPlayerID=function()return 0 end,
            HasModifier=function()return s.teleporting==true end}
        local one={GetPlayerID=function()return 1 end,GetCurrentActiveAbility=function()return scroll end}
        local two={GetPlayerID=function()return 2 end,GetCurrentActiveAbility=function()return scroll end}
        s.members={bot,one,two}
        local j={Customize={TestDefenseTPHandoff=true},GetLocationToLocationDistance=function(p,q)return math.abs(p-q)end}
        local env=setmetatable({J=j,LaneTeleportPolicy=P,DotaTime=function()return s.now end,
            GetTeamPlayers=function()s.reads=s.reads+1;return{0,1,2}end,
            GetTeamMember=function(i)return s.members[i]end,
            GetTeamForPlayer=function(id)return id<5 and 2 or 3 end,
            GetIncomingTeleports=function()return s.incoming end},{__index=_G})
        setfenv(assert(loadstring(src:sub(a,z-1))),env)()
        function s:delay()return j.GetDefenseTeleportActionDelay(bot,6000)end
        return s,bot,one,two,j
    end
    local s,b,one,two,j=scene()
    assert(s:delay()==4.5,'no known preceding scroll keeps the original allowance')
    one.ohaRecentTeleport={time=99,landing=6000}
    assert(s:delay()==6.5,'an actual recent same-destination allied submission raises the channel budget')
    s.incoming={{playerid=1,location=6000,time_remaining=2},{playerid=0,location=6000,time_remaining=3},
        {playerid=7,location={},time_remaining=3}}
    assert(s:delay()==6.5,'memo plus incoming counts one actor once, without reading enemy or self geometry')
    two.ohaRecentTeleport={time=99,landing=6000}
    assert(s:delay()==7,'a second distinct known actor contributes the next stacking increment')
    local s,b,one,two=scene()
    one.ohaRecentTeleport={time=75,landing=6000}
    two.ohaRecentTeleport={time=101,landing=6000}
    assert(s:delay()==4.5,'expired and future timing observations create no penalty')
    one.ohaRecentTeleport={time=99,landing=9000}
    assert(s:delay()==4.5,'a different destination is not a same-location stack')
    local s,b=scene()
    b.ohaRecentTeleport={time=99,landing=6000}
    assert(s:delay()==6.5,'an earlier own scroll also contributes when a later scroll becomes available')
    s.teleporting=true
    assert(s:delay()==4.5,'the current own channel is not invented as a preceding extra cast')
    local s,b,one,two,j=scene()
    s.incoming={{playerid=1,location=6000,time_remaining=2}}
    assert(s:delay()==6.5,'a publicly identified allied scroll channel can supply an observation without Lua memo sharing')
    s.incoming={};s.now=110
    assert(s:delay()==6.5,'an observed completed channel still has a recent stacking cost')
    s.now=125
    assert(s:delay()==4.5,'observed history expires without a new channel or a task lease')
    local s,b,one,two,j=scene()
    one.GetCurrentActiveAbility=function()return{IsNull=function()return false end,GetName=function()return 'furion_teleportation'end}end
    s.incoming={{playerid=1,location=6000,time_remaining=2}}
    assert(s:delay()==4.5,'a different teleport ability is not invented as a scroll stack')
    j.Customize.TestDefenseTPHandoff=false;s.reads=0
    assert(j.GetDefenseTeleportActionDelay(b,6000,4)==4 and s.reads==0,'disabled pilot retains the original caller allowance without new reads')
end
local function test(expected, changes)
    local f = { observed = true, pressure = true, arrival = 5, timeToFall = 15 }
    for key, val in pairs(changes) do f[key] = val end
    local allowed, reason = P.Defense(f)
    assert(reason == expected, 'expected ' .. expected .. ', got ' .. tostring(reason))
    assert(allowed == (expected == 'live-defense'))
end
test('no-live-pressure', { observed = false })
test('no-live-pressure', { pressure = false })
test('too-late', { arrival = 11 })
test('too-late', { timeToFall = 6 })
test('already-covered', { covered = true })
test('live-defense', { covered = true, secondNeeded = true, urgent = true })
test('keep-source-wave', { sourceValuable = true })
test('live-defense', { sourceValuable = true, urgent = true })
test('avoid-reversal', { reversing = true })
test('live-defense', { reversing = true, urgent = true })
test('live-defense', {})
local returnTrip = { started = true, fromBase = true, healthy = true, safeAnchor = true,
    distance = 5900, minimum = 4600 }
assert(P.ReturnToLane(returnTrip), 'healthy respawn can TP to its own protected tower')
for _, field in ipairs({'started', 'fromBase', 'healthy', 'safeAnchor'}) do
    returnTrip[field] = false
    assert(not P.ReturnToLane(returnTrip), field .. ' must be true')
    returnTrip[field] = true
end
returnTrip.distance = 2100
assert(not P.ReturnToLane(returnTrip), 'nearby tower is not worth a scroll')

local late = P.ActionETA(5, 1100, 250, 300)
assert(not P.CoversDeadline(late, 6), 'a channel landing 1100 away cannot cover a tower falling in 6s')
assert(P.CoversDeadline(P.ActionETA(2, 450, 450, 300), 6), 'a timely channel still prevents duplicate response')
local candidates = {{id = 1, canClear = true, arrival = 9}}
assert(not P.TimelyClearer(candidates, 5), 'do not reserve a clearer that misses the first deadline')
candidates[1].arrival = 6
assert(P.TimelyClearer(candidates, 8).id == 1, 'the same unclaimed clearer can cover the second lane')
candidates[1].arrival = 4
assert(P.TimelyClearer(candidates, 5).id == 1, 'when reachable, the most urgent lane still receives the clearer')

print('PASS: lane TP rejects empty/covered/late trips and preserves actionable defense.')

do
    local sourceFile = assert(io.open('bots/ability_item_usage_generic.lua', 'rb'))
    local code = sourceFile:read('*a')
    sourceFile:close()
    local function section(first, last)
        local start = assert(code:find(first, 1, true))
        return code:sub(start, assert(code:find(last, start, true)) - 1)
    end
    local function yes() return true end
    local function no() return false end
    local function zero() return 0 end
    local function empty() return {} end
    local function position(x)
        return {x = x, y = 0, GetLocation = function(self) return self end}
    end
    local function distance(a, b) return math.abs(a.x - b.x) end
    local localTower, remoteTower, landing = position(0), position(8000), position(5400)
    local bot, creep, ally, enemy = position(180), position(813), position(8120), position(8150)
    local remote = {underAttack = false, heroAttacking = false, towerHP = 0.8, damageRate = 0}
    local localThreat = {towerHP = 0.15, damageRate = 25}
    local defending = {waveClearLane = 2, waveClearTeleport = landing, waveClearTower = remoteTower}
    local hp, damage, covered, fight, planning, allowed = 0.95, 0, false, true, true, true
    localTower.GetTeam, localTower.GetHealth = function() return 2 end, function() return 300 end
    localTower.GetUnitName = function() return 'npc_dota_goodguys_tower1_bot' end
    remoteTower.GetHealth = function() return 1600 end
    bot.GetAttackRange, bot.GetHealth = function() return 400 end, function() return hp * 1000 end
    bot.GetNearbyLaneCreeps = function(_, radius) return distance(bot, creep) <= radius and {creep} or {} end
    bot.GetActiveMode, bot.GetActiveModeDesire = function() return 12 end, function() return 0.9 end
    bot.IsDisarmed, bot.WasRecentlyDamagedByAnyHero, bot.IsRooted, bot.HasModifier = no, no, no, no
    bot.GetNearbyTowers = empty
    bot.ohaOuterTowerHoldUntil = 990
    creep.GetAttackTarget = function() return localTower end
    ally.IsDisarmed, ally.GetAttackRange = no, bot.GetAttackRange
    ally.GetAttackTarget = function() return covered and creep or nil end
    ally.WasRecentlyDamagedByHero = function(_, hero) return hero == enemy and fight end
    enemy.WasRecentlyDamagedByHero = no
    local j = {
        CanTakeLaneDefenseTeleport = function() return allowed end,
        IsValidBuilding = function(unit) return unit == localTower or unit == remoteTower end,
        GetHP = function() return hp end, GetMP = function() return 1 end,
        IsValid = function(unit) return unit == creep and not creep.hidden end, IsValidHero = yes,
        IsInRange = function(a, b, r) return distance(a, b) <= r end,
        CanBeAttacked = yes, IsRetreating = no, IsInLaningPhase = no, IsDefending = yes,
        IsDoingRoshan = no, GetShrapnelEscapeLocation = function() end, GetAllyCount = zero,
        IsItemAvailable = function() end, CanCommitToLaneTeleport = yes, ShouldKeepLaningWave = no,
        GetPostFightDuty = function()
            if not planning then return 'clear', {lane = 2, building = remoteTower, primary = {teleport = landing}} end
        end,
        GetVisibleThreatAt = function() return damage, false end,
        VectorTowards = function(a, _, stride) return position(a.x + stride) end,
        GetAlliesNearLoc = function(p, r) return distance(ally, p) <= r and {ally} or {} end,
        GetEnemiesNearLoc = function(p, r) return distance(enemy, p) <= r and {enemy} or {} end,
        GetOuterTowerThreat = function(tower) return tower == localTower and localThreat or remote end,
        IsHighGroundResponseThreat = no, CanHoldDefenseLandingUntilArrival = yes,
    }
    local env = setmetatable({
        bot = bot, team = 2, J = j, X = {ConsiderItemDesire = {}, GetNumHeroWithinRange = zero},
        LANE_TOP = 1, LANE_MID = 2, LANE_BOT = 3, DotaTime = function() return 979 end,
        GetAncient = function() end, GetUnitToLocationDistance = distance, GetUnitToUnitDistance = distance,
        IsLocationVisible = yes, IsLocationPassable = yes, BOT_ACTION_DESIRE_NONE = 0, BOT_ACTION_DESIRE_ABSOLUTE = 1,
    }, {__index = _G})
    local guards = section('function X.CanTeleportForTowerDefense(', 'function X.CanTeleportToFarm(')
    local item = section('X.ConsiderItemDesire["item_tpscroll"] = function', 'if bot:GetLevel() > 12 and')
    local legacyStart = assert(code:find('if not highGroundResponse and not postFightDuty and J.IsDefending( bot )', 1, true))
    local legacyEnd = assert(code:find('if not laning and not highGroundResponse and not midCover and J.IsPushing( bot )', legacyStart, true))
    env.BOT_MODE_DESIRE_MODERATE = 0.5
    env.GetAmountAlongLane = function() return {distance = 8000, amount = 0} end
    env.GetLaneFrontAmount = function() return 1 end
    env.X.GetDefendTPLocation = function() return landing, remoteTower end
    local legacy = code:sub(legacyStart, legacyEnd - 1)
    setfenv(assert(loadstring(guards .. item .. legacy .. 'return BOT_ACTION_DESIRE_NONE end')), env)()
    local tp = env.X.ConsiderItemDesire.item_tpscroll
    for _, planned in ipairs({true, false}) do
        planning, bot._defend = planned, planned and defending or nil
        assert(tp() == 0, 'keep the reachable siege attacker despite a fight far beyond the landing')
        creep.hidden = true
        local desire, loc, _, reason = tp()
        assert(desire == 1 and loc == landing and reason == (planned and 'planned-lane-defense:2' or 'post-fight-cover'))
        creep.hidden = false
    end
    -- The scroll callback must recheck a destination even when the lane
    -- planner/cached assignment approved it before the visible group advanced.
    local advancing = false
    local helperFile = assert(io.open('bots/FunLib/jmz_func.lua', 'rb'))
    local helperSource = helperFile:read('*a')
    helperFile:close()
    local helperStart = assert(helperSource:find('function J.CanHoldDefenseLandingUntilArrival(', 1, true))
    local helperEnd = assert(helperSource:find('function J.GetHighGroundResponseTeleport(', helperStart, true))
    j.GetLocationToLocationDistance, j.IsSuspiciousIllusion = distance, no
    setfenv(assert(loadstring(helperSource:sub(helperStart, helperEnd - 1))), env)()
    local function visibleAttacker(x, id)
        local member = position(x)
        member.GetPlayerID = function() return id end
        member.GetAttackRange = function() return 550 end
        member.GetCurrentMovementSpeed = function() return 350 end
        member.IsFacingLocation = function(_, point) return point.x < x end
        return member
    end
    local advancingPair = {visibleAttacker(7120, 6), visibleAttacker(7150, 7)}
    local originalFoes = j.GetEnemiesNearLoc
    j.GetEnemiesNearLoc = function(point, radius)
        if radius == 3500 then return advancing and advancingPair or {} end
        return originalFoes(point, radius)
    end
    creep.hidden = true
    for _, path in ipairs({'planned', 'cached', 'legacy'}) do
        planning, bot._defend = path ~= 'cached', path == 'planned' and defending or nil
        advancing = false
        local desire, loc = tp()
        assert(desire == 1 and loc == landing, path .. ' should dispatch a safe, staffed defense')
        advancing = true
        assert(tp() == 0, path .. ' must not dispatch into newly projected landing pressure')
    end
    advancing, planning, bot._defend, creep.hidden = false, false, nil, false
    local check = env.X.CanTeleportForTowerDefense
    assert(check(3, landing, remoteTower), 'a trip on the same lane stays eligible')
    ally.x, enemy.x = 5450, 5700
    assert(tp() == 1, 'release for recent hero damage near the actual landing')
    fight = false
    assert(tp() == 0, 'seeing heroes near the landing alone does not prove a fight')
    remote.heroAttacking = true
    assert(tp() == 1, 'a hero directly attacking the remote tower warrants the trip')
    remote.heroAttacking, remote.underAttack, remote.damageRate = false, true, 200
    assert(tp() == 1, 'a remote tower falling in eight seconds outranks the twelve-second source')
    remote.underAttack, remote.damageRate = false, 0
    ally.x, covered = 650, true
    assert(tp() == 1, 'an ally already attacking the source wave can take over')
    covered, damage = false, 300
    assert(tp() == 1, 'do not pin a defender to an unsafe shot')
    damage, creep.x = 0, 1200
    assert(tp() == 1, 'do not reserve a defender who cannot reach the attacker')
    creep.x, creep.GetAttackTarget = 813, function() return bot end
    assert(tp() == 1, 'ordinary lane pressure without a shot at the tower is insufficient')
    allowed = false
    assert(tp() == 0, 'source checks cannot approve a trip rejected at the destination')

    local traces, now = {}, 979
    bot.GetPlayerID, bot.GetUnitName = function() return 3 end, function() return 'npc_dota_hero_shadow_shaman' end
    creep.GetUnitName = function() return 'npc_dota_badguys_siege' end
    remoteTower.GetUnitName = function() return 'npc_dota_goodguys_tower1_mid' end
    env.print, env.DotaTime = function(line) traces[#traces + 1] = line end, function() return now end
    j.Customize = {TraceLaneDecisions = true}
    creep.GetAttackTarget = function() return localTower end
    assert(tp() == 0 and #traces == 0, 'a trip rejected elsewhere must not claim a source hold')
    allowed = true
    assert(tp() == 0 and traces[1] == '[OHA lane-tp-hold] 979.00 player=3 hero=npc_dota_hero_shadow_shaman '
        .. 'source=npc_dota_goodguys_tower1_bot hp=300 target=npc_dota_goodguys_tower1_mid '
        .. 'attacker=npc_dota_badguys_siege distance=633')
    now = now + 2
    assert(tp() == 0 and #traces == 1, 'rate-limit repeated refusals for the same defender')
    now = now + 1
    assert(tp() == 0 and #traces == 2)
    remote.heroAttacking = true
    now = now + 3
    assert(tp() == 1 and #traces == 2, 'an approved emergency trip does not log a hold')
end
print('PASS: defensive scrolls account for a reachable wave hitting the source tower and the actual landing fight.')
