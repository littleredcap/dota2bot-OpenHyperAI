-- R363, top 2:06.467, before the 2:06.533 windup. WL position, HP, WK
-- distance, spell choice, 377 threat and 104 creep share are from the 3s
-- TP check. The 2:06.767 walking sample also showed 377/104. Attack state
-- comes from 2:06.033, units from 2:06.733, WK projected back to distance
-- 671. Attack inputs fit those totals, not a reconstruction of private AI.
local shared=dofile('tests/baseline/side_safety_assertions.lua')
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local ability=dofile('tests/baseline/patch742_fixture.lua')('shadow_shaman').ability
local function forbidden() error('private or hidden input') end
local function scene()
    local s=opening()
    s.clock,s.game=126.467,278.967
    local e,b=s.env,s.bot.v
    e.BOT_ACTION_TYPE_IDLE=1
    e.GetHeroLevel=function() return 2 end
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT=2,4
    e.BOT_ACTION_TYPE_ATTACK,e.BOT_ACTION_TYPE_NONE,e.DAMAGE_TYPE_MAGICAL=4,0,2
    b.name,b.pid,b.level='npc_dota_hero_warlock',4,2
    b.x,b.y,b.hp,b.maxhp,b.range,b.damage,b.regen=-6374,3339,632,720,600,50,3
    b.point,b.interval,b.speed,b.move,b.projectileSpeed=.3,1.57,1.08,300,1200
    b.mode,b.action,b.activity,b.recentDamage=2,4,1502,true
    function s.bot:GetAssignedLane() return e.LANE_TOP end
    function s.bot:IsMagicImmune() return b.magicImmune==true end
    function s.bot:GetCurrentActiveAbility() return b.active end
    function s.bot:GetActualIncomingDamage(d,k) return k==e.DAMAGE_TYPE_MAGICAL and d*.72 or d end
    function s.bot:WasRecentlyDamagedByTower() return false end
    s.j.GetTeamFountain=function() return {x=-7175,y=-6670} end
    s.j.GetLocationTowardDistanceLocation=function(bot,point,step)
        local p=bot:GetLocation()
        local k=step/e.GetUnitToLocationDistance(bot,point)
        return {x=p.x+k*(point.x-p.x),y=p.y+k*(point.y-p.y)}
    end
    s.target=s.unit{hero=true,team=3,pid=7,name='npc_dota_hero_skeleton_king',level=2,
        x=-6290,y=4005,hp=443,maxhp=760,mana=15,range=150,point=.46,interval=1.5,damage=57}
    s.ss=s.unit{hero=true,team=3,pid=8,name='npc_dota_hero_shadow_shaman',level=2,
        x=-6167,y=3126,hp=442,maxhp=720,mana=259,range=400,point=.247,interval=1.40,damage=63}
    s.shock,s.bind=ability('shadow_shaman_ether_shock'),ability('shadow_shaman_shackles')
    s.bind.special={AbilityChannelTime=s.bind:GetSpecialValueFloat('channel_time')}
    local blast=ability('skeleton_king_hellfire_blast')
    for _,a in ipairs({s.shock,s.bind,blast}) do a.GetCooldownTimeRemaining=forbidden end
    for _,u in ipairs({s.ss,s.target}) do
        function u:GetMana() return self.v.mana end
        function u:IsSilenced() return self.v.silenced==true end
        function u:GetCurrentActiveAbility() return self.v.active end
        function u:GetAbilityTarget() return self.v.target end
    end
    function s.target:GetAbilityInSlot(slot) if slot==0 then return blast end end
    function s.ss:GetAbilityInSlot(slot) if slot==0 then return s.shock elseif slot==2 then return s.bind end end
    s.enemies,b.target={s.target,s.ss},s.target
    local function creep(x,y,hp)
        return s.unit{team=3,pid=-1,x=x,y=y,hp=hp,maxhp=550,attackTarget=s.bot,
            range=100,damage=13,interval=.8,point=.3}
    end
    s.nearby={creep(-6328,3301,525),creep(-6262,3181,501)}
    s.attackers=s.nearby
    return s
end

