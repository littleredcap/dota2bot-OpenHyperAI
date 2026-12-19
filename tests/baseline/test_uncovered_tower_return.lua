-- R374. Real coordinates, attack intervals and incoming receipts from the
-- top lane. Synthetic order timings and attack damage. No private inputs.
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local function scene()
    local s=opening()
    local b=s.bot.v
    s.env.BOT_MODE_ATTACK,s.env.BOT_MODE_RETREAT=2,4
    s.env.BOT_ACTION_TYPE_ATTACK,s.env.BOT_ACTION_TYPE_NONE,s.env.BOT_ACTION_TYPE_IDLE=4,0,1
    s.clock,s.game=494.300,699.167
    b.name,b.pid,b.level='npc_dota_hero_dragon_knight',1,6
    b.x,b.y,b.hp,b.maxhp,b.range,b.damage,b.regen=-5598,5339,1160,1160,150,81,10
    b.mode,b.action,b.activity,b.recentDamage=1,2,1502,false
    b.lane=1
    s.nearby,s.enemies={},{}
    s.t=s.unit{team=3,tower=true,building=true,x=-5275,y=6036,range=700,hp=998,maxhp=1800,
        damage=59,interval=1,point=.6,last=s.game-3,name='npc_dota_badguys_tower1_top'}
    s.towers={s.t}
    function s.bot:GetAssignedLane()return b.lane end
    function s.bot:WasRecentlyDamagedByTower(seconds)return s.hit and s.clock-s.hit<seconds or false end
    s.j.GetTeamFountain=function()return {x=-7175,y=-6670}end
    s.j.GetLocationTowardDistanceLocation=function(unit,point,step)
        local a=unit:GetLocation()
        local k=step/s.env.GetUnitToLocationDistance(unit,point)
        return {x=a.x+k*(point.x-a.x),y=a.y+k*(point.y-a.y)}
    end
    function s:at(time,x,y)
        self.clock,self.game=time,204.867+time
        b.x,b.y=x,y
    end
    function s:none()
        local emergency,risk=self.j.ShouldDisengageLane(self.bot)
        assert(not emergency and (not risk or not risk.laneExit),'unexpected order')
    end
    function s:out(source)
        if source=='lock' then self.t.v.attackTarget=self.bot end
        self:none()
        self.t.v.attackTarget=nil
        self:at(495.433,-5720,5283)
        if source=='shot' then b.projectiles={{is_attack=true,caster=self.t,location={x=-5650,y=5339}}} end
        self:none()
        b.projectiles={}
        self:at(496.067,-5737,5230)
        if source=='damage'then self.hit=495.933 end
        self:none()
        self:at(497.133,-5720,5209)
        b.action,b.activity=1,1500
        self:none()
        b.action,b.activity=2,1502
        self:at(497.733,-5621,5339)
    end
    function s:pick()
        assert(self.roam.GetDesire()==1.10,'no return intervention')
        assert(#self.movements()==0 and not self.bot.publicLaneRetreat,'selection moved')
    end
    function s:submit()
        b.mode=16
        self.roam.Think()
    end
    return s
end
local passed,failed=0,{}
local function check(label,run)
    local ok,err=pcall(run,scene())
    if ok then passed=passed+1 else failed[#failed+1]=label..' '..tostring(err) end
end
for _,source in ipairs({'lock','shot','damage'})do
    check(source..' then clear then re-enter',function(s)
        s:out(source);s:pick();s:submit()
        local leg=assert(s.bot.publicLaneRetreat)
        assert(#s.movements()==1 and s.movements()[1]==leg.destination)
        assert(s.env.GetUnitToLocationDistance(s.t,leg.destination)>s.env.GetUnitToUnitDistance(s.bot,s.t))
        assert(s.j.LaneWithdrawalActive(s.bot),'active withdrawal lost item claim'); assert(not s.bot.publicLaneThreat.risk.sideLaneRetreatRouting,'expanded opening trade pilot')
        s:at(497.8,-5630,5322)
        assert(s.roam.GetDesire()==1.10)
        s:submit();assert(#s.movements()==1,'duplicate step')
        s:at(498.8,leg.destination.x,leg.destination.y);s:none()
        assert(not s.bot.publicLaneRetreat)
        s.bot.v.mode=1;s:at(498.933,-5621,5339);s:none()
    end)
end
check('return then idle',function(s)
    s:out('shot');s.bot.v.action=1;s.bot.v.activity=1500;s:pick()
end)
check('R374 494.300 to 497.733, tower hidden at clearance only',function(s)
    local b,t=s.bot.v,s.t
    t.v.interval=.9/1.1
    t.v.attackTarget=s.bot;s:none()
    local loc,name,focus=t.GetLocation,t.GetUnitName,t.GetAttackTarget
    t.v.hidden=true
    t.GetLocation=function()error('fog location')end
    t.GetUnitName=function()error('fog name')end
    t.GetAttackTarget=function()error('fog focus')end
    s:at(496.067,-5737,5230);s:none()
    b.action,b.activity=1,1500
    s:at(497.133,-5720,5209);s:none()
    b.action,b.activity=2,1502
    s:at(497.667,-5645,5339);s:none()
    t.GetLocation,t.GetUnitName,t.GetAttackTarget=loc,name,focus
    t.v.hidden,t.v.attackTarget=false,nil
    s:at(497.733,-5621,5339);s:pick()
    s:at(497.767,-5609,5339);s:submit()
    assert(#s.movements()==1)
end)
check('same-frame replay does not duplicate or remove the submitted leg',function(s)
    s:out('damage');s:pick();s:submit()
    local leg=assert(s.bot.publicLaneRetreat)
    s.bot.v.action=0
    s:submit();s:submit()
    assert(s.bot.publicLaneRetreat==leg and #s.movements()==1)
end)
for _,entry in ipairs({'desire','risk'})do
    check('death before returning clears contact via '..entry,function(s)
        s:out('lock');s.bot.v.dead=true
        if entry=='desire'then s.roam.GetDesire() else s.j.ShouldDisengageLane(s.bot) end
        s.bot.v.dead=false;s.clock=s.clock+.033;s:none()
    end)
end
check('no actual exposure',function(s)s:out();s:none()end)
check('lock but never cleared',function(s)
    s.t.v.attackTarget=s.bot;s:none();s.t.v.attackTarget=nil
    s:at(494.45,-5660,5320);s:none()
    s:at(494.6,-5621,5339);s:none()
end)
check('still going away',function(s)
    s:out('damage');s:at(497.733,-5760,5180);s:none()
end)
check('other caster shot',function(s)
    s.bot.v.projectiles={{is_attack=true,caster=s.unit{team=3,damage=25},location={x=-5660,y=5220}}}
    s:out();s:none()
end)
check('stale evidence',function(s)s:out('shot');s.clock=507;s:none()end)
check('a different visible tower',function(s)
    s:out('damage');s.t.v.name='npc_dota_badguys_tower2_top';s:none()
end)
check('a hidden source is not a tower receipt',function(s)
    local fog=s.unit{team=3,tower=true,hidden=true}
    fog.GetUnitName=function()error('fogged identity')end
    fog.GetAttackDamage=function()error('fogged damage')end
    s.bot.v.projectiles={{is_attack=true,caster=fog}}
    s:out();s:none()
end)
check('a public targetless gap before Think is revalidated',function(s)
    s:out('damage');s:pick()
    s.clock=s.clock+.033;s.bot.v.mode=16;s.bot.v.action=0
    s:none()
    s:submit()
    assert(#s.movements()==1 and s.bot.publicLaneRetreat)
end)
check('a preventive leg completes its finite goal after new tower cover',function(s)
    s:out('damage');s:pick();s:submit()
    s:at(497.867,-5640,5314)
    s.friendly={s.unit{team=2,x=-5700,y=5310,pid=-1,hp=550,maxhp=550}}
    -- A wave's arrival alone does not prove that tower focus was transferred.
    s.t.v.attackTarget=s.friendly[1]
    local leg=s.bot.publicLaneRetreat;assert(leg.requiresClearance)
    assert(s.roam.GetDesire()==1.1 and #s.movements()==1,'a wave cancelled unfinished clearance')
    s:at(498.8,leg.destination.x,leg.destination.y);s:none()
    assert(not s.bot.publicLaneRetreat and #s.movements()==1)
end)
check('a previous idle position cannot trigger on a new tower hit there',function(s)
    s:at(495.433,-5720,5283);s:none()
    s:at(496.067,-5720,5209);s:none()
    s:at(497.733,-5621,5339);s.t.v.attackTarget=s.bot;s:none()
end)
check('first exposure plus a retreat in progress stays with the engine',function(s)
    s:out('damage');s:at(497.733,-5621,5339)
    s:pick()
    s:at(497.800,-5631,5328)
    s:submit();assert(#s.movements()==0)
end)
check('does not use an invisible tower',function(s)
    s:out('damage');s.t.v.hidden=true
    s.t.GetLocation=function()error('tower location in fog')end
    s.t.GetAttackTarget=function()error('tower target in fog')end
    s.t.GetUnitName=function()error('tower name in fog')end
    s:none()
end)
check('no valid route',function(s)s:out('damage');s.env.IsLocationPassable=function()return false end;s:none()end)
check('do not approach the tower along an unsafe route',function(s)
    s:out('damage')
    s.j.GetLocationTowardDistanceLocation=function()return {x=-5500,y=5480} end
    s.env.IsLocationPassable=function(v)return v.x==-5500 and v.y==5480 end
    s:none()
end)
local function wave(s,hp,team)
    return s.unit{team=team,hp=hp,maxhp=550,x=-5600,y=5380,pid=-1,
        name=team==2 and 'npc_dota_creep_goodguys_melee' or 'npc_dota_creep_badguys_melee'}
end
for label,alter in pairs({
    cover=function(s)s.friendly={wave(s,500,2)}end,
    lastHit=function(s)s.nearby={wave(s,20,3)}end,
    incomingWave=function(s)s.nearby={wave(s,550,3)}end,
    candidate=function(s)s.bot.v.target=wave(s,36,3)end,
    swing=function(s)s.bot.v.attackTarget=wave(s,20,3);s.bot.v.activity=1503 end,
    kill=function(s)s.bot.v.target=s.unit{hero=true,team=3,hp=10}end,
    cast=function(s)s.bot.v.casting=true end,
    queued=function(s)s.bot.v.queued=1 end,
    root=function(s)s.bot.v.rooted=true end,
    escape=function(s)s.bot.v.mode=4 end,
    attack=function(s)s.bot.v.mode=2 end,
    nearbyHero=function(s)s.enemies={s.unit{team=3,pid=8,hero=true,x=-5798,y=5300,damage=35}}end,
    mid=function(s)s.bot.v.lane=2 end,
    ranged=function(s)s.bot.v.range=600 end,
    late=function(s)s.clock=600 end,
    newFocus=function(s)s.t.v.attackTarget=wave(s,400,2)end,
})do
    check(label,function(s)s:out('damage');alter(s);s:none()end)
end
for _,reason in ipairs({'wave','target','queued','route','stale'})do
    check('commit rechecks '..reason,function(s)
        s:out('damage');s:pick()
        if reason=='wave'then s.friendly={wave(s,550,2)}
        elseif reason=='target'then s.bot.v.target=wave(s,30,3)
        elseif reason=='queued'then s.bot.v.queued=1
        elseif reason=='stale'then s.clock=s.clock+.3
        else s.env.IsLocationPassable=function()return false end end
        s:submit()
        assert(#s.movements()==0 and not s.bot.publicLaneRetreat)
    end)
end
for _,msg in ipairs(failed)do io.stderr:write(msg..'\n')end

check('R392 admitted uncovered tower return survives firstThink133ms',function(s)
 s:out('damage');s:pick();s.env.BOT_ACTION_TYPE_IDLE=1;s.bot.v.mode,s.bot.v.action=16,1;s.roam.OnStart()
 s.clock,s.game=s.clock+.133333,s.game+.133333;assert(s.roam.GetDesire()==1.1);s:submit();assert(#s.movements()==1)
end)

print('Uncovered tower return: '..passed..' passed, '..#failed..' failed')
assert(#failed==0)
