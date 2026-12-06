-- R285: an observed stationary channel held protection while pressure grew.
-- Exercise actual snapshot -> pure arbitration -> selected executor/policy.
local function read(p)local f=assert(io.open(p,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s end
local src=read('tests/test_unified_side_lane_controller.lua')
local fixture=assert(loadstring(src:sub(1,assert(src:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local n=0
local function check(v,msg)n=n+1;assert(v,msg)end
local function scenario()
    local s=fixture();local b,j,e=s.bot,s.j,s.env
    s.creeps={};s.channel=true;s.abilityName='warlock_upheaval';s.harm=900
    s.active={IsNull=function()return false end,GetName=function()return s.abilityName end}
    b.IsChanneling=function()return s.channel end
    b.IsUsingAbility=function()return s.channel end
    b.IsCastingAbility=function()return s.castPhase==true end
    b.GetCurrentActiveAbility=function()if not s.unknownAbility then return s.active end end
    b.IsStunned=function()return s.stunned==true end;b.IsRooted=function()return s.rooted==true end
    b.IsNightmared=function()return s.nightmare==true end
    local has=b.HasModifier;b.HasModifier=function(self,name)
        if name=='modifier_teleporting'then return s.teleport==true end
        return has(self,name)
    end
    j.CanNotUseAction=function()return s.channel or s.stunned end
    local foe=s.unit('visible-enemy',400,0);s.enemies={foe}
    foe.GetPlayerID=function()return 7 end
    j.GetVisibleThreatAt=function(_,_,point)
        return point.x< -40 and (s.routeHarm or 0)or s.harm,s.routeControl==true
    end
    j.GetLastSeenEnemiesNearLoc=function()return s.unseen and {8}or {}end
    j.GetCreepAttackProjectileWillRealDamage=function()return s.projectile or 0 end
    e.GetHeightLevel=function(point)return s.cliff and point.x< -40 and 2 or 1 end
    e.IsLocationVisible=function()return not s.routeFog end
    e.IsLocationPassable=function()return not s.impassable end
    local clear=b.Action_ClearActions
    b.Action_ClearActions=function(self,stop)
        check(stop==true,'interrupt requires stop, not queue-only preparation')
        if s.clearFailure then error('clear-api-failed')end
        clear(self,stop);s.channel=false
    end
    e.require('bots/FunLib/action_owner').Install(b)
    return s
end

do
    local s=scenario();check(s:bid(3)>0,'a real dangerous channel can offer a selected safe escape')
    check(#s.orders==0,'channel planning cannot clear or move')
    local d=s.bot.ohaUnifiedSideLane.decision
    check(d.kind=='survival'and d.proposal.interruptChannel==s.active,'fresh channel identity is carried to the one survival owner')
    local called=false;s.controller.RunExpert(s.j,s.bot,function()called=true end,s.env,'hero-ability')
    check(not called,'unselected hero/item expert cannot cancel or replace the still-current channel')
    s:run();check(#s.orders==2 and s.orders[1][1]=='clear','selected consumer clears then submits exactly one move')
    check(s.orders[2][1]=='move'and s.orders[2][2].x<0,'actual route moves away from the visible threat')
end

for _,boundary in ipairs({'healthy','teleport','castPhase','stunned','rooted','nightmare','queue',
    'unknownAbility','travel','unsafe','unseen','hidden','unknownRisk','hazardNoRoute',
    'routeFog','impassable','cliff','routeControl','effects','projectile'})do
    local s=scenario();local b=s.bot
    if boundary=='healthy'then s.harm=50
    elseif boundary=='queue'then s.queued=1
    elseif boundary=='travel'then s.abilityName='furion_teleportation'
    elseif boundary=='unsafe'then s.routeHarm=900
    elseif boundary=='hidden'then s.enemies[1].hidden=true;s.enemies[1].GetLocation=function()error('hidden point')end
    elseif boundary=='unknownRisk'then s.harm=0/0
    elseif boundary=='hazardNoRoute'then s.areaExit=s.env.Vector(-340,0);s.routeHarm=900
    elseif boundary=='effects'then s.effects='unknown'
    elseif boundary=='projectile'then s.projectile=250
    else s[boundary]=true end
    s:run();check(#s.orders==0,'current channel retains protection at '..boundary)
end

do
    local s=scenario();s:bid(3);s.harm=0;s.now=s.now+.01
    s:run();check(#s.orders==0,'fresh selected recheck discards a stale lethal bid once pressure disappears')
    s=scenario();s:bid(3);s.teleport=true;s.now=s.now+.01
    s:run();check(#s.orders==0,'a TP beginning after the bid is protected at the real selected consumer')
    s=scenario();s:bid(3);s.clearFailure=true
    local ok=pcall(s.run,s);check(not ok and #s.orders==0,'failed real Clear cannot issue the following escape move')
    check(not s.bot.ohaUnifiedSideLane.dispatching,'throwing cancellation cannot leak action permission')
end
print('PASS current-channel survival ownership '..n..' checks')
