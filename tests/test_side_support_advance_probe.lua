local function read(path)
    local f=assert(io.open(path,'rb'));local text=f:read('*a');f:close();return text
end
local function fixture()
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
    local env=setmetatable({DotaTime=function() return s.now end,LANE_TOP=1,LANE_BOT=3,
        print=function(line) s.lines[#s.lines+1]=line end}, {__index=_G})
    local probe=setfenv(assert(loadfile('bots/FunLib/engine_probe.lua')),env)()
    assert(type(probe.SupportAdvance)=='function', 'the three support moves need one shared read-only evidence probe')
    local cfg={TraceEngineDispatch=true,TraceSideLaneExit=true}
    bot.Action_MoveToLocation=function() error('a probe cannot move') end
    bot.Action_AttackUnit=bot.Action_MoveToLocation
    return s,bot,partner,{enemy,hidden,unknown},J,probe,cfg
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
print('PASS: bounded support-move evidence preserves original targets, public visibility and command ownership')
