-- The model's `allow` means no new emergency veto, not permission to suppress
-- the existing survival score. Extract real consumers; do not copy their logic.
-- Read only current files relative to the test tree; this runs in an exported
-- tree without repository metadata, history commands, or the live client cwd.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a');f:close();return s
end
local function section(text,first,last)
    local a=assert(text:find(first,1,true),'missing production start: '..first)
    local b=assert(text:find(last,a,true),'missing production end: '..last)
    return text:sub(a,b-1)
end
local source=read('bots/FunLib/jmz_func.lua')
local lane=read('bots/mode_laning_generic.lua')
local retreat=read('bots/mode_retreat_generic.lua')
local existing=read('tests/test_side_support_advance.lua')
local stop=assert(existing:find('-- Whole production adapter',1,true))
local fixture=assert(loadstring(existing:sub(1,stop-1)..'\nreturn fixture'))()
local checks,failures=0,{}
local function check(value,message)
    checks=checks+1
    assert(value,message)
end
local function run(name,fn)
    local ok,err=pcall(fn)
    if not ok then failures[#failures+1]=name..': '..tostring(err) end
end
local function constrained()
    return {kind='constrained',allow=true,strictSafe=false,knownUnsafe=false,
        reason='potential-control',current={known=true,damage=0,control=true,cover=false}}
end
local function safe()
    return {kind='continue',allow=true,strictSafe=true,knownUnsafe=false,
        reason='independent-safe',current={known=true,damage=0,control=false,cover=false}}
end
local function installDecision(s,d)
    s.decision=d
    s.j.GetSideSupportAdvanceDecision=function(_,point)
        if not s.j.UsesSideSupportAdvance(s.bot) then return nil end
        if point then
            s.pointQueries=(s.pointQueries or 0)+1
            s.lastPoint=point
            return {kind=s.rejectPoint and 'reject' or 'enter',allow=not s.rejectPoint,
                strictSafe=not s.rejectPoint,knownUnsafe=false,current=d and d.current}
        end
        if s.decision then s.decision.now=s.now end
        return s.decision
    end
end

local retreatConsumer=section(retreat,
    '    local support = J.GetSideSupportAdvanceDecision',
    '    if botHP <= 0.62 and J.IsInLaningPhase(bot)')
local retreatWrapper=section(retreat,'function GetDesire()', 'function GetDesireHelper(')
local nativeHandoff=section(source,'function J.ShouldHandSupportToNativeRetreat(', '-- A selected lane exit')
local function installRetreat(s)
    local env=s.env
    env.bot=s.bot;env.botHP=s.hp or .8;env.nEnemyHeroes=s.enemies;env.nEnemyTowers={}
    env.BOT_MODE_DESIRE_NONE=0;env.BOT_MODE_DESIRE_MODERATE=.5;env.BOT_MODE_DESIRE_ABSOLUTE=1
    env.legacyScore=s.legacy or .95
    s.j.GetSideLaneYieldPoint=function() return s.yieldPoint end
    s.j.GetSideSupportSurvivalPoint=function() return s.fallbackPoint end
    s.j.GetSideLaneReturnPoint=function() return s.returnPoint end
    s.j.IsLaningUnderPressure=function() return s.pressure==true end
    -- This is the actual early-return consumer, followed by the remaining
    -- existing native score. The full outer GetDesire wrapper is also real.
    env.GetDesireHelper=setfenv(assert(loadstring('return function() '..retreatConsumer..' return legacyScore end')),env)()
    setfenv(assert(loadstring(nativeHandoff)),env)()
    setfenv(assert(loadstring(retreatWrapper)),env)()
end

run('constrained cannot cap native survival through shortYield',function()
    local s=fixture();s:sample();s.hp=.55;s.pressure=true;s.yieldPoint=s.vector(-6250,3900)
    installDecision(s,constrained());installRetreat(s)
    check(s.env.GetDesire()==.95,'constrained allow=true must not shortYield-return MODERATE over original native .95')
end)
run('constrained candidate return cannot erase native survival',function()
    local s=fixture();s:sample();s.hp=.8;s.pressure=false;s.returnPoint=s.vector(-6250,3900);s.legacy=.8
    installDecision(s,constrained());installRetreat(s)
    check(s.env.GetDesire()==.8,'a qualified return point must not make current constrained risk an absolute-safe exemption')
end)
run('strict safe and switch off retain the paired old exemptions',function()
    local s=fixture();s:sample();s.hp=.8;s.returnPoint=s.vector(-6250,3900)
    installDecision(s,safe());installRetreat(s)
    check(s.env.GetDesire()==0,'strict-safe normal return keeps its existing exemption')
    s.j.Customize.TestSideSupportAdvance=false;s.decision=constrained()
    check(s.env.GetDesire()==0,'disabled support owner restores old return exemption')
    s.j.Customize.TestSideSupportAdvance=true;s.decision=safe();s.returnPoint=nil
    s.env.botHP=.55;s.pressure=true;s.yieldPoint=s.vector(-6250,3900)
    check(s.env.GetDesire()==.5,'strict-safe checked old short yield retains its original moderate score')
end)
run('real current emergencies survive the semantic change',function()
    local s=fixture();s:sample();s.legacy=.2
    installDecision(s,{kind='exit',allow=false,strictSafe=false,knownUnsafe=true,
        reason='actor-control-cue',current={known=true,damage=0,control=true,directControl=true}})
    installRetreat(s)
    check(s.env.GetDesire()==1,'direct control cue with no checked Lane solution still hands to native ABSOLUTE')
    s.decision.reason='actor-damage-budget';s.decision.current.damage=500
    check(s.env.GetDesire()==1,'real damage budget with no checked Lane solution still gets ABSOLUTE')
    s.env.legacyScore=1.15
    check(s.env.GetDesire()==1.15,'existing higher emergency score remains higher')
    s.env.legacyScore=.8;s.decision={kind='handoff',allow=false,strictSafe=false,knownUnsafe=false,reason='unknown-risk'}
    check(s.env.GetDesire()==.8,'unknown evidence neither manufactures ABSOLUTE nor erases original native score')
end)

local openingBid=section(lane,'\tlocal opening, openingRune = GetOpeningLaneDestination','\tif GetGameMode() == 23 then')
local function installOpening(s)
    local env=s.env
    env.bot=s.bot;env.nInRangeEnemy=s.enemies;env.currentTime=s.now;env.botAssignedLane=1
    env.GetOpeningLaneDestination=function() return s.openingPoint,s.rune end
    return setfenv(assert(loadstring('return function() '..openingBid..' return 7 end')),env)()
end
run('posthorn opening bid checks its original destination',function()
    local s=fixture();s.now=30;s:sample();s.openingPoint=s.vector(-6336,1856);s.rejectPoint=true
    installDecision(s,constrained());local bid=installOpening(s)
    check(bid()==7,'current constrained may not blindly authorize a posthorn opening point')
    check(s.pointQueries and s.pointQueries>0 and s.lastPoint==s.openingPoint,'opening uses real candidate qualification on the same original point')
end)
run('current strict-safe cannot certify a different unsafe opening point',function()
    local s=fixture();s.now=30;s:sample();s.openingPoint=s.vector(-6336,1856);s.rejectPoint=true
    installDecision(s,safe());local bid=installOpening(s)
    check(bid()==7,'safe origin is not a route certificate for the ordinary opening destination')
    s.rejectPoint=false
    check(bid()==.72,'qualified safe posthorn opening keeps its original score')
    s.now=-20;s.env.currentTime=-20;s.rune=1;s.rejectPoint=true
    local before=s.pointQueries or 0
    check(bid()==.93 and (s.pointQueries or 0)==before,'normal prehorn rune selection does not add this posthorn veto')
end)

run('selected opening Think cannot bypass the point rejection',function()
    local s=fixture();s.now=30;s:sample();s.openingPoint=s.vector(-6336,1856);s.rejectPoint=true
    installDecision(s,constrained());local env=s.env
    env.bot=s.bot;env.nInRangeEnemy=s.enemies;env.botAssignedLane=1;env.supportExit=false
    env.supportDecision=s.decision;env.GetOpeningLaneDestination=function() return s.openingPoint end
    env.TraceSideTowerApproach=function() end;env.TraceLaneDecision=function() end
    local moves=0;s.bot.Action_MoveToLocation=function() moves=moves+1 end
    local adapter=section(lane,'local function IssueQualifiedSupportMove(', '-- Returning to the lane')
    env.IssueQualifiedSupportMove=setfenv(assert(loadstring(adapter..'\nreturn IssueQualifiedSupportMove')),env)()
    s.j.IsValid=function(unit) return unit~=nil end
    setfenv(assert(loadstring(section(source,'function J.HasPendingLaningLastHit(', 'function J.HoldLaningAttack('))),env)()
    local pending=section(lane,'local function HasUnreleasedOpeningLaneShot(', 'local function GetOpeningLaneDestination(')
    env.HasUnreleasedOpeningLaneShot=setfenv(assert(loadstring(pending..'\nreturn HasUnreleasedOpeningLaneShot')),env)()
    local opening=section(lane,'\tlocal opening, spot, screenGain = GetOpeningLaneDestination','\tlocal underPressure = J.IsLaningUnderPressure(bot, nInRangeEnemy, enemyTower)')
    local think=setfenv(assert(loadstring('return function() '..opening..' return 7 end')),env)()
    think()
    check(moves==0,'selected Think must not issue an unqualified posthorn opening Move')
end)

run('selected-yield suppression requires a real progressing checked order',function()
    local s=fixture();s:sample();s.j.Customize.TestSelectedSideYield=true;installDecision(s,constrained())
    local env=s.env;env.BOT_MODE_DESIRE_ABSOLUTE=1;env.BOT_MODE_LANING=1;env.BOT_ACTION_TYPE_MOVE_TO=2
    s.bot.IsIllusion=function() return false end;s.bot.mode=1;s.bot.action=2
    local target=s.vector(-6200,4400);s.bot.extrap=s.bot.loc
    s.j.GetSideLaneYieldPoint=function() return s.checkedPoint end
    local keep=section(source,'function J.KeepSelectedSideYield(', '-- Give support a useful job')
    setfenv(assert(loadstring(keep)),env)()
    check(not s.j.KeepSelectedSideYield(s.bot,.95),'allow=true without an actual dispatched ticket cannot suppress native Retreat')
    local ticket={point=target,issuedAt=s.now-.1,expires=s.now+1};s.bot.ohaSideLaneYield=ticket
    local owner=env.require('bots/FunLib/action_owner')
    local api={Action_MoveToLocation=function()end};owner.Install(api)
    api.Action_MoveToLocation(s.bot,target)
    ticket.order=owner.Current(s.bot)
    s.checkedPoint=target
    check(not s.j.KeepSelectedSideYield(s.bot,.95),'an existing but stationary order cannot suppress native Retreat')
    s.bot.extrap=s.j.VectorTowards(s.bot.loc,target,150);s.checkedPoint=nil
    check(not s.j.KeepSelectedSideYield(s.bot,.95),'progress alone does not certify an unsafe old corridor')
    s.decision=safe();s.checkedPoint=target
    check(s.j.KeepSelectedSideYield(s.bot,.95),'strict safe dispatched progress on the same checked point can keep existing Lane exit')
    check(not s.j.KeepSelectedSideYield(s.bot,1.15),'even a progressing Lane exit cannot erase a higher emergency')
    check(ticket.expires==s.now+1,'queries cannot renew the selected exit deadline')
end)

run('constrained is not a known-safe completion receipt',function()
    local s=fixture();s:sample();s.core.loc=s.vector(-6241,3941);s.bot.loc=s.vector(-6237,4202)
    s.control=true;s.harm=0
    local first=s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'current')
    check(first.kind=='constrained' and first.strictSafe==false and first.knownUnsafe~=true,
        'real adapter potential-only current observation must remain constrained')
    s.j.RecordSideSupportAdvance(s.bot,'support-yield',s.bot.loc,s.vector(-6300,3900),'exit')
    local receipt=assert(s.bot.ohaSupportAdvanceReceipt);s.now=receipt.deadline+.1
    local falseSafe=false
    s.j.TraceSideSupportReceipt=function(_,event,_,why)
        if event=='completed' and why=='known-safe-after-deadline' then falseSafe=true end
    end
    local after=s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'current')
    check(after.strictSafe~=true and not falseSafe,'expired potential-control exposure must not be called known-safe because allow=true')
end)

if #failures>0 then error('FAIL constrained production consumers:\n'..table.concat(failures,'\n')) end
print('PASS constrained production consumers ('..checks..' checks)')
