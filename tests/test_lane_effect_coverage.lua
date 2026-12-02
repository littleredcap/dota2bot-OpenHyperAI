-- Actual public-effect adapter with opaque/callable native contract proxies.
-- Synthetic effects/teams below do not claim recorded R185 runtime API values.
local M=assert(loadfile('bots/FunLib/lane_effect_coverage.lua'))()
local checks=0
local function check(value,why) checks=checks+1;assert(value,why) end
local names={bonds='modifier_warlock_fatal_bonds',golem='modifier_warlock_golem_permanent_immolation_debuff',
    shrapnel='modifier_sniper_shrapnel_slow',urn='modifier_item_urn_damage',
    corrosive='modifier_dragon_knight_corrosive_breath_dot',word='modifier_warlock_shadow_word'}
local function fixture(callable)
    local s={mods={},team=2,calls={},missing={},throws={},lookups={},forbidden=0,recentHeroDamage=false}
    local function invoke(key,fn)
        local call=function(...)
            s.calls[key]=(s.calls[key] or 0)+1
            if s.throws[key] then error(s.throws[key]) end
            return fn(...)
        end
        if callable=='table' then return setmetatable({}, {__call=function(_,...) return call(...) end}) end
        if callable=='userdata' then
            local proxy=newproxy(true);getmetatable(proxy).__call=function(_,...) return call(...) end
            return proxy
        end
        return call
    end
    local function object(prefix,methods)
        local proxy=newproxy(true)
        getmetatable(proxy).__index=function(_,key)
            local full=prefix..'.'..key
            if s.lookups[full] then error(s.lookups[full]) end
            if s.missing[full] then return nil end
            if methods[key] then return invoke(full,methods[key]) end
            s.forbidden=s.forbidden+1;error('forbidden state read '..full)
        end
        return proxy
    end
    function s:add(id,duration,team)
        local m={name=names[id] or id,duration=duration==nil and 10 or duration,team=team or 2}
        local number=#self.mods+1
        m.owner=object('caster'..number,{GetTeam=function() return m.invalidTeam~=nil and m.invalidTeam or m.team end})
        m.ability=object('ability'..number,{GetCaster=function() return not m.noCaster and m.owner or nil end})
        self.mods[#self.mods+1]=m;return m
    end
    s.bot=object('actor',{
        HasModifier=function(_,name)
            if s.presenceValue~=nil then return s.presenceValue end
            for _,m in ipairs(s.mods) do if m.name==name then return true end end
            return false
        end,
        NumModifiers=function() return s.count~=nil and s.count or #s.mods end,
        GetModifierName=function(_,index) return s.mods[index+1].name end,
        GetModifierRemainingDuration=function(_,index)
            local m=s.mods[index+1];if m.noDuration then return nil end;return m.duration
        end,
        GetModifierSourceAbility=function(_,index)
            local m=s.mods[index+1];if m.noSource then return nil end;return m.ability
        end,
        GetTeam=function() return s.team end,
        WasRecentlyDamagedByAnyHero=function(_,seconds)
            s.recentWindow=seconds;return s.recentHeroDamage
        end,
    })
    return s
end
local function effect(r,id)
    for _,e in ipairs(r.effects) do if e.id==id then return e end end
end
local function observe(s,kind,evaluated,why)
    local r=M.Observe(s.bot,340.7)
    check(r.actor==s.bot and r.observedAt==340.7,why..' retains exact actor/time')
    check(r.kind==kind and r.evaluated==evaluated,why..' got '..tostring(r.kind)..'/'..tostring(r.evaluated))
    check(type(r.summary)=='string' and #r.summary<=512 and not r.summary:find('%s'),why..' summary bounded/no spaces')
    check(type(r.apiSummary)=='string' and #r.apiSummary<=700 and not r.apiSummary:find('%s'),why..' API summary bounded/no spaces')
    check(s.forbidden==0,why..' never reads source or actor sensitive state')
    check(r.damage==nil and r.healing==nil,why..' does not fabricate or subtract a damage budget')
    return r
end

do
    local s=fixture();s.missing['actor.NumModifiers']=true;s.missing['actor.GetTeam']=true
    s.missing['actor.GetModifierSourceAbility']=true
    local r=observe(s,'none',true,'no recognized effect')
    check(#r.effects==6 and r.scope=='recognized-self-effects-only','none is restricted to six recognized effects')
    check(not s.calls['actor.NumModifiers'] and not s.calls['actor.GetTeam']
        and not s.calls['actor.GetModifierSourceAbility'],'none probes no optional duration/source/team APIs')
end
for _,id in ipairs({'bonds','golem','shrapnel','urn','corrosive'}) do
    local s=fixture();s:add(id,6);s.missing['actor.GetModifierSourceAbility']=true
    local r=observe(s,'hostile-unquantified',true,id)
    check(r.hasConfirmedHostile and effect(r,id).instances[1].remaining==6,id..' observed duration without invented future ticks')
    check(not s.calls['actor.GetTeam'] and not s.calls['actor.GetModifierSourceAbility'],id..' does not query absent Word source')
end
for _,methodType in ipairs({'function','table','userdata'}) do
    local s=fixture(methodType);s:add('word',9,2)
    local r=observe(s,'friendly-only',true,'friendly Word '..methodType)
    local e=effect(r,'word');local i=e.instances[1]
    check(i.ownership=='friendly' and i.sourceTeam==2 and i.durationKnown,'public own modifier source resolves allied team')
    check(i.sourceAPI.methodType==methodType and i.casterAPI.methodType==methodType
        and i.teamAPI.methodType==methodType,'callable native method types are recorded after pcall')
    check(r.apiSummary:find('word=ptrue,n1,shown1',1,true)
        and r.apiSummary:find('dtrue/9,strue/'..methodType..'/userdata,ctrue/userdata,ttrue/2',1,true),
        'runtime API summary carries already-evaluated duration/source/caster/team evidence')
    check(s.calls['actor.GetTeam']==1 and s.calls['caster1.GetTeam']==1,'only public actor/source team read')
    check(not s.calls['actor.WasRecentlyDamagedByAnyHero'],'recent other damage never changes Word ownership')
end
do
    local s=fixture();s:add('word',9,3)
    local r=observe(s,'hostile-unquantified',true,'hostile Word')
    check(effect(r,'word').instances[1].ownership=='hostile','enemy source identified without private caster queries')
end
do
    local s=fixture();s:add('word',8,2);s:add('word',5,2)
    local r=observe(s,'friendly-only',true,'two friendly Word instances')
    check(#effect(r,'word').instances==2 and s.calls['actor.GetModifierSourceAbility']==2,'observe all friendly instances')
    s.mods[2].team=3
    r=observe(s,'hostile-unquantified',true,'second Word hostile same clock')
    check(effect(r,'word').instances[2].sourceTeam==3,'first friendly cannot conceal later enemy Word')
    s.mods[2].noSource=true
    r=observe(s,'ownership-unknown',false,'second Word ownership unknown same clock')
    check(r.hasOwnershipUnknown and not r.hasConfirmedHostile,'first friendly cannot conceal later unknown Word')
    s.mods[1].team=3
    r=observe(s,'hostile-unquantified',false,'known enemy plus unknown Word')
    check(r.hasConfirmedHostile and r.hasOwnershipUnknown,'known hostile preserved alongside unresolved ownership')
end
for _,key in ipairs({'actor.GetModifierSourceAbility','ability1.GetCaster','caster1.GetTeam'}) do
    for _,failure in ipairs({'missing','throw','lookup'}) do
        local s=fixture();s:add('word',8,2)
        if failure=='missing' then s.missing[key]=true elseif failure=='throw' then s.throws[key]='native failure with spaces\nand detail'
        else s.lookups[key]='native method lookup failure' end
        local r=observe(s,'ownership-unknown',false,key..' '..failure)
        check(#r.reasons>0,'ownership API failure has stable explicit reason')
        local i=effect(r,'word').instances[1]
        local api=key:find('Source',1,true) and i.sourceAPI or key:find('Caster',1,true) and i.casterAPI or i.teamAPI
        check(api and api.reason and (failure=='missing' or api.error:find('native',1,true)),
            'missing/throwing/lookup diagnostics retained rather than converted to team or zero')
        check(r.summary:find(r.reasons[1],1,true) and not r.apiSummary:find('ttrue/0',1,true),
            'API summary does not fabricate team0 or discard the first refusal reason')
    end
end
for _,field in ipairs({'noSource','noCaster','invalidTeam'}) do
    local s=fixture();local m=s:add('word',8,2);m[field]=field=='invalidTeam' and 1 or true
    observe(s,'ownership-unknown',false,field)
end
for _,key in ipairs({'actor.NumModifiers','actor.GetModifierName','actor.GetModifierRemainingDuration','actor.GetTeam'}) do
    for _,failure in ipairs({'missing','throw'}) do
        local s=fixture();s:add('word',8,2)
        if failure=='missing' then s.missing[key]=true else s.throws[key]='self observation failure' end
        local r=observe(s,'observation-unknown',false,key..' '..failure)
        check(not r.observationKnown and #r.reasons>0,'base observation API failure is explicit')
    end
end
for _,duration in ipairs({0,-1}) do
    local s=fixture();s:add('word',duration,3)
    local r=observe(s,'hostile-unquantified',true,'active duration '..duration)
    check(effect(r,'word').instances[1].remaining==duration,'presence is not treated as expired on duration0/permanent-1')
end
for _,bad in ipairs({-2,math.huge,0/0,'8'}) do
    local s=fixture();s:add('word',bad,2)
    local r=observe(s,'observation-unknown',false,'invalid duration')
    check(not effect(r,'word').instances[1].durationKnown,'bad duration cannot become effect expired')
end
do
    local s=fixture();local m=s:add('word',8,2);m.noDuration=true
    observe(s,'observation-unknown',false,'missing duration value')
    s=fixture();s:add('bonds',8);s.count=0
    local r=observe(s,'observation-unknown',false,'active presence missing index')
    check(effect(r,'bonds').present and r.hasConfirmedHostile,'missing index never erases active hostile presence')
end
do
    local s=fixture();local first=observe(s,'none',true,'fresh empty')
    s:add('word',8,3);local second=observe(s,'hostile-unquantified',true,'fresh add same clock')
    s.mods[1].team=2;local third=observe(s,'friendly-only',true,'fresh owner change same clock')
    s.mods={};local fourth=observe(s,'none',true,'fresh remove same clock')
    check(first~=second and second~=third and third~=fourth,'no same-clock cached observation or mutable shared evidence')
    check(effect(second,'word').instances[1].sourceTeam==3,'later calls do not mutate prior evidence')
end
do
    local s=fixture();s:add('bonds',7);s:add('word',7,2)
    local r=observe(s,'hostile-unquantified',true,'friendly Word alongside Bonds')
    check(effect(r,'word').ownership=='friendly','hostile unrelated effect does not mislabel friendly Word')
    s.mods[2].noSource=true;r=observe(s,'hostile-unquantified',false,'Bonds alongside unknown Word')
    check(effect(r,'word').ownership=='unknown','hostile unrelated effect does not invent Word ownership')
end
do
    local s=fixture();s.presenceValue=0
    observe(s,'observation-unknown',false,'invalid presence return')
    for _,n in ipairs({-1,1.5,math.huge,257}) do
        s=fixture();s:add('word',8,2);s.count=n
        observe(s,'observation-unknown',false,'invalid modifier count')
        check(not s.calls['actor.GetModifierName'],'invalid count cannot create an unbounded scan')
    end
end
for _,bad in ipairs({false,1,'actor'}) do
    local r=M.Observe(bad,1);check(r.kind=='observation-unknown' and not r.evaluated,'invalid actor is not safe')
end
do
    local s=fixture()
    for _,now in ipairs({false,math.huge,0/0}) do
        local r=M.Observe(s.bot,now)
        check(r.kind=='observation-unknown' and not r.evaluated,'invalid observation time is not safe')
    end
    check(not next(s.calls),'invalid clock does not query public actor state')
end
do
    local s=fixture()
    for _=1,4 do s:add('word',3,2) end
    s:add('urn',7)
    local r=observe(s,'hostile-unquantified',true,'bounded multi-instance API summary')
    check(r.apiSummary:find('word=ptrue,n4,shown3',1,true) and not r.apiSummary:find(';w4=',1,true),
        'only first three Word instances print while the total remains explicit')
    check(r.apiSummary:find('urn=ptrue,n1,dtrue/7',1,true),'other hostile presence/duration is preserved')
    check(s.calls['actor.GetModifierSourceAbility']==4 and s.calls['actor.GetModifierRemainingDuration']==5,
        'summary formatting adds no API query or skips required actual observations')
    local m=s.mods[1];m.noSource=true;r=observe(s,'hostile-unquantified',false,'unknown summary source')
    check(r.apiSummary:find('strue/function/nil,c-/-,t-/-',1,true),
        'successful source call returning nil is distinct from uncalled caster/team APIs')
end
-- Resource admission is a separate, weaker fact. These synthetic API proxies
-- deliberately include the real R186 missing-method shape, without asserting
-- that an unknown Word is friendly or that any unrecorded route is safe.
do
    local s=fixture();s:add('word',9,2);s.missing['actor.GetModifierSourceAbility']=true
    local r=observe(s,'ownership-unknown',false,'missing source legacy resource admission')
    local a=r.legacyResourceAdmission
    check(a and a.actor==s.bot and a.observedAt==340.7 and a.basis=='missing-word-source-legacy-2s',
        'legacy admission retains exact actor/time and the original two-second basis')
    check(a.evaluated==true and a.recentHeroDamage==false and s.recentWindow==2,
        'only the actual successful boolean false restores the old resource guard')
    check(s.calls['actor.WasRecentlyDamagedByAnyHero']==1,'one eligible Observe makes exactly one recent-hero-damage query')
    local reads=s.calls['actor.WasRecentlyDamagedByAnyHero']
    local allowed,why=M.AllowsResourceAdmission(r,340.7)
    check(allowed and why==a.basis,'strict missing-method evidence permits legacy resource admission')
    for _=1,3 do check(M.AllowsResourceAdmission(r,340.7),'read-only repeated admission check') end
    check(s.calls['actor.WasRecentlyDamagedByAnyHero']==reads,'the pure helper never refreshes its evidence')
    check(r.kind=='ownership-unknown' and not r.evaluated and not r.ownershipKnown
        and effect(r,'word').instances[1].ownership=='unknown' and r.strictSafe==nil,
        'legacy permission never becomes friendly ownership or a strict safety certificate')
    check(r.apiSummary:find('legacy=etrue,hurtfalse,apiboolean',1,true),
        'runtime summary reports the already evaluated recent-damage boolean')
    s.recentHeroDamage=true
    local later=observe(s,'ownership-unknown',false,'same clock unrelated hero hit')
    check(not M.AllowsResourceAdmission(later,340.7) and later.legacyResourceAdmission.recentHeroDamage==true,
        'a recent unrelated AA rejects legacy admission without calling Word hostile')
    check(s.calls['actor.WasRecentlyDamagedByAnyHero']==reads+1 and a.recentHeroDamage==false,
        'a new same-clock observation is fresh and leaves old evidence immutable')
    s.recentHeroDamage=false;s:add('bonds',5)
    local blocked=observe(s,'hostile-unquantified',false,'same clock added Bonds')
    check(not blocked.legacyResourceAdmission and not M.AllowsResourceAdmission(blocked,340.7),
        'new Bonds cannot inherit the earlier Word-only admission')
    check(s.calls['actor.WasRecentlyDamagedByAnyHero']==reads+1,'ineligible mixed effects make no recent-damage query')
end
do
    for _,team in ipairs({2,3}) do
        local s=fixture();s:add('word',9,team)
        local r=observe(s,team==2 and 'friendly-only' or 'hostile-unquantified',true,'known Word admission')
        check(M.AllowsResourceAdmission(r,340.7)==(team==2),'confirmed ownership keeps the existing admission meaning')
        check(not r.legacyResourceAdmission and not s.calls['actor.WasRecentlyDamagedByAnyHero'],
            'known friendly or enemy source never falls back to recent damage')
    end
    local s=fixture();local r=observe(s,'none',true,'normal none admission')
    check(M.AllowsResourceAdmission(r,340.7) and not s.calls['actor.WasRecentlyDamagedByAnyHero'],
        'recognized empty set retains normal admission with no new query')
end
for _,failure in ipairs({'returned-nil','source-throw','source-lookup','caster-missing','team-missing',
    'duration-missing','duration-invalid','index-missing','actor-team-missing'}) do
    local s=fixture();local m=s:add('word',9,2)
    if failure=='returned-nil' then m.noSource=true
    elseif failure=='source-throw' then s.throws['actor.GetModifierSourceAbility']='source failure'
    elseif failure=='source-lookup' then s.lookups['actor.GetModifierSourceAbility']='source lookup failure'
    elseif failure=='caster-missing' then s.missing['ability1.GetCaster']=true
    elseif failure=='team-missing' then s.missing['caster1.GetTeam']=true
    else
        s.missing['actor.GetModifierSourceAbility']=true
        if failure=='duration-missing' then m.noDuration=true
        elseif failure=='duration-invalid' then m.duration=-2
        elseif failure=='index-missing' then s.count=0
        elseif failure=='actor-team-missing' then s.missing['actor.GetTeam']=true end
    end
    local r=M.Observe(s.bot,340.7)
    check(not r.legacyResourceAdmission and not M.AllowsResourceAdmission(r,340.7),failure..' is not the narrow missing-source interface')
    check(not s.calls['actor.WasRecentlyDamagedByAnyHero'] and s.forbidden==0,failure..' must not probe recent damage or private state')
end
for _,id in ipairs({'bonds','golem','shrapnel','urn','corrosive'}) do
    local s=fixture();s:add('word',9,2);s:add(id,4);s.missing['actor.GetModifierSourceAbility']=true
    local r=M.Observe(s.bot,340.7)
    check(not r.legacyResourceAdmission and not M.AllowsResourceAdmission(r,340.7),id..' forbids the Word-only exception')
    check(not s.calls['actor.WasRecentlyDamagedByAnyHero'],id..' cannot trigger the extra legacy query')
end
for _,failure in ipairs({'missing','throw','lookup','nil','number','string'}) do
    local s=fixture();s:add('word',9,2);s.missing['actor.GetModifierSourceAbility']=true
    if failure=='missing' then s.missing['actor.WasRecentlyDamagedByAnyHero']=true
    elseif failure=='throw' then s.throws['actor.WasRecentlyDamagedByAnyHero']='recent damage unavailable'
    elseif failure=='lookup' then s.lookups['actor.WasRecentlyDamagedByAnyHero']='recent damage lookup unavailable'
    elseif failure=='nil' then s.recentHeroDamage=nil
    elseif failure=='number' then s.recentHeroDamage=0
    else s.recentHeroDamage='false' end
    local r=observe(s,'ownership-unknown',false,'legacy recent '..failure)
    local a=r.legacyResourceAdmission
    check(a and a.evaluated==false and a.recentHeroDamage==nil and not M.AllowsResourceAdmission(r,340.7),
        failure..' cannot be converted to observed no recent hero damage')
    check(a.recentHeroDamageAPI and s.forbidden==0,'legacy failure retains its actual API diagnostic')
end
do
    local s=fixture('userdata');s:add('word',9);s:add('word',7);s.missing['actor.GetModifierSourceAbility']=true
    local r=observe(s,'ownership-unknown',false,'multiple missing-source Word instances')
    check(#effect(r,'word').instances==2 and M.AllowsResourceAdmission(r,340.7),
        'all complete missing-method instances share one old presence guard')
    check(s.calls['actor.GetModifierRemainingDuration']==2 and s.calls['actor.WasRecentlyDamagedByAnyHero']==1,
        'multiple instances are fully observed but query recent damage only once')
    local a=r.legacyResourceAdmission
    for _,bad in ipairs({'stale','future','wrong-actor','wrong-basis','unevaluated','missing-bool','different-source-error','missing-id','bad-instance'}) do
        local previous
        if bad=='stale' then previous=a.observedAt;a.observedAt=340.6
        elseif bad=='future' then previous=a.observedAt;a.observedAt=340.8
        elseif bad=='wrong-actor' then previous=a.actor;a.actor={}
        elseif bad=='wrong-basis' then previous=a.basis;a.basis='unscoped'
        elseif bad=='unevaluated' then a.evaluated=false
        elseif bad=='missing-bool' then a.recentHeroDamage=nil
        elseif bad=='different-source-error' then previous=effect(r,'word').instances[2].sourceAPI.reason;effect(r,'word').instances[2].sourceAPI.reason='call-error'
        elseif bad=='missing-id' then previous=r.effects[1].id;r.effects[1].id=nil
        else previous=effect(r,'word').instances[2];effect(r,'word').instances[2]=false end
        check(not M.AllowsResourceAdmission(r,340.7),bad..' cannot borrow the current legacy observation')
        if bad=='stale' or bad=='future' then a.observedAt=previous
        elseif bad=='wrong-actor' then a.actor=previous
        elseif bad=='wrong-basis' then a.basis=previous
        elseif bad=='unevaluated' then a.evaluated=true
        elseif bad=='missing-bool' then a.recentHeroDamage=false
        elseif bad=='different-source-error' then effect(r,'word').instances[2].sourceAPI.reason=previous
        elseif bad=='missing-id' then r.effects[1].id=previous
        else effect(r,'word').instances[2]=previous end
    end
    check(not M.AllowsResourceAdmission(r,340.8),'the top-level evidence clock must also match exactly')
    r.modifierCount=1.5
    check(not M.AllowsResourceAdmission(r,340.7),'an invalid index count cannot certify complete Word-only observations')
    check(s.calls['actor.WasRecentlyDamagedByAnyHero']==1,'all stale/invalid helper queries remain pure')
end
print('PASS lane effect coverage '..checks..' checks')
