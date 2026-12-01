-- Real production model. Self-effect presence is a coverage fact, never a DPS
-- oracle or a source of orders. No replay truth or game engine is required.
local M=assert(loadfile('bots/FunLib/side_support_advance.lua'))()
local checks,failures=0,{}
local function check(value,message) checks=checks+1;assert(value,message) end
local function run(name,fn)
    local ok,err=pcall(fn)
    if not ok then failures[#failures+1]=name..': '..tostring(err) end
end
local function coverage(kind,now)
    return {actor={GetTeam=function() error('pure coverage must not query actor/caster state') end},
        evaluated=true,observedAt=now or 300,kind=kind,effects={},reasons={'public-self-observation'}}
end
local function risk(effects,damage,control)
    return {known=true,route=true,damage=damage or 50,control=control==true,contacts=2,
        cover=true,effectsCoverage=effects}
end
local function observation(effects)
    return {enabled=true,now=300,observedAt=300,hp=900,origin={x=0,y=0},current=risk(effects)}
end
local function withPath(o,effects)
    o.candidate={x=100,y=0};o.path={risk(effects,60),risk(effects,70)}
    return o
end
local function metadata(result,effects,known)
    check(result.effectsCoverage==effects,'the current original coverage object is retained for tracing')
    check(result.effectsKnown==known,'coverage classification is explicit and separate from visible-risk known')
    check(result.sourcekind==(type(effects)=='table' and type(effects.kind)=='string' and effects.kind or 'invalid'),
        'sourcekind retains the actual observation class without inventing a hostile source')
end

run('feature-off absent coverage preserves ordinary and potential-control behavior',function()
    local o=observation();local d=M.Evaluate(o)
    check(d.kind=='continue' and d.allow and d.strictSafe,'old nil interface retains normal current work')
    check(d.effectsCoverage==nil and d.effectsKnown==nil and d.sourcekind==nil,'missing optional field stays the paired feature-off interface')
    o.current.control=true;o.current.cover=false
    d=M.Evaluate(o)
    check(d.kind=='constrained' and d.allow and not d.strictSafe and not d.knownUnsafe,'old potential control remains constrained')
    o.current=risk(nil);withPath(o,nil)
    check(M.Evaluate(o).kind=='enter','old nil current and path remain eligible under their original budgets')
    o.enabled=false;o.current=risk(coverage('hostile-unquantified'),500,true)
    d=M.Evaluate(o)
    check(d.kind=='legacy' and d.allow,'disabled original qualification does not introduce an effects veto')
end)
run('fresh recognized absence and confirmed friendly effects retain original risk semantics',function()
    for _,kind in ipairs({'none','friendly-only'}) do
        local c=coverage(kind);local o=observation(c);local d=M.Evaluate(o)
        check(d.kind=='continue' and d.allow and d.strictSafe and not d.knownUnsafe,kind..' preserves current work')
        metadata(d,c,true)
        withPath(o,c);d=M.Evaluate(o)
        check(d.kind=='enter' and d.allow and d.strictSafe,kind..' permits a covered optional path')
        o.current.control=true;o.current.cover=false;o.candidate=nil;o.path=nil
        d=M.Evaluate(o)
        check(d.kind=='constrained' and not d.strictSafe,kind..' cannot erase existing potential-control constraint')
    end
end)
run('explicit incomplete effects constrain current work without forcing an exit',function()
    for _,kind in ipairs({'hostile-unquantified','ownership-unknown','observation-unknown'}) do
        local c=coverage(kind);local o=observation(c);local d=M.Evaluate(o)
        check(d.kind=='constrained' and d.allow and d.strictSafe==false and d.knownUnsafe==false,
            kind..' does not certify current safety or manufacture handoff/ABS')
        check(d.reason=='effects-coverage-unknown' and d.constrained==true,'coverage failure has its own diagnostic reason')
        metadata(d,c,false)
        check(d.current.known==true and d.current.damage==50 and c.reasons[1]=='public-self-observation',
            'classification cannot mutate the visible oracle or source evidence')
        check(d.coverageReasons[1]=='public-self-observation' and d.coverageReasons~=c.reasons,
            'source reasons survive in a separate diagnostic list')
        withPath(o,c);d=M.Evaluate(o)
        check(d.kind=='reject' and not d.allow and d.strictSafe==false and d.knownUnsafe~=true,
            kind..' cannot authorize a fresh optional entry')
        metadata(d,c,false)
    end
end)
run('real current danger remains first even when self-effect coverage is incomplete',function()
    for _,kind in ipairs({'hostile-unquantified','ownership-unknown','observation-unknown'}) do
        for _,danger in ipairs({'cue','damage','paired'}) do
            local c=coverage(kind);local o=observation(c)
            if danger=='cue' then o.current.directControl=true;o.current.damage=0
            elseif danger=='damage' then o.current.damage=216
            else o.current.damage=135;o.current.control=true end
            local d=M.Evaluate(o)
            check(d.kind=='exit' and not d.allow and d.knownUnsafe==true and d.strictSafe~=true,
                kind..' cannot downgrade already-computed '..danger..' to ordinary unknown work')
            check(d.reason==({cue='actor-control-cue',damage='actor-damage-budget',paired='paired-control-budget'})[danger],
                'existing direct-control/24percent/paired15percent reason is retained')
            metadata(d,c,false)
        end
    end
end)
run('friendly healing is never negative damage or immunity from actual danger',function()
    local c=coverage('friendly-only');c.healing=10000
    local o=observation(c);o.current.damage=250
    local d=M.Evaluate(o)
    check(d.kind=='exit' and d.knownUnsafe and d.reason=='actor-damage-budget','friendly Word cannot deduct healing from a real visible threat budget')
    metadata(d,c,true)
    o.current.damage=50;o.current.directControl=true
    check(M.Evaluate(o).reason=='actor-control-cue','friendly healing cannot erase a real current windup')
end)
run('unknown coverage is explicit for stale missing and malformed observations',function()
    local cases={
        {'unevaluated',{evaluated=false,observedAt=300,kind='none'}},
        {'missing-evaluated',{observedAt=300,kind='friendly-only'}},
        {'missing-time',{evaluated=true,kind='none'}},
        {'stale',{evaluated=true,observedAt=299.99,kind='none'}},
        {'future',{evaluated=true,observedAt=300.01,kind='none'}},
        {'nonfinite',{evaluated=true,observedAt=math.huge,kind='none'}},
        {'missing-kind',{evaluated=true,observedAt=300}},
        {'unrecognized-kind',{evaluated=true,observedAt=300,kind='safe'}},
        {'empty',{}},{'false',false},{'string','none'},
    }
    for _,case in ipairs(cases) do
        local name,c=case[1],case[2];local o=observation(c);local d=M.Evaluate(o)
        check(d.kind=='constrained' and d.allow and d.strictSafe==false and d.knownUnsafe==false,
            name..' cannot masquerade as fresh evaluated absence')
        metadata(d,c,false)
        check(#d.coverageReasons>0,name..' retains an unknown validation diagnostic')
        withPath(o,c)
        check(not M.Evaluate(o).allow,name..' cannot certify a new optional path')
    end
end)
run('path samples are fresh and cannot erase an uncovered current body',function()
    local none,unknown=coverage('none'),coverage('hostile-unquantified')
    local o=withPath(observation(none),none);o.path[2].effectsCoverage=unknown
    local d=M.Evaluate(o)
    check(d.kind=='reject' and d.reason=='effects-coverage-unknown' and not d.allow,'a later unknown path sample denies entry despite covered current pose')
    metadata(d,none,true)
    o=withPath(observation(unknown),nil);d=M.Evaluate(o)
    check(d.kind=='reject' and not d.allow and d.strictSafe==false,'omitted path coverage cannot upgrade an explicitly uncovered current body')
    o=withPath(observation(unknown),none)
    check(not M.Evaluate(o).allow,'synthetic clear path observations cannot remove the actor current effect')
    o=withPath(observation(none),none);o.path[1].effectsCoverage=coverage('none',299.9)
    check(not M.Evaluate(o).allow,'the same freshness rule applies to every path sample')
    o=withPath(observation(none),unknown);o.path[1].directControl=true
    check(M.Evaluate(o).reason=='actor-control-cue','known path windup remains prior to coverage uncertainty')
    o.path[1].directControl=false;o.path[1].damage=216
    check(M.Evaluate(o).reason=='actor-damage-budget','known path damage remains prior to coverage uncertainty')
end)
run('an explicit current coverage schema requires observations on every path sample',function()
    for _,kind in ipairs({'none','friendly-only'}) do
        local c=coverage(kind);local o=withPath(observation(c),c)
        o.path[2].effectsCoverage=nil
        local d=M.Evaluate(o)
        check(d.kind=='reject' and not d.allow and d.strictSafe==false and not d.knownUnsafe,
            kind..' current cannot turn a missing later path observation into the feature-off interface')
        check(d.reason=='effects-coverage-unknown','missing active path coverage has an explicit incomplete-coverage reason')
        metadata(d,c,true)
        check(o.path[2].effectsCoverage==nil and o.current.effectsCoverage==c,
            'validation does not fill in missing observations or alter the current source evidence')
    end
end)
run('same-clock effect changes are fresh and qualification cannot renew actual receipts',function()
    local c=coverage('none');local o=observation(c)
    local order=assert(M.Issued(nil,'support-yield',{x=0,y=0},{x=-100,y=0},nil,300,301,'exit'))
    check(M.Evaluate(o).strictSafe==true,'fresh absence starts with the original strict certificate')
    c.kind='hostile-unquantified'
    local d=M.Evaluate(o)
    check(d.strictSafe==false and d.kind=='constrained','same-clock added effect cannot inherit the prior safe result')
    c.kind='friendly-only'
    check(M.Evaluate(o).strictSafe==true,'same-clock publicly confirmed friendly ownership restores ordinary qualification')
    c.kind='none';c.observedAt=299
    check(M.Evaluate(o).strictSafe==false,'a fresh kind string cannot disguise stale observation time')
    check(order.issuedAt==300 and order.deadline==301 and order.point.x==-100,'Evaluate never renews or moves an actual exit receipt')
end)
run('necessary actions and missing actor risk retain their original priorities',function()
    local c=coverage('hostile-unquantified');local o=observation(c)
    o.current.directControl=true;o.current.damage=500;o.protected=true
    local d=M.Evaluate(o)
    check(d.kind=='protected' and not d.allow and d.knownUnsafe~=true,'already started channel/cast/TP remains protected')
    metadata(d,c,false)
    o.protected=false
    check(M.Evaluate(o).knownUnsafe==true,'real cue resumes its original exit priority after protection ends')
    o.current.directControl=false;o.current.known=false
    d=M.Evaluate(o)
    check(d.kind=='handoff' and not d.allow and not d.knownUnsafe,'an incomplete base risk oracle is not upgraded to constrained ordinary work')
    metadata(d,c,false)
    o.current.known=true;o.observedAt=298
    d=M.Evaluate(o)
    check(d.kind=='handoff' and d.reason=='missing-or-stale-actor','effects cannot bypass original actor freshness')
    metadata(d,c,false)
end)

if #failures>0 then error('FAIL effect coverage model:\n'..table.concat(failures,'\n')) end
print('PASS side support effect coverage '..checks..' checks')
