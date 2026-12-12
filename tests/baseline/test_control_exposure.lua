-- R363 3:29.733. Public positions and HP. Attack rolls are synthetic.
-- Last hero damage at 206.1. No private cooldown or aggro assumption.
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local skill=dofile('tests/baseline/patch742_fixture.lua')('shadow_shaman').ability
local function scene()
    local s=opening()
    s.clock,s.game=209.733,362.266
    s.env.BOT_MODE_ATTACK,s.env.BOT_MODE_RETREAT=2,4
    s.env.BOT_ACTION_TYPE_ATTACK,s.env.DAMAGE_TYPE_MAGICAL=4,2
    local b=s.bot.v
    b.name,b.x,b.y,b.hp,b.maxhp='npc_dota_hero_shadow_shaman',6557,-3111,600,760
    b.recentDamage,b.range,b.interval,b.mode,b.action,b.activity=false,400,1.356,1,4,1502
    function s.bot:IsMagicImmune() return self.v.magicImmune==true end
    function s.bot:GetCurrentActiveAbility() return self.v.active end
    local dk=s.unit{hero=true,team=3,pid=6,name='npc_dota_hero_dragon_knight',
        x=6474,y=-2715,range=150,point=.3,interval=1.3,damage=65,move=310,mana=268}
    s.dk,s.stun=dk,skill('dragon_knight_dragon_tail')
    function dk:GetMana() return self.v.mana end
    function dk:GetManaRegen() return 2.39 end
    function dk:GetAbilityInSlot(slot) if slot==1 then return s.stun end end
    function dk:GetCurrentActiveAbility() return self.v.active end
    function dk:GetAbilityTarget() return self.v.target end
    function dk:IsSilenced() return self.v.silenced==true end
    function s.stun:GetCooldownTimeRemaining() error('read private cooldown') end
    s.other=s.unit{hero=true,team=3,pid=9,name='npc_dota_hero_warlock',
        x=6839,y=-2427,range=600,point=.3,interval=1.3,damage=72.6}
    s.enemies={dk,s.other}
    function s.bot:WasRecentlyDamagedByAnyHero(seconds) return seconds>=3.633 and not self.v.clear end
    s.nearby={}
    s.friendly={s.unit{team=2,pid=-1,name='npc_dota_creep_goodguys_ranged',
        x=6561,y=-2625,hp=224,maxhp=300}}
    s.j.GetTeamFountain=function() return {x=-7175,y=-6670} end
    s.j.GetLocationTowardDistanceLocation=function(bot,point,step)
        local loc=bot:GetLocation()
        local k=step/s.env.GetUnitToLocationDistance(bot,point)
        return {x=loc.x+k*(point.x-loc.x),y=loc.y+k*(point.y-loc.y)}
    end
    return s
end
local passed,failed=0,{}
local function test(name,fn)
    local ok,why=pcall(fn)
    if ok then passed=passed+1 else failed[#failed+1]=name..': '..tostring(why) end
end
test('3s remains safe but waiting an attack does not',function()
    local s=scene()
    local emergency,risk=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and risk.damage<372 and risk.damage>250,tostring(risk.damage))
    assert(risk.laneExit and risk.laneExit.reason=='control-exposure')
    assert(risk.controlDamage>372 and math.abs(risk.controlWindow-4.356)<.001)
    assert(risk.channelControl=='dragon_knight_dragon_tail' and risk.channelArrival<1.356)
    assert(not s.bot.publicLaneRetreat and #s.actions==0)
end)
test('one withdrawal, not an emergency or repeated move',function()
    local s=scene()
    assert(s.roam.GetDesire()==1.10)
    s.clock,s.bot.v.mode=209.767,16
    s.roam.Think()
    assert(#s.movements()==1 and s.bot.publicLaneRetreat)
    s.bot.v.action=s.env.BOT_ACTION_TYPE_MOVE_TO
    for i=1,3 do
        s.clock=s.clock+.033
        assert(s.roam.GetDesire()==1.10)
        s.roam.Think()
    end
    assert(#s.movements()==1)
    for _,a in ipairs(s.actions)do assert(a[1]~='clear')end
    s.clock,s.enemies=s.clock+4,{}
    assert(not select(2,s.j.ShouldDisengageLane(s.bot)).laneExit and not s.bot.publicLaneRetreat)
end)
test('an active control with a missing target is still visible',function()
    local s=scene()
    s.dk.v.active=s.stun
    assert(s.roam.GetDesire()==1.10)
end)
test('observed cooldown',function()
    local s=scene()
    s.stun.phase,s.dk.v.active=true,s.stun
    s.j.GetVisibleThreatBudget(s.bot,3)
    s.clock,s.stun.phase,s.dk.v.using=s.clock+.1,false,true
    s.j.GetVisibleThreatBudget(s.bot,3)
    s.clock,s.dk.v.active,s.dk.v.using=s.clock+.1,nil,false
    assert(not select(2,s.j.ShouldDisengageLane(s.bot)).laneExit)
end)
for _,entry in ipairs({
    {'no recent damage',function(s) s.bot.v.clear=true end},
    {'no mana',function(s) s.dk.v.mana=69 end},
    {'different victim',function(s) s.dk.v.active,s.dk.v.target=s.stun,s.other end},
    {'control not trained',function(s) s.stun.level=0 end},
    {'not in time',function(s) s.bot.v.interval=.4 end},
    {'silenced',function(s) s.dk.v.silenced=true end},
    {'ally attack',function(s) s.bot.v.attackTarget=s.friendly[1] end},
    {'selected creep',function(s) s.bot.v.target=s.friendly[1] end},
    {'windup',function(s) s.bot.v.activity=1503 end},
    {'queued spell',function(s) s.bot.v.queued=1 end},
    {'channel',function(s) s.bot.v.channel=true end},
    {'no wave',function(s) s.friendly={} end},
    {'no landing',function(s) s.env.IsLocationPassable=function()return false end end},
    {'late',function(s) s.clock=600 end},
    {'mid',function(s) s.bot.GetAssignedLane=function()return 2 end end},
    {'safe even after waiting',function(s) s.dk.v.damage,s.other.v.damage=15,17 end},
    {'single visible opponent',function(s) s.enemies={s.dk};s.dk.v.damage=132 end},
    {'hidden',function(s) s.dk.v.hidden=true;s.dk.GetMana=function() error('hidden')end end},
    {'immediate last hit',function(s) s.j.HasLaningCreepShot=function()return true end end},
}) do
    test(entry[1],function()
        local s=scene()
        entry[2](s)
        local _,risk=s.j.ShouldDisengageLane(s.bot)
        assert(not risk.laneExit and not s.bot.publicLaneRetreat and #s.actions==0)
    end)
end
for _,err in ipairs(failed) do io.stderr:write(err,'\n') end
print(string.format('Control exposure: %d passed, %d failed',passed,#failed))
assert(#failed==0)
