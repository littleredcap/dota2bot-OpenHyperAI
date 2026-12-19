-- R365 WK. The trace shows the 405.300 retreat to (4016,-6360), no
-- danger at 406.600, then lane movement at (4904,-6212), HP 216/1010
-- at 409.600. The sampled three-second risk there was 118.3. Arrival
-- between samples, enemy stats, attack timing and all longer budgets
-- below are synthetic. The replay does not establish a lethal forecast.
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local reason='lane-return-exposure'
local function scene()
    local s=opening()
    local e,b=s.env,s.bot.v
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT=2,4
    e.BOT_ACTION_TYPE_ATTACK,e.BOT_ACTION_TYPE_NONE=4,0
    s.j.GetTeamFountain=function() return {x=-7175,y=-6670} end
    s.j.GetLocationTowardDistanceLocation=function(u,to,step)
        local p=u:GetLocation()
        local k=step/e.GetUnitToLocationDistance(u,to)
        return {x=p.x+k*(to.x-p.x),y=p.y+k*(to.y-p.y)}
    end
    function s.bot:DistanceFromFountain()
        return e.GetUnitToLocationDistance(self,s.j.GetTeamFountain())
    end
    function s.bot:GetAssignedLane() return b.lane end
    function s.bot:GetCurrentActiveAbility() return b.active end
    s.clock,s.game=405.300,556.6
    b.x,b.y,b.hp,b.maxhp,b.move,b.regen=4616,-6343,191,1010,355,6
    b.action,b.mode,b.lane,b.activity,b.pid=2,1,3,1502,2
    s.enemy=s.unit{team=3,pid=9,hero=true,name='npc_dota_hero_warlock',
        hp=670,x=5620,y=-6208,range=600,move=300,point=.46,interval=1.15,damage=62}
    s.enemies={s.enemy}
    s.nearby={s.unit{team=3,pid=-1,x=5200,y=-6270,hp=450}}
    return s
