local file=assert(io.open('bots/FunLib/jmz_func.lua','rb'))
local src=file:read('*a');file:close()
local start=assert(src:find('function J.RunNativeRangedChaseScreen(',1,true))
local stop=assert(src:find('function J.IsSiegeSummon(',start,true))
local function vec(x,y) return {x=x,y=y,z=0} end
local function dist(a,b) return ((a.x-b.x)^2+(a.y-b.y)^2)^0.5 end
local r={from=vec(-618,-497), ahead=vec(-375,-310), target=vec(348,173)}
local target={CanBeSeen=function()return not r.hidden end,GetTeam=function()return 3 end,
    GetLocation=function()return r.target end,GetPlayerID=function()return 6 end}
local bot={GetActiveMode=function()return r.mode or 2 end, GetAttackRange=function()return 550 end,
    GetUnitName=function()return 'npc_dota_hero_sniper' end,GetAttackTarget=function()return not r.noTarget and target or nil end,
    GetTarget=function()return nil end,GetTeam=function()return 2 end,GetLocation=function()return r.from end,
    GetExtrapolatedLocation=function()return r.ahead end,GetHealth=function()return 1100 end,
    IsRooted=function()return r.rooted end,IsHexed=function()return false end,IsInvisible=function()return r.concealed end,
    HasModifier=function(_,name)return r.tp and name=='modifier_teleporting' end}
local hostileControl, ally = {}, {}
local cmds={}
local J={Customize={TestNativeRangedChaseScreen=true},Utils={BuggyHeroesDueToValveTooLazy={}},
    IsCore=function()return not r.support end, CanNotUseAction=function()return r.queued or r.casting end,
    IsAttacking=function()return r.windup end,IsValidHero=function(h)return h==target end,
    IsSuspiciousIllusion=function()return false end, GetLocationToLocationDistance=dist,
    GetEnemiesNearLoc=function()return r.one and {target} or {target,hostileControl} end,
    GetAlliesNearLoc=function()return {bot,ally} end,
    GetVisibleThreatAt=function(_,_,p)
        if p==r.from then return r.currentDamage or 205,r.currentControl or false,1 end
        return r.forwardDamage or 585,not r.noControl,2
    end}
local env={J=J,BOT_MODE_ATTACK=2,IsLocationVisible=function()return not r.fogStep end,
    IsLocationPassable=function()return not r.impassable end,CanProvideFightContact=function()return true end,
    HasFightContact=function()return r.peel end,
    RunFightApproachHold=function(who,foe,requireStep)
        assert(who==bot and foe==target and requireStep, 'reuse spacing, not retreat or queue clear')
        if r.unsafeRear then return false end
        cmds[#cmds+1]='short-step'; return true
    end}
setfenv(assert(loadstring(src:sub(start,stop-1))),setmetatable(env,{__index=_G}))()
assert(J.RunNativeRangedChaseScreen(bot,1042.67) and #cmds==1,'visible approach shape from R145 can use a safe short step')
assert(not J.RunNativeRangedChaseScreen(bot,1043.0),'one order during dispatch cooldown')
local function reject(field,value)
    bot.ohaNativeChaseScreenNextAt=nil
    local old=r[field];r[field]=value
    assert(not J.RunNativeRangedChaseScreen(bot,1045) and #cmds==1, field)
    r[field]=old
end
reject('hidden',true); reject('fogStep',true); reject('impassable',true)
reject('one',true); reject('windup',true); reject('casting',true)
reject('tp',true); reject('queued',true); reject('rooted',true); reject('concealed',true)
reject('peel',true); reject('unsafeRear',true); reject('support',true); reject('noControl',true)
reject('mode',1); reject('noTarget',true); reject('ahead',vec(-700,-570)); reject('target',vec(-350,-343))
reject('forwardDamage',150)
r.currentControl=true
reject('currentDamage',535)
r.currentControl=false
bot.ohaOuterTowerHoldUntil=1050
assert(not J.RunNativeRangedChaseScreen(bot,1045),'never take over a live tower assignment')
bot.ohaOuterTowerHoldUntil=nil
J.Customize.TestNativeRangedChaseScreen=false
assert(not J.RunNativeRangedChaseScreen(bot,1045),'default remains off')
print('PASS: native chase screen sees real forward motion and reachable control and protects safe output, fog, and existing work')
