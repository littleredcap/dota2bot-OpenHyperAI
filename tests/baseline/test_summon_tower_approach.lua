-- R356. Replay coordinates (9:47.6) with the observed native attack
-- ownership (9:46.667-9:48.033). No hero or active aura supplies a gate.
local opening = dofile('tests/baseline/opening_trade_fixture.lua')
local function scene()
    local s = opening()
    s.clock,s.game = 587.6,737.166
    s.env.BOT_MODE_ATTACK,s.env.BOT_MODE_RETREAT,s.env.BOT_ACTION_TYPE_ATTACK = 2,4,4
    s.enemies,s.nearby = {},{}
    local b=s.bot.v
    b.mode,b.action,b.activity,b.recentDamage=2,4,1502,false
    b.x,b.y,b.hp,b.maxhp,b.damage,b.move=5921,-3057,1176,1190,85,355
    s.bot.WasRecentlyDamagedByTower=function() return false end
    s.target=s.unit{name='npc_dota_warlock_golem',team=3,x=5795,y=-2415,hp=1499,maxhp=1500}
    s.tower=s.unit{team=3,tower=true,building=true,x=6269,y=-2240,range=700}
    s.towers,b.target={s.tower},s.target
    s.j.GetTeamFountain=function() return {x=-7175,y=-6670} end
    s.j.GetLocationTowardDistanceLocation=function(u,point,step)
        local loc=u:GetLocation()
        local k=step/s.env.GetUnitToLocationDistance(u,point)
        return {x=loc.x+k*(point.x-loc.x),y=loc.y+k*(point.y-loc.y)}
    end
    return s
end

