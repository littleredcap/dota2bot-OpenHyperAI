-- Actual TP and native ownership consumers: an audit cannot create permission
-- or query additional enemy state. Missing spell gates remain unobserved.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local source=read('tests/test_visible_threat.lua')
local first=assert(source:find("assert(not j.CanStartTeleportHere(bot),'4:37:",1,true))
local make=assert(loadstring(source:sub(1,first-1)..'\nreturn {j=j,bot=bot,env=env,caster=caster}'))
local count=0
local function check(v,why)count=count+1;assert(v,why)end
local function value(v)return function()return v end end

local function scene()
    local s=make();local j,b,e=s.j,s.bot,s.env
    local foe=s.caster(7,692,196,150,70,'dragon_knight_dragon_tail')
    s.foe=foe;s.visible={foe};s.logs={};s.calls={}
    j.GetEnemiesNearLoc=function()return s.visible end
    j.GetLastSeenEnemiesNearLoc=function()return {} end
    e.require=function(path)
        assert(path=='bots/FunLib/engine_probe',path)
        return {Emit=function(_,_,event,_,...)
            if s.formatError then error('optional observer unavailable')end
            s.logs[#s.logs+1]={event=event,detail=table.concat({...},' ')}
        end}
    end
    local function watch(u,key)
        local fn=u[key]
        u[key]=function(...)
            s.calls[#s.calls+1]=key
            return fn(...)
        end
    end
    for _,key in ipairs({'CanBeSeen','GetMana','GetStunDuration','GetAbilityInSlot','GetEstimatedDamageToTarget'})do watch(foe,key)end
    local spell=foe:GetAbilityInSlot(0)
    for _,key in ipairs({'IsNull','IsTrained','IsHidden','IsPassive','GetManaCost','GetBehavior',
        'GetTargetTeam','GetAOERadius','GetCastRange','GetCastPoint','GetTargetFlags','GetName','GetSpecialValueFloat'})do watch(spell,key)end
    s.spell=spell;s.calls={}
    return s
end

do
    local s=scene()
    check(not s.j.CanStartTeleportHere(s.bot),'the real reachable interrupt veto is retained')
    local calls=table.concat(s.calls,'|');s.calls={};s.bot.ohaUnsafeChannel=nil
    s.j.Customize={TraceEngineDispatch=true,TraceNativeSideActions=true}
    check(not s.j.CanStartTeleportHere(s.bot),'the same interrupt still vetoes with observation')
    check(#s.logs==1 and s.logs[1].event=='teleport-origin-evaluation',
        'a teleport origin decision must retain the evaluated control and spell gates')
    check(table.concat(s.calls,'|')==calls,'observation cannot add or reorder enemy API queries')
    local d=s.logs[1].detail
    check(d:find('allow=false reason=control',1,true) and d:find('mana:196',1,true)
        and d:find('name:dragon_knight_dragon_tail',1,true) and d:find('cost:70',1,true)
        and d:find('reach:150',1,true) and d:find('stun:true',1,true),
        'a real known control exposes affordability, reach and classification, without a private cooldown')
end

for _,kind in ipairs({'low-mana','untrained','hidden-spell','passive','no-slot','far','disabled','hidden-enemy','no-enemy','format-error','off'})do
    local s=scene();local f,j,b=s.foe,s.j,s.bot
    j.Customize={TraceEngineDispatch=true,TraceNativeSideActions=true}
    if kind=='low-mana'then f.mana=0
    elseif kind=='untrained'then s.spell.IsTrained=value(false)
    elseif kind=='hidden-spell'then s.spell.IsHidden=value(true)
    elseif kind=='passive'then s.spell.IsPassive=value(true)
    elseif kind=='no-slot'then f.GetAbilityInSlot=function()return nil end
    elseif kind=='far'then f.x=3400
    elseif kind=='disabled'then f.disabled=5
    elseif kind=='hidden-enemy'then
        f.visible=false
        for _,key in ipairs({'GetMana','GetStunDuration','GetAbilityInSlot','GetEstimatedDamageToTarget','GetAttackRange'})do
            f[key]=function()error('hidden enemy state read')end
        end
    elseif kind=='no-enemy'then s.visible={}
    elseif kind=='format-error'then s.formatError=true
    elseif kind=='off'then j.Customize.TraceNativeSideActions=false end
    check(j.CanStartTeleportHere(b)==(kind~='format-error' and kind~='off'),'auditing cannot change TP outcome: '..kind)
    if kind=='off' or kind=='format-error'then check(#s.logs==0,'disabled/failing observer creates no policy state')
    else
        check(#s.logs==1,'the actual TP decision is observable: '..kind)
        local d=s.logs[1].detail
        if kind=='low-mana'then check(d:find('manaGate:false',1,true) and not d:find('name:dragon_knight',1,true),'an unqueried name is not invented after a failed affordability gate')
        elseif kind=='untrained'then check(d:find('trained:false',1,true) and not d:find('hidden:',1,true),'short-circuit gates keep their original observation boundary')
        elseif kind=='disabled'then check(d:find('hard-control-covers-window',1,true),'a full observed disable differs from missing ability handles')
        elseif kind=='no-slot'then check(d:find('0[present:false]',1,true),'nil ability handles are recorded explicitly')end
    end
    check(not b.ohaNativeSideLaneTask,'TP observation never creates lane work')
end

source=read('tests/test_native_side_lane_handoff.lua')
first=assert(source:find('\ndo\n',1,true))
local create=assert(loadstring(source:sub(1,first-1)..'\nreturn fixture'))()
for _,kind in ipairs({'none','tp','outer','high-ground','clear','cover','base-hero','base-creeps','expired','unselected'})do
    local s=create();local b,j,e=s.bot,s.env.J,s.env
    s.mode=13;e.BOT_MODE_DEFEND_TOWER_TOP,e.BOT_MODE_DEFEND_TOWER_MID,e.BOT_MODE_DEFEND_TOWER_BOT=11,12,13
    j.Customize.TestSideLaneDefenseWalk=true
    if kind=='tp'then s.defense='clear'
    elseif kind=='outer'then b.ohaOuterTowerHoldUntil=s.now+1;b._defend={waveClearLane=3}
    elseif kind=='high-ground'then b.ohaHighGroundResponse={lane=3,expires=s.now+1}
    elseif kind=='clear'or kind=='cover'then b.ohaMidCover={lane=3,expires=s.now+1,cover=kind=='cover'}
    elseif kind=='base-hero'then b.ohaInnerHeroDefenseUntil=s.now+1
    elseif kind=='base-creeps'then b._ohaCreepDefenseUntil=s.now+1
    elseif kind=='expired'then b.ohaMidCover={lane=3,expires=s.now-1}
    elseif kind=='unselected'then b.ohaMidCover={lane=1,expires=s.now+1}end
    local original=s.handoff.HasCommittedDefense(b)
    j.Customize.TraceEngineDispatch,j.Customize.TraceNativeSideActions=true,true
    local actual,why=s.handoff.HasCommittedDefense(b)
    check(actual==original,'native ownership stays identical with observation: '..kind)
    local fact=b.ohaNativeDefenseOwnerObservation
    check(fact and fact.clock==s.now and fact.held==actual and fact.reason==why,
        'the original selected defense owner must be observable: '..kind)
    check(#s.commands==0 and b.ohaNativeSideLaneTask==nil,'owner observation never dispatches or acquires work')
end
do
    local text=read('tests/test_native_side_lane_reentry.lua')
    local stop=assert(text:find('\ndo\n',1,true))
    local setup=assert(loadstring(text:sub(1,stop-1)..'\nreturn setup'))()
    local s=setup();local j,e=s.j,s.env
    local queried=0;local records={}
    j.GetPostFightDuty=function()queried=queried+1;return 'clear',{lane=1}end
    j.Customize.TraceEngineDispatch,j.Customize.TraceNativeSideActions=true,true
    local original=e.require
    e.require=function(path)
        if path=='bots/FunLib/engine_probe'then
            return {Emit=function(_,_,event,_,...)records[event]=table.concat({...},' ')end}
        end
        return original(path)
    end
    local allowed,why=s.handoff.NativeLaneReentry(s.bot,nil,nil,'owner-check')
    check(not allowed and why=='committed-duty' and queried==1,
        'the real post-fight proposal retains the same refusal and single lifecycle query')
    local detail=records['native-side-lane-reentry-owner-check']or''
    check(detail:find('owner=post-fight-clear ownerLane=1',1,true),
        'a pending post-fight proposal must be distinguishable from selected defense')
    check(#s.orders==0,'the owner explanation cannot dispatch a lane order')
end
print('PASS: '..count..' actual TP and native owner observation checks')
