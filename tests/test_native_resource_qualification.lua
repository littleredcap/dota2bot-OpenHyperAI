-- The actual core picker defers near resources to a route consumer. Exercise
-- that consumer with the existing complete adapter, not a permissive stub.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function section(s,a,z)
    local i=assert(s:find(a,1,true));return s:sub(i,assert(s:find(z,i+#a,true))-1)
end
local source=read('tests/test_native_side_critical_shot.lua')
local head=source:sub(1,assert(source:find('\ndo\n',1,true))-1)
local a=assert(source:find('local function nativeAwayScene()',1,true))
local z=assert(source:find('\ndo\n',a,true))
local nativeScene=assert(loadstring(head..'\n'..source:sub(a,z-1)..'\nreturn nativeAwayScene'))()
local legacy=section(read('bots/FunLib/jmz_func.lua'),'local function GetLaningLastHitStep(',
    '-- The laner is already at a standing side T1.')
local Resource=dofile('bots/FunLib/native_side_resource.lua')
local count=0
local function check(ok,why)count=count+1;assert(ok,why)end
local function scene()
    local s=nativeScene();local b,j,e=s.bot,s.j,s.env
    s.enemies={};s.recentIDs={};s.harm=0;s.recentHero=true
    s.near.loc=e.Vector(395,0);s.near.hp=30
    b.GetExtrapolatedLocation=function()return e.Vector(-60,0)end
    s.allied[1].loc=e.Vector(310,0);s.allied[2].loc=e.Vector(350,0)
    setfenv(assert(loadstring(legacy)),e)()
    local oldStep=j.GetLaningResourceStep;s.legacyQueries=0
    j.GetLaningResourceStep=function(...)
        s.legacyQueries=s.legacyQueries+1;return oldStep(...)
    end
    local picker=j.GetLaningLastHitTarget;local depth=0
    s.pickerCalls=0
    j.GetLaningLastHitTarget=function(...)
        depth=depth+1;check(depth==1,'the full approach model cannot recurse into its resource picker')
        s.pickerCalls=s.pickerCalls+1
        local a,b,c,d,e=picker(...);depth=depth-1;return a,b,c,d,e
    end
    return s
end
local function plan(s,current,audit)
    return Resource.Plan(s.j,s.engine,s.bot,s.lane,s.enemies,nil,current,audit)
end
do
    local s=scene()
    local old,why=s.j.GetLaningResourceStep(s.bot,s.near,nil,{})
    check(old==nil and why=='hero-not-ready','the actual legacy step rejects a recent harmless hit before calculating risk')
    local audit={};local work=plan(s,nil,audit)
    check(work and work.kind=='stage' and work.target==s.near and work.purpose=='native-away-last-hit',
        'a deferred native resource must use the complete risk model instead of a blanket recent-hit veto: '..tostring(audit.lastHitStep))
    check(work.urgentResource==true and s.pickerCalls==1 and #s.orders==0 and s.legacyQueries==1
        and audit.lastHitStepModel=='complete',
        'one real picker produces a read-only urgent offer without querying the old step again')
    local point=work.point;work.lane=s.lane;work.expires=s.now+2
    s.bot.mode=s.engine.BOT_MODE_ROAM;s.bot.loc=s.env.Vector(50,0);s.now=s.now+.1
    s.j.GetLaningResourceStep=function()error('migrated work must not fall back to the old heuristic')end
    s.j.GetLaneCreepApproach=function()error('continuation must not generate a replacement point')end
    local held=plan(s,work)
    check(held and held.point==point and held.target==s.near and #s.orders==0,
        'continuation requalifies the exact original point through the same complete model')
end
for _,kind in ipairs({'danger','control','unknown-risk','unseen-path','blocked-path','low-health',
    'hidden-target','unknown-effects','queue','windup','missing-point','stale-decision','different-target','pressure-rear','not-contact'}) do
    local s=scene();local j,b=s.j,s.bot
    if kind=='danger' then s.harm=600
    elseif kind=='control' then s.control=true;s.cue='windup';s.enemies={s.enemy}
    elseif kind=='unknown-risk' then s.heroMissing=true
    elseif kind=='unseen-path' then s.unknownAt=function()return true end
    elseif kind=='blocked-path' then s.blockedAt=function()return true end
    elseif kind=='low-health' then b.hp=300
    elseif kind=='hidden-target' then s.near.hidden=true
    elseif kind=='unknown-effects' then b.mods.modifier_warlock_fatal_bonds=true
    elseif kind=='queue' then s.queued=1
    elseif kind=='windup' then b.attacking=true;b.target=s.near
    else
        local original=j.GetLaneCreepApproach
        j.GetLaneCreepApproach=function(...)
            local p,d=original(...);check(p and d.allow,'the altered-observation test starts from actual full-model permission')
            if kind=='missing-point' then return nil,d end
            if kind=='stale-decision' then d.clock=s.now-1 end
            if kind=='different-target' then d.target=s.other end
            if kind=='pressure-rear' then d.evaluated.pressureRear=true end
            if kind=='not-contact' then p=b:GetLocation();d.point=p end
            return p,d
        end
    end
    local work=plan(s)
    check(not work,'the complete native resource contract refuses '..kind)
    check(s.legacyQueries==0,'a full-model refusal cannot fall back to the legacy route for '..kind)
    check(#s.orders==0 and not b.ohaNativeSideLaneTask,'a rejected bid cannot dispatch '..kind)
end
do
    local s=scene();s.j.Customize.TestSideLaneCreepApproach=false
    check(not plan(s) and s.legacyQueries==1,'turning the existing model switch off pairs acquisition with the original legacy qualifier')
end
for _,range in ipairs({150,600}) do
    local s=scene();s.bot.range=range;s.bot.action=1
    s.near.loc=s.env.Vector(range==150 and 395 or 900,0)
    local work=plan(s)
    check(work and work.purpose=='last-hit' and work.target==s.near and s.legacyQueries==0,
        'the same complete resource qualification serves idle melee and ranged native cores')
    check(#s.orders==0,'idle resource qualification is still a bid, not an order')
end
print('PASS native resource complete qualification '..count..' checks')
