-- The R357 trace has a committed 360s probe, then AVAILABLE at 358.667.
-- Exercise the real selector, executor and deadline, with one nearby slot.
local fixture=dofile('tests/baseline/rune_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)
    local ok,reason=pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(reason) end
end
local function setup(id)
    local s=fixture()
    s.id=id or 1
    for i=0,3 do s.locations[i]=s.env.Vector(i==s.id and 0 or 5000,0,0) end
    s.bot.GetCurrentMovementSpeed=function() return 330 end
    s.bot.xingyiLaneSafetyTrace=true
    s.confirmations=0
    s.env.print=function(line)
        if line:find('event=probe-confirmed',1,true) then s.confirmations=s.confirmations+1 end
    end
    for i=1,40 do
        local name,value=debug.getupvalue(s.rune.GetDesire,i)
        if not name then break end
        if name=='X' then s.selectRune=value.SelectPostHornRune; break end
    end
    assert(s.selectRune)
    return s
end
local function sample(s,t,status,distance)
    s.now,s.statuses[s.id],s.bot.x=t,status,distance
    return s.selectRune()
end
local function submit(s,t,status,distance)
    local bid=sample(s,t,status,distance)
    assert(bid and bid.id==s.id and s.rune.GetDesire()>0)
    local n=#s.actions
    s.rune.Think()
    assert(#s.actions==n+1)
    return bid
end
local function reject(s,t,status,distance)
    assert(not sample(s,t,status,distance) and s.rune.GetDesire()==0)
    local n=#s.actions
    s.rune.Think()
    assert(#s.actions==n)
end

test('R357 the original deadline survives the boundary and a mode handoff',function()
    local s=setup()
    local probe=submit(s,357.933,2,1558.7)
    assert(probe.phase=='probe' and probe.cycle==3 and probe.deadline==363)
    local acquire=submit(s,358.667,1,1358.3)
    assert(math.abs(acquire.deadline-365.783)<.001)
    s.bot.action,s.bot.target=1,s.unit(99,0)
    reject(s,359.300,1,1260.4)
    s.rune.OnEnd(); s.rune.OnStart()
    s.bot.action,s.bot.target=2,nil
    assert(submit(s,359.833,1,1205.4).deadline==acquire.deadline)
    local after=submit(s,360.167,1,1095.4)
    assert(after.deadline==acquire.deadline,string.format('lease changed %.3f -> %.3f',acquire.deadline,after.deadline))
    assert(submit(s,365.367,1,1010.2).deadline==acquire.deadline)
    reject(s,365.8,1,42)
end)
test('only the committed probe converts, once, before spawn',function()
    local s=setup()
    submit(s,357.933,2,1558.7)
    local p=sample(s,358.667,1,1358.3)
    assert(p.phase=='acquire' and p.cycle==3 and s.confirmations==0)
    submit(s,358.667,1,1358.3)
    submit(s,359.833,1,1205.4)
    submit(s,360.167,1,1095.4)
    assert(s.confirmations==1)
end)
test('both rune periods retain the first pre-boundary confirmation',function()
    for id=0,3 do
        local s=setup(id)
        local expected=id<2 and 3 or 2
        submit(s,353,0,700)
        local a=submit(s,354,1,330)
        assert(a.cycle==expected and a.deadline==358)
        reject(s,359,1,100)
        reject(s,360,1,50)
        assert(submit(s,360+(id<2 and 120 or 180),1,50).cycle==expected+1)
    end
end)
test('an acquisition does not regress to probe or renew on status flicker',function()
    local s=setup()
    submit(s,355,2,880)
    local a=submit(s,356,1,660)
    reject(s,357,0,500)
    reject(s,358,2,400)
    assert(submit(s,359,1,365).deadline==a.deadline)
    assert(submit(s,360.3,1,44).deadline==a.deadline)
    assert(s.actions[#s.actions][1]=='pickup')
    reject(s,361.1,1,44)
end)
test('old uncollected rune is not promoted without an executed probe',function()
    local s=setup()
    local a=submit(s,341,1,800)
    assert(a.cycle==2)
    reject(s,357.8,1,800)
    local fresh=submit(s,360.3,1,690)
    assert(fresh.cycle==3 and fresh.deadline>a.deadline and s.confirmations==0)
end)
test('an unprobed first sighting keeps its current cycle',function()
    local s=setup()
    local old=submit(s,358.6,1,40)
    assert(old.cycle==2 and s.confirmations==0)
    s.bot.action=2
    local fresh=submit(s,360.1,1,45)
    assert(fresh.cycle==3 and fresh.deadline>old.deadline)
end)
test('a proposal or blocked probe cannot claim the upcoming cycle',function()
    local s=setup()
    assert(sample(s,357.933,2,1558.7).cycle==3 and s.rune.GetDesire()>0)
    s.bot.queued=1; s.rune.Think()
    assert(#s.actions==0)
    s.bot.queued=0
    assert(submit(s,358.667,1,1358.3).cycle==2 and s.confirmations==0)
end)
test('a blocked conversion does not commit the acquisition deadline',function()
    local s=setup()
    submit(s,357.933,2,1558.7)
    local proposed=sample(s,358.667,1,1358.3)
    s.bot.channel=true; s.rune.Think()
    assert(#s.actions==1 and s.confirmations==0)
    s.bot.channel=false
    local real=submit(s,360.2,1,1200)
    assert(real.deadline>proposed.deadline and s.confirmations==1)
end)
test('another rune cannot borrow a probe at the same clock boundary',function()
    local s=setup()
    submit(s,357.933,2,1558.7)
    s.locations[0],s.locations[1]=s.locations[1],s.locations[0]
    s.id=0
    assert(submit(s,358.667,1,600).cycle==2 and s.confirmations==0)
end)
for _,err in ipairs(errors) do io.stderr:write('FAIL '..err..'\n') end
print('R357 rune cycle: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'rune cycle regression')
