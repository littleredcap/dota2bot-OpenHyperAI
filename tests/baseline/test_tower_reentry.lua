-- R355 9:02.033 actor, target position from the adjacent Shackles frames.
-- Exercise the actual TeamRoam selection, destination and command submission.
-- Test doubles supply the public observations. The threat split is synthetic:
-- three 61 attacks yield the sampled 183 total without simulating an enemy cast.
local opening = dofile('tests/baseline/opening_trade_fixture.lua')
local function scene()
    local s = opening()
    s.clock, s.game = 542.033, 692.933
    s.env.BOT_MODE_ATTACK, s.env.BOT_MODE_RETREAT = 2, 4
    s.env.BOT_ACTION_TYPE_ATTACK = 4
    local b = s.bot.v
    b.x, b.y, b.hp, b.maxhp, b.range, b.damage = 6397, -3163, 971, 1070, 150, 85
    b.mode, b.action, b.activity = 2, 4, 1502
    s.hit = 541.667
    function s.bot:WasRecentlyDamagedByTower(seconds)
        return s.hit ~= nil and s.clock-s.hit <= seconds
    end
    s.target = s.unit{hero=true,team=3,x=6381,y=-2890,hp=305,range=600,damage=61,interval=1.1}
    b.target = s.target
    s.enemies = {s.target}
    s.tower = s.unit{team=3,tower=true,building=true,x=6269,y=-2240,range=700}
    s.towers = {s.tower}
    s.nearby = {s.unit{pid=-1,x=6306,y=-3587}}
    s.j.GetTeamFountain = function() return {x=-7175,y=-6670} end
    s.j.GetLocationTowardDistanceLocation = function(bot,point,step)
        local loc = bot:GetLocation()
        local k = step/s.env.GetUnitToLocationDistance(bot,point)
        return {x=loc.x+k*(point.x-loc.x),y=loc.y+k*(point.y-loc.y)}
    end
    return s
end

