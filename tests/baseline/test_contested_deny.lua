-- R356, 423.600. The replay has the linked ranged creep at 69/300.
-- .67 is a synthetic native retreat desire, not an observed engine value.
-- Model the measured danger split while exercising the real lane owner,
-- support/carry picker, health prediction, retained selection and Think.
local fixture = dofile('tests/baseline/fixture.lua')
local count = 0
local function test(label,body)
    local ok,why=pcall(body)
    assert(ok,label..': '..tostring(why))
    count=count+1
end
local function scene()
    local s=fixture()
    s.clock,s.game=423.6,573.17
    local e=s.env
    e.LANE_TOP,e.LANE_MID,e.LANE_BOT=1,2,3
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT,e.BOT_MODE_TEAM_ROAM,e.BOT_MODE_EVASIVE_MANEUVERS=2,4,16,17
    e.BOT_ACTION_TYPE_MOVE_TO,e.BOT_ACTION_TYPE_ATTACK=2,4
    e.ACTIVITY_ATTACK,e.ACTIVITY_ATTACK2=1503,1504
    e.GetAmountAlongLane=function() return {distance=0} end
    e.IsLocationPassable=function() return true end
    local b=s.bot.v
    b.name,b.x,b.y,b.hp,b.maxhp='npc_dota_hero_shadow_shaman',6239,-3634,617,800
    b.level,b.recentDamage,b.range,b.interval,b.mode,b.action,b.activity=4,true,400,1.38,4,2,1502
    b.fountain,b.lane,b.damage,b.attribute,b.point,b.projectileSpeed=12000,3,73,2,.3,900
    s.bot.GetActiveModeDesire=function() return .67 end
    s.bot.GetNetWorth=function() return 2300 end
    s.enemies={s.unit{hero=true,team=3,level=4,x=6377,y=-3591},s.unit{hero=true,team=3,level=4,x=6492,y=-3096}}
    function s:creep(distance)
        return self.unit{team=2,pid=-1,hp=69,maxhp=300,x=b.x,y=b.y+distance,
            name='npc_dota_creep_goodguys_ranged'}
    end
    s.c=s:creep(485)
    s.c.v.x=6256
    s.friendly={s.c}
    s.j.GetDistanceFromEnemyFountain=function() return 10000 end
    s.linked,s.word,s.threat=.033,52,218
    s.j.GetVisibleThreatBudget=function()
        return {disengage=false,damage=s.threat+s.word,heroDamage=s.threat,linkedHealthLossAge=s.linked,
            possibleDotDamage=s.word,unknownDot=s.word>0,dotDamage=0,fieldPresent=false}
    end
    function s:quiet()
        b.mode=1
        self.linked,self.word=nil,0
    end
    function s:expectNoAttack()
        for _,a in ipairs(self.actions) do
            assert(a[1]~='attack' and a[1]~='clear' and a[1]~='move','unexpected '..a[1])
        end
    end
    function s:expectAttack(target)
        assert(self.roam.GetDesire()>0 and self.bot:GetTarget()==target,'ordinary resource lost')
        b.mode=16
        self.roam.Think()
        local a=self.actions[#self.actions]
        assert(a[1]=='attack' and a[2]==target and a[3]==true)
    end
    return s
end

for _,mode in ipairs({4,1,16}) do
    test('exposed deny in mode '..mode,function()
        local s=scene()
        s.bot.v.mode=mode
        assert(s.roam.GetDesire()==0 and not s.bot:GetTarget())
        assert(not s.bot.publicLaneThreat.risk.laneExit and not s.bot.publicLaneRetreat)
        s.roam.Think()
        s:expectNoAttack()
    end)
end
for _,case in ipairs({
    {'native retreat without a carried effect',function(s) s.linked,s.word=nil,0 end},
    {'possible hostile word',function(s) s.bot.v.mode=1;s.linked=nil end},
    {'observed linked health loss',function(s) s.bot.v.mode=16;s.word=0 end},
    {'off lane support',function(s) s.bot.v.lane=1 end},
    {'other team lane creep',function(s) s.c.v.name='npc_dota_creep_badguys_melee' end},
    {'carry approach',function(s)
        s.bot.v.name='npc_dota_hero_skeleton_king';s.bot.v.range=150;s.c=s:creep(260);s.friendly={s.c}
    end},
}) do
    test(case[1],function()
        local s=scene()
        case[2](s)
        assert(s.roam.GetDesire()==0 and not s.bot:GetTarget())
    end)
end
for _,case in ipairs({
    {'actual attack range',function(s) s.c=s:creep(400) end},
    {'contact allowance',function(s) s.c=s:creep(450) end},
    {'healthy ordinary laning',function(s) s:quiet() end},
    {'no recent damage',function(s) s.bot.v.recentDamage=false end},
    {'no visible hero pressure',function(s) s.threat=0;s.enemies={} end},
    {'middle lane',function(s) s.bot.v.lane=2 end},
    {'after opening',function(s) s.clock=600 end},
    {'another support outside the pilot',function(s) s.bot.v.name='npc_dota_hero_warlock' end},
    {'an acquired attack',function(s) s.bot.v.attackTarget=s.c end},
    {'carry in contact',function(s)
        s.bot.v.name='npc_dota_hero_skeleton_king';s.bot.v.range=150;s.c=s:creep(170)
    end},
}) do
    test(case[1],function()
        local s=scene()
        case[2](s)
        s.friendly={s.c}
        s:expectAttack(s.c)
    end)
end
test('a rejected approach does not hide a reachable deny',function()
    local s=scene()
    local second=s:creep(250)
    s.friendly={s.c,second}
    s:expectAttack(second)
end)
test('ordinary enemy last hit retains priority',function()
    local s=scene()
    local enemy=s:creep(515)
    enemy.v.team,enemy.v.name=3,'npc_dota_creep_badguys_ranged'
    s.nearby={enemy}
    s:expectAttack(enemy)
end)
for _,kind in ipairs({'hero','building','owned','other'}) do
    test('unchanged friendly '..kind,function()
        local s=scene()
        s.j.ShouldDisengageLane(s.bot)
        if kind=='owned' then s.c.v.pid=5
        elseif kind=='other' then s.c.v.name='npc_dota_neutral_centaur_outRunner'
        else s.c.v[kind]=true end
        assert(s.x.CanBeAttacked(s.c))
    end)
end
local function acquired()
    local s=scene()
    s:quiet()
    assert(s.roam.GetDesire()==.97 and s.bot:GetTarget()==s.c)
    s.clock,s.bot.v.mode,s.linked,s.word=423.633,16,.033,52
    return s
end
test('new pressure invalidates the retained bid without writing movement',function()
    local s=acquired()
    assert(s.roam.GetDesire()==0 and not s.bot:GetTarget())
    s.roam.Think()
    s:expectNoAttack()
end)
test('Think rechecks pressure even without another bid',function()
    local s=acquired()
    s.roam.Think()
    assert(not s.bot:GetTarget())
    s:expectNoAttack()
end)
test('the newer owner keeps its target',function()
    local s=acquired()
    s.bot.v.target=s.enemies[1]
    s.roam.Think()
    assert(s.bot:GetTarget()==s.enemies[1])
    s:expectNoAttack()
end)
test('an existing last-hit windup is not cleared or redirected',function()
    local s=acquired()
    local target=s:creep(220)
    target.v.team=3
    s.bot.v.activity,s.bot.v.attackTarget=1503,target
    s.roam.Think()
    assert(s.bot:GetAttackTarget()==target)
    s:expectNoAttack()
end)
test('a queued spell is not replaced',function()
    local s=acquired()
    s.bot.v.queued=1
    s.roam.Think()
    s:expectNoAttack()
end)
for _,state in ipairs({'dead','hidden','immune'}) do
    test('release invalid '..state..' before retaining',function()
        local s=acquired()
        s.c.v[state]=true
        if state=='hidden' then
            local function forbidden() error('read hidden creep') end
            s.c.GetHealth,s.c.GetLocation,s.c.GetPlayerID=forbidden,forbidden,forbidden
        end
        assert(s.roam.GetDesire()==0 and not s.bot:GetTarget())
        s.roam.Think()
        s:expectNoAttack()
    end)
end
print(string.format('Contested deny: %d passed, 0 failed',count))
