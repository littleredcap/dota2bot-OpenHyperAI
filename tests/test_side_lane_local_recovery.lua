-- R287: Tango did not restore the missing mana, yet released the accepted
-- reset. Both native Lane and paired Lua Attack then became free successors.
local function read(p)local f=assert(io.open(p,'rb'));local v=f:read('*a'):gsub('\r\n','\n');f:close();return v end
local src=read('tests/test_unified_side_lane_controller.lua')
local fixture=assert(loadstring(src:sub(1,assert(src:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local n=0
local function check(v,msg)n=n+1;assert(v,msg)end
local function scene()
    local s=fixture(true);s.bot.range=150;s.bot.hp=450;s.mp=.5;s.regen=12
    s.near.loc=s.env.Vector(300,0);s.near.hp=550
    s.bot.GetHealthRegen=function()return s.regen end
    s.bot.GetCurrentMovementSpeed=function()return 300 end
    return s
end
local function combat(s)
    local called=0
    local bid=s.controller.CombatBid(s.j,s.bot,function()called=called+1;return .99 end,s.env)
    return bid,called
end
local function realContact(s)
    local shared=read('bots/FunLib/jmz_func.lua')
    local a=assert(shared:find('function J.GetLaningCreepPosition(',1,true))
    local z=assert(shared:find('    local cfg=J.Customize',a,true))
    setfenv(assert(loadstring(shared:sub(a,z-1)..'\nreturn nil\nend')),s.env)()
end

do
    local s=scene();s.bot.hp=250;s.mp=.2;s:run()
    local goal=s.bot.ohaUnifiedSideLane.recoveryGoal
    check(goal~=nil,'an actual critical home move acquires recovery')
    s.now=181;s.bot.hp=430;s.bot.mods.modifier_tango_heal=true;s:bid(3)
    check(s.bot.ohaUnifiedSideLane.recoveryGoal==goal,
        'R287: an HP healing modifier cannot complete the accepted HP/MP reset')
    local d=s.bot.ohaUnifiedSideLane.decision
    check(d.kind=='recovery'and d.proposal.recoveryHome and d.point and d.point.x<0,
        'accepted recovery continues a freshly qualified home leg while Tango is active')
    local bid,called=combat(s)
    check(bid==0 and called==0 and s:bid(1)==0,'neither full Attack nor raw Lane can reclaim unfinished recovery')
    s.now=182;s.bot.hp=810;s.mp=.71;s:bid(1)
    check(s.bot.ohaUnifiedSideLane.recoveryGoal==nil,'actual completed body still releases the accepted reset')
end
do
    local s=scene();s.bot.mods.modifier_tango_heal=true;s.bot.mode=1;s.bot.action=2
    check(s:bid(3)>.74 and s:bid(1)==0,'a recoverable low body has a concrete selected successor rather than raw Lane')
    check(#s.orders==0,'consideration cannot stop a native order or acquire a home task')
    local bid,called=combat(s);check(bid==0 and called==0,'low-body recovery also excludes the paired full Attack fallback')
    s.bot.mode=3;s:run()
    check(#s.orders==1 and s.orders[1][1]=='clear','the actual recovery executor stops the old native movement')
    check(s.bot.ohaUnifiedSideLane.recoveryGoal==nil,'safe local healing does not create a fountain trip')
    s.bot.action=1;s.now=181;s:run()
    check(#s.orders==1,'fresh safe local recovery does not repeatedly clear an idle hero')
    s.bot.mods.modifier_tango_heal=nil;s.bot.hp=530;s.now=182;s.creeps={}
    bid,called=combat(s);check(bid==.99 and called==1,'actual local recovery restores the healthy complete ordinary successor')
end
for _,core in ipairs({true,false})do
    local s=scene();s.core=core;s.bot.range=400;s.bot.hp=450
    s.near.loc=s.env.Vector(100,0);s.near.hp=71;s.bot.mods.modifier_tango_heal=true
    s:run()
    check(#s.orders==1 and s.orders[1][1]=='attack'and s.orders[1][2]==s.near,
        'safe actual in-place lethal resource remains available to '..(core and 'core'or 'support'))
    check(s.bot.ohaUnifiedSideLane.recoveryGoal==nil,'collecting an available local creep does not invent recovery ownership')
end
do
    local s=scene();s.near.loc=s.env.Vector(100,0);s.near.hp=140
    s.j.GetTotalAttackWillRealDamage=function(_,seconds)return seconds>.5 and 80 or 40 end
    s:run();check(s.bot.ohaUnifiedSideLane.decision.action=='wait'
        and s.bot.ohaUnifiedSideLane.decision.proposal.resourceWindow,
        'the real qualified short resource reservation remains ahead of local recovery')
end
for _,why in ipairs({'windup','cast','queue','tp'})do
    local s=scene();s.bot.hp=250;s.mp=.2;s.bot.mods.modifier_tango_heal=true
    if why=='windup'then s.bot.target=s.near;s.bot.attacking=true;s.near.loc=s.env.Vector(100,0);s.near.hp=71
    elseif why=='cast'then s.bot.casting=true
    elseif why=='queue'then s.queued=1;s.queuedKind=6
    else s.bot.mods.modifier_teleporting=true end
    s:run();check(#s.orders==0 and s.bot.ohaUnifiedSideLane.decision.kind=='protect',
        'recovery cannot interrupt an existing real '..why)
end
for _,why in ipairs({'damage','control','unknown-control','unseen','effects','unknown-regen'})do
    local s=scene();s.bot.mods.modifier_tango_heal=true
    if why=='damage'then s.harm=150
    elseif why=='control'then s.control=true
    elseif why=='unknown-control'then s.j.GetVisibleThreatAt=function()return 0,nil end
    elseif why=='unseen'then s.recentIDs={99}
    elseif why=='effects'then s.effects='unknown'
    else s.regen=0/0 end
    s:run();local d=s.bot.ohaUnifiedSideLane.decision
    check(not(d.action=='wait'and d.proposal.recoveryLocal),
        'an unknown/unsafe recovery position is not certified as a local hold: '..why)
    local bid,called=combat(s);check(bid==0 and called==0,'unsafe/unknown recovery never opens an ordinary Attack gap: '..why)
end
do
    local s=scene();s.bot.mods.modifier_flask_healing=true;s.bot.hp=700;s.bot.range=150
    s.creeps={};s.bot.mode=1;s.bot.action=2;s:bid(3)
    check(s:bid(1)==0 and combat(s)==0,'a valuable fragile heal above the ordinary approach floor still has a real local owner')
    s.bot.mode=3;s:run();check(s.orders[1][1]=='clear','selected fragile recovery stops the old ordinary move')
    s.bot.mods.modifier_flask_healing=nil;s.now=181
    check(combat(s)==.99,'ending a heal above the normal floor cannot leave an indefinite local hold')
end
do
    local s=scene();s.bot.action=2;s.j.IssueOwnedAction=function()return nil end;s:run()
    check(#s.orders==0 and s.bot.ohaUnifiedSideLane.phase=='local-recovery-stop-not-submitted',
        'a failed actual stop is exposed, never recorded as a completed hold')
end
do
    local s=scene();s:bid(3);s.bot.mode=2
    local invoked=false;s.controller.CombatThink(s.j,s.bot,function()invoked=true end,s.env)
    check(not invoked,'an engine-selected stale Attack callback cannot bypass the new body successor')
    s.env.require('bots/FunLib/action_owner').Install(s.bot)
    s.j.IssueOwnedAction(s.bot,'combat','Action_MoveToLocation',s.env.Vector(500,0))
    check(#s.orders==0,'a rejected raw ordinary callback cannot turn local recovery into a new forward receipt')
end
do
    local s=scene();s.harm=100;s.exitPoint=s.env.Vector(-200,0)
    s.j.GetVisibleThreatAt=function(_,_,at)return at.x> -1 and 100 or 0,false end
    -- The route includes the origin and keeps the original full damage gate.
    s:run();local d=s.bot.ohaUnifiedSideLane.decision
    check(d.action=='move'and d.point.x<0 and not d.proposal.recoveryHome,
        'a qualified short retreat retains local recovery instead of inventing a complete reset')
end
for _,regen in ipairs({0,.1})do
    local s=scene();s.regen=regen;s.creeps={};s:bid(3)
    check(s.bot.ohaUnifiedSideLane.recoveryGoal==nil,'a slow local recovery proposal cannot acquire ownership before selection')
    s:run();check(s.bot.ohaUnifiedSideLane.recoveryGoal~=nil,
        'no actual or much slower local recovery selects a real home alternative instead of unlimited waiting')
end
do
    local s=scene();s.regen=0;s.near.loc=s.env.Vector(100,0);s.near.hp=71;s:run()
    check(s.orders[1][1]=='attack'and not s.bot.ohaUnifiedSideLane.recoveryGoal,
        'a proposed slow-regeneration trip cannot steal an immediately available qualified local last hit')
end
do
    local s=scene();s:bid(3);s.harm=900;s.now=180.01;s:run()
    check(s.bot.ohaUnifiedSideLane.decision.kind=='survival','fresh selected danger cannot borrow the earlier recovery hold')
end
do
    local s=scene();realContact(s);s.bot.mods.modifier_tango_heal=true;s:run()
    local state=s.bot.ohaUnifiedSideLane
    check(s.orders[1][1]=='move'and s.orders[1][2].x>0 and state.decision.kind=='receive',
        'a low body can still actually approach a visible wave along a zero-damage/control route')
    check(state.snapshot.contactDecision.evaluated.localRecoveryContact==true,
        'low-body transit has an explicit full-path qualifier certificate, not a disabled health threshold')
    s.bot.loc=state.resourceLeg.point;s.near.hp=71;s.now=181;s:run()
    check(s.orders[2][1]=='attack'and s.orders[2][2]==s.near,
        'actual low-body safe arrival hands back the same creep to the original last-hit executor')
    check(not state.recoveryGoal,'safe low-body work cannot silently acquire a fountain trip')
end
for _,why in ipairs({'forward-damage','forward-control','unknown','hidden','critical','held-reset','fragile-contact'})do
    local s=scene();realContact(s);s.bot.mods.modifier_tango_heal=true
    if why=='forward-damage'then s.j.GetVisibleThreatAt=function(_,_,at)return at.x>50 and 10 or 0,false end
    elseif why=='forward-control'then s.j.GetVisibleThreatAt=function(_,_,at)return 0,at.x>50 end
    elseif why=='unknown'then s.effects='unknown'
    elseif why=='hidden'then s.near.hidden=true;s.near.GetLocation=function()error('hidden creep')end
    elseif why=='critical'then s.bot.hp=250;s.mp=.2
    elseif why=='held-reset'then
        s.bot.hp=250;s.mp=.2;s.bot.mods.modifier_tango_heal=nil;s:run()
        s.bot.hp=450;s.mp=.5;s.bot.mods.modifier_tango_heal=true;s.now=181;s.orders={}
    else s.bot.hp=700;s.bot.mods.modifier_flask_healing=true
        s.j.GetVisibleThreatAt=function(_,_,at)return at.x>50 and 10 or 0,false end end
    s:run();local d=s.bot.ohaUnifiedSideLane.decision
    check(not(d.kind=='receive'and d.point and d.point.x>0),
        'low-body local transit cannot bypass its exact complete-path condition: '..why)
end
for _,why in ipairs({'off','mid','scope','macro'})do
    local s=scene();s.creeps={}
    if why=='off'then s.j.Customize.UnifiedSideLaneController=false
    elseif why=='mid'then s.lane=s.env.LANE_MID
    elseif why=='scope'then s.now=901
    else s.accepted={id='accepted-defense'} end
    local bid,called=combat(s);check(bid==.99 and called==1,'full ordinary delegation remains complete for '..why)
end
print('PASS local recovery ownership '..n..' checks')
