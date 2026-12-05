-- Real owner and picker. Queue, timing and risk are explicit test boundaries.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local prior=read('tests/test_native_side_last_hit_claim.lua')
local setup=assert(loadstring(prior:sub(1,assert(prior:find('\ndo\n',1,true))-1)..'\nreturn setup'))()
local checks=0
local function check(v,why)checks=checks+1;assert(v,why)end
local function scene()
    local s=setup();s.coreMode=1
    s.j.Customize.TraceEngineDispatch=true;s.j.Customize.TraceLaneShotTiming=true
    local e=s.env
    local probe=setfenv(assert(loadfile('bots/FunLib/lane_shot_timing.lua')),e)()
    local requireBefore=e.require
    e.require=function(path)
        if path=='bots/FunLib/lane_shot_timing' then return probe end
        return requireBefore(path)
    end
    s.probe=probe
    s.pick=function(actual,occupied)
        return s.j.GetLaningLastHitTarget(s.bot,s.creeps,nil,s.bot.damage,{},nil,occupied,actual)
    end
    return s
end
local function held(s)
    local rows={}
    for _,r in ipairs(s.logs or {})do if r.event=='side-shot-claim-held' then rows[#rows+1]=r end end
    return rows
end

do
    local s=scene();local evidence={}
    check(s.j.CanSupportTakeLaneLastHit(s.bot,s.near)==false,'normal core priority still blocks the support')
    check(s.j.CanSupportTakeLaneLastHit(s.bot,s.near,evidence)==false,'observing the original decision does not release the creep')
    check(evidence.core==s.owner and evidence.reason=='native-lane-owned',
        'the original reservation exposes its actual owner and admission reason')
    check(evidence.damage==100 and evidence.health==30 and evidence.impact==.35,
        'copy the original damage, forecast and impact rather than reconstructing another claim')
    check(#s.orders==0 and not s.logs,'a requested evidence table alone never logs, submits or cancels')
end
do
    local s=scene()
    check(not s.pick(false) and #held(s)==0,'bid previews do not emit a selected callback sample')
    check(not s.pick(true) and #held(s)==1,'the real selected picker logs its already-held core claim')
    local text=held(s)[1].detail
    check(text:find('reason=native-lane-owned',1,true) and text:find('forecast=30',1,true)
        and text:find('impact=0.35',1,true) and text:find('coreTarget=none',1,true),
        'sample includes actual projected inputs and a separate current core target')
    check(text:find('supportImpact=0.35',1,true) and text:find('supportForecast=30',1,true)
        and text:find('supportDamage=80',1,true),'the same selected picker forecasts its blocked support without changing the selected target')
    check(text:find('scope=selected-support-picker-sample-not-safety-permission',1,true),
        'the receipt is explicitly a sample, not all opportunities or safety permission')
    check(not s.pick(true) and #held(s)==1 and #s.orders==0,'repeated selected queries keep the old decision without duplicate samples or actions')
    s.now=s.now+.71;s.pick(true)
    check(#held(s)==2,'a later actual sample can be linked through the same resource window')
end
for _,kind in ipairs({'off','preview','occupied','core','hidden','after-ten','before-horn'})do
    local s=scene()
    if kind=='off' then s.j.Customize.TraceLaneShotTiming=false
    elseif kind=='core' then s.core=true
    elseif kind=='hidden' then s.near.hidden=true
    elseif kind=='after-ten' then s.now=600
    elseif kind=='before-horn' then s.now=-1 end
    s.pick(kind~='preview',kind=='occupied' and .3 or nil)
    check(#held(s)==0 and #s.orders==0,'no false selected side support claim sample: '..kind)
end
do
    local s=scene();s.coreMode=7
    check(s.pick(true)==s.near and #held(s)==0 and #s.orders==0,
        'a released reservation keeps the same actual support target without a held-claim sample')
end
do
    local s=scene();s.owner.GetActiveMode=function()error('released projectile must not need a core mode')end
    s.near.GetIncomingTrackingProjectiles=function()return {{is_attack=true,caster=s.owner,location=s.near:GetLocation()}}end
    local evidence={}
    check(not s.j.CanSupportTakeLaneLastHit(s.bot,s.near,evidence)
        and evidence.reason=='released-projectile','real lethal projectiles retain their early owner path and evidence')
    local ok=pcall(s.probe.ObserveClaim,s.j.Customize,s.bot,s.near,evidence)
    check(ok and #held(s)==1 and held(s)[1].detail:find('coreMode=-',1,true),
        'a failed public getter is unknown in evidence, not a policy failure')
    check(#s.orders==0,'observation never reissues the projectile or submits a support attack')
end
do
    local s=scene();s.probe.ObserveClaim=function()error('injected diagnostic error')end
    check(not s.pick(true) and #s.orders==0,'a diagnostic exception cannot change actual target selection or dispatch')
end
do
    local s=scene();local evidence={}
    check(not s.j.CanSupportTakeLaneLastHit(s.bot,s.near,evidence),'capture the original accepted claim first')
    s.owner.GetAttackTarget=function()error('injected allied getter failure')end
    s.probe.ObserveClaim(s.j.Customize,s.bot,s.near,evidence)
    check(#held(s)==1 and held(s)[1].detail:find('coreTarget=unknown',1,true),
        'an unreadable target must not masquerade as the core having no target')
    check(#s.orders==0,'unknown allied target remains read-only evidence')
end
do
    local s=scene();local evidence={}
    s.j.CanSupportTakeLaneLastHit(s.bot,s.near,evidence)
    s.probe.ObserveClaim(s.j.Customize,s.bot,s.near,evidence,function()error('projection unavailable')end)
    check(#held(s)==1 and held(s)[1].detail:find('supportForecast=-',1,true),
        'a failed counterfactual remains unknown without erasing the actual original reservation')
    s.now=s.now+1;s.near.hidden=true
    s.probe.ObserveClaim(s.j.Customize,s.bot,s.near,evidence,function()error('must never project a hidden target')end)
    check(#held(s)==1 and #s.orders==0,'hidden targets are excluded before counterfactual projection')
end
print('PASS: '..checks..' core reservation evidence checks')
