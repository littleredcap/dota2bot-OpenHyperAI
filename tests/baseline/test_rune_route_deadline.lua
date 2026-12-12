-- R375's straight-distance deadline ended about 300 units before contact.
-- Synthetic engine paths isolate that contract; they are not a live navmesh
-- measurement. R379 corrected the native scalar to internal edges only.
-- Exercise the real selector and sole Rune executor throughout.
local fixture=dofile('tests/baseline/rune_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)
    local ok,why=pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why)end
end
local function close(a,b)assert(math.abs(a-b)<.001,tostring(a)..' ~= '..tostring(b))end
local function scene(reply)
    local s=fixture()
    s.now=398.1
    s.bot.x,s.bot.y=0,0
    s.bot.GetCurrentMovementSpeed=function()return 310 end
    for id=0,3 do s.locations[id]=s.env.Vector(5000,0,0);s.statuses[id]=2 end
    s.locations[3]=s.env.Vector(1565.8,0,0);s.statuses[3]=1
    s.requests={}
    s.env.GeneratePath=function(origin,target,zones,callback)
        assert(origin.x==s.bot.x and origin.y==s.bot.y,'not the requesting hero origin')
        assert(type(zones)=='table' and next(zones)==nil,'unexpected avoidance source')
        s.requests[#s.requests+1]={a=origin,z=target,callback=callback}
        if reply then reply(s,s.requests[#s.requests])end
    end
    for i=1,40 do
        local name,value=debug.getupvalue(s.rune.GetDesire,i)
        if name=='X'then s.select=value.SelectPostHornRune;break end
    end
    assert(s.select)
    function s:deadline()return assert(self.select(),'candidate disappeared').deadline end
    function s:think()self.rune.Think()end
    function s:path(q)
        local v=self.env.Vector
        return {v(q.a.x,300),v(q.z.x,300),v(q.z.x,q.z.y)}
    end
    function s:deliver(q,length,path)q=q or self.requests[1];q.callback(length or 1865.8,0,path or self:path(q))end
    s.direct=398.1+1565.8/310+3
    s.routed=398.1+2165.8/310+3
    return s
end

test('only the selected executor queries a path; bids never acquire or send',function()
    local s=scene()
    for i=1,20 do assert(s.rune.GetDesire()>0)end
    assert(#s.requests==0 and #s.actions==0)
    s:think();assert(#s.requests==1 and #s.actions==1 and s.actions[1][1]=='move')
    for i=1,5 do s:think()end
    assert(#s.requests==1)
end)
test('R375-shaped detour finishes the visible last 295 units after the old deadline',function()
    local s=scene(function(s,q)s:deliver(q)end)
    s:think();close(s:deadline(),s.routed)
    s.now,s.bot.x=406.233,1565.8-295
    assert(s.rune.GetDesire()>0);s:think()
    assert(s.actions[#s.actions][1]=='move')
    s.now,s.bot.x=407.033,1565.8-40
    s:think();assert(s.actions[#s.actions][1]=='pickup' and s.actions[#s.actions][2]==3)
end)
test('a callback records geometry without actions or selector mutation',function()
    local s=scene();s:think()
    local count=#s.actions;s.now=398.2;s:deliver()
    assert(#s.actions==count);close(s:deadline(),s.direct)
    for i=1,5 do s.rune.GetDesire()end
    close(s:deadline(),s.direct)
    s:think();close(s:deadline(),s.routed)
end)
test('the initial request clock fixes the deadline, not callback or polling time',function()
    local s=scene();s:think();s.now=399;s:deliver();s:think()
    close(s:deadline(),s.routed)
    for i=1,10 do s.now=399+i*.1;s:think();close(s:deadline(),s.routed)end
    assert(#s.requests==1)
end)
test('the measured deadline still expires while visible even inside pickup range',function()
    local s=scene(function(s,q)s:deliver(q)end);s:think()
    s.now,s.bot.x=s.routed+.01,1565.8-30
    assert(s.rune.GetDesire()==0)
    local n=#s.actions;s:think();assert(#s.actions==n and #s.requests==1)
end)
test('a pending callback never leaves the original move waiting',function()
    local s=scene();s:think();assert(s.actions[1][1]=='move')
    s.now=401.2;s:think();close(s:deadline(),s.direct)
    s:deliver();s:think();close(s:deadline(),s.direct)
    assert(#s.requests==1 and #s.actions==3)
end)
test('a missing path API preserves the bounded old acquisition',function()
    local s=scene();s.env.GeneratePath=nil;s:think()
    assert(#s.requests==0 and s.actions[1][1]=='move');close(s:deadline(),s.direct)
end)
test('a path API exception is contained and not retried in the same episode',function()
    local s=scene();local calls=0
    s.env.GeneratePath=function()calls=calls+1;error('unavailable')end
    s:think();s.now=399;s:think()
    assert(calls==1 and #s.actions==2);close(s:deadline(),s.direct)
end)
for _,bad in ipairs({'negative','nan','infinite','missing','scalar','endpoint','short','reported-long','two-argument'})do
    test('invalid path keeps the old deadline: '..bad,function()
        local s=scene();s:think();local q=s.requests[1];local n=#s.actions
        if bad=='negative'then q.callback(-1,0,s:path(q))
        elseif bad=='nan'then q.callback(0/0,0,s:path(q))
        elseif bad=='infinite'then q.callback(math.huge,0,s:path(q))
        elseif bad=='missing'then q.callback(2165.8,0,nil)
        elseif bad=='scalar'then q.callback(2165.8,0,{7})
        elseif bad=='endpoint'then q.callback(1565.8,0,{s.env.Vector(200,0)})
        elseif bad=='short'then q.callback(1,0,s:path(q))
        elseif bad=='reported-long'then q.callback(9000,0,s:path(q))
        else q.callback(2165.8,s:path(q))end
        assert(#s.actions==n);s:think();close(s:deadline(),s.direct)
    end)
end
test('only the first callback receipt belongs to the single estimate',function()
    local s=scene();s:think()
    s.requests[1].callback(-1,0,{})
    s:deliver();s:think();close(s:deadline(),s.direct)
end)
test('same-cycle mode handoffs cannot create a second query or renew the estimate',function()
    local s=scene(function(s,q)s:deliver(q)end);s:think()
    s.rune.OnEnd();s.rune.OnStart();s.now=399;s:think()
    close(s:deadline(),s.routed);assert(#s.requests==1)
end)
test('an old cycle callback cannot enlarge a different current episode',function()
    local s=scene();s:think();local old=s.requests[1]
    s.now=480.1;s:think();assert(#s.requests==2)
    local current=s:deadline()
    s:deliver(old);s:think();close(s:deadline(),current)
    s:deliver(s.requests[2]);s:think()
    close(s:deadline(),480.1+2165.8/310+3)
end)
test('a changed rune location cannot borrow the old path',function()
    local s=scene();s:think()
    s.locations[3]=s.env.Vector(1450,0);s:deliver();s:think()
    close(s:deadline(),s.direct)
end)
test('teleport displacement cannot borrow the old origin',function()
    local s=scene();s:think()
    s.now=398.2;s.bot.x=1200;s:deliver();s:think()
    close(s:deadline(),s.direct)
end)
test('an unsafe selected opportunity cannot apply geometry or issue another move',function()
    local s=scene();s:think();s:deliver()
    local n=#s.actions;s.unsafe=true;s:think()
    assert(#s.actions==n and s.rune.GetDesire()==0)
    s.unsafe=false;close(s:deadline(),s.direct)
end)
for _,lock in ipairs({'queued','cast','channel','using'})do
    test('path queries preserve the existing action lock: '..lock,function()
        local s=scene();s.bot[lock]=lock=='queued'and 1 or true
        s:think();assert(#s.requests==0 and #s.actions==0)
    end)
end
test('an already targeted live attack is preserved before navigation',function()
    local s=scene();s.bot.action=1;s.bot.target=s.unit(0,0)
    assert(s.rune.GetDesire()==0);s:think()
    assert(#s.requests==0 and #s.actions==0)
end)
test('a straight certified route does not increase an ordinary deadline',function()
    local s=scene(function(s,q)q.callback(0,0,{q.z})end)
    s:think();close(s:deadline(),s.direct)
end)

test('a prior bottle commitment cannot have its valid deadline shortened',function()
    local s=scene(function(s,q)q.callback(0,0,{q.z})end)
    s.locations[3]=s.env.Vector(1000,0);s.bot.hp=600
    local bottle={charges=1}
    function bottle:IsFullyCastable()return true end
    function bottle:GetCurrentCharges()return self.charges end
    s.bot.FindItemSlot=function(_,name)return name=='item_bottle'and 0 or -1 end
    s.bot.GetItemSlotType=function(_,slot)return slot==0 and 0 or -1 end
    s.bot.GetItemInSlot=function(_,slot)return slot==0 and bottle or nil end
    s.bot.Action_UseAbility=function()s.actions[#s.actions+1]={'bottle'}end
    s.rune.OnStart();s:think()
    local first=s:deadline()
    assert(s.actions[1][1]=='bottle'and #s.requests==0)
    s.now,s.bot.x,bottle.charges=399.1,400,0;s:think()
    assert(#s.requests==1);close(s:deadline(),first)
end)
test('native internal cost excludes the origin connector without discarding it',function()
    local s=scene(function(s,q)q.callback(1865.8,0,s:path(q))end)
    s:think();close(s:deadline(),s.routed)
end)


test('a malformed current movement speed cannot certify a displaced route',function()
    local s=scene();s:think();s:deliver()
    s.bot.GetCurrentMovementSpeed=function()return 0/0 end
    s:think();close(s:deadline(),s.direct)
end)
test('a missing rune after the callback never grants a move or pickup',function()
    local s=scene();s:think();s:deliver()
    s.statuses[3]=2
    local n=#s.actions;s:think()
    assert(#s.actions==n and s.rune.GetDesire()==0)
end)

for _,why in ipairs(errors)do print(why)end
print(string.format('Rune path deadline: %d passed, %d failed',passed,#errors))
if #errors>0 then os.exit(1)end
