local function read(path)
    local f=assert(io.open(path,'rb'));local text=f:read('*a');f:close();return text
end
local function fixture(withPrintOverride)
    local s={now=300,reads=0,partnerReads=0,enemyReads=0,visibilityReads=0,partnerLookups=0,lines={}}
    local function value(number)
        return function() s.reads=s.reads+1;return number end
    end
    local bot={GetAssignedLane=function() return s.lane or 1 end,
        GetLocation=value({x=10.125,y=-20.25}),GetHealth=value(800),GetMaxHealth=value(1000),
        GetMana=value(351.5),GetMaxMana=value(600),GetPlayerID=value(3),
        GetUnitName=value('npc_dota_hero_warlock'),GetActiveMode=value(1),GetActiveModeDesire=value(.748),
        GetCurrentActionType=value(2),NumQueuedActions=value(0),IsAlive=value(true),IsIllusion=value(false)}
    local function allied(v) return function() s.partnerReads=s.partnerReads+1;return v end end
    local partner={GetPlayerID=allied(0),GetLocation=allied({x=700.75,y=800.125}),
        GetHealth=allied(610),GetMaxHealth=allied(1070),GetCurrentActionType=allied(2),
        GetActiveMode=allied(4),GetActiveModeDesire=allied(.946),IsChanneling=allied(false),
        IsUsingAbility=allied(false),IsAlive=allied(true)}
    local enemy={CanBeSeen=function() s.visibilityReads=s.visibilityReads+1;return true end}
    local function hostile(v) return function() s.enemyReads=s.enemyReads+1;return v end end
    enemy.GetPlayerID=hostile(7);enemy.GetUnitName=hostile('npc_dota_hero_skeleton_king')
    enemy.GetLocation=hostile({x=1000.25,y=2000.5});enemy.GetMana=hostile(77.25)
    local hidden={CanBeSeen=function() s.visibilityReads=s.visibilityReads+1;return false end}
    local unknown={}
    for _,name in ipairs({'GetLocation','GetHealth','GetMana','GetPlayerID','GetUnitName'}) do
        hidden[name]=function() error('never read an unseen enemy state') end
        unknown[name]=function() error('unknown visibility is not visible') end
    end
    local J={IsCore=function(unit) return unit==bot and s.core==true or unit==partner end,
        GetLanePartner=function(_,includeDead)
            assert(includeDead==true,'record the assigned partner even when death explains its inability to cover')
            s.partnerLookups=s.partnerLookups+1;return not s.noPartner and partner or nil
        end}
    local env=setmetatable({DotaTime=function() return s.now end,LANE_TOP=1,LANE_MID=2,LANE_BOT=3,
        print=function(line) s.lines[#s.lines+1]=line end}, {__index=_G})
    if withPrintOverride then
        local overrides=read('bots/FunLib/aba_global_overrides.lua')
        local a=assert(overrides:find('local orig_print = print',1,true))
        local z=assert(overrides:find('local original_GetUnitToUnitDistance',a,true))
        env.Utils={DebugMode=false}
        -- Load only the real print filter, never the global game API overrides.
        setfenv(assert(loadstring(overrides:sub(a,z-1))),env)()
    end
    local probe=setfenv(assert(loadfile('bots/FunLib/engine_probe.lua')),env)()
    assert(type(probe.SupportAdvance)=='function', 'the three support moves need one shared read-only evidence probe')
    local cfg={TraceEngineDispatch=true,TraceSideLaneExit=true}
    bot.Action_MoveToLocation=function() error('a probe cannot move') end
    bot.Action_AttackUnit=bot.Action_MoveToLocation
    return s,bot,partner,{enemy,hidden,unknown},J,probe,cfg,env
end

do
    local s,b,partner,enemies,J,p,cfg=fixture()
    local point={x=900.125,y=950.875}
    p.SupportAdvance(cfg,J,b,'lane-return',point,enemies)
    assert(#s.lines==1 and s.partnerLookups==1 and s.enemyReads>0)
    local line=s.lines[1]
    assert(line:find('source=lane-return',1,true) and line:find('point=900.125',1,true),
        'preserve the original point and actual movement source')
    assert(line:find('core-action=2',1,true) and line:find('core-mode=4',1,true)
        and line:find('core-desire=0.946',1,true), 'observe the core action and current desire without interpreting help')
    assert(line:find('visible=true',1,true) and line:find('mp=77.25',1,true)
        and line:find('unseen=1',1,true) and line:find('unknown-vis=1',1,true),
        'visible enemy evidence and unknown visibility stay distinct')
    local reads,allies,hostiles,visibility,lookups=s.reads,s.partnerReads,s.enemyReads,s.visibilityReads,s.partnerLookups
    s.now=300.9
    p.SupportAdvance(cfg,J,b,'lane-return',point,enemies)
    assert(#s.lines==1 and s.reads==reads and s.partnerReads==allies and s.enemyReads==hostiles
        and s.visibilityReads==visibility and s.partnerLookups==lookups,
        'throttle by bot and source before collecting any additional state')
    p.SupportAdvance(cfg,J,b,'screen-return',point,enemies)
    assert(#s.lines==2, 'another actual movement source has its own sample interval')
    s.now=301
    p.SupportAdvance(cfg,J,b,'lane-return',point,enemies)
    assert(#s.lines==3, 'one-second sampling admits a fresh source sample')
end

for _,condition in ipairs({'disabled','exit-disabled','core','early','late','mid'}) do
    local s,b,_,enemies,J,p,cfg=fixture()
    if condition=='disabled' then cfg.TraceEngineDispatch=false
    elseif condition=='exit-disabled' then cfg.TraceSideLaneExit=false
    elseif condition=='core' then s.core=true
    elseif condition=='early' then s.now=179.99
    elseif condition=='late' then s.now=600
    else s.lane=2 end
    p.SupportAdvance(cfg,J,b,'lane-return',{x=1.5,y=2.5},enemies)
    assert(#s.lines==0 and s.reads==0 and s.partnerReads==0 and s.enemyReads==0
        and s.visibilityReads==0 and s.partnerLookups==0,
        'an ineligible '..condition..' observation reads no actor, core or enemy state')
end

do
    local s,b,partner,enemies,J,p,cfg=fixture()
    s.noPartner=true
    p.SupportAdvance(cfg,J,b,'side-pressure-step',{x=2.5,y=3.5},nil)
    assert(#s.lines==1 and s.lines[1]:find('core-pos=-',1,true)
        and s.lines[1]:find('enemies=-',1,true), 'missing inputs are unknown, not a safe empty neighborhood')
    s.noPartner=false;partner.GetHealth=nil;partner.GetActiveModeDesire=nil
    s.now=301
    p.SupportAdvance(cfg,J,b,'side-pressure-step',{x=2.5,y=3.5},{})
    assert(s.lines[2]:find('core-hp=-',1,true) and s.lines[2]:find('core-desire=-',1,true),
        'optional missing API methods remain unknown')
end

do
    local s,b,partner,enemies,J,p,cfg=fixture()
    -- Callable tables model the engine's callable-object contract; type is
    -- not permission to silently discard an otherwise valid native method.
    J.IsCore=setmetatable({}, {__call=function(_,unit) return unit==partner end})
    b.GetAssignedLane=setmetatable({}, {__call=function(_,unit) assert(unit==b);return 1 end})
    p.SupportAdvance(cfg,J,b,'screen-return',{x=1,y=2},enemies)
    assert(#s.lines==1 and s.lines[1]:find(' support-advance ',1,true),
        'callable eligibility proxies must reach the normal selected-move receipt')
    assert(s.lines[1]:find('iscore-method-type=table',1,true)
        and s.lines[1]:find('lane-method-type=table',1,true),
        'normal receipts preserve the actual eligibility method types')
end

for _,condition in ipairs({'missing-core','throwing-core','unknown-core','missing-lane','throwing-lane','unknown-lane'}) do
    local s,b,_,enemies,J,p,cfg=fixture()
    if condition=='missing-core' then J.IsCore=nil
    elseif condition=='throwing-core' then J.IsCore=function() error('role lookup unavailable') end
    elseif condition=='unknown-core' then J.IsCore=function() return nil end
    elseif condition=='missing-lane' then b.GetAssignedLane=nil
    elseif condition=='throwing-lane' then b.GetAssignedLane=function() error('lane lookup unavailable') end
    else b.GetAssignedLane=function() return nil end end
    p.SupportAdvance(cfg,J,b,'screen-return',{x=1,y=2},enemies)
    assert(#s.lines==1 and s.lines[1]:find(' support-advance-gate ',1,true),
        condition..' must explain the unknown eligibility without assuming safety')
    local method=condition:find('core',1,true) and 'IsCore' or 'GetAssignedLane'
    assert(s.lines[1]:find('method='..method,1,true) and s.lines[1]:find('method-type=',1,true)
        and s.lines[1]:find('pcall=',1,true), 'gate evidence includes method type and protected-call outcome')
    if condition:find('missing',1,true) then
        assert(s.lines[1]:find('status=missing',1,true) and s.lines[1]:find('pcall=not-called',1,true)
            and s.lines[1]:find('method-type=nil',1,true), 'missing methods are distinct from failed calls')
    elseif condition:find('throwing',1,true) then
        assert(s.lines[1]:find('status=failed',1,true) and s.lines[1]:find('pcall=false',1,true)
            and s.lines[1]:find('lookup unavailable',1,true), 'failed eligibility preserves a bounded error receipt')
    else
        assert(s.lines[1]:find('status=ok',1,true) and s.lines[1]:find('pcall=true',1,true)
            and s.lines[1]:find('result-type=nil',1,true), 'an unknown result is distinct from an invocation failure')
    end
    assert(s.reads==0 and s.partnerReads==0 and s.enemyReads==0
        and s.visibilityReads==0 and s.partnerLookups==0,
        'unknown eligibility cannot read actor, core or enemy state')
    s.now=300.9
    p.SupportAdvance(cfg,J,b,'screen-return',{x=1,y=2},enemies)
    assert(#s.lines==1,'gate failures are bounded by bot and movement source')
    s.now=301
    p.SupportAdvance(cfg,J,b,'screen-return',{x=1,y=2},enemies)
    assert(#s.lines==2,'persistent failure can produce a fresh bounded diagnostic')
    p.SupportAdvance(cfg,J,b,'side-pressure-step',{x=1,y=2},enemies)
    assert(#s.lines==3,'a different actual source owns its own bounded diagnostic')
end

for _,flag in ipairs({'TraceEngineDispatch','TraceSideLaneExit'}) do
    local s,b,_,enemies,J,p,cfg=fixture()
    cfg[flag]=false
    J.IsCore=function() error('disabled observer must not query eligibility') end
    b.GetAssignedLane=J.IsCore
    p.SupportAdvance(cfg,J,b,'screen-return',{x=1,y=2},enemies)
    assert(#s.lines==0 and s.reads==0 and s.partnerLookups==0
        and s.enemyReads==0 and s.visibilityReads==0,
        'trace-off remains silent and reads no eligibility or state')
end

-- Inspect only already-decided production move blocks: the observer receives
-- the same point/enemy table immediately before the original single order.
do
    local text=read('bots/mode_laning_generic.lua')
    local function block(first,last)
        local a=assert(text:find(first,1,true));local b=assert(text:find(last,a,true))
        return text:sub(a,b+#last-1)
    end
    local pieces={
        {'lane-return',block('local function TrySideLaneReturn(', 'local function ThinkLane()'),true},
        {'screen-return',block("TraceLaneDecision('screen-return')",'bot:Action_MoveToLocation(screen)')},
        {'side-pressure-step',block("TraceLaneDecision('side-pressure-step')",'bot:Action_MoveToLocation(step)')},
    }
    for _,piece in ipairs(pieces) do
        local point,enemies,events={x=11.125,y=12.75},{},{}
        local J={Customize={TraceEngineDispatch=true,TraceSideLaneExit=true},
            HasPendingLaningLastHit=function() return false end,
            GetSideLaneReturnPoint=function() return point end}
        local bot={GetAssignedLane=function() return 1 end,
            Action_MoveToLocation=function(_,target) assert(target==point);events[#events+1]='move' end}
        local env=setmetatable({J=J,bot=bot,point=point,screen=point,step=point,nInRangeEnemy=enemies,
            DotaTime=function() return 300 end,TraceLaneDecision=function() end,TraceSideTowerApproach=function() end,
            GetScriptDirectory=function() return 'bots' end,require=function(name)
                assert(name=='bots/FunLib/engine_probe')
                return {SupportAdvance=function(c,j,b,source,target,seen)
                    assert(c==J.Customize and j==J and b==bot and source==piece[1] and target==point and seen==enemies)
                    events[#events+1]='probe'
                end}
            end}, {__index=_G})
        local code=piece[2]
        if piece[3] then code=code:gsub('local function ThinkLane%(%)$','')..'\nTrySideLaneReturn(false,nil)' end
        setfenv(assert(loadstring(code)),env)()
        assert(table.concat(events,',')=='probe,move', 'the '..piece[1]..' observer must precede the unchanged order')
    end
end

do
    local s,b,_,enemies,J,p,cfg,env=fixture(true)
    env.print('[OHA support-advance] old unapproved prefix')
    env.print('[OHA support-advance-gate] old unapproved prefix')
    assert(#s.lines==0,'the real non-debug print override reproduces the R179 dropped prefixes')
    p.SupportAdvance(cfg,J,b,'screen-return',{x=1,y=2},enemies)
    assert(#s.lines==1 and s.lines[1]:find('[OHA engine]',1,true)
        and s.lines[1]:find(' support-advance ',1,true),
        'the normal selected-move receipt must survive the actual production print filter')
    J.IsCore=nil
    p.SupportAdvance(cfg,J,b,'lane-return',{x=1,y=2},enemies)
    assert(#s.lines==2 and s.lines[2]:find('[OHA engine]',1,true)
        and s.lines[2]:find(' support-advance-gate ',1,true),
        'unknown eligibility diagnostics must survive the same production print filter')
end
print('PASS: bounded support-move evidence preserves original targets, public visibility and command ownership')
