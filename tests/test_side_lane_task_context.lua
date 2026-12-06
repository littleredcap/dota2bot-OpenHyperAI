-- Execute production semantics and recovery lifecycle over the same controller
-- fixture. No source-presence assertion substitutes for an actual consumer.
local function read(path)local f=assert(io.open(path,'rb'));local v=f:read('*a'):gsub('\r\n','\n');f:close();return v end
local src=read('tests/test_unified_side_lane_controller.lua')
local fixture=assert(loadstring(src:sub(1,assert(src:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local shared=read('bots/FunLib/jmz_func.lua')
local n=0
local function check(v,why)n=n+1;assert(v,why)end
local function semantics(s)
    local e=s.env
    e.BOT_MODE_NONE=0;e.BOT_MODE_GANK=10;e.BOT_MODE_DEFEND_ALLY=14;e.BOT_MODE_EVASIVE_MANEUVERS=15
    e.BOT_MODE_DESIRE_MODERATE=.5;e.BOT_MODE_DESIRE_ABSOLUTE=1
    s.bot.GetActiveModeDesire=function()return .84 end
    s.j.GetTowerDefenseTarget=function()return s.defendTarget end
    local function load(first,last)
        local a=shared:find(first,1,true)
        if a then setfenv(assert(loadstring(shared:sub(a,assert(shared:find(last,a+#first,true))-1))),e)()end
    end
    load('function J.GetTaskMode(','function J.IsRetreating(')
    load('function J.IsRetreating(','function J.GetAbility(')
    load('function J.IsGoingOnSomeone(','local function IsEnemyTerrorbladeNear(')
    load('function J.IsLaning(','function J.IsDoingRoshan(')
end

if not arg[1] or arg[1]=='context' then
    local s=fixture(true);semantics(s);s:run()
    check(not s.j.IsGoingOnSomeone(s.bot) and s.j.IsLaning(s.bot),
        'ordinary resource execution in Roam is laning, not hero pursuit')
    local orders,clock=#s.orders,s.bot.ohaUnifiedSideLane.snapshot.clock
    s.defendTarget={};s.bot._defend={}
    check(not s.j.IsGoingOnSomeone(s.bot),'stale defense target cannot turn current resources into combat')
    check(#s.orders==orders and s.bot.ohaUnifiedSideLane.snapshot.clock==clock,'context reads never advance or submit work')
    s.creeps={};s.bot.hp=200;s.mp=.2;s.now=181;s:run()
    check(s.j.IsRetreating(s.bot) and not s.j.IsGoingOnSomeone(s.bot) and not s.j.IsLaning(s.bot),
        'accepted home recovery is retreat semantics even through Roam')
    s.bot.mode=s.env.BOT_MODE_ATTACK
    check(s.j.GetTaskMode(s.bot)==s.env.BOT_MODE_ATTACK and s.j.IsGoingOnSomeone(s.bot),
        'actual native combat keeps its original semantics')
    s.bot.mode=3;s.j.Customize.UnifiedSideLaneController=false
    check(s.j.GetTaskMode(s.bot)==3 and s.j.IsGoingOnSomeone(s.bot),'feature off keeps original raw Roam semantics')
    s.j.Customize.UnifiedSideLaneController=true;s.bot.ohaEngineMid=true
    check(s.j.GetTaskMode(s.bot)==3,'mid is not projected through side-lane tasks')
    s.bot.ohaEngineMid=nil
    local ally=setmetatable({GetActiveMode=function()return 3 end},{__index=function()error('private allied task getter')end})
    check(s.j.GetTaskMode(ally)==3,'teammate mode reads cannot inspect its private controller state')
end

if not arg[1] or arg[1]=='native' then
    local s=fixture(true);s.creeps={};s.bot.hp=200;s.mp=.2;s:run()
    s.now=180.3;s.bot.hp=500;s.mp=.4;s.env.IsLocationVisible=function()return false end
    s.bot.mode=4;s.bot.action=2;s:bid(4)
    s.now=180.6;s.env.IsLocationVisible=function()return true end;s.bot.mode=3
    s:bid(3)
    check(s.bot.ohaUnifiedSideLane.decision.kind=='recovery',
        'native Retreat handoff cannot forget an accepted incomplete body reset')
    local start=s.bot.ohaUnifiedSideLane.recoveryGoal.startedAt
    s:run();s.now=181;s:run()
    check(s.bot.ohaUnifiedSideLane.recoveryGoal.startedAt==start,'navigation legs never renew the reset goal start')
    s.now=182;s.bot.hp=810;s.mp=.71;s:bid(1)
    check(s.bot.ohaUnifiedSideLane.recoveryGoal==nil and s.bot.ohaUnifiedSideLane.decision.kind~='recovery',
        'completed body releases the goal despite an old home work item')
end

if not arg[1] or arg[1]=='survival' then
    local s=fixture(true);s.creeps={};s.bot.hp=200;s.mp=.2;s:run()
    s.now=180.3;s.bot.hp=500;s.mp=.4;s.harm=900;s.exitPoint=s.env.Vector(-120,0);s:run()
    s.now=180.6;s.harm=0;s.exitPoint=nil;s:bid(3)
    check(s.bot.ohaUnifiedSideLane.decision.kind=='recovery',
        'an accepted short survival step cannot discard the independent home goal')
end

if not arg[1] or arg[1]=='lifecycle' then
    local s=fixture(true);s.creeps={};s.bot.hp=200;s.mp=.2;s:bid(3)
    check(s.bot.ohaUnifiedSideLane.recoveryGoal==nil,'a home proposal alone never acquires recovery ownership')
    s.env.IsLocationVisible=function()return false end;s.now=181;s:bid(4)
    check(s.bot.ohaUnifiedSideLane.recoveryGoal==nil,'an unselected native Retreat proposal is not acceptance')
    s.bot.mode=4;s:bid(4)
    check(s.bot.ohaUnifiedSideLane.recoveryGoal~=nil,'actual native home selection acquires the same recovery goal')
    s.now=182;s.j.GetMP=function()return nil end;s:bid(4)
    check(s.bot.ohaUnifiedSideLane.recoveryGoal~=nil,'unknown mana cannot declare body reset complete')
    s.j.GetMP=function()return .4 end;s.bot.mods.modifier_tango_heal=true;s.now=183;s:bid(1)
    check(s.bot.ohaUnifiedSideLane.recoveryGoal~=nil,'a local healing modifier cannot complete the accepted HP/MP goal')
    s.bot.mods.modifier_tango_heal=nil;s.env.IsLocationVisible=function()return true end
    s.bot.hp=200;s.bot.mode=3;s.now=184;s:run()
    check(s.bot.ohaUnifiedSideLane.recoveryGoal~=nil,'subsequent recovery retains the unfinished goal after local healing ends')
    s.accepted={id='actual-defense'};s.bot.hp=500;s.now=185;s:bid(3)
    check(s.bot.ohaUnifiedSideLane.recoveryGoal==nil,'an accepted macro takeover explicitly releases recovery')
end

if not arg[1] or arg[1]=='consumers' then
    local s=fixture(true);semantics(s);s.bot.hp=700;s:run()
    local item=read('bots/ability_item_usage_generic.lua')
    local a=assert(item:find("X.ConsiderItemDesire['item_soul_ring'] = function(item)",1,true))
    local z=assert(item:find('-- 7.33 New Items',a,true))
    local e=s.env;e.X={ConsiderItemDesire={}};e.bot=s.bot;e.BOT_ACTION_DESIRE_HIGH=.8;e.BOT_ACTION_DESIRE_NONE=0
    s.bot.GetMana=function()return 100 end;s.bot.GetMaxMana=function()return 500 end
    s.bot.OriginalGetHealth=s.bot.GetHealth;s.bot.OriginalGetMaxHealth=s.bot.GetMaxHealth
    setfenv(assert(loadstring(item:sub(a,z-1))),e)()
    check(e.X.ConsiderItemDesire.item_soul_ring({})==.8,
        'actual item consumer recognizes resource Roam as laning')
    s.now=181;s.bot.hp=200;s.mp=.2;s.creeps={};s:run()
    check(e.X.ConsiderItemDesire.item_soul_ring({})==0,'actual item consumer does not spend recovery health as laning health')
    local r=fixture(true);r.creeps={};r.bot.hp=200;r.mp=.2;r.j.IssueOwnedAction=function()return nil end;r:run()
    check(r.bot.ohaUnifiedSideLane.recoveryGoal==nil,'rejected Lua movement cannot acquire home ownership')
    local d=fixture(true);d.creeps={};d.bot.hp=200;d:run();d.bot.IsAlive=function()return false end;d.now=181;d:bid(3)
    check(d.bot.ohaUnifiedSideLane.recoveryGoal==nil,'death releases the accepted reset lifecycle')
    local p=fixture(true);p.creeps={};p.bot.hp=200;p:run();p.now=901;p:bid(3)
    check(p.bot.ohaUnifiedSideLane.recoveryGoal==nil,'leaving the pilot phase explicitly releases its goal')
end

print('side lane task context and recovery lifecycle: '..n..' checks passed')
