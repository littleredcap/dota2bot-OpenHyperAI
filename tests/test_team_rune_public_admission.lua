-- R290: healthy actors retained Retreat/0 before the horn. Use the real
-- independent-VM resolver and selected Rune callback, with production logging.
local function read(path)local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s end
local source=read('tests/test_team_rune_task.lua')
local fixture=assert(loadstring(source:sub(1,assert(source:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local n=0
local function check(v,why)n=n+1;assert(v,why)end
local function plan(s,h,m,j,e,i)return m[i].Resolve(j,h[i],e[i])end
local function owners(h)
    local ids={};for _,c in pairs(h.ohaTeamRunes.assignments)do if c then ids[c.id]=c.task.spot end end;return ids
end
do
    local s,h,m,j,e=fixture()
    for _,hero in ipairs(h)do hero.mode=4;hero.desire=0;hero.fountain=0 end
    local expected
    for i=1,5 do
        plan(s,h,m,j,e,i);local ids=owners(h[i]);local count=0
        for _ in pairs(ids)do count=count+1 end
        check(count==2,'Retreat/0 at a full fountain body does not erase opening candidates')
        if expected then for id,spot in pairs(expected)do check(ids[id]==spot,'same public roster has the same two owners in each VM')end end
        expected=ids
    end
    local f=assert(loadstring(read('bots/mode_rune_generic.lua')))
    setfenv(f,e[5])();check(e[5].GetDesire()==.93,'actual callback bids from the R290 zero-desire state')
    h[5].mode=7;e[5].Think();check(h[5].orders[1][1]=='move','actual selected callback reaches the existing sole Move writer')
end
do
    local s,h,m,j,e=fixture()
    h[5].mode=4;h[5].desire=.86;h[5].fountain=500
    check(plan(s,h,m,j,e,5)~=nil,'a positive generic Retreat bid alone is not current route danger')
    h[5].fountain=0
    check(plan(s,h,m,j,e,5)~=nil,'mode alone at the fountain is not proof of a necessary retreat')
    h[5].hp=.7;h[5].aura=true
    check(not plan(s,h,m,j,e,5),'incomplete fountain recovery remains a separate body veto')
end
do
    local s,h,m,j,e=fixture();h[5].mode=22;h[5].desire=1
    check(not plan(s,h,m,j,e,5),'an actually selected higher Ward duty cannot reserve an unexecutable Rune job')
    local assigned=0
    for i=1,5 do if plan(s,h,m,j,e,i)then assigned=assigned+1 end end
    check(assigned==2,'other eligible actors cover both opening jobs')
    h[5].desire=0
    check(plan(s,h,m,j,e,5)~=nil,'a stale Ward mode with a zero bid does not exclude an idle actor')
end
do
    local s,h,m,j,e=fixture();s.spots[-1]=-6000
    for i=1,5 do plan(s,h,m,j,e,i)end
    s.now=1;s.status[-1]=1
    for i=1,5 do
        plan(s,h,m,j,e,i)
        for _,c in pairs(h[i].ohaTeamRunes.assignments)do
            check(not c or c.distance<=625,'missed pre-horn departure cannot start a distant trip after spawning')
        end
    end
    h[5].x=-5900
    check(plan(s,h,m,j,e,5)~=nil,'an already nearby uncommitted actor may still take the live rune')
end
do
    local s,h,m,j,e=fixture();s.spots[-1]=-6000;h[5].mode=7
    for i=1,5 do plan(s,h,m,j,e,i)end
    s.now=-59;h[5].x=-2550
    for i=1,5 do plan(s,h,m,j,e,i)end
    s.now=7;s.status[-1]=1;h[5].x=-4800
    for i=1,5 do
        plan(s,h,m,j,e,i)
        local found=false
        for _,c in pairs(h[i].ohaTeamRunes.assignments)do
            if c and c.id==h[5].id then found=c.task.spot==-1 and c.distance>625 end
        end
        check(found,'public pre-horn distance progress preserves the long original trip in every VM')
    end
end
do
    local s,h,m,j,e=fixture();s.spots[-1]=-6000;h[5].mode=7
    m[5].Think(j,h[5],e[5]);check(#h[5].orders==1,'stationary counterexample really submitted an opening Move')
    s.now=-59;m[5].Think(j,h[5],e[5])
    s.now=1;s.status[-1]=1
    check(not plan(s,h,m,j,e,5),'selected mode and a private Move receipt do not replace observed pre-horn departure')
end
do
    local s,h,m,j,e=fixture();s.now=900;s.status[-1]=1
    for _,env in ipairs(e)do env.GetAncient=function()return {x=-10000,GetLocation=function()return env.Vector(-10000)end}end end
    for i=1,4 do h[i].dead=true end
    s.enemy={x=-3300,GetPlayerID=function()return 9 end,GetCurrentMovementSpeed=function()return 300 end}
    check(plan(s,h,m,j,e,5)~=nil,'known zero control allows the otherwise safe short visible race')
    s.control=nil
    check(not plan(s,h,m,j,e,5),'unknown reachable control is not interpreted as zero danger')
end
do
    local s,h,m,j,e=fixture();s.macro=true;h[5].defense=true
    j.GetDefenseTeleportDuty=function()error('no post-fight/tower assignment is acquired before the horn')end
    j.CanTakePostFightTrip=function()error('an unselected future macro plan must not veto the opening')end
    check(plan(s,h,m,j,e,5)~=nil,'pre-horn collection uses public actual duties rather than post-fight proposals')
end
do
    local s,h,m,j,e=fixture();local emitted={};j.Customize.TraceLaneDecisions=true
    local wrapper=read('bots/FunLib/aba_global_overrides.lua')
    local first=assert(wrapper:find('local orig_print = print',1,true))
    local last=assert(wrapper:find('\nlocal original_GetUnitToUnitDistance',first,true))
    local env=e[5];env.Utils={DebugMode=false};env.print=function(line)emitted[#emitted+1]=line end
    setfenv(assert(loadstring(wrapper:sub(first,last-1))),env)()
    plan(s,h,m,j,e,5)
    local planLine
    for _,line in ipairs(emitted)do if line:find('[OHA lane team rune plan]',1,true)then planLine=line end end
    check(planLine~=nil,'real production print filter retains the causal plan log')
    check(planLine:find('mode=',1,true) and planLine:find('desire=',1,true),'public mode and desire accompany candidate refusal reasons')
    h[5].mode=7;m[5].Think(j,h[5],env)
    check(emitted[#emitted]:find('[OHA lane team rune]',1,true),'selected executor trace survives production filtering')
    m[5].Release(j,h[5],'counterexample-complete')
    check(emitted[#emitted]:find('[OHA lane team rune release]',1,true),'release trace survives the same real filter')
end
print('PASS: '..n..' public rune admission, departure and production-log checks')
