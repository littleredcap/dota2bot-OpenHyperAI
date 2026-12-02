-- Public actor-effect evidence only. This is not a future damage estimator.
-- Observe is fresh even within one clock; no orders, tasks or cached permits.
local M = {}

local effects = {
    {id='bonds',name='modifier_warlock_fatal_bonds'},
    {id='golem',name='modifier_warlock_golem_permanent_immolation_debuff'},
    {id='shrapnel',name='modifier_sniper_shrapnel_slow'},
    {id='urn',name='modifier_item_urn_damage'},
    {id='corrosive',name='modifier_dragon_knight_corrosive_breath_dot'},
    {id='word',name='modifier_warlock_shadow_word'},
}

local function finite(value)
    return type(value)=='number' and value==value and value>-math.huge and value<math.huge
end
local function handle(value) return type(value)=='table' or type(value)=='userdata' end
local function diagnostic(value)
    local ok,text=pcall(tostring,value)
    return ok and text:sub(1,160) or 'unprintable-error'
end

-- A VScript method may be a callable native object. Do not reject it merely
-- because Lua type(method) is not function; pcall records the real outcome.
local function call(object,name,...)
    local args,n={...},select('#',...)
    local info={evaluated=false}
    local ok,method=pcall(function() return object[name] end)
    if not ok then info.reason='lookup-error';info.error=diagnostic(method);return nil,info end
    info.methodType=type(method)
    if method==nil then info.reason='missing-method';return nil,info end
    local success,value=pcall(function() return method(object,unpack(args,1,n)) end)
    info.ok=success
    if not success then info.reason='call-error';info.error=diagnostic(value);return nil,info end
    info.evaluated=true
    info.resultType=type(value)
    return value,info
end

local legacyWordBasis='missing-word-source-legacy-2s'
local function missingWordSourceOnly(evidence)
    if type(evidence)~='table' or not handle(evidence.actor)
        or evidence.observationKnown~=true or evidence.indexEvaluated~=true
        or evidence.actorTeamKnown~=true or (evidence.actorTeam~=2 and evidence.actorTeam~=3)
        or evidence.hasConfirmedHostile~=false or evidence.activeCount~=1
        or not finite(evidence.modifierCount) or evidence.modifierCount<0
        or evidence.modifierCount%1~=0 or evidence.modifierCount>256
        or type(evidence.effects)~='table' or #evidence.effects~=#effects then return false end
    local byId={}
    for _,effect in ipairs(evidence.effects) do
        if type(effect)~='table' or type(effect.id)~='string' or byId[effect.id] then return false end
        byId[effect.id]=effect
    end
    for _,definition in ipairs(effects) do
        local effect=byId[definition.id]
        if not effect or effect.name~=definition.name or effect.presenceEvaluated~=true
            or type(effect.instances)~='table' then return false end
        if definition.id~='word' then
            if effect.present~=false or #effect.instances~=0 then return false end
        else
            if effect.present~=true or #effect.instances==0 then return false end
            local indices={}
            for _,instance in ipairs(effect.instances) do
                if type(instance)~='table' then return false end
                local source=instance.sourceAPI
                if not finite(instance.index) or instance.index<0 or instance.index%1~=0
                    or not finite(evidence.modifierCount) or instance.index>=evidence.modifierCount
                    or indices[instance.index] or not instance.nameAPI or instance.nameAPI.evaluated~=true
                    or instance.durationKnown~=true or not instance.durationAPI or instance.durationAPI.evaluated~=true
                    or not finite(instance.remaining) or instance.remaining<0 and instance.remaining~=-1
                    or instance.ownership~='unknown' or instance.ownershipKnown~=false
                    or type(source)~='table' or source.evaluated~=false
                    or source.reason~='missing-method' or source.methodType~='nil' then return false end
                indices[instance.index]=true
            end
        end
    end
    return true
end

-- Resource admission is deliberately weaker than the strict safety certificate.
-- This function reads evidence only; it cannot refresh or manufacture a permit.
function M.AllowsResourceAdmission(evidence,now)
    if type(evidence)~='table' or not finite(now) or evidence.observedAt~=now then return false,'effects-not-current' end
    if evidence.evaluated==true and (evidence.kind=='none' or evidence.kind=='friendly-only') then
        return true,'covered-effects'
    end
    if evidence.kind~='ownership-unknown' or not missingWordSourceOnly(evidence) then return false,'effects-uncovered' end
    local admission=evidence.legacyResourceAdmission
    if type(admission)~='table' or admission.actor~=evidence.actor or admission.observedAt~=now
        or admission.basis~=legacyWordBasis or admission.evaluated~=true
        or type(admission.recentHeroDamage)~='boolean' then return false,'legacy-admission-unknown' end
    if admission.recentHeroDamage then return false,'legacy-recent-hero-damage' end
    return true,legacyWordBasis
