local heroFixture = dofile('tests/baseline/patch742_fixture.lua')

local passed, errors = 0, {}
local function test(name, run)
    local ok, reason = pcall(run)
    if ok then passed = passed + 1
    else errors[#errors+1] = name..': '..tostring(reason) end
end

local opening=dofile('tests/baseline/opening_trade_fixture.lua')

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

test('a started leg releases when the approach budget restores reserve', function()
    local s = opening()
    s.roam.GetDesire(); s.roam.Think()
    local committed = s.bot.publicLaneRetreat
    s.clock, s.bot.v.x, s.bot.v.hp = 400.5, -180, 520
    s.bot.v.action = s.env.BOT_ACTION_TYPE_MOVE_TO
    s.enemies[1].v.x, s.enemies[1].v.range, s.enemies[1].v.damage = -150, 150, 30
    assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
    s.roam.Think()
    assert(#s.movements()==1 and committed.deadline>400.5)
    s.clock, s.bot.v.x = 402, -570
    assert(s.roam.GetDesire()==0 and not s.j.IsEndingLaneTrade(s.bot))
end)

test('an arrived withdrawal releases when visible pressure is actually cleared', function()
    local s = opening()
    s.roam.GetDesire(); s.roam.Think()
    s.enemies[1].v.x=3000 -- fresh visible clearance, not a missing source
    s.clock, s.bot.v.x = 402, -570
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
    s.liveEnding=s.j.IsEndingLaneTrade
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
    local tower = s.unit{tower=true, x=4860, y=-6379, range=700}
    s.env.TOWER_BOT_1, s.env.TEAM_NEUTRAL = 7,4
    s.env.GetTower = function(_, slot) if slot==7 then return tower end end
    s.j.GetTeamFountain = function() return fountain end
    s.j.GetLocationTowardDistanceLocation = function(unit, location, distance)
        if unit==s.bot and location==fountain then return {x=from[1]+along[1]*distance/300,y=from[2]+along[2]*distance/300} end
        local origin=unit:GetLocation()
        local x, y = location.x-origin.x, location.y-origin.y
        local length=math.sqrt(x*x+y*y)
        local scale = math.min(distance,length)/length
        return {x=origin.x+x*scale,y=origin.y+y*scale}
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
    assert(target.y< -5320 and s.env.GetUnitToLocationDistance(s.camp,target)>482, 'the side step enters the neutral attack envelope')
end)

test('neutral creeps in fog cannot change the retreat route', function()
    local s = retreatBesideCamp(329)
    s.camp.v.hidden=true
    s.camp.GetLocation=function()error('queried a fog creep')end
    s.roam.GetDesire();s.roam.Think()
    local target=s.movements()[1]
    local control=retreatBesideCamp(329);control.neutrals={}
    control.roam.GetDesire();control.roam.Think()
    local expected=control.movements()[1]
    assert(target.x==expected.x and target.y==expected.y,'hidden camp changed the route')
end)

test('an ordinary short trade can seek tower cover without a witnessed damaging area', function()
    local s = retreatBesideCamp(329);s.radius=0
    s.roam.GetDesire();s.roam.Think()
    local target=s.movements()[1]
    assert(target.y< -4100,'ordinary pressure still bypasses the available tower')
end)

test('a camp detour cannot move toward a currently reachable enemy', function()
    local s = retreatBesideCamp(329)
    s.enemy.v.x,s.enemy.v.y=5480,-4230
    s.roam.GetDesire();s.roam.Think()
    assert(s.movements()[1].y>=-3820, 'the camp detour moved toward the visible threat')
end)

test('a sole passable point inside the observed camp is not an executable retreat', function()
    local s = retreatBesideCamp(329)
    s.env.IsLocationPassable=function(p)return p.x==4728 and p.y==-3701 end
    assert(s.roam.GetDesire()==0,'unsafe point monopolized the mode')
    s.roam.Think()
    assert(#s.movements()==0,'executor bypassed the only screened destination')
end)

local function interruptWand(s,charges)
    s.second.mana=s.stun:GetManaCost()-5
    s.second.name='npc_dota_hero_dragon_knight'
    local item=s.ability('item_magic_wand')
    function item:GetCurrentCharges()return charges end
    function item:IsFullyCastable()error('private enemy item readiness')end
    function s.second:GetItemInSlot(i)if i==3 then return item end end
    return item
end
local function startBind(s)
    s.module.SkillsComplement()
    return #s.actions
end
test('a visible charge can fund the third-party interrupt during Shackles',function()
    local s=openingShackles();interruptWand(s,1)
    assert(startBind(s)==0)
end)
test('an empty wand does not supply a phantom interrupt',function()
    local s=openingShackles();interruptWand(s,0)
    assert(startBind(s)==1)
end)
test('backpack charges cannot block a lane bind',function()
    local s=openingShackles();local item=interruptWand(s,1)
    function s.second:GetItemInSlot(i)if i==6 then return item end end
    assert(startBind(s)==1)
end)
test('spent lane-only control releases a real stationary spell',function()
    local s=openingShackles()
    s.j.CanStartOffensiveLaneChannel(s.bot,s.ability('shadow_shaman_shackles'),s.target)
    local key=s.j.GetObservedSourceKey(s.bot,s.second)
    local h=s.bot.publicInterruptCasts.sources[key]
    h.untilReady[s.stun:GetName()]={at=s.clock+5,level=s.stun:GetLevel(),laneOnly=true}
    s.clock=s.clock+.033
    assert(startBind(s)==1)
end)
test('a control returning before the channel end still counts',function()
    local s=openingShackles()
    s.j.CanStartOffensiveLaneChannel(s.bot,s.ability('shadow_shaman_shackles'),s.target)
    local key=s.j.GetObservedSourceKey(s.bot,s.second)
    s.bot.publicInterruptCasts.sources[key].untilReady[s.stun:GetName()]={at=s.clock+1,level=s.stun:GetLevel(),laneOnly=true}
    s.clock=s.clock+.033
    assert(startBind(s)==0)
end)
test('healthy existing admission survives a possible wand interrupt',function()
    local s=openingShackles();interruptWand(s,1);s.bot.hp=620
    assert(startBind(s)==1)
end)
test('unknown enemy cooldown is never queried',function()
    local s=openingShackles();interruptWand(s,1)
    function s.stun:GetCooldownTimeRemaining()error('private enemy cooldown')end
    assert(startBind(s)==0)
end)
test('future channel risk receives the same lane observation scope',function()
    local s=openingShackles()
    local seen=false
    s.j.GetVisibleThreatBudget=function(_,h,landing,lane)
        assert(h>2 and not landing and lane==true)
        seen=true
        return {damage=276}
    end
    assert(startBind(s)==0 and seen)
end)
local function selfBind()
    local s=attackHero('shadow_shaman')
    s.clock,s.bot.level,s.bot.hp,s.bot.maxhp=237.4,4,584,760
    s.leaving=true
    s.env.LANE_TOP,s.env.LANE_MID,s.env.LANE_BOT=1,2,3
    s.bot.GetAssignedLane=function()return 3 end
    s:activate('shadow_shaman_shackles',1)
    s.bot.mana=170
    s.bot.NumQueuedActions=function()return 0 end
    s.module.ConsiderW=function()return 0 end
    s.module.ConsiderR=function()return 0 end
    s.originalShock=s.module.ConsiderQ
    s.module.ConsiderQ=function()return 0 end
    s.j.IsChasingTarget=function(a,b)return a==s.target and b==s.bot end
    s.target.x,s.target.name,s.target.mana=376,'npc_dota_hero_dragon_knight',121
    function s.target:IsHexed()return false end
    s.target.abilities={[1]=s.ability('dragon_knight_dragon_tail')}
    s.stun=s.target.abilities[1]
    function s.stun:GetCooldownTimeRemaining()error('private enemy cooldown')end
    -- Actual own records are produced before the fitted incoming amount
    -- is substituted. Do not replace the observer with a fake history.
    s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    s.j.ShouldDisengageLane=function()
        local risk=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
        return false,risk
    end
    s.module.ConsiderE_Original=s.module.ConsiderE
    return s
end
test('R373 237.4 short retreat can use the ready level-one bind before Tail',function()
    local s=selfBind()
    s.module.SkillsComplement()
    assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_shackles')
end)
test('no defensive bind can chase to extend cast range',function()
    local s=selfBind();s.target.x=470
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('keeping movement wins when the enemy cannot release control soon',function()
    local s=selfBind();s.target.mana=0
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('a released control cannot be recalled by starting a channel',function()
    local s=selfBind();s.target.x=100
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('the pursuer must actually be following this caster',function()
    local s=selfBind()
    s.j.IsChasingTarget=function()return false end
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('a second controller denies the stationary defensive bind',function()
    local s=selfBind()
    local other=s.unit(380);other.name='npc_dota_hero_shadow_shaman';other.mana=500
    local hex=s.ability('shadow_shaman_voodoo')
    other.abilities={[0]=hex};s.nearby={s.target,other}
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('a defensive bind still needs an independent health reserve',function()
    local s=selfBind();s.bot.hp=330
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('ongoing salve recovery is not interrupted for a defensive bind',function()
    local s=selfBind();s.bot.modifiers={modifier_flask_healing=true}
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('unpriced linked damage does not admit another stationary channel',function()
    local s=selfBind();s.bot.modifiers={modifier_warlock_fatal_bonds=true}
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('an existing spell queue is not cleared to start the defensive bind',function()
    local s=selfBind();s.bot.NumQueuedActions=function()return 1 end
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('an earlier in-range finisher retains priority',function()
    local s=selfBind();s:activate('shadow_shaman_ether_shock',2)
    s.module.ConsiderQ=s.originalShock;s.kill=true
    s.module.SkillsComplement()
    assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_ether_shock')
end)
test('an available earlier hex retains priority',function()
    local s=selfBind();s:activate('shadow_shaman_voodoo',1)
    s.module.ConsiderW=function()return .9,s.target,'W-Retreat'end
    s.module.SkillsComplement()
    assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_voodoo')
end)
test('outside the early lane the previous retreat policy is retained',function()
    local s=selfBind();s.clock=600
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('lost enemy vision cannot support a defensive channel',function()
    local s=selfBind();s.target.visible=false
    function s.target:GetMana()error('fog mana')end
    function s.target:GetLocation()error('fog location')end
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('a queued zero-point Tail approach is still interceptable',function()
    local s=selfBind()
    s.target.activeAbility,s.target.using=s.stun,true
    s.module.SkillsComplement()
    assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_shackles')
end)

-- R401: native own channel time was zero before the first real 2.4s bind.
local function coldBind(s,native,special)
    local ability=s.abilities['shadow_shaman_shackles']
    ability.GetChannelTime=function()return native end
    if special~=nil then
        local old=ability.GetSpecialValueFloat
        ability.GetSpecialValueFloat=function(self,key)
            if key=='channel_time' then return special end
            return old(self,key)
        end
    end
    return ability
end
test('cold own native zero resolves the current fractional special',function()
    local s=openingShackles();local e=coldBind(s,0)
    local duration,source=s.j.GetOwnChannelDuration(e)
    assert(duration==2.4 and source=='special')
end)
test('negative own native timing uses the current special',function()
    local s=openingShackles();assert(s.j.GetOwnChannelDuration(coldBind(s,-1))==2.4)
end)
test('nonfinite own native timing uses the current special',function()
    local s=openingShackles();assert(s.j.GetOwnChannelDuration(coldBind(s,math.huge))==2.4)
end)
test('NaN own native timing uses the current special',function()
    local s=openingShackles();assert(s.j.GetOwnChannelDuration(coldBind(s,0/0))==2.4)
end)
test('a missing native method can use an owned special',function()
    local s=openingShackles();local e=coldBind(s,0);e.GetChannelTime=nil
    assert(s.j.GetOwnChannelDuration(e)==2.4)
end)
test('a valid native duration keeps authority without a new special read',function()
    local s=openingShackles();local e=coldBind(s,3.6)
    e.GetSpecialValueFloat=function()error('unexpected fallback read')end
    local duration,source=s.j.GetOwnChannelDuration(e);assert(duration==3.6 and source=='native')
end)
test('zero timing from both inputs stays unknown',function()
    local s=openingShackles();local duration,source=s.j.GetOwnChannelDuration(coldBind(s,0,0))
    assert(duration==nil and source=='unknown')
end)
test('nonfinite special cannot fabricate a channel duration',function()
    local s=openingShackles();assert(s.j.GetOwnChannelDuration(coldBind(s,0,math.huge))==nil)
end)
test('NaN special cannot fabricate a channel duration',function()
    local s=openingShackles();assert(s.j.GetOwnChannelDuration(coldBind(s,0,0/0))==nil)
end)
test('the owned special remains level dependent and fractional',function()
    local s=openingShackles();local e=coldBind(s,0);e.level=2
    assert(s.j.GetOwnChannelDuration(e)==3.0)
end)
test('cold native zero no longer bypasses unsafe offensive admission',function()
    local s=openingShackles();coldBind(s,0);s.module.SkillsComplement()
    assert(#s.actions==0,'cold channel bypassed the independent control gate')
end)
test('cold native zero no longer removes a valid defensive bind',function()
    local s=selfBind();coldBind(s,0);s.module.SkillsComplement()
    assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_shackles')
end)
test('unknown own duration does not authorize an offensive stationary cast',function()
    local s=openingShackles();coldBind(s,0,0);s.module.SkillsComplement();assert(#s.actions==0)
end)
test('unknown own duration does not fabricate a defensive time window',function()
    local s=selfBind();coldBind(s,0,0);s.module.SkillsComplement();assert(#s.actions==0)
end)
test('cold duration does not override an already queued action',function()
    local s=selfBind();local e=coldBind(s,0);s.bot.NumQueuedActions=function()return 1 end
    e.GetChannelTime=function()error('timing queried before action protection')end
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('cold duration does not replace the earlier finisher',function()
    local s=selfBind();coldBind(s,0);s:activate('shadow_shaman_ether_shock',2)
    s.module.ConsiderQ=s.originalShock;s.kill=true
    s.module.SkillsComplement();assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_ether_shock')
end)
test('a healthy cold offensive bind remains possible',function()
    local s=openingShackles();coldBind(s,0);s.bot.hp=620
    s.module.SkillsComplement();assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_shackles')
end)
test('cold admission retains public information and never reads enemy private cooldown',function()
    local s=openingShackles();coldBind(s,0)
    function s.stun:GetCooldownTimeRemaining()error('private enemy cooldown')end
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('resolved first-channel time reaches the actual risk horizon',function()
    local s=openingShackles();coldBind(s,0);local seen=false
    s.j.GetVisibleThreatBudget=function(_,h,landing,lane)
        assert(math.abs(h-2.7)<0.0001 and not landing and lane==true)
        seen=true;return {damage=276}
    end
    s.module.SkillsComplement();assert(#s.actions==0 and seen)
end)
test('outside early lanes the original offensive policy reads no new timing',function()
    local s=openingShackles();s.clock=600;local e=coldBind(s,0)
    e.GetChannelTime=function()error('out-of-scope timing read')end
    e.GetSpecialValueFloat=function()error('out-of-scope special read')end
    assert(s.j.CanStartOffensiveLaneChannel(s.bot,e,s.target)==true)
end)

-- Self-peel admits a stationary channel only to prevent a real pursuing
-- release. The same observed chase cone already used for allies also bounds
-- the walking caster's outward speed. These are isolated API scenarios,
-- not a claim about R403's unlogged same-frame own movement speed.
test('a walking self that outruns the outside-range controller keeps escaping',function()
 local s=selfBind();s.bot.GetCurrentMovementSpeed=function()return 400 end
 s.target.GetCurrentMovementSpeed=function()return 300 end
 s.module.SkillsComplement();assert(#s.actions==0,'stopped a guaranteed faster retreat for a stationary bind')
end)
test('the real self-peel candidate also rejects the unreachable pursuer',function()
 local s=selfBind();s.bot.GetCurrentMovementSpeed=function()return 400 end
 s.target.GetCurrentMovementSpeed=function()return 280 end
 local e=s.abilities['shadow_shaman_shackles'];e.castable=false;s.module.SkillsComplement();assert(#s.actions==0);e.castable=true
 local desire=s.module.ConsiderE(true);assert(desire==0,'self candidate used the stationary victim profile')
end)

local function fastSelf()
 local s=selfBind();s.bot.GetCurrentMovementSpeed=function()return 400 end
 s.target.GetCurrentMovementSpeed=function()return 300 end;return s
end
test('self pursuit uses the existing conservative30 degree outward component',function()
 local s=fastSelf();s.target.GetCurrentMovementSpeed=function()return 345 end
 s.module.SkillsComplement();assert(#s.actions==0)
end)
test('a pursuer that may close inside the chase cone still allows the original bind',function()
 local s=fastSelf();s.target.GetCurrentMovementSpeed=function()return 347 end
 s.module.SkillsComplement();assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_shackles')
end)
test('equal minimum outward speed is not certified as strictly outrunning',function()
 local s=fastSelf();s.target.GetCurrentMovementSpeed=function()return 400*math.cos(math.rad(30)) end
 s.module.SkillsComplement();assert(#s.actions==1)
end)
test('ordinary slower retreat retains the existing self-bind opportunity',function()
 local s=selfBind();s.bot.GetCurrentMovementSpeed=function()return 285 end
 s.target.GetCurrentMovementSpeed=function()return 310 end
 s.module.SkillsComplement();assert(#s.actions==1)
end)
test('a rooted actor cannot use nominal fast speed as escape evidence',function()
 local s=fastSelf();s.bot.IsRooted=function()return true end
 s.module.SkillsComplement();assert(#s.actions==1)
end)
test('an already-reached instantaneous control remains unpreventable by a new bind',function()
 local s=fastSelf();s.target.x=100
 s.module.SkillsComplement();assert(#s.actions==0)
end)
test('no chase observation cannot manufacture a walking-caster exemption',function()
 local s=fastSelf();s.j.IsChasingTarget=function()return false end
 s.module.SkillsComplement();assert(#s.actions==0)
end)
test('fast self still cannot approach outside the owned bind cast range',function()
 local s=fastSelf();s.target.x=470;s.module.SkillsComplement();assert(#s.actions==0)
end)
test('own existing queued action is retained before any self-peel admission',function()
 local s=fastSelf();s.bot.NumQueuedActions=function()return 1 end
 s.module.SkillsComplement();assert(#s.actions==0)
end)
test('hidden pursuer cannot expose movement speed for self-peel',function()
 local s=fastSelf();s.target.visible=false
 s.target.GetCurrentMovementSpeed=function()error('hidden movement speed')end
 s.module.SkillsComplement();assert(#s.actions==0)
end)
test('fast movement does not change original stationary teleport interruption risk',function()
 local s=fastSelf();local decision=s.j.GetTeleportDecision(s.bot,nil)
 assert(decision.state=='deny' and decision.reason=='visible-control','walking self profile leaked into stationary TP assessment')
 assert(#s.actions==0)
end)
test('fast movement cannot certify a stationary offensive bind under another controller',function()
 local s=fastSelf();s.bot.hp=200;local target=s.unit(350)
 assert(not s.j.CanStartOffensiveLaneChannel(s.bot,s.abilities.shadow_shaman_shackles,target))
 assert(#s.actions==0)
end)
test('fast self retains the earlier in-range instant escape priority',function()
 local s=fastSelf();s:activate('shadow_shaman_voodoo',1)
 s.module.ConsiderW=function()return .9,s.target,'W-Retreat'end
 s.module.SkillsComplement();assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_voodoo')
end)
test('repeated fast self-peel queries cannot create a timer or emit actions',function()
 local s=fastSelf();for i=1,4 do s.module.SkillsComplement()end
 assert(#s.actions==0 and not s.bot.publicLaneRetreat and not s.bot.publicLaneEscapeSpell)
end)
-- R411 self-peel: measure the race both while moving and on stopping.
local function movingBind(x,own,enemy)
 local s=selfBind()
 s.clock=325.4;s.env.BOT_ACTION_TYPE_MOVE_TO=2
 s.bot.GetCurrentActionType=function()return 2 end
 s.bot.GetCurrentMovementSpeed=function()return own or 285 end
 s.target.GetCurrentMovementSpeed=function()return enemy or 310 end
 s.target.x=x
 return s
end
local function expectBind(s,want)
 s.module.SkillsComplement()
 if want then assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_shackles','missed needed bind')
 else assert(#s.actions==0,'stopped moving to bind') end
end
test('R411 325.233 long pursuit keeps moving',function()expectBind(movingBind(433.092),false)end)
test('R411 325.400 second evaluation still keeps moving',function()expectBind(movingBind(390.797),false)end)
test('closing at a crawl is not an urgent pursuit',function()expectBind(movingBind(376,400,347),false)end)
test('zero closing speed allows continued retreat',function()expectBind(movingBind(376,400,400*math.cos(math.rad(30))),false)end)
test('avoid stopping against an already close controller',function()expectBind(movingBind(255),false)end)
test('close but cast can finish before release',function()expectBind(movingBind(300),true)end)
test('faster pursuer closes during bind',function()expectBind(movingBind(390,285,390),true)end)
test('slowed runner can still need bind',function()expectBind(movingBind(390,150,310),true)end)
test('moving rooted actor does not have outward speed',function()
 local s=movingBind(390);s.bot.IsRooted=function()return true end;expectBind(s,true)
end)
test('walking estimate cannot clear stationary TP',function()
 local s=movingBind(390);local d=s.j.GetTeleportDecision(s.bot,nil)
 assert(d.state=='deny' and d.reason=='visible-control')
end)
test('movement without chase does not allow an approach',function()
 local s=movingBind(300);s.j.IsChasingTarget=function()return false end;expectBind(s,false)
end)
test('no need to bind an out of mana pursuer',function()
 local s=movingBind(300);s.target.mana=0;expectBind(s,false)
end)
test('re-evaluation after a turn has no stale deadline',function()
 local s=movingBind(390);expectBind(s,false);s.target.x=300;expectBind(s,true)
end)
local function salveLeg()
 local s=retreatWithReentryProjection(251.6,410,950,216.8)
 s.clock,s.bot.v.x,s.bot.v.hp=252.6,-306,539
 s.bot.v.modifiers={modifier_flask_healing=true}
 s.damage,s.reentryDamage=57,141.4
 local original=s.j.GetVisibleThreatBudget
 s.j.GetVisibleThreatBudget=function(...)
  local r=original(...)
  r.recoveryBreakDamage=s.breaking or 57
  return r
 end
 return s
end
test('R412 survivable early release still exposes a live salve',function()
 local s=salveLeg();local leg=s.bot.publicLaneRetreat;local deadline=leg.deadline
 assert(s.roam.GetDesire()==1.10);s.roam.Think()
 assert(s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
 assert(s.movements()[#s.movements()].x==-600)
end)
test('R412 arrival does not buy a second salve leg',function()
 local s=salveLeg();s.bot.v.x=-558;assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
end)
test('R412 expiry does not buy a second salve leg',function()
 local s=salveLeg();s.clock=s.bot.publicLaneRetreat.deadline+.1
 assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
end)
test('R412 chip cannot hold a survivable walk',function()
 local s=salveLeg();s.breaking=0;assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
end)
test('R412 tango is not a breakable salve',function()
 local s=salveLeg();s.bot.v.modifiers={modifier_tango_heal=true}
 assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
end)
test('R412 no hero contact frees the route',function()
 local s=salveLeg();s.damage=0;s.j.GetVisibleThreatBudget=function()
  return {damage=0,heroDamage=0,heroObservationHorizon=3,disengage=false,fieldPresent=false,dotDamage=0,possibleDotDamage=0}
 end
 assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
end)
test('R412 ready creep shot still releases',function()
 local s=salveLeg();s.j.HasLaningCreepShot=function()return true end
 assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
end)
-- R420 582s, hero still under Hex. Test the real Q selector and queue.
local function retreatShock()
    local s=attackHero('shadow_shaman')
    s.clock,s.leaving,s.bot.hp,s.target.hp,s.target.x=582,true,652,979,172
    s.env.LANE_TOP,s.env.LANE_MID,s.env.LANE_BOT=1,2,3
    function s.bot:GetAssignedLane()return 3 end
    s.module.ConsiderW=function()return 0 end
    s.module.ConsiderR=function()return 0 end
    s.j.IsGoingOnSomeone=function()return false end
    s.j.IsInTeamFight=function()return false end
    s.j.IsDisabled=function()return true end
    s.j.IsRetreating=function()return true end
    s:activate('shadow_shaman_ether_shock',2)
    return s
end
test('R420 spend the remaining hex walking out, not casting damage',function()
    local s=retreatShock()
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('linked exit under Shadow Word keeps distance even after hex',function()
    local s=retreatShock();s.j.IsDisabled=function()return false end
    s.bot.modifiers={modifier_warlock_fatal_bonds=true,modifier_warlock_shadow_word=true}
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('native early retreat does not stop to shock a disabled pursuer',function()
    local s=retreatShock();s.leaving=false
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('in-range finisher retains precedence on a committed exit',function()
    local s=retreatShock();s.kill=true
    s.module.SkillsComplement();assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_ether_shock')
end)
test('native retreat keeps ordinary return fire on an active pursuer',function()
    local s=retreatShock();s.leaving=false;s.j.IsDisabled=function()return false end
    s.module.SkillsComplement();assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_ether_shock')
end)
test('the native mid retreat policy is unchanged',function()
    local s=retreatShock();s.leaving=false;function s.bot:GetAssignedLane()return 2 end
    s.module.SkillsComplement();assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_ether_shock')
end)
test('late native retreat policy is unchanged',function()
    local s=retreatShock();s.leaving=false;s.clock=600
    s.module.SkillsComplement();assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_ether_shock')
end)
for _,mark in ipairs({'modifier_warlock_fatal_bonds','modifier_warlock_shadow_word'})do
    test('isolated '..mark..' does not suppress return fire by itself',function()
        local s=retreatShock();s.j.IsDisabled=function()return false end
        s.leaving=false -- isolated modifier without a safety decision
        s.bot.modifiers={[mark]=true}
        s.module.SkillsComplement();assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_ether_shock')
    end)
end

-- R458. Exercise the hero coordinator and actual queue preparation. Supply
-- the lane decision, not the chosen spell or a replacement queue writer.
local function exitCast(reason)
    local s=retreatShock()
    s.clock,s.bot.hp,s.bot.maxhp,s.bot.mana=231.733,496,760,237
    s.target.name,s.target.x,s.target.hp='npc_dota_hero_dragon_knight',390,500
    s.j.IsEndingLaneTrade=s.liveEnding
    s.j.IsDisabled=function()return false end
    s.j.SetQueuePtToINT=s.actualSetQueuePtToINT
    s.j.IsPTReady=function()return true end
    s.j.SetQueueUseSoulRing=function()end
    s.exit=reason and {reason=reason,sideSafety=true,destination={x=-540,y=260}} or nil
    s.j.ShouldDisengageLane=function()
        return s.emergency==true,{laneExit=s.exit,damage=259,heroDamage=259}
    end
    return s
end
local function noClear(s)
    s.module.SkillsComplement()
    assert(not s.cleared and #s.actions==0,'safety order replaced')
end
local function shock(s)
    s.module.SkillsComplement()
    assert(s.cleared and #s.actions==1 and s.actions[1][2]=='shadow_shaman_ether_shock','lost useful Q')
end
for _,name in ipairs({'control-exposure','finish-retreat-leg','lane-reentry-unsafe',
    'trade-survival-reserve','lost-pursuit','unreachable-pursuit','retreat-route-changed'})do
    test('R458 movement before return fire on '..name,function()
        local s=exitCast(name)
        if name=='trade-survival-reserve' then
            s.clock,s.bot.hp,s.target.name=161.333,416,'npc_dota_hero_warlock'
            s.bot.modifiers={modifier_warlock_fatal_bonds=true}
        end
        noClear(s)
    end)
end
for _,mark in ipairs({'modifier_warlock_fatal_bonds','modifier_warlock_shadow_word'})do
    test('R458 active withdrawal still owns movement with only '..mark,function()
        local s=exitCast('control-exposure');s.bot.modifiers={[mark]=true};noClear(s)
    end)
end
test('R458 emergency can exist without an ordinary waypoint',function()
    local s=exitCast();s.emergency=true;noClear(s)
end)
test('R458 emergency opt-in leaves original caller unchanged',function()
    local s=exitCast();s.emergency=true
    assert(not s.j.IsEndingLaneTrade(s.bot) and s.j.IsEndingLaneTrade(s.bot,true))
end)
test('R458 native return fire after safety release',function()
    local s=exitCast('control-exposure');noClear(s)
    s.exit=nil;s.clock=s.clock+.3;shock(s)
end)
test('R458 already in range kill during safety exit',function()
    local s=exitCast('finish-retreat-leg');s.kill=true;shock(s)
end)
test('R458 emergency in range kill',function()
    local s=exitCast();s.emergency=true;s.kill=true;shock(s)
end)
test('R458 no extension to chase a kill',function()
    local s=exitCast('finish-retreat-leg');s.kill=true
    s.target.x=s.abilities.shadow_shaman_ether_shock:GetCastRange()+30;noClear(s)
end)
test('R458 preserve lane swing before any spell preparation',function()
    local s=exitCast('control-exposure');s.kill=true;s.j.IsAttacking=function()return true end;noClear(s)
end)
test('R458 teamfight and attack fallbacks cannot clear a move',function()
    local s=exitCast('finish-retreat-leg')
    s.j.IsGoingOnSomeone=function()return true end;s.j.IsInTeamFight=function()return true end
    noClear(s)
end)
test('R458 no mindless reissue on consecutive callbacks',function()
    local s=exitCast('control-exposure');noClear(s)
    s.exit.reason='finish-retreat-leg'
    for n=1,5 do s.clock=s.clock+.1;noClear(s)end
end)
test('R458 do not consult a hidden target',function()
    local s=exitCast('control-exposure')
    s.bot.GetNearbyHeroes=function()return {}end
    function s.target:GetHealth()error('fog health')end
    noClear(s)
end)
test('R458 usable hex stays ahead of damage-only shock',function()
    local s=exitCast('control-exposure');s:activate('shadow_shaman_voodoo',1)
    s.module.ConsiderW=function(leaving)assert(leaving);return .9,s.target,'W-Retreat'end
    s.module.SkillsComplement()
    assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_voodoo')
end)
test('R458 defensive bind can win after rejecting damage-only shock',function()
    local s=exitCast('control-exposure')
    s:activate('shadow_shaman_shackles',1)
    s.j.GetLaneSelfPeelChannel=function()return s.target end
    s.module.SkillsComplement()
    assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_shackles')
end)
test('R458 ordinary retreat without lane withdrawal still returns fire',function()
    shock(exitCast())
end)
test('R458 top lane withdrawal uses the same priority',function()
    local s=exitCast('control-exposure');s.bot.GetAssignedLane=function()return 1 end;noClear(s)
end)
test('R458 mid, post-lane and dead legs give no new authority',function()
    local s=exitCast('control-exposure');s.bot.GetAssignedLane=function()return 2 end;shock(s)
    s=exitCast('control-exposure');s.clock=600;shock(s)
    s=exitCast('control-exposure');s.clock=601
    s.bot.publicLaneRetreat={sideSafety=true,started=599,deadline=601,lane=3};shock(s)
end)
test('R458 actual unexpired move can cross minute ten',function()
    local s=exitCast('finish-retreat-leg');s.clock=600
    s.bot.publicLaneRetreat={sideSafety=true,started=599,deadline=601,lane=3}
    noClear(s)
end)

test('R458 same-frame TeamRoam dispatch survives the real skill callback',function()
    local p=opening()
    p.bot.v.name='npc_dota_hero_shadow_shaman'
    p.clock,p.bot.v.hp,p.bot.v.maxhp=231.733,496,760
    p.enemies[1].v.damage=101
    assert(p.roam.GetDesire()==1.10)
    p.roam.Think()
    local leg=p.bot.publicLaneRetreat
    assert(leg and #p.movements()==1)
    local s=exitCast()
    s.j.IsEndingLaneTrade=function(_,includeEmergency)
        return p.j.IsEndingLaneTrade(p.bot,includeEmergency)
    end
    noClear(s)
    assert(p.bot.publicLaneRetreat==leg and leg.started==p.clock)
    p.clock,p.bot.v.x,p.bot.v.action=p.clock+.3,-90,2
    noClear(s)
    assert(#p.movements()==1 and p.bot.publicLaneRetreat==leg)
end)

for _, error in ipairs(errors) do print('FAIL '..error) end
print(string.format('Opening trade exit: %d passed, %d failed',passed,#errors))
assert(#errors==0)
