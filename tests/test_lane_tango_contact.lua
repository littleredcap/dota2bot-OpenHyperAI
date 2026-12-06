-- Explicit observations exercise the production lane decision, item planner,
-- selected executor and shared action boundary; they are not replay tree data.
local function read(path)local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s end
local src=read('tests/test_unified_side_lane_controller.lua')
local fixture=assert(loadstring(src:sub(1,assert(src:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local shared=read('bots/FunLib/jmz_func.lua')
local a=assert(shared:find('function J.IssueRecoveryTreeItem(',1,true))
local z=assert(shared:find('function J.SubmitLaneMove(',a,true))
local issue=shared:sub(a,z-1)
local n=0
local function check(v,why)n=n+1;assert(v,why)end
local function scene()
    local s=fixture(true);local b,j,e=s.bot,s.j,s.env
    s.creeps={};s.alliedCreeps={};s.mp=1;b.hp=750;b.range=150
    b.WasRecentlyDamagedByAnyHero=function()return true end
    local item={GetName=function()return 'item_tango'end,IsNull=function()return false end,
        GetCurrentCharges=function()return 2 end,IsFullyCastable=function()return true end,
        GetCastRange=function()return 165 end}
    b.GetItemInSlot=function(_,slot)if slot==0 then return item end end
    b.GetNearbyTrees=function()return s.trees or {11}end
    e.GetTreeLocation=function(id)return e.Vector(id==12 and 600 or 80,0)end
    b.Action_UseAbilityOnTree=function(_,used,tree)s.orders[#s.orders+1]={'tree',used,tree}end
    setfenv(assert(loadstring(issue)),e)()
    s.item=item
    return s
end

do
    local s=scene();s:run()
    check(s.orders[1] and s.orders[1][1]=='tree','in-range Tango starts during attrition before the low-body approach floor')
    check(s.orders[1][2]==s.item and s.orders[1][3]==11,'the sole selected executor uses the observed ready item and reachable tree')
    check(not s.bot.ohaUnifiedSideLane.recoveryGoal,'ordinary healing does not acquire a fountain trip')
end
do
    local s=scene();s.bot.hp=250;s.mp=.2;s:run()
    check(s.orders[1] and s.orders[1][1]=='tree','recent hero damage alone cannot veto a stationary Tango')
end
do
    local s=scene();s.bot.hp=450;s.trees={12,11};s.bot.WasRecentlyDamagedByAnyHero=function()return false end
    s:run();check(s.orders[1] and s.orders[1][1]=='tree' and s.orders[1][3]==11,
        'an available in-range tree wins before any farther healing approach')
end
for _,why in ipairs({'cast','channel','queue','tp','windup','tango','flask','hidden','not-needed','out-of-range','unready'})do
    local s=scene();local b=s.bot
    if why=='cast'then b.casting=true
    elseif why=='channel'then b.channeling=true
    elseif why=='queue'then s.queued=1;s.queuedKind=6
    elseif why=='tp'then b.mods.modifier_teleporting=true
    elseif why=='windup'then s.creeps={s.near};b.target=s.near;b.attacking=true
    elseif why=='tango'then b.mods.modifier_tango_heal=true
    elseif why=='flask'then b.mods.modifier_flask_healing=true
    elseif why=='hidden'then s.env.IsLocationVisible=function()return false end
    elseif why=='not-needed'then b.hp=950
    elseif why=='out-of-range'then s.trees={12}
    else s.item.IsFullyCastable=function()return false end end
    s:run()
    local trees=0;for _,order in ipairs(s.orders)do if order[1]=='tree' then trees=trees+1 end end
    check(trees==0,'healing respects '..why)
    if why=='out-of-range'then
        for _,order in ipairs(s.orders)do check(order[1]~='move','healthy attrition cannot start an implicit distant-tree chase')end
    end
end
do
    local s=scene();local b=s.bot
    b.hp=450;s.mp=.2;s:bid()
    local state=b.ohaUnifiedSideLane
    state.recoveryGoal={actor=b,lane=s.lane,startedAt=s.now-2}
    s.now=s.now+.2;s:run()
    check(s.orders[1] and s.orders[1][1]=='tree','an accepted reset may use a tree already in cast range')
    check(state.recoveryGoal~=nil,'using Tango does not complete or release an accepted HP/MP reset')
end

do
    -- The ordinary item callback shares the production stationary policy;
    -- it cannot silently walk to the farther tree when the controller would
    -- require a separate qualified movement leg.
    local s=scene();local e=s.env;e.bot=s.bot;e.X={ConsiderItemDesire={}}
    e.BOT_ACTION_DESIRE_HIGH=.8
    local source=read('bots/ability_item_usage_generic.lua')
    local first=assert(source:find('X.ConsiderItemDesire["item_tango_single"] =',1,true))
    local last=assert(source:find('X.ConsiderItemDesire["item_tome_of_knowledge"]',first,true))
    setfenv(assert(loadstring(source:sub(first,last-1))),e)()
    local desire,tree,kind=e.X.ConsiderItemDesire.item_tango_single(s.item)
    check(desire==.8 and tree==11 and kind=='tree','ordinary item callback uses the same in-range recovery admission')
    s.trees={12}
    check(e.X.ConsiderItemDesire.item_tango_single(s.item)==0,'ordinary item callback cannot create an unqualified tree walk')
end

print('PASS: lane Tango contact ('..n..' checks).')
