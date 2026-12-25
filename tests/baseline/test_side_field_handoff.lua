-- R408 includes pre-expiry Blast ticks. Synthetic HP boundaries follow the revised budget.
-- R364 top. Trace samples give the actor position, health, order, field
-- state, spell plans and 3s damage. Visible enemies use adjacent replay
-- samples. Synthetic attack timing and mitigation fit the sampled totals.
-- These tests exercise the real selection and movement writer, not a path
-- simulation or a claim that either hero would have survived.
local shared=dofile('tests/baseline/side_safety_assertions.lua')
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local ability=dofile('tests/baseline/patch742_fixture.lua')('shadow_shaman').ability
local field='modifier_sniper_shrapnel_slow'
local function forbidden() error('hidden or private input') end
local function enemy(s,pid,name,x,y,range,damage,skill)
    local u=s.unit{hero=true,team=3,pid=pid,name='npc_dota_hero_'..name,
        x=x,y=y,range=range,damage=damage,hp=640,point=.46,interval=1.55}
    u.spell=ability(skill)
    u.spell.GetCooldownTimeRemaining=forbidden
    function u:GetMana() return 270 end
    function u:GetAbilityInSlot(slot) if slot==0 then return self.spell end end
    function u:GetAbilityByName(name) if name=='sniper_shrapnel' then return self.field end end
    return u
end
local function scene(warlock)
    local s=opening()
    local e,b=s.env,s.bot.v
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT=2,4
    e.BOT_ACTION_TYPE_ATTACK,e.BOT_ACTION_TYPE_NONE,e.DAMAGE_TYPE_MAGICAL=4,0,2
    b.lane,b.activity,b.modifiers=e.LANE_TOP,1502,{[field]=true}
    b.fountain,b.move,b.regen,b.recentDamage=11089,300,4,true
    function s.bot:GetAssignedLane() return b.lane end
    function s.bot:GetCurrentActiveAbility() return b.active end
    function s.bot:GetActualIncomingDamage(d,k)
        if k==e.DAMAGE_TYPE_MAGICAL then return math.floor(d*(warlock and .70 or .71)+.5) end
        return d
    end
    s.j.GetTeamFountain=function() return {x=-7175,y=-6670} end
    s.j.GetLocationTowardDistanceLocation=function(bot,point,step)
        local p=bot:GetLocation()
        local k=step/e.GetUnitToLocationDistance(bot,point)
        return {x=p.x+k*(point.x-p.x),y=p.y+k*(point.y-p.y)}
    end
    s.nearby={}
    s.wk=enemy(s,7,'skeleton_king',-5097,5715,150,65,'skeleton_king_hellfire_blast')
    s.wk.spell.level=2
    s.sniper=enemy(s,5,'sniper',-5174,4900,850,58,'sniper_assassinate')
    s.sniper.v.point,s.sniper.v.interval=.2,1.2
    s.sniper.field=ability('sniper_shrapnel')
    s.enemies={s.wk}
    if warlock then
        s.clock=518.467
        b.name,b.pid,b.range='npc_dota_hero_warlock',4,600
        b.x,b.y,b.hp,b.maxhp,b.mode,b.action=-5851,5092,735,820,16,4
        b.target=s.unit{team=2,pid=-1,name='npc_dota_creep_goodguys_melee',x=-5851,y=5722,hp=210}
        s.wk.v.x,s.wk.v.y=-5463,5423
    else
        s.clock=516.033
        b.name,b.pid,b.range='npc_dota_hero_dragon_knight',1,150
        b.x,b.y,b.hp,b.maxhp,b.mode,b.action=-5835,5194,327,1240,1,1
    end
    s.game=s.clock+149.833
    return s
