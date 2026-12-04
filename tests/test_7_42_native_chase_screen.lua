local file=assert(io.open('bots/FunLib/jmz_func.lua','rb'))
local src=file:read('*a');file:close()
local start=assert(src:find('function J.ObserveNativeRangedChaseScreen(',1,true))
local stop=assert(src:find('function J.IsSiegeSummon(',start,true))
local function v(x,y) return {x=x,y=y,z=0} end
local function d(a,b) return ((a.x-b.x)^2+(a.y-b.y)^2)^0.5 end
local origin,forward,hold=v(-6120,-1324),v(-6238,-1150),v(-6341,-1519)
local r={from=origin,ahead=forward,target=v(-6195,108)}
local hostile={GetPlayerID=function()return 9 end,GetLocation=function()return v(-6179,166) end}
local target={CanBeSeen=function()return not r.hidden end,GetTeam=function()return 3 end,
    GetLocation=function()return r.target end,GetPlayerID=function()return 7 end}
local ally,cmds,reports={},{},{}
local bot={GetActiveMode=function()return r.mode or 2 end,GetAttackRange=function()return 550 end,IsAlive=function()return true end,
    GetUnitName=function()return 'npc_dota_hero_sniper' end,GetAttackTarget=function()return not r.noTarget and target or nil end,
    GetTarget=function()return target end,GetTeam=function()return 2 end,GetLocation=function()return r.from end,
    GetExtrapolatedLocation=function()return r.ahead end,GetHealth=function()return 1229 end,GetCurrentMovementSpeed=function()return 325 end,
    IsRooted=function()return r.rooted end,IsHexed=function()return false end,IsInvisible=function()return r.concealed end,
    HasModifier=function(_,name)return r.tp and name=='modifier_teleporting' end,GetNearbyTowers=function()return {} end,
    GetCurrentActionType=function()return r.action or 2 end,SetTarget=function()end,
    Action_MoveToLocation=function(_,point)cmds[#cmds+1]=point end}
local J={Customize={TestNativeRangedChaseScreen=true},Utils={BuggyHeroesDueToValveTooLazy={}},
    IsCore=function()return not r.support end,CanNotUseAction=function(_,_,ignoreQueue)return r.queued and not ignoreQueue or r.casting end,
    IsAttacking=function()return r.windup end,IsValidHero=function(h)return h==target end,IsSuspiciousIllusion=function()return false end,
    GetLocationToLocationDistance=d,GetEnemiesNearLoc=function()return r.one and {target} or {target,hostile} end,
    GetAlliesNearLoc=function()return {bot,ally} end,GetLastSeenEnemiesNearLoc=function()return r.untracked and {8} or {} end,
    VectorTowards=function(a,b,n)
        local l=d(a,b);if l==0 then return a end
        return v(a.x+(b.x-a.x)*n/l,a.y+(b.y-a.y)*n/l)
    end,
    GetVisibleThreatAt=function(_,_,p)
        if p==r.from then return r.currentDamage or 90,r.currentControl or false,1 end
        return r.forwardDamage or 485,not r.noControl,2
    end}
local env={J=J,BOT_MODE_ATTACK=2,BOT_MODE_ROAM=16,BOT_ACTION_TYPE_MOVE_TO=2,
    IsLocationVisible=function()return not r.fogStep end,IsLocationPassable=function()return not r.impassable end,
    CanProvideFightContact=function()return true end,HasFightContact=function()return r.peel end,
    IsLocalFightStep=function()return not r.unsafeRear end,GetUnitToLocationDistance=function(u,p)return d(u:GetLocation(),p)end,
    GetUnitToUnitDistance=function(u,b)return d(u:GetLocation(),b:GetLocation())end,
    TraceNativeChase=function(_,event,...)reports[#reports+1]={event,...}end,
    FindFightApproachHoldPoint=function(who,foe,strict)
        assert(who==bot and foe==target and strict);return not r.unsafeRear and hold or nil
    end}
dofile('tests/helpers/action_owner.lua')(env,J)
setfenv(assert(loadstring(src:sub(start,stop-1))),setmetatable(env,{__index=_G}))()
local function reset()
    bot.ohaNativeChaseScreenNextAt=nil;bot.ohaNativeChaseLease=nil
    r.mode=2;r.from=origin;r.action=2;cmds={};reports={}
end
local function arm()
    assert(J.ObserveNativeRangedChaseScreen(bot,1106.47) and #cmds==0,'R148 geometry arms without writing Attack movement')
end
arm()
assert(not J.ExecuteNativeChaseScreen(bot,1106.56) and #cmds==0,'engine Attack still owns movement')
r.mode=16
assert(J.GetNativeChaseScreenLease(bot,1106.60))
assert(J.ExecuteNativeChaseScreen(bot,1106.60) and #cmds==1 and cmds[1]==hold)
assert(J.ExecuteNativeChaseScreen(bot,1106.70) and #cmds==1,'one dispatch per lease')
r.from=v(-6333,-1509)
assert(not J.ExecuteNativeChaseScreen(bot,1107.10) and reports[#reports][2]=='reached')
reset();arm()
assert(not J.GetNativeChaseScreenLease(bot,1107) and #cmds==0 and reports[#reports][2]=='not-owned')
reset();arm();r.mode=16;assert(J.ExecuteNativeChaseScreen(bot,1106.6));r.action=4
assert(not J.ExecuteNativeChaseScreen(bot,1106.9) and reports[#reports][2]=='action-replaced')
reset();arm();r.mode=16;assert(J.ExecuteNativeChaseScreen(bot,1106.6))
assert(not J.ExecuteNativeChaseScreen(bot,1107.15) and reports[#reports][2]=='no-progress')
reset();arm();r.mode=16;r.untracked=true
assert(not J.ExecuteNativeChaseScreen(bot,1106.61) and #cmds==0 and reports[#reports][2]=='untracked-contact')
r.untracked=false;reset();arm();r.mode=16;r.queued=true
assert(not J.ExecuteNativeChaseScreen(bot,1106.61) and #cmds==0 and reports[#reports][2]=='protected')
r.queued=false
local function reject(field,value)
    reset()
    local old=r[field];r[field]=value
    assert(not J.ObserveNativeRangedChaseScreen(bot,1106.47) and #cmds==0, field)
    r[field]=old
end
reject('hidden',true);reject('fogStep',true);reject('impassable',true);reject('one',true);reject('windup',true)
reject('casting',true);reject('tp',true);reject('queued',true);reject('rooted',true);reject('concealed',true)
reject('peel',true);reject('unsafeRear',true);reject('support',true);reject('noControl',true)
reject('mode',1);reject('ahead',v(-6060,-1350));reject('target',v(-6120,-1000));reject('forwardDamage',150)
r.currentControl=true;reject('currentDamage',435);r.currentControl=false
-- A ranged native attacker already in reach never enters the forward-chase
-- branch. The shared formation planner must still be able to offer its step
-- to the same Roam owner; observation itself must remain read-only.
do
    reset();r.target=v(-6120,-1000)
    J.GetTeamfightSpreadPoint=function(who,foe,enemies,friends)
        assert(who==bot and foe==target and #enemies==2 and #friends==2)
        return not r.noSpread and hold or nil
    end
    local threat=J.GetVisibleThreatAt
    J.GetVisibleThreatAt=function(_,_,point)
        if point==r.from then return 490,true,2 end
        return r.spreadWorse and 600 or 450,true,2
    end
    assert(J.ObserveNativeRangedChaseScreen(bot,1106.47) and #cmds==0,
        'a native ranged attacker in contact must offer the existing safe spread without requiring a forward chase')
    assert(bot.ohaNativeChaseLease.kind=='spread')
    local f=assert(io.open('bots/mode_roam_generic.lua','rb'));local roam=f:read('*a');f:close()
    local a=assert(roam:find('\tif J.GetDefenseTeleportDuty and J.GetDefenseTeleportDuty(bot)',1,true))
    local b=assert(roam:find('\twatcherEvaluated = true',a,true))
    env.BOT_MODE_DESIRE_NONE=0;env.bot=bot;env.DotaTime=function()return 1106.60 end
    local bid=setfenv(assert(loadstring('return function() '..roam:sub(a,b-1)..' return 0 end')),setmetatable(env,{__index=_G}))()
    assert(bid()==0.98,'the actual Roam bid consumes the native formation offer')
    J.GetDefenseTeleportDuty=function()return r.defense end;r.defense=true
    assert(bid()==0,'the actual Roam bid preserves committed defense TP priority')
    r.defense=false;J.GetDefenseTeleportDuty=nil
    assert(not J.ExecuteNativeChaseScreen(bot,1106.55) and #cmds==0,
        'a native formation offer cannot write movement while Attack still owns it')
    r.mode=16
    assert(J.ExecuteNativeChaseScreen(bot,1106.6) and #cmds==1 and cmds[1]==hold)
    assert(J.ExecuteNativeChaseScreen(bot,1106.7) and #cmds==1,
        'native formation uses the original single-dispatch owner')
    r.from=v(-6333,-1509)
    assert(not J.ExecuteNativeChaseScreen(bot,1107.1) and reports[#reports][2]=='reached')
    reset();r.noSpread=true
    assert(not J.ObserveNativeRangedChaseScreen(bot,1106.47),'no formation opportunity keeps the in-range native attack')
    r.noSpread=false;reset()
    assert(J.ObserveNativeRangedChaseScreen(bot,1106.47))
    r.noSpread=true;r.mode=16
    assert(not J.ExecuteNativeChaseScreen(bot,1106.6) and #cmds==0,
        'a withdrawn formation opportunity cannot submit after the mode handoff')
    r.noSpread=false;reset()
    assert(J.ObserveNativeRangedChaseScreen(bot,1106.47))
    r.spreadWorse=true;r.mode=16
    assert(not J.ExecuteNativeChaseScreen(bot,1106.6) and #cmds==0,
        'a changed damage budget must be checked again before the first native formation order')
    reset()
    assert(not J.ObserveNativeRangedChaseScreen(bot,1106.47),'a formation cannot add predicted damage')
    r.spreadWorse=false
    reset();r.windup=true
    assert(not J.ObserveNativeRangedChaseScreen(bot,1106.47),'native formation preserves a real windup')
    r.windup=false
    reset();r.queued=true
    assert(not J.ObserveNativeRangedChaseScreen(bot,1106.47),'native formation preserves queued work')
    r.queued=false
    J.GetTeamfightSpreadPoint=nil;J.GetVisibleThreatAt=threat;r.target=v(-6195,108)
end
reset();bot.ohaOuterTowerHoldUntil=1110
assert(not J.ObserveNativeRangedChaseScreen(bot,1106.47),'keep active tower assignment')
bot.ohaOuterTowerHoldUntil=nil
J.Customize.TestNativeRangedChaseScreen=false
assert(not J.ObserveNativeRangedChaseScreen(bot,1106.47),'default remains off')
print('PASS: native chase and in-contact formation use Roam ownership, fresh dispatch gates and single submitted movement')
