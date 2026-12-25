-- R408 includes pre-expiry Blast ticks. Synthetic HP boundaries follow the revised budget.
-- R369. Non-pilot WL. Trace: first emergency submitted at 328.067,
-- clear of immediate lethality at 328.400, then a new attack animation
-- at 328.733 and projectile to WK at 329.000. Hero positions and health
-- are recorded, enemy locations approximated from adjacent replay frames.
-- Attack timing and mitigation fit the two budgets, not hidden cooldowns.
local shared=dofile('tests/baseline/side_safety_assertions.lua')
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local ability=dofile('tests/baseline/patch742_fixture.lua')('shadow_shaman').ability
local function forbidden() error('hidden or private input') end
local function scene()
    local s=opening()
    local e,b=s.env,s.bot.v
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT=2,4
    e.BOT_ACTION_TYPE_IDLE,e.BOT_ACTION_TYPE_ATTACK,e.BOT_ACTION_TYPE_NONE=1,4,0
    e.DAMAGE_TYPE_MAGICAL=2
    b.name,b.pid,b.level='npc_dota_hero_warlock',4,5
    b.x,b.y,b.hp,b.maxhp,b.range,b.damage,b.regen=-6276,3193,446,820,600,57,4
    b.point,b.interval,b.speed,b.move,b.projectileSpeed=.3,1.51,1.12,345,1200
    b.mode,b.action,b.activity,b.recentDamage,b.lane=1,1,1502,true,e.LANE_TOP
    s.clock,s.game=328.067,478.467
    function s.bot:GetAssignedLane() return b.lane end
    function s.bot:IsMagicImmune() return b.magicImmune==true end
    function s.bot:GetCurrentActiveAbility() return b.active end
    function s.bot:GetActualIncomingDamage(d,k)
        return k==e.DAMAGE_TYPE_MAGICAL and math.floor(d*.7+.5) or d
    end
    s.j.GetTeamFountain=function() return {x=-7175,y=-6670} end
    s.j.GetLocationTowardDistanceLocation=function(bot,point,step)
        local p=bot:GetLocation()
        local k=step/e.GetUnitToLocationDistance(bot,point)
        return {x=p.x+k*(point.x-p.x),y=p.y+k*(point.y-p.y)}
    end
    s.wk=s.unit{hero=true,team=3,pid=7,name='npc_dota_hero_skeleton_king',level=5,
        x=-6238,y=3484,hp=867,maxhp=1010,mana=243,range=150,point=.45,interval=1.65,damage=65,move=315}
    s.ss=s.unit{hero=true,team=3,pid=8,name='npc_dota_hero_shadow_shaman',level=4,
        x=-6141,y=3758,hp=727,maxhp=760,mana=364,range=400,point=.24,interval=1.39,damage=65,move=315}
    s.blast,s.shock=ability('skeleton_king_hellfire_blast'),ability('shadow_shaman_ether_shock')
    s.blast.level,s.shock.level=2,2
    s.shock.GetCooldownTimeRemaining,s.blast.GetCooldownTimeRemaining=forbidden,forbidden
    for _,u in ipairs({s.wk,s.ss}) do
        function u:GetMana() return self.v.mana end
        function u:IsSilenced() return self.v.silenced==true end
        function u:GetCurrentActiveAbility() return self.v.active end
        function u:GetAbilityTarget() return self.v.target end
    end
    function s.wk:GetAbilityInSlot(i) if i==0 then return s.blast end end
    function s.ss:GetAbilityInSlot(i) if i==0 then return s.shock end end
    s.enemies,s.nearby={s.wk,s.ss},{}
    return s
end
local function clear(s)
    local b=s.bot.v
    s.clock,s.game=328.400,478.8
    b.x,b.y,b.hp,b.mode,b.action,b.activity=-6286,3079,447,16,2,1502
    s.wk.v.x,s.wk.v.y=-6243,3446
    s.ss.v.x,s.ss.v.y=-6149,3666
