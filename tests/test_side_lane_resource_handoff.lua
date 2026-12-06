-- Same real resource producer/controller, replay-like successive positions.
-- Check actual selected consumers and the real generic Attack registration.
local function read(p)local f=assert(io.open(p,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s end
local src=read('tests/test_unified_side_lane_controller.lua')
local fixture=assert(loadstring(src:sub(1,assert(src:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local n=0
local function check(v,msg)n=n+1;assert(v,msg)end

if not arg[1] or arg[1]=='attack' then
    local s=fixture(true);local e,j,b=s.env,s.j,s.bot
    local old=e.require
    e.require=function(path)
        if path=='bots/FunLib/utils'then return j.Utils end
        if path=='bots/FunLib/jmz_func'then return j end
        if path=='bots/FunLib/custom_loader'then return j.Customize end
        return old(path)
    end
    e.GetDesire=nil;e.Think=nil
    e.dofile=function()return {GetDesire=function()return .8 end,Think=function()end}end
    setfenv(assert(loadfile('bots/mode_attack_generic.lua')),e)()
    check(type(e.GetDesire)=='function','pilot Attack has a concrete Lua desire successor')
    check(type(e.Think)=='function','pilot Attack has its paired Lua executor')
    check(#s.orders==0,'callback registration cannot submit lane actions')
    check(s:bid(3)==.84,'qualified ordinary resource work retains its own independent bid')
    s.accepted={id='macro-selected'};s.now=182
    check(s:bid(3)==nil,'actual macro handoff remains delegated')
    j.Customize.UnifiedSideLaneController=false;s.now=183
    check(s:bid(3)==nil,'feature off leaves original mode behavior alone')

end

if not arg[1] or arg[1]=='approach' then
    local s=fixture(true);s.bot.range=150;s.near.hp=550;s.near.loc=s.env.Vector(300,0)
    s.setupPoint=s.env.Vector(140,0);s:run()
    local receipt=s.j.CurrentActionSubmission(s.bot)
    s.now=180.3;s.bot.loc=s.env.Vector(30,0);s.setupPoint=s.env.Vector(170,0);s:run()
    check(#s.orders==1 and s.j.CurrentActionSubmission(s.bot)==receipt,
        'fresh contact geometry cannot slide an accepted progressing endpoint')
    check(s.bot.ohaUnifiedSideLane.resourceLeg.point.x==140,'continuation retains original qualified contact point')
    s.now=180.5;s.bot.loc=s.env.Vector(139,0);s.near.loc=s.env.Vector(200,0);s.near.hp=71;s:run()
    check(#s.orders==2 and s.orders[2][1]=='attack' and s.orders[2][2]==s.near,
        'arrival hands directly to a freshly qualified last hit')
    check(s.bot.ohaUnifiedSideLane.resourceLeg==nil,'actual attack ends the old contact leg')
end

if not arg[1] or arg[1]=='reservation' then
    local s=fixture(true);s.bot.range=150;s.near.loc=s.env.Vector(100,0);s.near.hp=140;s.incoming=40
    s.j.GetTotalAttackWillRealDamage=function(_,seconds)return seconds>.5 and 80 or 40 end
    s:bid(3)
    check(s.bot.ohaUnifiedSideLane.resourceWait==nil,'reservation preview cannot acquire a wait')
    check(s.bot.ohaUnifiedSideLane.decision.kind=='lastHit' and s.bot.ohaUnifiedSideLane.decision.action=='wait',
        'a real near-future in-range shot remains under the resource owner')
    s:run();local deadline=s.bot.ohaUnifiedSideLane.resourceWait.deadline
    s.now=180.1;s:run()
    check(s.bot.ohaUnifiedSideLane.resourceWait.deadline==deadline,'waiting cannot renew its forecast horizon')
    local other=s.unit('next-creep',100,0);other.creep=true;other.hp=140;other.name='npc_dota_creep_badguys_melee'
    other.GetHealthRegen=function()return 0 end;other.GetIncomingTrackingProjectiles=function()return {} end
    s.now=180.2;s.creeps={other};s:run()
    check(s.bot.ohaUnifiedSideLane.resourceWait.deadline==deadline,
        'switching simultaneous forecast targets cannot renew a continuous waiting episode')
    s.creeps={s.near}
    s.now=deadline+.01;s:bid(3)
    check(s.bot.ohaUnifiedSideLane.decision.action~='wait','expired forecast cannot keep owning the mode')
    s.now=s.now+.1;s.near.hp=65;s.incoming=0;s:run()
    check(s.orders[#s.orders][1]=='attack','new actual lethal opportunity succeeds an expired reservation')
end

if not arg[1] or arg[1]=='boundaries' then
    -- Register the real file against feature-off, mid and fountain contexts.
    local function register(s)
        local e,j=s.env,s.j;local old=e.require
        e.require=function(path)
            if path=='bots/FunLib/utils'then return j.Utils end
            if path=='bots/FunLib/jmz_func'then return j end
            if path=='bots/FunLib/custom_loader'then return j.Customize end
            return old(path)
        end
        e.GetDesire=nil;e.Think=nil;setfenv(assert(loadfile('bots/mode_attack_generic.lua')),e)()
        return e.GetDesire
    end
    local s=fixture(true);s.j.Customize.UnifiedSideLaneController=false
    check(register(s)==nil,'default-off registration leaves the original native callback absent')
    s=fixture(true);s.bot.ohaEngineMid=true
    check(register(s)==nil,'mid keeps the native callback absent')
    s=fixture(true);s.bot.IsInvulnerable=function()return true end;s.bot.mods.modifier_fountain_invulnerability=true
    s.env.dofile=function()return {GetDesire=function()return .8 end,Think=function()end}end
    check(type(register(s))=='function','fountain pilot installs both callbacks before invulnerability ends')
    s=fixture(true);s.bot.mode=2;s.bot.target=s.unit('native-hero',100,0);s.bot.attacking=true
    local old=s.j.GetAttackProDelayTime
    s.j.GetAttackProDelayTime=function(b,t,only)if only then return .2,.2,0 end;return old(b,t)end
    check(s:bid(2)==.90 and s:bid(3)==0,'native hero windup retains actual Attack before a resource handoff')
    s.now=180.3;s.j.GetAttackProDelayTime=function(b,t,only)if only then return 0,0,0 end;return old(b,t)end
    check(s:bid(2)==0 and s:bid(3)==.84,'a released native swing cannot keep reserving the next hero attack')

    s=fixture(true);s.bot.range=150;s.near.hp=550;s.near.loc=s.env.Vector(300,0);s.setupPoint=s.env.Vector(140,0)
    s:bid(3);check(s.bot.ohaUnifiedSideLane.resourceLeg==nil,'a contact preview does not acquire a leg')
    s:run();local deadline=s.bot.ohaUnifiedSideLane.resourceLeg.deadline
    s.now=180.3;s.bot.loc=s.env.Vector(30,0);s.setupPoint=s.env.Vector(180,0);s:run()
    check(s.bot.ohaUnifiedSideLane.resourceLeg.deadline==deadline,'progressing contact retains its original total horizon')
    s.now=deadline+.01;s:bid(3)
    check(s.bot.ohaUnifiedSideLane.decision.kind=='nativeLane','expired contact must hand off rather than silently reacquire itself')
    s.bot.mode=1;s:bid(1)
    check(s.bot.ohaUnifiedSideLane.resourceLeg==nil,'actual native Lane selection releases expired contact ownership')

    for _,kind in ipairs({'hidden','risk','cast','new-receipt'})do
        s=fixture(true);s.bot.range=150;s.near.hp=550;s.near.loc=s.env.Vector(300,0);s.setupPoint=s.env.Vector(140,0);s:run()
        local before=#s.orders;s.now=180.3;s.bot.loc=s.env.Vector(30,0)
        if kind=='hidden'then s.near.hidden=true;s.near.GetLocation=function()error('hidden contact point')end
        elseif kind=='risk'then s.harm=900
        elseif kind=='cast'then s.bot.casting=true
        else
            s.controller.RunExpert(s.j,s.bot,function()s.j.IssueOwnedAction(s.bot,'item','Action_ClearActions',false)end,s.env,'item')
            s.setupPoint=nil
        end
        s:bid(3)
        check(s.bot.ohaUnifiedSideLane.decision.reason~='continue-qualified-resource-contact',
            'accepted contact rechecks '..kind)
        if kind~='new-receipt'then check(#s.orders==before,'fresh '..kind..' observation itself issues no action')end
    end
    for _,kind in ipairs({'hidden','risk','unknown-forecast','cast','queue','out-of-range','unknown-effects','unknown-current-attack'})do
        s=fixture(true);s.bot.range=150;s.near.loc=s.env.Vector(100,0);s.near.hp=140
        s.j.GetTotalAttackWillRealDamage=function(_,seconds)return seconds>.5 and 80 or 40 end
        if kind=='hidden'then s.near.hidden=true;s.near.GetHealth=function()error('hidden wait health')end
        elseif kind=='risk'then s.harm=900
        elseif kind=='unknown-forecast'then s.j.GetTotalAttackWillRealDamage=function()return 0/0 end
        elseif kind=='cast'then s.bot.casting=true
        elseif kind=='queue'then s.queued=1;s.queuedKind=6
        elseif kind=='out-of-range'then s.near.loc=s.env.Vector(800,0)
        elseif kind=='unknown-effects'then s.j.Customize.TestSideLaneOngoingEffects=true;s.effects='hostile'
        else s.bot.attacking=true;s.bot.target=nil end
        s:bid(3)
        check(s.bot.ohaUnifiedSideLane.decision.action~='wait','forecast wait cannot bypass '..kind)
        check(#s.orders==0,'rejected '..kind..' wait preview does not clear or move')
    end
end

print('side lane resource handoff: '..n..' checks passed')