end
local function submit(s)
    assert(s.roam.GetDesire()==1.25 and not s.bot.publicLaneRetreat and #s.actions==0)
    s.bot.v.mode=16
    s.roam.Think()
    assert(#s.movements()==1 and not s.bot:GetTarget() and s.bot.publicLaneFieldExit)
    s.bot.v.action=s.env.BOT_ACTION_TYPE_MOVE_TO
    return s.movements()[1]
end
local function clearDK(s)
    local b=s.bot.v
    s.clock,b.x,b.y,b.hp,b.modifiers=516.433,-5768,5087,344,{}
end
local function clearWL(s)
    local b=s.bot.v
    s.clock,b.x,b.y,b.hp,b.maxhp,b.modifiers=520.600,-5972,4450,732,860,{}
    s.wk.v.x,s.wk.v.y=-5862,4995
    s.enemies={s.wk,s.sniper}
end
local function exit(s,reason)
    local emergency,r=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and not r.fieldPresent and not s.bot.publicLaneFieldExit)
    assert(r.laneExit and r.laneExit.reason==reason,'expected '..reason)
    assert(s.roam.GetDesire()==1.10)
    return r.laneExit.destination
end
local function release(s)
    shared.pending(s) -- field and non-field receipts now use the same safety owner
end
local function near(p,x,y) return math.abs(p.x-x)<2 and math.abs(p.y-y)<2 end
local passed,failed=0,{}
local function test(name,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else failed[#failed+1]=name..': '..tostring(err) end
end
test('516.033 and 516.433 pressure',function()
    local s=scene()
    local urgent,r=s.j.ShouldDisengageLane(s.bot)
    assert(urgent and r.unknownField and r.damage==71,r.damage)
    assert(near(submit(s),-5902,4597))
    clearDK(s)
    local emergency,after=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and after.heroDamage==71 and s.bot:GetHealth()<s.bot:GetMaxHealth()*.30)
end)
test('518.467 and 520.600 pressure',function()
    local s=scene(true)
    local urgent,r=s.j.ShouldDisengageLane(s.bot)
    assert(urgent and r.unknownField and r.damage==163,r.damage)
    assert(near(submit(s),-5919,4496))
    clearWL(s)
    local emergency,after=s.j.ShouldDisengageLane(s.bot)
    local limit=s.bot:GetHealth()-s.bot:GetMaxHealth()*.30
    local longer=s.j.GetVisibleThreatBudget(s.bot,3+600/s.bot:GetCurrentMovementSpeed())
    assert(not emergency and after.heroDamage==431 and after.damage<limit,after.damage)
    assert(longer.damage>limit,longer.damage)
end)

test('516.433 DK finishes the submitted leg once',function()
    local s=scene()
    local first=submit(s)
    local leg=assert(s.bot.publicLaneRetreat,'field order not remembered')
    assert(first==leg.destination and leg.started==516.033)
    local deadline=leg.deadline
    clearDK(s)
    for frame=0,5 do
        s.clock=516.433+frame/30
        assert(exit(s,'finish-retreat-leg')==first)
        s.roam.Think()
        assert(#s.movements()==1 and s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
    end
    for _,call in ipairs(s.actions) do assert(call[1]~='clear' and call[1]~='attack') end
end)
test('520.600 WL rechecks current safety after every reached step',function()
    local s=scene(true)
    local first=submit(s)
    -- Unlike the observed repeated orders, the walking route stays fixed
    -- while safe. A newly visible Sniper prices the field at 30/s.
    s.clock,s.bot.v.x,s.bot.v.y,s.bot.v.hp=519.500,-5888,4790,716
    s.wk.v.x,s.wk.v.y=-5723,5269
    s.sniper.v.x,s.sniper.v.y,s.sniper.v.damage=-5163,4902,61
    s.enemies={s.wk,s.sniper}
    local emergency,r=s.j.ShouldDisengageLane(s.bot)
    assert(emergency and not r.unknownField and r.fieldDamage==63 and r.damage==497,r.damage)
    assert(s.roam.GetDesire()==1.25)
    s.roam.Think()
    assert(#s.movements()==1,'replaced an active safe escape')
    clearWL(s)
    s.sniper.v.x,s.sniper.v.y,s.sniper.v.damage=-5174,4900,58
    assert(s.env.GetUnitToLocationDistance(s.bot,first)<96)
    local second=exit(s,'lane-reentry-unsafe')
    assert(s.j.GetLocationToLocationDistance(first,second)>96)
    s.roam.Think()
    assert(#s.movements()==2 and s.j.GetLocationToLocationDistance(s.movements()[2],second)<.01)
    local leg=assert(s.bot.publicLaneRetreat)
    s.clock=520.633
    assert(exit(s,'finish-retreat-leg')==leg.destination)
    s.roam.Think()
    assert(#s.movements()==2)
    -- Keep pressure and last damage constant to exercise the renewal cap.
    s.clock,s.bot.v.x,s.bot.v.y=522.500,second.x,second.y
    s.wk.v.x,s.wk.v.y=second.x+110,second.y+545
    s.sniper.v.x,s.sniper.v.y=second.x+798,second.y+450
    assert(s.j.GetVisibleThreatBudget(s.bot,5).damage>474)
    release(s)
    assert(s.bot.publicLaneRetreat==leg and leg.completed and #s.movements()==2)
    s.clock=522.533
    release(s)
end)
test('stopped field order resumes the screened original point without a fresh lease',function()
    local s=scene(true)
    local first=submit(s)
    s.clock,s.bot.v.x,s.bot.v.y,s.bot.v.action=519.500,-5888,4790,0
    assert(s.roam.GetDesire()==1.25)
    s.roam.Think()
    local second=s.movements()[2]
    assert(second==first,'a stopped but still valid route was replaced')
    local deadline=s.bot.publicLaneRetreat.deadline
    clearWL(s)
    s.bot.v.action,s.bot.v.y=2,4620
    assert(s.env.GetUnitToLocationDistance(s.bot,second)>96 and s.bot.publicLaneRetreat.deadline==deadline)
    assert(exit(s,'finish-retreat-leg')==second)
    s.roam.Think()
    assert(#s.movements()==2)
end)
test('exact arrival boundary and no premature renewal',function()
    local s=scene()
    local first=submit(s)
    clearDK(s)
    s.bot.v.x,s.bot.v.y=first.x,first.y+97
    assert(exit(s,'finish-retreat-leg')==first)
    s.clock,s.bot.v.y=517.6,first.y+96
    -- At the original distance the projectile now arrives after the
    -- horizon. Move the pursuer closer for the unsafe boundary case.
    s.wk.v.y=s.wk.v.y-250
    exit(s,'lane-reentry-unsafe')
    assert(#s.movements()==1)
end)
test('arrival with a Blast too far away to land in three seconds',function()
    local s=scene()
    local first=submit(s)
    clearDK(s)
    s.bot.v.x,s.bot.v.y=first.x,first.y+97
    assert(exit(s,'finish-retreat-leg')==first)
    s.clock,s.bot.v.y=517.6,first.y+96
    local emergency,r=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and not r.laneExit and r.damage==0 and #s.movements()==1)
end)
test('an uncommitted raw target cannot replace an unsafe shared safety leg',function()
    local s=scene()
    submit(s)
    clearDK(s)
    exit(s,'finish-retreat-leg')
    s.bot.v.target,s.bot.v.action=s.wk,4
    local leg=s.bot.publicLaneRetreat;local deadline=leg.deadline
    s.roam.Think()
    assert(#s.movements()==2 and s.movements()[2]==leg.destination and leg.deadline==deadline)
end)
test('same-frame queue blocks clearance',function()
    local s=scene(true)
    submit(s)
    clearWL(s)
    exit(s,'lane-reentry-unsafe')
    s.bot.v.queued=1
    local before=#s.actions
    s.roam.Think()
    assert(#s.actions==before)
end)
test('bottom side',function()
    local s=scene()
    s.bot.v.lane=3
    submit(s)
    clearDK(s)
    exit(s,'finish-retreat-leg')
end)
test('no movement receipt on mere desire',function()
    local s=scene()
    assert(s.roam.GetDesire()==1.25 and #s.actions==0)
    clearDK(s)
    s.bot.v.mode=16
    s.roam.Think()
    assert(#s.actions==0 and not s.bot.publicLaneRetreat)
end)
test('root prevents real movement receipt',function()
    local s=scene()
    s.bot.v.rooted=true
    assert(s.roam.GetDesire()==1.25)
    s.roam.Think()
    assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
    clearDK(s)
    s.bot.v.rooted=false
    release(s)
end)
test('non-field emergency also owns one shared safety leg',function()
    local s=scene()
    s.bot.v.hp,s.bot.v.modifiers=40,{}
    assert(s.roam.GetDesire()==1.25)
    s.bot.v.mode=16
    s.roam.Think()
    assert(#s.movements()==1 and s.bot.publicLaneRetreat.sideSafety)
    clearDK(s)
    release(s)
end)
test('known nonlethal field alone cannot own a leg',function()
    local s=scene(true)
    s.enemies={s.sniper}
    s.bot.v.target,s.bot.v.mode=nil,1
    local emergency,r=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and r.fieldPresent and r.fieldDamage==63 and not r.laneExit)
    clearWL(s)
    release(s)
    assert(not s.bot.publicLaneRetreat)
end)
test('middle remains unchanged',function()
    local s=scene()
    s.bot.v.lane=2
    submit(s)
    clearDK(s)
    release(s)
    assert(not s.bot.publicLaneRetreat)
end)
test('pilot keeps its own existing retreat',function()
    local s=scene()
    s.bot.v.name='npc_dota_hero_skeleton_king'
    submit(s)
    local leg=assert(s.bot.publicLaneRetreat)
    clearDK(s)
    s.bot.v.recentDamage=false
    local urgent,r=s.j.ShouldDisengageLane(s.bot)
    assert(not urgent and r.sideLaneRetreatRouting and r.laneExit and r.laneExit.destination==leg.destination)
end)
for _,case in ipairs({
    {'no recent damage',function(s) s.bot.v.recentDamage=false end},
    {'no enemy',function(s) s.enemies={} end},
    {'no damage',function(s) s.wk.v.damage,s.wk.spell.level=0,0 end},
    {'unseen caster',function(s)
        s.wk.v.hidden=true
        s.wk.GetLocation,s.wk.GetMana,s.wk.GetAbilityInSlot=forbidden,forbidden,forbidden
    end},
    {'safe again',function(s) s.bot.v.hp=900 end},
    {'new target',function(s) s.bot.v.target=s.wk end},
    {'attack committed',function(s) s.bot.v.attackTarget=s.wk end},
    {'windup',function(s) s.bot.v.activity=1503 end},
    {'casting',function(s) s.bot.v.casting=true end},
    {'using',function(s) s.bot.v.using=true end},
    {'ability active',function(s) s.bot.v.active={IsInAbilityPhase=function()return true end} end},
    {'channel',function(s) s.bot.v.channel=true end},
    {'queued',function(s) s.bot.v.queued=1 end},
    {'root',function(s) s.bot.v.rooted=true end},
    {'deadline expired',function(s) s.clock=519.5 end},
    {'time reversed',function(s) s.clock=516 end},
    {'blocked route',function(s) s.env.IsLocationPassable=function() return false end end},
    {'interceptor on path',function(s) s.wk.v.x,s.wk.v.y=-5835,4850 end},
    {'off lane',function(s) s.bot.v.lane=2 end},
}) do
    test(case[1],function()
        local s=scene()
        submit(s)
        clearDK(s)
        case[2](s)
        release(s)
    end)
end
test('visible last hit at arrival',function()
    local s=scene(true)
    submit(s)
    clearWL(s)
    s.nearby={s.unit{team=3,pid=-1,hp=25,x=-5750,y=4500}}
    assert(s.j.HasLaningCreepShot(s.bot,.1,true))
    release(s)
end)
test('no safe continuation at arrival',function()
    local s=scene(true)
    submit(s)
    clearWL(s)
    s.env.IsLocationPassable=function() return false end
    release(s)
end)
test('field starts after lane window',function()
    local s=scene()
    s.clock=600
    submit(s)
    assert(not s.bot.publicLaneRetreat)
end)

test('WL extended-window trace contains the arrived handoff',function()
    local s=scene(true)
    local logs={}
    s.env.print=function(line) logs[#logs+1]=line end
    s.bot.xingyiLaneSafetyTrace=true
    submit(s)
    clearWL(s)
    exit(s,'lane-reentry-unsafe')
    s.roam.Think()
    local found=false
    for _,line in ipairs(logs) do
        if line:find('t=520.600 ',1,true) and line:find('reentryWindow=5.000',1,true) then
            assert(line:find('reentryLeg=arrived',1,true) and line:find('reentryOutcome=new-waypoint',1,true),line)
            found=true
        end
    end
    assert(found,'missing extended risk handoff trace')
end)
for _,deny in ipairs({false,true}) do
    test(deny and 'on-route safe deny' or 'on-route safe last hit',function()
        local s=scene(true)
        local first=submit(s)
        clearWL(s)
        s.bot.v.y=4620
        local creep=s.unit{team=deny and 2 or 3,pid=-1,hp=20,maxhp=550,x=-5740,y=4590,
            name=deny and 'npc_dota_creep_goodguys_melee' or 'npc_dota_creep_badguys_melee'}
        if deny then s.friendly={creep} else s.nearby={creep} end
        assert(s.env.GetUnitToLocationDistance(s.bot,first)>96)
        local margin=s.bot:GetHealth()-s.bot:GetMaxHealth()*.30
        assert(s.j.GetVisibleThreatBudget(s.bot,3).damage<margin)
        assert(s.j.GetVisibleThreatBudget(s.bot,5).damage>margin)
        assert(s.j.HasLaningCreepShot(s.bot,.1,true))
        release(s)
        assert(not s.bot.publicLaneRetreat)
    end)
end
test('healthy extended-window check with no creep finishes the original leg',function()
    local s=scene(true)
    local first=submit(s)
    clearWL(s)
    s.bot.v.y=4620
    assert(exit(s,'finish-retreat-leg')==first)
    s.roam.Think()
    assert(#s.movements()==1)
end)
print(string.format('Side field handoff: %d passed, %d failed',passed,#failed))
assert(#failed==0,table.concat(failed,' / '))
