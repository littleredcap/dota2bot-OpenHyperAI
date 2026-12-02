-- Actual production qualifiers and consumers, with public self-effect inputs.
-- These are counterexamples, not reconstructed unrecorded R185 API values.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a');f:close();return s
end
local function section(s,first,last)
    local a=assert(s:find(first,1,true),first);local b=assert(s:find(last,a,true),last)
    return s:sub(a,b-1)
end
local source=read('bots/FunLib/jmz_func.lua')
local old=read('tests/test_side_support_advance.lua')
local stop=assert(old:find('-- Whole production adapter',1,true))
local supportFixture=assert(loadstring(old:sub(1,stop-1)..'\nreturn fixture'))()
local creepTests=read('tests/test_lane_creep_approach.lua')
stop=assert(creepTests:find("run('actual old visible-plus-LastSeen",1,true))
local creepFixture=assert(loadstring(creepTests:sub(1,stop-1)..'\nreturn fixture'))()
local getter=section(source,'function J.GetLaneOngoingEffectCoverage(', 'local function SupportAbilityCanAffect(')
local rejoin=section(source,'function J.GetSideLaneRejoinAfterYield(', 'function J.GetVisibleLaneClash(')
local advance=section(source,'function J.CanAdvanceSideLaneStep(', '-- A veto of the default straight approach')
local mode=read('bots/mode_laning_generic.lua')
local executor=section(mode,'local function LaneCreepApproachEnabled(', 'local function TryBlockedSideLaneReplan(')
local checks=0
local function check(value,why) checks=checks+1;assert(value,why) end
local bonds='modifier_warlock_fatal_bonds'
local word='modifier_warlock_shadow_word'
local effectModule=assert(loadfile('bots/FunLib/lane_effect_coverage.lua'))()
local function installEffects(s)
    s.effects={};s.sourceCalls=0
    s.j.Customize.TestSideLaneOngoingEffects=true
    s.env.GetScriptDirectory=function() return 'bots' end
    local originalRequire=s.env.require or require
    s.env.require=function(path)
        if path=='bots/FunLib/lane_effect_coverage' then return effectModule end
        return originalRequire(path)
    end
    function s.bot:HasModifier(name)
        for _,effect in ipairs(s.effects) do if effect.name==name then return true end end
        return false
    end
    function s.bot:NumModifiers() return #s.effects end
    function s.bot:GetModifierName(index) return assert(s.effects[index+1]).name end
    function s.bot:GetModifierRemainingDuration(index) return s.effects[index+1].remaining or 8 end
    function s.bot:GetModifierSourceAbility(index)
        s.sourceCalls=s.sourceCalls+1
        local effect=s.effects[index+1]
        if not effect.team then return nil end
        return {IsNull=function() return false end,GetCaster=function()
            return setmetatable({IsNull=function() return false end,GetTeam=function() return effect.team end},
                {__index=function(_,key) error('forbidden source caster state '..key) end})
        end}
    end
    function s.bot:WasRecentlyDamagedByAnyHero() return s.recentDamage==true end
    setfenv(assert(loadstring(getter)),s.env)()
end
local function support()
    local s=supportFixture();s:sample();s.harm=50;s.control=false;installEffects(s);return s
end
local function decide(s,p)
    return s.j.GetSideSupportAdvanceDecision(s.bot,p,s.enemies,nil,p and 'side-pressure-step' or 'lane-think-current')
end

do
    local s=support();s.effects={{name=bonds}}
    local d=decide(s)
    check(d.allow and d.constrained and d.strictSafe==false and d.knownUnsafe==false,
        'R185-shaped low instantaneous damage with active Bonds is constrained, never strict safe or a new emergency')
    check(d.effectsCoverage==d.current.effectsCoverage and not d.effectsKnown,
        'current and result keep the same actual public effect observation')
    check(s.bot.ohaSupportAdvanceReceipt==nil,'a current unknown query creates no exit receipt')
    local p=s.vector(s.bot.loc.x+40,s.bot.loc.y+40)
    d=decide(s,p)
    check(not d.allow and not d.knownUnsafe,'optional new contact cannot borrow constrained current allow=true')
    local memo=s.bot.ohaSupportAdvanceLastQualification
    for _,sample in ipairs(memo.path) do
        check(sample.effectsCoverage==d.effectsCoverage,'all path samples use this one fresh self observation')
    end
    s.harm=300;s.now=s.now+.01;d=decide(s)
    check(d.kind=='exit' and d.knownUnsafe and d.reason=='actor-damage-budget',
        'unquantified Bonds cannot erase an already proven 24-percent danger')
    s.harm=0;s.cue='windup';d=decide(s)
    check(d.kind=='exit' and d.knownUnsafe and d.reason=='actor-control-cue',
        'visible direct cue still wins before effect coverage unknown')
    s.cue=nil;s.bot.channel=true;d=decide(s)
    check(d.kind=='protected','an active necessary channel is not interrupted by self-effect qualification')
