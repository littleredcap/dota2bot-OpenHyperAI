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
reset();bot.ohaOuterTowerHoldUntil=1110
assert(not J.ObserveNativeRangedChaseScreen(bot,1106.47),'keep active tower assignment')
bot.ohaOuterTowerHoldUntil=nil
J.Customize.TestNativeRangedChaseScreen=false
assert(not J.ObserveNativeRangedChaseScreen(bot,1106.47),'default remains off')
print('PASS: native chase R148 geometry requires Roam ownership and confirms arrival or cancellation without repeated overrides')
