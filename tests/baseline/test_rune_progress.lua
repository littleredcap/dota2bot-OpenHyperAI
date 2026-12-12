-- R358/R360: selected Rune Think owns submission and the observed handoff.
-- These fixtures supply positions, never simulate a successful pickup or stop.
local fixture=dofile('tests/baseline/rune_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)
    local ok,msg=pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(msg) end
end
local function setup(id)
    local s=fixture()
    s.id=id or 1
    for i=0,3 do s.locations[i]=s.env.Vector(i==s.id and 0 or 5000,0,0) end
    s.statuses[s.id]=s.env.RUNE_STATUS_AVAILABLE
    s.now,s.bot.x,s.mode=187,40,7
    s.env.BOT_MODE_RUNE,s.env.BOT_ACTION_TYPE_PICK_UP_RUNE,s.env.BOT_ACTION_TYPE_ATTACK=7,7,4
    function s.bot:GetActiveMode() return s.mode end
    function s.bot:GetCurrentMovementSpeed() return 285 end
    local actual=s.bot.Action_PickUpRune
    function s.bot:Action_PickUpRune(slot) actual(self,slot);self.action=7 end
    local j=s.env.require(s.env.GetScriptDirectory()..'/FunLib/jmz_func')
    function j.ShouldDisengageLane() return s.unsafe,{laneExit=s.soft} end
    function j.CanNotUseAction() return s.locked or s.bot:NumQueuedActions()>0 end
    function j.IsAttacking() return s.windup end
    s.lines={}
    s.bot.xingyiLaneSafetyTrace=true
    s.env.print=function(line)s.lines[#s.lines+1]=line end
    function s:sample(t,x,y)
        self.now,self.bot.x,self.bot.y=t,x,y or 0
        return self.rune.GetDesire()
    end
    function s:step(t,x,y)
        assert(self:sample(t,x,y)>0,'no eligible bid at '..t)
        self.rune.Think()
    end
    function s:release(t,x)
        local before=#self.actions
        assert(self:sample(t,x)==0,'reacquired a closed episode')
        self.rune.Think()
        assert(#self.actions==before,'wrote after release')
    end
    function s:stopped()
        local call=self.actions[#self.actions]
        assert(call[1]=='move' and call[2].x==self.bot.x and call[2].y==self.bot.y,
            'pickup continued moving away or reversed into a chase')
        for _,cmd in ipairs(self.actions) do assert(cmd[1]~='clear' and cmd[1]~='attack') end
        local log=table.concat(self.lines,'\n')
        assert(log:find('event=pickup%-diverged[^\n]+action=7 queued=0'))
        assert(log:find('event=pickup%-stop%-submitted[^\n]+action=2 queued=0'))
    end
    return s
end
local function outward()
    local s=setup()
    s:step(188,39);s:step(188.15,83)
    assert(#s.actions==1 and s.actions[1][1]=='pickup' and s.actions[1][2]==1)
    return s
end

test('R360 3:58.767: observed outward movement is replaced before the boundary',function()
    local s=setup()
    s.locations[1]=s.env.Vector(1180,-1216,0)
    s:step(235.533,1160,-339);s:step(238.767,1179,-1179)
    assert(#s.actions==2 and s.actions[1][1]=='move' and s.actions[2][2]==1)
    s:step(238.967,1131,-1149)
    assert(#s.actions==2,'one outside sample stole the pickup')
    s:step(239.600,979,-1051);s:stopped()
    assert(s:sample(239.8,980,-1052)==0)
    s:step(240.100,862,-970)
    assert(#s.actions==4 and s.actions[4][2]==s.locations[1])
end)
test('R360 4:01.367: do not trust action 7 to 695 or walk back again',function()
    local s=setup()
    s.locations[1]=s.env.Vector(1180,-1216,0)
    s:step(240.1,862,-970);s:step(241.367,1133,-1179);s:step(241.500,1117,-1169)
    assert(#s.actions==2 and s.actions[2][1]=='pickup' and s.actions[2][2]==1)
    s:step(241.900,1022,-1106);s:stopped()
    -- Even if a stop does not take effect, do not recursively issue stops.
    s.bot.action=7
    for _,t in ipairs({242.6,243.667,244.5})do
        assert(s:sample(t,636,-784)==0);s.rune.Think()
    end
    assert(#s.actions==3)
end)
test('R358 49 to 68 to 88 and back to 22 stays with the engine',function()
    local s=setup()
    s:step(188.967,49.4);s:step(189.1,68.3);s:step(190.233,88.6)
    s:step(190.533,22.1);s:step(191.3,64.4)
    assert(#s.actions==1)
end)
test('one jump, a stationary action and duplicate polls are not sustained divergence',function()
    local s=setup()
    s:step(188,49);s:step(188.4,260)
    for _=1,5 do s:step(188.4,390) end
    s:step(189,260);s:step(189.4,100);s:step(190,34)
    assert(#s.actions==1)
end)
test('desire polls do not advance movement samples',function()
    local s=setup()
    s:step(188,41)
    for i=1,5 do assert(s:sample(188+i/10,60+40*i)>0) end
    s.rune.Think();assert(#s.actions==1)
    s:step(188.9,350);s:stopped()
end)
test('a turn toward the goal or re-entry resets evidence',function()
    local s=outward()
    s:step(188.3,125);s:step(188.5,85);s:step(188.8,170);s:step(188.9,42)
    s:step(189.3,190);s:step(189.42,280)
    assert(#s.actions==1)
    s:step(189.8,350);s:stopped()
end)
test('a stall cannot supply the duration for one late jump',function()
    local s=outward()
    s:step(189,83);s:step(189.1,190)
    assert(#s.actions==1)
    s:step(189.4,270);s:stopped()
end)
test('only one bounded retry when the engine never accepts either submission',function()
    local s=setup()
    s:step(188,39);s.bot.action=0
    s:step(188.1,85);s:step(188.3,37);s.bot.action=0
    s:release(188.6,38)
    assert(#s.actions==3 and s.actions[3][1]=='pickup')
end)
test('an acknowledged pickup which ended is no longer ours to replace',function()
    local s=outward()
    s.bot.action=2;s:release(188.6,215)
    assert(#s.actions==1)
end)
test('a changed reference point cannot masquerade as movement',function()
    local s=outward()
    s.locations[1]=s.env.Vector(-180,0,0)
    s:step(188.8,83)
    assert(#s.actions==1)
    s:release(188.9,83)
end)
test('a brief displacement while unable to act cannot prove continued pickup movement',function()
    local s=setup()
    s:step(188,39)
    s.locked=true;s:step(188.2,83)
    s.locked=false;s:step(188.7,220)
    assert(#s.actions==1)
    s:step(189.2,330);s:stopped()
end)
test('mode end closes command ownership and never resets a failed slot',function()
    local s=outward()
    s.rune.OnEnd();s.mode=1;s:release(188.6,235)
    s.rune.OnStart();s.mode=7;s:release(188.7,250)
end)
test('failure is per slot and per cycle, independent of rune class',function()
    for id=0,3 do
        local s=setup(id)
        s:step(188,41);s:step(188.12,78);s:step(188.7,186);s:stopped()
        assert(s.actions[1][2]==id)
        s:release(188.9,40)
        s.rune.OnEnd();s.rune.OnStart();s:release(189,40)
        s:step(240.1,40) -- next shared river and bounty boundary
        assert(#s.actions==3 and s.actions[3][2]==id)
    end
end)
test('a different visible rune can be acquired after a failed handoff',function()
    local s=outward()
    s:step(188.9,240);s:stopped()
    s.statuses[3]=1;s.locations[3]=s.env.Vector(245,0,0)
    s:step(189,240)
    assert(#s.actions==3 and s.actions[3][1]=='pickup' and s.actions[3][2]==3)
end)
test('a completed pickup and deadline expiry each release without replacing movement',function()
    local s=outward();s.statuses[1]=2;s:release(188.9,240)
    s=outward();s:release(192,240)
end)
test('foreign far pickup actions retain the normal approach',function()
    local s=setup()
    s.bot.action=7;s:step(188,465)
    assert(#s.actions==1 and s.actions[1][1]=='move' and s.actions[1][2]==s.locations[1])
end)
local interruptions={
    {'queue',function(s)s.bot.queued=1 end},
    {'cast',function(s)s.bot.cast=true end},
    {'use',function(s)s.bot.using=true end},
    {'channel',function(s)s.bot.channel=true end},
    {'root',function(s)s.bot.rooted=true end},
    {'action lock',function(s)s.locked=true end},
    {'windup',function(s)s.windup=true end},
    {'hero attack',function(s)s.bot.target=s.unit(80);s.bot.action=4 end},
    {'mode change',function(s)s.mode=1 end},
    {'death',function(s)s.bot.dead=true end},
    {'emergency retreat',function(s)s.unsafe=true end},
    {'soft retreat',function(s)s.soft={} end},
    {'rune disappears',function(s)s.statuses[1]=2 end},
    {'visible attack',function(s)
        local e=s.unit(230);e.target=s.bot
        s.bot.GetNearbyHeroes=function()return {e}end
    end},
}
for _,c in ipairs(interruptions) do
    test('no replacement when selected pickup loses priority to '..c[1],function()
        local s=outward()
        assert(s:sample(188.7,214)>0)
        c[2](s)
        s.rune.Think();assert(#s.actions==1)
    end)
end
test('queue intermission cannot join two disconnected outward samples',function()
    local s=outward()
    s.bot.queued=1;s:step(188.7,210)
    s.bot.queued=0;s:step(188.8,240)
    assert(#s.actions==1)
    s:step(189.2,332);s:stopped()
end)
for _,msg in ipairs(errors) do print(msg) end
print(string.format('Rune pickup movement: %d passed, %d failed',passed,#errors))
assert(#errors==0,'rune pickup movement regression')
