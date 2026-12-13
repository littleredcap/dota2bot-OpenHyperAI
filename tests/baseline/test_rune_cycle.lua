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
        local boundary=id<2 and 360 or 480
        local period=id<2 and 120 or 240
        local expected=boundary/period
        submit(s,boundary-7,0,700)
        local a=submit(s,boundary-6,1,330)
        assert(a.cycle==expected and a.deadline==boundary-2)
        reject(s,boundary-1,1,100)
        reject(s,boundary,1,50)
        assert(submit(s,boundary+period,1,50).cycle==expected+1)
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
-- R365 supplies the approach, pickup and divergence. Different rune types
-- at the same visible point are controlled inputs, not a replay claim.
local function river(id)
    local s=setup(id)
    local e=s.env
    e.BOT_MODE_RUNE=7
    e.RUNE_WATER,e.RUNE_DOUBLEDAMAGE,e.RUNE_HASTE,e.RUNE_REGENERATION,e.RUNE_INVALID=89,0,90,91,-1
    -- South Water has an explicit native Item handoff; retain this generic
    -- native Rune-cycle suite on a different old type for the South slot.
    s.oldKind=s.id==1 and e.RUNE_REGENERATION or e.RUNE_WATER
    s.kind=s.oldKind
    function s.bot:GetActiveMode()return e.BOT_MODE_RUNE end
    function s.bot:GetMana()return 200 end
    function s.bot:GetMaxMana()return 435 end
    local j=e.require(e.GetScriptDirectory()..'/FunLib/jmz_func')
    function j.CanNotUseAction()return false end
    function j.IsAttacking()return false end
    e.IsLocationVisible=function()return not s.fog end
    e.GetRuneType=function(slot)
        assert(not s.fog and slot==s.id and slot<2 and s.statuses[slot]==1,'unobserved rune type')
        return s.kind
    end
    return s
end
local function diverge(s,probed)
    local offset=s.id<2 and 0 or 120
    if probed then submit(s,offset+353.767,2,1563.3) end
    local old=submit(s,offset+354.467,1,1332.3)
    assert(old.cycle==(s.id<2 and 2 or 1)+(probed and 1 or 0))
    submit(s,offset+358.333,1,56.3)
    assert(s.actions[#s.actions][1]=='pickup')
    local n=#s.actions
    assert(sample(s,offset+358.533,1,100.2).inFlight)
    s.rune.Think()
    assert(#s.actions==n)
    assert(submit(s,offset+358.733,1,166.2).inFlight)
    assert(s.actions[n+1][1]=='move' and s.actions[n+1][2].x==166.2)
    s.rune.OnEnd()
    return old
end
test('a distinct visible rune after divergence gets the same opportunity with or without a probe',function()
    for _,probed in ipairs({false,true}) do
        local s=river()
        local old=diverge(s,probed)
        s.kind=s.env.RUNE_DOUBLEDAMAGE
        local fresh=submit(s,360.233,1,595)
        assert(fresh.cycle==3 and math.abs(fresh.deadline-(360.233+595/330+3))<.001)
        assert(fresh.deadline>old.deadline and s.actions[#s.actions][2]==s.locations[1])
        assert(submit(s,362,1,45).deadline==fresh.deadline)
        assert(s.actions[#s.actions][1]=='pickup' and s.actions[#s.actions][2]==1)
    end
end)
test('replacement needs a public change across the boundary on the same spot',function()
    local s=river()
    diverge(s,true)
    s.kind=s.env.RUNE_HASTE
    reject(s,359.9,1,595)
    reject(s,360,0,595)
    reject(s,360.1,2,595)
    s.fog=true; reject(s,360.2,1,595)
    s.fog=false; s.kind=s.env.RUNE_INVALID; reject(s,360.3,1,595)
    s.kind=999; reject(s,360.4,1,595)
    s.kind=s.oldKind; reject(s,360.5,1,595)
    s.kind=s.env.RUNE_HASTE; s.locations[1]=s.env.Vector(20,0,0)
    reject(s,360.6,1,595)
    s.locations[1]=s.env.Vector(0,0,0)
    assert(submit(s,360.7,1,595).phase=='acquire')
end)
test('fog before spawn and bounty slots cannot establish river identity',function()
    for _,id in ipairs({0,2}) do
        local s=river(id)
        s.fog=id==0
        diverge(s,true)
        s.kind=s.env.RUNE_HASTE; s.fog=false
        reject(s,id<2 and 360.233 or 480.233,1,595)
    end
end)
test('bids and blocked execution cannot spend the one replacement or extend its deadline',function()
    local s=river(0)
    diverge(s,true)
    s.kind=s.env.RUNE_HASTE
    local proposed=assert(sample(s,360,1,595))
    s.bot.channel=true; s.rune.Think(); s.bot.channel=false
    s.kind=s.oldKind; reject(s,360.1,1,595)
    s.kind=s.env.RUNE_HASTE
    local fresh=submit(s,362,1,595)
    assert(fresh.deadline>proposed.deadline)
    s.kind=s.env.RUNE_DOUBLEDAMAGE
    assert(submit(s,363,1,510).deadline==fresh.deadline)
    reject(s,fresh.deadline+.01,1,44)
end)
test('a running pickup keeps its original deadline until handoff',function()
    local s=river()
    submit(s,353.767,2,1563.3)
    local old=submit(s,354.467,1,1332.3)
    submit(s,358.333,1,56.3)
    s.kind=s.env.RUNE_HASTE
    local n=#s.actions
    local bid=sample(s,360,1,49)
    assert(bid.inFlight and bid.deadline==old.deadline)
    s.rune.Think()
    assert(#s.actions==n)
    s.bot.action=s.env.BOT_ACTION_TYPE_IDLE
    assert(submit(s,360.1,1,50).deadline>old.deadline)
end)
test('a no-op at contact cannot commit a proposed replacement',function()
    local s=river()
    diverge(s,true)
    s.kind=s.env.RUNE_HASTE
    s.bot.action=s.env.BOT_ACTION_TYPE_PICK_UP_RUNE
    local n=#s.actions
    sample(s,360,1,44)
    s.rune.Think()
    assert(#s.actions==n)
    s.bot.action=s.env.BOT_ACTION_TYPE_IDLE
    s.kind=s.oldKind; reject(s,360.1,1,44)
    s.kind=s.env.RUNE_HASTE
    assert(submit(s,361,1,44).deadline>364)
end)

for _,err in ipairs(errors) do io.stderr:write('FAIL '..err..'\n') end
print('R357 rune cycle: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'rune cycle regression')