local s = scene()
local emergency, risk = s.j.ShouldDisengageLane(s.bot)
assert(not emergency and risk.damage == 183 and risk.towerDamage == 0)
assert(risk.laneExit and risk.laneExit.reason=='tower-reentry', 'R355 resumed an uncommitted chase after taking tower fire')
assert(s.roam.GetDesire()==1.10 and not s.bot.publicLaneRetreat and #s.actions==0)
s.roam.Think()
local leg = assert(s.bot.publicLaneRetreat)
local dest = leg.destination
assert(#s.movements()==1 and s.movements()[1]==dest and not s.bot:GetTarget())
assert(s.env.GetUnitToLocationDistance(s.tower,dest)>s.env.GetUnitToUnitDistance(s.tower,s.bot))
assert(s.env.GetUnitToLocationDistance(s.target,dest)>s.env.GetUnitToUnitDistance(s.target,s.bot))
for _,call in ipairs(s.actions) do assert(call[1]~='clear') end

local deadline = leg.deadline
s.clock, s.bot.v.action = 542.5, s.env.BOT_ACTION_TYPE_MOVE_TO
assert(s.roam.GetDesire()==1.10)
s.roam.Think()
assert(#s.movements()==1 and s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
s.clock, s.bot.v.x, s.bot.v.y = 544.1, dest.x, dest.y
assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
s.clock, s.bot.v.x, s.bot.v.y = 544.2, 6397, -3163
s.bot.v.target, s.bot.v.action = s.target, s.env.BOT_ACTION_TYPE_ATTACK
assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat, 'polling refreshed old tower damage')

local expired=scene()
assert(expired.roam.GetDesire()==1.10)
expired.roam.Think()
expired.clock=expired.bot.publicLaneRetreat.deadline+0.033
expired.bot.v.target=expired.target
assert(expired.roam.GetDesire()==0 and not expired.bot.publicLaneRetreat and #expired.movements()==1)

local function forbidden() error('read a hidden unit') end
local protected = {
    {'no tower damage',function(x) x.hit=nil end},
    {'old shot',function(x) x.hit=538 end},
    {'destroyed tower',function(x) x.tower.v.dead=true end},
    {'friendly tower',function(x) x.tower.v.team=2 end},
    {'outside enemy tower',function(x) x.target.v.x=5797 end},
    {'mid lane',function(x) x.bot.GetAssignedLane=function() return x.env.LANE_MID end end},
    {'end of pilot window',function(x) x.clock=600; x.hit=599.8 end},
    {'ranged support',function(x) x.bot.v.name='npc_dota_hero_shadow_shaman'; x.bot.v.range=400 end},
    {'one attack kills',function(x) x.target.v.hp=x.bot.v.damage end},
    {'in reach',function(x) x.target.v.y=-2980 end},
    {'creep target',function(x) x.bot.v.target=x.nearby[1] end},
    {'committed creep attack',function(x) x.bot.v.attackTarget=x.nearby[1] end},
    {'unresolved windup',function(x) x.bot.v.activity=1503 end},
    {'creep windup',function(x) x.bot.v.attackTarget=x.nearby[1]; x.bot.v.activity=1503 end},
    {'hero windup',function(x) x.bot.v.attackTarget=x.target; x.bot.v.activity=1503 end},
    {'spell in queue',function(x) x.bot.v.queued=1 end},
    {'current cast',function(x) x.bot.v.casting=true end},
    {'lane action',function(x) x.bot.v.mode=x.env.BOT_MODE_LANING end},
    {'ordinary movement',function(x) x.bot.v.action=x.env.BOT_ACTION_TYPE_MOVE_TO end},
    {'no lane creeps',function(x) x.nearby={} end},
    {'no valid point',function(x) x.env.IsLocationPassable=function() return false end end},
    {'dead target',function(x)
        x.enemies={x.unit{team=3,hero=true,x=6250,y=-3100,damage=45}}
        x.target.v.dead=true
    end},
    {'fogged tower',function(x)
        x.tower.v.hidden=true
        x.tower.GetAttackRange,x.tower.GetLocation,x.tower.GetTeam=forbidden,forbidden,forbidden
    end},
    {'stale hidden target',function(x)
        x.enemies={x.unit{team=3,hero=true,x=6250,y=-3100,damage=45}}
        x.target.v.hidden=true
        x.target.GetHealth,x.target.GetLocation,x.target.GetTeam=forbidden,forbidden,forbidden
    end},
}
for _,case in ipairs(protected) do
    local x=scene()
    case[2](x)
    assert(x.roam.GetDesire()==0 and #x.actions==0 and not x.bot.publicLaneRetreat,case[1])
end
local stale=scene()
assert(stale.roam.GetDesire()==1.10)
stale.clock,stale.bot.v.activity,stale.bot.v.attackTarget=542.067,1503,stale.nearby[1]
stale.roam.Think()
assert(#stale.movements()==0 and not stale.bot.publicLaneRetreat)
-- R470 348.167 to 348.200. A successful bid changes mode and clears both
-- the action and raw target. The tower and target must still qualify at Think.
local function handoff(real,keep,change)
    local x=scene()
    local b=x.bot.v
    x.env.BOT_ACTION_TYPE_IDLE,x.env.BOT_ACTION_TYPE_NONE=1,0
    if real then
        x.clock,x.hit=348.167,348.133
        b.x,b.y,b.hp=6625,-3056,860
        x.target.v.x,x.target.v.y,x.target.v.hp=6623,-2776,618
    end
    assert(x.roam.GetDesire()==1.10 and #x.actions==0)
    b.mode,b.action=16,1
    if not keep then b.target=nil end
    x.roam.OnStart()
    x.clock=x.clock+0.033
    if change then change(x,b) end
    x.roam.Think()
    return x
end
local function shot(x,deny)
    local unit=x.unit{team=deny and 2 or 3,pid=-1,hp=30,x=6400,y=-3180,
        name=deny and 'npc_dota_creep_goodguys_melee' or 'npc_dota_creep_badguys_melee'}
    if deny then x.friendly={unit} else x.nearby={unit} end
    assert(x.j.HasLaningCreepShot(x.bot,.1,true))
end
local cases={
    {'R470 cleared',true,nil,true},
    {'R355 cleared',true},
    {'target retained',true,nil,false,true},
    {'attack retained',true,function(x,b)b.action=4 end,false,true},
    {'action none',true,function(x,b)b.action=0 end},
    {'repeat bid before first Think',true,function(x)assert(x.roam.GetDesire()==1.10)end},
    {'receipt released',false,function(x)x.roam.OnEnd()end},
    {'target dead',false,function(x)x.target.v.dead=true end},
    {'hidden tower replaced',false,function(x)x.tower.v.hidden=true;x.tower.GetAttackRange=forbidden end},
    {'target no longer hostile',false,function(x)x.target.v.team=2 end},
    {'no nearby wave',false,function(x)x.nearby={} end},
    {'old hit',false,function(x)x.clock=x.hit+1.1 end},
    {'new target',false,function(x,b)b.target=x.nearby[1] end},
    {'committed',false,function(x,b)b.attackTarget=x.target end},
    {'windup',false,function(x,b)b.activity=1503 end},
    {'channel',false,function(x,b)b.channel=true end},
    {'casting',false,function(x,b)b.casting=true end},
    {'queue',false,function(x,b)b.queued=1 end},
    {'different movement',false,function(x,b)b.action=2 end},
    {'one hit kill',false,function(x,b)x.target.v.hp=b.damage end},
    {'in reach',false,function(x)x.target.v.y=-2980 end},
    {'out of tower',false,function(x)x.target.v.x=5797 end},
    {'tower gone',false,function(x)x.towers={} end},
    {'other tower',false,function(x)x.towers={x.unit{team=3,building=true,tower=true,range=700,x=6269,y=-2240}}end},
    {'fogged target',false,function(x)x.target.v.hidden=true;x.target.GetHealth=forbidden end},
    {'fogged tower',false,function(x)x.tower.v.hidden=true;x.tower.GetLocation=forbidden end},
    {'no path',false,function(x)x.env.IsLocationPassable=function()return false end end},
    {'last hit',false,function(x)shot(x,false)end},
    {'deny',false,function(x)shot(x,true)end},
}
local failures=0
for _,case in ipairs(cases) do
    local started,x=pcall(handoff,case[4],case[5],case[3])
    local ok=started and #x.movements()==(case[2] and 1 or 0) and (x.bot.publicLaneRetreat~=nil)==case[2]
    if ok and case[2] then
        local dest=x.movements()[1]
        ok=x.env.GetUnitToLocationDistance(x.tower,dest)>x.env.GetUnitToUnitDistance(x.tower,x.bot)
        x.bot.v.action=x.env.BOT_ACTION_TYPE_MOVE_TO
        x.clock=x.clock+0.033
        x.roam.Think()
        ok=ok and #x.movements()==1
    end
    if not ok then failures=failures+1;print('tower handoff failed',case[1],started and #x.movements() or x) end
end
assert(failures==0,failures)
print(string.format('Tower reentry: %d passed, 0 failed',#protected+4+#cases))
