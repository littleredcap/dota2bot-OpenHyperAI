-- R369. Three bids on one wave, 217.967, 223.100 and 226.967.
-- The first yield had no reason trace. Vary the blocker without assuming
-- the nearby dragon's later damage budget caused all three yields.
local fixture=dofile('tests/baseline/fixture.lua')
local passed,errors=0,{}
local function test(name,fn)
    local ok,msg=pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(msg) end
end
local function scene()
    local s=fixture()
    local b,e=s.bot,s.env
    e.LANE_TOP,e.LANE_MID,e.LANE_BOT=1,2,3
    e.ACTIVITY_IDLE,e.ACTIVITY_ATTACK,e.ACTIVITY_ATTACK2=1500,1503,1504
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT,e.BOT_MODE_TEAM_ROAM,e.BOT_MODE_EVASIVE_MANEUVERS=2,4,16,17
    e.BOT_ACTION_TYPE_IDLE,e.BOT_ACTION_TYPE_MOVE_TO,e.BOT_ACTION_TYPE_ATTACK=1,2,4
    e.DAMAGE_TYPE_MAGICAL=2
    e.IsLocationPassable=function()return true end
    function s.j.GetUnitTowardDistanceLocation(u,t,d)
        local p,q=u:GetLocation(),t:GetLocation()
        local k=d/e.GetUnitToUnitDistance(u,t)
        return e.Vector(p.x+(q.x-p.x)*k,p.y+(q.y-p.y)*k,0)
    end
    b.v.name,b.v.hp,b.v.maxhp='npc_dota_hero_shadow_shaman',760,760
    b.v.fountain,b.v.level,b.v.lane=12000,3,3
    b.v.range,b.v.move,b.v.damage,b.v.interval=400,285,70,1.5
    function b:GetNetWorth()return 1800 end
    function b:GetActiveModeDesire()return .369 end
    s.traces={}
    b.xingyiLaneSafetyTrace=true
    e.print=function(v)
        if v:find('[XY covered-tower]',1,true)then table.insert(s.traces,v) end
    end
    function s:count(text)
        local n=0
        for _,v in ipairs(self.traces)do if v:find(text,1,true)then n=n+1 end end
        return n
    end
    function s:creep(x,y,hp,team)
        return self.unit{team=team or 2,pid=-1,x=x,y=y,hp=hp or 550,maxhp=550,
            range=100,name=team==3 and 'npc_dota_creep_badguys_melee' or 'npc_dota_creep_goodguys_melee'}
    end
    s.friendly={s:creep(6235,-2427),s:creep(6306,-2441),s:creep(6165,-2436)}
    s.t=s.unit{team=3,x=6269,y=-2240,hp=1736,maxhp=1800,damage=90,range=700,interval=.82,
        tower=true,building=true,name='npc_dota_badguys_tower1_bot',attackTarget=s.friendly[1]}
    local function nearby(list,r)
        local out={}
        for _,u in ipairs(list)do
            if u:CanBeSeen() and u:IsAlive() and e.GetUnitToUnitDistance(b,u)<=r then out[#out+1]=u end
        end
        return out
    end
    function b:GetNearbyTowers(r,enemy)return enemy and nearby({s.t},r) or {} end
    function b:GetNearbyLaneCreeps(r,enemy)return nearby(enemy and s.nearby or s.friendly,r)end
    function b:GetNearbyHeroes(r,enemy)return nearby(enemy and s.enemies or s.allies,r)end
    function b:GetNearbyBarracks()return {}end
    e.GetAncient=function()return s.unit{team=3,x=7000,y=6700,building=true}end
    setfenv(assert(loadfile(e.GetScriptDirectory()..'/mode_team_roam_generic.lua')),e)()
    function s:at(t,x,y)
        self.clock,self.game=t,t+150.4
        b.v.x,b.v.y,b.v.action,b.v.activity,b.v.mode=x,y,1,1500,1
    end
    function s:orders()
        local out={}
        for _,u in ipairs(s.actions)do if u[1]~='target' then out[#out+1]=u end end
        return out
    end
    function s:walk()
        local n=#self:orders()
        assert(e.GetDesire()>0 and b:GetTarget()==self.t,'expected approach')
        b.v.mode=16
        e.Think()
        assert(self:orders()[n+1][1]=='move')
    end
    function s:noWalk()
        local n=#self:orders()
        assert(e.GetDesire()==0 and not b:GetTarget(),'same cover was selected again')
        e.Think()
        assert(#self:orders()==n)
    end
    s:at(217.967,6527,-3217)
    return s
end
local function failed()
    local s=scene()
    s:walk()
    s:at(219.233,6451,-2927)
    local b=s.bot.v
    b.action,b.activity,b.mode=2,1502,16
    s.friendly[4]=s:creep(6196,-2811,300)
    s:walk()
    s:at(220.2,6380,-2661)
    b.action,b.activity,b.mode=2,1502,16
    s:walk()
    s:at(220.367,6375,-2639)
    b.action,b.activity,b.mode=2,1502,16
    s.enemies={s.unit{hero=true,team=3,pid=9,name='npc_dota_hero_warlock',x=6240,y=-1210,hp=850,maxhp=850,damage=0}}
    s.env.Think()
    s.env.OnEnd()
    s.enemies={}
    s.friendly[1].v.dead=true
    s.t.v.attackTarget=s.friendly[2]
    s:at(223.100,6570,-3205)
    return s
end
test('same wave after defender disappears, focus dies and tower changes target',function()
    local s=failed()
    s:noWalk()
    s:at(226.967,6513,-3188)
    s.friendly[2].v.hp=155
    s:noWalk()
    assert(s:count('event=selected')==1 and s:count('reason=same-cover')==1)
end)
test('a genuinely independent group qualifies even with one old survivor',function()
    local s=failed()
    s.friendly[2].v.dead,s.friendly[3].v.dead=true,true
    s.friendly[5],s.friendly[6]=s:creep(6280,-2550),s:creep(6170,-2450)
    s.t.v.attackTarget=s.friendly[5]
    s:noWalk()
    s.friendly[7]=s:creep(6180,-2390)
    s:walk()
end)
test('new wave does not require a timer or reads from old units',function()
    local s=failed()
    for _,u in ipairs(s.friendly)do
        u.v.hidden=true
        function u:GetLocation()error('hidden location')end
        function u:GetHealth()error('hidden health')end
    end
    s.friendly={s:creep(6235,-2427),s:creep(6306,-2441),s:creep(6165,-2436)}
    s.t.v.attackTarget=s.friendly[1]
    s:walk()
end)
test('surviving healthy creeps cannot stand in for an unhealthy new group',function()
    local s=failed()
    s.friendly[5],s.friendly[6],s.friendly[7]=s:creep(6280,-2550),s:creep(6170,-2450,205),s:creep(6200,-2470,215)
    s:noWalk()
    s.friendly[6].v.hp=300
    s:walk()
end)
test('a single wave can yield direct damage logs without firing a tower shot',function()
    local s=scene()
    s:walk()
    s:at(218.2,6527,-3217)
    s.bot.v.mode,s.bot.v.action=16,2
    s.bot.publicLaneThreat=nil
    local original=s.j.ShouldDisengageLane
    s.j.ShouldDisengageLane=function(bot,selected)
        local emergency,risk=original(bot,selected)
        risk.damage=56
        return emergency,risk
    end
    s.env.Think()
    assert(s:count('reason=damage')==1 and s:count('risk=56.0')==1)
    assert(#s:orders()==1)
end)
test('another tower is independent',function()
    local s=failed()
    s.t.v.name='npc_dota_badguys_tower2_bot'
    s:walk()
end)
test('already in attack range can hit under identical cover',function()
    local s=failed()
    s:at(223.5,6269,-2630)
    assert(s.env.GetDesire()>0 and s.bot:GetTarget()==s.t)
    s.env.Think()
    local orders=s:orders()
    assert(orders[#orders][1]=='attack' and orders[#orders][2]==s.t and orders[#orders][3])
    assert(s:count('reason=attack-submitted')==1)
end)
test('an aborted vote before movement does not spend cover',function()
    local s=scene()
    assert(s.env.GetDesire()>0)
    s.t.v.attackTarget=nil
    s.env.Think()
    s.env.OnEnd()
    assert(#s:orders()==0)
    s.t.v.attackTarget=s.friendly[1]
    s:at(224,6527,-3217)
    s:walk()
end)
test('an earlier vote must recheck the new wave at first movement',function()
    local s=failed()
    local old=s.friendly
    s.friendly={s:creep(6235,-2427),s:creep(6306,-2441),s:creep(6165,-2436)}
    s.t.v.attackTarget=s.friendly[1]
    assert(s.env.GetDesire()>0 and s.bot:GetTarget()==s.t)
    local n=#s:orders()
    s.friendly=old
    s.t.v.attackTarget=s.friendly[2]
    s.env.Think()
    assert(#s:orders()==n and not s.bot:GetTarget())
end)
test('OnEnd cannot forget a submitted but unfinished movement',function()
    local s=scene()
    s:walk()
    s.env.OnEnd()
    s:at(226.967,6513,-3188)
    s:noWalk()
end)
test('stationary movement timeout is logged and cannot renew',function()
    local s=scene()
    s:walk()
    s:at(220,6527,-3217)
    s.bot.v.mode=16
    s.env.Think()
    assert(s:count('reason=step-timeout')==1)
    s.env.OnEnd()
    s:at(226,6513,-3188)
    s:noWalk()
end)
for _,team in ipairs({2,3})do
    test('normal creep hit remains available on team '..team,function()
        local s=failed()
        local c=s:creep(6350,-3170,15,team)
        table.insert(team==2 and s.friendly or s.nearby,1,c)
        assert(s.env.GetDesire()>0 and s.bot:GetTarget()==c)
        s.env.Think()
        local orders=s:orders()
        assert(orders[#orders][1]=='attack'and orders[#orders][2]==c)
    end)
end
for _,msg in ipairs(errors)do print(msg) end
print(string.format('Covered retry: %d passed, %d failed',passed,#errors))
assert(#errors==0)
