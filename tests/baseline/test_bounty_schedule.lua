-- R373 235.800, position (-1719,4612), 835 HP, action 2, queue 0,
-- zero reported threat and no rune bid. Distance 744.7 is reconstructed.
-- Put the north point on the x-axis at that distance. UNKNOWN, AVAILABLE,
-- attack, rival and danger inputs below are controlled, not logged facts.
local fixture=dofile('tests/baseline/rune_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err) end
end
local function scene(id)
    local s=fixture()
    local e=s.env
    s.id=id
    for i=0,3 do
        s.locations[i]=e.Vector(i==id and 0 or 5000,0)
        s.statuses[i]=e.RUNE_STATUS_UNKNOWN
    end
    s.bot.GetUnitName=function()return 'npc_dota_hero_dragon_knight'end
    s.bot.GetAssignedLane=function()return e.LANE_TOP end
    s.bot.hp,s.bot.maxhp=835,880
    s.bot.xingyiLaneSafetyTrace=true
    s.confirmed=0
    e.print=function(line)
        if line:find('event=probe-confirmed',1,true) then s.confirmed=s.confirmed+1 end
    end
    e.GetRuneType=function()error('probe must not require hidden rune type')end
    e.IsLocationVisible=function()return false end
    for i=1,30 do
        local key,value=debug.getupvalue(s.rune.GetDesire,i)
        if key=='X' then s.select=value.SelectPostHornRune;break end
    end
    assert(s.select)
    function s:sample(at,status,d)
        self.now,self.statuses[self.id]=at,status
        if d then self.bot.x,self.bot.y=self.locations[self.id].x+d,self.locations[self.id].y end
        local n=#self.actions
        local c=self.select()
        local bid=self.rune.GetDesire()
        assert((bid>0)==(c~=nil) and n==#self.actions,'proposal changed state')
        return c
    end
    function s:run(at,status,d,phase,chosen)
        local c=self:sample(at,status,d)
        local n=#self.actions
        self.rune.Think()
        if not phase then
            assert(not c and #self.actions==n,'unexpected bid or command at '..at)
            return
        end
        assert(c and c.id==(chosen or self.id) and c.phase==phase,'wrong episode at '..at)
        local a=self.actions[n+1]
        assert(#self.actions==n+1 and a,'missing or duplicate command')
        if phase=='acquire' and c.distance<=64 then
            assert(a[1]=='pickup' and a[2]==c.id)
        else
            assert(a[1]=='move' and a[2]==self.locations[c.id])
        end
        return c
    end
    return s
end

test('R373 DK near north bounty 235.800 approaches and picks only on confirmation',function()
    local s=scene(2)
    s.bot.x,s.bot.y=-1719,4612
    s.locations[2]=s.env.Vector(s.bot.x+744.7,s.bot.y)
    local p=s:run(235.800,0,nil,'probe')
    assert(math.abs(p.distance-744.7)<.01 and p.deadline==243 and p.cycle==1)
    s:run(239.933,0,40,'probe')
    s:run(240.067,1,40,'acquire')
    assert(s.confirmed==1)
end)

for id=2,3 do
    local label='bounty '..id..' '
    for _,spawn in ipairs({240,480}) do
        for _,status in ipairs({0,2}) do
            test(label..spawn..' bounded check status '..status,function()
                local s=scene(id)
                s:run(spawn-7.001,status,744.7)
                for _,dt in ipairs({-7,-4.2,-.033,0,.133,3}) do
                    local p=s:run(spawn+dt,status,744.7,'probe')
                    assert(p.bounty and p.cycle==spawn/240 and p.spawn==spawn and p.deadline==spawn+3)
                end
                s:run(spawn+3.001,status,40)
                s:run(spawn+3.1,1,40,'acquire')
                assert(s.confirmed==1)
            end)
        end
        test(label..spawn..' confirmation before spawn preserves deadline across re-entry',function()
            local s=scene(id)
            s:run(spawn-6,0,750,'probe')
            local a=s:run(spawn-1,1,600,'acquire')
            assert(a.deadline==spawn+4 and a.cycle==spawn/240)
            s.rune.OnEnd();s.rune.OnStart()
            -- The fixture has no vision: retain the submitted point under
            -- the same deadline, not a fresh UNKNOWN probe or acquisition.
            assert(s:run(spawn,0,200,'acquire').deadline==a.deadline)
            assert(s:run(spawn+.1,1,150,'acquire').deadline==a.deadline and s.confirmed==1)
            s:run(spawn+4.001,1,48)
        end)
    end
    for _,t in ipairs({180,360,540}) do
        test(label..t..' no off-cycle probe or reset of a spent acquisition',function()
            local s=scene(id)
            for _,dt in ipairs({-7,-1,0,1,3}) do s:run(t+dt,0,400) end
            s=scene(id)
            local a=s:run(t-1,1,300,'acquire')
            assert(s:run(t+.1,1,120,'acquire').deadline==a.deadline)
            s:run(t+3.1,1,40)
            s=scene(id)
            s:run(t,1,40,'acquire')
        end)
    end
    test(label..' a new 8 minute spawn is independent of a spent 4 minute pickup',function()
        local s=scene(id)
        s:run(240.5,1,40,'acquire')
        s.bot.action=2
        s:run(244,1,40)
        s:run(473,0,800,'probe')
        s:run(480,1,64,'acquire')
    end)
    test(label..' visible bounty beats nearer unknown river and yields to closer ally',function()
        local s=scene(id)
        s.locations[0]=s.env.Vector(680,0)
        s:run(240,1,750,'acquire')
        s=scene(id)
        s.allies[2]=s.unit(30,0)
        s.env.BOT_MODE_RUNE=7
        s.allies[2].GetActiveMode=function()return 7 end
        s.env.GetTeamPlayers=function()return {0,1}end
        s:run(236,0,750)
        s:run(240,1,750)
        s.allies[2].dead=true
        s:run(241,1,40,'acquire')
    end)
    test(label..' visible river takes priority over unknown bounty',function()
        local s=scene(id)
        s.locations[1]=s.env.Vector(1100,0)
        s.statuses[1]=1
        s:run(480,0,320,'acquire',1)
    end)
end

for id=0,1 do
    for _,spawn in ipairs({120,240,360,480}) do
        test('river '..id..' schedule '..spawn,function()
            local s=scene(id)
            s:run(spawn-7.01,0,900)
            local c=s:run(spawn-7,0,900,'probe')
            assert(not c.bounty and c.cycle==spawn/120 and c.deadline==spawn+3)
            s:run(spawn+3,0,60,'probe')
            s:run(spawn+3.01,0,60)
            s:run(spawn+3.1,1,60,'acquire')
        end)
    end
end

for _,guard in ipairs({
    {'live attack',function(s)s.bot.action,s.bot.target=1,s.unit(200)end},
    {'danger',function(s)s.unsafe=true end},
    {'attacked',function(s)
        local enemy=s.unit(50)
        enemy.target=s.bot
        s.bot.GetNearbyHeroes=function()return {enemy}end
    end},
    {'rooted outside contact',function(s)s.bot.rooted=true end},
    {'dead',function(s)s.bot.dead=true end},
    {'casting',function(s)s.bot.cast=true end},
    {'queued',function(s)s.bot.queued=1 end},
    {'channel',function(s)s.bot.channel=true end},
}) do
    test('recheck '..guard[1]..' between bid and execution',function()
        for _,status in ipairs({1,0}) do
            local s=scene(2)
            assert(s:sample(235.8,status,744.7))
            guard[2](s);s.rune.Think()
            assert(#s.actions==0)
        end
    end)
end
for _,msg in ipairs(errors)do print(msg)end
print(string.format('R373 bounty schedule: %d passed, %d failed',passed,#errors))
assert(#errors==0,'bounty schedule regression')