local passed,failed=0,{}
local function test(name,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else failed[#failed+1]=name..': '..tostring(err) end
end
test('observed pressure without immediate lethal damage',function()
    local s=scene()
    local d=s.env.GetUnitToUnitDistance
    assert(math.abs(d(s.target,s.bot)-671)<1 and d(s.ss,s.bot)<s.bind:GetCastRange())
    assert(s.bind:GetManaCost()==125 and s.shock:GetManaCost()==90 and s.ss:GetMana()>=215)
    local risk=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(risk.damage==377 and risk.minionDamage==104, risk.damage..'/'..risk.minionDamage)
    local longer=s.j.GetVisibleThreatBudget(s.bot,3+s.bot:GetSecondsPerAttack())
    local line=s.bot:GetHealth()-s.bot:GetMaxHealth()*.30
    assert(risk.damage<line and longer.damage>line and not risk.disengage)
    assert(not s.j.HasLaningCreepShot(s.bot,.1,true))
end)

local function pick(s)
    local emergency,risk=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and not risk.sideLaneRetreatRouting)
    assert(risk.laneExit and risk.laneExit.reason=='control-exposure','no pre-attack break')
    assert(risk.channelControl=='shadow_shaman_shackles' and math.abs(risk.channelArrival-.30)<.001)
    assert(s.roam.GetDesire()==1.10 and #s.actions==0 and not s.bot.publicLaneRetreat)
end
local function switch(s,action)
    s.clock,s.bot.v.mode,s.bot.v.action,s.bot.v.target=126.500,16,action,nil
end
for _,action in ipairs({4,0,1}) do
    test('cleared target, action '..action,function()
        local s=scene()
        pick(s)
        switch(s,action)
        -- Another owner may refresh the cache just before the movement writer.
        assert(not select(2,s.j.ShouldDisengageLane(s.bot)).laneExit)
        s.roam.Think()
        local leg=assert(s.bot.publicLaneRetreat)
        assert(#s.movements()==1 and s.movements()[1]==leg.destination and not s.bot:GetTarget())
        assert(s.env.GetUnitToLocationDistance(s.ss,leg.destination)>s.env.GetUnitToUnitDistance(s.ss,s.bot))
        local deadline=leg.deadline
        s.bot.v.action=s.env.BOT_ACTION_TYPE_MOVE_TO
        for frame=1,5 do
            s.clock=126.5+frame/30
            assert(s.roam.GetDesire()==1.10)
            s.roam.Think()
            assert(#s.movements()==1 and s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
        end
        s.clock,s.bot.v.x,s.bot.v.y=127,leg.destination.x,leg.destination.y
        local r=shared.pending(s,leg)
        assert(r.laneExit and leg.completed and #s.movements()==1)
        for _,order in ipairs(s.actions) do assert(order[1]=='move' or order[1]=='target') end
    end)
end

local function fog(u)
    u.v.hidden=true
    u.GetHealth,u.GetMana,u.GetLocation,u.GetAbilityInSlot=forbidden,forbidden,forbidden,forbidden
end
local function noExit(s)
    local emergency,risk=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and #s.actions==0)
    shared.ordinary(s,risk)
end
for _,case in ipairs({
    {'no creep focus',function(s)
        s.attackers={}
        s.target.v.damage=145
        local d=s.j.GetVisibleThreatBudget(s.bot,3+s.bot:GetSecondsPerAttack())
        assert(d.minionDamage==0 and d.damage>416)
    end},
    {'no recent damage',function(s) s.bot.v.recentDamage=false end},
    {'still safe after cycle',function(s)
        s.target.v.damage,s.ss.v.damage=15,20
        assert(s.j.GetVisibleThreatBudget(s.bot,3+s.bot:GetSecondsPerAttack()).damage<=416)
    end},
    {'only one source',function(s) s.enemies={s.target} end},
    {'in reach',function(s) s.target.v.y=3890 end},
    {'killable target',function(s) s.target.v.hp=50 end},
    {'unseen target',function(s) fog(s.target) end},
    {'unseen controller',function(s) fog(s.ss) end},
    {'short one mana',function(s) s.ss.v.mana=124 end},
    {'stunned',function(s) s.ss.v.stunned=true end},
    {'silenced',function(s) s.ss.v.silenced=true end},
    {'immune',function(s) s.bot.v.magicImmune=true end},
    {'out of control range',function(s) s.ss.v.x=-5900 end},
    {'casting elsewhere',function(s)
        s.ss.v.active,s.ss.v.target,s.bind.phase=s.bind,s.unit{team=2,pid=1,hero=true},true
    end},
    {'untrained control',function(s) s.bind.level=0 end},
    {'attack windup',function(s) s.bot.v.activity=1503 end},
    {'attack already started',function(s) s.bot.v.attackTarget=s.target end},
    {'queued order',function(s) s.bot.v.queued=1 end},
    {'cast',function(s) s.bot.v.casting=true end},
    {'channel',function(s) s.bot.v.channel=true end},
    {'creep last hit',function(s) s.nearby[1].v.hp=40 end},
    {'deny',function(s)
        s.friendly={s.unit{team=2,pid=-1,name='npc_dota_creep_goodguys_melee',hp=35,x=-6242,y=3013}}
    end},
    {'hidden attack target',function(s) s.bot.v.attackTarget=s.nearby[1];fog(s.nearby[1]) end},
    {'not a pursuit',function(s) s.bot.v.action=2 end},
    {'blocked by root',function(s) s.bot.v.rooted=true end},
    {'controller illusion',function(s) s.ss.v.modifiers={modifier_illusion=true} end},
    {'no wave',function(s) s.nearby={} end},
    {'no safe path',function(s) s.env.IsLocationPassable=function()return false end end},
    {'ordinary laning',function(s) s.bot.v.mode=1 end},
    {'mid',function(s) s.bot.GetAssignedLane=function()return 2 end end},
    {'out of time',function(s) s.clock=600 end},
}) do
    test(case[1],function()
        local s=scene()
        case[2](s)
        noExit(s)
    end)
end

for _,case in ipairs({
    {'windup',function(s) s.bot.v.activity=1503 end},
    {'new queue',function(s) s.bot.v.queued=1 end},
    {'mana spent',function(s) s.ss.v.mana=0 end},
    {'controller lost',function(s) fog(s.ss) end},
    {'killable',function(s) s.target.v.hp=35 end},
    {'last hit',function(s) s.nearby[1].v.hp=35 end},
    {'target changed',function(s) s.bot.v.target=s.ss end},
    {'expired',function(s) s.clock=126.7 end},
}) do
    test('recheck '..case[1],function()
        local s=scene()
        pick(s)
        s.bot.v.mode,s.bot.v.target=16,nil
        case[2](s)
        s.roam.Think()
        assert(#s.actions==0 and not s.bot.publicLaneRetreat)
    end)
end

-- A witnessed channel release is evidence of expenditure. An interrupted
-- windup by itself is not. Keep sufficient mana after the first cast.
local function witnessed(s,released)
    s.clock,s.ss.v.mana,s.ss.v.active,s.bind.phase=126.267,384,s.bind,true
    s.j.GetVisibleThreatBudget(s.bot,3)
    s.clock,s.bind.phase,s.ss.v.using=126.367,false,released
    if released then s.ss.v.mana=259 else s.ss.v.active=nil end
    s.j.GetVisibleThreatBudget(s.bot,3)
    s.clock,s.ss.v.active,s.ss.v.using=126.467,nil,false
end
test('observed release, base cooldown unavailable',function()
    local s=scene()
    function s.bind:GetCooldown() return 0 end
    witnessed(s,true)
    noExit(s)
    local key=s.j.GetObservedSourceKey(s.bot,s.ss)
    local receipt=s.bot.publicInterruptCasts.sources[key].untilReady.shadow_shaman_shackles
    assert(receipt and receipt.at>s.clock,'no cooldown after witnessed release')
end)
test('cancelled windup still available',function()
    local s=scene()
    witnessed(s,false)
    pick(s)
end)
test('same target holds the only control',function()
    local s=scene()
    s.target.v.mana,s.bind.level=109,0
    s.bot.v.range,s.target.v.y=400,3850 -- inside WK cast range, outside attack reach
    noExit(s)
end)
test('target disappeared between callbacks',function()
    local s=scene()
    pick(s)
    switch(s,0)
    fog(s.target)
    s.roam.Think()
    assert(#s.actions==0 and not s.bot.publicLaneRetreat)
end)

test('R392 admitted ranged pursuit survives firstThink133ms',function()
 local s=scene();pick(s);s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,1,nil;s.roam.OnStart()
 s.clock,s.game=s.clock+.133333,s.game+.133333;assert(s.roam.GetDesire()==1.1);s.roam.Think();assert(#s.movements()==1)
end)

-- R416 499.3: no recent hero damage, 677 to the pursued target,
-- nearby creeps attacking and the lane partner about 1900 away.
-- Body positions, mana and attack inputs are controlled counterfactuals.
local function lone()
    local s=scene()
    s.clock,s.game=499.3,670.13
    local b=s.bot.v
    b.range,b.move,b.damage,b.projectileSpeed=400,285,80,900
    b.recentDamage,b.hp,b.maxhp,b.last=false,745,860,s.game-1.2
    s.target.v.x,s.target.v.y,s.target.v.hp=b.x,b.y+677,365
    s.target.v.range,s.target.v.damage=600,70
    s.ss.v.x,s.ss.v.y=b.x+130,b.y+450
    s.ss.v.range,s.ss.v.damage=150,78
    s.tail=ability('dragon_knight_dragon_tail')
    s.tail.GetCooldownTimeRemaining=forbidden
    function s.ss:GetAbilityInSlot(i)if i==1 then return s.tail end end
    return s
end
local function lonePick(s)
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(not panic and r.minionDamage>0)
    assert(r.laneExit and r.laneExit.reason=='isolated-ranged-intercept','missing intercept')
    assert(r.channelControl=='dragon_knight_dragon_tail')
    assert(s.roam.GetDesire()==1.1 and #s.actions==0)
end
test('lone ranged approach checks a closing controller before the first hit',function()
    local s=lone();lonePick(s)
    s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,0,nil;s.roam.OnStart()
    s.game,s.clock=s.game+.1,s.clock+.1
    s.roam.Think();assert(#s.movements()==1)
end)
for _,c in ipairs({
    {'real backup',function(s)s.allies={s.unit{team=2,pid=2,hero=true}} end},
    {'insufficient visible mana',function(s)s.ss.v.mana=s.tail:GetManaCost()-1 end},
    {'no creep focus',function(s)s.attackers={}end},
    {'target within two attacks',function(s)s.target.v.hp=159 end},
    {'controller far from firing point',function(s)s.ss.v.x=s.bot.v.x+1050 end},
    {'short step',function(s)s.target.v.y=s.bot.v.y+490 end},
    {'controller unseen',function(s)fog(s.ss)end},
    {'victim unseen',function(s)fog(s.target)end},
    {'controller disabled',function(s)s.ss.v.stunned=true end},
    {'current attack',function(s)s.bot.v.activity=1503 end},
    {'target already locked',function(s)s.bot.v.attackTarget=s.target end},
    {'spell active',function(s)s.bot.v.casting=true end},
    {'no projectile',function(s)s.bot.v.projectileSpeed=0 end},
    {'last hit',function(s)s.nearby[1].v.hp=35 end},
    {'queued',function(s)s.bot.v.queued=1 end}
})do test('lone pursuit protects '..c[1],function()local s=lone();c[2](s);noExit(s)end)end
test('hero returning before first Think cancels isolated approach',function()
    local s=lone();lonePick(s)
    s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,0,nil;s.roam.OnStart()
    s.game,s.clock=s.game+.1,s.clock+.1
    s.allies={s.unit{team=2,pid=2,hero=true}};s.roam.Think();assert(#s.movements()==0)
end)
test('an observed controller cooldown rules out this intercept',function()
    local s=lone()
    s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    local key=s.j.GetObservedSourceKey(s.bot,s.ss)
    local seen=s.bot.publicInterruptCasts.sources[key]
    seen.untilReady.dragon_knight_dragon_tail={at=s.clock+6,level=s.tail:GetLevel()}
    s.clock,s.game=s.clock+.033,s.game+.033
    noExit(s)
end)
test('incoming allied hit and two swings preserve finish',function()
    local s=lone()
    local hit=s.unit{team=2,hero=true,pid=3,damage=100,projectileSpeed=1000}
    s.target.v.hp=245
    s.target.v.projectiles={{caster=hit,is_attack=true,location=s.target:GetLocation()}}
    noExit(s)
end)
test('weak pressure below extended reserve still allows pursuit',function()
    local s=lone()
    s.bot.v.hp,s.bot.v.maxhp=2000,2000
    noExit(s)
end)
test('an illusion alone cannot supply backup',function()
    local s=lone();s.allies={s.unit{team=2,pid=1,hero=true,illusion=true}};lonePick(s)
end)
test('controller mana loss invalidates before first Think',function()
    local s=lone();lonePick(s)
    s.bot.v.mode,s.bot.v.action,s.bot.v.target=16,0,nil;s.roam.OnStart()
    s.game,s.clock=s.game+.1,s.clock+.1;s.ss.v.mana=0
    s.roam.Think();assert(#s.movements()==0)
end)
print(string.format('Ranged pursuit: %d passed, %d failed',passed,#failed))
assert(#failed==0,table.concat(failed,' / '))