end
local function begin(s)
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(panic and r.lethal and not r.fieldPresent and not r.sideLaneRetreatRouting)
    assert(s.roam.GetDesire()==1.25 and not s.bot.publicLaneRetreat and #s.actions==0)
    s.bot.v.mode=16
    s.roam.Think()
    assert(#s.movements()==1)
    return s.movements()[1]
end
local function live()
    local s=scene()
    s.first=begin(s)
    clear(s)
    return s
end
local function finish(s)
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(not panic and not r.fieldPresent)
    assert(r.laneExit and r.laneExit.reason=='finish-retreat-leg','ordinary exit lost')
    assert(r.laneExit.destination==s.first and s.roam.GetDesire()==1.10)
end
local function release(s)
    shared.pending(s) -- actual receipt, current reserve, original deadline and no query-side writes
end
local function fog(s)
    s.ss.v.hidden=true
    s.ss.GetHealth,s.ss.GetLocation,s.ss.GetMana,s.ss.GetAbilityInSlot=forbidden,forbidden,forbidden,forbidden
end
local passed,failed=0,{}
local function test(label,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else failed[#failed+1]=label..' '..tostring(err) end
end
test('328.067 to 328.400 public danger crosses only the lethal threshold',function()
    local s=scene()
    assert(s.blast:GetManaCost()==110 and s.shock:GetManaCost()==105)
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(panic and r.damage==519 and r.heroDamage==519 and #r.heroPlans==2)
    local p=begin(s)
    assert(math.abs(p.x+6330)<1 and math.abs(p.y-2596)<1)
    clear(s)
    local distance=s.env.GetUnitToLocationDistance(s.bot,p)
    assert(distance>484 and distance<487)
    local urgent,after=s.j.ShouldDisengageLane(s.bot)
    assert(not urgent and after.damage==426 and after.heroDamage==426)
    assert(after.heroThreatSources[s.wk] and after.heroThreatSources[s.ss])
    assert(s.bot:GetHealth()+3*s.bot:GetHealthRegen()-after.damage<.30*s.bot:GetMaxHealth())
end)
test('arrival rechecks survival before ending the submitted route',function()
    local s=live()
    local receipt=assert(s.bot.publicLaneRetreat,'no movement receipt')
    assert(receipt.started==328.067 and receipt.destination==s.first)
    local deadline=receipt.deadline
    assert(deadline>s.clock)
    for i=0,6 do
        s.clock=328.4+i/30
        finish(s)
        local n=#s.actions
        s.roam.Think()
        assert(#s.actions==n and #s.movements()==1)
        assert(s.bot.publicLaneRetreat==receipt and receipt.deadline==deadline)
    end
    s.clock=329.8
    local b=s.bot.v
    local dy=b.y-s.first.y
    b.x,b.y=s.first.x,s.first.y
    s.wk.v.y,s.ss.v.y=s.wk.v.y-dy,s.ss.v.y-dy
    release(s)
    assert(s.bot.publicLaneRetreat==receipt and receipt.completed,'arrival was not recorded before re-entry')
    s.clock=329.9
    release(s)
    assert(#s.movements()==1)
end)
test('desire alone cannot own a move',function()
    local s=scene()
    assert(s.roam.GetDesire()==1.25)
    clear(s)
    release(s)
    s.roam.Think()
    assert(#s.actions==0 and not s.bot.publicLaneRetreat)
end)
test('an unsent order while rooted is not a receipt',function()
    local s=scene()
    s.bot.v.rooted=true
    assert(s.roam.GetDesire()==1.25)
    s.roam.Think()
    assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
    s.bot.v.rooted=false
    clear(s)
    release(s)
end)
test('ordinary retreat without a preceding emergency does not own a leg',function()
    local s=scene()
    clear(s)
    release(s)
    assert(#s.actions==0)
end)
test('an expired request cannot buy another movement',function()
    local s=live()
    s.clock=assert(s.bot.publicLaneRetreat,'no move receipt').deadline
    release(s)
    s.clock=s.clock+.1
    release(s)
    assert(#s.movements()==1)
end)
test('return of lethal danger retains emergency priority',function()
    local s=live()
    s.bot.v.hp=300
    assert(s.j.ShouldDisengageLane(s.bot) and s.roam.GetDesire()==1.25)
end)
-- 328.233 is a real MOVE_TO sample between the two risk traces.
-- Keep the earlier pressure for this synthetic intermediate poll. A
-- second reader must not erase or restart an escape before danger falls.
test('read immediately after submission while the order is still queued',function()
    local s=scene()
    s.first=begin(s)
    local leg=assert(s.bot.publicLaneRetreat)
    -- The retreat submission trace itself contains queued=1. The
    -- intermediate callback is synthetic, not visible in the replay.
    s.bot.v.queued=1
    local n=#s.actions
    assert(s.j.ShouldDisengageLane(s.bot))
    assert(#s.actions==n and s.bot.publicLaneRetreat==leg)
    s.bot.v.queued=0
    clear(s)
    finish(s)
end)
test('same frame second Think cannot replace its own queued escape',function()
    local s=scene()
    s.first=begin(s)
    local leg=assert(s.bot.publicLaneRetreat)
    local deadline,n=leg.deadline,#s.actions
    s.bot.v.queued=1
    -- A second Think can still see the pre-movement activity and one
    -- command in the queue. Neither clearing nor reissuing is allowed.
    for i=1,2 do
        if i==2 then assert(s.roam.GetDesire()==1.25) end
        s.roam.Think()
        assert(#s.actions==n and #s.movements()==1,'same-frame movement was overwritten')
        assert(s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
    end
    s.bot.v.queued=0
    clear(s)
    finish(s)
end)
for _,callback in ipairs({'observer','bid','writer'}) do
    test('lethal intermediate '..callback..' keeps the original receipt',function()
        local s=scene()
        s.first=begin(s)
        local leg=assert(s.bot.publicLaneRetreat,'no escape to preserve')
        local deadline,count=leg.deadline,#s.actions
        s.clock,s.game=328.233,478.633
        local b=s.bot.v
        b.x,b.y,b.action=-6281,3136,2
        local panic,r=s.j.ShouldDisengageLane(s.bot)
        assert(panic and r.damage==491)
        if callback~='observer' then assert(s.roam.GetDesire()==1.25) end
        if callback=='writer' then s.roam.Think() end
        assert(#s.actions==count,'rewrote movement already in progress')
        assert(s.bot.publicLaneRetreat==leg and leg.deadline==deadline,'lost or renewed the first order')
        clear(s)
        finish(s)
        assert(s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
    end)
end
test('a fresh non-emergency poll cannot renew the release',function()
    local s=live()
    finish(s)
    s.clock,s.bot.v.action=328.5,1
    release(s)
    s.clock,s.bot.v.action=328.6,2
    release(s)
end)
for _,case in ipairs({
    {'no contact',function(s) s.enemies={} end},
    {'one remaining enemy',function(s)
        s.enemies={s.ss}
        local r=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
        assert(r.damage>201 and not r.disengage)
    end},
    {'no visibility',fog},
    {'safe again',function(s) s.bot.v.hp=760 end},
    {'stopped',function(s) s.bot.v.action=1 end},
    {'attacking',function(s) s.bot.v.action=4 end},
    {'new target',function(s) s.bot.v.target=s.wk end},
    {'committed attack',function(s) s.bot.v.attackTarget=s.wk end},
    {'windup',function(s) s.bot.v.activity=1503 end},
    {'casting',function(s) s.bot.v.casting=true end},
    {'channeling',function(s) s.bot.v.channel=true end},
    {'using',function(s) s.bot.v.using=true end},
    {'active spell',function(s) s.bot.v.active={IsInAbilityPhase=function()return true end} end},
    {'queue',function(s) s.bot.v.queued=1 end},
    {'root',function(s) s.bot.v.rooted=true end},
    {'stun',function(s) s.bot.v.stunned=true end},
    {'off lane',function(s) s.bot.v.lane=2 end},
    {'outside first ten',function(s) s.clock=600 end},
    {'clock reversed',function(s) s.clock=328 end},
    {'route blocked',function(s) s.env.IsLocationPassable=function() return false end end},
    {'interceptor',function(s) s.ss.v.x,s.ss.v.y=-6306,2850 end},
    {'within 96',function(s) s.bot.v.x,s.bot.v.y=s.first.x,s.first.y+96 end},
}) do
    test(case[1],function()
        local s=live()
        case[2](s)
        release(s)
        assert(#s.movements()==1)
    end)
end
for _,case in ipairs({
    {'new target',function(s) s.bot.v.target=s.ss end},
    {'attack begins',function(s) s.bot.v.activity=1503 end},
    {'caster hidden',fog},
    {'queue',function(s) s.bot.v.queued=1 end},
    {'not walking',function(s) s.bot.v.action=1 end},
}) do
    test('same frame '..case[1],function()
        local s=live()
        finish(s)
        case[2](s)
        local n=#s.actions
        s.roam.Think()
        if case[1]=='not walking' then
            assert(#s.movements()==2 and s.movements()[2]==s.first,'stopped unsafe order did not resume its original point')
        else assert(#s.actions==n and #s.movements()==1) end
        assert(s.bot.publicLaneRetreat and s.bot.publicLaneRetreat.sideSafety,'a changed action erased the actual safety owner')
    end)
end
print(string.format('Lane emergency leg: %d passed, %d failed',passed,#failed))
assert(#failed==0,table.concat(failed,' / '))