end

do
    local s=support();s.effects={{name=word,team=2}};s.recentDamage=true
    local d=decide(s)
    check(d.strictSafe and d.effectsKnown and d.effectsCoverage.kind=='friendly-only',
        'confirmed friendly Word plus another recent hero hit is not reclassified as hostile Word')
    local calls=s.calls
    s.effects[1].team=3;d=decide(s)
    check(d.constrained and not d.strictSafe and d.effectsCoverage.kind=='hostile-unquantified',
        'same-clock changed modifier ownership cannot reuse the previous friendly safety certificate')
    check(s.calls==calls,'effect ownership refresh does not recompute unchanged visible damage')
    s.effects[1].team=nil;d=decide(s)
    check(d.constrained and not d.strictSafe and not d.knownUnsafe,'missing public source is neither friendly nor proved lethal')
    s.effects={};d=decide(s)
    check(d.strictSafe and d.effectsKnown and d.effectsCoverage.kind=='none','same-clock disappearance restores only the ordinary original qualifier')
    s.effects={{name=bonds}};s.j.Customize.TestSideLaneOngoingEffects=false;d=decide(s)
    check(d.strictSafe and d.effectsCoverage==nil,'switch off restores the paired d297374 safety behavior')
end

do
    local s=support();s.effects={{name=bonds}};local events={}
    s.j.TraceSideSupportReceipt=function(_,event,receipt,reason) events[#events+1]={event,receipt,reason} end
    local order={kind='exit',source='fixture-exit',point={x=s.bot.loc.x,y=s.bot.loc.y},
        issuedAt=s.now-.1,deadline=s.now+2}
    s.bot.ohaSupportAdvanceReceipt=order
    local d=decide(s)
    check(d.constrained and not d.strictSafe,'arrival does not turn current unquantified effects into strict safety')
    check(s.bot.ohaSupportAdvanceReceipt==nil and order.deadline==s.now+2,
        'arriving releases the exact original receipt without renewing its fixed deadline')
    check(#events==1 and events[1][1]=='released' and events[1][3]=='arrived-uncertified',
        'an unknown arrival is not logged as safe completion')
    s.bot.ohaSupportAdvanceReceipt=order;s.harm=300;s.now=s.now+.01;events={};d=decide(s)
    check(d.kind=='exit' and d.knownUnsafe,'arriving with effects unknown does not suppress a fresh proven danger')
    check(events[1][1]=='released' and not s.bot.ohaSupportAdvanceReceipt,'unsafe arrival is not renewed or called safe')
end

for _,boundary in ipairs({'arrived','expired'}) do
    local s=support();s.phase=false;s.effects={{name=bonds}};local events={}
    s.j.TraceSideSupportReceipt=function(_,event,_,reason) events[#events+1]={event,reason} end
    local order={kind='exit',source='fixture-exit',
        point={x=s.bot.loc.x+(boundary=='expired' and 200 or 0),y=s.bot.loc.y},
        issuedAt=s.now-2,deadline=s.now+(boundary=='expired' and -.1 or 1)}
    s.bot.ohaSupportAdvanceReceipt=order
    local d=decide(s)
    check(d.constrained and not d.knownUnsafe and not s.bot.ohaSupportAdvanceReceipt,
        'phase-end '..boundary..' unknown effects release the old receipt instead of trapping an uncertified handoff')
    check(#events==1 and events[1][1]=='released' and events[1][2]==(boundary=='arrived' and 'arrived-uncertified' or 'deadline-uncertified'),
        'phase-end terminal reports its actual uncertified boundary')
    s.bot.ohaSupportAdvanceReceipt=order;s.harm=300;s.now=s.now+.01;d=decide(s)
    check(d.kind=='handoff' and d.knownUnsafe and d.noExit,
        'phase-end '..boundary..' known danger retains the original survival handoff')
end

local function rejoinFixture(kind)
    local s=support();s.enemies={};s.harm=0;s.control=false
    setfenv(assert(loadstring(rejoin..'\n'..advance)),s.env)()
    s.bot.ohaLaneWaveReturn={lane=1,started=s.now-1,lastYield=s.now-.5}
    local creep=s.unit(s.bot.loc.x,s.bot.loc.y+300)
    function creep:IsCreep() return true end
    s.clash=s.vector(s.bot.loc.x,s.bot.loc.y+300)
    s.step=s.vector(s.bot.loc.x,s.bot.loc.y+200)
    function s.bot:GetNearbyLaneCreeps() return {creep} end
    s.j.IsValid=function(u) return u~=nil end
    s.j.HasPendingLaningLastHit=function() return false end
    s.j.GetVisibleLaneClash=function() return s.clash end
    s.j.GetLaningAttackDamage=function() return 50 end
    s.pickerCalls=0
    s.j.GetLaningLastHitTarget=function()
        s.pickerCalls=s.pickerCalls+1
        if kind=='hit' then return creep,false,false end
        return nil,true,false,nil,s.step
    end
    return s,creep
end
for _,kind in ipairs({'hit','step'}) do
    local s,creep=rejoinFixture(kind);s.effects={{name=bonds}}
    check(s.j.GetSideLaneRejoinAfterYield(s.bot,1,{},nil,s.now)==nil and s.pickerCalls==0,
        'AfterYield '..kind..' cannot bypass the fresh common effect coverage through ordinary allow=true')
    s.effects={{name=word,team=2}}
    local result,target,point=s.j.GetSideLaneRejoinAfterYield(s.bot,1,{},nil,s.now)
    check(result==kind and s.pickerCalls==1,'confirmed friendly Word retains the actual normal AfterYield '..kind..' consumer')
    check(kind=='hit' and target==creep or kind=='step' and point==s.step,'normal reentry keeps the original exact resource/point')
    s.effects={{name=bonds}};s.j.Customize.TestSideLaneOngoingEffects=false
    check(s.j.GetSideLaneRejoinAfterYield(s.bot,1,{},nil,s.now)==kind,'switch off restores original '..kind..' reentry')
end

for _,kind in ipairs({'hit','step'}) do
    local s,creep=rejoinFixture(kind)
    s.j.IsCore=function(u) return u==s.bot end
    s.effects={{name=bonds}}
    check(s.j.GetSideLaneRejoinAfterYield(s.bot,1,{},nil,s.now)==nil and s.pickerCalls==0,
        'core AfterYield '..kind..' also consumes effect coverage when support qualification is inactive')
    for _,effects in ipairs({{},{{name=word,team=2}}}) do
        s.effects=effects
        local result,target,point=s.j.GetSideLaneRejoinAfterYield(s.bot,1,{},nil,s.now)
        check(result==kind and (kind=='hit' and target==creep or kind=='step' and point==s.step),
            'core normal '..kind..' reentry remains available for none/confirmed friendly Word')
    end
end

do
    local s=creepFixture();installEffects(s)
    local p=s.env.Vector(285,0,0)
    s.effects={{name=bonds}}
    local d=s:qualify(p)
    check(not d.allow and d.reason=='ongoing-damage-unknown' and d.evaluated.effectsCoverage.kind=='hostile-unquantified',
        'actual creep preview consumes the same public effect adapter')
    s.effects={{name=word,team=2}};s.recentDamage=true
    check(s:qualify(p).allow,'friendly Word is not re-blocked by the replaced old recent-damage ownership guess')
    s.env.bot=s.bot;s.env.botAssignedLane=s.lane;s.env.nInRangeEnemy=s.enemies
    local issue=setfenv(assert(loadstring(executor..'\nreturn IssueQualifiedLaneCreepMove')),s.env)()
    check(issue(p,s.creep,nil,s.enemies,'lane-last-hit') and #s.orders==1,
        'actual final executor can issue a normal friendly-Word resource approach')
    local order=s.bot.ohaLaneCreepApproachLastOrder;local expires=order.expires
    s.effects={{name=bonds}}
    d=s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.creep,p,nil,s.enemies,'lane-last-hit',order)
    check(not d.allow and d.reason=='ongoing-damage-unknown' and order.expires==expires,
        'same-clock new hostile effect revokes an actual owned Move continuation without renewing it')
    local sent=issue(p,s.creep,nil,s.enemies,'lane-last-hit')
    check(not sent and #s.orders==1,'fresh final Issue cannot reuse the earlier friendly approval')
    s.j.Customize.TestSideLaneOngoingEffects=false;s.effects={{name=word,team=2}}
    d=s:qualify(p)
    check(not d.allow and d.reason=='ongoing-damage-unknown','switch off preserves the exact old ambiguous Word/recent-hit guard')
end

do
    local s=support();s.effects={{name=word}};s.bot.GetModifierSourceAbility=nil
    local point=s.vector(s.bot.loc.x+40,s.bot.loc.y+40)
    local d=decide(s)
    check(d.constrained and not d.strictSafe and not d.effectsKnown,'missing source with no recent hurt still cannot certify current safety')
    d=s.j.GetSideSupportAdvanceDecision(s.bot,point,s.enemies,nil,'last-hit-position')
    check(d.allow and d.resourceAdmission and not d.strictSafe and not d.effectsKnown,
        'resource-only legacy Word admission restores the old no-recent-hurt gate without a safety certificate')
    check(d.effectsCoverage.kind=='ownership-unknown' and d.current.effectsAdmissionAllowed==true,
        'admission leaves public ownership/evaluation unknown')
    d=decide(s,point)
    check(not d.allow,'hero-pressure contact cannot borrow the resource-only Word fallback')
    s.recentDamage=true
    d=s.j.GetSideSupportAdvanceDecision(s.bot,point,s.enemies,nil,'last-hit-position')
    check(not d.allow and d.effectsCoverage.kind=='ownership-unknown','same-clock actual recent damage revokes resource admission without inventing Word ownership')
    s.recentDamage=false;s.effects[#s.effects+1]={name=bonds}
    check(not s.j.GetSideSupportAdvanceDecision(s.bot,point,s.enemies,nil,'last-hit-position').allow,
        'another recognized hostile effect prevents the Word fallback')
    s.effects={{name=word}};s.harm=300;s.now=s.now+.01
    d=s.j.GetSideSupportAdvanceDecision(s.bot,point,s.enemies,nil,'last-hit-position')
    check(d.kind=='exit' and d.knownUnsafe,'legacy resource admission cannot erase a fresh damage-budget emergency')
end
for _,core in ipairs({false,true}) do
    for _,kind in ipairs({'hit','step'}) do
        local s=rejoinFixture(kind)
        if core then s.j.IsCore=function(u) return u==s.bot end end
        s.effects={{name=word}};s.bot.GetModifierSourceAbility=nil
        check(s.j.GetSideLaneRejoinAfterYield(s.bot,1,{},nil,s.now)==kind,
            'real '..(core and 'core' or 'support')..' AfterYield '..kind..' uses the same missing-source legacy fact')
        s.recentDamage=true
        check(s.j.GetSideLaneRejoinAfterYield(s.bot,1,{},nil,s.now)==nil,
            'real AfterYield cannot keep a previous no-hurt admission after a fresh hurt')
    end
end
do
    local s=creepFixture();installEffects(s);s.effects={{name=word}};s.bot.GetModifierSourceAbility=nil
    local point=s.env.Vector(285,0,0)
    local d=s:qualify(point)
    check(d.allow and d.reason=='qualified-legacy-word-resource' and d.evaluated.effectsCoverage.kind=='ownership-unknown',
        'creep preview clearly labels restored legacy resource admission, not known-friendly safety')
    s.env.bot=s.bot;s.env.botAssignedLane=s.lane;s.env.nInRangeEnemy=s.enemies
    local issue=setfenv(assert(loadstring(executor..'\nreturn IssueQualifiedLaneCreepMove')),s.env)()
    check(issue(point,s.creep,nil,s.enemies,'lane-last-hit') and #s.orders==1,'real final Issue also admits the same fresh no-hurt Word fact')
    local order=s.bot.ohaLaneCreepApproachLastOrder;local expires=order.expires
    s.recentDamage=true
    d=s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.creep,point,nil,s.enemies,'lane-last-hit',order)
    check(not d.allow and d.reason=='ongoing-damage-unknown' and order.expires==expires,
        'actual owned continuation loses its same-clock legacy permission without renewing a lease')
    check(not issue(point,s.creep,nil,s.enemies,'lane-last-hit') and #s.orders==1,
        'a new Issue cannot borrow the old no-hurt receipt')
end

print('PASS lane ongoing production consumers: '..checks..' checks')