end
local function start(s,submit)
    assert(s.roam.GetDesire()==1.1)
    assert(not s.bot.publicLaneRetreat and #s.actions==0)
    if not submit then return end
    s.bot.v.mode=16
    s.roam.Think()
    local p=assert(s.movements()[1],'first retreat not submitted')
    assert(math.abs(p.x-4016)<1 and math.abs(p.y+6360)<1)
    local leg=assert(s.bot.publicLaneRetreat)
    assert(leg.started==405.3 and leg.deadline>407.9)
end
local function free(s)
    local count=#s.actions
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(not panic and r and not r.laneExit and count==#s.actions,
        r and r.laneExit and r.laneExit.reason or 'unexpected emergency')
    return r
end
local function arrive(s)
    local b=s.bot.v
    s.clock,b.x,b.y,b.hp=406.800,4084,-6358,199
    b.recentDamage,s.nearby=false,{}
    local r=free(s)
    assert(r.damage==0 and not s.bot.publicLaneRetreat)
    s.arrival=s.bot:GetLocation()
end
local function advance(s)
    local b=s.bot.v
    s.clock,b.x,b.y,b.hp,b.mode,b.action=409.600,4904,-6212,216,1,2
end
local function released()
    local s=scene()
    start(s,true)
    arrive(s)
    advance(s)
    return s
end
local function budgets(s)
    local short=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    local long=s.j.GetVisibleThreatBudget(s.bot,3+600/s.bot:GetCurrentMovementSpeed(),nil,true)
    return short,long
end
local function exposed(s)
    local r,long=budgets(s)
    assert(not r.lethal and r.heroDamage>0 and long.lethal,'fixture needs only extended lethality')
    assert(not s.j.HasLaningCreepShot(s.bot,.1,true))
end
local function check(s)
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(not panic and r.laneExit and r.laneExit.reason==reason,'missing return to cover')
    assert(s.j.GetLocationToLocationDistance(s.arrival,r.laneExit.destination)<.01)
    assert(s.roam.GetDesire()==1.1 and #s.movements()==1)
    return r
end
local function creep(s,deny,soon)
    local b=s.bot.v
    local c=s.unit{team=deny and 2 or 3,pid=-1,hp=soon and 70 or 25,maxhp=550,x=b.x+110,y=b.y,
        name=deny and 'npc_dota_creep_goodguys_melee' or 'npc_dota_creep_badguys_melee'}
    if deny then s.friendly={c} else s.nearby={c} end
    if soon then
        local caster=s.unit{team=deny and 3 or 2,pid=-1,projectileSpeed=900,damage=29}
        c.v.projectiles={{caster=caster,is_attack=true,location={x=c.v.x+495,y=c.v.y}}}
        local eta=s.j.GetAttackProDelayTime(s.bot,c)
        assert(not s.j.WillKillTarget(c,50,1,eta,true))
        assert(s.j.WillKillTarget(c,50,1,eta+.2,true))
    end
    assert(s.j.HasLaningCreepShot(s.bot,.1,true))
end
local passed,failed=0,{}
local function test(label,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else failed[#failed+1]=label..' '..tostring(err) end
end
test('405.300 real submission, zero-risk release, then extended exposure',function()
    local s=released()
    local short,long=budgets(s)
    assert(short.damage==124 and long.damage==248)
    exposed(s)
    local r=check(s)
    assert(r.reentryDamage==248 and math.abs(r.reentryWindow-3-600/355)<.001)
    s.bot.v.mode=16
    s.roam.Think()
    local p=assert(s.movements()[2])
    assert(s.j.GetLocationToLocationDistance(s.arrival,p)<.01)
    assert(s.j.GetLocationToLocationDistance(s.movements()[1],p)>60)
    local leg=assert(s.bot.publicLaneRetreat)
    local deadline=leg.deadline
    for i=1,6 do
        s.clock=409.600+i/30
        s.bot.v.x=s.bot.v.x-11
        assert(s.roam.GetDesire()==1.1)
        s.roam.Think()
        assert(#s.movements()==2 and leg==s.bot.publicLaneRetreat and leg.deadline==deadline)
    end
    for _,a in ipairs(s.actions) do assert(a[1]~='clear' and a[1]~='attack') end
    s.clock,s.bot.v.x,s.bot.v.y=411.900,p.x,p.y
    assert(free(s).damage==0)
    advance(s)
    s.clock=414.5
    exposed(s)
    free(s)
    assert(#s.movements()==2,'the corrective return cannot renew its own receipt')
end)
test('a lethal fourth hit is required after regeneration',function()
    local s=released()
    s.enemy.v.damage=61
    local short,long=budgets(s)
    assert(short.damage==122 and long.damage==244 and not long.lethal and long.damage>s.bot.v.hp)
    free(s)
end)
test('a proposal is not a completed order',function()
    local s=scene()
    start(s,false)
    arrive(s)
    advance(s)
    exposed(s)
    free(s)
    assert(#s.actions==0)
end)
test('a stopped short or expired step cannot become an arrival',function()
    local s=scene()
    start(s,true)
    local b=s.bot.v
    s.clock,b.x,b.y,b.recentDamage=406.8,4155,-6356,false
    local _,r=s.j.ShouldDisengageLane(s.bot)
    assert(r.laneExit and r.laneExit.reason=='finish-retreat-leg')
    s.clock=408.1
    assert(free(s).damage==0)
    advance(s)
    exposed(s)
    free(s)
end)
test('a late arrival is never armed',function()
    local s=scene()
    start(s,true)
    local b=s.bot.v
    s.clock,b.x,b.y,b.recentDamage=408.1,4084,-6358,false
    assert(free(s).damage==0)
    advance(s)
    exposed(s)
    free(s)
end)
test('polling a clear point cannot postpone expiry',function()
    local s=released()
    s.clock,s.bot.v.x,s.bot.v.y=408.8,4084,-6358
    free(s)
    advance(s)
    s.clock=409.833
    exposed(s)
    free(s)
end)
test('ordinary emergency retains priority',function()
    local s=released()
    s.enemy.v.damage=120
    local panic,r=s.j.ShouldDisengageLane(s.bot)
    assert(panic and (not r.laneExit or r.laneExit.reason~=reason))
    assert(s.roam.GetDesire()==1.25)
end)
local function hidden(s)
    local function forbidden() error('read hidden caster') end
    local u=s.enemy
    u.v.hidden=true
    u.GetLocation,u.GetAbilityInSlot,u.GetMana=forbidden,forbidden,forbidden
end
for _,case in ipairs({
    {'no visible enemy',hidden},
    {'no threat',function(s) s.enemy.v.damage=0 end},
    {'staying still',function(s) s.bot.v.action=0 end},
    {'not in lane mode',function(s) s.bot.v.mode=2 end},
    {'unselected TeamRoam',function(s) s.bot.v.mode=16 end},
    {'changed to mid',function(s) s.bot.v.lane=2 end},
    {'target',function(s) s.bot.v.target=s.enemy end},
    {'attack target',function(s) s.bot.v.attackTarget=s.enemy end},
    {'windup',function(s) s.bot.v.activity=1503 end},
    {'queued',function(s) s.bot.v.queued=1 end},
    {'casting',function(s) s.bot.v.casting=true end},
    {'using',function(s) s.bot.v.using=true end},
    {'ability active',function(s) s.bot.v.active={IsInAbilityPhase=function()return true end} end},
    {'channel',function(s) s.bot.v.channel=true end},
    {'root',function(s) s.bot.v.rooted=true end},
    {'stun',function(s) s.bot.v.stunned=true end},
    {'blocked destination',function(s)
        s.env.IsLocationPassable=function(p)
            return s.j.GetLocationToLocationDistance(s.arrival,p)>5
        end
    end},
    {'regained 30 percent',function(s)
        s.bot.v.hp,s.enemy.v.damage=303,84
        exposed(s)
    end},
    {'clock reset',function(s) s.clock=406.7 end},
    {'past 3 seconds',function(s) s.clock=409.833 end},
    {'96 from release',function(s)
        local p=s.arrival
        s.bot.v.x,s.bot.v.y=p.x+96,p.y
        s.enemy.v.x,s.enemy.v.y=p.x+812,p.y
        exposed(s)
    end},
    {'closing by less than 96',function(s)
        s.bot.v.x,s.bot.v.y=4084+416,-6358
        s.enemy.v.x,s.enemy.v.y=4084+384,-6358+720
        local gain=s.env.GetUnitToLocationDistance(s.enemy,s.arrival)-s.env.GetUnitToUnitDistance(s.bot,s.enemy)
        assert(gain>80 and gain<=96)
        exposed(s)
    end},
    {'away from enemy',function(s)
        s.enemy.v.x,s.enemy.v.y=s.bot.v.x-716,s.bot.v.y
        exposed(s)
    end},
    {'homeward despite closing',function(s)
        s.bot.v.x,s.bot.v.y=3960,-6358
        s.enemy.v.x,s.enemy.v.y=3244,-6358
        exposed(s)
    end},
}) do
    test(case[1],function()
        local s=released()
        case[2](s)
        free(s)
    end)
end
for _,deny in ipairs({false,true}) do
    for _,soon in ipairs({false,true}) do
        test((deny and 'deny' or 'last hit')..(soon and ' on the next impact' or ' now'),function()
            local s=released()
            creep(s,deny,soon)
            free(s)
        end)
    end
end
for _,case in ipairs({
    {'new shot',function(s) creep(s,false,true) end},
    {'new target',function(s) s.bot.v.target=s.enemy end},
    {'windup',function(s) s.bot.v.activity=1503 end},
    {'unsafe path',function(s) s.env.IsLocationPassable=function() return false end end},
    {'queue',function(s) s.bot.v.queued=1 end},
    {'visibility lost',hidden},
}) do
    test('same-frame recheck '..case[1],function()
        local s=released()
        check(s)
        s.bot.v.mode=16
        case[2](s)
        local before=#s.actions
        s.roam.Think()
        assert(#s.actions==before)
    end)
end
test('R389 selected return-to-cover bridges native Idle and a new bid query',function()
 local s=released();exposed(s);check(s);s.env.BOT_ACTION_TYPE_IDLE=1
 s.clock,s.game=s.clock+.033,s.game+.033;s.bot.v.mode,s.bot.v.action=16,1
 assert(s.roam.GetDesire()==1.1 and #s.movements()==1)
 s.roam.Think();assert(#s.movements()==2)
end)


test('R392 admitted return to cover survives firstThink133ms',function()
 local s=released();exposed(s);check(s);s.env.BOT_ACTION_TYPE_IDLE=1
 s.bot.v.mode,s.bot.v.action=16,1;s.roam.OnStart();s.clock,s.game=s.clock+.133333,s.game+.133333
 assert(s.roam.GetDesire()==1.1);s.roam.Think();assert(#s.movements()==2)
end)

print(string.format('Lane release: %d passed, %d failed',passed,#failed))
assert(#failed==0,table.concat(failed,' / '))