end

function M.Observe(bot,now)
    local result={actor=bot,observedAt=now,evaluated=false,kind='observation-unknown',
        effects={},reasons={},scope='recognized-self-effects-only',
        observationKnown=true,ownershipKnown=true,activeCount=0,
        hasConfirmedHostile=false,hasOwnershipUnknown=false}
    local reasons,byName={},{}
    local function reason(code)
        if not reasons[code] then reasons[code]=true;result.reasons[#result.reasons+1]=code end
    end
    local function observationUnknown(code)
        result.observationKnown=false;reason(code)
    end
    local function ownershipUnknown(code)
        result.ownershipKnown=false;result.hasOwnershipUnknown=true;reason(code)
    end
    local function finish()
        if not result.observationKnown then result.kind='observation-unknown'
        elseif result.hasConfirmedHostile then result.kind='hostile-unquantified'
        elseif not result.ownershipKnown then result.kind='ownership-unknown'
        elseif result.activeCount>0 then result.kind='friendly-only'
        else result.kind='none' end
        result.evaluated=result.observationKnown and result.ownershipKnown
        -- Stable, whitespace-free, bounded log material. Per-call failures are
        -- retained separately in their API evidence rather than interpolated.
        local codes={}
        for i=1,math.min(6,#result.reasons) do codes[#codes+1]=result.reasons[i] end
        result.summary=(result.kind..';active='..result.activeCount
            ..';observed='..tostring(result.observationKnown)
            ..';owned='..tostring(result.ownershipKnown)
            ..';reasons='..(#codes>0 and table.concat(codes,',') or 'none')):sub(1,512)
        local function show(value)
            if value==nil then return '-' end
            if type(value)=='number' then return string.format('%.6g',value) end
            return tostring(value)
        end
        local admission=result.legacyResourceAdmission
        local legacy=admission and ('e'..show(admission.evaluated)..',hurt'..show(admission.recentHeroDamage)
            ..',api'..show(admission.recentHeroDamageAPI and (admission.recentHeroDamageAPI.reason or admission.recentHeroDamageAPI.resultType))) or '-'
        local details={'scan='..show(result.indexEvaluated),'actorTeam='..show(result.actorTeam),'legacy='..legacy}
        for _,effect in ipairs(result.effects) do
            if effect.id~='word' then
                local first=effect.instances[1]
                details[#details+1]=effect.id..'=p'..show(effect.present)..',n'..#effect.instances
                    ..',d'..show(first and first.durationKnown)..'/'..show(first and first.remaining)
            else
                details[#details+1]='word=p'..show(effect.present)..',n'..#effect.instances..',shown'..math.min(3,#effect.instances)
                for i=1,math.min(3,#effect.instances) do
                    local instance=effect.instances[i]
                    local s,c,t=instance.sourceAPI,instance.casterAPI,instance.teamAPI
                    details[#details+1]='w'..i..'=i'..instance.index
                        ..',d'..show(instance.durationKnown)..'/'..show(instance.remaining)
                        ..',s'..show(s and s.evaluated)..'/'..show(s and s.methodType)..'/'..show(s and s.resultType)
                        ..',c'..show(c and c.evaluated)..'/'..show(c and c.resultType)
                        ..',t'..show(t and t.evaluated)..'/'..show(instance.sourceTeam)
                end
            end
        end
        result.apiSummary=table.concat(details,';'):sub(1,700)
        return result
    end
    if not handle(bot) then observationUnknown('actor-invalid');return finish() end
    if not finite(now) then observationUnknown('clock-invalid');return finish() end

    for _,definition in ipairs(effects) do
        local effect={id=definition.id,name=definition.name,instances={}}
        result.effects[#result.effects+1]=effect;byName[effect.name]=effect
        local present,proof=call(bot,'HasModifier',effect.name)
        effect.presenceAPI=proof
        effect.presenceEvaluated=proof.evaluated and type(present)=='boolean'
        if not effect.presenceEvaluated then
            observationUnknown(effect.id..'-presence-'..(proof.reason or 'invalid-value'))
        else
            effect.present=present
            if present then
                result.activeCount=result.activeCount+1
                if effect.id~='word' then
                    effect.ownership='hostile';effect.ownershipKnown=true
                    effect.ownershipBasis='recognized-hostile-effect'
                    result.hasConfirmedHostile=true
                end
            end
        end
    end
    -- No recognized active effect needs no index/duration/source probe. In
    -- particular, absent Word never queries source ability/caster/team APIs.
    if result.activeCount==0 then return finish() end

    local count,countProof=call(bot,'NumModifiers')
    result.modifierCountAPI=countProof
    -- Operational loop bound, not a tactical threshold. An invalid count is
    -- explicitly unobserved; it never becomes an empty modifier collection.
    if not countProof.evaluated or not finite(count) or count<0 or count%1~=0 or count>256 then
        observationUnknown('modifier-count-'..(countProof.reason or 'invalid-value'));return finish()
    end
    result.modifierCount=count
    result.indexEvaluated=true
    for index=0,count-1 do
        local name,nameProof=call(bot,'GetModifierName',index)
        if not nameProof.evaluated or type(name)~='string' then
            result.indexEvaluated=false
            observationUnknown('modifier-name-'..(nameProof.reason or 'invalid-value'))
            result.nameErrors=result.nameErrors or {}
            result.nameErrors[#result.nameErrors+1]={index=index,api=nameProof}
        else
            local effect=byName[name]
            if effect then
                local instance={index=index,nameAPI=nameProof}
                effect.instances[#effect.instances+1]=instance
                if effect.present~=true then observationUnknown(effect.id..'-presence-index-mismatch') end
                local duration,durationProof=call(bot,'GetModifierRemainingDuration',index)
                instance.durationAPI=durationProof
                instance.durationKnown=durationProof.evaluated and finite(duration) and (duration>=0 or duration==-1)
                if instance.durationKnown then instance.remaining=duration;instance.permanent=duration==-1
                else observationUnknown(effect.id..'-duration-'..(durationProof.reason or 'invalid-value')) end
            end
        end
    end
    for _,effect in ipairs(result.effects) do
        if effect.present and #effect.instances==0 then observationUnknown(effect.id..'-index-missing') end
    end

    local word=byName.modifier_warlock_shadow_word
    if not word.present or #word.instances==0 then return finish() end
    local team,teamProof=call(bot,'GetTeam')
    result.actorTeamAPI=teamProof
    result.actorTeamKnown=teamProof.evaluated and (team==2 or team==3)
    if result.actorTeamKnown then result.actorTeam=team
    else observationUnknown('actor-team-'..(teamProof.reason or 'invalid-value')) end
    local allFriendly,wordHostile=true,false
    for _,instance in ipairs(word.instances) do
        local ability,sourceProof=call(bot,'GetModifierSourceAbility',instance.index)
        instance.sourceAPI=sourceProof
        local owner,ownerProof,sourceTeam,sourceTeamProof
        if sourceProof.evaluated and handle(ability) then
            owner,ownerProof=call(ability,'GetCaster');instance.casterAPI=ownerProof
            if ownerProof.evaluated and handle(owner) then
                sourceTeam,sourceTeamProof=call(owner,'GetTeam');instance.teamAPI=sourceTeamProof
            end
        end
        instance.ownershipKnown=result.actorTeamKnown and sourceTeamProof~=nil
            and sourceTeamProof.evaluated and (sourceTeam==2 or sourceTeam==3) or false
        if instance.ownershipKnown then
            instance.sourceTeam=sourceTeam
            instance.ownership=sourceTeam==team and 'friendly' or 'hostile'
            if instance.ownership=='hostile' then result.hasConfirmedHostile=true;wordHostile=true;allFriendly=false end
        else
            instance.ownership='unknown';allFriendly=false
            local why=not result.actorTeamKnown and 'actor-team-unknown'
                or not sourceProof.evaluated and 'source-'..(sourceProof.reason or 'unknown')
                or not handle(ability) and 'source-invalid-handle'
                or not ownerProof.evaluated and 'caster-'..(ownerProof.reason or 'unknown')
                or not handle(owner) and 'caster-invalid-handle'
                or not sourceTeamProof.evaluated and 'team-'..(sourceTeamProof.reason or 'unknown')
                or 'team-invalid-value'
            ownershipUnknown('word-'..why)
        end
    end
    word.ownershipKnown=allFriendly or not result.hasOwnershipUnknown
    word.ownership=allFriendly and 'friendly' or wordHostile and 'hostile' or 'unknown'
    if missingWordSourceOnly(result) then
        -- The R186 build omits this source method. Restore only its old public
        -- two-second resource guard, without changing unknown Word ownership.
        local recent,proof=call(bot,'WasRecentlyDamagedByAnyHero',2)
        local admission={actor=bot,observedAt=now,basis=legacyWordBasis,
            evaluated=proof.evaluated and type(recent)=='boolean',recentHeroDamageAPI=proof}
        if admission.evaluated then admission.recentHeroDamage=recent end
        result.legacyResourceAdmission=admission
    end
    return finish()
end

return M
