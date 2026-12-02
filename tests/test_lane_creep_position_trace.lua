-- Exercise the actual position picker, its ordinary advance gate, and Probe.
-- Risk results below are explicit fixtures, not reconstructed R182 budgets.
-- No git/history or live-client paths are required by this exported-tree test.
local function read(path)
    local file=assert(io.open(path,'rb'));local text=file:read('*a');file:close();return text
end
local function section(text,first,last)
    local a=assert(text:find(first,1,true),'missing production start: '..first)
    local b=assert(text:find(last,a,true),'missing production end: '..last)
    return text:sub(a,b-1)
end
local source=read('bots/FunLib/jmz_func.lua')
local laneSource=read('bots/mode_laning_generic.lua')
local picker=section(source,'function J.GetLaningCreepPosition(', 'function J.CanSupportTakeLaneLastHit(')
local advance=section(source,'function J.CanAdvanceSideLaneStep(', '-- A veto of the default straight approach')
local toward=section(source,'function J.GetLocationTowardDistanceLocation(', 'function J.GetFaceTowardDistanceLocation(')
local issueMove=section(laneSource,'local function IssueQualifiedSupportMove(', '-- Returning to the lane is movement')
local approachConsumers=section(laneSource,'-- Main Lane creep approach','local function TryBlockedSideLaneReplan(')
local firing=section(laneSource,'\tlocal positionSeqBefore = bot.ohaLaneCreepPositionTraceSeq',
    '\n\tif not hitCreep and TrySideTowerResidentShot(')
