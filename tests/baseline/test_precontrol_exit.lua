-- R355 7:40.033: two visible enemies, no recent hero hit, no attack
-- or spell lock. The adjacent 460.333 frame supplies unit geometry.
-- Synthetic attack inputs reproduce the observed 335.2 risk, not its split.
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local skill=dofile('tests/baseline/patch742_fixture.lua')('shadow_shaman').ability
local function scene()
    local s=opening()
    s.clock,s.game=460.267,611.267
    s.env.BOT_MODE_ATTACK,s.env.BOT_MODE_RETREAT=2,4
    s.env.BOT_ACTION_TYPE_ATTACK,s.env.DAMAGE_TYPE_MAGICAL=4,2
    local b=s.bot.v
    b.name,b.x,b.y,b.hp,b.maxhp='npc_dota_hero_shadow_shaman',6178,-5260,507,840
    b.recentDamage,b.range,b.interval,b.mode,b.action,b.activity=false,400,1.356,1,4,1502
    function s.bot:IsMagicImmune() return self.v.magicImmune==true end
    function s.bot:GetCurrentActiveAbility() return self.v.active end
    local dk=s.unit{hero=true,team=3,pid=6,name='npc_dota_hero_dragon_knight',
        x=5792,y=-5307,range=150,point=.3,interval=1.3,damage=65,move=310,mana=78}
    s.dk,s.stun=dk,skill('dragon_knight_dragon_tail')
    function dk:GetMana() return self.v.mana end
    function dk:GetManaRegen() return 2.39 end
    function dk:GetAbilityInSlot(slot) if slot==1 then return s.stun end end
    function dk:GetCurrentActiveAbility() return self.v.active end
    function dk:GetAbilityTarget() return self.v.target end
    function dk:IsSilenced() return self.v.silenced==true end
    function s.stun:GetCooldownTimeRemaining() error('read private cooldown') end
    s.other=s.unit{hero=true,team=3,pid=9,name='npc_dota_hero_warlock',
        x=5724,y=-4668,range=600,point=.3,interval=1.3,damage=72.6}
    s.enemies={dk,s.other}
    s.nearby={}
    s.friendly={s.unit{team=2,pid=-1,name='npc_dota_creep_goodguys_ranged',
        x=6054,y=-4798,hp=224,maxhp=300}}
    s.j.GetTeamFountain=function() return {x=-7175,y=-6670} end
    s.j.GetLocationTowardDistanceLocation=function(bot,point,step)
        local loc=bot:GetLocation()
        local k=step/s.env.GetUnitToLocationDistance(bot,point)
        return {x=loc.x+k*(point.x-loc.x),y=loc.y+k*(point.y-loc.y)}
    end
    return s
