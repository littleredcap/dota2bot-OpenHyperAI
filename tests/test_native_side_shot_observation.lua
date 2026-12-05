-- R250's ordinary core shot crossed Roam without an admitted timing sample.
-- Exercise the actual picker, resource planner, selected executor and receipt.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function section(s,a,b)
    local i=assert(s:find(a,1,true));return s:sub(i,assert(s:find(b,i+#a,true))-1)
end
local source=read('tests/test_native_side_critical_shot.lua')
local first=source:sub(1,assert(source:find('\ndo\n',1,true))-1)
local dispatch=section(source,'local fixture,selectRoam=','for _,side in ipairs')
local realScene,dispatchScene=assert(loadstring(first..'\n'..dispatch..'\nreturn realScene,dispatchScene'))()
local Resource=dofile('bots/FunLib/native_side_resource.lua')
local checks=0
local function check(v,msg)checks=checks+1;assert(v,msg)end

do
    local s=realScene();local b,j,e=s.bot,s.j,s.env
    j.Customize.TraceEngineDispatch=true;j.Customize.TraceLaneShotTiming=true
    s.near.hp=30
    local events={};local prior=e.require
    local timing=setfenv(assert(loadfile('bots/FunLib/lane_shot_timing.lua')),e)()
    e.require=function(path)
        if path=='bots/FunLib/lane_shot_timing' then return timing end
        if path=='bots/FunLib/engine_probe' then return {Emit=function(_,_,kind,_,...)events[#events+1]={kind,...}end} end
        return prior(path)
    end
    local native,targetReason,target=Resource.NativeWork(j,b,s.creeps,s.enemies,nil,false)
    check(not b.ohaSideShotTiming and #events==0,'a native core preview cannot consume an active picker sample')
    local observed,observedReason,observedTarget=Resource.NativeWork(j,b,s.creeps,s.enemies,nil,true)
    local row=b.ohaSideShotTiming and b.ohaSideShotTiming.tracks[s.near]
    check(row and row.readyAt==s.now,'selected native core picker must retain an ordinary creep timing sample')
    check(#s.orders==0,'admitted timing observations never issue an attack or movement')
    check(native==observed and targetReason==observedReason and target==observedTarget,
        'the complete production picker returns the same work and target with or without observation')
    local n=#events
    Resource.NativeWork(j,b,s.creeps,s.enemies,nil,true)
    check(#events==n and row.samples==2,'repeat samples keep cadence without per-frame output')
    j.Customize.TraceLaneShotTiming=false
    Resource.NativeWork(j,b,s.creeps,s.enemies,nil,true)
    check(#events==n and row.samples==2 and #s.orders==0,'disabled trace leaves both diagnostics and policy alone')
end

local function scene(enabled)
    local s=dispatchScene();local j,e=s.env.J,s.env
    j.Customize.TraceEngineDispatch=true;j.Customize.TraceLaneShotTiming=enabled
    local count={poll=0,sample=0,capture=0};s.count=count
    local pick=j.GetLaningLastHitTarget
    j.GetLaningLastHitTarget=function(...)
        local args={...};if args[8]==true then count.sample=count.sample+1 end
        return pick(...)
    end
    local prior=e.require
    e.require=function(path)
        if path=='bots/FunLib/lane_shot_timing' then return {
            Poll=function()count.poll=count.poll+1 end,
            CaptureTiming=function()count.capture=count.capture+1;return 'captured-before-order' end,
            Order=function(_,_,_,_,_,_,_,_,facts)check(facts=='captured-before-order','the original Issue forwards pre-submit timing')end,
        } end
        return prior(path)
    end
    s.creep.GetUnitName=function()return 'npc_dota_creep_badguys_melee'end
    s.creep.GetHealth=function()return 30 end
    s.creep.GetLocation=function()return {x=180,y=0,z=0}end
    local function x(v)return type(v)=='number' and v or v.x end
    e.GetUnitToUnitDistance=function(a,b)return math.abs(x(a:GetLocation())-x(b:GetLocation()))end
    e.GetUnitToLocationDistance=function(a,p)return math.abs(x(a:GetLocation())-x(p))end
    j.IsInRange=function(a,b,r)return e.GetUnitToUnitDistance(a,b)<=r end
    return s
end

for _,enabled in ipairs({false,true})do
    local s=scene(enabled);local b,h=s.bot,s.handoff
    h.Desire(b)
    check(s.count.sample==0 and s.count.poll==0 and #s.commands==0,'bidding stays read-only and does not claim selected samples')
    s.mode=s.env.BOT_MODE_ROAM
    h.Think(b)
    check(#s.commands==1 and b.ohaNativeSideLaneTask.kind=='shot','the same single selected shot executes with either trace setting')
    check((s.count.sample>0)==enabled and (s.count.poll>0)==enabled and (s.count.capture>0)==enabled,
        'only the selected enabled core path observes the actual picker, poll and pre-submit inputs')
    local task=b.ohaNativeSideLaneTask;local deadline=task.expires
    s.now=s.now+.05;h.Think(b)
    check(#s.commands==1 and b.ohaNativeSideLaneTask==task and task.expires==deadline,
        'polling during Roam never renews, retries or interrupts the accepted shot')
end

do
    local e={DotaTime=function()return 180 end,GetScriptDirectory=function()return'bots'end}
    local timing=setfenv(assert(loadfile('bots/FunLib/lane_shot_timing.lua')),setmetatable(e,{__index=_G}))()
    local bot={GetAttackPoint=function()return .56 end,GetAttackSpeed=function()return 120 end,
        GetSecondsPerAttack=function()return 1.42 end,GetAnimCycle=function()return .8 end,
        GetAnimActivity=function()return 1502 end,IsFacingLocation=function()return false end}
    local creep={CanBeSeen=function()return true end,IsAlive=function()return true end,GetLocation=function()return 180 end}
    local facts=timing.CaptureTiming(bot,creep)
    check(facts:find('point=0.56 speed=120 interval=1.42 cycle=0.8 activity=1502 facing45=false',1,true),
        'raw API values remain distinct instead of silently asserting their units or normalized seconds')
    creep.CanBeSeen=function()return false end
    creep.GetLocation=function()error('hidden geometry read')end
    bot.GetAttackPoint=function()error('hidden target must reject before sampling')end
    check(timing.CaptureTiming(bot,creep)==nil,'a hidden target cannot create submission timing evidence')
    creep.CanBeSeen=function()return true end
    creep.GetLocation=function()error('transient target read failure')end
    local unknown=timing.CaptureTiming(bot,creep)
    check(unknown and unknown:find('point=-',1,true),'diagnostic getter failures become unknown and cannot stop the order')
end
print('PASS: '..checks..' selected native core timing checks, ordinary targets and Roam polling without new orders.')