local checks,failures=0,{}
local function check(value,message) checks=checks+1;assert(value,message) end
local function run(name,fn)
    local ok,err=pcall(fn)
    if not ok then failures[#failures+1]=name..': '..tostring(err) end
end
local function distance(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
local function vector(x,y,z)
    local result=newproxy(true)
    local mt=getmetatable(result)
    mt.__index={x=x,y=y,z=z or 0}
    mt.__add=function(a,b) return vector(a.x+b.x,a.y+b.y,a.z+b.z) end
    mt.__sub=function(a,b) return vector(a.x-b.x,a.y-b.y,a.z-b.z) end
    mt.__mul=function(a,b)
        if type(a)=='number' then return vector(a*b.x,a*b.y,a*b.z) end
        return vector(a.x*b,a.y*b,a.z*b)
    end
    mt.__div=function(a,b) return vector(a.x/b,a.y/b,a.z/b) end
    return result
end
local function fixture(enabled)
    local s={now=183.2333374,rows={},order={},calls={seen=0,threat=0,visible=0,passable=0,enemies=0},
        seenCount=0,harm=20,control=false,core=true,requireCount=0,rear=vector(-1000,0),
        lane=1,approaching=true}
    local function unit(identity,x,y)
        local u=setmetatable({loc=vector(x,y),hp=900,maxhp=1000,range=150,identity=identity},
            {__tostring=function(object) return object.identity end})
        function u:GetLocation()
            if self==s.creep then
                s.calls.targetLocation=(s.calls.targetLocation or 0)+1
                s.order[#s.order+1]='target-location'
            end
            return self.loc
        end
        function u:GetHealth() return self.hp end
        function u:GetMaxHealth() return self.maxhp end
        function u:GetAttackRange() return self.range end
        function u:GetCurrentMovementSpeed() return 300 end
        function u:GetPlayerID() return 2 end
        function u:GetAssignedLane() return s.lane end
        function u:GetUnitName() return self.name or 'npc_dota_hero_dragon_knight' end
        function u:GetActiveMode() return 1 end
        function u:GetActiveModeDesire() return .627 end
        function u:GetCurrentActionType() return 1 end
        function u:NumQueuedActions() return 0 end
        function u:IsAlive() return true end
        function u:IsIllusion() return false end
        function u:WasRecentlyDamagedByAnyHero() return s.recentHero==true end
        function u:WasRecentlyDamagedByCreep() return s.recentCreep==true end
        function u:GetNearbyLaneCreeps() return s.allied end
        return u
    end
    s.bot=unit('bot-DK',0,0)
    s.creep=unit('creep-A',400,0);s.creep.name='npc_dota_creep_badguys_melee'
    s.allied={unit('ally-A',40,0),unit('ally-B',80,0)}
    -- These melee heroes can cast into the route while being outside the
    -- preceding attack-range proximity gate. The oracle can reject a real
    -- crossing budget rather than making CanAdvance an always-true stub.
    s.enemies={unit('enemy-A',285,500),unit('enemy-B',285,-500)}
    s.creeps={s.creep};s.unit=unit
    local j={Customize=enabled and {TraceEngineDispatch=true,TraceSideLaneExit=true} or {}}
    j.IsCore=function() return s.core end
    j.GetHP=function(u) return u.hp/u.maxhp end
    j.IsValid=function(u) return u~=nil and u.invalid~=true end
    j.CanBeAttacked=function(u) return u.attackable~=false end
    j.IsValidHero=function(u) return u~=nil and u.invalid~=true end
    j.IsValidBuilding=function(u) return u~=nil and u.building==true end
    j.IsSuspiciousIllusion=function() return false end
    j.GetLocationToLocationDistance=distance
    j.IsInRange=function(a,b,r) return distance(a.loc,b.loc)<=r end
    j.IsRetreating=function(u) return u.retreat==true end
    j.GetLanePartner=function() return s.partner end
    j.GetEnemiesNearLoc=function()
        s.calls.enemies=s.calls.enemies+1
        s.order[#s.order+1]='near-enemies'
        local result={};for i=1,s.nearEnemies or 0 do result[i]=i end;return result
    end
    j.GetLastSeenEnemiesNearLoc=function(_,radius)
        s.calls.seen=s.calls.seen+1;s.lastSeenRadius=radius
        s.order[#s.order+1]='lastseen-'..radius
        local result={};for i=1,s.seenCount do result[i]=i end;return result
    end
    j.GetVisibleThreatAt=function(_,_,at)
        s.calls.threat=s.calls.threat+1
        s.order[#s.order+1]='threat'
        s.lastThreatPoint=at
        return s.harm,s.control,#s.enemies
    end
    j.VectorTowards=function(a,b,d)
        local gap=distance(a,b)
        return vector(a.x+(b.x-a.x)*d/gap,a.y+(b.y-a.y)*d/gap,a.z)
    end
    local env=setmetatable({J=j,Vector=vector,LANE_TOP=1,LANE_MID=2,LANE_BOT=3,
        DotaTime=function() return s.now end,GetTeam=function() return 2 end,
        GetLaneFrontLocation=function() return s.rear end,
        GetScriptDirectory=function() return 'bots' end,
        GetUnitToLocationDistance=function(u,p) return distance(u.loc,p) end,
        GetUnitToUnitDistance=function(a,b) return distance(a.loc,b.loc) end,
        IsLocationPassable=function(p)
            s.calls.passable=s.calls.passable+1
            s.order[#s.order+1]='passable'
            return not (s.blockedAt and s.blockedAt(p))
        end,
        IsLocationVisible=function(p)
            s.calls.visible=s.calls.visible+1
            s.order[#s.order+1]='visible'
            return not (s.unknownAt and s.unknownAt(p))
        end,
        print=function(...) local row={};for i=1,select('#',...) do row[i]=tostring(select(i,...)) end;s.rows[#s.rows+1]=table.concat(row,' ') end},
        {__index=_G})
    local probe=setfenv(assert(loadfile('bots/FunLib/engine_probe.lua')),env)()
    env.require=function(path)
        assert(path=='bots/FunLib/engine_probe','unexpected dependency '..tostring(path))
        s.requireCount=s.requireCount+1;return probe
    end
    setfenv(assert(loadstring(toward)),env)()
    setfenv(assert(loadstring(advance)),env)()
    setfenv(assert(loadstring(picker)),env)()
    dofile('tests/helpers/lane_move_owner.lua')(env)
    s.j,s.env,s.probe=j,env,probe
    function s:pick() return self.j.GetLaningCreepPosition(self.bot,self.lane,self.creeps,self.tower,self.enemies,self.approaching) end
    function s:traceRows()
        local rows={};for _,line in ipairs(self.rows) do if line:find('lane-creep-position',1,true) then rows[#rows+1]=line end end;return rows
    end
    return s
end
local function equivalent(a,b)
    if a==nil or b==nil then return a==nil and b==nil end
    return math.abs(a.x-b.x)<.00001 and math.abs(a.y-b.y)<.00001
end
local function compare(configure,message)
    local off,on=fixture(false),fixture(true)
    configure(off);configure(on)
    local a,b=off:pick(),on:pick()
    check(equivalent(a,b),message..': instrumentation must preserve returned coordinates/nil')
    for key,value in pairs(off.calls) do
        check(on.calls[key]==value,message..': changed query count '..key..' '..value..' -> '..tostring(on.calls[key]))
    end
    check(table.concat(on.order,':')==table.concat(off.order,':'),message..': instrumentation must preserve coordinate/sight/risk query order')
    check(#off:traceRows()==0 and off.requireCount==0,message..': default-off path must not load or print Probe')
    check(#on:traceRows()==1,message..': first observation must produce one position trace')
    return on,b
end
local function reason(s,expected)
    check(s:traceRows()[1]:find('reason='..expected,1,true)~=nil,'wrong first return reason; expected '..expected)
end

run('last-seen veto uses the actual single original query',function()
    local s,result=compare(function(s) s.seenCount=1 end,'last-seen gate')
    check(result==nil and s.calls.seen==1 and s.lastSeenRadius==750,'travel over160 must make exactly its original750 query')
    check(s.calls.threat==0,'the LastSeen veto must occur before the advance damage oracle')
    reason(s,'hold-lastseen-veto')
    local line=s:traceRows()[1]
    check(line:find('seen=1',1,true) and line:find('target=creep-A',1,true),'trace must capture actual seen count and target identity')
    check(line:find('hold=285.000,0.000',1,true) and line:find('rear=-1000.000,0.000',1,true),'trace must retain the points actually used')
    check(s.calls.targetLocation==1 and line:find('targetPoint=-',1,true),'helper coordinate access must not become a second explicit target read or a fabricated targetPoint')
end)
run('normal successful position retains real advance evaluation',function()
    local s,result=compare(function() end,'normal position')
    check(result~=nil and math.abs(result.x-285)<.001 and result.y==0,'ordinary screened route retains its original hold')
    check(s.calls.seen==1 and s.calls.threat==2,'clear LastSeen then check real crossing and arrival once each')
    reason(s,'hold-point')
    check(s:traceRows()[1]:find('seen=0',1,true),'a queried clear list is0, not unqueried unknown')
    check(s:traceRows()[1]:find('targetPoint=400.000,0.000',1,true),'a later original target-location call supplies its real coordinate')
end)
run('closest identity belongs to the current input list',function()
    local s=fixture(true)
    local nearer=s.unit('creep-nearer',250,0)
    s.creeps={s.creep,nearer}
    local point=s:pick()
    check(point~=nil and math.abs(point.x-135)<.001,'ordinary multi-creep setup continues to use its actual closest creep')
    check(s:traceRows()[1]:find('target=creep-nearer',1,true),'multi-creep query identifies its own closest rather than an external selected target')
    s.now=s.now+.01;s.creeps={s.creep}
    point=s:pick()
    check(point~=nil and math.abs(point.x-285)<.001,'the single-selected input retains the selected creep position')
    check(#s:traceRows()==2 and s:traceRows()[2]:find('target=creep-A',1,true),'a selected-only query remains immediately distinguishable from preceding setup')
end)
run('short travel preserves LastSeen short circuit',function()
    local s,result=compare(function(s) s.creep.loc=vector(250,0) end,'short position')
    check(result~=nil and s.calls.seen==0,'travel135 must not manufacture a LastSeen query for diagnostics')
    reason(s,'hold-point')
    check(s:traceRows()[1]:find('seen=-',1,true),'unqueried LastSeen must remain unknown in the trace')
end)
run('real advance path unknown remains rejected',function()
    local s,result=compare(function(s) s.unknownAt=function(p) return p.x>100 and p.x<200 end end,'unknown crossing')
    check(result==nil and s.calls.threat==0 and s.calls.visible==1,'unknown crossing fails the existing real route gate before budgets')
    reason(s,'hold-advance-veto')
end)
run('real damaging controlled crossing remains rejected',function()
    local s,result=compare(function(s) s.harm=300;s.control=true end,'controlled crossing')
    check(result==nil and s.calls.threat==1,'the existing two-enemy controlled damage threshold still vetoes the crossing')
    reason(s,'hold-advance-veto')
end)
run('blocked hold remains a geometry veto',function()
    local s,result=compare(function(s) s.blockedAt=function(p) return p.x==285 end end,'blocked hold')
    check(result==nil and s.calls.seen==0 and s.calls.threat==0,'blocked hold must stop before new sight or risk queries')
    reason(s,'hold-path-or-tower')
end)
run('visible tower hold boundary remains unchanged',function()
    local s,result=compare(function(s) s.tower=s.unit('tower',550,0);s.tower.building=true end,'tower hold')
    check(result==nil and s.calls.seen==0 and s.calls.threat==0,'tower boundary rejects the same hold before other queries')
    reason(s,'hold-path-or-tower')
end)
run('two-proximity-enemy approach remains rejected',function()
    local s,result=compare(function(s) s.enemies[1].loc=vector(285,400);s.enemies[2].loc=vector(285,-400) end,'proximate pair')
    check(result==nil and s.calls.threat==0,'existing approaching-last-hit proximity veto remains distinct from advance budget')
    reason(s,'hold-pressure')
end)
run('dual flags are both required',function()
    for _,config in ipairs({{},{TraceEngineDispatch=true},{TraceSideLaneExit=true},{TraceEngineDispatch=false,TraceSideLaneExit=true}}) do
        local s=fixture(false);s.j.Customize=config;s:pick()
        check(#s:traceRows()==0 and s.requireCount==0,'one missing/disabled flag must retain a silent path')
        check(s.bot.ohaLaneCreepPositionTraceSeq==nil,'disabled observability must not mint a query sequence')
    end
end)
run('trace carries high precision and explicit uncomputed values',function()
    local s=fixture(true);s.core=false;s:pick()
    local line=assert(s:traceRows()[1],'early exit must be observable')
    check(line:find('[OHA engine]',1,true) and line:find('p=2',1,true),'actual Probe must retain its engine and player prefix')
    check(line:find('clock=183.23334',1,true) and line:find('seq=1',1,true),'clock must have five decimals and a per-query sequence')
    check(line:find('target=-',1,true) and line:find('hold=-',1,true) and line:find('seen=-',1,true),'an early exit must not invent target, hold or a seen count')
    check(s.calls.seen==0 and s.calls.threat==0,'observability does not query risk on an old early exit')
    reason(s,'ineligible')
end)
run('target and reason transitions are immediate while steady samples throttle',function()
    local s=fixture(true);s.seenCount=1;s:pick()
    check(#s:traceRows()==1,'first gate sample appears')
    s.now=s.now+.1;s:pick()
    check(#s:traceRows()==1,'same target and reason are throttled within.7 seconds')
    s.now=s.now+.1;s.creep=s.unit('creep-B',400,0);s.creep.name='npc_dota_creep_badguys_ranged';s.creeps={s.creep};s:pick()
    check(#s:traceRows()==2,'new target cannot be swallowed by a previous creep sample')
    s.now=s.now+.1;s.seenCount=0;s:pick()
    check(#s:traceRows()==3,'changed result reason is immediate without waiting for a shared2s bucket')
    s.now=s.now+.69;s:pick()
    check(#s:traceRows()==3,'unchanged success remains throttled just before.7')
    s.now=s.now+.02;s:pick()
    local rows=s:traceRows()
    check(#rows==4,'unchanged success becomes visible after.7')
    check(rows[2]:find('target=creep-B',1,true) and rows[4]:find('seq=6',1,true),'same-bot sequence counts queries, including throttled observations')
end)

-- Keep the real ordinary-Lane selected->position->original Move wrapper.
-- The unrelated optional tower trace is inert here; it never dispatches.
local function installFiring(s,step)
    s.moves={};s.events={};s.selection={}
    local env=s.env
    env.bot=s.bot;env.botAssignedLane=s.lane;env.nInRangeEnemy=s.enemies
    env.hitCreep=s.creep;env.moveToCreep=true;env.approachStep=step;env.urgentApproach=true
    env.enemyTower=s.tower
    env.TraceSideTowerApproach=function() end
    env.LaneCamp={Cancel=function() error('unexpected camp mutation in fixture') end}
    function s.bot:Action_MoveToLocation(point)
        s.moves[#s.moves+1]=point;s.events[#s.events+1]='move'
    end
    local originalPrint=env.print
    env.print=function(...)
        local line=tostring(select(1,...))
        if line:find('lane-creep-selection-',1,true) then
            s.selection[#s.selection+1]={line=line,moves=#s.moves}
            s.events[#s.events+1]=line:match('lane%-creep%-selection%-(%w+)')
        end
        originalPrint(...)
    end
    s.fire=setfenv(assert(loadstring(approachConsumers..'\n'..issueMove..'\nreturn function()\n'..firing.."\nreturn 'continued'\nend")),env)()
end
run('actual Lane query is separate from its one issued Move',function()
    local s=fixture(true);installFiring(s);s.fire()
    check(#s.moves==1 and math.abs(s.moves[1].x-285)<.001,'actual original firing branch issues one hold Move')
    check(table.concat(s.events,':')=='query:move:issued','query is evidence before dispatch; issued follows the original actual Move')
    check(s.selection[1].moves==0 and s.selection[2].moves==1,'a query row must not be counted as an executed movement')
    check(s.selection[1].line:find('selected=creep-A',1,true) and s.selection[2].line:find('selected=creep-A',1,true),'the original selected identity survives query and dispatch')
    check(s.selection[1].line:find('positionSeq=1',1,true) and s.selection[2].line:find('positionSeq=1',1,true),'selection records correlate to this real position call sequence')
    check(s:traceRows()[1]:find('seq=1',1,true) and s:traceRows()[1]:find('target=creep-A',1,true),'position result exposes the same selected-only target identity')
end)
run('actual Lane nil position logs query without pretending to move',function()
    local s=fixture(true);s.seenCount=1;installFiring(s)
    check(s.fire()=='continued' and #s.moves==0,'nil position retains the original later-Lane fallthrough')
    check(#s.selection==1 and s.selection[1].line:find('lane-creep-selection-query',1,true),'rejected route produces query evidence only')
    check(s.selection[1].line:find('point=-',1,true) and s.selection[1].line:find('positionSeq=1',1,true),'nil result remains linked to the actual position veto')
end)
run('existing approach step cannot borrow a stale position sequence',function()
    local s=fixture(true);s.bot.ohaLaneCreepPositionTraceSeq=77
    installFiring(s,vector(135,0));s.fire()
    check(#s.moves==1 and s.moves[1].x==135,'the existing approachStep preserves its own original dispatch')
    check(#s:traceRows()==0 and s.calls.seen==0 and s.calls.threat==0,'short-circuited position expression remains unevaluated')
    check(s.selection[1].line:find('positionSeq=-',1,true) and s.selection[2].line:find('positionSeq=-',1,true),'the preceding query77 cannot be misattributed to this approachStep')
end)
run('actual declined original qualifier never produces an issued receipt',function()
    local s=fixture(true);installFiring(s,vector(135,0))
    s.j.CanSideSupportAdvance=function() return false end
    s.fire()
    check(#s.moves==0 and table.concat(s.events,':')=='query:declined','original qualification rejection remains a non-Move')
end)
run('default-off actual Lane retains the same dispatch and risk queries',function()
    local off,on=fixture(false),fixture(true)
    installFiring(off);installFiring(on);off.fire();on.fire()
    check(#off.moves==1 and #on.moves==1 and equivalent(off.moves[1],on.moves[1]),'selected Lane move remains identical with diagnostics disabled')
    check(#off.rows==0 and #off.selection==0 and off.requireCount==0,'default-off selected wrapper does not emit or load observation code')
    check(table.concat(off.order,':')==table.concat(on.order,':'),'selected wrapper does not add or reorder sight/risk/target-coordinate queries')
end)

if #failures>0 then
    for _,message in ipairs(failures) do io.stderr:write('FAIL '..message..'\n') end
    error(tostring(#failures)..' lane creep position trace scenario(s) failed')
end
print('PASS lane creep position trace '..checks..' checks')
