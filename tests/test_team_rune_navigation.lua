-- Production asynchronous navigation adapter, public geometry and real cache
-- lifecycle. Fake callbacks verify code contracts, not the live engine ABI.
local Nav=dofile('bots/FunLib/team_rune_navigation.lua')
local n=0;local function check(v,why)n=n+1;assert(v,why)end
local function vector(x,y,z)return {x=x,y=y,z=z or 0}end
local function scene()
    local s={now=0,origin=vector(0,0),requests={},state={}}
    s.e={Vector=vector,DotaTime=function()return s.now end,IsLocationPassable=function()return true end}
    s.h={GetPlayerID=function()return 0 end,GetLocation=function()return s.origin end}
    s.e.GeneratePath=function(a,z,zones,callback)
        check(type(zones)=='table','navigation queries do not create hidden avoidance state')
        local q={origin=a,target=z,engineCallback=callback,
            deliver=function(length,path)callback(length,0,path)end};s.requests[#s.requests+1]=q
        if s.reply then s.reply(q)end
    end
    s.target=vector(1000,0)
    function s:query(h,target,key)return Nav.Query(self.e,h or self.h,target or self.target,key or 'rune:0',self.now,self.state)end
    return s
end
do
    local s=scene();s:query();s.requests[1].engineCallback(1000,7.5,{s.target})
    local route=s:query()
    check(route and route.length==1000,'actual engine callback supplies the third-argument path')
end
do
    local s=scene();s:query();s.requests[1].engineCallback(1000,{s.target})
    local route,why=s:query()
    check(not route and why=='navigation-callback-shape','the unverified two-argument shape cannot silently grant a path')
end
do
    local s=scene();local route,why=s:query()
    check(not route and why=='navigation-pending','asynchronous request is not a fabricated straight path')
    local other={GetPlayerID=function()return 1 end,GetLocation=function()return vector(10,0)end}
    s:query(other);check(#s.requests==1,'one own VM submits at most one concurrent navigation query')
    s.requests[1].deliver(1800,{vector(0,400),vector(1000,400),s.target})
    route,why=s:query();check(route and route.length==1800,'a navigable detour retains its real extra walking cost')
    local halfway=Nav.Sample(s.e,route,.5)
    check(halfway.x==500 and halfway.y==400,'risk samples follow the actual detour, not a wall in the straight chord')
    s.now=.2;s.origin=vector(500,400);route=s:query()
    check(route and route.length==900,'actual position rebases the remaining path cost')
    check(#s.requests==2,'moving far along a certified path refreshes it in the background')
    check(s.state.entries['0/rune:0'].ready~=nil,'pending refresh does not evict the still valid original route')
end
for _,case in ipairs({'negative','missing','malformed','nan','endpoint','length'})do
    local s=scene();s:query();local q=s.requests[1]
    if case=='negative'then q.deliver(-1,{})
    elseif case=='missing'then q.deliver(1000,nil)
    elseif case=='malformed'then q.deliver(1000,{1000})
    elseif case=='nan'then q.deliver(0/0,{s.target})
    elseif case=='endpoint'then q.deliver(200,{vector(200,0)})
    else q.deliver(1000,{vector(0,2000),s.target})end
    local route,why=s:query()
    check(not route and why~='navigation-pending','bad engine geometry never becomes permission: '..case)
    check(#s.requests==1,'failed route has bounded retry: '..case)
end
do
    local s=scene();s.e.GeneratePath=nil
    local route,why=s:query();check(not route and why=='navigation-api-unavailable','a missing API is explicit and has no straight-line fallback')
end
do
    local s=scene();s.e.GeneratePath=function()error('fixture API unavailable')end
    local route,why=s:query();check(not route and why=='navigation-api-error' and s.state.lastError:find('fixture API'),
        'an API exception is observable and cannot escape the adapter')
end
do
    local s=scene();s:query();local old=s.requests[1]
    s.now=2
    local h={GetPlayerID=function()return 1 end,GetLocation=function()return vector(10,0)end}
    s:query(h);check(#s.requests==2,'a timed-out request cannot starve the other team candidates')
    old.deliver(1000,{s.target})
    check(not s.state.entries['0/rune:0'].ready,'late callback cannot overwrite a different active request')
    check(s.state.entries['0/rune:0'].reason=='navigation-timeout','timeout has its own recorded reason')
    s.requests[2].deliver(990,{s.target})
    local route=s:query(h);check(route and route.length==990,'the next candidate receives its own matching response')
end
do
    local s=scene();s:query();s.requests[1].deliver(1000,{s.target})
    s.now=2.1;local route=s:query();check(route and #s.requests==2,'scheduled refresh keeps a currently valid certificate')
    s.now=8.1;route=s:query();check(not route,'an unanswered refresh cannot renew the old route forever')
end
do
    local s=scene();s:query();s.requests[1].deliver(1000,{s.target})
    s.origin=vector(0,400);local route,why=s:query()
    check(not route and why=='navigation-pending','a path at another physical position is not reused off corridor')
end
do
    local s=scene();s:query();local old=s.requests[1];s.now=2
    old.deliver(1000,{s.target});local route,why=s:query()
    check(not route and why=='navigation-response-stale','a stale callback is rejected even before a later polling request')
end
do
    local s=scene();s:query();s.requests[1].deliver(1000,{s.target})
    s.now=-1;local route=s:query();check(not route,'clock rollback cannot reuse a future route')
end
do
    local s=scene();s:query();s.requests[1].deliver(1000,{s.target})
    s.now=.1;local route=s:query(nil,vector(0,1000))
    check(not route and #s.requests==2,'a different target under the same logical key needs its own geometry')
end
do
    local s=scene();local heroes={}
    for id=0,2 do
        local actor=id
        heroes[#heroes+1]={GetPlayerID=function()return actor end,GetLocation=function()return vector(actor*10,0)end}
    end
    for step=0,20 do s.now=step*.2;for _,h in ipairs(heroes)do s:query(h)end end
    local seen={};for _,q in ipairs(s.requests)do seen[q.origin.x]=true end
    check(seen[0]and seen[10]and seen[20],'repeated polling plus timeouts does not starve the third candidate')
end
do
    local s=scene();s:query();local old=s.requests[1]
    Nav.SetTasks(s.state,{['new:240']=true})
    check(not s.state.pending and next(s.state.entries)==nil,'ended task generation releases queued navigation work')
    s:query(nil,nil,'new:240');old.deliver(1000,{s.target})
    check(not s.state.entries['0/new:240'].ready,'an old task callback cannot become the new spawn batch’s certificate')
end
do
    local s=scene();s:query();s.requests[1].deliver(900,{vector(900,0)})
    local route=s:query()
    check(route and route.length==900 and route.terminalGap==100,'a valid in-range endpoint does not fabricate a final walk')
    check(math.abs(Nav.ArrivalSeconds(route,100)-8.75)<.001,'arrival budget subtracts only the remaining pickup margin')
end
do
    local s=scene();s:query();s.requests[1].deliver(1000,{s.target})
    s.origin=vector(500,80);s.e.IsLocationPassable=function(p)return p.y>40 end
    local route=s:query();check(not route,'being near an old path does not authorize a connector through blocked ground')
end
print('PASS: '..n..' asynchronous rune navigation lifecycle and detour checks')