local function admitted(s)
    local emergency,risk=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and risk.damage==0 and not risk.unknownField)
    assert(risk.laneExit and risk.laneExit.reason=='summon-tower-approach',
        'uncommitted native approach takes a pilot inside tower fire')
    assert(s.roam.GetDesire()==1.10 and #s.actions==0 and not s.bot.publicLaneRetreat)
    return s
end

local s=admitted(scene())
s.roam.Think()
local leg=assert(s.bot.publicLaneRetreat)
assert(#s.movements()==1 and not s.bot:GetTarget())
assert(s.env.GetUnitToLocationDistance(s.tower,leg.destination)>s.env.GetUnitToUnitDistance(s.tower,s.bot))
for _,call in ipairs(s.actions) do assert(call[1]~='clear') end
local deadline=leg.deadline
s.clock,s.bot.v.action=587.8,s.env.BOT_ACTION_TYPE_MOVE_TO
assert(s.roam.GetDesire()==1.10)
s.roam.Think()
assert(#s.movements()==1 and s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
s.clock,s.bot.v.x,s.bot.v.y=589.4,leg.destination.x,leg.destination.y
assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
-- The same stalled pursuit must not cause successive retreat commands.
s.clock,s.bot.v.x,s.bot.v.y,s.bot.v.target,s.bot.v.action=591,5921,-3057,s.target,4
assert(s.roam.GetDesire()==0 and #s.movements()==1)
s.clock=594
assert(s.roam.GetDesire()==0 and #s.movements()==1)
s.bot.v.last,s.clock=743.5,595
assert(s.roam.GetDesire()==1.10,'a different attack must allow a new decision')
local stalled=admitted(scene())
stalled.roam.Think()
stalled.clock,stalled.bot.v.target=stalled.bot.publicLaneRetreat.deadline+.1,stalled.target
assert(stalled.roam.GetDesire()==0 and #stalled.movements()==1)
assert(not stalled.bot.publicLaneRetreat)

local function support()
    local x=scene()
    x.bot.v.name,x.bot.v.range,x.bot.v.x,x.bot.v.y='npc_dota_hero_shadow_shaman',400,5663,-3079
    return x
end
local ss=support()
assert(ss.roam.GetDesire()==0,'the ranged hero can stop outside the tower')
ss.clock,ss.bot.v.x,ss.bot.v.y=588.6,5722,-2740
ss.target.v.x,ss.target.v.y=5534,-2234
admitted(ss)
-- A path can cross the tower even if the target is already beyond it.
local across=scene()
across.bot.v.x,across.bot.v.y=6269,-3040
across.target.v.x,across.target.v.y=6269,-1450
admitted(across)

local function forbidden() error('hidden state read') end
local cases={
    {'no visible tower',function(x) x.towers={} end},
    {'destroyed tower',function(x) x.tower.v.dead=true end},
    {'friendly tower',function(x) x.tower.v.team=2 end},
    {'outside path',function(x) x.target.v.x=4700 end},
    {'moving out from under tower',function(x) x.bot.v.y=-2480; x.target.v.x=4700 end},
    {'one hit',function(x) x.target.v.hp=x.bot.v.damage end},
    {'already in reach',function(x) x.target.v.y=-2930 end},
    {'locked attack',function(x) x.bot.v.attackTarget=x.target end},
    {'started attack',function(x) x.bot.v.activity=1503 end},
    {'queued spell',function(x) x.bot.v.queued=1 end},
    {'casting',function(x) x.bot.v.casting=true end},
    {'ability windup',function(x) x.bot.GetCurrentActiveAbility=function() return {IsInAbilityPhase=function()return true end} end end},
    {'no raw target',function(x) x.bot.v.target=nil end},
    {'lane movement',function(x) x.bot.v.mode=1 end},
    {'ordinary move',function(x) x.bot.v.action=x.env.BOT_ACTION_TYPE_MOVE_TO end},
    {'friendly summon',function(x) x.target.v.team=2 end},
    {'hero',function(x) x.target.v.hero=true end},
    {'lane creep',function(x) x.target.v.name='npc_dota_creep_badguys_ranged'; x.target.IsMinion=function() return true end end},
    {'neutral creep',function(x) x.target.v.name='npc_dota_neutral_centaur_khan'; x.target.IsMinion=function() return true end end},
    {'unidentified unit',function(x) x.target.v.name='npc_other' end},
    {'mid',function(x) x.bot.GetAssignedLane=function() return x.env.LANE_MID end end},
    {'end of window',function(x) x.clock=600 end},
    {'no safe point',function(x) x.env.IsLocationPassable=function() return false end end},
    {'hidden tower',function(x)
        x.tower.v.hidden=true
        x.tower.GetTeam,x.tower.GetLocation,x.tower.GetAttackRange=forbidden,forbidden,forbidden
    end},
    {'hidden summon',function(x)
        x.target.v.hidden=true
        x.target.GetUnitName,x.target.GetLocation,x.target.GetHealth,x.target.GetTeam=forbidden,forbidden,forbidden,forbidden
    end},
}
for _,case in ipairs(cases) do
    local x=scene()
    case[2](x)
    assert(x.roam.GetDesire()==0 and #x.actions==0 and not x.bot.publicLaneRetreat,case[1])
end
local minion=scene()
minion.target.v.name='npc_dota_furion_treant'
minion.target.IsMinion=function() return true end
admitted(minion)
local stale=admitted(scene())
stale.bot.v.attackTarget=stale.target
stale.roam.Think()
assert(#stale.movements()==0 and not stale.bot.publicLaneRetreat)
-- TeamRoam can win after the frame of the initial bid. Recheck
-- the raw target and route at the time of the action.
local handoff=admitted(scene())
handoff.clock=587.633
handoff.env.BOT_MODE_TEAM_ROAM=16
handoff.bot.v.mode=16
handoff.j.ShouldDisengageLane(handoff.bot)
handoff.roam.Think()
assert(#handoff.movements()==1 and handoff.bot.publicLaneRetreat)
local cancel=admitted(scene())
cancel.clock=587.633
cancel.env.BOT_MODE_TEAM_ROAM=16
cancel.bot.v.mode=16
cancel.target.v.hidden=true
cancel.roam.Think()
assert(#cancel.movements()==0 and not cancel.bot.publicLaneRetreat)
print(string.format('Summon tower approach: %d passed, 0 failed',#cases+8))
