-- The R294 counterexample: same public actor/history, different callback
-- timing. A private certificate cannot choose a different team collector.
local function read(p)local f=assert(io.open(p,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s end
local source=read('tests/test_team_rune_task.lua')
local fixture=assert(loadstring(source:sub(1,assert(source:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local n=0;local function check(v,why)n=n+1;assert(v,why)end
local s,h,m,j,e=fixture();s.now=900;s.status[-1]=1;h[5].x=-1000;h[5].mode=7
for _,hero in ipairs(h)do hero.GetLocation=function()return {x=hero.x,y=hero.y or 0,z=0}end end
for _,env in ipairs(e)do
    env.GetUnitToLocationDistance=function(actor,p)
        local a=actor.GetLocation and actor:GetLocation()or actor
        return math.sqrt((a.x-p.x)^2+((a.y or 0)-p.y)^2)
    end
    env.GeneratePath=function(a,z,_,callback)callback(math.sqrt((a.x-z.x)^2+(a.y-z.y)^2),0,{z})end
end
local function all()for i=1,5 do m[i].Resolve(j,h[i],e[i])end end
all();m[5].Think(j,h[5],e[5]);check(h[5].ohaTeamRunes.active~=nil,'a real collector was selected and dispatched')
s.now=901;h[5].x=-1250;all()
s.now=902;h[5].x=-1400;h[5].y=250
local pending;e[5].GeneratePath=function(a,z,_,callback)pending={a=a,z=z,callback=callback}end
local owners={}
for i=1,5 do
    m[i].Resolve(j,h[i],e[i]);local assigned=h[i].ohaTeamRunes.assignments[1]
    owners[i]=assigned and assigned.id or -1
end
check(pending~=nil,'only the own collector has a pending refreshed path')
for i=2,5 do check(owners[i]==owners[1],'private navigation readiness cannot split public ownership')end
check(owners[1]==4,'the physically advancing collector retains its public nomination')
local before=0;for _,order in ipairs(h[5].orders)do if order[1]=='move'then before=before+1 end end
m[5].Think(j,h[5],e[5])
local after=0;for _,order in ipairs(h[5].orders)do if order[1]=='move'then after=after+1 end end
check(after==before,'unknown replacement navigation cannot issue a new unqualified move')
pending.callback(math.sqrt((pending.a.x-pending.z.x)^2+(pending.a.y-pending.z.y)^2),0,{pending.z})
all();check(m[5].Resolve(j,h[5],e[5])~=nil,'the accepted own path resumes the same collector')
for i=1,5 do check(h[i].ohaTeamRunes.assignments[1].id==4,'a late callback does not rewrite team nomination')end
for _,kind in ipairs({'missing-callback','unreachable'})do
    local s,h,m,j,e=fixture();s.now=900;s.status[-1]=1;h[5].x=-1000
    local late
    e[5].GeneratePath=function(a,z,_,callback)
        late=callback
        if kind=='unreachable'then callback(-1,0,{})end
    end
    for clock=900,905 do
        s.now=clock
        for i=1,5 do m[i].Resolve(j,h[i],e[i])end
    end
    for i=1,5 do check(h[i].ohaTeamRunes.assignments[1].id==3,
        'a publicly unselected, motionless nomination is replaced after its bounded attempt: '..kind)end
    check(#h[5].orders==0,'the failed own route never authorizes an ordinary Move')
    h[4].mode=7;m[4].Think(j,h[4],e[4])
    check(h[4].orders[1] and h[4].orders[1][1]=='move','the qualified successor actually receives movement')
    if kind=='missing-callback' and late then late(1400,0,{e[5].Vector(-2400)})end
    for i=1,5 do m[i].Resolve(j,h[i],e[i]);check(h[i].ohaTeamRunes.assignments[1].id==3,
        'an obsolete private callback cannot reclaim the public task')end
end
print('PASS: '..n..' independent navigation/public owner checks')
