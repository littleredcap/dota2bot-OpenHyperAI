-- Public team matching with real navigation, independent hero VMs and the
-- existing sole selected Rune executor. No allied private lease is supplied.
local function read(path)local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s end
local source=read('tests/test_team_rune_task.lua')
local fixture=assert(loadstring(source:sub(1,assert(source:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local n=0;local function check(v,why)n=n+1;assert(v,why)end
local function plan(s,h,m,j,e,i)return m[i].Resolve(j,h[i],e[i])end
local function all(s,h,m,j,e)for i=1,5 do plan(s,h,m,j,e,i)end end
do
    local s,h,m,j,e=fixture();local complete=false
    for _,env in ipairs(e)do env.GetTeamMember=function(i)return (complete or i<=3)and h[i]or nil end end
    for i=1,5 do check(not plan(s,h,m,j,e,i),'partial allied initialization cannot dispatch the first spawned core')end
    complete=true
    check(plan(s,h,m,j,e,5)~=nil,'the complete public roster releases normal opening collection')
end
do
    local s,h,m,j,e=fixture();s.spots[-1]=-6000;h[4].x=-5900;h[5].x=-1000
    for _,env in ipairs(e)do env.GetTower=function(_,id)
        local x=id==6 and -5000 or id==3 and -2000 or -500
        return {x=x,GetLocation=function()return env.Vector(x)end}
    end end
    local a=plan(s,h,m,j,e,4);local b=plan(s,h,m,j,e,5)
    check(a and b and a.task.spot==1 and b.task.spot==-1,'opening lane affinity is stable when supports start nearer each other’s target')
    for i=1,5 do
        plan(s,h,m,j,e,i)
        for _,c in pairs(h[i].ohaTeamRunes.assignments)do
            check(not c or c.id==3 and c.task.spot==1 or c.id==4 and c.task.spot==-1,
                'five VMs agree on the same ordinary support responsibilities')
        end
    end
end
do
    local s,h,m,j,e=fixture();s.now=900;s.status[-1]=1;h[5].x=-1000
    all(s,h,m,j,e);h[5].mode=7;all(s,h,m,j,e)
    s.now=901;h[5].x=-1400;all(s,h,m,j,e)
    s.now=902;h[5].x=-1450;h[4].x=-2200
    for i=1,5 do
        plan(s,h,m,j,e,i)
        check(h[i].ohaTeamRunes.assignments[1].id==4,'slightly different later positions do not evict the observed advancing collector')
    end
    h[5].hurt=true;h[5].effects='hostile-unquantified'
    local modifier=h[5].HasModifier
    h[5].HasModifier=function(actor,name)return name=='modifier_warlock_shadow_word' or modifier(actor,name)end
    check(plan(s,h,m,j,e,4)~=nil,'actual new danger releases the old collector for a qualified successor')
end
do
    local s,h,m,j,e=fixture();s.now=900;s.status[-1]=1;h[5].mode=7;h[5].x=-1000
    all(s,h,m,j,e);s.now=901;h[5].x=-1400;all(s,h,m,j,e)
    h[1].x=-2400
    check(plan(s,h,m,j,e,1)~=nil,'an actual in-range core can settle the rune rather than holding a needless support walk')
    h[1].target={x=h[1].x,IsCreep=function()return true end};h[1].windup=true
    check(not plan(s,h,m,j,e,1),'even a free pickup cannot interrupt the core’s real creep windup')
end
do
    local s,h,m,j,e=fixture();s.now=900;s.status[-1]=1;h[5].x=-1000
    for i=1,4 do h[i].dead=true end
    for _,env in ipairs(e)do
        env.IsLocationPassable=function(p)return not(p.x> -1800 and p.x< -1600 and math.abs(p.y)<100)end
        env.GeneratePath=function(a,z,_,callback)
            callback(math.abs(a.x-z.x)+1000,0,{env.Vector(a.x,500),env.Vector(z.x,500),z})
        end
    end
    local c=plan(s,h,m,j,e,5)
    check(c and c.pathDistance==2400,'a wall on the straight chord cannot reject a certified navigable detour')
    h[5].mode=7;m[5].Think(j,h[5],e[5])
    check(h[5].orders[1]and h[5].orders[1][1]=='move','the unchanged sole executor submits the normal pathfinding Move')
end
do
    local s,h,m,j,e=fixture();s.now=900;s.status[-1]=1
    for _,env in ipairs(e)do env.GeneratePath=nil end
    check(not plan(s,h,m,j,e,5),'unknown navigation capability does not produce a remote trip')
    h[5].x=-2350;h[5].mode=7;m[5].Think(j,h[5],e[5])
    check(h[5].orders[1]and h[5].orders[1][1]=='pick','already in-range pickup does not require a fabricated walking path')
end
do
    local s,h,m,j,e=fixture();local pending={}
    e[5].GeneratePath=function(a,z,_,callback)pending[#pending+1]={a=a,z=z,callback=callback}end
    check(not plan(s,h,m,j,e,5),'the nominated own collector waits for its actual navigation input')
    local owner=h[5].ohaTeamRunes.assignments[1].id
    local delivered=0
    while #pending>0 and delivered<15 do
        local q=table.remove(pending,1);delivered=delivered+1
        q.callback(math.abs(q.a.x-q.z.x),0,{q.z});plan(s,h,m,j,e,5)
        if delivered<10 then check(not h[5].ohaTeamRunes.active,'partial path callbacks do not privately acquire an action')end
    end
    check(delivered==1 and plan(s,h,m,j,e,5)~=nil,'only the nominated own path is queried, rather than two-by-five private paths')
    check(h[5].ohaTeamRunes.assignments[1].id==owner,'callback arrival changes own admission without changing the public collector')
    check(#h[5].orders==0,'a completed plan still has no separate dispatch authority')
end
print('PASS: '..n..' real rune navigation, public continuity and initialization checks')