end
local s=scene()
local emergency,risk=s.j.ShouldDisengageLane(s.bot)
assert(not emergency and math.abs(risk.damage-335.2)<.001,tostring(risk.damage))
assert(risk.laneExit and risk.laneExit.reason=='control-before-attack','R355 first hit still required')
assert(risk.channelControl=='dragon_knight_dragon_tail' and risk.channelArrival<s.bot:GetSecondsPerAttack())
assert(s.roam.GetDesire()==1.10 and #s.actions==0 and not s.bot.publicLaneRetreat)
s.roam.Think()
assert(#s.movements()==1 and s.bot.publicLaneRetreat)
for _,call in ipairs(s.actions) do assert(call[1]~='clear') end
s.clock,s.bot.v.action=460.5,s.env.BOT_ACTION_TYPE_MOVE_TO
assert(s.roam.GetDesire()==1.10)
s.roam.Think()
assert(#s.movements()==1)

local function forbidden() error('read a hidden controller') end
local cases={
    {'healthy trade',function(x) x.bot.v.hp=700 end},
    {'no mana, even if recovering soon',function(x) x.dk.v.mana=69 end},
    {'arrival after the next attack',function(x) x.bot.v.interval=.4 end},
    {'arrival exactly at the next attack',function(x) x.bot.v.interval=risk.channelArrival end},
    {'timing unavailable',function(x) x.bot.v.interval=0 end},
    {'already in flight',function(x)
        x.bot.v.projectiles={{caster=x.dk,ability=x.stun,is_attack=false}}
    end},
    {'casting at another hero',function(x)
        x.dk.v.active,x.dk.v.target,x.stun.phase=x.stun,x.other,true
    end},
    {'casting something else',function(x)
        x.dk.v.active=skill('dragon_knight_breathe_fire')
    end},
    {'unknown range',function(x) x.stun.GetCastRange=function() return -1 end end},
    {'unobserved control type',function(x)
        x.stun.GetName=function() return 'unverified_control' end
    end},
    {'hidden caster',function(x)
        x.dk.v.hidden=true
        x.dk.GetMana,x.dk.GetLocation,x.dk.GetAbilityInSlot=forbidden,forbidden,forbidden
        x.other.v.damage=145
    end},
    {'no trained control',function(x) x.stun.level=0 end},
    {'silenced controller',function(x) x.dk.v.silenced=true end},
    {'stunned controller',function(x) x.dk.v.stunned=true end},
    {'immune actor',function(x) x.bot.v.magicImmune=true end},
    {'attack target',function(x) x.bot.v.attackTarget=x.friendly[1] end},
    {'creep target',function(x) x.bot.v.target=x.friendly[1] end},
    {'windup with no target',function(x) x.bot.v.activity=1503 end},
    {'queued order',function(x) x.bot.v.queued=1 end},
    {'cast',function(x) x.bot.v.casting=true end},
    {'channel',function(x) x.bot.v.channel=true end},
    {'active ability',function(x) x.bot.v.active=skill('shadow_shaman_voodoo');x.bot.v.active.phase=true end},
    {'off lane',function(x) x.env.GetAmountAlongLane=function() return {distance=601} end end},
    {'no wave',function(x) x.friendly={} end},
    {'controlled creep',function(x) x.friendly[1].v.pid=1 end},
    {'mid',function(x) x.bot.GetAssignedLane=function() return 2 end end},
    {'after opening',function(x) x.clock=600 end},
    {'no safe route',function(x) x.env.IsLocationPassable=function() return false end end},
}
for _,entry in ipairs(cases) do
    local x=scene()
    entry[2](x)
    local urgent,forecast=x.j.ShouldDisengageLane(x.bot)
    assert(not urgent and not forecast.laneExit and #x.actions==0,entry[1])
end
local spent=scene()
spent.stun.phase,spent.dk.v.active=true,spent.stun
spent.j.GetVisibleThreatBudget(spent.bot,3)
spent.clock,spent.stun.phase,spent.dk.v.using=spent.clock+.1,false,true
spent.j.GetVisibleThreatBudget(spent.bot,3)
spent.clock,spent.dk.v.active,spent.dk.v.using=spent.clock+.1,nil,false
local _,budget=spent.j.ShouldDisengageLane(spent.bot)
assert(budget.damage>255 and not budget.laneExit,'witnessed cast treated as ready')
local hurt=scene()
hurt.bot.v.recentDamage,hurt.dk.v.silenced=true,true
assert(select(2,hurt.j.ShouldDisengageLane(hurt.bot)).laneExit.reason=='trade-survival-reserve')
local aiming=scene()
aiming.dk.v.active,aiming.dk.v.target,aiming.stun.phase=aiming.stun,aiming.bot,true
assert(aiming.roam.GetDesire()==1.10)
local stale=scene()
assert(stale.roam.GetDesire()==1.10)
stale.clock,stale.bot.v.attackTarget=460.3,stale.friendly[1]
stale.roam.Think()
assert(#stale.movements()==0 and not stale.bot.publicLaneRetreat)
print(string.format('Preemptive lane exit: %d passed, 0 failed',#cases+5))
