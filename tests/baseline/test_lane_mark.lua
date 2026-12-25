-- R408 includes pre-expiry Blast ticks. Synthetic HP boundaries follow the revised budget.
-- R369 8:06.633, DK walking to a lane creep during the public 485.767
-- to 488.433 Assassinate mark. The caster is absent from the lane sample.
-- Position, target distance, HP and three-second budget match the log.
-- Heroes, creep HP and mana approximate adjacent frames. Physical damage
-- is fitted to the budget, not a claim about the exact engine rolls.
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local ability=dofile('tests/baseline/patch742_fixture.lua')('shadow_shaman').ability
local mark='modifier_sniper_assassinate'
local function forbidden() error('private or hidden input') end

local function scene()
    local s=opening()
    s.clock,s.game=486.633,637.033
    local e,b=s.env,s.bot.v
    e.BOT_ACTION_TYPE_IDLE=1
    e.GetHeroLevel=function(pid) return pid==8 and 5 or 7 end
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT=2,4
    e.BOT_ACTION_TYPE_ATTACK,e.BOT_ACTION_TYPE_NONE,e.DAMAGE_TYPE_MAGICAL=4,0,2
    b.name,b.pid,b.level='npc_dota_hero_dragon_knight',1,7
    b.x,b.y,b.hp,b.maxhp,b.range,b.damage,b.regen=-6006,4778,513,1240,150,87,11
    b.point,b.interval,b.speed,b.move,b.last=.43,1.5,1.14,355,617.9
    b.mode,b.action,b.activity,b.recentDamage=16,4,1502,false
    b.modifiers={[mark]=true,modifier_warlock_shadow_word=true}
    b.modifierDurations={[mark]=1.8,modifier_warlock_shadow_word=8}
    function s.bot:GetAssignedLane() return e.LANE_TOP end
    function s.bot:IsMagicImmune() return b.magicImmune==true end
    function s.bot:GetCurrentActiveAbility() return b.active end
    function s.bot:GetActualIncomingDamage(d,k) return k==e.DAMAGE_TYPE_MAGICAL and math.floor(d*.72) or d end
    function s.bot:WasRecentlyDamagedByTower() return false end
    s.j.GetTeamFountain=function() return {x=-7175,y=-6670} end
    s.j.GetLocationTowardDistanceLocation=function(bot,point,step)
        local p=bot:GetLocation()
        local k=step/e.GetUnitToLocationDistance(bot,point)
        return {x=p.x+k*(point.x-p.x),y=p.y+k*(point.y-p.y)}
    end
    s.wk=s.unit{hero=true,team=3,pid=7,name='npc_dota_hero_skeleton_king',level=7,
        x=-6131,y=5265,hp=708,maxhp=1190,mana=162,range=150,point=.46,interval=1.68,damage=32,move=320}
    s.ss=s.unit{hero=true,team=3,pid=8,name='npc_dota_hero_shadow_shaman',level=5,
        x=-5903,y=5241,hp=480,maxhp=800,mana=428,range=400,point=.23,interval=1.45,damage=39}
    s.blast=ability('skeleton_king_hellfire_blast')
    s.shock,s.hex,s.bind=ability('shadow_shaman_ether_shock'),ability('shadow_shaman_voodoo'),ability('shadow_shaman_shackles')
    s.blast.level,s.shock.level=3,2
    s.bind.special={AbilityChannelTime=s.bind:GetSpecialValueFloat('channel_time')}
    for _,a in ipairs({s.blast,s.shock,s.hex,s.bind}) do a.GetCooldownTimeRemaining=forbidden end
    for _,u in ipairs({s.wk,s.ss}) do
        function u:GetMana() return self.v.mana end
        function u:GetManaRegen() return self.v.manaRegen or 1.2 end
        function u:IsSilenced() return self.v.silenced==true end
        function u:GetCurrentActiveAbility() return self.v.active end
        function u:GetAbilityTarget() return self.v.target end
    end
    function s.wk:GetAbilityInSlot(slot) if slot==0 then return s.blast end end
    function s.ss:GetAbilityInSlot(slot)
        if slot==0 then return s.shock elseif slot==1 then return s.hex elseif slot==2 then return s.bind end
    end
    s.creep=s.unit{team=3,pid=-1,x=-6230,y=4559,hp=49,maxhp=562,range=100,damage=20}
    s.enemies,s.nearby,b.target={s.wk,s.ss},{s.creep},s.creep
    return s
