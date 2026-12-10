local scene = dofile('tests/baseline/fixture.lua')
local heroFixture = dofile('tests/baseline/patch742_fixture.lua')

local passed, errors = 0, {}
local function test(name, run)
    local ok, reason = pcall(run)
    if ok then passed = passed + 1
    else errors[#errors+1] = name..': '..tostring(reason) end
end

local function opening()
    local s = scene()
    s.clock = 400
    s.env.LANE_TOP, s.env.LANE_MID, s.env.LANE_BOT = 1, 2, 3
    s.env.BOT_MODE_TEAM_ROAM, s.env.BOT_MODE_EVASIVE_MANEUVERS = 16, 17
    s.env.BOT_ACTION_TYPE_MOVE_TO = 2
    s.env.ACTIVITY_ATTACK, s.env.ACTIVITY_ATTACK2 = 1503, 1504
    s.env.IsLocationPassable = function() return true end
    s.env.GetAmountAlongLane = function() return {distance=0} end
    s.j.GetTeamFountain = function() return {x=-6000,y=0} end
    s.j.GetLocationTowardDistanceLocation = function(bot, _, step)
        return {x=bot:GetLocation().x-step,y=bot:GetLocation().y}
    end
    s.bot.GetAssignedLane = function() return 3 end
    s.bot.v.hp, s.bot.v.maxhp, s.bot.v.fountain = 509, 1010, 6000
    s.bot.v.recentDamage = true
    s.enemies = {s.unit {hero=true, team=3, x=200, range=200, damage=76, interval=1.1}}
    s.nearby = {s.unit {pid=-1, x=160}}
    s.x.SupportFindTarget = function() return nil,0 end
    s.x.CarryFindTarget = function() return nil,0 end
    s.x.ShouldAttackTowerCreep = function() return 0,nil end
    local function movements()
        local out = {}
        for _, call in ipairs(s.actions) do if call[1]=='move' then out[#out+1]=call[2] end end
        return out
    end
    s.movements = movements
    return s
end

test('R313 initial observed pressure exits before the three-second lethal gate', function()
    local s = opening()
    local emergency, risk = s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and risk.heroDamage == 228)
    assert(s.roam.GetDesire() == 1.10 and not s.bot.publicLaneRetreat)
    s.roam.Think()
    assert(#s.movements() == 1 and s.movements()[1].x == -600)
    assert(s.bot.publicLaneRetreat.started == s.clock)
    for _, call in ipairs(s.actions) do assert(call[1] ~= 'clear') end
end)

test('R314 second loss also requests a short exit while still survivable', function()
    local s = opening()
    s.clock, s.bot.v.hp = 440, 434
    s.enemies[1].v.damage = 88
    local emergency, risk = s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and risk.damage == 264)
    assert(s.roam.GetDesire() == 1.10)
end)

test('a started leg stays on its original destination after risk falls, then releases', function()
    local s = opening()
    s.roam.GetDesire(); s.roam.Think()
    local committed = s.bot.publicLaneRetreat
    s.clock, s.bot.v.x, s.bot.v.hp = 400.5, -180, 520
    s.bot.v.action = s.env.BOT_ACTION_TYPE_MOVE_TO
    s.enemies[1].v.x, s.enemies[1].v.range, s.enemies[1].v.damage = -150, 150, 30
    assert(s.roam.GetDesire()==1.10)
    s.roam.Think()
    assert(#s.movements()==1 and s.bot.publicLaneRetreat==committed)
    s.clock, s.bot.v.x = 402, -570
    assert(s.roam.GetDesire()==0 and not s.j.IsEndingLaneTrade(s.bot))
end)

test('an arrived withdrawal releases when there is no current pressure', function()
    local s = opening()
    s.roam.GetDesire(); s.roam.Think()
    s.enemies, s.clock, s.bot.v.x = {}, 402, -570
    assert(s.roam.GetDesire() == 0 and not s.bot.publicLaneRetreat)
end)

test('R329 keeps the submitted retreat when threat briefly vanishes before arrival', function()
    local s = opening()
    local pressure = 280
    s.j.GetVisibleThreatBudget = function()
        return {damage=pressure, heroDamage=pressure, disengage=false,
            fieldPresent=false, dotDamage=0, possibleDotDamage=0}
    end
    s.j.GetLocationTowardDistanceLocation = function() return {x=4243,y=-4435} end
    s.clock, s.bot.v.x, s.bot.v.y, s.bot.v.hp, s.bot.v.maxhp = 269.933, 4832, -4320, 287, 900
    assert(s.roam.GetDesire() == 1.10)
    s.roam.Think()
    local leg = s.bot.publicLaneRetreat
    assert(#s.movements() == 1 and leg.destination.x == 4243 and leg.destination.y == -4435)

    pressure = 0
    s.clock, s.bot.v.x, s.bot.v.y, s.bot.v.hp = 270.767, 4578, -4358, 275
    s.bot.v.action = s.env.BOT_ACTION_TYPE_MOVE_TO
    assert(s.clock < leg.deadline and s.env.GetUnitToLocationDistance(s.bot, leg.destination) > 96)
    assert(s.roam.GetDesire() == 1.10, 'one quiet frame released an unfinished withdrawal')
    s.roam.Think()
    assert(#s.movements() == 1 and s.bot.publicLaneRetreat == leg)

    s.clock, s.bot.v.action = 271.1, 0
    assert(s.roam.GetDesire() == 1.10)
    s.roam.Think()
    assert(#s.movements() == 2 and s.movements()[2] == leg.destination)
    assert(s.bot.publicLaneRetreat == leg, 'resubmitting the same point renewed the deadline')

    s.clock, s.bot.v.x, s.bot.v.y = 271.5, 4305, -4420
    assert(s.roam.GetDesire() == 0 and not s.bot.publicLaneRetreat)
end)

test('an unfinished withdrawal whose deadline passed releases in a clear lane', function()
    local s = opening()
    s.roam.GetDesire(); s.roam.Think()
    local leg = s.bot.publicLaneRetreat
    s.enemies, s.clock, s.bot.v.x = {}, leg.deadline + 0.1, -180
    assert(s.roam.GetDesire() == 0 and not s.bot.publicLaneRetreat)
    s.roam.Think()
    assert(#s.movements() == 1)
end)

test('a blocked or stalled leg does not take over forever', function()
    local s = opening()
    s.env.IsLocationPassable = function() return false end
    assert(s.roam.GetDesire()==0 and #s.movements()==0)
    s.env.IsLocationPassable = function(loc) return loc.x==-300 and loc.y==0 end
    s.clock = 400.2
    assert(s.roam.GetDesire()==1.10)
    s.roam.Think()
    assert(s.movements()[1].x==-300)
    s.clock = s.bot.publicLaneRetreat.deadline + .1
    assert(s.roam.GetDesire()==0 and #s.movements()==1)
    local _, risk = s.j.ShouldDisengageLane(s.bot)
    assert(risk.reentryLeg=='expired' and risk.reentryOutcome=='no-waypoint')
end)

test('an earned last hit windup, a spell queue and a safe ongoing TP all keep ownership', function()
    local s = opening()
    s.bot.v.activity = s.env.ACTIVITY_ATTACK
    assert(s.roam.GetDesire()==0 and #s.movements()==0)
    s.bot.v.activity, s.bot.v.queued, s.clock = 0, 1, 400.1
    assert(s.roam.GetDesire()==0 and #s.movements()==0)
    s.bot.v.queued, s.clock = 0, 400.2
    s.roam.GetDesire()
    s.bot.v.modifiers = {modifier_teleporting=true}
    s.bot.v.modifierDurations = {modifier_teleporting=1}
    s.roam.Think()
    assert(#s.movements()==0 and #s.actions==0 and not s.bot.publicLaneRetreat)
end)

test('a favorable or unengaged wave stays with the original controller', function()
    for _, check in ipairs({
        function(s) s.bot.v.hp=800 end,
        function(s) s.bot.v.recentDamage=false end,
        function(s) s.nearby={} end,
        function(s) s.env.GetAmountAlongLane=function()return {distance=900}end end,
        function(s) s.bot.GetAssignedLane=function()return s.env.LANE_MID end end,
        function(s) s.bot.v.name='npc_dota_hero_warlock'end,
        function(s) s.clock=600 end,
    }) do
        local s = opening();check(s)
        assert(s.roam.GetDesire()==0 and #s.movements()==0)
    end
end)

test('same qualifying contact works for the support in either side lane', function()
    local s = opening()
    s.bot.v.name = 'npc_dota_hero_shadow_shaman'
    s.bot.GetAssignedLane = function() return s.env.LANE_TOP end
    assert(s.roam.GetDesire()==1.10)
end)

test('a remembered route cannot clear the current safe spell after emergency ends', function()
    local s = opening()
    s.bot.v.hp = 100
    assert(s.roam.GetDesire()==1.25)
    s.roam.Think()
    assert(#s.movements()==1)
    s.clock, s.bot.v.hp, s.bot.v.casting = 400.3, 620, true
    assert(s.roam.GetDesire()==0)
    s.roam.Think()
    assert(#s.movements()==1)
    for _, call in ipairs(s.actions) do assert(call[1] ~= 'clear') end
end)

local function attackHero(hero)
    local s = heroFixture(hero)
    s.clock = 111.6
    s.j.IsEndingLaneTrade = function() return s.leaving == true end
    s.j.IsInTeamFight = function() return true end
    s.j.IsGoingOnSomeone = function() return true end
    s.j.IsRetreating = function() return false end
    s.j.IsLaning = function() return false end
    s.j.WillMagicKillTarget = function() return s.kill == true end
    s.j.IsDisabled = function()return false end
    s.bot.level, s.bot.mana = 5, 1000
    s.target = s.unit(390)
    s.target.GetEstimatedDamageToTarget = function() return 100 end
    s.nearby = {s.target}
    s.bot.GetNearbyHeroes = function(_,range,enemy)
        if enemy and s.target.x<=range then return {s.target} end
        return {}
    end
    return s
end

test('WK preserves proactive teamfight at good state and casts cover during exit', function()
    local s=attackHero('skeleton_king')
    s:activate('skeleton_king_hellfire_blast',2)
    s.module.ConsiderW=function()return 0 end
    local want
    s.j.TraceLaneSpellIntent=function(_,_,_,motive)want=motive end
    s.module.SkillsComplement()
    assert(want=='teamfight' and #s.actions==1)
    s.leaving=true
    s.module.SkillsComplement()
    assert(want=='retreat' and #s.actions==2)
    s.target.x=550
    s.module.SkillsComplement()
    assert(#s.actions==2,'exit cover must never approach')
end)

test('Shaman skips new long commitments on exit, keeping an in-range kill', function()
    local s=attackHero('shadow_shaman')
    s.module.ConsiderW=function()return 0 end
    s:activate('shadow_shaman_ether_shock',2)
    local w
    s.j.TraceLaneSpellIntent=function(_,_,_,motive)w=motive end
    s.module.SkillsComplement()
    assert(w and w:find('Q%-Battle%-Weakest'))
    s.leaving, s.kill = true, true
    s.module.SkillsComplement()
    assert(w and w:find('Q%-kill'))
    assert(#s.actions==2)
    s.j.IsAttacking = function() return true end
    s.module.SkillsComplement()
    assert(#s.actions==2,'exit must not cancel the native windup')
end)

test('R316 renewed pressure after an observed, completed exit cannot be masked by the old deadline', function()
    local s=opening()
    local projected=464
    s.j.GetVisibleThreatBudget=function()
        return {damage=projected,heroDamage=projected,disengage=false,fieldPresent=false,dotDamage=0,possibleDotDamage=0}
    end
    s.clock,s.bot.v.hp,s.bot.v.maxhp=172.567,671,740
    assert(s.roam.GetDesire()==1.10)
    s.roam.Think()
    assert(#s.movements()==1)
    local first=s.bot.publicLaneRetreat
    s.clock,s.bot.v.x,s.bot.v.hp=175.2,-570,608
    projected=278
    assert(s.roam.GetDesire()==0,'the completed leg must release in safer contact')
    s.clock,s.bot.v.x,s.bot.v.hp,s.bot.v.maxhp=176.633,-207,583,780
    projected=451
    assert(s.clock>first.deadline)
    assert(s.roam.GetDesire()==1.10,'the old deadline masked a new viable retreat')
    s.roam.Think()
    assert(#s.movements()==2 and s.movements()[2].x==-807)
end)

test('R317 overshooting a reached retreat point does not send the bot backwards', function()
    local s=opening()
    local projected=310
    s.j.GetVisibleThreatBudget=function()
        return {damage=projected,heroDamage=projected,disengage=false,fieldPresent=false,dotDamage=0,possibleDotDamage=0}
    end
    s.clock,s.bot.v.hp=483.967,419
    s.roam.GetDesire()
    s.roam.Think()
    assert(#s.movements()==1 and s.movements()[1].x==-600)
    local first=s.bot.publicLaneRetreat
    s.clock,s.bot.v.x,s.bot.v.hp=485.967,-599,378
    s.nearby={}
    projected=259
    assert(s.roam.GetDesire()==1.10 and first.completed)
    s.clock,s.bot.v.x,s.bot.v.hp=486.367,-721,319
    projected=192
    assert(s.clock<first.deadline)
    assert(s.roam.GetDesire()==1.10)
    s.roam.Think()
    assert(#s.movements()==2 and s.movements()[2].x==-1321,
        'a completed leg must select a new waypoint ahead of the current position')
end)

local function earlyPressureDuringExit(mode, distance, hp, mana)
    local s = attackHero('skeleton_king')
    local ability = s:activate('skeleton_king_hellfire_blast', 1)
    assert(ability:GetCastRange() == 525)
    s.env.BOT_MODE_RETREAT = 4
    s.bot.GetActiveMode = function() return mode end
    s.bot.hp, s.bot.maxhp, s.bot.mana = hp, 950, mana
    s.j.IsInTeamFight = function() return false end
    s.j.IsGoingOnSomeone = function() return false end
    s.j.GetAttackEnemysAllyCreepCount = function() return 4 end
    s.target.x, s.target.range = distance, 600
    s.target.IsFacingLocation = function() return true end
    s.module.ConsiderW = function() return 0 end
    return s
end

test('R319 native retreat does not approach an out-of-range target to hammer', function()
    local s = earlyPressureDuringExit(4, 806.8, 166, 192)
    local motive
    s.j.TraceLaneSpellIntent = function(_, _, _, value) motive = value end
    s.module.SkillsComplement()
    assert(#s.actions == 0, 'retreat was replaced by an out-of-range hammer')
    s.target.x = 390
    s.module.SkillsComplement()
    assert(#s.actions == 1 and motive == 'retreat', 'in-range escape cover is still available')
end)

test('R317 early team roam cannot bypass ordinary lane-poke admission', function()
    local s = earlyPressureDuringExit(16, 646, 184, 120)
    s.module.SkillsComplement()
    assert(#s.actions == 0, 'legacy early pressure bypassed the real cast range and lane-poke admission')
end)

local function retreatWithReentryProjection(firstTime, hp, maxhp, damage)
    local s = opening()
    s.clock, s.bot.v.hp, s.bot.v.maxhp = firstTime, hp, maxhp
    s.damage = damage
    s.j.GetVisibleThreatBudget = function(_, horizon)
        local projected = horizon > 3 and (s.reentryDamage or s.damage) or s.damage
        return {damage=projected,heroDamage=projected,disengage=false,fieldPresent=false,dotDamage=0,possibleDotDamage=0}
    end
    assert(s.roam.GetDesire() == 1.10)
    s.roam.Think()
    assert(#s.movements() == 1 and s.movements()[1].x == -600)
    return s
end

test('R320 a few recovered HP do not reopen a contested lane on arrival', function()
    local s = retreatWithReentryProjection(452.633, 304, 1010, 173)
    s.clock, s.bot.v.x, s.bot.v.hp = 454.633, -507, 314
    s.damage, s.bot.v.recentDamage = 54, false
    local _, risk = s.j.ShouldDisengageLane(s.bot)
    assert(risk.laneExit and risk.laneExit.reason == 'lane-reentry-unsafe',
        'a reached waypoint gave control back with only 260 projected HP')
    assert(s.roam.GetDesire() == 1.10)
    s.roam.Think()
    assert(#s.movements() == 2 and s.movements()[2].x == -1107)
end)

test('R321 account for the approach before releasing a completed withdrawal', function()
    local s = retreatWithReentryProjection(274.867, 680, 950, 396)
    s.clock, s.bot.v.x, s.bot.v.hp = 277.767, -570, 573
    s.damage, s.reentryDamage = 278, 330
    local _, risk = s.j.ShouldDisengageLane(s.bot)
    assert(risk.laneExit and risk.laneExit.reason == 'lane-reentry-unsafe',
        'the stationary margin released the approach before it was safe')
    assert(risk.damage == 278 and risk.reentryDamage == 330)
    assert(s.roam.GetDesire() == 1.10)
    s.roam.Think()
    assert(#s.movements() == 2 and s.movements()[2].x == -1170)
    s.clock, s.bot.v.x, s.bot.v.hp = 280.033, -1150, 671
    s.damage, s.reentryDamage = 162, 220
    assert(s.roam.GetDesire() == 0 and not s.bot.publicLaneRetreat)
    s.roam.Think()
    assert(#s.movements() == 2)
end)

test('R322 an unfinished route renews after expiry when the lane is still unsafe', function()
    local s = retreatWithReentryProjection(334.567, 519, 800, 283)
    local first = s.bot.publicLaneRetreat
    s.clock, s.bot.v.x, s.bot.v.hp, s.bot.v.recentDamage = 338.333, -389, 507, false
    assert(s.clock > first.deadline and s.env.GetUnitToLocationDistance(s.bot, first.destination) == 211)
    local emergency, risk = s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and risk.laneExit, 'expired route relinquished control at only 224 projected HP')
    assert(risk.reentryLeg == 'expired' and risk.reentryOutcome == 'new-waypoint')
    assert(s.roam.GetDesire() == 1.10)
    s.roam.Think()
    assert(#s.movements() == 2 and s.movements()[2].x == -989)
    assert(s.bot.publicLaneRetreat.started == 338.333)
end)

test('R322 a completed unsafe route can move around two blocked straight endpoints', function()
    local s = retreatWithReentryProjection(132.633, 258, 740, 147)
    s.clock, s.bot.v.x, s.bot.v.hp = 135.667, -590, 290
    s.damage, s.reentryDamage = 44, 137
    s.env.IsLocationPassable = function(point) return math.abs(point.y) > 100 end
    local emergency, risk = s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and risk.laneExit, 'blocked straight exits discarded the unsafe reentry decision')
    assert(risk.reentryLeg == 'arrived' and risk.reentryOutcome == 'new-waypoint')
    assert(s.roam.GetDesire() == 1.10)
    s.roam.Think()
    local point = s.movements()[2]
    assert(#s.movements() == 2 and point.x == -890 and math.abs(point.y) == 150)
end)

test('expiry releases a now-safe unfinished route instead of retaining stale state', function()
    local s = retreatWithReentryProjection(334.567, 519, 800, 283)
    s.clock, s.bot.v.x, s.bot.v.hp = 338.333, -389, 690
    s.damage, s.reentryDamage = 100, 140
    assert(s.roam.GetDesire() == 0)
    assert(not s.bot.publicLaneRetreat, 'expired safe route kept the old contact state')
    local _, risk = s.j.ShouldDisengageLane(s.bot)
    assert(risk.reentryLeg == 'expired' and risk.reentryOutcome == 'release')
    s.roam.Think()
    assert(#s.movements() == 1)
end)

local function shamanOffWaveRetreat()
    local s = opening()
    s.bot.v.name, s.bot.v.maxhp, s.bot.v.move = 'npc_dota_hero_shadow_shaman', 760, 285
    s.clock = 312.033
    s.j.NoteLaneRetreatSubmission(s.bot, {x=-600,y=0})
    s.clock, s.bot.v.x, s.bot.v.y, s.bot.v.hp = 314.233, -529, -31, 285
    s.bot.v.recentDamage = false
    s.nearby={}
    s.projected=117
    s.j.GetVisibleThreatBudget=function()
        return {damage=s.projected,heroDamage=s.projected,disengage=false,
            fieldPresent=false,dotDamage=0,possibleDotDamage=0}
    end
    return s
end

test('R323 a completed withdrawal stays protected beyond the creep wave', function()
    local s = shamanOffWaveRetreat()
    local emergency, risk = s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and risk.laneExit, 'missing creep wave skipped the retreat check at 168 projected HP')
    assert(risk.reentryLeg=='arrived' and risk.reentryOutcome=='new-waypoint')
    assert(s.roam.GetDesire()==1.10)
    s.roam.Think()
    assert(#s.movements()==1 and s.movements()[1].x==-1129)
    assert(s.bot.publicLaneRetreat.started==314.233)
end)

test('an active withdrawal releases anywhere when the return is now safe', function()
    local s = shamanOffWaveRetreat()
    s.bot.v.hp = 475
    assert(s.roam.GetDesire()==0)
    assert(not s.bot.publicLaneRetreat, 'missing creep wave kept a stale retreat after contact became safe')
    local _, risk = s.j.ShouldDisengageLane(s.bot)
    assert(risk.reentryLeg=='arrived' and risk.reentryOutcome=='release')
    s.roam.Think()
    assert(#s.movements()==0)
end)

test('a change of active mode does not bypass a still-dangerous withdrawal', function()
    local s = shamanOffWaveRetreat()
    s.nearby = {s.unit {pid=-1,x=160}}
    s.bot.v.mode = 18
    assert(s.roam.GetDesire()==1.10, 'a mode change released an already-controlled retreat')
    s.roam.Think()
    assert(#s.movements()==1)
    s.bot.publicLaneRetreat = nil
    s.clock = 314.367
    s.bot.v.recentDamage = true
    assert(s.roam.GetDesire()==0, 'an unrelated mode must not start a new lane retreat')
end)

local function openingShackles()
    local s = attackHero('shadow_shaman')
    s:activate('shadow_shaman_shackles', 1)
    s.clock, s.bot.level, s.bot.hp, s.bot.maxhp = 245.167, 4, 341, 760
    s.env.LANE_TOP, s.env.LANE_MID, s.env.LANE_BOT = 1, 2, 3
    s.bot.GetAssignedLane = function() return s.env.LANE_BOT end
    s.j.IsInTeamFight = function() return false end
    s.j.GetVisibleThreatBudget = function() return {damage=276} end
    s.module.ConsiderW = function() return 0 end
    s.module.ConsiderR = function() return 0 end
    s.module.ConsiderQ = function() return 0 end
    s.target.x, s.target.team = 320, 3
    local second = s.unit(380)
    second.team, second.mana, second.cooldown = 3, 213, 0
    local stun = s.ability('dragon_knight_dragon_tail')
    stun.level = 1
    stun.GetCooldownTimeRemaining = function() return second.cooldown end
    second.abilities = {[0]=stun}
    s.nearby = {s.target, second}
    s.second, s.stun = second, stun
    return s
end

test('R325 an offensive Shackles fails admission under independent reachable control and low reserve', function()
    local s = openingShackles()
    s.module.SkillsComplement()
    assert(#s.actions == 0, 'offensive Shackles started despite a second visible controller')
end)

test('the same offensive Shackles can start with reserve, an unaffordable control or a publicly spent control', function()
    for _, adjust in ipairs({
        function(s) s.bot.hp = 620 end,
        function(s) s.second.mana = s.stun:GetManaCost() - 8 end,
        function(s)
            s.stun.phase = true
            s.second.activeAbility = s.stun
            s.j.CanStartOffensiveLaneChannel(s.bot,s.ability('shadow_shaman_shackles'),s.target)
            s.clock = s.clock + .15
            s.stun.phase = false
            s.second.using = true
            s.j.CanStartOffensiveLaneChannel(s.bot,s.ability('shadow_shaman_shackles'),s.target)
        end,
    }) do
        local s = openingShackles()
        s.second.cooldown = 99
        s.stun.GetCooldownTimeRemaining = function()error('private cooldown queried')end
        adjust(s)
        s.module.SkillsComplement()
        assert(#s.actions == 1 and s.actions[1][2] == 'shadow_shaman_shackles')
    end
end)

test('the victim of the bind is not treated as an independent controller', function()
    local s = openingShackles()
    s.target.mana, s.target.abilities = 213, {[0]=s.stun}
    s.nearby = {s.target}
    s.module.SkillsComplement()
    assert(#s.actions == 1 and s.actions[1][3] == s.target)
end)

test('admission never reads private state of an unseen second hero', function()
    local s = openingShackles()
    s.second.visible = false
    s.second.GetAbilityInSlot = function() error('queried a fog hero') end
    s.second.GetMana = s.second.GetAbilityInSlot
    s.module.SkillsComplement()
    assert(#s.actions == 1 and s.actions[1][3] == s.target)
end)

test('a direct cast to interrupt a channel keeps its existing authorization', function()
    local s = openingShackles()
    s.target.IsChanneling = function() return true end
    s.module.SkillsComplement()
    assert(#s.actions == 1 and s.actions[1][3] == s.target)
end)

local function retreatBesideCamp(match)
    local s = opening()
    local from, along, neutral
    if match==329 then
        from, along, neutral = {5305,-3564}, {-288.5,-68.5}, {4663,-3698,128}
    else
        from, along, neutral = {4576,-4757}, {-296,-48}, {4050,-5049,450}
    end
    s.bot.v.name, s.bot.v.x, s.bot.v.y = 'npc_dota_hero_shadow_shaman', from[1], from[2]
    s.bot.v.hp, s.bot.v.maxhp = 150, 760
    local fountain = {x=-7200,y=-6600}
    local tower = s.unit{tower=true, x=4860, y=-6379}
    s.env.TOWER_BOT_1, s.env.TEAM_NEUTRAL = 7,4
    s.env.GetTower = function(_, slot) if slot==7 then return tower end end
    s.j.GetTeamFountain = function() return fountain end
    s.j.GetLocationTowardDistanceLocation = function(_, location, distance)
        if location==fountain then return {x=from[1]+along[1]*distance/300,y=from[2]+along[2]*distance/300} end
        local x, y = location.x-from[1], location.y-from[2]
        local scale = distance/math.sqrt(x*x+y*y)
        return {x=from[1]+x*scale,y=from[2]+y*scale}
    end
    if match==330 then
        s.env.IsLocationPassable = function(p)
            return (p.x~=3984 or p.y~=-4853) and (p.x~=4280 or p.y~=-4805)
        end
    end
    s.camp = s.unit{team=4,x=neutral[1],y=neutral[2],range=neutral[3]}
    s.enemy = s.unit{team=3,hero=true,x=from[1]+484,y=from[2]+47}
    s.neutrals, s.radius = {s.camp}, 250
    s.j.GetVisibleThreatBudget = function()
        return {damage=149,heroDamage=100,disengage=false,fieldPresent=false,dotDamage=0,possibleDotDamage=49,
            carriedDamageRadius=s.radius,heroThreatSources={[s.enemy]=true}}
    end
    return s
end

test('R329 does not carry hostile splash through the visible Wildkin camp', function()
    local s = retreatBesideCamp(329)
    assert(s.roam.GetDesire()==1.10)
    s.roam.Think()
    local target=s.movements()[1]
    assert(target.x>5150 and target.y< -4100, 'the retreat still points through the camp')
end)

test('R330 uses the friendly tower direction when the old route enters neutral attack range', function()
    local s = retreatBesideCamp(330)
    assert(s.roam.GetDesire()==1.10)
    s.roam.Think()
    local target=s.movements()[1]
    assert(target.x>4650 and target.y< -5320, 'the side step enters the neutral attack envelope')
end)

test('neutral creeps in fog cannot change the retreat route', function()
    local s = retreatBesideCamp(329)
    s.camp.v.hidden=true
    s.camp.GetLocation=function()error('queried a fog creep')end
    s.roam.GetDesire();s.roam.Think()
    local target=s.movements()[1]
    assert(target.x==4728 and target.y==-3701)
end)

test('an ordinary short trade uses the old route without a witnessed damaging area', function()
    local s = retreatBesideCamp(329);s.radius=0
    s.roam.GetDesire();s.roam.Think()
    local target=s.movements()[1]
    assert(target.x==4728 and target.y==-3701)
end)

test('a camp detour cannot move toward a currently reachable enemy', function()
    local s = retreatBesideCamp(329)
    s.enemy.v.x,s.enemy.v.y=5480,-4230
    s.roam.GetDesire();s.roam.Think()
    assert(s.movements()[1].y>=-3820, 'the camp detour moved toward the visible threat')
end)

test('blocked detours keep the available retreat instead of stopping', function()
    local s = retreatBesideCamp(329)
    s.env.IsLocationPassable=function(p)return p.x==4728 and p.y==-3701 end
    s.roam.GetDesire();s.roam.Think()
    assert(#s.movements()==1 and s.movements()[1].x==4728)
end)

for _, error in ipairs(errors) do print('FAIL '..error) end
print(string.format('Opening trade exit: %d passed, %d failed',passed,#errors))
assert(#errors==0)
