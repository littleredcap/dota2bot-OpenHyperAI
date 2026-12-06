-- R290 7:33.23: actual wraith -> 7:36.33 accepted fountain reset.
-- Exercise real scope, recovery lifecycle and the full-expert handoff.
local function read(path)local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s end
local source=read('tests/test_unified_side_lane_controller.lua')
local fixture=assert(loadstring(source:sub(1,assert(source:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local n=0
local function check(v,why)n=n+1;assert(v,why)end
for _,modifier in ipairs({'modifier_skeleton_king_reincarnation_scepter_active',
    'modifier_item_helm_of_the_undying_active','modifier_dazzle_nothl_projection_soul_clone'})do
    local s=fixture(true);local b,e,j=s.bot,s.env,s.j
    s.now=450;b.hp=100;s.mp=.2;s:run()
    local state=b.ohaUnifiedSideLane
    check(state.recoveryGoal~=nil,'real selected home work exists before '..modifier)
    s.now=453.233;b.mods[modifier]=true
    local count=#s.orders
    check(not s.controller.InScope(j,b,e),'temporary body hands the complete responsibility back to the original experts')
    check(s:bid(e.BOT_MODE_ROAM)==nil,'unified home/movement bids do not compete with special-body experts')
    check(not state.recoveryGoal and state.recoveryReleased.reason=='temporary-body-expert','accepted reset ends on actual body transformation')
    check(#s.orders==count,'scope observation never cancels a cast or issues a replacement')
    local called=0
    check(s.controller.CombatBid(j,b,function()called=called+1;return .97 end,e)==.97 and called==1,
        'full Lua combat expert is restored, without native nil-callback assumptions')
    b.mode=e.BOT_MODE_ATTACK
    s.controller.CombatThink(j,b,function()called=called+1;j.IssueOwnedAction(b,'temporary-body-counterexample','Action_AttackUnit',s.near,false)end,e)
    check(called==2 and #s.orders==count+1 and s.orders[#s.orders][1]=='attack','old action policy allows the actual successor attack')
    local recovery=e.require('bots/FunLib/side_lane_recovery')
    recovery.Accept(j,e,b,state,{recoveryHome=true,action='move'},j.CurrentActionSubmission(b))
    check(not state.recoveryGoal,'direct acceptance cannot reacquire a fountain goal for the temporary body')
    check(not recovery.LocalContact(j,e,b,'lane-transit'),'temporary body cannot obtain a low-health ordinary return exception')
    b.mods[modifier]=nil;s.now=480;b.hp=1000;s.mp=1;b.mode=e.BOT_MODE_ROAM
    check(s.controller.InScope(j,b,e),'normal respawn re-enters the original lane scope')
    s:bid(e.BOT_MODE_ROAM)
    check(not state.recoveryGoal,'a completed old-life recovery cannot reappear on respawn')
end
for _,modifier in ipairs({'modifier_dazzle_shallow_grave','modifier_oracle_false_promise_timer'})do
    local s=fixture(true);s.bot.mods[modifier]=true;s.bot.hp=100;s.mp=.2;s:run()
    check(s.controller.InScope(s.j,s.bot,s.env) and s.bot.ohaUnifiedSideLane.recoveryGoal~=nil,
        'recoverable protection is not treated as an already lost normal life: '..modifier)
end
print('PASS: '..n..' temporary-body scope, recovery and actual successor checks')