end
local passed,failed=0,{}
local function test(name,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else failed[#failed+1]=name..': '..tostring(err) end
end
local function step(s,d)
    s.clock,s.game=s.clock+d,s.game+d
end
local function budget(s)
    local r=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    assert(r.damage==375 and r.heroDamage==375 and r.projectileDamage==0 and r.minionDamage==0,
        r.damage..'/'..r.heroDamage..'/'..r.spellDamage..'/'..r.minionDamage)
    assert(r.heroThreatSources[s.wk] and r.heroThreatSources[s.ss] and not r.disengage)
    assert(not r.aimedImpactDamage and not s.bot.publicAimedCast)
end
test('public mark without attributing hidden sniper damage',function()
    local s=scene()
    assert(math.abs(s.env.GetUnitToUnitDistance(s.bot,s.creep)-313)<1)
    assert(s.blast:GetManaCost()==125 and s.shock:GetManaCost()==105)
    assert(s.bot:HasModifier(mark) and not s.j.HasLaningCreepShot(s.bot,.1,true))
    budget(s)
    s.bot.v.modifiers[mark]=nil
    step(s,1/30)
    budget(s)
end)

local function pick(s)
    local emergency,risk=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and not risk.sideLaneRetreatRouting)
    assert(risk.laneExit and risk.laneExit.reason=='marked-crossfire','missing marked retreat')
    assert(s.roam.GetDesire()==1.10 and #s.actions==0 and not s.bot.publicLaneRetreat)
end
local function noExit(s)
    local emergency,risk=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and not risk.laneExit and not s.bot.publicLaneRetreat and #s.actions==0)
end
test('one leg before a new attack, not repeated while walking',function()
    local s=scene()
    pick(s)
    step(s,1/30)
    s.roam.Think()
    local leg=assert(s.bot.publicLaneRetreat)
    assert(#s.movements()==1 and s.movements()[1]==leg.destination and not s.bot:GetTarget())
    for _,unit in ipairs(s.enemies) do
        assert(s.env.GetUnitToLocationDistance(unit,leg.destination)>s.env.GetUnitToUnitDistance(unit,s.bot))
    end
    local deadline=leg.deadline
    s.bot.v.action=s.env.BOT_ACTION_TYPE_MOVE_TO
    for frame=1,4 do
        step(s,1/30)
        assert(s.roam.GetDesire()==1.10)
        s.roam.Think()
        assert(#s.movements()==1 and s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
    end
    for _,call in ipairs(s.actions) do assert(call[1]=='move' or call[1]=='target') end
end)

-- Engine order state may still show the previous attack or a single
-- queued action immediately after the movement API was called.
for _,callback in ipairs({'observer','Think'}) do
    test('same-frame '..callback..' after submission retains one queued move',function()
        local s=scene()
        pick(s)
        s.roam.Think()
        local leg=assert(s.bot.publicLaneRetreat)
        local deadline,count=leg.deadline,#s.actions
        assert(#s.movements()==1 and s.bot:GetTarget()==nil)
        s.bot.v.queued=1
        if callback=='observer' then
            s.j.ShouldDisengageLane(s.bot)
        else
            s.roam.Think()
        end
        assert(#s.actions==count and #s.movements()==1,'same-frame reissue or clear')
        assert(s.bot.publicLaneRetreat==leg and leg.deadline==deadline,'lost or renewed marked retreat')
        step(s,1/30)
        s.bot.v.action,s.bot.v.queued=s.env.BOT_ACTION_TYPE_MOVE_TO,0
        assert(s.roam.GetDesire()==1.10)
        s.roam.Think()
        assert(#s.actions==count and s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
    end)
end
test('second Think in the same frame before movement becomes visible',function()
    local s=scene()
    pick(s)
    s.roam.Think()
    local leg,count=assert(s.bot.publicLaneRetreat),#s.actions
    local deadline=leg.deadline
    s.roam.Think()
    assert(#s.actions==count and #s.movements()==1)
    assert(s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
end)
local function fog(u)
    u.v.hidden=true
    u.GetHealth,u.GetMana,u.GetLocation,u.GetAbilityInSlot=forbidden,forbidden,forbidden,forbidden
end
local function spent(s)
    s.ss.v.mana,s.wk.v.mana=104,124
end
local function near(s,distance)
    s.creep.v.x,s.creep.v.y=s.bot.v.x-distance,s.bot.v.y
end
local guards={
    {'mark gone',function(s) s.bot.v.modifiers[mark]=nil end},
    {'mark alone',function(s) s.enemies={} end},
    {'not enough visible threats',function(s) s.enemies={s.wk} end},
    {'one in fog',function(s) fog(s.wk) end},
    {'healthy',function(s) s.bot.v.hp=890 end},
    {'no mana for controls',spent},
    {'silenced',function(s) s.wk.v.silenced,s.ss.v.silenced=true,true end},
    {'no trained control',function(s) s.bind.level,s.hex.level,s.blast.level=0,0,0 end},
    {'in attack windup',function(s) s.bot.v.activity=1503 end},
    {'attack begun',function(s) s.bot.v.attackTarget=s.creep end},
    {'active ability',function(s) s.bot.v.active=ability('dragon_knight_dragon_tail');s.bot.v.active.phase=true end},
    {'casting',function(s) s.bot.v.casting=true end},
    {'channeling',function(s) s.bot.v.channel=true end},
    {'queued order',function(s) s.bot.v.queued=1 end},
    {'stunned',function(s) s.bot.v.stunned=true end},
    {'rooted',function(s) s.bot.v.rooted=true end},
    {'magic immune',function(s) s.bot.v.magicImmune=true end},
    {'no passable route',function(s) s.env.IsLocationPassable=function()return false end end},
    {'in attack range',function(s) near(s,145) end},
    {'at melee contact',function(s) near(s,200) end},
    {'hidden creep',function(s) fog(s.creep) end},
    {'dead creep',function(s) s.creep.v.dead=true end},
    {'ordinary movement',function(s) s.bot.v.action=s.env.BOT_ACTION_TYPE_MOVE_TO end},
    {'immediate last hit instead',function(s)
        s.nearby[2]=s.unit{team=3,pid=-1,x=-6100,y=4790,hp=48,maxhp=562}
        assert(s.j.HasLaningCreepShot(s.bot,.1,true))
    end},
    {'immediate deny instead',function(s)
        s.friendly={s.unit{team=2,pid=-1,x=-6100,y=4790,hp=48,maxhp=562,name='npc_dota_creep_goodguys_melee'}}
        assert(s.j.HasLaningCreepShot(s.bot,.1,true))
    end},
    {'enemy hero instead',function(s) s.bot.v.target=s.ss end},
    {'control ownership lost',function(s) s.wk.v.stunned,s.ss.v.stunned=true,true end},
    {'insufficient reserve loss after regeneration',function(s)
        s.bot.v.hp=733
        assert(733-375<372 and 733+3*11-375>372)
    end},
    {'no damage from second hero',function(s)
        s.ss.v.disarmed,s.shock.level,s.bind.level=true,0,0
        s.wk.v.damage=160
        local r=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
        assert(not r.heroThreatSources[s.ss] and r.damage>180 and not r.lethal)
    end},
    {'mid',function(s) s.bot.GetAssignedLane=function() return 2 end end},
    {'after cutoff',function(s) s.clock=600 end},
}
for _,case in ipairs(guards) do
    test(case[1],function()
        local s=scene()
        case[2](s)
        noExit(s)
    end)
    test('Think rechecks '..case[1],function()
        local s=scene()
        pick(s)
        step(s,1/30)
        case[2](s)
        s.roam.Think()
        assert(#s.actions==0 and not s.bot.publicLaneRetreat)
    end)
end
test('first creep at 485.8 before it died',function()
    local s=scene()
    step(s,-.833)
    s.bot.v.x,s.bot.v.y,s.bot.v.hp=-5996,4646,488
    s.creep.v.x,s.creep.v.y,s.creep.v.hp=-6066,4921,29
    s.wk.v.x,s.wk.v.y,s.wk.v.mana=-6154,5142,161
    s.ss.v.x,s.ss.v.y=-5896,5263
    assert(s.env.GetUnitToUnitDistance(s.bot,s.creep)>280)
    pick(s)
    -- No longer eligible when the first creep is killed before Think.
    s.creep.v.dead=true
    s.roam.Think()
    assert(not s.bot.publicLaneRetreat and #s.actions==0)
end)
test('fogged sniper provides no stats or damage',function()
    local s=scene()
    local sniper=s.unit{team=3,pid=5,hero=true,name='npc_dota_hero_sniper'}
    fog(sniper)
    sniper.GetCurrentActiveAbility=forbidden
    s.enemies[3]=sniper
    budget(s)
    pick(s)
end)
test('first swing is already in progress when the mark appears',function()
    local s=scene()
    near(s,135)
    s.bot.v.activity,s.bot.v.cycle,s.bot.v.attackTarget=1503,.09,s.creep
    noExit(s)
end)
test('new mark supersedes an earlier unmarked observation in the same frame',function()
    local s=scene()
    s.bot.v.modifiers[mark]=nil
    noExit(s)
    s.bot.v.modifiers[mark]=true
    pick(s)
    s.roam.Think()
    assert(#s.movements()==1 and s.bot.publicLaneRetreat)
end)
test('same-frame mark loss invalidates the bid',function()
    local s=scene()
    pick(s)
    s.bot.v.modifiers[mark]=nil
    s.roam.Think()
    assert(#s.actions==0 and not s.bot.publicLaneRetreat)
end)
test('same-frame attack windup takes priority',function()
    local s=scene()
    pick(s)
    s.bot.v.activity=1503
    s.roam.Think()
    assert(#s.actions==0 and not s.bot.publicLaneRetreat)
end)
test('an emergency stays with the emergency owner',function()
    local s=scene()
    s.bot.v.hp=230
    local emergency,r=s.j.ShouldDisengageLane(s.bot)
    assert(emergency and not r.laneExit and s.roam.GetDesire()==1.25)
end)
test('only available stun was already spent',function()
    local s=scene()
    s.hex.level,s.bind.level=0,0
    step(s,-.066)
    s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    step(s,.033)
    s.bot.v.projectiles={{caster=s.wk,ability=s.blast,is_attack=false,location=s.wk:GetLocation()}}
    s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    step(s,.033)
    s.bot.v.projectiles={}
    local key=s.j.GetObservedSourceKey(s.bot,s.wk)
    local record=s.bot.publicInterruptCasts.sources[key].untilReady.skeleton_king_hellfire_blast
    assert(record and record.at>s.clock+3)
    local r=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    assert(r.damage>174 and r.heroThreatSources[s.wk] and r.heroThreatSources[s.ss])
    noExit(s)
end)
test('control already aimed at another hero',function()
    local s=scene()
    s.hex.level,s.bind.level=0,0
    s.wk.v.active,s.wk.v.target,s.blast.phase=s.blast,s.unit{hero=true,pid=4,team=2},true
    noExit(s)
end)
local function handoff(s,action)
    s.bot.v.mode=1
    pick(s)
    step(s,1/30)
    s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,action,nil
end
for _,action in ipairs({4,0,1}) do
    test('TeamRoam receives a cleared target, action '..action,function()
        local s=scene()
        handoff(s,action)
        noExit(s)
        s.roam.Think()
        assert(#s.movements()==1 and s.bot.publicLaneRetreat)
    end)
end
for _,case in ipairs({
    {'changed to another distant creep',function(s)
        s.bot.v.target=s.unit{team=3,pid=-1,x=-6250,y=4540,hp=48,maxhp=562}
        s.nearby[2]=s.bot.v.target
    end},
    {'became reachable',function(s) near(s,140) end},
    {'died',function(s) s.creep.v.dead=true end},
    {'was lost in fog',function(s) fog(s.creep) end},
    {'mark expired',function(s) s.bot.v.modifiers[mark]=nil end},
    {'expired selection',function(s) step(s,.15) end},
}) do
    test('TeamRoam recheck '..case[1],function()
        local s=scene()
        handoff(s,4)
        case[2](s)
        s.roam.Think()
        assert(not s.bot.publicLaneRetreat and #s.actions==0)
    end)
end
-- R370 466.233. WK's earlier stun is not ready. The second visible
-- opponent can still disable the walker. Hero positions use 466.333,
-- cart HP is synthetic, and focused minions fit the logged 130 damage.
local function cart()
    local s=scene()
    s.clock,s.game=466.233,613.9
    local b=s.bot.v
    b.hp,b.maxhp,b.regen,b.recentDamage=560,1100,9,true
    b.x,b.y,b.modifiers,b.modifierDurations=-5985,5240,{},{}
    s.wk.v.x,s.wk.v.y,s.wk.v.mana=-5831,5381,268
    s.ss.v.x,s.ss.v.y,s.ss.v.mana=-5610,5371,394
    s.wk.v.damage=70
    s.blast.level=2
    s.creep=s.unit{team=2,pid=-1,name='npc_dota_goodguys_siege',x=-5674,y=5568,hp=154,maxhp=935}
    s.friendly,s.nearby,b.target={s.creep},{},s.creep
    s.attackers={s.unit{team=3,pid=-1,x=-5889,y=5220,range=150,damage=32,interval=1.6,attackTarget=s.bot},
        s.unit{team=3,pid=-1,x=-5895,y=5294,range=150,damage=33,interval=1.6,attackTarget=s.bot}}
    s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    local key=s.j.GetObservedSourceKey(s.bot,s.wk)
    s.bot.publicInterruptCasts.sources[key].untilReady.skeleton_king_hellfire_blast={at=s.clock+3,level=s.blast.level}
    return s
end
local function denyPick(s)
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(not panic and r.minionDamage==130,'budget '..r.damage..' minions '..r.minionDamage)
    assert(r.laneExit and r.laneExit.reason=='deny-crossfire','missing deny exit at '..r.damage)
    assert(r.damage==484,'fit '..r.damage..' minions '..r.minionDamage)
    assert(r.channelControl~='skeleton_king_hellfire_blast')
    assert(s.roam.GetDesire()==1.10 and not s.bot.publicLaneRetreat)
end
for _,name in ipairs({'npc_dota_goodguys_siege','npc_dota_creep_goodguys_melee','npc_dota_creep_goodguys_ranged'})do
    test('short exit on dangerous walking deny '..name,function()
        local s=cart()
        s.creep.v.name=name
        denyPick(s)
        step(s,1/30)
        s.roam.Think()
        assert(s.bot.publicLaneRetreat and #s.movements()==1)
        s.bot.v.action=s.env.BOT_ACTION_TYPE_MOVE_TO
        step(s,1/30)
        assert(s.roam.GetDesire()==1.10)
        s.roam.Think()
        assert(#s.movements()==1)
    end)
end
for _,case in ipairs({
    {'out of combat',function(s)s.bot.v.recentDamage=false end},
    {'no focused minions with adequate reserve',function(s)s.attackers={};s.bot.v.hp=760 end},
    {'remaining health',function(s)s.bot.v.hp=1030 end},
    {'only one attacker',function(s)s.enemies={s.ss} end},
    {'control unavailable',function(s)s.ss.v.mana=0 end},
    {'in range',function(s)s.creep.v.x,s.creep.v.y=-5835,5240 end},
    {'a last hit',function(s)s.creep.v.team=3 end},
    {'player owned',function(s)s.creep.v.pid=4 end},
    {'not lane unit',function(s)s.creep.v.name='npc_dota_wraith_king_skeleton_warrior' end},
    {'no longer alive',function(s)s.creep.v.dead=true end},
    {'no longer visible',function(s)fog(s.creep) end},
    {'already attacking',function(s)s.bot.v.attackTarget=s.creep end},
    {'attack windup',function(s)s.bot.v.activity=1503 end},
    {'fresh movement',function(s)s.bot.v.action=s.env.BOT_ACTION_TYPE_MOVE_TO end},
    {'queue',function(s)s.bot.v.queued=1 end},
    {'mid',function(s)s.bot.GetAssignedLane=function()return 2 end end},
    {'past opening',function(s)s.clock=600 end},
})do
    test('deny yield skips '..case[1],function()
        local s=cart();case[2](s);noExit(s)
    end)
    test('recheck deny '..case[1],function()
        local s=cart();denyPick(s);case[2](s);s.roam.Think()
        assert(not s.bot.publicLaneRetreat and #s.movements()==0)
    end)
end
for _,err in ipairs(failed) do print(err) end

test('R392 admitted marked creep approach survives firstThink133ms',function()
 local s=scene();pick(s);s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil;s.roam.OnStart()
 step(s,.133333);assert(s.roam.GetDesire()==1.1);s.roam.Think();assert(#s.movements()==1)
end)


local function active393()
 local s=scene();assert(s.bot:GetActiveMode()==16);pick(s);return s
end
local function idle393(s,dt)
 step(s,dt);s.bot.v.action,s.bot.v.target=1,nil
end
test('R393 active owner receives marked approach without another OnStart',function()
 local s=active393();idle393(s,.133333);s.roam.Think();assert(#s.movements()==1)
end)
test('R393 active owner survives an extra bid before firstThink',function()
 local s=active393();local at=s.clock;idle393(s,.05);assert(s.roam.GetDesire()==1.1)
 idle393(s,.083333);assert(s.roam.GetDesire()==1.1);assert(s.bot.publicLaneThreat.risk.laneExit.pickedAt==at)
 s.roam.Think();assert(#s.movements()==1)
end)
test('R393 active owner cannot execute after mode ownership changes',function()
 local s=active393();idle393(s,.133333);s.bot.v.mode=1;s.roam.Think();assert(#s.movements()==0)
end)
test('R393 active firstThink consumes received choice even when queued',function()
 local s=active393();idle393(s,.133333);s.bot.v.queued=1;s.roam.Think();assert(#s.movements()==0)
 s.bot.v.queued=0;step(s,.033333);s.roam.Think();assert(#s.movements()==0)
end)
test('R393 active receipt is private and queries do not renew it',function()
 local s=active393();local at=s.clock
 for _,dt in ipairs({.02,.05,.09,.133333})do step(s,at+dt-s.clock);assert(s.roam.GetDesire()==1.1)end
 local selected=s.bot.publicLaneThreat.risk.laneExit
 assert(selected.pickedAt==at and selected.selectionHandoff.enteredAt==at)
 assert(selected.selectionHandoff.origin=='active-mode' and not selected.selectionHandoff.used)
 s.bot.v.action,s.bot.v.target=1,nil;s.roam.Think();assert(#s.movements()==1 and selected.selectionHandoff.used)
end)
test('R393 active owner receives a pressured deny without another OnStart',function()
 local s=cart();s.bot.v.mode=16;denyPick(s);idle393(s,.133333);s.roam.Think();assert(#s.movements()==1)
end)

-- R393 2:10.833: the post-retreat friendly melee approach has no focused
-- minion damage. Positions use 2:11.2, creep HP28/550; HP400/760 and
-- threat309 come from the preceding actor sample. This fixture deliberately
-- uses a lower 240 risk, still below the same reserve boundary; it does not
-- claim the exact engine damage roll. Real controls/ranks are used.
local function heroOnly393()
 local s=cart();local b=s.bot.v
 s.clock,s.game=130.833,280.833
 b.x,b.y,b.hp,b.maxhp,b.regen=-6273,4142,400,760,5.5
 b.point,b.interval,b.speed,b.move,b.last=.5,1.6,1,310,267.133
 b.recentDamage,b.modifiers,b.modifierDurations=true,{},{}
 s.attackers={};s.wk.v.x,s.wk.v.y,s.wk.v.mana=-6081,4602,216
 s.ss.v.x,s.ss.v.y,s.ss.v.mana=-6220,4560,299
 s.wk.v.damage,s.ss.v.damage=31,31
 s.blast.level,s.shock.level,s.bind.level=1,1,1
 s.bot.publicInterruptCasts=nil
 s.creep=s.unit{team=2,pid=-1,name='npc_dota_creep_goodguys_melee',x=-6190,y=4446,hp=28,maxhp=550}
 s.friendly,s.nearby,b.target={s.creep},{},s.creep
 return s
end
for _,kind in ipairs({'npc_dota_creep_goodguys_melee','npc_dota_creep_goodguys_ranged','npc_dota_goodguys_siege'})do
 test('R393 hero-only crossfire stops a walking deny '..kind,function()
  local s=heroOnly393();s.creep.v.name=kind
  local panic,r=s.j.ShouldDisengageLane(s.bot)
  assert(not panic and r.minionDamage==0 and r.heroDamage>0,'not a hero-only early decision')
  assert(r.laneExit and r.laneExit.reason=='deny-crossfire','missing early hero-only exit: '..r.damage)
  assert(s.roam.GetDesire()==1.1 and #s.movements()==0)
  step(s,.133333);s.bot.v.action,s.bot.v.target=1,nil;s.roam.Think()
  assert(#s.movements()==1 and s.bot.publicLaneRetreat)
 end)
end
for _,case in ipairs({
 {'restored reserve',function(s)s.bot.v.hp=760 end},
 {'no recent hero damage',function(s)s.bot.v.recentDamage=false end},
 {'one threatening hero',function(s)s.enemies={s.ss} end},
 {'controls spent',function(s)s.wk.v.mana=0;s.ss.v.mana=0 end},
 {'ready in range',function(s)s.creep.v.x,s.creep.v.y=-6123,4142 end},
 {'last hit',function(s)s.creep.v.team=3 end},
 {'committed attack',function(s)s.bot.v.attackTarget=s.creep end},
 {'attack windup',function(s)s.bot.v.activity=1503 end},
 {'new queue',function(s)s.bot.v.queued=1 end},
 {'casting',function(s)s.bot.v.casting=true end},
})do
 test('R393 hero-only deny preserves '..case[1],function()
  local s=heroOnly393();case[2](s);noExit(s)
 end)
 test('R393 firstThink rechecks hero-only deny '..case[1],function()
  local s=heroOnly393();assert(s.roam.GetDesire()==1.1)
  step(s,.033333);case[2](s);s.roam.Think();assert(#s.movements()==0)
 end)
end

print(string.format('Lane mark: %d passed, %d failed',passed,#failed))
assert(#failed==0,table.concat(failed,' / '))
