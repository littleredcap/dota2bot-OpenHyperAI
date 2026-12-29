----------------------------------------------------------------------------------------------------
--- The Creation Come From: BOT EXPERIMENT Credit:FURIOUSPUPPY
--- BOT EXPERIMENT Author: Arizona Fauzie
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=837040016
--- Refactor: 决明子 Email: dota2jmz@163.com 微博@Dota2_决明子
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1573671599
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1627071163
----------------------------------------------------------------------------------------------------


local J = {}


local sDota2Version= '7.33'
local sDebugVersion= '20230423ver1.9'
local bDebugMode = ( 1 == 10 )
local bDebugTeam = ( GetTeam() == TEAM_RADIANT )
local sDebugHero = 'npc_dota_hero_luna'
local tAllyIDList = GetTeamPlayers( GetTeam() )
local tAllyHeroList = {}
local tAllyHumanList = {}
local nAllyTotalKill = 0
local nAllyAverageLevel = 1
local tEnemyIDList = GetTeamPlayers( GetOpposingTeam() )
local tEnemyHeroList = {}
local tEnemyHumanList = {}
local nEnemyTotalKill = 0
local nEnemyAverageLevel = 1


local RB = Vector( -7175, -6670, 385 )
local DB = Vector( 7025, 6450, 385 )
local fKeepManaPercent = 0.39


for i, id in pairs( tAllyIDList )
do

	local bHuman = not IsPlayerBot( id )
	local hHero = GetTeamMember( i )

	if hHero ~= nil
	then
		if bHuman then table.insert( tAllyHumanList, hHero ) end
		table.insert( tAllyHeroList, hHero )
	end

end


J.Site = require( GetScriptDirectory()..'/FunLib/aba_site' )
J.Item = require( GetScriptDirectory()..'/FunLib/aba_item' )
J.Buff = require( GetScriptDirectory()..'/FunLib/aba_buff' )
J.Role = require( GetScriptDirectory()..'/FunLib/aba_role' )
J.Skill = require( GetScriptDirectory()..'/FunLib/aba_skill' )
J.Chat = require( GetScriptDirectory()..'/FunLib/aba_chat' )


if bDebugTeam
then
	print( GetTeam()..': Function Init Successful!' )
end



function J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, sBuyList, sSellList )

	local bot = GetBot()

	if J.Role.IsUserHero() 
	then

		local sBotDir = J.Chat.GetHeroDirName( bot )
		
		if J.Chat.GetNormName(bot) == '力丸'  --修复力丸的错误路径
			and xpcall( function( loadDir ) require( loadDir ) end, function( err ) print( err ) end, sBotDir ) == false
		then sBotDir = sBotDir..' '	end

		if xpcall( function( loadDir ) require( loadDir ) end, function( err ) print( err ) end, sBotDir )
		then
			local BotSet = require( sBotDir )
			if J.Chat.GetRawGameWord( BotSet['ShiFouShengXiao'] ) == true
			then
				nAbilityBuildList = BotSet['JiNeng']
				nTalentBuildList = J.Chat.GetTalentBuildList( BotSet['TianFu'] )
				sBuyList = J.Chat.GetItemBuildList( BotSet['ChuZhuang'] )
				sSellList = J.Chat.GetItemBuildList( BotSet['GuoDuZhuang'] )
				if J.Chat.GetRawGameWord( BotSet['ShiFouDaFuZhu'] ) == true
				then J.Role.SetUserSup( bot ) end
			end
		end

	end

	return nAbilityBuildList, nTalentBuildList, sBuyList, sSellList

end


local tInitList = {}
function J.PrintInitMessage( sFlag, sMessage )

	local bot = GetBot()

	if not J.IsDebugHero( bot ) or tInitList[sFlag] ~= nil then return end

	tInitList[sFlag] = true

	local botName = string.gsub( string.sub( bot:GetUnitName(), 15 ), '_', '' )

	print( 'A Beginner AI '..string.sub( botName, 1, 4 )..': '..string.sub( sFlag, 1, 5 )..' with '..sMessage..' init successful!' )

end


function J.IsDebugHero( bot )

	return bDebugMode
			and bDebugTeam
			and bot:GetUnitName() == sDebugHero

end

function J.HasQueuedAction( bot )

	if bot ~= GetBot() 
	then
		return false 
	end
	
	return bot:NumQueuedActions() > 0
	
end

-- A current ability handle alone is not a perpetual movement lock.
-- Keep native casting/using/channeling and a positively observed own cast
-- phase. An unavailable phase query supplies no extra commitment claim.
function J.HasAbilityCommitment(bot)
    if bot:IsCastingAbility() or bot:IsUsingAbility() or bot:IsChanneling() then return true end
    local ability=bot:GetCurrentActiveAbility()
    if not ability then return false end
    local ok,phase=pcall(function()return ability:IsInAbilityPhase()end)
    return ok and phase==true
end

function J.CanNotUseAction( bot, ignoreQueuedActions )

	return not bot:IsAlive()
			or ( not ignoreQueuedActions and J.HasQueuedAction( bot ) )
			or bot:IsInvulnerable()
			or bot:IsCastingAbility()
			or bot:IsUsingAbility()
			or bot:IsChanneling()
			or bot:IsStunned()
			or bot:IsNightmared()
			or bot:HasModifier( 'modifier_item_forcestaff_active' )
			or bot:HasModifier( 'modifier_phantom_lancer_phantom_edge_boost' )

end

-- Public observations for one stationary-action admission boundary. Active
-- fields survive caster fog only through values already observed while visible.
local groundDamage = {
    {"modifier_sniper_shrapnel_slow", "sniper_shrapnel", "shrapnel_damage"},
    {"modifier_viper_nethertoxin", "viper_nethertoxin", "max_damage"},
    {"modifier_jakiro_macropyre_burn", "jakiro_macropyre", "damage"},
    {"modifier_warlock_golem_permanent_immolation_debuff", "warlock_golem_permanent_immolation", "aura_damage"},
}
-- Shadow Word shares a modifier for healing and harm. R304 proved that a
-- visible enemy cast can expose its ability while GetAbilityTarget is nil.
-- This observer owns no actions: known effects and possible effects remain
-- separate, bounded by visible cast evidence and our own modifier lifetime.
local wordModifier = "modifier_warlock_shadow_word"
local function readWordModifiers(unit)
    local count,remaining=0,nil
    for index=0,unit:NumModifiers()-1 do
        if unit:GetModifierName(index)==wordModifier then
            count=count+1
            local duration=unit:GetModifierRemainingDuration(index)
            if duration>=0 then remaining=math.max(remaining or 0,duration) end
        end
    end
    if unit:HasModifier(wordModifier) and count==0 then count=1 end
    return count,remaining
end

-- Cross-observation source identity. API tables can change even for one
-- unchanged visible entity. Only proved primary bodies share a key;
-- multiple/unknown bodies remain instances. Cached lookups read no unit data.
local function visibleSourceIdentity(unit,suspicious)
    local player,name,team=unit:GetPlayerID(),unit:GetUnitName(),unit:GetTeam()
    if type(player)~="number" or player~=player or player%1~=0 then player=nil end
    if not suspicious and player~=nil and player>=0
        and type(team)=="number" and team>=0 and team%1==0
        and type(name)=="string" and string.find(name,"^npc_dota_hero_")
        and name~="npc_dota_hero_meepo" and name~="npc_dota_hero_monkey_king"
        and not unit:IsIllusion() and not unit:HasModifier("modifier_arc_warden_tempest_double") then
        return "primary:"..tostring(team)..":"..tostring(player)..":"..name,player,name
    end
    return unit,player,name
end

-- Only an unambiguous visible primary body may supersede its player's
-- unseen-location hint. Reuse the same identity rules as other observers;
-- clones and multiple-body heroes must not hide an unobserved main body.
function J.GetVisiblePrimaryPlayerID(unit)
    if not J.IsValidHero(unit) then return nil end
    local identity,player=visibleSourceIdentity(unit,J.IsSuspiciousIllusion(unit))
    if type(identity)=="string" then return player end
end

local function publicSourceState(bot)
    local at=DotaTime()
    local state=bot.publicSourceIdentity
    if not state or at<state.at then
        state={at=at,units=setmetatable({},{__mode="k"}),known={},ambiguous={}}
        bot.publicSourceIdentity=state
    end
    state.at=at
    return state
end

function J.GetObservedSourceKey(bot,source)
    local state=bot and bot.publicSourceIdentity
    local observation=state and state.units[source]
    local identity=observation and observation.identity
    if identity~=nil and not state.ambiguous[identity] then return identity end
    return source
end

local function readVisibleSource(source)
    if source==nil or source:IsNull() or not source:CanBeSeen() or not source:IsHero() then return nil end
    local suspicious=source:IsAlive() and J.IsSuspiciousIllusion(source) or false
    local identity,player,name=visibleSourceIdentity(source,suspicious)
    return {identity=type(identity)=="string" and identity or nil,player=player,name=name}
end

local function registerPublicSources(bot,lists)
    local state=publicSourceState(bot)
    local entries,counts={},{}
    for _,list in ipairs(lists) do
        for _,source in pairs(list) do
            if entries[source]==nil then
                local observation=readVisibleSource(source)
                if observation then
                    entries[source]=observation
                    local identity=observation.identity
                    if identity then counts[identity]=(counts[identity] or 0)+1 end
                end
            end
        end
    end
    for identity,n in pairs(counts) do
        if n>1 then state.ambiguous[identity]=true end
        if not state.ambiguous[identity] then state.known[identity]=true end
    end
    for source,observation in pairs(entries) do state.units[source]=observation end
    -- GetBot is the known own body, not an additional catalogue entry.
    local own=readVisibleSource(bot)
    if own then
        state.units[bot]=own
        if own.identity and not state.ambiguous[own.identity] then state.known[own.identity]=true end
    end
end

-- A target/projectile can expose another wrapper of an already witnessed
-- body. It may join a proved identity, never certify a new missing source.
local function observePublicAlias(bot,source)
    local state=bot.publicSourceIdentity
    if state then
        local observation=readVisibleSource(source)
        if observation then
            if not observation.identity or not state.known[observation.identity]
                or state.ambiguous[observation.identity] then observation.identity=nil end
            state.units[source]=observation
        end
    end
    return J.GetObservedSourceKey(bot,source)
end

local function samePublicSource(bot,a,b)
    return a==b or (a~=nil and b~=nil
        and J.GetObservedSourceKey(bot,a)==J.GetObservedSourceKey(bot,b))
end

local function hasOwnAttackTarget(bot,source)
    local target=source:GetAttackTarget()
    if target==bot then return true end
    if target==nil then return false end
    if not bot.publicSourceIdentity then registerPublicSources(bot,{}) end
    observePublicAlias(bot,target)
    return samePublicSource(bot,target,bot)
end

local function wordEffectBudget(bot,horizon)
    local at=DotaTime()
    local count,remaining=readWordModifiers(bot)
    local state=bot.publicWordEffects or {effects={},pending={},casts={}}
    bot.publicWordEffects=state
    local previous=state.observation
    if previous and at<previous.at then
        state={effects={},pending={},casts={}};bot.publicWordEffects=state;previous=nil
    end
    for source,effect in pairs(state.effects) do
        effect.budgeted=false;effect.budgetedDamage=0
        if count==0 or at>=effect.expires then state.effects[source]=nil
        elseif previous~=nil and count<previous.count then
            -- The public name does not identify which caster was dispelled.
            -- Do not let a lost healing instance certify the remaining one.
            if effect.hostile then effect.possible=true else state.effects[source]=nil end
        end
    end
    local seen={}
    local lists={GetUnitList(UNIT_LIST_ENEMY_HEROES) or {},GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}}
    registerPublicSources(bot,lists)
    for _,list in ipairs(lists) do
        for _,source in pairs(list) do
            local key=J.GetObservedSourceKey(bot,source)
            if source~=nil and not seen[key] and not source:IsNull() and source:CanBeSeen()
                and source:IsAlive() and source:IsHero() and not source:IsIllusion() then
                seen[key]=true
                local ability=source:GetCurrentActiveAbility()
                local casting=ability~=nil and ability:GetName()=="warlock_shadow_word" and ability:IsTrained()
                    and (source:IsUsingAbility() or source:IsCastingAbility())
                local last=state.casts[key]
                if casting then
                    local target=source:GetAbilityTarget()
                    observePublicAlias(bot,target)
                    local hostile=source:GetTeam()~=bot:GetTeam()
                    local possible=target==nil and hostile
                        and GetUnitToUnitDistance(source,bot)<=ability:GetCastRange()+ability:GetAOERadius()+32
                    if samePublicSource(bot,target,bot) or possible then
                        local phase=ability:IsInAbilityPhase()
                        if last==nil or not last.active or at-last.at>0.75 then
                            local fresh=previous~=nil and at-previous.at<=0.75
                            state.pending[key]={at=at,ready=at+(phase and ability:GetCastPoint() or 0),
                                deadline=at+ability:GetCastPoint()+0.75,hostile=hostile,possible=possible,
                                finished=not phase,
                                dps=ability:GetSpecialValueFloat("damage")*(1+source:GetSpellAmp()),
                                duration=ability:GetSpecialValueFloat("duration"),name=source:GetUnitName(),
                                radius=math.max(0,ability:GetSpecialValueFloat("spell_aoe")),
                                baseCount=fresh and previous.count or count,
                                baseExpiry=fresh and previous.expiry or (remaining~=nil and at+remaining or nil)}
                        elseif state.pending[key]~=nil and not phase then state.pending[key].finished=true end
                        local effect=state.effects[key]
                        if effect~=nil and samePublicSource(bot,target,bot) and not phase and at-effect.castAt<=1 then effect.possible=false end
                    end
                end
                state.casts[key]={active=casting,at=at}
            end
        end
    end
    for source,pending in pairs(state.pending) do
        if at>pending.deadline then state.pending[source]=nil
        else
            local refreshed=remaining~=nil and pending.baseExpiry~=nil and at+remaining>pending.baseExpiry+0.2
            local newEffect=count>pending.baseCount or refreshed
            local knownPostCast=not pending.possible and pending.finished
            if count>0 and at>=pending.ready and (newEffect or knownPostCast) then
                local duration=math.min(pending.duration,remaining or pending.duration)
                local effect={hostile=pending.hostile,possible=pending.possible or not pending.finished,
                    dps=pending.dps,expires=at+duration,name=pending.name,budgeted=false,castAt=pending.at,radius=pending.radius}
                state.effects[source]=effect
                state.pending[source]=nil
                if bot.xingyiLaneSafetyTrace==true then
                    local times=state.traceTimes or {};state.traceTimes=times
                    if times[source]==nil or at-times[source]>=1 then
                        times[source]=at
                        print(string.format("[XY dot] t=%.3f hero=%s caster=%s result=%s dps=%.1f remaining=%.2f count=%d",
                            at,bot:GetUnitName(),pending.name,effect.possible and (pending.hostile and "possible-hostile" or "possible-friendly")
                                or (pending.hostile and "known-hostile" or "known-friendly"),pending.dps,duration,count))
                    end
                end
            end
        end
    end
    for source,cast in pairs(state.casts) do if at-cast.at>20 then state.casts[source]=nil end end
    state.observation={at=at,count=count,expiry=remaining~=nil and at+remaining or nil}
    local result={known=0,possible=0,unknown=false,count=count,friendly=false,radius=0}
    local knownCount,candidates,records,hasHostile=0,{},{},false
    for _,effect in pairs(state.effects) do
        local duration=math.min(horizon,math.max(0,effect.expires-at),remaining or horizon)
        local damage=bot:GetActualIncomingDamage(effect.dps*duration,DAMAGE_TYPE_MAGICAL)
        records[#records+1]={effect=effect,damage=effect.hostile and damage or 0}
        hasHostile=hasHostile or effect.hostile
        if effect.possible then
            if effect.hostile then candidates[#candidates+1]={effect=effect,damage=damage} end
        else
            knownCount=knownCount+1
            if effect.hostile then
                result.known=result.known+damage;effect.budgeted=true;effect.budgetedDamage=damage
                if duration>0 then result.radius=math.max(result.radius,effect.radius or 0) end
            else result.friendly=true end
        end
    end
    local slots=math.max(0,count-knownCount)
    if #records>count and count>0 and hasHostile then
        -- Multiple compatible applications cannot certify which instance
        -- remains. In particular, a healing record must not hide plausible
        -- harm after a same-name refresh. Bound the number of active effects.
        result.known=0;result.radius=0;knownCount=0;slots=count;candidates={}
        for _,record in ipairs(records) do
            record.effect.budgeted=false;record.effect.budgetedDamage=0
            if record.effect.hostile then candidates[#candidates+1]=record end
        end
    end
    table.sort(candidates,function(a,b)return a.damage>b.damage end)
    for index=1,math.min(slots,#candidates) do
        local candidate=candidates[index]
        result.possible=result.possible+candidate.damage;candidate.effect.budgeted=true;candidate.effect.budgetedDamage=candidate.damage
        if candidate.damage>0 then result.radius=math.max(result.radius,candidate.effect.radius or 0) end
    end
    result.unknown=slots>0
    return result
end


-- Only unowned ordinary lane creeps are a known non-breaking Salve source.
-- Summons, controlled creeps, Roshan and unknown owners stay conservative.
local function isUnownedLaneCreep(unit)
    local name=unit:GetUnitName()
    return (string.find(name,"npc_dota_creep_goodguys_",1,true)==1
            or string.find(name,"npc_dota_creep_badguys_",1,true)==1)
        and not unit:IsHero() and unit:GetPlayerID()==-1
end

J.IsUnownedLaneCreep = isUnownedLaneCreep

-- One observation time per actual public source. Updating another source
-- must neither forget an unseen hazard nor renew its qualification deadline.
local function rememberTeleportHazards(bot,sources)
    local at=DotaTime()
    local observations=bot.publicTeleportAdmission or {}
    for source,observedAt in pairs(observations) do
        if observedAt>at then observations[source]=nil end
    end
    for source in pairs(sources) do observations[J.GetObservedSourceKey(bot,source)]=at end
    bot.publicTeleportAdmission=next(observations)~=nil and observations or nil
end

-- The target receives this public mark before the projectile is launched.
-- A visible source must still be in the matching ability phase. The bot API
-- can omit the target handle, so infer the source only when it is unique.
local function observeAssassinateAim(bot, enemies)
    local found, exact, ambiguous = nil, false, false
    if bot:HasModifier("modifier_sniper_assassinate") then
        for _, source in pairs(enemies) do
            if source ~= nil and not source:IsNull() and source:CanBeSeen()
                and J.IsValidHero(source) and not J.IsSuspiciousIllusion(source) then
                local ability = source:GetCurrentActiveAbility()
                if ability and ability:GetName() == "sniper_assassinate" and ability:IsInAbilityPhase() then
                    local target = source:GetAbilityTarget()
                    observePublicAlias(bot,target)
                    if samePublicSource(bot,target,bot) then
                        -- Prefer the explicit target when the engine supplies it.
                        found, exact = {source=source, ability=ability}, true
                        break
                    elseif target == nil then
                        if found then ambiguous = true end
                        found = {source=source, ability=ability}
                    end
                end
            end
        end
    end
    if not found or (ambiguous and not exact) then
        bot.publicAimedCast = nil
        return nil
    end
    found.abilityName,found.abilityLevel=found.ability:GetName(),found.ability:GetLevel()
    local at = DotaTime()
    local firstSeen = at
    local previous = bot.publicAimedCast
    if previous and samePublicSource(bot,previous.source,found.source)
        and previous.abilityName==found.abilityName and previous.abilityLevel==found.abilityLevel
        and at >= previous.seenAt and at - previous.seenAt <= 0.5 then
        firstSeen = previous.firstSeen
    end
    found.firstSeen, found.seenAt = firstSeen, at
    bot.publicAimedCast = found
    return found
end

-- These direct controls have a single ordinary charge in the validated data.
-- A witnessed release supports a conservative estimate of the next cast.
local observedInterruptSkills = {
    dragon_knight_dragon_tail = "stun", skeleton_king_hellfire_blast = "stun",
    shadow_shaman_voodoo = "hex", lion_voodoo = "hex", shadow_shaman_shackles = "channel",
}
local controlRefreshItems = {"item_refresher", "item_refresher_shard", "item_ex_machina"}

-- Optional bounded probes. This private diagnostic state never changes the
-- control observer, its cooldown estimates, any task or an action queue.
local function controlInputProbe(fn)
    local ok,value=pcall(fn)
    if not ok then return "error" end
    return value
end
local function controlInputText(value)
    if value==nil then return "none" end
    if type(value)=="number" then
        if value~=value or value==math.huge or value==-math.huge then return "none" end
        return string.format("%.3f",value)
    end
    return tostring(value):gsub("%s","_")
end
function J.TraceControlInputs(bot,stage,context)
    if bot.xingyiControlInputTrace~=true then return end
    local at=DotaTime()
    if at<0 or at>600 then return end
    local state=bot.publicControlInputTrace
    if not state or at<state.at then state={at=at,emitted=0,stages={}};bot.publicControlInputTrace=state end
    state.at=at
    if state.emitted>=2400 then return end
    local ss=state.stages[stage] or {sources={}}
    state.stages[stage]=ss
    local engineStun=controlInputProbe(function()return bot:IsStunned()end)
    local modifierStun=controlInputProbe(function()return bot:HasModifier("modifier_stunned")end)
    local edge=ss.engineStun~=engineStun or ss.modifierStun~=modifierStun
    local gap=ss.calledAt and at-ss.calledAt or nil
    ss.calledAt=at
    if ss.sampledAt and at-ss.sampledAt<.05 and not edge then return end
    ss.sampledAt,ss.engineStun,ss.modifierStun=at,engineStun,modifierStun
    context=context or {}
    local model=context.state or bot.publicInterruptCasts or {sources={}}
    local enemies=context.enemies or controlInputProbe(function()return GetUnitList(UNIT_LIST_ENEMY_HEROES)end)
    local projectiles=context.projectiles or controlInputProbe(function()return bot:GetIncomingTrackingProjectiles()end)
    local enemyListType,projectileListType=type(enemies),type(projectiles)
    if type(enemies)~="table" then enemies={} end
    if type(projectiles)~="table" then projectiles={} end
    local relevantSource=false
    local function emit(extra)
        if state.emitted>=2400 then return end
        local fields={
            {"t",at},{"stage",stage},{"hero",controlInputProbe(function()return bot:GetUnitName()end)},
            {"callbackGap",gap},{"engineStunned",engineStun},{"modifierStunnedProbe",modifierStun},
            {"modifierStunnedUsed",context.stunned},{"modelDt",context.elapsed},{"fresh",context.fresh},
            {"justStunned",context.justStunned},{"modelAt",model.sampledAt},{"previousStun",model.stunned},
            {"enemyListType",enemyListType},{"projectileListType",projectileListType},
            {"channeling",controlInputProbe(function()return bot:IsChanneling()end)},
            {"using",controlInputProbe(function()return bot:IsUsingAbility()end)},
            {"casting",controlInputProbe(function()return bot:IsCastingAbility()end)},
            {"queued",controlInputProbe(function()return bot:NumQueuedActions()end)}}
        for _,field in ipairs(extra)do fields[#fields+1]=field end
        local parts={"[XY control-input]"}
        for _,field in ipairs(fields)do parts[#parts+1]=field[1].."="..controlInputText(field[2])end
        state.emitted=state.emitted+1
        pcall(print,table.concat(parts," "))
    end
    for _,enemy in pairs(enemies)do
        if enemy~=nil and controlInputProbe(function()return not enemy:IsNull() and enemy:CanBeSeen()end)==true
            and controlInputProbe(function()return J.IsValidHero(enemy) and not J.IsSuspiciousIllusion(enemy)end)==true then
            local distance=controlInputProbe(function()return GetUnitToUnitDistance(bot,enemy)end)
            if type(distance)=="number" and distance<=1600 then
                relevantSource=true
                local key=J.GetObservedSourceKey(bot,enemy)
                local previous=ss.sources[key] or {}
                local mana=controlInputProbe(function()return enemy:GetMana()end)
                local active=controlInputProbe(function()return enemy:GetCurrentActiveAbility()end)
                local activeName=active and controlInputProbe(function()return active:GetName()end) or "none"
                local phase=active and controlInputProbe(function()return active:IsInAbilityPhase()end) or false
                local missiles={}
                for _,p in pairs(projectiles)do
                    if samePublicSource(bot,p.caster,enemy) and not p.is_attack and p.ability~=nil then
                        missiles[#missiles+1]=controlInputText(controlInputProbe(function()return p.ability:GetName()end))
                    end
                end
                table.sort(missiles);local flying=table.concat(missiles,",")
                local changed=previous.active~=activeName or previous.phase~=phase or previous.flying~=flying
                local manaChanged=type(mana)=="number" and type(previous.mana)=="number" and math.abs(mana-previous.mana)>=5
                local heartbeat=engineStun==true and .1 or 2.0
                local need=not previous.printedAt or at-previous.printedAt>=heartbeat or changed or manaChanged
                    or edge or (gap and gap>.3) or context.justStunned==true
                previous.mana,previous.active,previous.phase,previous.flying=mana,activeName,phase,flying
                ss.sources[key]=previous
                if need then
                    previous.printedAt=at
                    local history=(model.sources or {})[key] or {}
                    local span=type(context.elapsed)=="number" and context.elapsed>0 and context.elapsed<=.3
                        and context.elapsed+.04 or .35
                    local target=controlInputProbe(function()return enemy:GetAbilityTarget()end)
                    local targetKind=target=="error" and "error" or (samePublicSource(bot,target,bot) and "self" or (target==nil and "none" or "other"))
                    local common={
                        {"source",controlInputProbe(function()return enemy:GetUnitName()end)},{"distanceProbe",distance},
                        {"manaMethodType",type(enemy.GetMana)},{"manaProbe",mana},{"historyMana",history.mana},
                        {"historyAt",history.sampledAt},{"regenMethodType",type(enemy.GetManaRegen)},
                        {"regenProbe",controlInputProbe(function()return enemy:GetManaRegen()end)},
                        {"activeProbe",activeName},{"phaseProbe",phase},{"targetProbe",targetKind},
                        {"sourceUsingProbe",controlInputProbe(function()return enemy:IsUsingAbility()end)},
                        {"sourceCastingProbe",controlInputProbe(function()return enemy:IsCastingAbility()end)},
                        {"damage015Probe",controlInputProbe(function()return bot:WasRecentlyDamagedByHero(enemy,.15)end)},
                        {"damageSpan",span},{"damageSpanProbe",controlInputProbe(function()return bot:WasRecentlyDamagedByHero(enemy,span)end)},
                        {"incomingProbe",flying},{"findItemMethodType",type(enemy.FindItemSlot)}}
                    for _,name in ipairs(controlRefreshItems)do
                        common[#common+1]={name.."SlotProbe",controlInputProbe(function()return enemy:FindItemSlot(name)end)}
                    end
                    local found=false
                    for slot=0,5 do
                        local ability=controlInputProbe(function()return enemy:GetAbilityInSlot(slot)end)
                        local name=ability and controlInputProbe(function()return ability:GetName()end)
                        if observedInterruptSkills[name] then
                            found=true;local row={};for _,v in ipairs(common)do row[#row+1]=v end
                            for _,v in ipairs({{"control",name},{"slot",slot},
                                {"levelProbe",controlInputProbe(function()return ability:GetLevel()end)},
                                {"trainedProbe",controlInputProbe(function()return ability:IsTrained()end)},
                                {"castPointProbe",controlInputProbe(function()return ability:GetCastPoint()end)},
                                {"costProbe",controlInputProbe(function()return ability:GetManaCost()end)},
                                {"baseCooldownProbe",controlInputProbe(function()return ability:GetCooldown()end)},
                                {"rangeProbe",controlInputProbe(function()return ability:GetCastRange()end)}})do row[#row+1]=v end
                            emit(row)
                        end
                    end
                    if not found then common[#common+1]={"control","none"};emit(common)end
                end
            end
        end
    end
    if not relevantSource and (edge or not ss.emptyPrintedAt or at-ss.emptyPrintedAt>=2 or (gap and gap>.3)) then
        ss.emptyPrintedAt=at;emit({{"source","none"},{"control","none"}})
    end
end

local function hasVisibleControlRefresh(enemy)
    if type(enemy.FindItemSlot) ~= "function" then return false end
    for _, name in ipairs(controlRefreshItems) do
        local slot = enemy:FindItemSlot(name)
        if type(slot) == "number" and slot >= 0 then return true end
    end
    return false
end

-- Public base durations from Valve build7026 / Source11333096. Enemy
-- GetCooldown can return -1 even while every cast observation is valid.
-- This is static spell data, not a read of enemy cooldown remaining.
-- CRC/hash provenance: docs/evidence/control-public-definitions-7026.json.
local publicSpellCooldowns = {
    -- Valve 7029 Breathe Fire. Damage only, never a channel interrupt.
    dragon_knight_breathe_fire = {owner="npc_dota_hero_dragon_knight", ranks={14,13,12,11}, origin="public-7029"},
    warlock_shadow_word = {owner="npc_dota_hero_warlock", ranks={15,14,13,12}, origin="public-7029"},
    dragon_knight_dragon_tail = {owner="npc_dota_hero_dragon_knight", ranks={16,14,12,10}},
    skeleton_king_hellfire_blast = {owner="npc_dota_hero_skeleton_king", ranks={14,12,10,8}},
    shadow_shaman_voodoo = {owner="npc_dota_hero_shadow_shaman", ranks={24,20,16,12}},
    -- Valve 7029 Shadow Shaman, AbilityCooldown. Only witnessed releases count.
    shadow_shaman_shackles = {owner="npc_dota_hero_shadow_shaman", ranks={15,14,13,12}, origin="public-7029"},
    lion_voodoo = {owner="npc_dota_hero_lion", ranks={24,20,16,12}},
}
local function observedSpellBaseCooldown(enemy, ability)
    local ok, cooldown = pcall(function() return ability:GetCooldown() end)
    if ok and type(cooldown)=="number" and cooldown>0 and cooldown<math.huge then return cooldown, "api-base" end
    local values = publicSpellCooldowns[ability:GetName()]
    local rank = ability:GetLevel()
    -- Stolen/transformed versions can have different cooldown rules. Keep
    -- treating those as ready when their own API duration is unavailable.
    if values and enemy:GetUnitName()==values.owner and type(rank)=="number" and rank%1==0 then return values.ranks[rank], values.origin or "public-7026" end
    return nil
end

-- Save public spell values at the witnessed phase/projectile. A later
-- hit must not query an old ability table after its wrapper is replaced.
local function observedSpell(enemy,ability)
    local cooldown,origin=observedSpellBaseCooldown(enemy,ability)
    return {name=ability:GetName(),level=ability:GetLevel(),cooldown=cooldown,cooldownSource=origin}
end

local function rememberSpellRelease(bot, enemy, history, spell, at, receipt, laneOnly)
    if hasVisibleControlRefresh(enemy) then
        history.untilReady = {}
        return
    end
    local cooldown = spell.cooldown
    if not (type(cooldown) == "number" and cooldown > 0 and cooldown < math.huge) then return end
    -- Credit only the early part of the listed cooldown. Reduction or a
    -- reset can bring a second cast forward; a visible recast supersedes this.
    local ready = at + cooldown * 0.5
    local existing = history.untilReady[spell.name]
    if laneOnly and existing and not existing.laneOnly and existing.at > at then return end
    history.untilReady[spell.name] = {at=ready, level=spell.level, laneOnly=laneOnly}
    if bot.xingyiLaneSafetyTrace then
        local format = (laneOnly or not observedInterruptSkills[spell.name]) and "[XY lane-cast] t=%.3f hero=%s spell=%s publiclySpentUntil=%.3f releaseReceipt=%s cooldownSource=%s baseCooldown=%.3f"
            or "[XY interrupt] t=%.3f hero=%s control=%s publiclySpentUntil=%.3f releaseReceipt=%s cooldownSource=%s baseCooldown=%.3f"
        print(string.format(format,
            DotaTime(), bot:GetUnitName(), spell.name, ready, receipt, spell.cooldownSource, cooldown))
    end
end

local interruptObservationWindow = 0.3

-- A unit-target stun may hit a second hero. Outside direct reach only
-- accept a visible primary victim stunned and damaged by this same caster
-- in the same window. No inferred area from animation or private state.
local function instantStunInReach(bot, enemy, ability, since)
    local distance = GetUnitToUnitDistance(bot,enemy)
    local direct = ability:GetCastRange() + 32
    if distance <= direct then return true end
    local at = DotaTime()
    if at < 0 or at >= 600 then return false end
    local area = ability:GetSpecialValueFloat("aoe")
    if type(area) ~= "number" or not (area > 0 and area < math.huge)
        or distance > direct + area then return false end
    for _,ally in pairs(bot:GetNearbyHeroes(math.min(1600,area+32),false,BOT_MODE_NONE)) do
        if not samePublicSource(bot,ally,bot) and J.IsValidHero(ally) and ally:GetTeam() == bot:GetTeam()
            and not J.IsSuspiciousIllusion(ally) and ally:HasModifier("modifier_stunned")
            and GetUnitToUnitDistance(ally,enemy) <= direct
            and GetUnitToUnitDistance(ally,bot) <= area + 32
            and ally:WasRecentlyDamagedByHero(enemy,since) then return true end
    end
    return false
end

-- A visible debit must identify one trained spell on this same caster.
-- Do not relax the mana tolerance for items, Treads or a second spell.
local function uniqueSpentSpell(enemy, history, mana, elapsed)
    if type(mana)~="number" or type(history.mana)~="number" then return nil end
    local regen = type(enemy.GetManaRegen)=="function" and enemy:GetManaRegen() or 0
    local spent = history.mana + math.max(0,regen)*elapsed - mana
    if spent <= 2 then return nil end
    local matched
    for slot=0,5 do
        local ability = enemy:GetAbilityInSlot(slot)
        if ability and ability:IsTrained() and not ability:IsPassive() and not ability:IsHidden()
            and math.abs(spent - ability:GetManaCost()) <= 2 then
            if matched then return nil end
            matched = ability
        end
    end
    return matched
end

local fireName = "dragon_knight_breathe_fire"
local tailName = "dragon_knight_dragon_tail"
local burnModifier = "modifier_dragonknight_breathefire_reduction"

-- The witness must never register identities on a supplemental frame.
-- Reuse the public primary-body rules and reject local duplicates.
local function witnessKey(bot,unit)
    local visible=readVisibleSource(unit)
    local key=visible and visible.identity
    if key and not bot.publicSourceIdentity.ambiguous[key] then return key end
end

local function witnessAllies(bot)
    local allies={}
    for _,ally in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}) do
        local key=witnessKey(bot,ally)
        if key and J.IsValidHero(ally) and ally:GetTeam()==bot:GetTeam()
            and GetUnitToUnitDistance(bot,ally)<=1600 then
            if allies[key]~=nil then allies[key]=false else allies[key]=ally end
        end
    end
    return allies
end

-- For an instant melee Tail, remember only the visible, unstunned
-- primary bodies from this particular use. The release still needs a
-- unique public spend and simultaneous damage to a newly stunned victim.
local function tailWitness(bot,enemy,active,at,prior)
    if not active or active:GetName()~=tailName or active:GetCastPoint()~=0
        or active:GetCastRange()~=150 or not enemy:IsUsingAbility()
        or not active:IsTrained() or active:IsHidden() or active:IsPassive()
        or hasVisibleControlRefresh(enemy) or not witnessKey(bot,enemy)
        or GetUnitToUnitDistance(bot,enemy)>1600 then return nil end
    local ok,capacity=pcall(function()return enemy:GetMaxMana()end)
    local mana=type(enemy.GetMana)=="function" and enemy:GetMana()
    local cost=active:GetManaCost()
    if not ok or type(capacity)~="number" or type(mana)~="number" or type(cost)~="number"
        or not (capacity<math.huge and capacity>=mana and mana>=cost and cost>0) then return nil end
    local target=enemy:GetAbilityTarget()
    local intended=target and witnessKey(bot,target)
    if target and not intended then return nil end
    local level=active:GetLevel()
    local elapsed=prior and at-prior.at
    local continued=prior and elapsed>=0 and elapsed<=interruptObservationWindow
        and capacity==prior.capacity and cost==prior.cost and level==prior.level
        and math.abs(mana-prior.mana)<=2 and intended==prior.intended
    local w={at=at,level=level,cost=cost,mana=mana,capacity=capacity,intended=intended,clear={}}
    for key,ally in pairs(witnessAllies(bot)) do
        if ally and (not intended or intended==key)
            and not ally:HasModifier("modifier_stunned") then
            local before=continued and prior.clear[key]
            w.clear[key]=before and (elapsed>0 or before==2) and 2 or 1
        end
    end
    if next(w.clear) then return w end
end

local function witnessedTail(bot,enemy,w,at,stunned,mana)
    if type(mana)~='number' or at<=w.at or at-w.at>interruptObservationWindow or at>=600 or at<0
        or hasVisibleControlRefresh(enemy) or GetUnitToUnitDistance(bot,enemy)>1600 then return end
    local ok,capacity=pcall(function()return enemy:GetMaxMana()end)
    if not ok or capacity~=w.capacity then return end
    local elapsed=at-w.at
    local spell=uniqueSpentSpell(enemy,w,mana,elapsed)
    if not spell or spell:GetName()~=tailName or spell:GetLevel()~=w.level
        or spell:GetCastRange()~=150 or spell:GetCastPoint()~=0 or spell:GetManaCost()~=w.cost then return end
    local victim
    for key,ally in pairs(witnessAllies(bot)) do
        if ally and w.clear[key]==2
            and GetUnitToUnitDistance(ally,enemy)<=spell:GetCastRange()+32
            and ally:HasModifier("modifier_stunned") and ally:WasRecentlyDamagedByHero(enemy,elapsed+0.04) then
            if victim then return end
            victim=ally
        end
    end
    if not victim then return end
    local own=witnessKey(bot,victim)==J.GetObservedSourceKey(bot,bot)
    if own~=stunned or (own and not w.duringCast) then return end
    return observedSpell(enemy,spell),own and "own-cast-witness" or "ally-hit-and-mana"
end

-- Retain only values from consecutive visible samples. A zero-point spell
-- can show as in use while approaching, with no cast phase or unit target.
-- This observation alone cannot certify a cast or a primary victim.
local function observeLaneRelease(bot,enemy,history,active,name,spell,at,elapsed,fresh)
    local prior,flight = history.laneCast,history.fireFlight
    history.laneCast,history.fireFlight = nil,nil
    if at < 0 or at >= 600 or (not prior and not flight and name~=tailName and name~=fireName)
        or enemy:GetUnitName()~="npc_dota_hero_dragon_knight" or hasVisibleControlRefresh(enemy) then return end

    -- Breathe Fire can still be on its way after a visible mana spend.
    -- Only a new matching modifier and damage to us confirm its impact.
    local hit
    if flight and at<=flight.expires then
        if flight.linear then history.fireFlight=flight
        elseif not bot:HasModifier(burnModifier) then
            if not flight.impactAt then history.fireFlight=flight end
        elseif fresh and bot:WasRecentlyDamagedByHero(enemy,elapsed+0.04) then
            hit=flight
        elseif flight.impactAt and not flight.interrupted and at>=flight.impactAt
            and at-flight.impactAt<=interruptObservationWindow then
            hit=flight
        end
    end
    if not prior and name~=tailName and name~=fireName then return nil,hit end
    local ok,capacity=pcall(function()return enemy:GetMaxMana()end)
    if not ok or type(capacity)~="number" or not (capacity>0 and capacity<math.huge) then return nil,hit end
    if name==fireName and active:IsInAbilityPhase() then
        history.untilReady[fireName]=nil
        history.fireFlight=nil
        if not bot:HasModifier(burnModifier) then
            local p=enemy:GetLocation()
            history.laneCast={name=name,level=active:GetLevel(),capacity=capacity,origin={x=p.x,y=p.y,z=p.z}}
        end
        return
    elseif name==tailName and enemy:IsUsingAbility() and active:GetCastPoint()==0 then
        local target=enemy:GetAbilityTarget()
        observePublicAlias(bot,target)
        if not target or samePublicSource(bot,target,bot) then
            local level=active:GetLevel()
            -- Require distinct consecutive visible frames of this use.
            -- Multiple risk queries in a single frame add no evidence.
            local repeated=prior and not prior.allyOnly and prior.name==name and prior.level==level and prior.capacity==capacity
                and (fresh or (elapsed==0 and prior.repeated))
            history.laneCast={name=name,level=level,capacity=capacity,repeated=repeated}
        end
        local w=tailWitness(bot,enemy,active,at,prior and prior.witness)
        if w then
            history.laneCast=history.laneCast or {name=name,level=w.level,capacity=capacity,allyOnly=true}
            history.laneCast.witness=w
        end
        return nil,hit
    end
    if not prior or prior.allyOnly or active or not spell or prior.capacity~=capacity
        or spell:GetName()~=prior.name or spell:GetLevel()~=prior.level then return nil,hit end
    if prior.name==tailName then
        -- The caller still requires a unique debit, new stun and damage
        -- by this same hero. This proves a release for the lane estimate,
        -- never the primary target, extra reach or safety to channel.
        if prior.repeated then
            local release=observedSpell(enemy,spell)
            release.repeated=true
            return release,hit
        end
        local area=spell:GetSpecialValueFloat("aoe")
        if type(area)=="number" and area>0 and area<math.huge
            and GetUnitToUnitDistance(bot,enemy)<=spell:GetCastRange()+32+area then
            return observedSpell(enemy,spell),hit
        end
    else
        local release=observedSpell(enemy,spell)
        release.releasedAt=history.sampledAt
        local speed=spell:GetSpecialValueFloat("speed")
        local reach=spell:GetSpecialValueFloat("range")+spell:GetSpecialValueFloat("end_radius")
        release.origin,release.reach=prior.origin,reach
        if speed>0 and speed<math.huge and reach>0 and reach/speed<math.huge then
            release.expires=at+reach/speed+interruptObservationWindow
            if not bot:HasModifier(burnModifier) then
                history.fireFlight=release
            elseif bot:WasRecentlyDamagedByHero(enemy,elapsed+0.04) then
                hit=release
            end
        end
    end
    return nil,hit
end

local openingTradeActors = {
    npc_dota_hero_skeleton_king = true,
    npc_dota_hero_shadow_shaman = true,
}

-- Safety observation is wider than proactive poke eligibility. Read only
-- the controlled side-lane actor; retain the original pilot observations
-- used by their other policies and an already-issued leg across minute ten.
local function observesLaneSafety(bot,at)
    if at<0 then return false end
    if at<600 and openingTradeActors[bot:GetUnitName()] then return true end
    if bot~=GetBot() or type(bot.GetAssignedLane)~="function" then return false end
    local lane=bot:GetAssignedLane()
    if lane==nil or (lane~=LANE_TOP and lane~=LANE_BOT) then return false end
    local leg=bot.publicLaneRetreat
    return bot:IsAlive() and bot:DistanceFromFountain()>750
        and (at<600 or (leg and leg.sideSafety and at>=leg.started and at<leg.deadline)) or false
end

-- Visible readiness is separate from actual mana and witnessed spell debits.
-- Build 7029 items.txt: one shared magicwand cooldown, 15 per charge.
-- Shadow Word can be spent on another visible hero, including healing.
-- It is not a disable. Keep its release receipt in the existing observer,
-- using only a witnessed phase, unique mana debit and new/renewed effect.
local wordName = "warlock_shadow_word"
local function wordWitnesses(bot)
    local units, result = {}, {}
    for _, list in ipairs({{bot},GetUnitList(UNIT_LIST_ENEMY_HEROES) or {},GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}}) do
        for _, unit in pairs(list) do
            local key=witnessKey(bot,unit)
            if key and (J.IsValidHero(unit) or not unit:IsAlive()) and not J.IsSuspiciousIllusion(unit) then
                if units[key] and units[key]~=unit then units[key]=false
                elseif units[key]==nil then units[key]=unit end
            end
        end
    end
    for key, unit in pairs(units) do
        if unit and not unit:IsAlive() then result[key]={count=0}
        elseif unit then
            local count,remaining=readWordModifiers(unit)
            result[key]={count=count,expires=remaining and DotaTime()+remaining,
                location=unit:GetLocation(),speed=unit:GetCurrentMovementSpeed(),own=samePublicSource(bot,unit,bot),player=unit:GetPlayerID()}
        end
    end
    return result
end
local function wordCapacity(enemy)
    local ok,n=pcall(function()return enemy:GetMaxMana()end)
    if ok and type(n)=="number" and n>0 and n<math.huge then return n end
end
local function renewedWord(before,after)
    local changed={}
    for key, prior in pairs(before) do
        local current=after[key]
        if current and (current.count>prior.count or
            (current.count>0 and current.expires and prior.expires and current.expires>prior.expires+0.2)) then changed[key]=current end
    end
    if next(changed) then return changed end
end
local function observeWordRelease(bot,enemy,history,active,name,matched,at,elapsed,fresh,laneWindow)
    if not laneWindow or enemy:GetUnitName()~="npc_dota_hero_warlock" then history.wordCast=nil;return end
    if name==wordName and active:IsTrained() and active:IsInAbilityPhase() then
        -- A newly observed cast overrides every earlier cooldown estimate.
        history.untilReady[wordName]=nil
        local pending=history.wordCast
        if not pending or pending.debitAt or at-pending.seenAt>interruptObservationWindow
            or pending.level~=active:GetLevel() then
            pending=observedSpell(enemy,active)
            pending.recipients=wordWitnesses(bot)
            pending.capacity=wordCapacity(enemy)
            pending.dps=active:GetSpecialValueFloat("damage")*(1+enemy:GetSpellAmp())
            pending.duration=active:GetSpecialValueFloat("duration")
            pending.radius=active:GetSpecialValueFloat("spell_aoe")
        end
        pending.seenAt=at
        history.wordCast=pending
        return nil,true
    end
    local pending=history.wordCast
    if not pending then return end
    if at-pending.seenAt>interruptObservationWindow or elapsed>interruptObservationWindow
        or (name and name~=wordName) then history.wordCast=nil;return end
    if elapsed==0 then return nil,true end
    if not fresh or not pending.capacity or pending.capacity~=wordCapacity(enemy)
        or (active and active:GetLevel()~=pending.level) then history.wordCast=nil;return end
    if matched then
        if matched:GetName()~=wordName or matched:GetLevel()~=pending.level then history.wordCast=nil;return end
        if pending.debitAt then history.wordCast=nil;return end
        pending.debitAt=at
    end
    local changed=pending.debitAt and renewedWord(pending.recipients,wordWitnesses(bot))
    if changed and pending.dps>0 and pending.duration>0 and pending.radius>0 then
        history.wordCast=nil
        pending.releasedAt=pending.seenAt
        pending.carriers=changed
        return pending,true
    end
    return nil,true
end

-- Effect state outlives the source's cooldown witness. A revealed carrier
-- can still hurt us after its caster disappears or runs out of mana.
local function rememberWordAreas(bot,source,spell)
    local state=bot.publicWordEffects or {effects={},pending={},casts={}}
    bot.publicWordEffects=state
    state.areas=state.areas or {}
    local areas=state.areas[source] or {}
    state.areas[source]=areas
    for key,carrier in pairs(spell.carriers) do
        local p=carrier.location
        areas[key]={dps=spell.dps,radius=spell.radius,
            expires=math.min(carrier.expires or math.huge,spell.debitAt+spell.duration),
            location={x=p.x,y=p.y,z=p.z},speed=math.max(1,carrier.speed),
            sampledAt=DotaTime(),own=carrier.own,player=carrier.player}
    end
end
local function wordAreaBudget(bot,horizon)
    local state=bot.publicWordEffects
    local result={damage=0,currentDamage=0,unknown=false}
    if not state or not state.areas or not next(state.areas) then return result end
    local at,current=DotaTime(),wordWitnesses(bot)
    local origin=bot:GetLocation()
    for source,areas in pairs(state.areas) do
        local budget=0
        for key,area in pairs(areas) do
            local body=current[key]
            local dead=area.player and type(IsHeroAlive)=="function" and not IsHeroAlive(area.player)
            if dead or at>=area.expires or (body and body.count==0) then areas[key]=nil
            else
                if body then
                    local p=body.location
                    area.location={x=p.x,y=p.y,z=p.z}
                    area.speed=math.max(area.speed,body.speed)
                    area.sampledAt=at
                    if body.expires then area.expires=math.min(area.expires,body.expires) end
                end
                -- The primary victim is already owned by wordEffectBudget.
                if not area.own then
                    local p=area.location
                    local distance=math.sqrt((origin.x-p.x)^2+(origin.y-p.y)^2)
                    local age=math.max(0,at-area.sampledAt)
                    local delay=math.max(0,(distance-area.radius-area.speed*age)/area.speed)
                    local exposure=math.max(0,math.min(horizon,area.expires-at)-delay)
                    local damage=bot:GetActualIncomingDamage(area.dps*exposure,DAMAGE_TYPE_MAGICAL)
                    budget=budget+damage
                    if body and distance<=area.radius then result.currentDamage=result.currentDamage+damage end
                    if not body and damage>0 then result.unknown=true end
                end
            end
        end
        if not next(areas) then state.areas[source]=nil end
        result.damage=result.damage+budget
    end
    return result
end

-- The same witnessed effect also heals an enemy primary or nearby enemy
-- hero. Keep that recovery separate from natural regen and charged items.
local function wordTargetHealing(bot,target,delay)
    if DotaTime()<0 or DotaTime()>=600 or not openingTradeActors[bot:GetUnitName()]
        or delay<=0 or not target or target:IsNull() or not target:CanBeSeen()
        or not J.IsValidHero(target) or target:GetTeam()==bot:GetTeam() then return 0 end
    local state=bot.publicWordEffects
    if not state or not state.areas or not next(state.areas) then return 0 end
    local at,current=DotaTime(),wordWitnesses(bot)
    local origin=target:GetLocation()
    local heal=0
    for _,areas in pairs(state.areas) do
        for key,area in pairs(areas) do
            local body=current[key]
            if body and body.count>0 then
                local p=body.location
                local distance=math.sqrt((origin.x-p.x)^2+(origin.y-p.y)^2)
                if distance<=area.radius then
                    local duration=math.max(0,math.min(delay,area.expires-at,(body.expires or area.expires)-at))
                    heal=heal+area.dps*duration
                end
            end
        end
    end
    return heal
end


local laneChargeItems = {item_magic_stick=17,item_magic_wand=15}
local function observeLaneReadiness(enemy,history,at)
    local old=history.laneReadiness
    local current={at=at,restore=0,lock=0}
    history.laneReadiness=current
    local continuous=old and at>=old.at and at-old.at<=interruptObservationWindow
    local hex=enemy.IsHexed and enemy:IsHexed()
    local stun=enemy:IsStunned()
    if hex then
        current.lock=math.max(0,J.GetModifierTime(enemy,"modifier_shadow_shaman_voodoo"),
                                J.GetModifierTime(enemy,"modifier_lion_voodoo"))
    end
    if stun then
        current.lock=math.max(current.lock,J.GetModifierTime(enemy,"modifier_stunned"))
    end
    if not (current.lock>=0 and current.lock<math.huge) then current.lock=0 end
    if hex or stun then
        if continuous and current.lock>0 then
            current.speed,current.armed=old.speed,old.armed
        end
    else
        current.speed=enemy:GetCurrentMovementSpeed()
        current.armed=not enemy:IsDisarmed()
    end
    if type(enemy.GetItemInSlot)~="function" then return end
    local count=0
    for slot=0,5 do
        local item=enemy:GetItemInSlot(slot)
        local name=item and item:GetName()
        if laneChargeItems[name] and type(item.GetCurrentCharges)=="function" then
            local charges=item:GetCurrentCharges()
            local cap=name=="item_magic_wand" and 20 or 10
            if type(charges)=="number" and charges>=0 and charges<=cap and charges%1==0 then
                count=count+1
                current.name,current.charges=name,charges
                current.restore=math.max(current.restore,charges*15)
            end
        end
    end
    -- A single visible stack going to zero is evidence of use. Swaps,
    -- purchases, lost vision and multiple stacks cannot prove which was used.
    if count~=1 then current.name=nil end
    if old then current.untilReady=old.untilReady end
    if continuous and current.name and old.name==current.name and old.charges>0 and current.charges==0 then
        current.untilReady=old.at+laneChargeItems[current.name]
    end
    if (current.untilReady and current.untilReady>at)
        or ((hex or stun) and current.lock==0) or (not hex and enemy.IsMuted and enemy:IsMuted()) then
        current.restore=0
    end
end

local function laneReadiness(bot,enemy)
    local state=bot.publicInterruptCasts
    local h=state and state.sources[J.GetObservedSourceKey(bot,enemy)]
    local w=h and h.laneReadiness
    if w and w.at==DotaTime() then return w end
end

local function laneHealing(bot,target,delay,window)
    local w=laneReadiness(bot,target)
    local heal=wordTargetHealing(bot,target,window or delay)
    if w and w.restore>0 and w.lock<delay then heal=heal+w.restore end
    return math.min(heal,math.max(0,target:GetMaxHealth()-target:GetHealth()))
end

local function laneControlMana(bot,enemy)
    local w=laneReadiness(bot,enemy)
    local mana=enemy:GetMana()
    if not w then return mana end
    if type(enemy.GetMaxMana)=="function" then
        local ok,cap=pcall(enemy.GetMaxMana,enemy)
        if ok and type(cap)=="number" and cap>=mana then return math.min(cap,mana+w.restore),cap end
    end
    return mana+w.restore
end

-- Movement during a known hex can close part of the gap. Only a
-- continuously visible unhexed sample can supply the speed after release.
local function afterLaneControl(enemy,w,distance)
    local speed=math.max(1,enemy:GetCurrentMovementSpeed())
    if not w or w.lock<=0 then return 0,distance,speed end
    local walk=not enemy:IsRooted() and not enemy:IsStunned() and speed*w.lock or 0
    return w.lock,math.max(0,distance-walk),math.max(1,w.speed or speed)
end

-- Public linear-projectile observations. A released spell has already
-- spent its mana. Keep it separate from the caster's next feasible plan.
-- Only native Breathe Fire is priced here; other relevant shots stay unknown.
local function linearNumber(x)
    return type(x)=="number" and x==x and x>-math.huge and x<math.huge
end
local function linearHandle(x)
    return linearNumber(x) and x>=0 and x<4294967295 and x%1==0
end
local function linearVector(v)
    return v and linearNumber(v.x) and linearNumber(v.y)
end
local function linearContact(bot,shot,horizon)
    if not linearVector(shot.location) then return nil,true end
    local origin=bot:GetLocation()
    local dx,dy=shot.location.x-origin.x,shot.location.y-origin.y
    if not linearVector(shot.velocity) or not linearNumber(shot.radius) or shot.radius<0 then
        return nil,dx*dx+dy*dy<=1600*1600
    end
    local radius=shot.radius+32
    local c=dx*dx+dy*dy-radius*radius
    if c<=0 then return 0 end
    local vx,vy=shot.velocity.x,shot.velocity.y
    local a=vx*vx+vy*vy
    if a<=0 then return nil,true end
    local b=dx*vx+dy*vy
    if b>=0 then return end
    local disc=b*b-a*c
    if disc<0 then return end
    local eta=(-b-math.sqrt(disc))/a
    if eta>=0 and eta<=math.min(horizon,shot.life or horizon) then return eta end
end
local function fireBurnObservation(bot)
    local present=bot:HasModifier(burnModifier)
    local expires
    if present then
        for i=0,bot:NumModifiers()-1 do
            if bot:GetModifierName(i)==burnModifier then
                local left=bot:GetModifierRemainingDuration(i)
                if linearNumber(left) and left>=0 then expires=DotaTime()+left end
            end
        end
    end
    return {present=present,expires=expires}
end
local function readLinearFires(bot)
    local result={sources={},loose={},flights={},api=false}
    if type(GetLinearProjectiles)~="function" then return result end
    local ok,list=pcall(GetLinearProjectiles)
    if not ok or type(list)~="table" then return result end
    result.api=true
    for _,p in pairs(list) do
        if type(p)=="table" then
            local a=p.ability
            local source=a and type(a.GetCaster)=="function" and a:GetCaster() or p.caster
            -- The visible projectile exposes its spell name and source handle,
            -- never the unseen caster's current level, damage, mana or position.
            local name=a and a:GetName()
            local shot={location=p.location,velocity=p.velocity,radius=p.radius,currentRadius=p.radius,fire=name==fireName}
            if source and not source:IsNull() and source:CanBeSeen() then
                observePublicAlias(bot,source)
                if source:GetTeam()~=bot:GetTeam() then
                    if name==fireName and source:IsHero() and not source:IsIllusion()
                        and source:GetUnitName()=="npc_dota_hero_dragon_knight" and a:IsTrained()
                        and linearVector(p.location) and linearVector(p.velocity)
                        and linearNumber(p.radius) and p.radius>=0 then
                        local speed=math.sqrt(p.velocity.x*p.velocity.x+p.velocity.y*p.velocity.y)
                        local range,nativeSpeed=a:GetSpecialValueFloat("range"),a:GetSpecialValueFloat("speed")
                        local endRadius=a:GetSpecialValueFloat("end_radius")
                        if speed>0 and linearNumber(range) and range>0 and linearNumber(nativeSpeed) and nativeSpeed>0
                            and linearNumber(endRadius) and endRadius>=0 then
                            local key=J.GetObservedSourceKey(bot,source)
                            local group=result.sources[key] or {source=source,ability=a,shots={},seen={}}
                            result.sources[key]=group
                            local token=linearHandle(p.handle) and "id:"..p.handle or p
                            if not group.seen[token] then
                                group.seen[token]=true
                                shot.location={x=p.location.x,y=p.location.y,z=p.location.z}
                                shot.velocity={x=p.velocity.x,y=p.velocity.y,z=p.velocity.z}
                                shot.radius=math.max(p.radius,endRadius)
                                shot.life=range/math.min(nativeSpeed,speed)
                                shot.handle=p.handle
                                group.shots[#group.shots+1]=shot
                                local raw=math.max(0,a:GetAbilityDamage(),a:GetSpecialValueFloat("damage"))*(1+source:GetSpellAmp())
                                if linearNumber(raw) and raw>0 then group.raw=math.max(group.raw or 0,raw) end
                            end
                        else result.loose[#result.loose+1]=shot end
                    else
                        if name==fireName and linearNumber(shot.radius) then shot.radius=shot.radius*5/3 end
                        result.loose[#result.loose+1]=shot
                    end
                end
            else
                local known=source and bot.publicSourceIdentity and bot.publicSourceIdentity.units[source]
                local team=known and known.identity and tonumber(known.identity:match("^primary:(%d+):"))
                if team~=bot:GetTeam() then
                    if name==fireName and linearNumber(shot.radius) then shot.radius=shot.radius*5/3 end
                    result.loose[#result.loose+1]=shot
                end
            end
        end
    end
    local overlaps=0
    local origin=bot:GetLocation()
    local function touches(shot)
        local p=shot.location
        local radius=shot.currentRadius or shot.radius
        return linearVector(p) and linearNumber(radius) and radius>=0
            and (origin.x-p.x)^2+(origin.y-p.y)^2<=radius*radius
    end
    for _,group in pairs(result.sources) do
        group.overlaps=0
        for _,shot in ipairs(group.shots) do if touches(shot) then group.overlaps=group.overlaps+1 end end
        overlaps=overlaps+group.overlaps
    end
    for _,shot in ipairs(result.loose) do if shot.fire and touches(shot) then overlaps=overlaps+1 end end
    for _,group in pairs(result.sources) do group.canConsume=overlaps==1 and group.overlaps==1 end
    return result
end

local function observeLinearFire(bot,enemy,history,group,at,previousBurn,priorFlight,hit)
    local flight=history.fireFlight
    if not group then
        if not flight and hit and hit.linear then flight=hit;history.fireFlight=hit end
        if not flight or at>flight.expires then return end
        local old=flight.linear
        if old then
            local dt=math.max(0,at-old.at)
            local shot={location={x=old.location.x+old.velocity.x*dt,y=old.location.y+old.velocity.y*dt},
                velocity=old.velocity,radius=old.radius,life=math.max(0,flight.expires-at)}
            return {shots={shot},raw=old.raw,consumed=old.hit,uncertain=not old.hit}
        end
        -- A debit can precede the native projectile's first public packet.
        -- Do not certify a stationary action in that unresolved interval.
        if flight.origin and linearNumber(flight.reach) then
            return {pending=true,origin=flight.origin,reach=flight.reach}
        end
        return {pending=true}
    end
    if #group.shots~=1 or not group.raw then
        history.untilReady[fireName]=nil
        group.ambiguous=true;return
    end
    local shot=group.shots[1]
    local prior=flight or hit or priorFlight
    local old=prior and prior.linear
    local dt=old and at-old.at
    local same=old and old.level==group.ability:GetLevel() and dt>=0
    if same then
        if linearHandle(old.handle) and linearHandle(shot.handle) then same=old.handle==shot.handle
        else
            local x=old.location.x+old.velocity.x*dt-shot.location.x
            local y=old.location.y+old.velocity.y*dt-shot.location.y
            same=dt<=interruptObservationWindow and x*x+y*y<=64*64
        end
    end
    local burn=fireBurnObservation(bot)
    if not same then
        old={firstSeen=at,level=group.ability:GetLevel(),burn=burn,raw=group.raw}
        local phase=prior and not prior.linear and prior.level==old.level and prior
        flight=phase or observedSpell(enemy,group.ability)
        flight.releasedAt=math.max(phase and phase.releasedAt or -math.huge,at-shot.life)
        flight.expires=math.min(phase and phase.expires or math.huge,at+shot.life)
        local active=enemy:GetCurrentActiveAbility()
        if not hasVisibleControlRefresh(enemy)
            and not (active and active:GetName()==fireName and active:IsInAbilityPhase()) then
            rememberSpellRelease(bot,enemy,history,flight,flight.releasedAt,"linear-projectile",false)
        end
    else
        old.raw=math.max(old.raw,group.raw)
        flight=prior
    end
    local baseline=old.burn
    local edge=previousBurn and at>=previousBurn.at and at-previousBurn.at<=interruptObservationWindow
        and burn.present and (not previousBurn.present or
            (burn.expires and previousBurn.expires and burn.expires>previousBurn.expires+0.2))
    local newEffect=burn.present and (not baseline.present or
        (burn.expires and baseline.expires and burn.expires>baseline.expires+0.2))
    if group.canConsume and (hit or (prior and prior.impactAt and not prior.interrupted) or edge or newEffect)
        and bot:WasRecentlyDamagedByHero(enemy,math.max(0,dt or 0)+0.04) then old.hit=true end
    old.at,old.location,old.velocity,old.handle,old.radius=at,shot.location,shot.velocity,shot.handle,shot.radius
    flight.linear=old
    history.fireFlight=flight
    group.raw,group.consumed=old.raw,old.hit
    group.uncertain=(baseline.present or (burn.present and not group.canConsume)) and not old.hit
end

local function linearFireBudget(bot,horizon,native)
    local result={damage=0,unknown=false}
    if not native then return result end
    for _,shot in ipairs(native.loose) do
        local eta,unknown=linearContact(bot,shot,horizon)
        if eta or unknown then result.unknown=true end
    end
    local groups={}
    for _,group in pairs(native.sources) do groups[#groups+1]=group end
    for _,group in ipairs(native.flights) do groups[#groups+1]=group end
    for _,group in ipairs(groups) do
        if group.pending then
            if not group.origin or GetUnitToLocationDistance(bot,group.origin)<=group.reach+32 then result.unknown=true end
        elseif not group.consumed then
            for _,shot in ipairs(group.shots) do
                local eta,unknown=linearContact(bot,shot,horizon)
                if unknown or ((eta~=nil) and (group.uncertain or group.ambiguous or not group.raw)) then result.unknown=true end
                if eta~=nil and group.raw then
                    result.damage=result.damage+bot:GetActualIncomingDamage(group.raw,DAMAGE_TYPE_MAGICAL)
                end
            end
        end
    end
    return result
end


local function observeInterruptCasts(bot, enemies, projectiles)
    registerPublicSources(bot,{enemies})
    for _,projectile in pairs(projectiles) do observePublicAlias(bot,projectile.caster) end
    local at, stunned = DotaTime(), bot:HasModifier("modifier_stunned")
    local state = bot.publicInterruptCasts
    if not state or at < state.sampledAt then state = {sources={}} end
    local elapsed = state.sampledAt and at - state.sampledAt or math.huge
    local fresh = elapsed > 0 and elapsed <= interruptObservationWindow
    local laneWindow=observesLaneSafety(bot,at)
    local justStunned = fresh and stunned and state.stunned == false
    local linear=readLinearFires(bot)
    if bot.xingyiControlInputTrace==true then
        J.TraceControlInputs(bot,"observer",{state=state,elapsed=elapsed,fresh=fresh,justStunned=justStunned,
            stunned=stunned,enemies=enemies,projectiles=projectiles})
    end
    local seen, stunSource, ambiguous, fireSource, fireAmbiguous = {}, nil, false
    local wordSource, wordContenders = nil, 0
    for _, enemy in pairs(enemies) do
        if enemy ~= nil and not enemy:IsNull() and enemy:CanBeSeen()
            and J.IsValidHero(enemy) and not J.IsSuspiciousIllusion(enemy) then
            local key=J.GetObservedSourceKey(bot,enemy)
            seen[key] = true
            local history = state.sources[key] or {untilReady={}, flying={}}
            if next(history.untilReady) and hasVisibleControlRefresh(enemy) then
                state.sources[key] = nil
            else
                local mana = type(enemy.GetMana)=="function" and enemy:GetMana() or nil
                local missiles = {}
                for _, projectile in pairs(projectiles) do
                    local ability = projectile.ability
                    if samePublicSource(bot,projectile.caster,enemy) and not projectile.is_attack and ability then
                        local name = ability:GetName()
                        if observedInterruptSkills[name] and not missiles[name] then
                            missiles[name] = true
                            if fresh and history.sampledAt and not history.flying[name] then
                                rememberSpellRelease(bot, enemy, history, observedSpell(enemy,ability), state.sampledAt, "projectile")
                            end
                        end
                    end
                end
                local active = enemy:GetCurrentActiveAbility()
                local name = active and active:GetName()
                local checkDebit = fresh and (justStunned or (history.laneCast and not active) or history.wordCast)
                local matched = checkDebit and uniqueSpentSpell(enemy,history,mana,elapsed)
                local witness=history.laneCast and history.laneCast.witness
                local priorFlight=history.fireFlight
                local extended, fire = observeLaneRelease(bot,enemy,history,active,name,matched,at,elapsed,fresh)
                local pending=observeLinearFire(bot,enemy,history,linear.sources[key],at,state.linearBurn,priorFlight,fire)
                if pending then linear.flights[#linear.flights+1]=pending end
                local word,contender=observeWordRelease(bot,enemy,history,active,name,matched,at,elapsed,fresh,laneWindow)
                if contender then wordContenders=wordContenders+1 end
                if word then wordSource={enemy=enemy,history=history,spell=word} end
                if fire then
                    fireAmbiguous = fireSource ~= nil
                    fireSource = {enemy=enemy,history=history,spell=fire}
                end
                local confirmedStun, stunReceipt, laneOnly
                if observedInterruptSkills[name] and active:IsInAbilityPhase() then
                    local target = enemy:GetAbilityTarget()
                    observePublicAlias(bot,target)
                    history.pending = observedSpell(enemy,active)
                    history.pending.seenAt=at
                    history.pending.couldStunBot=observedInterruptSkills[name]=="stun" and (samePublicSource(bot,target,bot) or
                        (target==nil and GetUnitToUnitDistance(bot,enemy)<=active:GetCastRange()+32))
                    if not missiles[name] then history.untilReady[name] = nil end
                else
                    local pending = history.pending
                    history.pending = nil
                    if pending and at - pending.seenAt <= interruptObservationWindow
                        and not missiles[pending.name] then
                        if active~=nil and active:GetName()==pending.name and active:GetLevel()==pending.level and enemy:IsUsingAbility() then
                            rememberSpellRelease(bot, enemy, history, observedSpell(enemy,active), at, "phase-release")
                        elseif justStunned and pending.couldStunBot
                            and bot:WasRecentlyDamagedByHero(enemy, 0.15) then
                            confirmedStun, stunReceipt = pending, "phase-and-hit"
                        end
                    elseif justStunned and matched and observedInterruptSkills[matched:GetName()] == "stun"
                        and matched:GetCastPoint()==0 and bot:WasRecentlyDamagedByHero(enemy,elapsed+0.04) then
                        if instantStunInReach(bot,enemy,matched,elapsed+0.04) then
                            confirmedStun,stunReceipt = observedSpell(enemy,matched),"instant-hit-and-mana"
                        elseif extended then
                            confirmedStun,laneOnly = extended,true
                            stunReceipt = extended.repeated and "repeated-use-hit" or "witnessed-instant-hit"
                        end
                    end
                end
                if not justStunned and not active and witness then
                    confirmedStun,stunReceipt=witnessedTail(bot,enemy,witness,at,stunned,mana)
                    laneOnly=true
                end
                if confirmedStun then
                    ambiguous = stunSource ~= nil
                    stunSource = {enemy=enemy, history=history, ability=confirmedStun, receipt=stunReceipt, laneOnly=laneOnly}
                end
                for spell, estimate in pairs(history.untilReady) do
                    if estimate.at <= at then history.untilReady[spell] = nil end
                end
                if laneWindow then observeLaneReadiness(enemy,history,at) else history.laneReadiness=nil end
                history.sampledAt, history.mana, history.flying = at, mana, missiles
                state.sources[key] = history
            end
        end
    end
    if stunSource and not ambiguous then
        rememberSpellRelease(bot, stunSource.enemy, stunSource.history, stunSource.ability,
            state.sampledAt, stunSource.receipt, stunSource.laneOnly)
    end
    if fireSource and not fireAmbiguous then
        rememberSpellRelease(bot,fireSource.enemy,fireSource.history,fireSource.spell,
            fireSource.spell.releasedAt,fireSource.spell.impactAt and not fireSource.spell.interrupted and "phase-mana-early-impact" or "phase-mana-impact",true)
    end
    if wordSource and wordContenders==1 then
        rememberSpellRelease(bot,wordSource.enemy,wordSource.history,wordSource.spell,
            wordSource.spell.releasedAt,"phase-mana-modifier",true)
        rememberWordAreas(bot,J.GetObservedSourceKey(bot,wordSource.enemy),wordSource.spell)
    end
    for key in pairs(state.sources) do
        if not seen[key] then state.sources[key] = nil end
    end
    state.sampledAt, state.stunned = at, stunned
    bot.publicInterruptCasts = state
    state.linearBurn=fireBurnObservation(bot);state.linearBurn.at=at
    return linear
end

-- A full risk poll may miss the hit by one frame. The existing early
-- callback can witness one already-released Fire between two such polls.
-- Only keep this supplement while its caster remains visible. Never move
-- the general observation clock or infer a cooldown in this callback.
local function sampleFireImpact(bot,state,at)
    local key,flight
    for id,h in pairs(state.sources or {}) do
        if h.fireFlight and at<=h.fireFlight.expires then
            if flight then return end
            key,flight=id,h.fireFlight
        end
    end
    if not flight or flight.interrupted or flight.linear then return end
    local elapsed=at-state.sampledAt
    if elapsed>interruptObservationWindow and not flight.impactAt then return end
    local caster
    for _,enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}) do
        if enemy and not enemy:IsNull() and enemy:CanBeSeen() and J.IsValidHero(enemy)
            and not J.IsSuspiciousIllusion(enemy) and J.GetObservedSourceKey(bot,enemy)==key then
            if caster then flight.interrupted=true;return end
            caster=enemy
        end
    end
    if not caster or hasVisibleControlRefresh(caster) then flight.interrupted=true;return end
    local active=caster:GetCurrentActiveAbility()
    if active and active:GetName()==fireName and active:IsInAbilityPhase() then flight.interrupted=true;return end
    if not bot:HasModifier(burnModifier) then
        if flight.impactAt then flight.interrupted=true end
    elseif not flight.impactAt then
        if bot:WasRecentlyDamagedByHero(caster,elapsed+0.04) then
            flight.impactAt=at
        else
            flight.interrupted=true
        end
    end
end

-- The normal risk pass may be skipped while our own spell winds up.
-- A still visible, uninterrupted use can advance its own evidence only.
-- No general sample, projectile, channel, cooldown or TP clock is advanced.
local function sampleTailDuringCast(bot,state,at)
    local pending,ambiguous
    for key,h in pairs(state.sources) do
        local cast=h.laneCast
        if cast and cast.witness then
            if pending then
                pending.cast.witness=nil
                cast.witness=nil
                ambiguous=true
            else pending={key=key,cast=cast} end
        end
    end
    if ambiguous or not pending then return end
    local cast=pending.cast
    local w=cast.witness
    cast.witness=nil
    if at<w.at or at-w.at>interruptObservationWindow then return end
    local enemies=GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}
    local caster
    for _,enemy in pairs(enemies) do
        if witnessKey(bot,enemy)==pending.key and J.IsValidHero(enemy) then
            if caster then return end
            caster=enemy
        end
    end
    if not caster then return end
    local active=caster:GetCurrentActiveAbility()
    local sample=tailWitness(bot,caster,active,at,w)
    local own=J.GetObservedSourceKey(bot,bot)
    if sample and sample.clear[own]==2 then
        sample.duringCast=true
        cast.witness=sample
    end
end

-- Catch the first public stun frame before ability/item gates. A later
-- Treads switch can erase the exact mana spend from the next risk sample.
-- Feed the existing observer only once, with its own freshness rules.
function J.ObserveLaneStunEdge(bot)
    local state = bot.publicInterruptCasts
    if not state or not state.sampledAt or not bot:IsAlive() then return end
    local at = DotaTime()
    if at < 0 or at >= 600 or at <= state.sampledAt then return end
    if state.stunned ~= false or not bot:HasModifier("modifier_stunned")
        or at-state.sampledAt > interruptObservationWindow then
        if state.stunned==false and not bot:HasModifier("modifier_stunned")
            and (bot:IsCastingAbility() or bot:IsUsingAbility()) then
            sampleTailDuringCast(bot,state,at)
        end
        sampleFireImpact(bot,state,at)
        return
    end
    observeInterruptCasts(bot,GetUnitList(UNIT_LIST_ENEMY_HEROES) or {},bot:GetIncomingTrackingProjectiles() or {})
end

local function observedSpellWait(bot, enemy, ability, laneBudget)
    local state = bot.publicInterruptCasts
    local history = state and state.sources[J.GetObservedSourceKey(bot,enemy)]
    local estimate = history and history.untilReady[ability:GetName()]
    if not estimate or estimate.level ~= ability:GetLevel() then return 0 end
    -- New evidence is for lane exchanges only. Keep the original channel
    -- and teleport safety estimates, including their lethal damage checks.
    if estimate.laneOnly and (not laneBudget or DotaTime()>=600) then return 0 end
    return math.max(0, estimate.at - DotaTime())
end

local function controlProjectileSpeed(ability)
    local speed = ability:GetSpecialValueFloat("projectile_speed")
    if speed <= 0 and ability:GetName() == "skeleton_king_hellfire_blast" then
        speed = ability:GetSpecialValueFloat("blast_speed")
    end
    return speed
end

-- A zero-point unit disable can land from the same direct reach used
-- to confirm a stun. Splash radius is not extra unit-target cast range.
local function laneInstantControlReach(ability, range)
    local kind = observedInterruptSkills[ability:GetName()]
    if (kind == "stun" or kind == "hex") and range > 0 and ability:GetCastPoint() == 0
        and ability:GetTargetTeam() == 2
        and (not ability.GetChannelTime or ability:GetChannelTime() <= 0) then
        return range + 32
    end
end

local function visibleControlHitTime(bot, enemy, ability, laneBudget, victim, locked, approach, walkingVictim, closingWalk)
    local manaWait = 0
    local mana,cap
    if laneBudget then mana,cap=laneControlMana(bot,enemy) else mana=enemy:GetMana() end
    if cap and cap<ability:GetManaCost() then return math.huge,math.huge end
    local deficit = ability:GetManaCost() - mana
    if deficit > 0 then
        local regen = type(enemy.GetManaRegen) == "function" and enemy:GetManaRegen() or 0
        if regen <= 0 then return math.huge,math.huge end
        manaWait = deficit / regen
    end
    local distance = approach and GetUnitToLocationDistance(enemy,approach.contact)
        or GetUnitToUnitDistance(victim or bot, enemy)
    local range = ability:GetCastRange()
    local reach = laneBudget and laneInstantControlReach(ability, range)
        or math.max(range, ability:GetAOERadius()) + 32
    local pursuitSpeed = enemy:GetCurrentMovementSpeed()
    -- IsChasingTarget requires the retreating ally to face within 30
    -- degrees of straight away. Even that minimum outward component can
    -- beat the pursuer. Never extrapolate a hexed speed past the hex.
    -- A self-peel candidate is also walking away until it commits the bind.
    -- Stationary cast/TP forecasts leave walkingVictim unset and retain the
    -- original self profile. The chase caller certifies the same30deg cone.
    local movingWalk
    if victim and (victim~=bot or walkingVictim) and locked==0 and distance>reach
        and not victim:IsRooted() and not victim:IsStunned() and not victim:IsNightmared() then
        local outward=victim:GetCurrentMovementSpeed()*math.cos(math.rad(30))
        if walkingVictim and victim==bot and victim:GetCurrentActionType()==BOT_ACTION_TYPE_MOVE_TO then
            -- The decision compares two alternatives. Closing speed only
            -- applies while running, never to the stationary cast point.
            local closing=pursuitSpeed-outward
            movingWalk=closing>0 and (distance-reach)/closing or math.huge
        elseif outward>pursuitSpeed then
            return math.huge,math.huge,math.huge
        end
    end
    if laneBudget and locked and locked>0 then
        local w=laneReadiness(bot,enemy)
        if w and w.lock==locked then locked,distance,pursuitSpeed=afterLaneControl(enemy,w,distance) end
    end
    local walk = math.max(0, distance - reach) / math.max(1, pursuitSpeed)
    if closingWalk and distance>range+32 then
        -- Both actors can walk before a ready unit control. Only extrapolate
        -- the recent, targetless step toward THIS visible controller. Solve
        -- |offset - velocity*t| = reach + speed*t for first contact. The
        -- caller still requires the hit (including flight) inside one cycle.
        local here,source=bot:GetLocation(),enemy:GetLocation()
        local dx,dy=here.x-closingWalk.x,here.y-closingWalk.y
        local span=math.sqrt(dx*dx+dy*dy)
        local elapsed=DotaTime()-closingWalk.at
        if not (span>0 and elapsed>0) then return math.huge,math.huge end
        local pace=math.min(bot:GetCurrentMovementSpeed(),span/elapsed)
        local toward=((source.x-here.x)*dx+(source.y-here.y)*dy)/span
        if not (pace>0 and toward>0 and pursuitSpeed>0)
            or enemy:IsRooted() then return math.huge,math.huge end
        reach=range+32
        local gap=(distance-reach)*(distance+reach)
        local dot=toward*pace+reach*pursuitSpeed
        local disc=dot*dot+gap*(pursuitSpeed*pursuitSpeed-pace*pace)
        if not (disc>=0) then return math.huge,math.huge end
        walk=gap/(dot+math.sqrt(disc))
    end
    local speed = controlProjectileSpeed(ability)
    local flight = speed > 0 and math.min(distance, reach) / speed or 0
    local release = math.max(walk + (locked or 0), approach and approach.walk or 0,
        manaWait, observedSpellWait(bot, enemy, ability, laneBudget)) + ability:GetCastPoint()
    local movingRelease=movingWalk and math.max(release,movingWalk+ability:GetCastPoint()) or release
    return release + flight, release, movingRelease
end

local function ownModifierRemaining(bot,name)
    for i=0,bot:NumModifiers()-1 do
        if bot:GetModifierName(i)==name then
            local seconds=bot:GetModifierRemainingDuration(i)
            if type(seconds)=="number" and seconds==seconds and seconds>=0 then return seconds end
        end
    end
    return nil
end
-- The first periodic hit is at stun end, then once a second. The
-- expiry-frame hit varied across replays. Do not promise it. Never
-- multiply the impact by the tick count or occupy the caster in flight.
local function blastSchedule(bot,enemy,ability,kind)
    local stun=ability:GetSpecialValueFloat("blast_stun_duration")
    local duration=ability:GetSpecialValueFloat("blast_dot_duration")
    local raw=ability:GetSpecialValueFloat("blast_dot_damage")
    if not (stun>0 and duration>0 and raw>0 and duration<math.huge) then return nil end
    local tick=bot:GetActualIncomingDamage(raw*(1+enemy:GetSpellAmp()),kind)
    return {stun=stun,duration=duration,tick=tick}
end

local function blastTail(schedule,window,remaining)
    if not schedule then return 0 end
    local first=schedule.stun
    local count=math.ceil(schedule.duration)
    if remaining then
        -- A live modifier spans stun + burn. Exclude ticks already paid,
        -- including one exactly at the current sample. Never infer a new
        -- stun from the remaining duration of a different disable.
        if remaining>schedule.stun+schedule.duration+0.05 then return 0 end
        first=remaining-schedule.duration
        if first<=0 then
            local paid=1+math.floor(-first+0.000001)
            first=first+paid
            count=count-paid
        end
    end
    return schedule.tick*math.max(0,math.min(count,1+math.floor(window-first+0.000001)))
end

-- Only numeric snapshots enter this search. No cast/order, hidden-state read,
-- duplicate slot cast or reuse of the same mana pool can occur in a plan.
local function visibleCasterPlan(horizon, distance, mana, maxMana, regen, move, spells, attacks, lock, blocked)
    local best, bestSpell, bestPath, bestCost = attacks(horizon-lock,distance,blocked),0,"attack",0
    local states={[0]={{at=lock,distance=distance,mana=mana,damage=0,path="",cost=0}}}
    local function dominates(a,b)
        return a.at<=b.at and a.damage>=b.damage
            and math.min(maxMana,a.mana+regen*(b.at-a.at))>=b.mana
    end
    local expanded=0
    for mask=0,2^#spells-1 do
        for _,state in ipairs(states[mask] or {}) do
            expanded=expanded+1
            for index,spell in ipairs(spells) do
                local flag=2^(index-1)
                if math.floor(mask/flag)%2==0 and spell.cost<=maxMana then
                    local walk=math.max(0,state.distance-spell.range)/move
                    local reached=state.at+walk
                    if blocked and reached>blocked.at and state.at<blocked.ends then
                        reached=reached+blocked.ends-math.max(state.at,blocked.at)
                    end
                    local start=math.max(reached,spell.ready)
                    if state.mana+regen*(start-state.at)<spell.cost then
                        if regen>0 then start=math.max(start,state.at+(spell.cost-state.mana)/regen)
                        else start=math.huge end
                    end
                    if blocked and start<blocked.ends and start+spell.point>=blocked.at then
                        start=blocked.ends
                    end
                    local release=start+spell.point
                    local near=math.min(state.distance,spell.range)
                    local impact=release+(spell.speed>0 and near/spell.speed or 0)
                    if impact<=horizon then
                        local damage=spell.damage
                        if spell.blast then damage=damage+blastTail(spell.blast,horizon-impact) end
                        if spell.rate then
                            damage=math.max(0,spell.rate*math.min(spell.duration,horizon-impact)-spell.budgeted)
                        end
                        -- Costs are paid on release. Regen before that point
                        -- is capped, so a full mana bar cannot bank overflow.
                        local remaining=math.min(maxMana,state.mana+regen*(release-state.at))-spell.cost
                        local nextState={at=release,distance=near,mana=remaining,damage=state.damage+damage,
                            path=state.path=="" and spell.name or state.path.."+"..spell.name,cost=state.cost+spell.cost}
                        local total=nextState.damage+attacks(horizon-release,near,blocked)
                        if total>best then best,bestSpell,bestPath,bestCost=total,nextState.damage,nextState.path,nextState.cost end
                        local nextMask=mask+flag
                        local list=states[nextMask] or {};states[nextMask]=list
                        local rejected=false
                        for _,other in ipairs(list) do if dominates(other,nextState) then rejected=true;break end end
                        if not rejected then
                            for i=#list,1,-1 do if dominates(nextState,list[i]) then table.remove(list,i) end end
                            list[#list+1]=nextState
                        end
                    end
                end
            end
        end
    end
    return best,bestSpell,{path=bestPath,cost=bestCost,states=expanded}
end

-- Conditional links are not priced as periodic damage. A public own-HP
-- decline while linked can still prevent certifying a fragile recovery.
local fragileRecoveryWindow=3.2
local laneRetreatArrivalDistance = 96
local function linkedRecoveryLossAge(unit)
    if not unit:HasModifier("modifier_warlock_fatal_bonds") then
        unit.publicLinkedRecoveryLoss=nil
        return nil
    end
    local at,hp,maximum=DotaTime(),unit:GetHealth(),unit:GetMaxHealth()
    local previous=unit.publicLinkedRecoveryLoss
    local lossAt,linkEnd
    if previous and at>=previous.at and at-previous.at<=fragileRecoveryWindow then
        lossAt,linkEnd=previous.lossAt,previous.linkEnd
        -- Stat changes do not prove damage and cannot erase a recent loss.
        if maximum==previous.maximum and hp<previous.hp then
            lossAt,linkEnd=at,nil
        end
    end
    if lossAt and (lossAt>at or at-lossAt>fragileRecoveryWindow) then lossAt=nil end
    -- Keep the observed instance's expiry separate from the short combat
    -- signal. Polling and a refreshed link cannot extend this deadline.
    if lossAt and not linkEnd then
        local left=ownModifierRemaining(unit,"modifier_warlock_fatal_bonds")
        if left and left>0 and left<math.huge then linkEnd=at+left end
    end
    if linkEnd and at>=linkEnd and not lossAt then linkEnd=nil end
    unit.publicLinkedRecoveryLoss={at=at,hp=hp,maximum=maximum,lossAt=lossAt,linkEnd=linkEnd}
    return lossAt and at-lossAt or nil,linkEnd and at<linkEnd and linkEnd or nil
end

-- Temporary wraiths can still act, but consumables cannot sustain this life.
function J.HasFiniteLife(unit)
    return unit:HasModifier("modifier_skeleton_king_reincarnation_scepter_active")
end

-- 物理攻击接触使用双方公开边界半径，不改法术距离或全局距离函数。
-- 缺数据退回面板范围并标记未知；风险调用者不能把未知当成安全。
function J.GetAttackContactRange(attacker,target)
    if not attacker or attacker:IsNull() or not attacker:CanBeSeen() then return 0,false end
    local range=attacker:GetAttackRange()
    local function valid(n)return type(n)=="number" and n==n and n>=0 and n<math.huge end
    if not valid(range) then return 0,false end
    if not target or target:IsNull() or not target:CanBeSeen()
        or type(attacker.GetBoundingRadius)~="function" or type(target.GetBoundingRadius)~="function" then return range,false end
    local a,x=pcall(attacker.GetBoundingRadius,attacker)
    local b,y=pcall(target.GetBoundingRadius,target)
    if not a or not b or not valid(x) or not valid(y) then return range,false end
    local contact=range+x+y
    if not valid(contact) then return range,false end
    return contact,true,x,y
end

-- Current deterministic attack components retain their own damage type.
-- Wyrm's Wrath is magical attack damage, not amplified as a spell. Random
-- procs, future Take Aim casts and unobserved passive levels are not priced.
local function observedGuaranteedAttackBonus(source)
    if source.PassivesDisabled and source:PassivesDisabled() then return 0,0,0 end
    local magic=0
    if source:GetUnitName()=="npc_dota_hero_dragon_knight" and not source:IsIllusion() then
        local wrath=source:GetAbilityByName("dragon_knight_wyrms_wrath")
        if wrath and type(wrath.IsTrained)=="function" and wrath:IsTrained() then
            local value=wrath:GetSpecialValueFloat("magic_damage")
            if type(value)=="number" and value>0 and value<math.huge then magic=value end
        end
    end
    if not source:HasModifier("modifier_sniper_take_aim_bonus") then return 0,0,magic end
    local passive=source:GetAbilityByName("sniper_headshot")
    local active=source:GetAbilityByName("sniper_take_aim")
    if not passive or not active or not passive:IsTrained() or not active:IsTrained() then return 0,0,magic end
    local chance=active:GetSpecialValueFloat("headshot_chance")
    if not (chance>=100 and chance<math.huge) then return 0,0,magic end
    local extra,remaining=passive:GetSpecialValueFloat("damage"),J.GetModifierTime(source,"modifier_sniper_take_aim_bonus")
    if not (extra>0 and extra<math.huge and remaining>0 and remaining<math.huge) then return 0,0,magic end
    return extra,remaining,magic
end

-- Build 7052: warlock_imp_explode and warlock_imp_explode_major.
-- Only retain a short public contact for Salve decisions. This is not
-- extra forecast damage, a new retreat trigger or a hidden unit query.
local salveBursts={
    npc_dota_warlock_minor_imp={radius=400,delay=0.3},
    npc_dota_warlock_major_imp={radius=600,delay=0.2},
}

function J.GetVisibleThreatBudget(bot, horizon, landingDeadline, laneBudget, returnTarget)
    horizon = math.max(0, horizon or 3.0)
    local result = {damage=0, heroDamage=0, spellDamage=0, fieldDamage=0,
        minionDamage=0, towerDamage=0, projectileDamage=0,
        dotDamage=0,possibleDotDamage=0,unknownDot=false,wordCount=0,carriedDamageRadius=0,wordAreaDamage=0,linearSpellDamage=0,
        recoveryBreakDamage=0,recoveryChipDamage=0,
        fieldPresent=false, unknownField=false, unknownProjectile=false, unknownPhysicalContact=false, lethal=false, unsafe=false, disengage=false,
        visibleHeroSources={},visibleSourceKeys={},heroThreatSources={},heroObservations={},laneContactKeys={},heroObservationHorizon=horizon,heroPlans={},lethalMinionSources={},clearedMinionSources={}}
    if not bot:IsAlive() then bot.publicSalveContacts=nil; bot.publicSourceIdentity=nil; bot.publicLinkedRecoveryLoss=nil; bot.publicGroundThreat=nil; bot.publicLaneFieldExit=nil; bot.publicWordEffects=nil; bot.publicTeleportAdmission=nil; bot.publicAimedCast=nil; bot.publicInterruptCasts=nil; return result end
    if bot:IsInvulnerable() then return result end
    result.linkedHealthLossAge,result.linkedRecoveryEnd=linkedRecoveryLossAge(bot)
    local word=wordEffectBudget(bot,horizon)
    result.dotDamage=word.known;result.possibleDotDamage=word.possible
    result.unknownDot=word.unknown;result.wordCount=word.count;result.carriedDamageRadius=word.radius
    local observed = bot.publicGroundThreat or {}
    bot.publicGroundThreat = observed
    for _,field in ipairs(groundDamage) do
        if not bot:HasModifier(field[1]) then observed[field[1]]=nil end
    end
    local function observeFieldSource(source)
        for _,field in ipairs(groundDamage) do
            if bot:HasModifier(field[1]) then
                local ability=source:GetAbilityByName(field[2])
                local trained=ability~=nil and ability:IsTrained()
                local raw,amp,dps
                if trained then
                    raw,amp=ability:GetSpecialValueFloat(field[3]),source:GetSpellAmp()
                    dps=raw*(1+amp)
                    if dps>0 then observed[field[1]]=math.max(observed[field[1]] or 0,dps) end
                end
                -- Trace the actual public sample, never a second estimate.
                if bot.xingyiLaneSafetyTrace==true and (ability or source:GetUnitName()=="npc_dota_warlock_golem") then
                    local at=DotaTime()
                    local key=source:GetUnitName().."/"..field[1]
                    bot.publicFieldTraceAt=bot.publicFieldTraceAt or {}
                    local last=bot.publicFieldTraceAt[key]
                    if not last or at<last or at-last>=1 then
                        bot.publicFieldTraceAt[key]=at
                        print(string.format("[XY field-budget] t=%.3f hero=%s source=%s field=%s found=%s trained=%s raw=%s amp=%s dps=%s cached=%s",
                            at,bot:GetUnitName(),source:GetUnitName(),field[1],tostring(ability~=nil),tostring(trained),
                            tostring(raw),tostring(amp),tostring(dps),tostring(observed[field[1]])))
                    end
                end
            end
        end
    end
    local function attackDamage(source, window, startsAt)
        if source:IsDisarmed() then return 0 end
        local distance = GetUnitToUnitDistance(bot, source)
        local contact,known=J.GetAttackContactRange(source,bot)
        result.unknownPhysicalContact=result.unknownPhysicalContact or not known
        local reach = math.max(0, distance-contact)
        local speed = math.max(1, source:GetCurrentMovementSpeed())
        local travel = reach/speed + source:GetAttackPoint()
        local interval = math.max(0.2, source:GetSecondsPerAttack())
        if window < travel then return 0 end
        local hits = 1 + math.floor((window-travel)/interval)
        local extra,remaining,magic=observedGuaranteedAttackBonus(source)
        local first=(startsAt or 0)+travel
        local guaranteed=extra>0 and math.max(0,math.min(hits,math.ceil((remaining-first)/interval))) or 0
        local damage=bot:GetActualIncomingDamage(hits*source:GetAttackDamage()+guaranteed*extra, DAMAGE_TYPE_PHYSICAL)
        if magic>0 then damage=damage+bot:GetActualIncomingDamage(hits*magic,DAMAGE_TYPE_MAGICAL) end
        return damage
    end
    local now=DotaTime()
    local captureLaneContacts = observesLaneSafety(bot,now)
    local salveWindow=now>=0 and now<600
    local contacts=bot.publicSalveContacts
    if contacts then
        for key,w in pairs(contacts) do
            if not salveWindow or now<w.at or now>w.untilAt then contacts[key]=nil end
        end
    end
    local function witness(unit,key,radius,seconds,kind)
        local loc=unit:GetLocation()
        contacts=contacts or {}
        bot.publicSalveContacts=contacts
        contacts[key]={at=now,untilAt=now+seconds,x=loc.x,y=loc.y,radius=radius,kind=kind}
    end
    local enemies = GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}
    local projectiles = bot:GetIncomingTrackingProjectiles() or {}
    local linear=linearFireBudget(bot,horizon,observeInterruptCasts(bot, enemies, projectiles))
    result.linearSpellDamage=linear.damage
    result.unknownProjectile=result.unknownProjectile or linear.unknown
    local area=wordAreaBudget(bot,horizon)
    result.possibleDotDamage=result.possibleDotDamage+area.currentDamage
    result.wordAreaDamage=area.damage-area.currentDamage
    result.unknownDot=result.unknownDot or area.unknown
    local laneBlast=laneBudget and not landingDeadline and DotaTime()>=0 and DotaTime()<600
    local blastModifier="modifier_skeleton_king_hellfire_blast"
    local activeBlast=laneBlast and bot:HasModifier(blastModifier) and ownModifierRemaining(bot,blastModifier)
    local activeTail
    local estimateFreshControl = landingDeadline and not bot:HasModifier("modifier_teleporting")
    local aim = landingDeadline and observeAssassinateAim(bot, enemies) or nil
    local aimAdditionalDamage = 0
    local tpAttacks = landingDeadline and next(projectiles) and {}
    for _,enemy in pairs(enemies) do
        -- Never query an unseen caster's mana, abilities, position or amp.
        if enemy ~= nil and not enemy:IsNull() and enemy:CanBeSeen()
            and not (tpAttacks and result.visibleHeroSources[enemy]) then
            result.visibleHeroSources[enemy]=true
            result.visibleSourceKeys[J.GetObservedSourceKey(bot,enemy)]=true
            local validHero=J.IsValidHero(enemy)
            local suspicious=validHero and J.IsSuspiciousIllusion(enemy)
            local contactKey,contactPlayer,contactName
            if captureLaneContacts then
                local observation=bot.publicSourceIdentity.units[enemy]
                contactKey=J.GetObservedSourceKey(bot,enemy)
                contactPlayer,contactName=observation and observation.player,observation and observation.name
                result.laneContactKeys[enemy]=contactKey
            end
            if validHero and not suspicious then
                local distance=GetUnitToUnitDistance(bot,enemy)
                local attackRange,contactKnown=J.GetAttackContactRange(enemy,bot)
                result.unknownPhysicalContact=result.unknownPhysicalContact or not contactKnown
                local point,interval=enemy:GetAttackPoint(),math.max(0.2,enemy:GetSecondsPerAttack())
                local w=laneBudget and not landingDeadline and laneReadiness(bot,enemy)
                local lock,after,move=afterLaneControl(enemy,w,distance)
                local armed=not enemy:IsDisarmed() or (lock>0 and w.armed)
                local attack=armed and enemy:GetAttackDamage() or 0
                if salveWindow then
                    local key=J.GetObservedSourceKey(bot,enemy)
                    -- A fresh sighting replaces the old contact. An absent
                    -- archer can delay a Salve by at most one attack cycle.
                    if contacts then contacts[key]=nil end
                    if attack>0 and attackRange>326 and distance<=attackRange
                        and not enemy:IsStunned() and not enemy:IsDisarmed() then
                        witness(enemy,key,attackRange,math.min(interval,fragileRecoveryWindow))
                    end
                end
                local extra,remaining,magic=observedGuaranteedAttackBonus(enemy)
                if not armed then extra,magic=0,0 end
                local hitsDamage={}
                local function plannedAttacks(window,fromDistance,blocked,planLimit)
                    local delay=math.max(0,fromDistance-attackRange)/move+point
                    if (attack<=0 and extra<=0 and magic<=0) or window<delay then return 0 end
                    local hits=1+math.floor((window-delay)/interval)
                    local limit=planLimit or (blocked and blocked.limit) or horizon
                    local start=limit-window
                    local guaranteed=extra>0 and math.max(0,math.min(hits,math.ceil((remaining-start-delay)/interval))) or 0
                    if blocked then
                        local walk=math.max(0,fromDistance-attackRange)/move
                        local reached=start+walk
                        if reached>blocked.at and start<blocked.ends then
                            reached=reached+blocked.ends-math.max(start,blocked.at)
                        end
                        local swing=reached
                        hits,guaranteed=0,0
                        while swing+point<=limit do
                            if swing<blocked.ends and swing+point>=blocked.at then swing=blocked.ends end
                            if swing+point>limit then break end
                            hits=hits+1
                            if extra>0 and swing+point<remaining then guaranteed=guaranteed+1 end
                            swing=swing+interval
                        end
                    end
                    local key=hits..":"..guaranteed
                    if hitsDamage[key]==nil then
                        local damage=bot:GetActualIncomingDamage(hits*attack+guaranteed*extra,DAMAGE_TYPE_PHYSICAL)
                        if magic>0 then damage=damage+bot:GetActualIncomingDamage(hits*magic,DAMAGE_TYPE_MAGICAL) end
                        hitsDamage[key]=damage
                    end
                    return hitsDamage[key]
                end
                local budget,bestSpell=plannedAttacks(horizon-lock,after),0
                local observedReach=attackRange
                local spells,seen={},{}
                local mana,regen,maxMana
                local legacyChannelBudget,legacyChannelSpell,legacyChannelName,legacyChannelCost=0,0,nil,0
                for slot=0,5 do
                    local a=enemy:GetAbilityInSlot(slot)
                    if a~=nil and not seen[a] and a:IsTrained() and not a:IsPassive() and not a:IsHidden()
                        and not (aim and samePublicSource(bot,aim.source,enemy)
                            and a:GetName()==aim.abilityName and a:GetLevel()==aim.abilityLevel) and a:GetTargetTeam()~=1 then
                        seen[a]=true
                        if mana==nil then
                            mana=math.max(0,enemy:GetMana())
                            regen=type(enemy.GetManaRegen)=="function" and math.max(0,enemy:GetManaRegen()) or 0
                            local maximum
                            if type(enemy.GetMaxMana)=="function" then
                                local ok,value=pcall(function()return enemy:GetMaxMana()end)
                                if ok and type(value)=="number" and value==value and value>=0 and value<math.huge then maximum=value end
                            end
                            -- Unknown maximum cannot certify that observed
                            -- regen is unusable. Time still bounds that regen.
                            maxMana=maximum and math.max(mana,maximum) or math.huge
                        end
                        local raw=math.max(a:GetAbilityDamage(),a:GetSpecialValueFloat("damage"))
                        if raw>0 then
                            local castRange=a:GetCastRange()
                            local range=castRange
                            if range<=0 then range=a:GetAOERadius() end
                            local forecastControl=estimateFreshControl and observedInterruptSkills[a:GetName()]
                            if forecastControl then range=math.max(range,a:GetAOERadius())+32 end
                            range=math.max(0,range);observedReach=math.max(observedReach,range)
                            if laneBudget and not landingDeadline then
                                -- Keep the direct approach allowance out of unseen-contact memory.
                                range=laneInstantControlReach(a,castRange) or range
                            end
                            local kind=a:GetDamageType()
                            if kind~=DAMAGE_TYPE_PHYSICAL and kind~=DAMAGE_TYPE_PURE then kind=DAMAGE_TYPE_MAGICAL end
                            local damage=bot:GetActualIncomingDamage(raw*(1+enemy:GetSpellAmp()),kind)
                            local speed=forecastControl and controlProjectileSpeed(a) or a:GetSpecialValueFloat("projectile_speed")
                            local spell={name=a:GetName(),cost=math.max(0,a:GetManaCost()),point=math.max(0,a:GetCastPoint()),range=range,
                                speed=math.max(0,speed),ready=observedSpellWait(bot,enemy,a,laneBudget and not landingDeadline),damage=damage}
                            if laneBlast and spell.name=="skeleton_king_hellfire_blast" then
                                spell.speed=math.max(0,controlProjectileSpeed(a))
                                spell.blast=blastSchedule(bot,enemy,a,kind)
                                -- Require our modifier and a public release from
                                -- a still-visible source at this same rank.
                                if activeBlast and spell.ready>0 and spell.blast then
                                    local tail=blastTail(spell.blast,horizon,activeBlast)
                                    activeTail=math.max(activeTail or 0,tail)
                                end
                            end
                            if spell.name=="warlock_shadow_word" then
                                local duration=a:GetSpecialValueFloat("duration")
                                if duration>0 then spell.rate=damage;spell.duration=duration end
                                local effect=bot.publicWordEffects.effects[J.GetObservedSourceKey(bot,enemy)]
                                spell.budgeted=effect and (effect.budgetedDamage or 0) or 0
                                if not spell.rate then spell.damage=math.max(0,spell.damage-spell.budgeted) end
                            end
                            local channel=type(a.GetChannelTime)=="function" and a:GetChannelTime() or 0
                            if channel>0 then
                                -- The generic direct-damage datum is not a
                                -- complete channel tick model. Keep its old
                                -- isolated estimate, never mix guessed ticks
                                -- into the direct-spell sequence.
                                local delay=forecastControl and visibleControlHitTime(bot,enemy,a)
                                    or lock+math.max(0,after-range)/move+spell.point+(speed>0 and after/speed or 0)
                                if mana>=spell.cost and delay<=horizon then
                                    local total=damage+attackDamage(enemy,horizon-delay,delay)
                                    if total>legacyChannelBudget then
                                        legacyChannelBudget,legacyChannelSpell,legacyChannelName,legacyChannelCost=total,damage,spell.name,spell.cost
                                    end
                                end
                            else spells[#spells+1]=spell end
                        end
                    end
                end
                local plan
                if #spells>0 and lock<=horizon then
                    local pool=math.min(maxMana,mana+regen*lock)
                    budget,bestSpell,plan=visibleCasterPlan(horizon,after,pool,maxMana,regen,move,spells,plannedAttacks,lock)
                    local cost=0
                    if w and w.restore>0 and pool<maxMana then
                        for _,spell in ipairs(spells) do cost=cost+spell.cost end
                    end
                    if cost>pool then
                        -- Compare alternatives, never add two mutually exclusive casts.
                        local boosted=math.min(maxMana,pool+w.restore)
                        local total,magic,possible=visibleCasterPlan(horizon,after,boosted,maxMana,regen,move,spells,plannedAttacks,lock)
                        if total>math.max(budget,legacyChannelBudget) then
                            possible.reserve=boosted-pool
                            budget,bestSpell,plan=total,magic,possible
                        end
                    end
                end
                if legacyChannelBudget>budget then
                    budget,bestSpell=legacyChannelBudget,legacyChannelSpell
                    plan={path="channel:"..legacyChannelName,cost=legacyChannelCost,states=0}
                end
                if plan then
                    plan.source,plan.damage=enemy:GetUnitName(),budget
                    result.heroPlans[#result.heroPlans+1]=plan
                end
                if aim and samePublicSource(bot,aim.source,enemy) then
                    local ability = aim.ability
                    local speed = ability:GetSpecialValueFloat("projectile_speed")
                    if speed > 0 then
                        local windup = math.max(0, ability:GetCastPoint() - (aim.seenAt - aim.firstSeen))
                        result.aimedImpactSeconds = windup + distance / speed
                        if result.aimedImpactSeconds <= horizon then
                            local raw = math.max(ability:GetAbilityDamage(), ability:GetSpecialValueFloat("damage"))
                            result.aimedImpactDamage = bot:GetActualIncomingDamage(raw * (1 + enemy:GetSpellAmp()),
                                ability:GetDamageType())
                            -- The source isn't starting a fresh spell and auto
                            -- attack combo at the same time as this observed shot.
                            aimAdditionalDamage = math.max(0, result.aimedImpactDamage - budget)
                        end
                    end
                end
                if captureLaneContacts then
                    result.heroObservations[enemy] = {damage=budget,location=enemy:GetLocation(),
                        move=enemy:GetCurrentMovementSpeed(),reach=observedReach,player=contactPlayer,
                        identity=contactKey,name=contactName}
                    -- Numeric counterfactual only. Do not mutate the actual
                    -- public state, spend mana, cancel an order or suppress DOT.
                    if horizon==3 and not landingDeadline then
                        result.heroObservations[enemy].controlBudget=function(at,ends)
                            if not (at>=0 and ends>at) or at>=horizon then return 0 end
                            if legacyChannelBudget>0 then return 0 end
                            local limit=math.min(horizon,ends)
                            local function projection(block)
                                -- This projection ends before the outer horizon;
                                -- all buff release times still start at now.
                                local function attacks(window,distance,blocked)
                                    return plannedAttacks(window,distance,blocked,limit)
                                end
                                local damage=attacks(limit-lock,after,block)
                                if #spells>0 and lock<=limit then
                                    local pool=math.min(maxMana,mana+regen*lock)
                                    damage=visibleCasterPlan(limit,after,pool,maxMana,regen,move,spells,attacks,lock,block)
                                    if w and w.restore>0 and pool<maxMana then
                                        local more=visibleCasterPlan(limit,after,math.min(maxMana,pool+w.restore),maxMana,regen,move,spells,attacks,lock,block)
                                        damage=math.max(damage,more)
                                    end
                                end
                                return damage
                            end
                            return math.max(0,projection(nil)-projection({at=at,ends=ends,limit=limit}))
                        end
                    end
                end
                if tpAttacks then
                    -- Only a unique current primary can match a refreshed projectile wrapper.
                    local key=J.GetObservedSourceKey(bot,enemy)
                    if type(key)=="string" then tpAttacks[key]={unit=enemy,planned=budget,incoming=0} end
                end
                if budget>0 then result.heroThreatSources[enemy]=true end
                result.heroDamage = result.heroDamage+budget
                result.spellDamage = result.spellDamage+bestSpell
                observeFieldSource(enemy)
            end
        end
    end
    local survival = bot:GetHealth() + math.max(0, bot:GetHealthRegen()) * horizon
    local admission = bot.publicTeleportAdmission
    local opposingTeam = GetOpposingTeam()
    local counted = {}
    local function addFocusedMinions(list)
        for _,unit in pairs(list) do
            if unit ~= nil and not counted[unit] and not unit:IsNull() and unit:CanBeSeen() and J.IsValid(unit)
                and not unit:IsHero() and unit:GetTeam()~=bot:GetTeam()
                and GetUnitToUnitDistance(bot,unit)<=1200 then
                counted[unit]=true
                if salveWindow and unit:GetTeam()==opposingTeam then
                    local burst=salveBursts[unit:GetUnitName()]
                    if burst then
                        if contacts then contacts[unit]=nil end
                        if GetUnitToUnitDistance(bot,unit)<=burst.radius then
                            witness(unit,unit,burst.radius,burst.delay)
                        end
                    end
                end
                -- An active aura can hurt us while its visible source attacks
                -- somebody else. Observe it before the physical-focus filter.
                observeFieldSource(unit)
                local focused = hasOwnAttackTarget(bot,unit)
                local previouslyObserved = admission and admission[unit] ~= nil
                if focused or previouslyObserved or unit == returnTarget then
                    local damage = attackDamage(unit,horizon)
                    -- A hypothetical return must never inflate the standing
                    -- damage budget (or the independent TP and item checks).
                    if unit == returnTarget and not focused and damage >= survival then
                        result.lethalReturn = true
                    end
                    local ordinaryCreep = isUnownedLaneCreep(unit)
                    if not ordinaryCreep and unit:GetTeam() == opposingTeam then
                        -- One quiet sample does not clear a pursuing summon.
                        -- Remember its last public position, never its live
                        -- target in fog. Imp explosions retain their own timer.
                        if salveWindow and focused and damage>0 and not salveBursts[unit:GetUnitName()] then
                            local reach,known=J.GetAttackContactRange(unit,bot)
                            local speed=unit:GetCurrentMovementSpeed()
                            if known and speed>=0 and speed<math.huge then
                                witness(unit,unit,reach+speed*fragileRecoveryWindow,fragileRecoveryWindow,"summon")
                            end
                        end
                        if focused and damage >= survival then
                            result.lethalMinionSources[unit] = true
                        elseif previouslyObserved and damage < survival then
                            result.clearedMinionSources[unit] = true
                        end
                    end
                    if focused then
                        result.minionDamage=result.minionDamage+damage
                        if ordinaryCreep then result.recoveryChipDamage=result.recoveryChipDamage+damage end
                    end
                end
            end
        end
    end
    addFocusedMinions(bot:GetNearbyCreeps(1200,true))
    addFocusedMinions(bot:GetNearbyNeutralCreeps(1200))
    -- R397: focused non-creep summons can be absent from both nearby
    -- creep catalogues. Their attacks do not require an active ground
    -- effect. Merge the visible catalogue through the same bounded,
    -- de-duplicated physical/aura observer; it owns no actions.
    addFocusedMinions(GetUnitList(UNIT_LIST_ENEMIES) or {})
    for _,field in ipairs(groundDamage) do
        if bot:HasModifier(field[1]) then
            result.fieldPresent = true
            local dps = observed[field[1]]
            if dps == nil then result.unknownField=true
            else result.fieldDamage=result.fieldDamage+bot:GetActualIncomingDamage(dps*horizon,DAMAGE_TYPE_MAGICAL) end
        end
    end
    result.damage = result.heroDamage+result.fieldDamage+result.minionDamage
    -- A launched tower shot can outlive target lock, or even the scan
    -- radius. Match stationary sources within this sample by their public
    -- positions, independently of Lua handle refreshes.
    local laneShots=laneBudget and not landingDeadline and next(projectiles)
        and DotaTime()>=0 and DotaTime()<600
    local towerPlans,towerFlights
    local function towerKey(unit)
        local loc=unit:GetLocation()
        return loc.x.."/"..loc.y
    end
    for _,tower in pairs(bot:GetNearbyTowers(900,true)) do
        if tower ~= nil and not tower:IsNull() and tower:CanBeSeen() and tower:IsAlive() and hasOwnAttackTarget(bot,tower) then
            local damage = attackDamage(tower,horizon)
            if laneShots then
                towerPlans=towerPlans or {}
                towerPlans[towerKey(tower)]=damage
            end
            result.towerDamage = result.towerDamage+damage
            result.damage = result.damage+damage
        end
    end
    if activeTail then result.possibleDotDamage=result.possibleDotDamage+activeTail end
    local recoveryProjectileChipDamage=0
    local aimedProjectileDamage=0
    local countedShots=(tpAttacks or laneShots) and {}
    for _,p in pairs(projectiles) do
        local source = p.caster
        if source == nil or source:IsNull() or (landingDeadline and not source:CanBeSeen()) then
            result.unknownProjectile=true
        elseif not (countedShots and countedShots[p]) and source:GetTeam() ~= bot:GetTeam() then
            if not source:CanBeSeen() then
                -- The incoming hostile projectile is public; the caster's
                -- current attack/spell stats in fog are not. Preserve uncertainty.
                result.unknownProjectile=true
            else
                local raw,kind = 0,DAMAGE_TYPE_PHYSICAL
                if p.is_attack then raw = source:GetAttackDamage()
                elseif p.ability ~= nil then
                    raw = math.max(p.ability:GetAbilityDamage(),p.ability:GetSpecialValueFloat("damage"))
                    kind = p.ability:GetDamageType()
                    if kind ~= DAMAGE_TYPE_PHYSICAL and kind ~= DAMAGE_TYPE_PURE then kind = DAMAGE_TYPE_MAGICAL end
                end
                local eta
                local blastFlight=laneBlast and not p.is_attack and p.ability~=nil
                    and p.ability:GetName()=="skeleton_king_hellfire_blast"
                if (landingDeadline or blastFlight) and p.location~=nil then
                    local speed=p.is_attack and source:GetAttackProjectileSpeed()
                        or (p.ability~=nil and controlProjectileSpeed(p.ability) or 0)
                    if speed>0 then eta=GetUnitToLocationDistance(bot,p.location)/speed end
                end
                local aimedProjectile = landingDeadline and not p.is_attack and p.ability ~= nil
                    and p.ability:GetName() == "sniper_assassinate"
                if aimedProjectile and aim and samePublicSource(bot,aim.source,source) then
                    -- Actual flight supersedes the estimated windup of this
                    -- shot, including when it will land after the TP.
                    aimAdditionalDamage = 0
                    result.aimedImpactSeconds = nil
                    result.aimedImpactDamage = nil
                end
                if (eta==nil or eta<=horizon) and raw > 0 then
                    local damage=bot:GetActualIncomingDamage(raw,kind)
                    if blastFlight and eta then
                        local schedule=blastSchedule(bot,source,p.ability,kind)
                        damage=damage+blastTail(schedule,horizon-eta)
                    end
                    result.projectileDamage=result.projectileDamage+damage
                    if countedShots then
                        countedShots[p]=true
                        if tpAttacks and p.is_attack and not p.ability and eta~=nil then
                            local entry=tpAttacks[J.GetObservedSourceKey(bot,source)]
                            if entry then entry.incoming=entry.incoming+damage end
                        end
                    end
                    if aimedProjectile then aimedProjectileDamage = aimedProjectileDamage + damage end
                    if laneShots and p.is_attack and source:IsTower() then
                        local key=towerKey(source)
                        towerFlights=towerFlights or {}
                        towerFlights[key]=(towerFlights[key] or 0)+damage
                    elseif p.is_attack and isUnownedLaneCreep(source) then
                        recoveryProjectileChipDamage=recoveryProjectileChipDamage+damage
                    end
                end
            end
        end
    end
    -- Only ordinary lane commitments use this partition. A creep volley,
    -- tower fire and a hero spell are independent. Within each group the
    -- launched shots are a floor on the plan, never a second copy of it.
    if laneShots and (towerFlights or recoveryProjectileChipDamage>0) then
        local planned=result.damage-result.towerDamage-result.recoveryChipDamage
        local airborne=result.projectileDamage-recoveryProjectileChipDamage
        local towers=result.towerDamage
        for key,amount in pairs(towerFlights or {}) do
            towers=towers+math.max(0,amount-(towerPlans and towerPlans[key] or 0))
            airborne=airborne-amount
        end
        local merged=towers+math.max(result.recoveryChipDamage,recoveryProjectileChipDamage)
            +math.max(planned,airborne)
        result.laneShotExtra=merged-math.max(result.damage,result.projectileDamage)
        result.damage=merged
    end
    -- Recovery separately distinguishes interruption from chip damage.
    result.recoveryBreakDamage=math.max(result.damage-result.recoveryChipDamage,
        result.projectileDamage-recoveryProjectileChipDamage)+result.dotDamage+result.possibleDotDamage+result.wordAreaDamage+result.linearSpellDamage
    result.recoveryChipDamage=math.max(result.recoveryChipDamage,recoveryProjectileChipDamage)
    -- For TP, the same hero's reachable attacks, spell/attack plan and
    -- predicted aim overlap. Raise only its own floor, once per sample.
    -- Keep the whole-projectile floor below for all other flight evidence.
    if tpAttacks then
        for _,entry in pairs(tpAttacks) do
            local extra=entry.incoming-entry.planned
            if extra>0 then
                result.damage=result.damage+extra
                result.heroThreatSources[entry.unit]=true
                if aim and samePublicSource(bot,aim.source,entry.unit) then
                    aimAdditionalDamage=math.max(0,aimAdditionalDamage-extra)
                end
            end
        end
    end
    local dots = result.dotDamage + result.possibleDotDamage + result.wordAreaDamage + result.linearSpellDamage
    local withoutAimedDamage = math.max(result.damage, result.projectileDamage - aimedProjectileDamage) + dots
    result.damage = math.max(result.damage + aimAdditionalDamage, result.projectileDamage) + dots
    result.lethal = result.damage >= survival
    -- Ordinary walking does not disjoint a confirmed tracking shot. Keep
    -- the ordinary cancel rule if independent damage or a field is unsafe.
    result.aimedDamageOnlyLethal = result.lethal and withoutAimedDamage < survival
    if aimAdditionalDamage > 0 then result.heroThreatSources[aim.source] = true end
    -- Unknown is not fabricated lethal damage: it denies stationary commitments
    -- until the public effect clears or a visible source supplies its value.
    result.disengage = result.lethal or result.unknownField
    result.unsafe = result.disengage or result.unknownProjectile or result.unknownDot or result.unknownPhysicalContact
    -- Record where the public input is actually observed, including during
    -- retreat/stun frames in which the item selector cannot run. Retain only
    -- identities and observation time, never live private reads of fog units.
    if result.unsafe and not bot:HasModifier("modifier_teleporting") then
        if next(result.heroThreatSources) then
            rememberTeleportHazards(bot,result.heroThreatSources)
        end
        if next(result.lethalMinionSources) then
            rememberTeleportHazards(bot,result.lethalMinionSources)
        end
    end
    return result
end

-- TP-LIFECYCLE: one read-only decision for admission and the live channel.
-- Metadata identifies mechanics, never an opponent or a team strategy.
local channelInterruptNames = {
    -- Assassinate has a base mini-stun even without a duration special.
    sniper_assassinate=true,
    shadow_shaman_voodoo=true,lion_voodoo=true,shadow_shaman_shackles=true,
    bane_fiends_grip=true,pudge_dismember=true,batrider_flaming_lasso=true,
    axe_berserkers_call=true,legion_commander_duel=true,winter_wyvern_winters_curse=true,
    disruptor_glimpse=true,vengefulspirit_nether_swap=true,pudge_meat_hook=true,
    item_sheepstick=true,item_cyclone=true,item_wind_waker=true,
    item_rod_of_atos=true,item_gungir=true,item_abyssal_blade=true,
}
local channelPiercesImmunity = {
    bane_fiends_grip=true,pudge_dismember=true,batrider_flaming_lasso=true,
    axe_berserkers_call=true,legion_commander_duel=true,winter_wyvern_winters_curse=true,
    enigma_black_hole=true,beastmaster_primal_roar=true,warlock_rain_of_chaos=true,
    vengefulspirit_nether_swap=true,pudge_meat_hook=true,item_abyssal_blade=true,
}
local channelInterruptDurations = {
    "stun_duration","ministun_duration","mini_stun_duration","min_stun_duration",
    "max_stun_duration","stun_min","stun_max","bash_duration","root_duration",
    "ensnare_duration","fear_duration","hex_duration","knockback_duration",
    "lift_duration","taunt_duration",
}
local function interruptsChannel(ability)
    if ability==nil or not ability:IsTrained() or ability:IsPassive() or ability:IsHidden() then return false end
    if channelInterruptNames[ability:GetName()]
        or (J.Skill.sStunProjectileAbilityIndex or {})[ability:GetName()] then return true end
    for _,key in ipairs(channelInterruptDurations) do
        if ability:GetSpecialValueFloat(key)>0 then return true end
    end
    return false
end
local function visibleChannelControl(bot, seconds, boundTarget, laneBudget)
    local enemies = GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}
    local projectiles = bot:GetIncomingTrackingProjectiles() or {}
    registerPublicSources(bot,{enemies})
    observePublicAlias(bot,boundTarget)
    for _,projectile in pairs(projectiles) do observePublicAlias(bot,projectile.caster) end
    if boundTarget or laneBudget then observeInterruptCasts(bot, enemies, projectiles) end

    local function blocks(ability)
        return interruptsChannel(ability)
            and (not bot:IsMagicImmune() or channelPiercesImmunity[ability:GetName()])
    end
    -- A launched disable uses its remaining flight, even if the caster has
    -- already spent all mana. Unknown speed/location still poses a threat.
    for _, projectile in pairs(projectiles) do
        local caster, ability = projectile.caster, projectile.ability
        if not projectile.is_attack and caster ~= nil and not caster:IsNull() and caster:CanBeSeen()
            and caster:GetTeam() ~= bot:GetTeam() and blocks(ability) then
            local speed = controlProjectileSpeed(ability)
            local eta = projectile.location and speed > 0
                and GetUnitToLocationDistance(bot, projectile.location) / speed or 0
            if eta <= seconds then return ability:GetName(), eta, caster end
        end
    end
    local function arrival(enemy, ability)
        if not blocks(ability) or ability:GetTargetTeam() == 1 then return nil end
        local eta = visibleControlHitTime(bot, enemy, ability, laneBudget)
        return eta <= seconds and eta or nil
    end
    for _, enemy in pairs(enemies) do
        if enemy ~= nil and not enemy:IsNull() and enemy:CanBeSeen() and not samePublicSource(bot,enemy,boundTarget)
            and J.IsValidHero(enemy) and not J.IsSuspiciousIllusion(enemy) then
            for slot=0,5 do
                local ability = enemy:GetAbilityInSlot(slot)
                local eta = arrival(enemy, ability)
                if eta ~= nil then return ability:GetName(), eta, enemy end
            end
            if type(enemy.GetItemInSlot) == "function" then
                for slot=0,5 do
                    local item = enemy:GetItemInSlot(slot)
                    local eta = arrival(enemy, item)
                    if eta ~= nil then return item:GetName(), eta, enemy end
                end
            end
        end
    end
    return nil
end


function J.GetTeleportDecision(bot,item)
    if bot==nil or bot:IsNull() or not bot:IsAlive() then
        if bot~=nil and not bot:IsNull() then
            bot.publicSourceIdentity=nil; bot.publicTeleportAdmission=nil; bot.publicAimedCast=nil; bot.publicInterruptCasts=nil
        end
        return {state="deny",reason="invalid-actor",canStart=false,cancel=false,risk={}}
    end
    local ongoing=bot:HasModifier("modifier_teleporting")
    local seconds=ongoing and ownModifierRemaining(bot,"modifier_teleporting") or nil
    local unknown=ongoing and seconds==nil
    if not ongoing then
        seconds=item~=nil and item:GetChannelTime() or 3
        if seconds<=0 then seconds=3 end
        if item~=nil then seconds=seconds+math.max(0,item:GetCastPoint()) end
    end
    -- With missing own timing, wait for a fresh observation rather than
    -- fabricating a new full-length channel and canceling a possibly safe TP.
    local risk=J.GetVisibleThreatBudget(bot,seconds or 0,true)
    local reason=nil
    if J.HasFiniteLife(bot) then
        local life=ownModifierRemaining(bot,"modifier_skeleton_king_reincarnation_scepter_active")
        risk.tpLife=life or -1
        if life==nil or (seconds~=nil and life<=seconds) then
            reason="life-before-landing"
        elseif not ongoing then
            -- The usual scroll goals need the bot to survive at its destination.
            -- Landing before forced death does not make a new TP useful.
            reason="finite-life"
        end
    end
    if not ongoing and bot:IsRooted() then reason=reason or "rooted" end
    if not ongoing then
        local control,delay,controller=visibleChannelControl(bot,seconds)
        risk.tpControl=control;risk.tpControlArrival=delay
        if control~=nil then reason=reason or "visible-control" end
        if risk.unsafe then
            reason = reason or (risk.aimedDamageOnlyLethal and "aimed-impact-before-landing" or "unsafe-start")
        end
        -- TP-ADMISSION-CONTINUITY: retain actual recent public hero hazards
        -- and independently lethal focused enemy units. A missing source
        -- or a momentary loss of an attack target does not confirm clearance.
        -- The same decision governs selection and the sole item writer.
        local at=DotaTime()
        if controller~=nil then rememberTeleportHazards(bot,{[controller]=true}) end
        local observations=bot.publicTeleportAdmission
        if reason==nil and observations~=nil then
            local latest=nil
            for source,observedAt in pairs(observations) do
                -- Positive current evidence may clear this source. A different
                -- visible source cannot clear or extend an unseen source.
                if observedAt>at or at>=observedAt+seconds
                    or risk.visibleSourceKeys[source] or risk.visibleHeroSources[source] or risk.clearedMinionSources[source] then
                    observations[source]=nil
                else
                    latest=math.max(latest or observedAt,observedAt)
                end
            end
            if next(observations)==nil then bot.publicTeleportAdmission=nil end
            if latest~=nil then
                reason="recent-threat-not-cleared"
                risk.tpRecentThreatAge=at-latest
                risk.tpClearDeadline=latest+seconds
            end
        end
        -- Deferred calls never renew the observation. Only a fresh public
        -- threat does. Already-running TP keeps its actual remaining-time decision.
    elseif not unknown and risk.disengage and (risk.unknownField or not risk.aimedDamageOnlyLethal) then
        reason=reason or "unsafe-before-landing"
    end
    local state=ongoing and (reason~=nil and "cancel" or (unknown and "hold-unknown-time" or "hold"))
        or (reason~=nil and "deny" or "start")
    risk.tpState=state;risk.tpSeconds=seconds or -1;risk.tpReason=reason or "none"
    return {state=state,reason=risk.tpReason,canStart=state=="start",cancel=state=="cancel",risk=risk}
end


function J.GetFlaskHealing(item,unit)
    if item==nil or item.GetSpecialValueFloat==nil then return unit==GetBot() and 500 or 550,0 end
    local rate=item:GetSpecialValueFloat("health_regen")
    local duration=item:GetSpecialValueFloat("buff_duration")
    if rate<=0 or duration<=0 then return unit==GetBot() and 500 or 550,0 end
    -- Current Salve keeps its duration on allies and halves the regen rate.
    if unit~=GetBot() then rate=rate*0.5 end
    return rate*duration,rate
end

-- These own-target effects proved periodic hostile damage in R307-R309.
-- Do not infer source stats in fog or treat conditional Bonds / slows as ticks.
local recoveryDamageModifiers={
    "modifier_warlock_golem_permanent_immolation_debuff",
    "modifier_skeleton_king_hellfire_blast",
    "modifier_shadow_shaman_shackles",
}
-- With safe nonbreakable recovery through the end of a previously
-- damaging link, save the Salve. Missing timers keep the ordinary rule.
local function tangoCoversLinkedRecovery(unit,risk)
    if not risk.linkedRecoveryEnd or risk.damage>0 or risk.unsafe
        or not unit:HasModifier("modifier_tango_heal") or unit:GetHealthRegen()<=0 then return false end
    local left=ownModifierRemaining(unit,"modifier_warlock_fatal_bonds")
    local tango=ownModifierRemaining(unit,"modifier_tango_heal")
    return left and left>0 and DotaTime()+left<=risk.linkedRecoveryEnd+0.1
        and tango and tango<math.huge and tango>=left
end

-- One recovery admission for self and gifts, at selection and again
-- before issue. Evidence may expire, but cannot create combat damage,
-- move a unit or reserve a destination.
local function pendingSalveExposure(unit,item,risk)
    if risk.linkedHealthLossAge~=nil then return "linked-health-loss" end
    if tangoCoversLinkedRecovery(unit,risk) then return "linked-tango-cover" end
    local at=DotaTime()
    if at<0 or at>=600 then return end
    local leg=unit.publicLaneRetreat
    if leg and leg.sideSafety and leg.goal and leg.goal.kind=="cover" and not leg.completed
        and leg.started<=at and at<leg.deadline and leg.destination
        and GetUnitToLocationDistance(unit,leg.destination)>laneRetreatArrivalDistance then
        return "unfinished-cover"
    end
    if unit.publicSalveContacts then
        local p=unit:GetLocation()
        for _,last in pairs(unit.publicSalveContacts) do
            if at>=last.at and at<=last.untilAt and (p.x-last.x)^2+(p.y-last.y)^2<=last.radius^2 then
                return last.kind=="summon" and "recent-summon-focus" or "recent-salve-contact"
            end
        end
    end
    -- A newly arrived donor has no history of the recipient's HP.
    -- Two nearby allies with the same expiring link can still share
    -- chip damage. Bound any delay by the same four-second quiet
    -- interval already required before an ally gift.
    local bonds="modifier_warlock_fatal_bonds"
    if unit~=GetBot() and unit:GetTeam()==GetBot():GetTeam() and unit:CanBeSeen()
        and unit:HasModifier(bonds) then
        local left=ownModifierRemaining(unit,bonds)
        local total,rate=J.GetFlaskHealing(item,unit)
        if left and left>0 and left<=4 and rate>0 and left<total/rate then
            for _,ally in pairs(unit:GetNearbyHeroes(900,false,BOT_MODE_NONE)) do
                if ally~=unit and not ally:IsNull() and ally:CanBeSeen() and ally:IsAlive()
                    and ally:GetTeam()==unit:GetTeam() and not ally:IsIllusion()
                    and GetUnitToUnitDistance(unit,ally)<=900 and ally:HasModifier(bonds) then
                    local other=ownModifierRemaining(ally,bonds)
                    if other and other>0 and math.abs(other-left)<=0.1 then return "shared-link-gift" end
                end
            end
        end
    end
end

function J.CanSustainRecovery(unit,item)
    if unit == nil or unit:IsNull() or not unit:IsAlive() then return false,nil end
    local horizon=fragileRecoveryWindow
    local risk=J.GetVisibleThreatBudget(unit,horizon)
    local reason=nil
    if J.HasFiniteLife(unit) then reason="finite-life"
    elseif risk.fieldPresent or risk.unknownProjectile or risk.unknownDot then reason="active-or-unknown-damage"
    elseif risk.recoveryBreakDamage>0 then reason="breaking-damage"
    else reason=pendingSalveExposure(unit,item,risk) end
    if not reason and risk.recoveryChipDamage>0 then
        local _,rate=J.GetFlaskHealing(item,unit)
        if risk.lethal or rate+math.max(0,unit:GetHealthRegen())<=risk.recoveryChipDamage/horizon then
            reason="chip-exceeds-recovery"
        end
    end
    local donor=GetBot()
    if donor.xingyiLaneSafetyTrace==true and (reason=="linked-tango-cover" or reason=="unfinished-cover"
        or reason=="recent-summon-focus" or reason=="shared-link-gift")
        and (not donor.publicSalveTraceAt or DotaTime()-donor.publicSalveTraceAt>=1) then
        donor.publicSalveTraceAt=DotaTime()
        print(string.format("[XY salve-yield] t=%.3f donor=%s recipient=%s reason=%s linkEnd=%.3f",
            DotaTime(),donor:GetUnitName(),unit:GetUnitName(),reason,risk.linkedRecoveryEnd or -1))
    end
    if reason==nil then
        for _,modifier in ipairs(recoveryDamageModifiers) do
            if unit:HasModifier(modifier) then reason="active-damage:"..modifier;break end
        end
    end
    -- Defer a nonurgent gift only while safe. Existing regen (including
    -- Tango) must put the ally below the full-Salve deficit within this
    -- risk window, and both effects together would cap HP before either ends.
    if reason==nil and risk.damage==0 and not risk.unsafe
        and unit~=GetBot() and unit:GetTeam()==GetBot():GetTeam() and unit:CanBeSeen()
        and unit:HasModifier("modifier_tango_heal") then
        local remaining=ownModifierRemaining(unit,"modifier_tango_heal")
        local total,rate=J.GetFlaskHealing(item,unit)
        local regen=unit:GetHealthRegen()
        if remaining and remaining>0 and remaining<math.huge and rate>0 and regen>0 and regen<math.huge then
            local overlap=math.min(remaining,total/rate)
            local missing=unit:GetMaxHealth()-unit:GetHealth()
            if missing<=unit:GetHealth() and missing<total+regen*math.min(horizon,overlap)
                and missing<(regen+rate)*overlap then
                reason="ally-tango-overlap"
                local donor=GetBot()
                if donor.xingyiLaneSafetyTrace==true and (not donor.publicSalveTraceAt or DotaTime()-donor.publicSalveTraceAt>=1) then
                    donor.publicSalveTraceAt=DotaTime()
                    print(string.format("[XY salve-yield] t=%.3f donor=%s recipient=%s missing=%.1f regen=%.1f remaining=%.2f heal=%.1f",
                        DotaTime(),donor:GetUnitName(),unit:GetUnitName(),missing,regen,remaining,total))
                end
            end
        end
    end
    risk.recoveryReason=reason or "ready"
    return reason==nil,risk
end

-- Read-only return intent. The existing item dispatcher remains the sole writer.
-- A healthy side-laner near home may TP behind its own tower to an actual
-- allied wave; no neutral task, fog unit or unassigned lane can nominate it.
function J.GetLaneReturnTeleport(bot,item)
    if DotaTime()<0 or DotaTime()>600 or bot:GetActiveMode()~=BOT_MODE_LANING
        or not bot:IsAlive() or bot:IsInvulnerable() or bot:IsRooted()
        or bot:IsCastingAbility() or bot:IsUsingAbility() or bot:IsChanneling()
        or J.HasQueuedAction(bot) or J.IsAttacking(bot)
        or bot:DistanceFromFountain()>1600 or J.GetHP(bot)<0.9 or J.GetMP(bot)<0.8
        or item==nil or not item:IsFullyCastable() then return nil,"not-ready" end
    local lane=bot:GetAssignedLane()
    if lane~=LANE_TOP and lane~=LANE_BOT then return nil,"not-side-lane" end
    local indices=lane==LANE_TOP and {TOWER_TOP_1,TOWER_TOP_2} or {TOWER_BOT_1,TOWER_BOT_2}
    local fountain=J.GetTeamFountain()
    local function distance(a,b)
        return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
    end
    local waves={}
    for _,creep in pairs(GetUnitList(UNIT_LIST_ALLIED_CREEPS)) do
        if creep~=nil and not creep:IsNull() and creep:IsAlive() and isUnownedLaneCreep(creep) then
            local loc=creep:GetLocation()
            local along=GetAmountAlongLane(lane,loc)
            if type(along)=="table" and type(along.distance)=="number" and along.distance<=600 then
                waves[#waves+1]=loc
            end
        end
    end
    local best,bestSaving=nil,15
    for _,index in ipairs(indices) do
        local tower=GetTower(bot:GetTeam(),index)
        if tower~=nil and not tower:IsNull() and tower:IsAlive()
            and tower:GetHealth()>=tower:GetMaxHealth()*0.5
            and not tower:WasRecentlyDamagedByAnyHero(3) then
            local loc=tower:GetLocation()
            local homeDistance=distance(loc,fountain)
            if homeDistance>0 then
                -- TP targeting is within the friendly tower's radius, on its home side.
                local landing=Vector(loc.x+(fountain.x-loc.x)*250/homeDistance,
                    loc.y+(fountain.y-loc.y)*250/homeDistance,loc.z)
                local safe=IsLocationPassable(landing) and not J.IsEnemyHeroAroundLocation(landing,1600)
                for _,enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)) do
                    if enemy~=nil and not enemy:IsNull() and enemy:CanBeSeen() and enemy:IsAlive()
                        and distance(enemy:GetLocation(),landing)<=1600 then safe=false end
                end
                if safe and GetUnitToLocationDistance(bot,landing)>=5500 then
                    for _,wave in ipairs(waves) do
                        if distance(wave,loc)<=2400 then
                            local count=0
                            for _,other in ipairs(waves) do if distance(wave,other)<=800 then count=count+1 end end
                            local seconds=math.max(3,item:GetChannelTime())+math.max(0,item:GetCastPoint())
                            local saving=(GetUnitToLocationDistance(bot,wave)-distance(landing,wave))
                                /math.max(1,bot:GetCurrentMovementSpeed())-seconds
                            if count>=2 and saving>bestSaving then best,bestSaving=landing,saving end
                        end
                    end
                end
            end
        end
    end
    return best,best and "lane-return" or "no-safe-benefit",bestSaving
end


-- Opt-in, bounded observation. A submission is never labelled execution.
function J.TraceLaneSafety(bot,event,risk,destination)
    if bot.xingyiLaneSafetyTrace ~= true then return end
    local at = DotaTime()
    local times = bot.publicLaneTraceTimes or {}
    bot.publicLaneTraceTimes = times
    if times[event] ~= nil and at-times[event] < 1.0 then return end
    times[event] = at
    risk = risk or {}
    local pos = bot:GetLocation()
    local target = bot:GetTarget()
    local targetText = "none"
    if target ~= nil and not target:IsNull() and (target:GetTeam()==bot:GetTeam() or target:CanBeSeen()) then
        targetText=target:GetUnitName()..":"..math.floor(GetUnitToUnitDistance(bot,target))
    end
    local suffix=string.format(" dotKnown=%.1f dotPossible=%.1f dotUnknown=%s wordCount=%d wordArea=%.1f linear=%.1f unknownContact=%s",risk.dotDamage or 0,
        risk.possibleDotDamage or 0,tostring(risk.unknownDot==true),risk.wordCount or 0,risk.wordAreaDamage or 0,risk.linearSpellDamage or 0,tostring(risk.unknownPhysicalContact==true))
    if risk.tpState~=nil then
        suffix=suffix..string.format(" tpState=%s tpSeconds=%.3f tpReason=%s tpControl=%s tpControlArrival=%.3f tpLife=%.3f",
            risk.tpState,risk.tpSeconds,risk.tpReason,tostring(risk.tpControl or "none"),
            risk.tpControlArrival or -1,risk.tpLife or -1)
    end
    if risk.tpRecentThreatAge~=nil then
        suffix=suffix..string.format(" tpRecentThreatAge=%.3f tpClearDeadline=%.3f",
            risk.tpRecentThreatAge,risk.tpClearDeadline)
    end
    if risk.recoveryReason~=nil then
        suffix=suffix..string.format(" recovery=%s breakDamage=%.1f chipDamage=%.1f",risk.recoveryReason,
            risk.recoveryBreakDamage or 0,risk.recoveryChipDamage or 0)
    end
    if (risk.laneShotExtra or 0)>0.01 then
        suffix=suffix..string.format(" laneShotExtra=%.1f",risk.laneShotExtra)
    end
    if risk.linkedHealthLossAge~=nil then suffix=suffix..string.format(" linkedLossAge=%.3f",risk.linkedHealthLossAge) end
    if risk.laneTrackedSources~=nil then
        suffix=suffix..string.format(" laneTracked=%d lanePrimary=%d",risk.laneTrackedSources,risk.laneTrackedIdentities)
    end
    if risk.aimedImpactSeconds then
        suffix = suffix..string.format(" aimedEta=%.3f aimedDamage=%.1f", risk.aimedImpactSeconds, risk.aimedImpactDamage or 0)
    end
    if risk.aimedDamageOnlyLethal then suffix = suffix.." aimedOnlyLethal=true" end
    if risk.reentryDamage ~= nil then
        suffix=suffix..string.format(" reentryDamage=%.1f reentryWindow=%.3f reentryLeg=%s reentryOutcome=%s",
            risk.reentryDamage,risk.reentryWindow,risk.reentryLeg,risk.reentryOutcome)
    end
    if (risk.laneUnresolvedDamage or 0)>0 then
        suffix=suffix..string.format(" laneUnresolved=%.1f laneUnresolvedSources=%d laneUnresolvedAge=%.3f",
            risk.laneUnresolvedDamage,risk.laneUnresolvedSources,risk.laneUnresolvedAge)
    end
    local routeGoal=bot.publicLaneRetreat and bot.publicLaneRetreat.goal
    if routeGoal then
        suffix=suffix..string.format(" retreatGoal=%s goalPoint=%.0f,%.0f",routeGoal.kind,routeGoal.point.x,routeGoal.point.y)
    end
    if risk.controlWindow then
        suffix=suffix..string.format(" controlWindow=%.3f controlDamage=%.1f",risk.controlWindow,risk.controlDamage)
    end
    if risk.heroPlans then
        local summaries={}
        for _,plan in ipairs(risk.heroPlans) do
            if plan.path~="attack" then
                local extra=plan.reserve and string.format("~wand%.0f",plan.reserve) or ""
                summaries[#summaries+1]=plan.source..":"..plan.path..":"..string.format("%.0f",plan.cost)..extra
            end
        end
        if #summaries>0 then suffix=suffix.." heroPlans="..table.concat(summaries,";") end
    end
    if risk.channelControl then
        suffix=suffix..string.format(" channelControl=%s channelArrival=%.3f",
            risk.channelControl,risk.channelArrival)
    end
    if risk.laneExit then suffix=suffix.." tradeExit="..risk.laneExit.reason end
    if bot.publicLaneRetreat and bot.publicLaneRetreat.redirectedAt then
        suffix=suffix..string.format(" redirectAt=%.3f",bot.publicLaneRetreat.redirectedAt)
    end
    if risk.laneExit and risk.laneExit.walkOrigin then suffix=suffix.." walkIntoCrossfire=true" end
    if destination~=nil then suffix=suffix..string.format(" dest=%.0f,%.0f",destination.x,destination.y) end
    print(string.format("[XY safety] t=%.3f event=%s hero=%s mode=%s pos=%.0f,%.0f target=%s queued=%d hp=%d total=%.1f field=%.1f minion=%.1f projectile=%.1f unknownField=%s unknownProjectile=%s%s",
        at,event,bot:GetUnitName(),tostring(bot:GetActiveMode()),pos.x,pos.y,targetText,bot:NumQueuedActions(),bot:GetHealth(),risk.damage or 0,
        risk.fieldDamage or 0,risk.minionDamage or 0,risk.projectileDamage or 0,
        tostring(risk.unknownField==true),tostring(risk.unknownProjectile==true),suffix))
end

-- Shared side-lane safety owns withdrawal and re-entry. Proactive poke
-- keeps its separate pilot eligibility and uses the same reserve.
local laneTradeHealthReserve = 0.30
local laneTradeRiskWindow = 3.0
local laneTradeStep = 600
local laneEmergencyEnd = 12*60
-- The ten-minute limit governs proactive trades. After it, only a real
-- emergency move under lethal hero pressure can start a side-lane leg.
-- Reuse the same arrival, recovery, route and deadline checks.
local function inSideLaneWindow(bot, at, submittedRisk)
    if at < 0 or at > laneEmergencyEnd or not bot:IsAlive() or bot:IsInvulnerable() then
        return false
    end
    if at >= 600 and not (submittedRisk and submittedRisk.disengage
        and submittedRisk.lethal and (submittedRisk.heroDamage or 0) > 0) then
        return false
    end
    local lane = bot:GetAssignedLane()
    return lane ~= nil and (lane == LANE_TOP or lane == LANE_BOT)
        and bot:DistanceFromFountain() > 750
end

local function eligibleForTradeRetreat(bot, at)
    return openingTradeActors[bot:GetUnitName()] and inSideLaneWindow(bot, at) or false
end

-- An issued safety leg keeps its original route and deadline across the
-- lane-window boundary. Ownership alone never starts a new leg.
local function ownsSideLaneLeg(bot,at)
    local leg=bot.publicLaneRetreat
    return leg and leg.sideSafety and bot:IsAlive() and at>=leg.started
        and at<leg.deadline and bot:GetAssignedLane()==leg.lane
        and bot:DistanceFromFountain()>750 or false
end

function J.RequiresLaneRetreatRoute(bot)
    return inSideLaneWindow(bot,DotaTime()) or ownsSideLaneLeg(bot,DotaTime())
end


-- Only a projectile already tracking this visible enemy can reserve the
-- next fraction of a second. No cross-tick claim or queued follow-up.
function J.HasImminentLaneStun(bot, target, spell)
    if not eligibleForTradeRetreat(bot, DotaTime()) or not target:CanBeSeen()
        or target:GetTeam() ~= GetOpposingTeam() or target:IsMagicImmune() then return false end
    for _, p in pairs(target:GetIncomingTrackingProjectiles() or {}) do
        local source, ability = p.caster, p.ability
        if not p.is_attack and p.location and source and not source:IsNull()
            and source:CanBeSeen() and source:GetTeam() == bot:GetTeam()
            and ability and observedInterruptSkills[ability:GetName()] == "stun" then
            local speed = controlProjectileSpeed(ability)
            local eta = speed > 0 and GetUnitToLocationDistance(target, p.location) / speed or math.huge
            -- Allow one short decision window before impact. Cast/channel
            -- interrupts and defensive casts do not use this check.
            if eta <= spell:GetCastPoint() + 0.30 then
                if bot.xingyiLaneSafetyTrace == true and (not bot.stunYieldAt or DotaTime()-bot.stunYieldAt>=0.3) then
                    bot.stunYieldAt = DotaTime()
                    print(string.format("[XY stun-yield] t=%.3f target=%s spell=%s incoming=%s eta=%.3f",
                        DotaTime(),target:GetUnitName(),spell:GetName(),ability:GetName(),eta))
                end
                return true
            end
        end
    end
    return false
end

-- 这里只排除即使立刻出手也赶不上的打断理由，不承诺余下候选一定能打断。
-- 继续进攻仍须走普通分支；已开始持续施法的目标不走这个前摇判断。
function J.IsCastInterruptStillPossible(bot,target,ability)
    if not inSideLaneWindow(bot,DotaTime()) then return true end
    if not target or target:IsNull() or not target:CanBeSeen() or not ability
        or not target:IsCastingAbility() then return false end
    local active=target:GetCurrentActiveAbility()
    -- 现场的正在施法与phase标志不总一致。缺数据只保留原候选，不伪造截止。
    if not active then return true end
    local own,other=ability:GetCastPoint(),active:GetCastPoint()
    local function valid(n)return type(n)=="number" and n==n and n>=0 and n<math.huge end
    if not valid(own) or not valid(other) then return true end
    -- 忽略走近、转身和已经耗掉的敌方前摇，只会让自己更乐观。
    -- 连这个下界都赶不上对方完整前摇，就不能再用“打断”跳过普通准入。
    return own<other
end

-- Own queued channel timing can be zero before the first cast (R401).
-- A missing timing is not proof that a known stationary channel is instant.
-- Prefer a valid native value; otherwise use the owned ability's current
-- special value. This does not inspect enemy readiness or submit an action.
function J.GetOwnChannelDuration(ability)
    if ability==nil then return nil,"missing" end
    local function positive(value)
        return type(value)=="number" and value==value and value>0 and value<math.huge
    end
    local duration=type(ability.GetChannelTime)=="function" and ability:GetChannelTime() or nil
    if positive(duration) then return duration,"native" end
    local special=type(ability.GetSpecialValueFloat)=="function" and ability:GetSpecialValueFloat("channel_time") or nil
    if positive(special) then return special,"special" end
    return nil,"unknown"
end

-- In early side lanes an offensive bind can expose the caster to another controller.
function J.CanStartOffensiveLaneChannel(bot, ability, target)
    if not eligibleForTradeRetreat(bot, DotaTime()) or not target:CanBeSeen() then return true end
    local duration = J.GetOwnChannelDuration(ability)
    if duration==nil then return false end
    local horizon = math.max(0, ability:GetCastPoint()) + duration
    local control, arrival = visibleChannelControl(bot, horizon, target, true)
    if not control then return true end

    local risk = J.GetVisibleThreatBudget(bot, horizon, nil, true)
    if not risk.unsafe and not risk.fieldPresent
        and bot:GetHealth() - risk.damage >= bot:GetMaxHealth() * laneTradeHealthReserve then
        return true
    end
    risk.channelControl, risk.channelArrival = control, arrival
    J.TraceLaneSafety(bot, "lane-channel-denied", risk)
    return false
end

local function keepsClearOfCamp(origin, destination, camp)
    local dx, dy = destination.x-origin.x, destination.y-origin.y
    local lengthSquared = dx*dx+dy*dy
    if lengthSquared==0 then return false end
    for _, hazard in ipairs(camp) do
        local x, y = hazard.location.x-origin.x, hazard.location.y-origin.y
        local along = (x*dx+y*dy)/lengthSquared
        -- If already within reach and moving away, favor a step that exits it.
        along = along<=0 and 1 or math.min(1,along)
        local nearX, nearY = x-along*dx, y-along*dy
        if nearX*nearX+nearY*nearY <= hazard.reach*hazard.reach then return false end
    end
    return true
end

local function laneContact(bot, enemy)
    return {location=enemy:GetLocation(),reach=math.max(0,GetUnitToUnitDistance(enemy,bot)-32),unit=enemy}
end

local function selectLaneRetreatWaypoint(bot, previous, risk, continuing, avoidStall)
    local origin, fountain = bot:GetLocation(), J.GetTeamFountain()
    risk.nextRetreatAnchor=nil
    risk.nextRetreatGoal=nil
    local function available(point, currentLeg)
        return (currentLeg or not previous or J.GetLocationToLocationDistance(point,previous.destination)>laneRetreatArrivalDistance)
            and (not avoidStall or GetUnitToLocationDistance(bot,point)>laneRetreatArrivalDistance)
            and IsLocationPassable(point)
    end
    local camp, obstacles, contacts = {}, {}, {}
    if avoidStall then obstacles[1]={location=previous.destination,reach=32} end
    local radius = risk.carriedDamageRadius or 0
    for _,unit in pairs(bot:GetNearbyNeutralCreeps(1200)) do
        if unit~=nil and not unit:IsNull() and unit:CanBeSeen() and unit:IsAlive()
            and unit:GetTeam()==TEAM_NEUTRAL and (radius>0 or hasOwnAttackTarget(bot,unit)) then
            local hazard={location=unit:GetLocation(),reach=math.max(math.max(radius,unit:GetAttackRange())+32,(J.GetAttackContactRange(unit,bot)))}
            camp[#camp+1]=hazard;obstacles[#obstacles+1]=hazard
        end
    end
    for _,tower in pairs(bot:GetNearbyTowers(1600,true)) do
        if tower~=nil and not tower:IsNull() and tower:CanBeSeen() and tower:IsAlive()
            and tower:GetTeam()~=bot:GetTeam() then
            obstacles[#obstacles+1]={location=tower:GetLocation(),reach=math.max(tower:GetAttackRange()+32,(J.GetAttackContactRange(tower,bot)))}
        end
    end
    for enemy in pairs(risk.heroThreatSources or {}) do
        if enemy~=nil and not enemy:IsNull() and enemy:CanBeSeen() and enemy:IsAlive() then
            -- An escape must not cut through a visible interceptor merely
            -- because its endpoint lies farther from that hero.
            contacts[#contacts+1]=laneContact(bot,enemy)
        end
    end
    local function safe(point, currentLeg)
        return available(point,currentLeg) and keepsClearOfCamp(origin,point,obstacles)
            and keepsClearOfCamp(origin,point,contacts)
    end
    -- A native retreat or a new DoT tick can start a fresh leg after
    -- passing a tower. Recompute cover from the actor's current position,
    -- even without a previous goal. Keep the full set of escape options
    -- under visible pursuit. Obstacle detours remain independently screened.
    local homeDistance=GetUnitToLocationDistance(bot,fountain)
    local recovering=#contacts==0 and bot:GetHealth()<bot:GetMaxHealth()*laneTradeHealthReserve
    local function usableCover(point)
        return not recovering or J.GetLocationToLocationDistance(point,fountain)<homeDistance
    end
    if continuing and previous and (not previous.anchorTower
        or (not previous.anchorTower:IsNull() and previous.anchorTower:IsAlive()
            and previous.goal and usableCover(previous.goal.point)))
        and safe(previous.destination,true) then
        risk.nextRetreatAnchor=previous.anchorTower
        risk.nextRetreatGoal=previous.goal
        return previous.destination
    end
    local homeward=J.GetLocationTowardDistanceLocation(bot,fountain,laneTradeStep)
    local avoidsCamp=not keepsClearOfCamp(origin,homeward,camp)
    -- A short waypoint and the withdrawal's goal have different lifetimes.
    -- Once actual position has reached cover, continued admitted withdrawal
    -- must not forget that visit and choose the same tower behind us again.
    local previousGoal=previous and previous.goal
    local pastCover=previousGoal~=nil and previousGoal.kind=="recovery"
    local goals={}
    if not pastCover and type(GetTower)=="function" then
        local seen={}
        for _,id in pairs({TOWER_TOP_1,TOWER_TOP_2,TOWER_TOP_3,
                           TOWER_MID_1,TOWER_MID_2,TOWER_MID_3,
                           TOWER_BOT_1,TOWER_BOT_2,TOWER_BOT_3}) do
            if not seen[id] then
                seen[id]=true
                local tower=GetTower(bot:GetTeam(),id)
                if tower~=nil and not tower:IsNull() and tower:IsAlive() then
                    local range=tower:GetAttackRange()
                    if type(range)=="number" and range>0 and range<math.huge then
                        local point=J.GetLocationTowardDistanceLocation(tower,fountain,math.min(laneTradeStep/2,range/2))
                        local distance=GetUnitToLocationDistance(bot,point)
                        if distance<=laneRetreatArrivalDistance then
                            pastCover=true
                        elseif not risk.fieldPresent and distance<homeDistance and usableCover(point) then
                            goals[#goals+1]={kind="cover",point=point,distance=distance,id=id,tower=tower}
                        end
                    end
                end
            end
        end
        table.sort(goals,function(a,b)return a.distance<b.distance or (a.distance==b.distance and a.id<b.id)end)
    end
    if pastCover then goals={} end
    -- A blocked route before reaching cover is a fallback, not proof that
    -- cover was visited. Fresh public geometry may make cover usable again.
    local homeGoal={kind=pastCover and "recovery" or "fallback",point=fountain}
    local preferred=goals[1] or homeGoal
    local function propose(point,goal)
        risk.nextRetreatAnchor=goal.tower
        risk.nextRetreatGoal=goal
        return point,avoidsCamp
    end
    local function toward(goal)
        -- The shared helper intentionally extrapolates. Retreat candidates
        -- need a finite segment ending at cover, not a ray past nearby cover.
        local step=math.min(laneTradeStep,GetUnitToLocationDistance(bot,goal))
        if step<=0 then return {} end
        local near=J.GetLocationTowardDistanceLocation(bot,goal,step/2)
        local sideX,sideY=(origin.y-near.y)/2,(near.x-origin.x)/2
        return {J.GetLocationTowardDistanceLocation(bot,goal,step),near,
            Vector(near.x+sideX,near.y+sideY,near.z),Vector(near.x-sideX,near.y-sideY,near.z)}
    end
    for _,goal in ipairs(goals) do
        for _,point in ipairs(toward(goal.point)) do
            if safe(point) then return propose(point,goal) end
        end
    end
    for _,point in ipairs(toward(fountain)) do
        if safe(point) then return propose(point,homeGoal) end
    end
    -- When a hero blocks both direct routes, try bounded lateral steps.
    -- All use the same screening; an invalid planner result is never replaced
    -- with an unchecked straight-to-fountain order by the executor.
    local best,bestDistance
    for _,v in ipairs({{1,0},{1,1},{0,1},{-1,1},{-1,0},{-1,-1},{0,-1},{1,-1}}) do
        local scale=laneTradeStep/math.sqrt(v[1]*v[1]+v[2]*v[2])
        local point=Vector(origin.x+v[1]*scale,origin.y+v[2]*scale,origin.z)
        if safe(point) then
            local distance=J.GetLocationToLocationDistance(point,preferred.point)
            if not bestDistance or distance<bestDistance then best,bestDistance=point,distance end
        end
    end
    if best then return propose(best,preferred) end

    -- Surrounded after a disable: every direct line can briefly close
    -- on someone already hitting us. Only after all normal routes fail,
    -- test gaps between existing contacts. Never enter a new attack range.
    if #contacts>=3 and inSideLaneWindow(bot,DotaTime()) and risk.damage
        and bot:GetHealth()-risk.damage<bot:GetMaxHealth()*laneTradeHealthReserve
        and bot:WasRecentlyDamagedByAnyHero(2) then
        local gaps,keys={},{}
        local count=0
        for _,contact in ipairs(contacts) do
            local key=J.GetObservedSourceKey(bot,contact.unit)
            if key and not keys[key] then count=count+1;keys[key]=true end
            local d=GetUnitToUnitDistance(bot,contact.unit)
            local range,known,a,b=J.GetAttackContactRange(contact.unit,bot)
            -- Keep at least three quarters of current separation and
            -- clearance for both hulls. Outside contact, stay outside.
            local clearance=math.max(96,d*0.75,known and a+b or 0)
            if d>range then clearance=math.max(clearance,range,contact.reach) end
            gaps[#gaps+1]={location=contact.location,reach=clearance,start=d}
        end
        local function opensGap(point,current)
            local step=GetUnitToLocationDistance(bot,point)
            if step>laneTradeStep+0.01
                or J.GetLocationToLocationDistance(point,fountain)>homeDistance-step/2
                or not available(point,current) or not keepsClearOfCamp(origin,point,obstacles)
                or not keepsClearOfCamp(origin,point,gaps) then return false end
            for _,g in ipairs(gaps) do
                if J.GetLocationToLocationDistance(point,g.location)<=g.start then return false end
            end
            return true
        end
        if count>=3 then
            if continuing and previous and opensGap(previous.destination,true) then
                return propose(previous.destination,preferred)
            end
            for i=0,31 do
                local a=i*math.pi/16
                local point=Vector(origin.x+laneTradeStep*math.cos(a),origin.y+laneTradeStep*math.sin(a),origin.z)
                if opensGap(point,false) then
                    local distance=J.GetLocationToLocationDistance(point,preferred.point)
                    if not bestDistance or distance<bestDistance then best,bestDistance=point,distance end
                end
            end
            if best then return propose(best,preferred) end
        end
    end
    return nil,avoidsCamp
end

-- Only the active retreat writer can observe a failed leg. MOVE_TO alone
-- proves neither movement nor a blockage. Require a real departure, then
-- consecutive idle samples under continuing visible lethal pressure.
function J.RecheckLaneRetreatProgress(bot,risk)
    local leg=bot.publicLaneRetreat
    if not leg then return end
    local old=leg.stationary
    leg.stationary=nil
    local at=DotaTime()
    local exit=risk and risk.laneExit
    if not exit or exit.reason~="finish-retreat-leg" or exit.destination~=leg.destination
        or not leg.departure or leg.redirectedAt or leg.completed
        or at<=leg.started or at>=leg.deadline or not ownsSideLaneLeg(bot,at)
        or not risk.lethal or risk.heroDamage<=0 or risk.fieldPresent
        or bot:GetActiveMode()~=BOT_MODE_TEAM_ROAM
        or bot:GetCurrentActionType()~=BOT_ACTION_TYPE_MOVE_TO
        or not ACTIVITY_IDLE or bot:GetAnimActivity()~=ACTIVITY_IDLE
        or J.CanNotUseAction(bot) or bot:IsRooted()
        or J.HasAbilityCommitment(bot) or bot:GetTarget() or bot:GetAttackTarget()
        or bot:HasModifier("modifier_stunned") or not bot:WasRecentlyDamagedByAnyHero(2)
        or GetUnitToLocationDistance(bot,leg.departure)<laneRetreatArrivalDistance
        or GetUnitToLocationDistance(bot,leg.destination)<=laneRetreatArrivalDistance then return end
    local speed=bot:GetCurrentMovementSpeed()
    if not (type(speed)=="number" and speed>0 and speed<math.huge) then return end
    if not old or at<old.last or at-old.last>0.2 or GetUnitToLocationDistance(bot,old.point)>8 then
        leg.stationary={first=at,last=at,point=bot:GetLocation(),speed=speed}
        return
    end
    old.last,old.speed=at,math.min(old.speed,speed)
    leg.stationary=old
    local duration=at-old.first
    -- Leave the ordinary expiry recheck in charge when even a nominal
    -- arrival radius of movement no longer fits inside the original leg.
    if duration<0.5 or math.min(duration,leg.deadline-at)*old.speed<laneRetreatArrivalDistance then return end

    -- Refresh admission and screen a different segment, never another order
    -- along the blocked approach. A failed check keeps the current order.
    leg.stationary=nil
    local current=J.GetVisibleThreatBudget(bot,laneTradeRiskWindow,nil,true)
    if not current.lethal or current.heroDamage<=0 or current.fieldPresent then return end
    local point=selectLaneRetreatWaypoint(bot,leg,current,false,true)
    if not point then return end
    risk.nextRetreatGoal,risk.nextRetreatAnchor=current.nextRetreatGoal,current.nextRetreatAnchor
    return point
end

-- Read-only destination shared by the existing single movement owner.
function J.GetLaneRetreatDestination(bot,risk)
    if risk==nil then return nil end
    if risk.laneExit then return risk.laneExit.destination end
    if not J.RequiresLaneRetreatRoute(bot) then
        return J.GetLocationTowardDistanceLocation(bot,J.GetTeamFountain(),laneTradeStep)
    end
    return selectLaneRetreatWaypoint(bot,bot.publicLaneRetreat,risk)
end

-- A tower projectile can land after evasion has already broken its lock.
-- Only stop an uncommitted melee approach back toward a visible protected
-- hero. Use the same melee contact allowance as GetAttackProDelayTime.
-- Before the first hit, consider only direct controls in the current
-- public observation. Waiting for mana or walking away after a release
-- cannot qualify as getting out before the enemy casts.
local function visibleLaneControl(enemy,victim,history,spell,name,allowChannel,afterHex)
    return observedInterruptSkills[name] and (allowChannel or observedInterruptSkills[name] ~= "channel")
        and history and not history.flying[name]
        and spell:IsTrained() and not spell:IsPassive() and not spell:IsHidden()
        and spell:GetTargetTeam() == 2 and spell:GetCastRange() > 0 and spell:GetManaCost() > 0
        and not victim:IsMagicImmune() and not enemy:IsStunned() and not enemy:IsChanneling()
        and (afterHex or (not enemy:IsSilenced() and not enemy:IsHexed()))
end

local function availableLaneControl(bot,enemy,history,active,target,spell,name,exposure,forecast)
    return (not active or active:GetName() == name)
        and (not target or samePublicSource(bot,target,bot))
        and visibleLaneControl(enemy,bot,history,spell,name,exposure,false)
        and (forecast or (laneControlMana(bot,enemy) >= spell:GetManaCost()
            and observedSpellWait(bot,enemy,spell,true) == 0))
end

local function imminentLaneControl(bot, risk, pursuing, exposure, attackDeadline, forecast, approach, closingWalk, intercept)
    -- A lost pursuit has no usable victim. Only consider a visible
    -- controller we are actually approaching, never the stale handle.
    if risk.disengage or bot:GetAttackTarget() or (bot:GetTarget() and not pursuing and not intercept) or J.IsAttacking(bot)
        or J.CanNotUseAction(bot) or bot:IsRooted() or J.HasAbilityCommitment(bot) then
        return false
    end
    local cycle = bot:GetSecondsPerAttack()
    local observed = bot.publicInterruptCasts
    if not observed or observed.sampledAt ~= DotaTime()
        or not (type(cycle) == "number" and cycle > 0 and cycle < math.huge) then return false end
    -- Tower entry tests the victim's own counter. The other pursuit
    -- checks still require an interceptor distinct from the victim.
    local victimOnly=approach~=nil and approach.towerEntry==true
    for enemy in pairs(risk.heroThreatSources or {}) do
        if not enemy:IsNull() and enemy:CanBeSeen()
            and (not intercept or enemy==intercept)
            and (not pursuing or samePublicSource(bot,enemy,pursuing)==victimOnly) then
            local history = observed.sources[J.GetObservedSourceKey(bot,enemy)]
            local active = enemy:GetCurrentActiveAbility()
            local target = active and enemy:GetAbilityTarget()
            for slot=0,5 do
                local spell = enemy:GetAbilityInSlot(slot)
                local name = spell and spell:GetName()
                if availableLaneControl(bot,enemy,history,active,target,spell,name,exposure,forecast) then
                    -- A tower defender can already cast during the approach.
                    -- Compare its public time from here, without making it
                    -- wait for the melee attacker to reach the tower.
                    local projected=not victimOnly and approach or nil
                    local arrival = visibleControlHitTime(bot,enemy,spell,true,nil,nil,projected,nil,closingWalk)
                    if arrival >= 0 and arrival < (attackDeadline or cycle) and (approach or forecast or not pursuing
                        or GetUnitToUnitDistance(bot,enemy) <= spell:GetCastRange()+32) then
                        if not exposure then risk.channelControl, risk.channelArrival = name, arrival end
                        return true, name, arrival
                    end
                end
            end
        end
    end
    return false
end

local function initialLaneTradeExitReason(bot, risk, health, reserve, exposure, reentry)
    local mode = bot:GetActiveMode()
    if mode ~= BOT_MODE_LANING and mode ~= BOT_MODE_ATTACK and mode ~= BOT_MODE_RETREAT
        and mode ~= BOT_MODE_TEAM_ROAM and mode ~= BOT_MODE_EVASIVE_MANEUVERS then
        return nil
    end
    local reason
    if exposure then
        reason = exposure=="tower-pursuit" and exposure or "control-exposure"
    elseif reentry then
        reason = "tower-reentry"
    elseif health - risk.damage >= reserve then
        return nil
    elseif bot:WasRecentlyDamagedByAnyHero(2.0) then
        reason = "trade-survival-reserve"
    elseif imminentLaneControl(bot, risk) then
        reason = "control-before-attack"
    else
        return nil
    end
    local lane = bot:GetAssignedLane()
    for _, enemySide in ipairs({false, true}) do
        for _, creep in pairs(bot:GetNearbyLaneCreeps(1000, enemySide)) do
            if creep ~= nil and not creep:IsNull() and creep:CanBeSeen() and creep:IsAlive()
                and isUnownedLaneCreep(creep) then
                local along = GetAmountAlongLane(lane, creep:GetLocation())
                if along and type(along.distance) == "number" and along.distance <= 600 then
                    return reason
                end
            end
        end
    end
    return nil
end

-- Observation history belongs to an actually submitted withdrawal. It is
-- refreshed only by fresh visible input, never by polling or a new waypoint.
-- Its maximum age is the same three-second horizon as the original forecast.
local function laneExitContactBudget(bot, leg, risk, at)
    local contacts=leg.contacts or {}
    leg.contacts=contacts
    local hasSnapshot=risk.heroObservationHorizon==laneTradeRiskWindow
        and type(risk.heroObservations)=="table"
    local observations=hasSnapshot and risk.heroObservations or {}
    local counts,fresh,visible={},{},{}
    for source,observation in pairs(observations) do
        local key=observation.identity or source
        counts[key]=(counts[key] or 0)+1
    end
    -- If multiple current bodies claim one primary identity, do not merge
    -- them. The old ambiguous snapshot can only age out, never renew unseen.
    for source,observation in pairs(observations) do
        local key=observation.identity or source
        if counts[key]>1 then key=source end
        -- A visible exact body leaving an ambiguous group cannot keep both
        -- its old instance entry and its newly certified primary entry.
        if key~=source then contacts[source]=nil end
        fresh[key]=observation
    end
    if hasSnapshot then
        for source in pairs(risk.visibleHeroSources or {}) do
            local key=(risk.laneContactKeys or {})[source] or source
            if (counts[key] or 0)>1 then key=source end
            visible[key]=true
        end
    end
    for key,observation in pairs(fresh) do
        if observation.damage>0 then
            local p=observation.location
            contacts[key]={at=at,damage=observation.damage,
                location=Vector(p.x,p.y,p.z or 0),move=observation.move,reach=observation.reach,
                player=observation.player,name=observation.name}
        else contacts[key]=nil end
    end
    local damage,count,age,tracked,primary=0,0,0,0,0
    for key,contact in pairs(contacts) do
        local elapsed=at-contact.at
        local publiclyDead=contact.player~=nil and contact.player>=0 and not IsHeroAlive(contact.player)
        if elapsed<0 or elapsed>laneTradeRiskWindow or publiclyDead
            or (hasSnapshot and visible[key] and fresh[key]==nil) then
            contacts[key]=nil
        else
            tracked=tracked+1
            if type(key)=="string" then primary=primary+1 end
            if fresh[key]==nil then
                -- Read only the saved public observation while unseen.
                local reach=contact.reach+contact.move*(elapsed+laneTradeRiskWindow)
                if GetUnitToLocationDistance(bot,contact.location)>reach then
                    contacts[key]=nil;tracked=tracked-1
                    if type(key)=="string" then primary=primary-1 end
                else
                    damage=damage+contact.damage;count=count+1;age=math.max(age,elapsed)
                end
            end
        end
    end
    risk.laneTrackedSources,risk.laneTrackedIdentities=tracked,primary
    risk.laneUnresolvedDamage,risk.laneUnresolvedSources,risk.laneUnresolvedAge=damage,count,age
    return damage
end

-- The native attack mode can pick up a retreating summon immediately
-- after we leave a damaging field. Test only the next approach segment,
-- ending at first attack contact (including the usual range allowance).
local function summonTowerApproach(bot, selected)
    local mode = bot:GetActiveMode()
    if (mode ~= BOT_MODE_ATTACK and not (selected and mode == BOT_MODE_TEAM_ROAM))
        or bot:GetCurrentActionType() ~= BOT_ACTION_TYPE_ATTACK or bot:GetAttackTarget()
        or J.IsAttacking(bot) or J.CanNotUseAction(bot) or bot:IsRooted()
        or J.HasAbilityCommitment(bot) then return nil end
    local target = bot:GetTarget()
    if not J.IsValid(target) or target:IsHero() or target:IsCourier()
        or target:GetTeam() ~= GetOpposingTeam() then return nil end
    local name = target:GetUnitName()
    -- A public Golem name is sufficient even on clients lacking IsMinion.
    if name ~= "npc_dota_warlock_golem" and (type(target.IsMinion) ~= "function"
        or not target:IsMinion() or name:find("npc_dota_creep_",1,true) == 1
        or name:find("npc_dota_neutral_",1,true) == 1) then return nil end
    local walk = GetUnitToUnitDistance(bot,target) - bot:GetAttackRange() - 50
    if walk <= 0 or J.CanKillTarget(target,bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL) then return nil end
    local point = J.GetLocationTowardDistanceLocation(bot,target:GetLocation(),math.min(walk,laneTradeStep))
    for _, tower in pairs(bot:GetNearbyTowers(1600,true)) do
        if J.IsValidBuilding(tower) and tower:GetTeam() == GetOpposingTeam()
            and GetUnitToUnitDistance(bot,tower) > tower:GetAttackRange() then
            local location = tower:GetLocation()
            local hazard = {location=location,reach=math.max(tower:GetAttackRange()+32,(J.GetAttackContactRange(tower,bot)))}
            if not keepsClearOfCamp(bot:GetLocation(),point,{hazard}) then
                -- Rearm on actual combat progress, never on polling, an
                -- expired waypoint, or a new wrapper of the same summon.
                local old = bot.publicSummonTowerStep
                local last = bot:GetLastAttackTime()
                if old and old.name == name and old.last == last
                    and old.x == location.x and old.y == location.y then return nil end
                return {name=name,last=last,x=location.x,y=location.y}
            end
        end
    end
end

-- One unspent, currently ready strike. No future cooldown prediction or
-- multiplier on flat creep bonuses, denies or multi-hit combinations.
function J.GetMortalStrikeBonus(actor)
    if actor:GetUnitName()~="npc_dota_hero_skeleton_king" or actor:IsIllusion()
        or actor:IsDisarmed() or actor:GetAttackTarget()~=nil
        or (actor.PassivesDisabled and actor:PassivesDisabled()) then return 0 end
    local strike=actor:GetAbilityByName("skeleton_king_mortal_strike")
    if not strike or strike:GetCooldownTimeRemaining()~=0 or not strike:IsTrained()
        or strike:IsHidden() then return 0 end
    local percent=strike:GetSpecialValueInt("crit_mult")
    if not percent or percent<=100 then return 0 end
    return actor:GetAttackDamage()*(percent-100)/100
end

-- One visible disable supports at most one short approach and one hit.
-- Current task and safety ownership is retained by TeamRoam.
local function laneHitHold(bot,target)
    if target:HasModifier("modifier_shadow_shaman_shackles") and (target:IsStunned() or target:IsRooted()) then
        for _,ally in ipairs(bot:GetNearbyHeroes(900,false,BOT_MODE_NONE)) do
            if ally~=bot and J.IsValidHero(ally) and ally:GetTeam()==bot:GetTeam()
                and not ally:IsIllusion() and ally:IsChanneling()
                and GetUnitToUnitDistance(ally,target)<=900
                and J.GetHP(ally)>=0.35 and ally:GetActiveMode()~=BOT_MODE_RETREAT then
                local active=ally:GetCurrentActiveAbility()
                if active and active:GetName()=="shadow_shaman_shackles" then
                    return ownModifierRemaining(target,"modifier_shadow_shaman_shackles"),"channel"
                end
            end
        end
        return
    end
    local left=0
    if target:IsStunned() then left=ownModifierRemaining(target,"modifier_stunned") or 0 end
    if target:IsHexed() then
        left=math.max(left,ownModifierRemaining(target,"modifier_shadow_shaman_voodoo") or 0,
                           ownModifierRemaining(target,"modifier_lion_voodoo") or 0)
    end
    if left>0 then return left,"disable" end
end

function J.LaneControlHitRemaining(bot,target,needed)
    local left=laneHitHold(bot,target)
    return left and left>math.max(0,needed) and left<math.huge
end

-- Optional attacks can draw lane creeps that are absent from the
-- focused damage budget. Revalidate at dispatch, never during windup.
local function affordableLaneHit(bot,risk,radius)
    local extra=0
    local counted={}
    for _,creep in ipairs(bot:GetNearbyCreeps(radius,true)) do
        if not counted[creep] and J.IsValid(creep) and creep:CanBeSeen() and creep:GetTeam()==GetOpposingTeam()
            and isUnownedLaneCreep(creep) and not hasOwnAttackTarget(bot,creep)
            and GetUnitToUnitDistance(bot,creep)<=radius then
            counted[creep]=true
            local contact,known=J.GetAttackContactRange(creep,bot)
            if not known then return end
            local walk=math.max(0,GetUnitToUnitDistance(bot,creep)-contact)
                /math.max(1,creep:GetCurrentMovementSpeed())
            local delay=walk+creep:GetAttackPoint()
            if delay<3 then
                local hits=1+math.floor((3-delay)/math.max(.2,creep:GetSecondsPerAttack()))
                extra=extra+bot:GetActualIncomingDamage(hits*creep:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)
            end
        end
    end
    local remaining=bot:GetHealth()-risk.damage-extra
    return remaining>=bot:GetMaxHealth()*laneTradeHealthReserve,remaining,extra
end

-- A ready ranged actor can spend one otherwise idle swing in place.
-- This planner never moves or promises a kill from an ally target alone.
local function laneRangedHit(bot,risk)
    local range=bot:GetAttackRange()
    if range<=320 or bot:GetTarget() then return end
    local mode=bot:GetActiveMode()
    if mode~=BOT_MODE_LANING and mode~=BOT_MODE_TEAM_ROAM then return end
    local point=bot:GetAttackPoint()/math.max(.01,bot:GetAttackSpeed())
    if GameTime()-bot:GetLastAttackTime()<bot:GetSecondsPerAttack()-point then return end
    if #bot:GetNearbyTowers(1000,true)>0
        or J.HasLaningCreepShot(bot,bot:GetSecondsPerAttack(),true) then return end
    local budget=point+0.2
    if visibleChannelControl(bot,budget,nil,true) then return end
    if not affordableLaneHit(bot,risk,1000) then return end
    local allies={bot}
    local seen={[bot:GetPlayerID()]=true}
    for _,ally in ipairs(bot:GetNearbyHeroes(900,false,BOT_MODE_NONE)) do
        local key=J.IsValidHero(ally) and ally:GetPlayerID()
        if key and key>=0 and not seen[key] and ally:GetTeam()==bot:GetTeam()
            and not J.IsSuspiciousIllusion(ally) and J.GetHP(ally)>=.35
            and not J.CanNotUseAction(ally) and not ally:IsChanneling()
            and not ally:HasModifier("modifier_teleporting") and not J.IsRetreating(ally) then
            seen[key]=true;allies[#allies+1]=ally
        end
    end
    local enemies={};seen={}
    for _,enemy in ipairs(bot:GetNearbyHeroes(1000,true,BOT_MODE_NONE)) do
        if J.IsValidHero(enemy) and not J.IsSuspiciousIllusion(enemy) then
            local key=J.GetObservedSourceKey(bot,enemy)
            if not seen[key] then seen[key]=true;enemies[#enemies+1]=enemy end
        end
    end
    if #enemies>#allies then return end
    local best,focus,score,id
    for _,enemy in ipairs(enemies) do
        if GetUnitToUnitDistance(bot,enemy)<=J.GetAttackContactRange(bot,enemy) and not enemy:IsAttackImmune()
            and not enemy:IsInvulnerable() and not enemy:IsNightmared()
            and not enemy:HasModifier("modifier_item_blade_mail_reflect") then
            local wave=false
            for _,side in ipairs({true,false}) do
                for _,creep in ipairs(bot:GetNearbyLaneCreeps(800,side)) do
                    if J.IsValid(creep) and creep:CanBeSeen() and isUnownedLaneCreep(creep)
                        and GetUnitToUnitDistance(enemy,creep)<=650 then wave=true;break end
                end
                if wave then break end
            end
            local useful=enemy:GetActualIncomingDamage(bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)
                -math.max(0,enemy:GetHealthRegen())*budget
            local busy,following=false,false
            for _,ally in ipairs(allies) do
                if ally~=bot then
                    if ally:GetAttackTarget()==enemy and J.IsAttacking(ally) then following=true
                    elseif J.HasLaningCreepShot(ally,budget,true) then busy=true end
                end
            end
            local priority=(1-J.GetHP(enemy))*1000+useful
            local player=enemy:GetPlayerID()
            if wave and useful>0 and not busy and (not best
                or (following and not focus) or (following==focus and (priority>score
                    or (priority==score and player<id)))) then
                best,focus,score,id=enemy,following,priority,player
            end
        end
    end
    if best then return best,0,bot:GetSecondsPerAttack(),"ranged" end
end


function J.LaneControlHit(bot,risk)
    if not risk or not risk.sideLaneRetreatRouting or risk.disengage or risk.laneExit
        or risk.unsafe or risk.fieldPresent or risk.unknownField or risk.unknownProjectile
        or risk.unknownDot or (risk.dotDamage or 0)>0 or (risk.possibleDotDamage or 0)>0
        or not risk.damage or bot:GetHealth()-risk.damage<bot:GetMaxHealth()*laneTradeHealthReserve
        or bot.publicLaneRetreat or bot:HasModifier("modifier_warlock_fatal_bonds")
        or bot:HasModifier("modifier_flask_healing") or J.GetHP(bot)<0.65 then return end
    local range=bot:GetAttackRange()
    if bot:GetAttackTarget() or J.HasAbilityCommitment(bot)
        or J.IsAttacking(bot) or J.CanNotUseAction(bot) or bot:IsRooted() or bot:IsDisarmed() then return end
    if range>320 then return laneRangedHit(bot,risk) end
    local mode=bot:GetActiveMode()
    if mode~=BOT_MODE_LANING and mode~=BOT_MODE_TEAM_ROAM and mode~=BOT_MODE_ATTACK then return end
    local action=bot:GetCurrentActionType()
    if action~=BOT_ACTION_TYPE_NONE and action~=BOT_ACTION_TYPE_MOVE_TO and action~=BOT_ACTION_TYPE_IDLE then return end
    local selected=bot:GetTarget()
    local target,left,kind,count=nil,nil,nil,0
    local seen={}
    for _,enemy in ipairs(bot:GetNearbyHeroes(1000,true,BOT_MODE_NONE)) do
        if J.IsValidHero(enemy) and not J.IsSuspiciousIllusion(enemy)
            and not seen[J.GetObservedSourceKey(bot,enemy)] then
            seen[J.GetObservedSourceKey(bot,enemy)]=true
            count=count+1
            local remaining,source=laneHitHold(bot,enemy)
            if remaining and (not selected or samePublicSource(bot,selected,enemy)) then
                if target then return end
                target,left,kind=enemy,remaining,source
            end
        end
    end
    if not target or count>2 or target:GetTeam()~=GetOpposingTeam()
        or target:IsInvulnerable() or target:IsAttackImmune() or target:IsNightmared()
        or (selected and not samePublicSource(bot,selected,target))
        or (mode==BOT_MODE_ATTACK and not selected) then return end
    local wave=false
    for _,enemySide in ipairs({true,false}) do
        for _,creep in ipairs(bot:GetNearbyLaneCreeps(800,enemySide)) do
            if J.IsValid(creep) and creep:CanBeSeen() and isUnownedLaneCreep(creep)
                and GetUnitToUnitDistance(target,creep)<=650 then wave=true;break end
        end
        if wave then break end
    end
    if not wave then return end
    range=J.GetAttackContactRange(bot,target)
    local speed,d=bot:GetCurrentMovementSpeed(),GetUnitToUnitDistance(bot,target)
    if not (left and left>0 and left<math.huge) or speed<=0 or d>range+100 then return end
    local step=d>range and d-range+12 or 0
    local walk=step/speed
    local point=bot:GetAttackPoint()/math.max(.01,bot:GetAttackSpeed())
    -- LastAttackTime is the preceding release. A new windup may start
    -- once the remaining interval minus this windup has elapsed.
    local wait=math.max(0,bot:GetLastAttackTime()+bot:GetSecondsPerAttack()-GameTime()-point)
    local budget=math.max(walk,wait)+point+walk+0.2
    if budget>=left or #bot:GetNearbyTowers(1000,true)>0 then return end
    local bonus=J.GetMortalStrikeBonus(bot)
    if J.HasLaningCreepShot(bot,bot:GetSecondsPerAttack()+math.max(walk,wait),true,bonus)
        or visibleChannelControl(bot,budget,target,true) then return end
    -- A short approach can bring the wave into contact. Keep a
    -- confirmed finisher; on a normal trade protect the same reserve.
    local safe,remaining,extra=affordableLaneHit(bot,risk,500+step)
    if not safe and (not remaining or remaining<=0 or not J.WillKillTarget(target,
        bot:GetAttackDamage()+bonus,DAMAGE_TYPE_PHYSICAL,math.max(walk,wait)+point,true)) then
        if bot.xingyiLaneSafetyTrace==true and (not bot.publicFollowTraceAt or DotaTime()-bot.publicFollowTraceAt>=1) then
            bot.publicFollowTraceAt=DotaTime()
            print(string.format("[XY follow-yield] t=%.3f hero=%s target=%s extra=%.1f remaining=%.1f",
                DotaTime(),bot:GetUnitName(),target:GetUnitName(),extra or -1,remaining or -1))
        end
        return
    end
    return target,step,left
end

local function laneShotOnSide(bot,enemy,occupied,visibleOnly,strike)
    local range = math.min(1600,bot:GetAttackRange()+50)
    for _,creep in ipairs(bot:GetNearbyLaneCreeps(range,enemy)) do
        if creep:CanBeSeen() and J.IsValid(creep) and not creep:IsAttackImmune()
            and not creep:IsInvulnerable() and J.IsInRange(bot,creep,range)
            and (enemy or creep:GetHealth()/creep:GetMaxHealth() < 0.5) then
            local delay = J.GetAttackProDelayTime(bot,creep)
            local damage=bot:GetAttackDamage()+(enemy and strike or 0)
            if J.WillKillTarget(creep,damage,DAMAGE_TYPE_PHYSICAL,delay,visibleOnly)
                or J.WillKillTarget(creep,damage,DAMAGE_TYPE_PHYSICAL,delay+occupied+0.1,visibleOnly) then
                return true
            end
        end
    end
    return false
end

function J.HasLaningCreepShot(bot,occupied,visibleOnly,strike)
    return J.IsAttacking(bot) or laneShotOnSide(bot,true,occupied,visibleOnly,strike)
        or laneShotOnSide(bot,false,occupied,visibleOnly)
end

-- The hero we are shooting must be a current visible threat. In a group
-- the recent hit can come from a different, independently identified threat.
-- No generic recent-damage flag, duplicated handle or past contact qualifies.
local function midFieldTradeReason(bot,target,sources)
    observePublicAlias(bot,target)
    local engaged
    for enemy in pairs(sources) do
        if samePublicSource(bot,enemy,target) and J.IsValidHero(enemy) then
            engaged=enemy
            break
        end
    end
    if not engaged or (engaged:GetAttackTarget() and not hasOwnAttackTarget(bot,engaged)) then return nil end
    if bot:WasRecentlyDamagedByHero(target,2.0) then return "mid-field-trade" end
    if type(J.GetObservedSourceKey(bot,engaged))~="string" then return nil end
    for enemy in pairs(sources) do
        if enemy~=engaged and type(J.GetObservedSourceKey(bot,enemy))=="string"
            and J.IsValidHero(enemy) and enemy:GetTeam()==GetOpposingTeam()
            and enemy:GetPlayerID()~=engaged:GetPlayerID()
            and bot:WasRecentlyDamagedByHero(enemy,2.0)
            and (not enemy:GetAttackTarget() or hasOwnAttackTarget(bot,enemy)) then
            return "mid-field-crossfire"
        end
    end
end

-- A fresh, already selected mode may clear the old attack/move to either
-- native NONE or IDLE. This is not permission to replace an unrelated action.
-- Callers still verify selection age, target, locks and actual mode.
local function clearedRetreatHandoff(mode,action,picked)
    return picked and mode==BOT_MODE_TEAM_ROAM and type(action)=="number"
        and (action==BOT_ACTION_TYPE_NONE
            or (type(BOT_ACTION_TYPE_IDLE)=="number" and action==BOT_ACTION_TYPE_IDLE))
end

-- The original short freshness still applies before mode admission. A
-- receipt from actual OnStart or an already-selected mode may instead
-- bridge exactly its pending first Think. All threat/target/lock/path observations stay live;
-- the receiver consumes the shared receipt even when revalidation fails.
local function freshRetreatSelection(bot,pick,at)
    if type(pick)~="table" or type(pick.pickedAt)~="number" or at<pick.pickedAt then return false end
    local receipt=pick.selectionHandoff
    if receipt~=nil then
        return type(receipt)=="table" and receipt.used==false and receipt.actor==bot
            and bot:GetActiveMode()==BOT_MODE_TEAM_ROAM
            and receipt.pickedAt==pick.pickedAt and type(receipt.enteredAt)=="number"
            and receipt.enteredAt>=pick.pickedAt and receipt.enteredAt-pick.pickedAt<=0.10
            and at>=receipt.enteredAt
    end
    return at-pick.pickedAt<=0.10
end
J.IsFreshRetreatSelection=freshRetreatSelection

local function midFieldActor(bot,at)
    if at<0 or at>=600 or bot:GetUnitName()~="npc_dota_hero_sniper"
        or bot:GetAssignedLane()~=LANE_MID then return false end
    local along=GetAmountAlongLane(LANE_MID,bot:GetLocation())
    return along and type(along.distance)=="number" and along.distance<=600
end

-- A field exit owns only the safe movement already issued. Recheck
-- both kinds of submission here, without promoting an ordinary move to
-- emergency priority or extending its original destination or deadline.
local function midFieldContinuation(bot,risk,at,previous)
    local clear=not risk.fieldPresent
    local leg=clear and bot.publicLaneFieldExit or nil
    local emergencyLeg=type(leg)=="table"
    if not emergencyLeg then leg=previous end
    if not leg or (not emergencyLeg and not leg.midField)
        or risk.disengage or at<leg.started or at>=leg.deadline
        or not midFieldActor(bot,at) or bot:IsInvulnerable()
        or bot:GetCurrentActionType()~=BOT_ACTION_TYPE_MOVE_TO
        or J.CanNotUseAction(bot) or bot:IsRooted() or J.HasAbilityCommitment(bot)
        or J.IsAttacking(bot)
        or GetUnitToLocationDistance(bot,leg.destination)<=laneRetreatArrivalDistance then return end
    local mode=bot:GetActiveMode()
    if clear then
        -- At the edge a vulnerable, uncommitted walker can finish the
        -- current step. Release to a new target or a ready economic shot.
        if mode~=BOT_MODE_TEAM_ROAM or J.HasLaningCreepShot(bot,0.1,true) then return end
        if not emergencyLeg and (bot:GetTarget() or bot:GetAttackTarget()
            or bot:GetHealth()-risk.damage>=bot:GetMaxHealth()*laneTradeHealthReserve) then return end
    else
        -- Inside the field an unstarted deny cannot break an escape.
        if (mode~=BOT_MODE_LANING and mode~=BOT_MODE_TEAM_ROAM)
            or (risk.fieldDamage or 0)<=0
            or bot:GetHealth()-risk.damage>=bot:GetMaxHealth()*laneTradeHealthReserve
            or laneShotOnSide(bot,true,0.1,true) then return end
    end
    if selectLaneRetreatWaypoint(bot,leg,risk,true)~=leg.destination then return end
    return {destination=leg.destination,reason="finish-retreat-leg",midField=true,fieldClearance=clear}
end

-- Yield one losing lane exchange inside a valued hostile field. This is
-- not a lethal admission, an instruction to TP or a forecast of a proc.
local function midFieldTradeExit(bot, risk, at, previous, selected)
    if risk.disengage or not risk.fieldPresent or (risk.fieldDamage or 0) <= 0
        or not midFieldActor(bot,at) or J.CanNotUseAction(bot) or bot:IsRooted()
        or bot:GetHealth()-risk.damage >= bot:GetMaxHealth()*laneTradeHealthReserve then return nil end
    local mode = bot:GetActiveMode()
    if mode ~= BOT_MODE_LANING and not (mode == BOT_MODE_TEAM_ROAM and (selected or previous)) then return nil end
    if previous then return nil end
    local picked=type(selected)=="table" and selected.midField and selected
    local action=bot:GetCurrentActionType()
    -- An observed field can outlive the current target. A native lane
    -- move without an attack or queued work does not guarantee an exit.
    -- Hand off only that action type, never an unseen enemy or a new task.
    if (picked and picked.fieldAction) or (not picked and mode==BOT_MODE_LANING
        and action~=BOT_ACTION_TYPE_ATTACK) then
        if (action~=BOT_ACTION_TYPE_MOVE_TO and action~=BOT_ACTION_TYPE_NONE
                and (type(BOT_ACTION_TYPE_IDLE)~="number" or action~=BOT_ACTION_TYPE_IDLE))
            or (picked and (not freshRetreatSelection(bot,picked,at)
                or (action~=picked.fieldAction and not clearedRetreatHandoff(mode,action,picked))))
            or bot:GetTarget() or bot:GetAttackTarget() or J.HasAbilityCommitment(bot)
            or J.HasLaningCreepShot(bot,0.1,true) then return nil end
        local destination=selectLaneRetreatWaypoint(bot,nil,risk)
        if destination then
            return {destination=destination,reason="mid-field-exposure",midField=true,
                fieldAction=picked and picked.fieldAction or action,pickedAt=at}
        end
        return nil
    end
    if (action~=BOT_ACTION_TYPE_ATTACK and not clearedRetreatHandoff(mode,action,picked))
        or J.IsAttacking(bot) then return nil end
    local target = bot:GetAttackTarget()
    if picked then
        if not freshRetreatSelection(bot,picked,at)
            or not J.IsValidHero(picked.pursuitTarget) then return nil end
        -- A mode switch may clear the raw/attack target. Carry only this
        -- received choice, never a different task or a hidden old target.
        if not target and mode~=BOT_MODE_TEAM_ROAM then return nil end
        local raw=bot:GetTarget()
        for _,current in pairs({target,raw}) do
            if not J.IsValidHero(current) then return nil end
            observePublicAlias(bot,current)
            if not samePublicSource(bot,current,picked.pursuitTarget) then return nil end
        end
        target=target or picked.pursuitTarget
    end
    if not J.IsValidHero(target) or target:GetTeam() ~= GetOpposingTeam() then return nil end
    local reason = midFieldTradeReason(bot,target,risk.heroThreatSources or {})
    if not reason then return nil end
    local shot = target:GetActualIncomingDamage(bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)
    local incoming = J.GetVisibleLaneAttackDamage(target,J.GetAttackProDelayTime(bot,target))
    if target:GetHealth()-incoming-shot <= bot:GetHealth() or J.HasLaningCreepShot(bot,0.1,true) then return nil end
    local destination = selectLaneRetreatWaypoint(bot,nil,risk)
    if destination then return {destination=destination,reason=reason,midField=true,pursuitTarget=target,pickedAt=at} end
end

local function crossfire(bot,risk)
    local first
    for enemy in pairs(risk.heroThreatSources or {}) do
        local key=J.GetObservedSourceKey(bot,enemy)
        if type(key)=="string" then
            if first and first~=key then return true end
            first=key
        end
    end
    return false
end

-- Forecast the first hit. The lone-pursuer rule requires isolation.
-- Two visible attackers can intercept a ranged walk even with cover.
-- Use the closest firing point against a stationary victim. Never charge
-- the same time for both walking and recovering the previous swing.
local function attackApproach(bot,target,cycle,melee,requireIsolation)
    local speed,rate=bot:GetCurrentMovementSpeed(),bot:GetAttackSpeed()
    local flight=not melee and bot:GetAttackProjectileSpeed()
    if not (cycle>0 and cycle<math.huge and speed>0 and rate>0 and (melee or flight>0)) then return end
    local reach=melee and J.GetAttackContactRange(bot,target) or bot:GetAttackRange()
    local distance=GetUnitToUnitDistance(bot,target)-reach-(melee and 0 or 50)
    local walk,point=distance/speed,bot:GetAttackPoint()/rate
    if walk<=point or walk>=laneTradeRiskWindow then return end
    if requireIsolation then
        for _,ally in pairs(bot:GetNearbyHeroes(1600,false,BOT_MODE_NONE)) do
            if ally~=bot and J.IsValidHero(ally) and not ally:IsIllusion() then return end
        end
    end
    local remaining=math.max(0,cycle-point-(GameTime()-bot:GetLastAttackTime()))
    local impact=math.max(remaining,walk)+point+(melee and 0 or reach/flight)
    if impact>laneTradeRiskWindow or target:GetHealth()<=J.GetVisibleLaneAttackDamage(target,impact)
        +target:GetActualIncomingDamage(2*bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL) then return end
    return {contact=J.GetLocationTowardDistanceLocation(bot,target:GetLocation(),distance),walk=walk,towerEntry=melee},impact
end

-- One uncommitted pursuit: tower exposure concerns the pursuer's whole
-- approach, not whether the victim remains protected. Visible crossfire
-- retains its original melee-only approach scope and source identity.
local function meleePursuitExposure(bot,target,emergency,risk,entryOnly)
    if not J.IsValidHero(target) or target:GetTeam() ~= GetOpposingTeam()
        or J.IsSuspiciousIllusion(target) or J.CanKillTarget(target,bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL) then return false end
    local approach,impact
    if entryOnly then
        approach,impact=attackApproach(bot,target,bot:GetSecondsPerAttack(),true,true)
        if not approach then return false end
    end
    local walk = GetUnitToUnitDistance(bot,target) - bot:GetAttackRange()
    local origin=bot:GetLocation()
    local contact = approach and approach.contact or (walk > 50 and J.GetLocationTowardDistanceLocation(bot,target:GetLocation(),walk) or origin)
    local dx,dy=contact.x-origin.x,contact.y-origin.y
    local length=dx*dx+dy*dy
    for _,tower in pairs(bot:GetNearbyTowers(1600,true)) do
        if J.IsValidBuilding(tower) and tower:GetTeam() == GetOpposingTeam() then
            local center=tower:GetLocation()
            local k=length>0 and math.max(0,math.min(1,((center.x-origin.x)*dx+(center.y-origin.y)*dy)/length)) or 0
            local x,y=center.x-origin.x-k*dx,center.y-origin.y-k*dy
            local reach=J.GetAttackContactRange(tower,bot)
            if x*x+y*y<=reach*reach then
                if not entryOnly then return "tower-pursuit" end
                if GetUnitToUnitDistance(bot,tower)>reach
                    and imminentLaneControl(bot,risk,target,true,impact,false,approach) then
                    return "tower-pursuit"
                end
            end
        end
    end
    if entryOnly or bot:GetAttackRange()>=326 or (walk<=50 and not emergency) then return false end
    local current={heroThreatSources={}}
    for enemy in pairs(risk.heroThreatSources or {}) do
        if not enemy:IsNull() and enemy:CanBeSeen() and enemy:IsAlive()
            and enemy:GetTeam()==GetOpposingTeam() then current.heroThreatSources[enemy]=true end
    end
    if crossfire(bot,current) then return "crossfire-pursuit" end
    return false
end

-- A retained hero target during attack recovery is not a windup.
-- If already under tower fire, compare leaving now with waiting for
-- the next release before the same retreat window. Use the complete
-- alternative forecast once, never sum overlapping tower volleys.
local function exposedTowerWait(bot,risk,picked)
    local locked=bot:GetAttackTarget()
    local target=bot:GetTarget() or picked
    if not target or not J.IsValidHero(target) or target:GetTeam()~=GetOpposingTeam()
        or (locked and locked~=target) or (not locked and not picked)
        or GetUnitToUnitDistance(bot,target)>bot:GetAttackRange()+50
        or J.CanKillTarget(target,bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL) then return false end
    local cycle,rate=bot:GetSecondsPerAttack(),bot:GetAttackSpeed()
    if not (cycle>0 and cycle<math.huge and rate>0 and rate<math.huge) then return false end
    local wait=bot:GetLastAttackTime()+cycle-GameTime()
    if not (wait>bot:GetAttackPoint()/rate and wait<=cycle) then return false end
    local longer=J.GetVisibleThreatBudget(bot,laneTradeRiskWindow+wait,nil,true)
    if (longer.towerDamage or 0)<=risk.towerDamage then return false end
    local hp=bot:GetHealth()+math.max(0,bot:GetHealthRegen())*wait
    return hp-longer.damage<bot:GetMaxHealth()*laneTradeHealthReserve
end

-- Predictive pursuit admission only; continuation belongs to shared side
-- safety. Visible tower exposure admits ranged heroes too. A launched shot
-- can outlive tower lock, so planned towerDamage need not be positive.
-- Ordinary melee crossfire and proactive pilot policy keep their scope.
local function pursuitSafetyCandidate(bot,risk,at,selected)
    if eligibleForTradeRetreat(bot,at) then return nil end
    local mode = bot:GetActiveMode()
    local picked = type(selected) == "table" and selected.pursuitTarget
    if (mode ~= BOT_MODE_ATTACK and not (mode == BOT_MODE_TEAM_ROAM and picked))
        or not inSideLaneWindow(bot,at)
        or J.CanNotUseAction(bot) or bot:IsRooted() or J.IsAttacking(bot) or J.HasAbilityCommitment(bot) then return nil end
    local towerWait=(risk.towerDamage or 0)>0 and risk.heroDamage>0
        and exposedTowerWait(bot,risk,picked)
    if bot:GetAttackTarget() ~= nil and not towerWait then return nil end
    local meleeTrade=bot:GetAttackRange()<326 and risk.heroDamage>0 and bot:WasRecentlyDamagedByAnyHero(2.0)
    local hp,reserve = bot:GetHealth(),bot:GetMaxHealth()*laneTradeHealthReserve
    -- Standing damage omits the tower we are about to enter. A healthy
    -- melee hero still needs a first hit before a visible disable.
    local entryOnly=hp-risk.damage>=reserve and not towerWait
    if entryOnly and (bot:GetAttackRange()>=326 or not next(risk.heroThreatSources or {})) then return nil end
    local action,target = bot:GetCurrentActionType(),bot:GetTarget()
    -- Mode selection can clear the raw target before Think. Only the
    -- selected approach may bridge that switch, with live checks again.
    if picked and (not freshRetreatSelection(bot,selected,at) or (target and target ~= picked)) then return nil end
    if picked and mode == BOT_MODE_TEAM_ROAM and not target then
        if action ~= BOT_ACTION_TYPE_ATTACK and not clearedRetreatHandoff(mode,action,picked) then return nil end
        target = picked
    elseif action ~= BOT_ACTION_TYPE_ATTACK then return nil end
    local exposure=meleePursuitExposure(bot,target,risk.disengage,risk,entryOnly)
    if not exposure or (towerWait and exposure~="tower-pursuit") or (exposure~="tower-pursuit" and not meleeTrade)
        or not initialLaneTradeExitReason(bot,risk,hp,reserve,exposure=="tower-pursuit" and "tower-pursuit" or nil)
        or J.HasLaningCreepShot(bot,0.1,true) then return nil end
    -- Preserve the existing emergency order. Only the earlier voluntary
    -- break needs a new screened destination.
    local destination
    if risk.disengage then destination = J.GetLaneRetreatDestination(bot,risk)
    else destination = selectLaneRetreatWaypoint(bot,nil,risk) end
    if destination then
        return {destination=destination,reason=exposure,meleePursuit=true,pursuitTarget=target,pickedAt=at}
    end
end

-- Earliest possible uncommitted melee hit. The attack recovery and
-- approach run concurrently. Do not assume the victim keeps fleeing.
local function pursuitDeadline(bot,target,cycle)
    local speed,rate=bot:GetCurrentMovementSpeed(),bot:GetAttackSpeed()
    if speed<=0 or rate<=0 then return nil end
    local point=bot:GetAttackPoint()/rate
    local remaining=math.max(0,cycle-point-(GameTime()-bot:GetLastAttackTime()))
    local walk=(GetUnitToUnitDistance(bot,target)-bot:GetAttackRange()-50)/speed
    if walk<=0 then return nil end
    local hit=math.max(remaining,walk)+point
    -- A visible full damage block outlasting the swing makes this
    -- particular attempt fruitless, even against a one-HP target.
    local protected=J.GetModifierTime(target,"modifier_shadow_shaman_fowl_play_damage_reduction")
    if protected>hit then return laneTradeRiskWindow,true end
    return math.min(hit,cycle),false
end

local function lowTradeReserve(bot,risk)
    local available=bot:GetHealth()+math.max(0,bot:GetHealthRegen())*laneTradeRiskWindow
    return available-risk.damage<bot:GetMaxHealth()*laneTradeHealthReserve
end

local function lowCrossfireReserve(bot,risk)
    return lowTradeReserve(bot,risk) and crossfire(bot,risk)
end

-- One admission for uncommitted lane-resource approaches. Marked last hits
-- and pressured denies retain their existing rules. An ordinary last hit
-- additionally needs a lethal longer exposure and a currently ready public
-- control that can meet us at melee/ranged contact before our first hit.
-- This is not a cooldown forecast: insufficient current mana or an observed
-- cooldown still rejects it. The selected TeamRoam writer owns the same leg.
local function contestedCreepApproach(bot,risk,at,picked)
    if not lowCrossfireReserve(bot,risk) then return nil end
    local mode,action=bot:GetActiveMode(),bot:GetCurrentActionType()
    local creep=bot:GetTarget()
    if picked then
        if not picked.creepApproach or not freshRetreatSelection(bot,picked,at)
            or (creep and creep~=picked.pursuitTarget) then return nil end
        if not creep and mode==BOT_MODE_TEAM_ROAM then creep=picked.pursuitTarget end
    end
    if (mode~=BOT_MODE_LANING and mode~=BOT_MODE_TEAM_ROAM)
        or (action~=BOT_ACTION_TYPE_ATTACK
            and not clearedRetreatHandoff(mode,action,picked))
        or not creep or creep:IsNull() or not creep:CanBeSeen() or not creep:IsAlive()
        or GetUnitToUnitDistance(bot,creep)<=bot:GetAttackRange()+50 then return nil end
    local marked=bot:HasModifier("modifier_sniper_assassinate")
    local pressured=bot:WasRecentlyDamagedByAnyHero(2.0)
    local reason,approach,deadline,longer
    if creep:GetTeam()==GetOpposingTeam() and isUnownedLaneCreep(creep) then
        if marked then reason="marked-crossfire"
        else
            reason="creep-control-exposure"
            local speed,rate=bot:GetCurrentMovementSpeed(),bot:GetAttackSpeed()
            local cycle=bot:GetSecondsPerAttack()
            if not (speed>0 and speed<math.huge and rate>0 and rate<math.huge
                and type(cycle)=="number" and cycle>0 and cycle<math.huge) then return nil end
            local distance=GetUnitToUnitDistance(bot,creep)-bot:GetAttackRange()-50
            local walk=distance/speed
            local point=bot:GetAttackPoint()/rate
            local remaining=math.max(0,cycle-point-(GameTime()-bot:GetLastAttackTime()))
            deadline=math.max(walk,remaining)+point
            approach={contact=J.GetLocationTowardDistanceLocation(bot,creep:GetLocation(),distance),walk=walk}
            longer=J.GetVisibleThreatBudget(bot,laneTradeRiskWindow+cycle,nil,true)
            if not longer.lethal then return nil end
        end
    elseif pressured and creep:GetTeam()==bot:GetTeam() and creep:GetHealth()<creep:GetMaxHealth()*0.5 then
        local name=creep:GetUnitName()
        local siege=name=="npc_dota_goodguys_siege" or name=="npc_dota_badguys_siege"
        if isUnownedLaneCreep(creep) or (siege and not creep:IsHero() and creep:GetPlayerID()==-1) then
            reason="deny-crossfire"
        end
    end
    if not reason or (picked and picked.reason~=reason) then return nil end
    local imminent,control,arrival=imminentLaneControl(bot,risk,creep,true,deadline,false,approach)
    if not imminent or J.HasLaningCreepShot(bot,0.1,true) then return nil end
    local destination=selectLaneRetreatWaypoint(bot,nil,risk)
    if not destination then return nil end
    risk.channelControl,risk.channelArrival=control,arrival
    if longer then risk.controlWindow,risk.controlDamage=laneTradeRiskWindow+bot:GetSecondsPerAttack(),longer.damage end
    return {destination=destination,reason=reason,controlExposure=true,
        creepApproach=true,pursuitTarget=creep,pickedAt=at}
end

-- Compare our own motion to the current visible positions, so that
-- enemies running at a stationary hero cannot impersonate an approach.
-- Reuse the same origin for the selection/writer handoff in one frame.
local function recentLaneMotion(bot,at,origin)
    local old=origin or bot.publicLaneThreat
    if not old or old.teleporting then return end
    if old.at==at then
        local exit=old.risk and old.risk.laneExit
        old=origin or (exit and (exit.walkOrigin or exit.lostOrigin))
    end
    if not old or at<=old.at or at-old.at>0.5 then return nil end
    local pos=bot:GetLocation()
    local dx,dy=pos.x-old.x,pos.y-old.y
    local movement=dx*dx+dy*dy
    local limit=bot:GetCurrentMovementSpeed()*(at-old.at)+32
    if movement<=0 or movement>limit*limit then return nil end
    return {at=old.at,x=old.x,y=old.y},pos,dx,dy
end

local function approachingCrossfire(bot,risk,at,picked)
    local mode=bot:GetActiveMode()
    if (bot:GetCurrentActionType()~=BOT_ACTION_TYPE_MOVE_TO
            and not clearedRetreatHandoff(mode,bot:GetCurrentActionType(),picked and picked.walkOrigin))
        or bot:GetTarget()
        or (mode~=BOT_MODE_LANING and not (picked and picked.walkOrigin and mode==BOT_MODE_TEAM_ROAM))
        or not lowCrossfireReserve(bot,risk) then return nil end
    local old,pos,dx,dy=recentLaneMotion(bot,at,picked and picked.walkOrigin)
    if not old then return end
    local first
    for enemy in pairs(risk.heroThreatSources) do
        if J.IsValidHero(enemy) then
            local key=J.GetObservedSourceKey(bot,enemy)
            local p=enemy:GetLocation()
            local x,y=p.x-pos.x,p.y-pos.y
            if type(key)=="string" and x*dx+y*dy>0 then
                if first and first~=key then return {at=old.at,x=old.x,y=old.y} end
                first=key
            end
        end
    end
end

-- One short leg before an avoidable control. This does not change
-- emergency, TP, interrupt or lane economy eligibility.
local function controlSafetyCandidate(bot,risk,at,selected)
    local melee=bot:GetAttackRange()<326
    if not inSideLaneWindow(bot,at) or risk.heroDamage<=0 or risk.disengage then return nil end
    if J.CanNotUseAction(bot) or J.IsAttacking(bot) or bot:IsRooted()
        or J.HasAbilityCommitment(bot) or bot:GetAttackTarget() then return nil end
    local mode=bot:GetActiveMode()
    local picked=type(selected)=="table" and selected.controlExposure and selected
    local creepExit=contestedCreepApproach(bot,risk,at,picked)
    if creepExit or (picked and picked.creepApproach) then return creepExit end
    local walk=approachingCrossfire(bot,risk,at,picked)
    if picked and picked.walkOrigin and not walk then return nil end
    if not walk and melee and (openingTradeActors[bot:GetUnitName()]
        or bot:GetHealth()>=bot:GetMaxHealth()*laneTradeHealthReserve
        or (risk.minionDamage or 0)<=0) then return nil end
    local target=bot:GetTarget()
    if picked then
        if not freshRetreatSelection(bot,picked,at) or (target and target~=picked.pursuitTarget) then return nil end
        if mode==BOT_MODE_TEAM_ROAM and target==nil then target=picked.pursuitTarget end
    end
    local cycle=bot:GetSecondsPerAttack()
    if not (type(cycle)=="number" and cycle>0 and cycle<math.huge) then return nil end
    local hp,reserve=bot:GetHealth(),bot:GetMaxHealth()*laneTradeHealthReserve
    local ordinary=eligibleForTradeRetreat(bot,at)
    local harass=not ordinary and not melee and (not target or mode==BOT_MODE_LANING
        or (picked and picked.harass and mode==BOT_MODE_TEAM_ROAM))
    local deadline,forecast,approach
    if walk then
        -- This route has no intended victim and needs no nearby creep.
        if target then return nil end
    elseif harass then
        if (mode~=BOT_MODE_LANING and not (picked and picked.harass and mode==BOT_MODE_TEAM_ROAM))
            or not bot:WasRecentlyDamagedByAnyHero(2.0)
            or hp+math.max(0,bot:GetHealthRegen())*laneTradeRiskWindow-risk.damage>=reserve then return nil end
        if target then
            local action=bot:GetCurrentActionType()
            if (action~=BOT_ACTION_TYPE_ATTACK and not clearedRetreatHandoff(mode,action,picked))
                or target:IsNull() or not target:CanBeSeen() or not J.IsValidHero(target)
                or target:GetTeam()~=GetOpposingTeam() or J.IsSuspiciousIllusion(target)
                or GetUnitToUnitDistance(bot,target)>bot:GetAttackRange()+50
                or J.CanKillTarget(target,bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL) then return nil end
        end
    elseif target then
        -- While walking, the other enemy must actually threaten this hero.
        if not (risk.minionDamage and risk.minionDamage>0) then return nil end
        local action=bot:GetCurrentActionType()
        if (mode~=BOT_MODE_ATTACK and not (mode==BOT_MODE_TEAM_ROAM and picked))
            or (action~=BOT_ACTION_TYPE_ATTACK and not clearedRetreatHandoff(mode,action,picked))
            or target:IsNull() or not target:CanBeSeen() or not J.IsValidHero(target)
            or target:GetTeam()~=GetOpposingTeam() or J.IsSuspiciousIllusion(target)
            or GetUnitToUnitDistance(bot,target)<=bot:GetAttackRange()+50 then return nil end
        if melee then
            if ordinary or hp>=reserve then return nil end
            deadline,forecast=pursuitDeadline(bot,target,cycle)
            if not deadline then return nil end
        elseif not bot:WasRecentlyDamagedByAnyHero(2.0) then
            approach,deadline=attackApproach(bot,target,cycle,false,true)
            if not approach then return nil end
        elseif J.CanKillTarget(target,bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL) then return nil end
    elseif melee then return nil
    elseif hp-risk.damage<reserve
        or not bot:WasRecentlyDamagedByAnyHero(laneTradeRiskWindow+cycle) then return nil end
    if not melee and not crossfire(bot,risk) then return nil end
    local imminent,control,arrival=imminentLaneControl(bot,risk,target,true,deadline,forecast,approach,walk)
    if not imminent or (not walk and not initialLaneTradeExitReason(bot,risk,hp,reserve,true))
        or J.HasLaningCreepShot(bot,0.1,true) then return nil end
    local window=laneTradeRiskWindow+cycle
    local longer=J.GetVisibleThreatBudget(bot,window,nil,true)
    local damage=longer.damage
    if hp-damage>=reserve or ((harass or walk) and not longer.lethal) then return nil end
    local destination=selectLaneRetreatWaypoint(bot,nil,risk)
    if destination then
        risk.channelControl,risk.channelArrival=control,arrival
        risk.controlWindow,risk.controlDamage=window,damage
        return {destination=destination,reason=approach and "isolated-ranged-intercept" or "control-exposure",controlExposure=true,
            pursuitTarget=target,pickedAt=at,harass=harass,walkOrigin=walk}
    end
end

-- A completed low-health retreat returns movement to the lane immediately.
-- Keep only the reached location for one forecast window. A fresh visible
-- threat can make the walk back unsafe even after an entirely clear frame.
local function checkLaneReturn(bot,risk,at,selected)
    local leg=bot.publicLaneRelease
    if not leg then return nil end
    if at<leg.at or at-leg.at>laneTradeRiskWindow or not inSideLaneWindow(bot,at)
        or bot:GetHealth()>=bot:GetMaxHealth()*laneTradeHealthReserve
        or bot:DistanceFromFountain()<leg.fountain-laneRetreatArrivalDistance then
        bot.publicLaneRelease=nil
        return nil
    end
    local mode=bot:GetActiveMode()
    local picked=type(selected)=="table" and selected.laneReturn and selected.release==leg
        and freshRetreatSelection(bot,selected,at)
    if risk.disengage or risk.heroDamage<=0
        or (mode~=BOT_MODE_LANING and not (picked and mode==BOT_MODE_TEAM_ROAM))
        or bot:GetTarget() or bot:GetAttackTarget()
        or (bot:GetCurrentActionType()~=BOT_ACTION_TYPE_MOVE_TO
            and not clearedRetreatHandoff(mode,bot:GetCurrentActionType(),picked))
        or J.HasAbilityCommitment(bot)
        or bot:IsRooted() or J.CanNotUseAction(bot) or J.HasLaningCreepShot(bot,0.1,true) then return nil end
    if GetUnitToLocationDistance(bot,leg.destination)<=laneRetreatArrivalDistance then return nil end
    local closing=false
    for enemy in pairs(risk.heroThreatSources or {}) do
        if not enemy:IsNull() and enemy:CanBeSeen() and J.IsValidHero(enemy)
            and GetUnitToLocationDistance(enemy,leg.destination)-GetUnitToUnitDistance(bot,enemy)>laneRetreatArrivalDistance then
            closing=true;break
        end
    end
    if not closing then return nil end
    local window=laneTradeRiskWindow+laneTradeStep/math.max(100,bot:GetCurrentMovementSpeed())
    local longer=J.GetVisibleThreatBudget(bot,window,nil,true)
    if not longer.lethal or selectLaneRetreatWaypoint(bot,leg,risk,true)~=leg.destination then return nil end
    risk.reentryDamage,risk.reentryWindow=longer.damage,window
    risk.reentryLeg,risk.reentryOutcome="released","return-to-cover"
    return {destination=leg.destination,reason="lane-return-exposure",laneReturn=true,release=leg,pickedAt=at}
end

-- Native lane movement can turn back into the same tower after breaking
-- aggro. Remember one public contact, not a standing exclusion radius.
local function towerReturnSafetyCandidate(bot,risk,at,selected)
    if eligibleForTradeRetreat(bot,at) then return nil end
    local mode,action=bot:GetActiveMode(),bot:GetCurrentActionType()
    local picked=type(selected)=="table" and selected.towerReturn
    local contact=bot.publicTowerContact
    -- Another callback can observe the mode switch before the selected
    -- Think. Do not consume its contact or authorize an unselected step.
    if mode==BOT_MODE_TEAM_ROAM and not picked then return nil end
    if bot:GetAttackRange()>=326 or not inSideLaneWindow(bot,at)
        or (mode~=BOT_MODE_LANING and mode~=BOT_MODE_TEAM_ROAM)
        or (action~=BOT_ACTION_TYPE_MOVE_TO and action~=BOT_ACTION_TYPE_IDLE
            and not (picked and action==BOT_ACTION_TYPE_NONE))
        or risk.disengage or risk.heroDamage>0 or risk.fieldPresent or risk.unknownField or risk.unknownProjectile
        or bot:GetTarget() or bot:GetAttackTarget() or J.HasAbilityCommitment(bot)
        or J.CanNotUseAction(bot) or bot:IsRooted() or J.IsAttacking(bot)
        or bot:WasRecentlyDamagedByAnyHero(2) then
        bot.publicTowerContact=nil
        return nil
    end
    -- While the tower is out of sight only our own position can establish
    -- clearance. Re-entry still needs the same tower visible in this frame.
    if contact and (at<contact.at or at>contact.expires) then
        bot.publicTowerContact=nil
        contact=nil
    end
    if contact and contact.sampleAt~=at then
        local current=GetUnitToLocationDistance(bot,contact.origin)
        contact.leaving=current>contact.distance
        contact.distance,contact.sampleAt=current,at
        if current>=contact.edge+laneRetreatArrivalDistance then contact.cleared=true end
    end
    local towers=bot:GetNearbyTowers(1200,true)
    local tower=towers[1]
    if not tower or towers[2] or tower:IsNull() or not tower:CanBeSeen() or not tower:IsAlive()
        or tower:GetTeam()~=GetOpposingTeam() or not tower:IsTower() then return nil end
    local name=tower:GetUnitName()
    local focused=hasOwnAttackTarget(bot,tower)
    if (not focused and tower:GetAttackTarget())
        or #bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE)>0
        or #bot:GetNearbyLaneCreeps(1600,false)>0 or #bot:GetNearbyLaneCreeps(1600,true)>0 then
        bot.publicTowerContact=nil
        return nil
    end
    local distance=GetUnitToUnitDistance(bot,tower)
    if contact and contact.name~=name then
        bot.publicTowerContact=nil
        contact=nil
    end
    local exposed=focused or bot:WasRecentlyDamagedByTower(0.25)
    for _,p in pairs(bot:GetIncomingTrackingProjectiles() or {}) do
        if p.is_attack and p.caster==tower then exposed=true end
    end
    if not contact and exposed then
        local loc=tower:GetLocation()
        local edge=tower:GetAttackRange()+laneRetreatArrivalDistance
        contact={name=name,at=at,expires=at+laneTradeRiskWindow+tower:GetSecondsPerAttack(),
            origin=Vector(loc.x,loc.y,loc.z),edge=edge,sampleAt=at,distance=distance,
            cleared=not focused and distance>=edge+laneRetreatArrivalDistance}
        bot.publicTowerContact=contact
    end
    if not contact or (picked and (picked~=name or not freshRetreatSelection(bot,selected,at))) then return nil end
    -- Retreat and re-entry need distinct positions. A target lock can
    -- begin outside the reported range, before the projectile is released.
    if not contact.cleared or distance>contact.edge or contact.leaving then return nil end
    local point=selectLaneRetreatWaypoint(bot,nil,risk)
    if point and GetUnitToLocationDistance(tower,point)>distance then
        return {reason="uncovered-tower-return",destination=point,towerReturn=name,pickedAt=at}
    end
end

-- A defensive cast can consume the last fraction of the recent-hit window.
-- Keep the reason for one attack cycle after the cast point, never its old
-- waypoint. A submitted cast is not evidence of a release or a move.
function J.NoteLaneEscapeSpell(bot,ability,enemy)
    local at,seen=DotaTime(),bot.publicLaneThreat
    local exit=seen and seen.at==at and seen.risk.laneExit
    local mode=bot:GetActiveMode()
    local lane=mode==BOT_MODE_LANING and not bot:GetTarget()
    if bot.publicLaneRetreat or not eligibleForTradeRetreat(bot,at) then return end
    if not lane and (mode~=BOT_MODE_ATTACK or not exit or exit.reason~="trade-survival-reserve") then return end
    local source=observePublicAlias(bot,enemy)
    local cycle=bot:GetSecondsPerAttack()
    if type(source)~="string" or not (cycle>0 and cycle<math.huge) then return end
    bot.publicLaneEscapeSpell={at=at,untilAt=at+ability:GetCastPoint()+cycle,
        ability=ability:GetName(),source=source,lane=lane}
end

local function resumedLanePursuit(bot,risk,at,selected)
    local cast=bot.publicLaneEscapeSpell
    if not cast or at<=cast.at or at>=cast.untilAt or risk.disengage
        or J.CanNotUseAction(bot) or bot:IsRooted() or bot:IsHexed() or J.HasAbilityCommitment(bot)
        or J.IsAttacking(bot) or bot:GetAttackTarget() or not lowCrossfireReserve(bot,risk) then return end
    local pick=type(selected)=="table" and selected.afterEscape and selected
    local action,mode=bot:GetCurrentActionType(),bot:GetActiveMode()
    local switching=pick and mode==BOT_MODE_TEAM_ROAM and freshRetreatSelection(bot,pick,at)
    local free=action==BOT_ACTION_TYPE_MOVE_TO or action==BOT_ACTION_TYPE_NONE
        or (type(BOT_ACTION_TYPE_IDLE)=="number" and action==BOT_ACTION_TYPE_IDLE)
    if cast.lane then
        if (not switching and mode~=BOT_MODE_LANING) or not free or bot:GetTarget() then return end
    elseif (not switching and mode~=BOT_MODE_ATTACK)
        or (action~=BOT_ACTION_TYPE_ATTACK and not clearedRetreatHandoff(mode,action,switching)) then return end
    local own=bot:GetAbilityByName(cast.ability)
    if not own or not (own:GetCooldownTimeRemaining()>0) then return end
    local target=bot:GetTarget()
    if target and not J.IsValidHero(target) then return end
    -- A defensive cast can start in native Laning with no chase
    -- target. Check the actual nearby stunned source, not a synthetic
    -- target. A queued or missed projectile never owns this handoff.
    if cast.lane then
        if pick and pick.afterEscape~=cast.source then return end
        for enemy in pairs(risk.heroThreatSources) do
            if enemy:CanBeSeen() and J.GetObservedSourceKey(bot,enemy)==cast.source
                and enemy:IsStunned() and enemy:HasModifier("modifier_skeleton_king_hellfire_blast")
                and GetUnitToUnitDistance(bot,enemy)<=own:GetCastRange() then
                local bonus=J.GetMortalStrikeBonus(bot)
                if J.HasLaningCreepShot(bot,0.1,true,bonus) then return end
                for foe in pairs(risk.heroThreatSources) do
                    if foe:CanBeSeen() and GetUnitToUnitDistance(bot,foe)<=bot:GetAttackRange()+50
                        and J.WillKillTarget(foe,bot:GetAttackDamage()+bonus,DAMAGE_TYPE_PHYSICAL,
                            J.GetAttackProDelayTime(bot,foe),true) then return end
                end
                return cast.source
            end
        end
        return
    end
    local key=target and observePublicAlias(bot,target) or (switching and pick.afterEscape)
    if type(key)~="string" or key==cast.source or (pick and key~=pick.afterEscape) then return end
    local first,other
    for enemy in pairs(risk.heroThreatSources) do
        local id=J.GetObservedSourceKey(bot,enemy)
        if id==cast.source then first=enemy elseif id==key then other=enemy end
    end
    if not first or not other or not first:CanBeSeen() or not other:CanBeSeen()
        or GetUnitToUnitDistance(bot,other)<=bot:GetAttackRange()+50 then return end
    local strike=J.GetMortalStrikeBonus(bot)
    if J.HasLaningCreepShot(bot,0.1,true,strike)
        or J.WillKillTarget(other,bot:GetAttackDamage()+strike,DAMAGE_TYPE_PHYSICAL,
            J.GetAttackProDelayTime(bot,other),true) then return end
    return key
end



-- One owner for pursuit with no usable attack during the current
-- threat window. A fogged target supplies no location. For a visible
-- target, test the most favorable walk (no turn, windup or cooldown).
local function lostPursuit(bot,risk,receipt,at)
    local mode,action=bot:GetActiveMode(),bot:GetCurrentActionType()
    local target=bot:GetTarget()
    local lost=receipt and receipt.lostTarget or target
    if receipt and not receipt.lostTarget then return end
    if not lost or lost:IsNull()
        or (mode~=BOT_MODE_ATTACK and mode~=BOT_MODE_TEAM_ROAM)
        or (mode==BOT_MODE_TEAM_ROAM and not receipt)
        or (target and target~=lost) or (not target and mode~=BOT_MODE_TEAM_ROAM)
        or bot:GetAttackTarget() or bot:NumQueuedActions()>0 then return end

    local visible=lost:CanBeSeen()
    if receipt and visible~=(receipt.unreachable==true) then return end
    if visible then
        if (risk.towerDamage or 0)<=0 or not J.IsValidHero(lost) or lost:GetTeam()~=GetOpposingTeam()
            or (action~=BOT_ACTION_TYPE_ATTACK and not clearedRetreatHandoff(mode,action,receipt)) then return end
        local speed=bot:GetCurrentMovementSpeed()
        local reach=math.max(bot:GetAttackRange()+50,(J.GetAttackContactRange(bot,lost)))
        if not (speed>0 and GetUnitToUnitDistance(bot,lost)>reach+speed*laneTradeRiskWindow) then return end
        -- A chase already taking us out of range is also an escape.
        local origin,goal=bot:GetLocation(),lost:GetLocation()
        for _,tower in pairs(bot:GetNearbyTowers(900,true)) do
            if J.IsValidBuilding(tower) and tower:GetTeam()==GetOpposingTeam() and hasOwnAttackTarget(bot,tower) then
                local center=tower:GetLocation()
                if (center.x-origin.x)*(goal.x-origin.x)+(center.y-origin.y)*(goal.y-origin.y)>0 then
                    return lost,true
                end
            end
        end
        return
    end
    if action~=BOT_ACTION_TYPE_MOVE_TO and not clearedRetreatHandoff(mode,action,receipt) then return end

    local first,closePair,threat
    local origin,pos,dx,dy
    if lowTradeReserve(bot,risk) then
        origin,pos,dx,dy=recentLaneMotion(bot,at,receipt and receipt.lostOrigin)
    end
    local control,arrival
    for enemy in pairs(risk.heroThreatSources or {}) do
        if not enemy:IsNull() and enemy:CanBeSeen() and J.IsValidHero(enemy)
            and enemy:GetTeam()==GetOpposingTeam() and not J.IsSuspiciousIllusion(enemy) then
            threat=true
            local distance=GetUnitToUnitDistance(bot,enemy)
            if distance<=bot:GetAttackRange()+50 and J.CanKillTarget(enemy,
                bot:GetAttackDamage()+J.GetMortalStrikeBonus(bot),DAMAGE_TYPE_PHYSICAL) then return end
            -- An available spell can stop this walk before either
            -- side enters attack range. Still check every other source
            -- for an immediate kill before yielding to the retreat.
            if origin and not control then
                local p=enemy:GetLocation()
                if (p.x-pos.x)*dx+(p.y-pos.y)*dy>0 then
                    local hit,name,eta=imminentLaneControl(bot,risk,nil,true,nil,false,nil,origin,enemy)
                    if hit then control,arrival=name,eta end
                end
            end
            -- Require contact in either direction. A distant contributor to
            -- the full damage horizon is not necessarily blocking this walk.
            if distance<=J.GetAttackContactRange(bot,enemy) or distance<=J.GetAttackContactRange(enemy,bot) then
                local key=J.GetObservedSourceKey(bot,enemy)
                if type(key)=="string" then
                    if first and first~=key then closePair=true end
                    first=key
                end
            end
        end
    end
    -- towerDamage requires an actual attack lock. Proximity alone is
    -- insufficient. Keep the reserve test for a lone hero with wave support.
    if (risk.towerDamage or 0)>0 or closePair
        or (threat and (risk.minionDamage or 0)>0 and lowTradeReserve(bot,risk)) then
        return lost
    end
    if control then
        risk.channelControl,risk.channelArrival=control,arrival
        return lost,false,origin
    end
end

-- One owner for attack exposure before a windup. A native lane attack
-- may retain a hero handle between shots while GetTarget() is empty.
-- Only give up that repeat shot if a second attacker is already in
-- contact and the melee intercept can happen before our next release.
local function exposedAttack(bot,risk,selected)
    local mode,action=bot:GetActiveMode(),bot:GetCurrentActionType()
    local receipt=type(selected)=="table" and selected.sideSafety and selected
    local handoff=receipt and (receipt.emptyAttack or receipt.crossfireTarget or receipt.repeatVictim)
    if bot:NumQueuedActions()>0 then return end
    local target,locked=bot:GetTarget(),bot:GetAttackTarget()
    local victim=receipt and receipt.repeatVictim or locked
    if victim then
        if target or (locked and locked~=victim) or (receipt and not receipt.repeatVictim)
            or (not locked and mode~=BOT_MODE_TEAM_ROAM)
            or bot:GetAttackRange()<326 or not ACTIVITY_IDLE or bot:GetAnimActivity()~=ACTIVITY_IDLE
            or not J.IsValidHero(victim) or victim:GetTeam()~=GetOpposingTeam()
            or not risk.heroThreatSources or not risk.heroThreatSources[victim]
            or J.IsSuspiciousIllusion(victim) then return end
    end
    if (action~=BOT_ACTION_TYPE_ATTACK and not clearedRetreatHandoff(mode,action,handoff))
        or not lowCrossfireReserve(bot,risk) then return end
    if mode==BOT_MODE_TEAM_ROAM then
        if not handoff or (target and target~=receipt.crossfireTarget) then return end
        target=receipt.crossfireTarget
    elseif (target and mode~=BOT_MODE_ATTACK) or (not target and mode~=BOT_MODE_LANING) then return end
    local rate=bot:GetAttackSpeed()
    if not (rate>0 and rate<math.huge) then return end
    local contact
    local limit=bot:GetAttackPoint()/rate
    if not (limit>0 and limit<math.huge) then return end
    -- A native attack can walk toward a summon with no attack lock.
    -- Reuse the crossfire handoff, including its live target recheck.
    if target and not J.IsValid(target) then return end
    if target and not target:IsHero() then
        if target:GetTeam()~=GetOpposingTeam() or target:IsCourier()
            or target:GetCurrentMovementSpeed()<=0 or target:GetAttackDamage()<=0 then return end
        local name=target:GetUnitName()
        if name:find("npc_dota_creep_",1,true)==1 or name:find("npc_dota_neutral_",1,true)==1
            or name=="npc_dota_badguys_siege" or name=="npc_dota_goodguys_siege" then return end
        local reach,known=J.GetAttackContactRange(bot,target)
        if not known or GetUnitToUnitDistance(bot,target)<=reach
            or bot:GetCurrentMovementSpeed()<=0 then return end
        local bonus,_,magic=observedGuaranteedAttackBonus(bot)
        local hit=target:GetActualIncomingDamage(bot:GetAttackDamage()+J.GetMortalStrikeBonus(bot)+bonus,DAMAGE_TYPE_PHYSICAL)
            +target:GetActualIncomingDamage(magic,DAMAGE_TYPE_MAGICAL)
        local delay=J.GetAttackProDelayTime(bot,target)
        if not (delay>0 and delay<math.huge) then return end
        local remaining=target:GetHealth()+target:GetHealthRegen()*delay-J.GetVisibleLaneAttackDamage(target,delay)
        if remaining>0 and remaining<=hit then return end
        return "summon-crossfire",target
    end
    if target then
        if bot:GetAttackRange()<326 or not risk.heroThreatSources[target]
            or not J.IsValidHero(target) or target:GetTeam()~=GetOpposingTeam()
            or J.IsSuspiciousIllusion(target) then return end
        local approach=attackApproach(bot,target,bot:GetSecondsPerAttack(),false,false)
        if not approach then return end
        limit,contact=approach.walk,approach.contact
    end
    local close,second=false,false
    for enemy in pairs(risk.heroThreatSources) do
        if J.IsValidHero(enemy) then
            local distance=GetUnitToUnitDistance(bot,enemy)
            if distance<=bot:GetAttackRange()+50 and J.CanKillTarget(enemy,
                bot:GetAttackDamage()+J.GetMortalStrikeBonus(bot),DAMAGE_TYPE_PHYSICAL) then return end
            local reach,known=J.GetAttackContactRange(enemy,bot)
            if victim and known and distance<=reach and not samePublicSource(bot,enemy,victim)
                and not enemy:IsDisarmed() and not enemy:IsStunned() then second=true end
            if known and not samePublicSource(bot,enemy,target) and enemy:GetAttackRange()<326
                and not enemy:IsDisarmed() and not enemy:IsStunned() then
                -- An attacker behind us may reach the old spot but not
                -- the firing position. Don't turn a safe escape around.
                local projected=contact and GetUnitToLocationDistance(enemy,contact) or distance
                if distance<=reach or (not enemy:IsRooted()
                    and math.max(distance,projected)-reach<=enemy:GetCurrentMovementSpeed()*limit) then close=true end
            end
        end
    end
    if not close then return end
    if victim then
        if second then return "repeat-attack-crossfire",nil,victim end
        return
    end
    return target and "ranged-crossfire" or "empty-attack-crossfire",target
end

function J.GetAttackDamageToCreep( bot )
	if bot:GetItemSlotType(bot:FindItemSlot("item_quelling_blade")) == ITEM_SLOT_TYPE_MAIN
	then
		if bot:GetAttackRange() > 310 or bot:GetUnitName() == "npc_dota_hero_templar_assassin"
		then
			return bot:GetAttackDamage() + 4;
		else
			return bot:GetAttackDamage() + 8;
		end
	end
	if bot:FindItemSlot("item_bfury") >= 0
	then
		return bot:GetAttackDamage() + 15;
	end
	return bot:GetAttackDamage();
end

-- Tower focus is a live observation, not an old projectile or a guess
-- about which creep might tank next. Only an immediately executable hit
-- on the selected unit can justify stopping inside the firing area.
local function readyTowerFarmHit(bot,unit)
    if bot:IsDisarmed() or bot:IsHexed() or unit:IsInvulnerable() or unit:IsAttackImmune()
        or GetUnitToUnitDistance(bot,unit)>J.GetAttackContactRange(bot,unit)
        or GameTime()-bot:GetLastAttackTime()<bot:GetSecondsPerAttack()-bot:GetAttackPoint()/bot:GetAttackSpeed() then return false end
    local enemy=unit:GetTeam()==GetOpposingTeam()
    if not enemy and unit:GetHealth()*2>=unit:GetMaxHealth() then return false end
    local delay=J.GetAttackProDelayTime(bot,unit)
    local damage=bot:GetAttackDamage()
    if enemy then
        damage=J.GetAttackDamageToCreep(bot)+J.GetMortalStrikeBonus(bot)
        local _,_,magic=observedGuaranteedAttackBonus(bot)
        if magic>0 then
            local incoming=J.GetVisibleLaneAttackDamage(unit,delay)
            local hp=unit:GetHealth()+unit:GetHealthRegen()*delay-incoming
            return hp>0 and unit:GetActualIncomingDamage(damage,DAMAGE_TYPE_PHYSICAL)
                +unit:GetActualIncomingDamage(magic,DAMAGE_TYPE_MAGICAL)>=hp
        end
    end
    return J.WillKillTarget(unit,damage,DAMAGE_TYPE_PHYSICAL,delay,true)
end

local function towerFarmExit(bot,risk,at,selected)
    if (risk.towerDamage or 0)<=0 or risk.disengage or J.CanNotUseAction(bot)
        or bot:IsRooted() or J.IsAttacking(bot) or J.HasAbilityCommitment(bot) then return end
    local mode=bot:GetActiveMode()
    if mode~=BOT_MODE_TEAM_ROAM and mode~=BOT_MODE_LANING and mode~=BOT_MODE_ATTACK then return end
    local receipt=type(selected)=="table" and selected.sideSafety and selected
    if receipt and (not receipt.towerFarm or not freshRetreatSelection(bot,receipt,at)) then return end
    local unit=bot:GetTarget() or bot:GetAttackTarget() or (receipt and receipt.towerFarm)
    if not unit or unit:IsNull() or not unit:CanBeSeen() or not unit:IsAlive() or not isUnownedLaneCreep(unit)
        or (receipt and receipt.towerFarm~=unit) or readyTowerFarmHit(bot,unit) then return end
    local locked=bot:GetAttackTarget()
    if locked and locked~=unit and not locked:IsNull() and locked:CanBeSeen() and locked:IsAlive() then return end
    local point=selectLaneRetreatWaypoint(bot,nil,risk)
    if point then return {destination=point,reason="tower-farm-exit",towerFarm=unit,pickedAt=at} end
end

-- Ordinary safety is independent of a farm target, hero name and attack
-- target bookkeeping. Preserve commitments and ready economic opportunities;
-- the original writer retains the existing emergency priority.
local function ordinarySideSafetyCandidate(bot,risk,at,selected)
    if risk.disengage or J.CanNotUseAction(bot) or bot:IsRooted()
        or J.IsAttacking(bot) or J.HasAbilityCommitment(bot) then return nil end
    local mode=bot:GetActiveMode()
    if mode~=BOT_MODE_LANING and mode~=BOT_MODE_ATTACK and mode~=BOT_MODE_RETREAT
        and mode~=BOT_MODE_TEAM_ROAM and mode~=BOT_MODE_EVASIVE_MANEUVERS
        and mode~=BOT_MODE_PUSH_TOWER_TOP and mode~=BOT_MODE_PUSH_TOWER_MID
        and mode~=BOT_MODE_PUSH_TOWER_BOT then return nil end
    if type(selected)=="table" and selected.sideSafety
        and not freshRetreatSelection(bot,selected,at) then return nil end
    local reserve=bot:GetMaxHealth()*laneTradeHealthReserve
    local hero=(risk.heroDamage or 0)>0
    local tower=(risk.towerDamage or 0)>0
    if not hero and not tower and not risk.fieldPresent then return nil end
    local reason,crossfireTarget,repeatVictim
    local lostTarget,unreachable,lostOrigin=lostPursuit(bot,risk,type(selected)=="table" and selected.sideSafety and selected,at)
    -- Hex still permits walking. After a tower hit, the projectile may
    -- already be gone from the budget. Do not walk back into hero contact
    -- for a trade we cannot make. Keep the native retreat if already active.
    if hero and (mode==BOT_MODE_LANING or mode==BOT_MODE_ATTACK or mode==BOT_MODE_TEAM_ROAM)
        and bot:IsHexed() and bot:WasRecentlyDamagedByTower(2) then
        reason="hex-tower-exposure"
    elseif lostTarget then
        reason=unreachable and "unreachable-pursuit" or lostOrigin and "lost-control-intercept" or "lost-pursuit"
    elseif bot:GetHealth()-risk.damage>=reserve then return nil
    elseif (hero and bot:WasRecentlyDamagedByAnyHero(2)) or (tower and bot:WasRecentlyDamagedByTower(2)) then
        reason="trade-survival-reserve"
    elseif hero then
        reason,crossfireTarget,repeatVictim=exposedAttack(bot,risk,selected)
    end
    if not reason then return nil end
    -- A survivable ordinary exchange may finish a ready in-range last hit
    -- or deny. Hex/disarm cannot use that opportunity to hold movement.
    if not bot:IsHexed() and not bot:IsDisarmed() then
        local strike=(lostTarget or reason=="empty-attack-crossfire") and J.GetMortalStrikeBonus(bot) or 0
        if J.HasLaningCreepShot(bot,0.1,true,strike) then return nil end
        local target=bot:GetTarget() or bot:GetAttackTarget()
        if J.IsValidHero(target) and target:CanBeSeen() and target:GetTeam()==GetOpposingTeam()
            and GetUnitToUnitDistance(bot,target)<=bot:GetAttackRange()+50
            and J.CanKillTarget(target,bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL) then return nil end
    end
    local point,camp=selectLaneRetreatWaypoint(bot,nil,risk)
    if point then return {destination=point,reason=camp and "avoid-camp-while-retreating" or reason,
        lostTarget=lostTarget,lostOrigin=lostOrigin,unreachable=unreachable,crossfireTarget=crossfireTarget,repeatVictim=repeatVictim,
        emptyAttack=reason=="empty-attack-crossfire",hexTower=reason=="hex-tower-exposure",pickedAt=at} end
end

local function sideSafetyIntent(intent)
    if intent then intent.sideSafety=true end
    return intent
end

-- A tower losing its target for one observation is not clearance. Remember
-- only stationary geometry from a real lock when this leg was issued. The
-- recorded engagement can exceed nominal range. Do not move the edge with
-- the hero or use unseen tower state. Multiple firing towers clear separately.
local function departureTowers(bot,risk)
    if not risk or (risk.towerDamage or 0)<=0 then return end
    local sources
    for _,tower in pairs(bot:GetNearbyTowers(900,true)) do
        if J.IsValidBuilding(tower) and tower:GetTeam()==GetOpposingTeam() and hasOwnAttackTarget(bot,tower) then
            local p=tower:GetLocation()
            local radius=math.max(GetUnitToUnitDistance(bot,tower),(J.GetAttackContactRange(tower,bot)))
            sources=sources or {}
            sources[#sources+1]={origin=Vector(p.x,p.y,p.z),edge=radius+laneRetreatArrivalDistance}
        end
    end
    return sources
end

local function towerWithdrawalOpen(bot,leg)
    if not leg.departureTowers then return false end
    local nearby=bot:GetNearbyTowers(1600,true)
    for _,source in ipairs(leg.departureTowers) do
        if GetUnitToLocationDistance(bot,source.origin)<source.edge then
            local clear=false
            for _,tower in pairs(nearby) do
                if not tower:IsNull() and tower:CanBeSeen() and tower:GetTeam()==GetOpposingTeam() then
                    local p=tower:GetLocation()
                    if p.x==source.origin.x and p.y==source.origin.y then
                        if not tower:IsAlive() then clear=true;break end
                        local other=tower:GetAttackTarget()
                        clear=other~=nil and not other:IsNull() and other:CanBeSeen() and other:IsAlive()
                            and other:GetTeam()==bot:GetTeam() and other~=bot
                            and (not other:IsHero() or other:GetPlayerID()~=bot:GetPlayerID())
                        break
                    end
                end
            end
            if not clear then return true end
        end
    end
    return false
end

-- One continuation/re-entry owner for every actually submitted side-lane
-- safety move. Predictive admissions above no longer own a second controller.
local function continueSideSafety(bot,risk,at,leg)
    if not bot:IsAlive() or at<leg.started or bot:GetAssignedLane()~=leg.lane
        or bot:DistanceFromFountain()<=750 then
        bot.publicLaneRetreat=nil
        return nil
    end
    local arrived=leg.completed or GetUnitToLocationDistance(bot,leg.destination)<=laneRetreatArrivalDistance
    if arrived then leg.completed=true end
    if at>=600 and (arrived or at>=leg.deadline) then
        bot.publicLaneRetreat=nil
        return nil
    end
    -- A brief defensive invulnerability is not visible enemy clearance.
    -- Retain observed contact without refreshing it from zero own damage;
    -- the actual issued deadline still bounds this hold.
    if bot:IsInvulnerable() then
        if at>=leg.deadline then bot.publicLaneRetreat=nil end
        return nil
    end
    local remembered=laneExitContactBudget(bot,leg,risk,at)
    if leg.started==at then
        return sideSafetyIntent({destination=leg.destination,reason="finish-retreat-leg",justSubmitted=true})
    end
    -- While a tower is still targeting us, the old reserve forecast cannot
    -- release a walk for a speculative creep. Keep arrival and deadline finite.
    local focused=(risk.towerDamage or 0)>0
    -- A ready nearby creep needs a short attack, not a full 600-unit
    -- re-entry walk. Release when the current window protects that economy;
    -- do not use an impossible attack while disabled as a movement veto.
    if not focused and not risk.disengage and bot:GetHealth()-risk.damage-remembered>=bot:GetMaxHealth()*laneTradeHealthReserve
        and not J.CanNotUseAction(bot) and not bot:IsRooted() and not J.IsAttacking(bot)
        and not bot:IsHexed() and not bot:IsDisarmed() and not J.HasAbilityCommitment(bot)
        and J.HasLaningCreepShot(bot,0.1,true) then
        risk.reentryLeg,risk.reentryOutcome=arrived and "arrived" or "walking","release-ready-creep"
        bot.publicLaneRetreat=nil
        return nil
    end
    -- Release on actual recovery/visible clearance, not a quiet frame with
    -- missing observations. Re-entry includes the cost of approaching again.
    -- A survivable return may still break an active Salve. With a
    -- credible hero threat, finish only the already issued cover leg.
    -- Ready lane shots above, arrival, expiry and clearance still release.
    local protectHex=leg.hexTower and bot:IsHexed() and (risk.heroDamage or 0)>0
        and bot:WasRecentlyDamagedByTower(2)
    local protectSalve=(risk.heroDamage or 0)>0 and (risk.recoveryBreakDamage or 0)>0
        and bot:HasModifier("modifier_flask_healing")
    -- This only gates speculative early release. The ready economy shot
    -- above, reaching the goal and the original deadline remain independent.
    local walking=not arrived and at<leg.deadline
    local pendingTower=walking and (focused or towerWithdrawalOpen(bot,leg))
    if walking and not risk.disengage and not leg.requiresClearance
        and not pendingTower and not protectSalve and not protectHex
        and (risk.heroObservationHorizon==laneTradeRiskWindow or (risk.heroDamage or 0)>0)
        and bot:GetHealth()-risk.damage-remembered>=bot:GetMaxHealth()*laneTradeHealthReserve then
        local window=laneTradeRiskWindow+laneTradeStep/math.max(100,bot:GetCurrentMovementSpeed())
        local damage=J.GetVisibleThreatBudget(bot,window,nil,true).damage+remembered
        if bot:GetHealth()-damage>=bot:GetMaxHealth()*laneTradeHealthReserve then
            risk.reentryWindow,risk.reentryDamage=window,damage
            risk.reentryLeg,risk.reentryOutcome="walking","release"
            bot.publicLaneRetreat=nil
            return nil
        end
    end
    if walking then
        local point=selectLaneRetreatWaypoint(bot,leg,risk,true)
        if point then
            return sideSafetyIntent({destination=point,reason=point==leg.destination
                and "finish-retreat-leg" or "retreat-route-changed",justSubmitted=leg.started==at})
        end
        return nil
    end
    local contact=(risk.heroDamage or 0)>0 or remembered>0 or risk.fieldPresent
        or (risk.towerDamage or 0)>0
    if not contact then
        if arrived and not leg.checkedReturn and at<leg.deadline
            and bot:GetHealth()<bot:GetMaxHealth()*laneTradeHealthReserve then
            bot.publicLaneRelease={at=at,destination=bot:GetLocation(),fountain=bot:DistanceFromFountain()}
        end
        bot.publicLaneRetreat=nil
        return nil
    end
    local reserve=bot:GetMaxHealth()*laneTradeHealthReserve
    local window,damage=laneTradeRiskWindow,risk.damage+remembered
    if bot:GetHealth()-damage>=reserve then
        window=window+laneTradeStep/math.max(100,bot:GetCurrentMovementSpeed())
        damage=J.GetVisibleThreatBudget(bot,window,nil,true).damage+remembered
    end
    risk.reentryDamage,risk.reentryWindow=damage,window
    risk.reentryLeg=arrived and "arrived" or "expired"
    if bot:GetHealth()-damage>=reserve then
        risk.reentryOutcome="release"
        bot.publicLaneRetreat=nil
        return nil
    end
    local point,camp=selectLaneRetreatWaypoint(bot,leg,risk)
    risk.reentryOutcome=point and "new-waypoint" or "no-waypoint"
    if point then
        return sideSafetyIntent({destination=point,reason=camp and "avoid-camp-while-retreating"
            or (remembered>0 and "unresolved-observed-contact" or "lane-reentry-unsafe")})
    end
    return nil
end

-- A TeamRoam transition can clear the engine's chase before the first
-- Think. Carry only the identities from that bid. Re-read both positions,
-- the recent hit, current commitments and the proposed escape each time.
local function towerReentry(bot,at,selected)
    local mode,action=bot:GetActiveMode(),bot:GetCurrentActionType()
    local received=type(selected)=="table" and selected.towerReentry
    local target=bot:GetTarget()
    if received and mode==BOT_MODE_TEAM_ROAM then
        if not selected.selectionHandoff or not freshRetreatSelection(bot,selected,at)
            or (target and target~=received.target)
            or (action~=BOT_ACTION_TYPE_ATTACK and not clearedRetreatHandoff(mode,action,received)) then return end
        target=received.target
    elseif mode~=BOT_MODE_ATTACK or action~=BOT_ACTION_TYPE_ATTACK then
        return
    end
    if bot:GetAttackTarget() or bot:GetAttackRange()>=326 or not bot:WasRecentlyDamagedByTower(1.0)
        or not J.IsValidHero(target) or target:GetTeam()==bot:GetTeam()
        or GetUnitToUnitDistance(bot,target)<=bot:GetAttackRange()+50
        or J.CanKillTarget(target,bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)
        or J.HasLaningCreepShot(bot,0.1,true) then return end
    for _,tower in pairs(bot:GetNearbyTowers(1600,true)) do
        if (not received or received.tower==tower)
            and J.IsValidBuilding(tower) and tower:GetTeam()~=bot:GetTeam()
            and GetUnitToUnitDistance(bot,tower)>tower:GetAttackRange()
            and GetUnitToUnitDistance(target,tower)<=tower:GetAttackRange() then
            return {target=target,tower=tower}
        end
    end
end

local function laneTradeExit(bot,risk,at,selected)
    local previous=bot.publicLaneRetreat
    if previous and previous.sideSafety then
        return continueSideSafety(bot,risk,at,previous)
    end
    if not inSideLaneWindow(bot,at) then
        local exit=midFieldContinuation(bot,risk,at,previous) or midFieldTradeExit(bot,risk,at,previous,selected)
        if not exit then bot.publicLaneRetreat=nil end
        bot.publicSummonTowerStep=nil
        return exit
    end
    local farm=towerFarmExit(bot,risk,at,selected)
    if farm or (type(selected)=="table" and selected.towerFarm) then return sideSafetyIntent(farm) end
    if not previous and bot.publicLaneRelease then
        local exit=checkLaneReturn(bot,risk,at,selected)
        if exit then return sideSafetyIntent(exit) end
    end
    -- Revalidate the received admission, not a different candidate after
    -- its target, motion or control conditions changed before first Think.
    if type(selected)=="table" and selected.sideSafety then
        if selected.controlExposure then return sideSafetyIntent(controlSafetyCandidate(bot,risk,at,selected)) end
        if selected.meleePursuit then return sideSafetyIntent(pursuitSafetyCandidate(bot,risk,at,selected)) end
        if selected.towerReturn then return sideSafetyIntent(towerReturnSafetyCandidate(bot,risk,at,selected)) end
    end
    local exit=controlSafetyCandidate(bot,risk,at,selected)
        or pursuitSafetyCandidate(bot,risk,at,selected)
        or towerReturnSafetyCandidate(bot,risk,at,selected)
    if exit then return sideSafetyIntent(exit) end
    -- Re-entering tower fire is a side-lane safety decision. Only
    -- the separate pre-control trade still uses the pilot roster.
    if not risk.disengage
        and not J.CanNotUseAction(bot) and not bot:IsRooted() and not J.IsAttacking(bot)
        and not J.HasAbilityCommitment(bot) then
        local reentry=towerReentry(bot,at,selected)
        local reason=(reentry or eligibleForTradeRetreat(bot,at))
            and initialLaneTradeExitReason(bot,risk,bot:GetHealth(),bot:GetMaxHealth()*laneTradeHealthReserve,nil,reentry)
        if reason then
            local point,camp=selectLaneRetreatWaypoint(bot,nil,risk)
            if point then return sideSafetyIntent({destination=point,
                reason=camp and "avoid-camp-while-retreating" or reason,pickedAt=at,towerReentry=reentry}) end
        end
    end
    if bot:GetActiveMode()==BOT_MODE_TEAM_ROAM
        and not (type(selected)=="table" and selected.sideSafety and freshRetreatSelection(bot,selected,at)) then
        return nil
    end
    local ordinary=ordinarySideSafetyCandidate(bot,risk,at,selected)
    if ordinary then return sideSafetyIntent(ordinary) end
    if eligibleForTradeRetreat(bot,at) and not risk.disengage then
        local approach=summonTowerApproach(bot,selected)
        if approach then
            local point=selectLaneRetreatWaypoint(bot,nil,risk)
            if point then return sideSafetyIntent({destination=point,reason="summon-tower-approach",summon=approach,pickedAt=at}) end
        end
        if bot.publicLaneEscapeSpell then
            local key=resumedLanePursuit(bot,risk,at,selected)
            local point=key and selectLaneRetreatWaypoint(bot,nil,risk)
            if point then return sideSafetyIntent({destination=point,reason="escape-spell-handoff",afterEscape=key,pickedAt=at}) end
        end
    end
    return nil
end

-- Only the original movement writer creates ownership. Repeated callbacks,
-- redirects and route re-screening preserve the issued leg's deadline.
function J.NoteLaneRetreatSubmission(bot,destination,risk,redirect)
    local at=DotaTime()
    local exit=risk and risk.laneExit
    local midField=exit and exit.midField
    -- Only actual withdrawals from focused, lethal non-lane units arm
    -- re-entry protection. Polling and a preventive move cannot extend it.
    if risk and risk.disengage and risk.lethalMinionSources and next(risk.lethalMinionSources) then
        bot.publicSummonWithdrawal={at=at,sources=risk.lethalMinionSources}
    end
    if risk and risk.disengage and risk.fieldPresent and bot.publicLaneFieldExit
        and midFieldActor(bot,at) and IsLocationPassable(destination) then
        local distance=GetUnitToLocationDistance(bot,destination)
        bot.publicLaneFieldExit={started=at,destination=destination,
            deadline=at+distance/math.max(100,bot:GetCurrentMovementSpeed())+1}
    end
    local sideSafety=not midField and (inSideLaneWindow(bot,at,risk) or ownsSideLaneLeg(bot,at))
    if not (midField or sideSafety) or not IsLocationPassable(destination) then return end
    if exit and exit.towerReturn then bot.publicTowerContact=nil end
    if exit and exit.summon then bot.publicSummonTowerStep=exit.summon end
    bot.publicLaneRelease=nil
    bot.publicLaneEscapeSpell=nil
    local previous=bot.publicLaneRetreat
    if previous and (redirect or (sideSafety and not previous.completed and at<previous.deadline)) then
        previous.destination=destination
        if redirect then previous.redirectedAt=at end
        if risk.nextRetreatGoal then
            previous.goal=risk.nextRetreatGoal
            previous.anchorTower=risk.nextRetreatAnchor
        end
        if exit then exit.destination=destination end
        return
    end
    if previous and previous.destination==destination then
        if risk and risk.nextRetreatGoal then
            previous.goal,previous.anchorTower=risk.nextRetreatGoal,risk.nextRetreatAnchor
        end
        return
    end
    local distance=GetUnitToLocationDistance(bot,destination)
    bot.publicLaneRetreat={sideSafety=sideSafety,midField=midField,
        departureTowers=sideSafety and departureTowers(bot,risk) or nil,
        lane=sideSafety and bot:GetAssignedLane() or nil,
        -- Preventive clearance was admitted before current low reserve.
        -- Its finite geometric goal cannot be cancelled by that same low
        -- present budget. It still shares every route/lock/deadline check.
        requiresClearance=exit and (exit.summon or exit.towerReturn or exit.meleePursuit
            or exit.controlExposure or exit.reason=="tower-reentry") and true or false,
        -- Admission labels are diagnostic metadata, never continuation owners.
        meleePursuit=exit and exit.meleePursuit,controlExposure=exit and exit.controlExposure,
        towerReturn=exit and exit.towerReturn,hexTower=exit and exit.hexTower,
        checkedReturn=(exit and exit.laneReturn) or (previous and previous.checkedReturn),
        afterEscape=exit and exit.afterEscape,departure=sideSafety and bot:GetLocation() or nil,
        started=at,deadline=at+distance/math.max(100,bot:GetCurrentMovementSpeed())+1,
        destination=destination,contacts=previous and previous.contacts or {},
        anchorTower=risk and risk.nextRetreatAnchor,goal=risk and risk.nextRetreatGoal}
    if sideSafety and risk then laneExitContactBudget(bot,bot.publicLaneRetreat,risk,at) end
end

-- Only the selected TeamRoam Think writes the movement command.
-- Recheck the same visible attacker during the original damage horizon.
-- The engine can clear the approach on switching modes, before first Think.
local function withdrawalReturnTarget(bot,selected,at)
    local memory=bot.publicSummonWithdrawal
    if not memory then return nil end
    if not bot:IsAlive() or at<memory.at or at-memory.at>=laneTradeRiskWindow then
        bot.publicSummonWithdrawal=nil
        return nil
    end
    if bot:HasModifier("modifier_teleporting") or bot:IsRooted() or J.CanNotUseAction(bot)
        or J.IsAttacking(bot) or J.HasAbilityCommitment(bot) then return nil end
    local mode=bot:GetActiveMode()
    local target=bot:GetTarget()
    local handoff=mode==BOT_MODE_TEAM_ROAM and type(selected)=="table" and selected.returnTarget
        and at>=selected.pickedAt and at-selected.pickedAt<=0.10
    if handoff then
        if target and target~=selected.returnTarget then return nil end
        target=selected.returnTarget
    elseif mode~=BOT_MODE_ATTACK or bot:GetCurrentActionType()~=BOT_ACTION_TYPE_ATTACK then
        return nil
    end
    if not target or not memory.sources[target] or target:IsNull() or not target:CanBeSeen()
        or not J.IsValid(target) or target:IsHero() or target:IsBuilding() or target:IsCourier()
        or target:GetTeam()~=GetOpposingTeam() then return nil end
    local current=bot:GetAttackTarget()
    if current and current~=target then return nil end
    local contact=J.GetAttackContactRange(bot,target)
    if GetUnitToUnitDistance(bot,target)<=contact or J.GetAttackContactRange(target,bot)<contact
        or J.CanKillTarget(target,bot:GetAttackDamage()+J.GetMortalStrikeBonus(bot),DAMAGE_TYPE_PHYSICAL) then return nil end
    return target
end

function J.ShouldDisengageLane(bot, selected)
    local cast=bot.publicLaneEscapeSpell
    if cast and (DotaTime()<cast.at or DotaTime()>=cast.untilAt or not bot:IsAlive()
        or bot:HasModifier("modifier_teleporting") or bot.publicLaneRetreat) then
        bot.publicLaneEscapeSpell=nil
    end
    local returnTarget=withdrawalReturnTarget(bot,selected,DotaTime())
    if DotaTime() < 0 or DotaTime() > laneEmergencyEnd or not bot:IsAlive() then
        bot.publicTowerContact=nil
        bot.publicLaneFieldExit=nil
        bot.publicLaneRelease=nil
        bot.publicLaneRetreat = nil
        return false
    end
    local at,hp,loc = DotaTime(),bot:GetHealth(),bot:GetLocation()
    local teleporting=bot:HasModifier("modifier_teleporting")
    local old = bot.publicLaneThreat
    if old ~= nil and not returnTarget and not old.risk.lethalReturn
        and old.at == at and old.hp == hp and old.x == loc.x and old.y == loc.y
        and (old.risk.towerDamage or 0)<=0
        and old.teleporting==teleporting and type(bot.publicLaneFieldExit)~="table"
        and not bot:HasModifier("modifier_sniper_assassinate")
        and not bot.publicLaneRelease and not (old.risk.laneExit and old.risk.laneExit.laneReturn)
        and not (bot.publicLaneRetreat and bot.publicLaneRetreat.sideSafety)
        and not (type(selected)=="table" and (selected.sideSafety or selected.afterEscape))
        and not (old.risk.laneExit and (old.risk.laneExit.sideSafety or old.risk.laneExit.midField))
        and (not old.risk.laneExit or not old.risk.laneExit.summon or summonTowerApproach(bot,true))
        and not (selected and not old.risk.disengage and not old.risk.laneExit
            and old.risk.sideLaneRetreatRouting and summonTowerApproach(bot,true)) then
        return old.risk.disengage,old.risk
    end
    local risk
    if teleporting then
        local decision=J.GetTeleportDecision(bot)
        risk=decision.risk;risk.disengage=decision.cancel
        bot.publicLaneFieldExit=nil
        bot.publicLaneRelease=nil
        bot.publicLaneRetreat = nil
    else
        risk=J.GetVisibleThreatBudget(bot,laneTradeRiskWindow,nil,true,returnTarget)
        risk.disengage=risk.disengage or (not not bot.publicLaneFieldExit and risk.fieldPresent)
        risk.laneExit = laneTradeExit(bot, risk, at, selected)
        if risk.lethalReturn and not risk.disengage and not risk.laneExit then
            local point=J.GetLaneRetreatDestination(bot,risk)
            if point and IsLocationPassable(point)
                and GetUnitToLocationDistance(returnTarget,point)>GetUnitToUnitDistance(bot,returnTarget) then
                risk.disengage=true
                risk.laneExit={reason="summon-withdrawal",destination=point,returnTarget=returnTarget,pickedAt=at}
                J.TraceLaneSafety(bot,"summon-withdrawal",risk,point)
            end
        end
        -- Revalidation may change a safe waypoint, never the original
        -- selection's age. Polling cannot keep an unexecuted handoff alive.
        if type(selected)=="table" and type(selected.pickedAt)=="number"
            and bot:GetActiveMode()==BOT_MODE_TEAM_ROAM
            and risk.laneExit and risk.laneExit.pickedAt then
            risk.laneExit.pickedAt=selected.pickedAt
            if freshRetreatSelection(bot,selected,at) then
                risk.laneExit.selectionHandoff=selected.selectionHandoff
            end
        end
    end
    if not risk.fieldPresent and not (risk.laneExit and risk.laneExit.fieldClearance) then bot.publicLaneFieldExit=nil end
    risk.sideLaneRetreatRouting=eligibleForTradeRetreat(bot,at)
    bot.publicLaneThreat = {at=at,hp=hp,x=loc.x,y=loc.y,teleporting=teleporting,risk=risk}
    J.TraceLaneSafety(bot,"risk-observation",risk)
    if old == nil or old.risk.disengage ~= risk.disengage then
        J.TraceLaneSafety(bot,risk.disengage and "admission-unsafe" or "admission-safe",risk)
    end
    return risk.disengage,risk
end


-- One claim query for the controlled actor's item selection and writer.
-- Generic emergency movement is not limited to the ordinary trade pilots.
-- Keep an existing fixed leg; otherwise refresh the same live decision,
-- even when the item callback follows the movement on another game tick.
-- This query neither creates a lease nor writes a replacement action.
function J.LaneWithdrawalActive(bot)
    if bot~=GetBot() or not bot:IsAlive() then return false end
    local at=DotaTime()
    local leg=bot.publicLaneRetreat
    if leg and leg.started<=at and at<leg.deadline and not leg.completed then return true end
    local observation=bot.publicLaneThreat
    local current=observation and observation.at==at and observation.risk or nil
    if current and (current.disengage==true or current.laneExit~=nil) then return true end
    local emergency,risk=J.ShouldDisengageLane(bot)
    return emergency or (risk~=nil and risk.laneExit~=nil)
end

-- Local alternatives to an early headcount-only retreat TP. A safe channel
-- is not sufficient evidence that remaining here is safe: also check the
-- walking budget, unresolved contact, fresh public enemies and actual cover.
function J.LaneRecoveryCover(bot,channel,count)
    if not eligibleForTradeRetreat(bot,DotaTime()) or count<1 or count>2 or not channel then return nil end
    local emergency,risk=J.ShouldDisengageLane(bot)
    if emergency or not risk or risk.laneExit or risk.unsafe or risk.fieldPresent
        or risk.linkedHealthLossAge~=nil or bot:WasRecentlyDamagedByTower(2) then return nil end
    local damage=math.max(channel.damage,risk.damage)
    if bot:GetHealth()-damage<bot:GetMaxHealth()*laneTradeHealthReserve then return nil end
    local visible,seen=0,{}
    for _,enemy in pairs(bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE)) do
        if J.IsValidHero(enemy) and not enemy:IsIllusion() then
            local id=enemy:GetPlayerID()
            if id and id>=0 and not seen[id] then visible=visible+1;seen[id]=true end
        end
    end
    if visible~=count then return nil end
    if damage==0 and not bot:WasRecentlyDamagedByAnyHero(2)
        and bot:HasModifier("modifier_tower_aura_bonus")
        and #bot:GetNearbyHeroes(1000,true,BOT_MODE_NONE)==0 then
        for _,tower in pairs(bot:GetNearbyTowers(1000,false)) do
            if not tower:IsNull() and tower:IsAlive() and tower:GetTeam()==bot:GetTeam()
                and GetUnitToUnitDistance(bot,tower)<=tower:GetAttackRange() then return "tower-delivery" end
        end
    end
    local supported=false
    for _,ally in pairs(bot:GetNearbyHeroes(laneTradeStep,false,BOT_MODE_NONE)) do
        if ally~=bot and J.IsValidHero(ally) and ally:GetPlayerID()~=bot:GetPlayerID()
            and ally:GetTeam()==bot:GetTeam() and not ally:IsIllusion()
            and not ally:HasModifier("modifier_teleporting")
            and ally:GetHealth()>ally:GetMaxHealth()*laneTradeHealthReserve then supported=true;break end
    end
    if not supported then return nil end
    for _,creep in pairs(bot:GetNearbyLaneCreeps(1000,true)) do
        if not creep:IsNull() and creep:CanBeSeen() and creep:IsAlive() and isUnownedLaneCreep(creep) then
            local along=GetAmountAlongLane(bot:GetAssignedLane(),creep:GetLocation())
            if along and type(along.distance)=="number" and along.distance<=laneTradeStep then return "supported-wave" end
        end
    end
end

-- Skill selection shares the movement owner's current exit decision.
function J.ShouldSaveReincarnationMana(bot,ability,ultimate)
    return bot:GetLevel()>=6 and ultimate~=nil and ultimate:GetCooldownTimeRemaining()<=3.0
        and bot:GetMana()-ability:GetManaCost()<ultimate:GetManaCost()
end

local function firstPursuitControl(bot,ally,enemy,history,locked,walkingVictim)
    local first,running
    for i=0,5 do
        local control=enemy:GetAbilityInSlot(i)
        local name=control and control:GetName()
        if visibleLaneControl(enemy,ally,history,control,name,true,locked>0) then
            local _,release,moving=visibleControlHitTime(bot,enemy,control,true,ally,locked,nil,walkingVictim)
            if not first or release<first then first=release end
            if moving and (not running or moving<running) then running=moving end
        end
    end
    return first,running
end

-- A retreating caster may bind a chasing controller before its next
-- release. This is a stationary defensive action, never an approach.
function J.GetLaneSelfPeelChannel(bot,ability,enemies)
    if not eligibleForTradeRetreat(bot,DotaTime()) or not ability
        or not ability:IsFullyCastable() or bot:GetMana()<ability:GetManaCost()
        or bot:IsInvisible() or J.CanNotUseAbility(bot) or J.CanNotUseAction(bot) or J.IsAttacking(bot)
        or bot:GetCurrentActiveAbility() or bot:HasModifier("modifier_flask_healing")
        or bot:HasModifier("modifier_warlock_fatal_bonds") then return end
    local point,duration=ability:GetCastPoint(),J.GetOwnChannelDuration(ability)
    if duration==nil or not (point>=0 and duration<math.huge) then return end
    local _,risk=J.ShouldDisengageLane(bot)
    local obs=bot.publicInterruptCasts
    if not risk or not obs or obs.sampledAt~=DotaTime()
        or risk.unsafe or risk.fieldPresent or risk.unknownProjectile then return end
    local full=J.GetVisibleThreatBudget(bot,point+duration,nil,true)
    if full.unsafe or full.fieldPresent or full.unknownDot
        or bot:GetHealth()-full.damage<bot:GetMaxHealth()*laneTradeHealthReserve then return end
    local best,deadline
    for _,enemy in ipairs(enemies) do
        if enemy~=nil and not enemy:IsNull() and enemy:CanBeSeen()
            and J.IsValidHero(enemy) and enemy:GetTeam()~=bot:GetTeam()
            and not J.IsSuspiciousIllusion(enemy) and J.IsChasingTarget(enemy,bot)
            and not J.HasImminentLaneStun(bot,enemy,ability)
            and GetUnitToUnitDistance(bot,enemy)<=ability:GetCastRange()
            and J.CanCastOnNonMagicImmune(enemy) and J.CanCastOnTargetAdvanced(enemy) then
            local key=J.GetObservedSourceKey(bot,enemy)
            local h=bot.publicInterruptCasts.sources[key]
            local first,running
            if h then first,running=firstPursuitControl(bot,bot,enemy,h,0,true) end
            if first and point<first and running and running<point+duration
                and not visibleChannelControl(bot,point+duration,enemy,true)
                and (not deadline or first<deadline
                    or (first==deadline and enemy:GetPlayerID()<best:GetPlayerID())) then
                best,deadline=enemy,first
            end
        end
    end
    return best
end


-- The hero coordinator is the only spell writer. Compare how much
-- damage each visible source could land before an in-range stun ends.
function J.GetLaneEscapeTarget(bot,ability,enemies)
    if not eligibleForTradeRetreat(bot,DotaTime()) then return nil,false end
    if not ability or not ability:IsFullyCastable() or bot:GetMana()<ability:GetManaCost()
        or bot:IsInvisible() or J.CanNotUseAbility(bot) or J.IsAttacking(bot) then return nil,true end
    local _,risk=J.ShouldDisengageLane(bot)
    local observed=bot.publicInterruptCasts
    if not risk or not observed or observed.sampledAt~=DotaTime() then return nil,true end
    local speed,point=controlProjectileSpeed(ability),ability:GetCastPoint()
    local stun=ability:GetSpecialValueFloat("blast_stun_duration")
    if speed<=0 or point<0 or stun<=0 then return nil,true end
    local best,bestSaved,bestImpact,bestId
    for _,enemy in ipairs(enemies) do
        if J.IsValidHero(enemy) and enemy:GetTeam()~=bot:GetTeam()
            and not J.IsSuspiciousIllusion(enemy) and not J.IsDisabled(enemy)
            and J.CanCastOnNonMagicImmune(enemy) and J.CanCastOnTargetAdvanced(enemy)
            and GetUnitToUnitDistance(bot,enemy)<=ability:GetCastRange() then
            local source=J.GetObservedSourceKey(bot,enemy)
            local contact
            for unit,o in pairs(risk.heroObservations or {}) do
                if unit==enemy or o.identity==source then contact=o;break end
            end
            local h=observed.sources[source]
            local first=h and firstPursuitControl(bot,bot,enemy,h,0)
            local threatened=enemy:GetAttackTarget()==bot or J.IsChasingTarget(enemy,bot)
                or bot:WasRecentlyDamagedByHero(enemy,5)
                or (first and first<=laneTradeRiskWindow)
            if contact and contact.controlBudget and threatened then
                local impact=point+GetUnitToUnitDistance(bot,enemy)/speed
                local saved=contact.controlBudget(impact,impact+stun)
                local id=enemy:GetPlayerID()
                if saved>0 and (not best or saved>bestSaved
                    or (saved==bestSaved and (impact<bestImpact or (impact==bestImpact and id<bestId)))) then
                    best,bestSaved,bestImpact,bestId=enemy,saved,impact,id
                end
            end
        end
    end
    if best and bot.xingyiLaneSafetyTrace then
        print(string.format("[XY escape-target] t=%.3f hero=%s target=%s delayedBeforeEnd=%.1f impact=%.3f",
            DotaTime(),bot:GetUnitName(),best:GetUnitName(),bestSaved,bestImpact))
    end
    return best,true
end

-- Defensive handoff. Project only a chasing enemy's next control on a
-- retreating ally. The observer (and the public cooldown record) is ours.
local function lanePeelDeadline(bot,ally,enemy,ability,history)
    if not J.IsChasingTarget(enemy,ally) or enemy:GetCurrentActiveAbility()
        or not bot:IsFacingLocation(enemy:GetLocation(),45)
        or enemy:IsRooted() or enemy:IsNightmared() or J.HasImminentLaneStun(bot,enemy,ability) then return end
    local distance=GetUnitToUnitDistance(bot,enemy)
    local speed=controlProjectileSpeed(ability)
    local stun=ability:GetSpecialValueFloat("blast_stun_duration")
    if speed<=0 or stun<=0 or distance>ability:GetCastRange() then return end
    local impact=ability:GetCastPoint()+distance/speed
    local locked=0
    if enemy:IsHexed() then
        -- Only project through a known, expiring disable. Do not count
        -- silence caused by that hex as a permanent lockout.
        locked=math.max(J.GetModifierTime(enemy,"modifier_shadow_shaman_voodoo"),
                        J.GetModifierTime(enemy,"modifier_lion_voodoo"))
        if locked<=0 or locked>=impact then return end
        if enemy:IsSilenced() then
            for i=0,enemy:NumModifiers()-1 do
                local name=enemy:GetModifierName(i)
                if name and string.find(name,"silenc",1,true) then
                    local remaining=enemy:GetModifierRemainingDuration(i)
                    if not remaining or remaining<=0 or remaining>locked then return end
                end
            end
        end
    end
    local first=firstPursuitControl(bot,ally,enemy,history,locked)
    -- A stun landing after release cannot recall a projectile. A spell
    -- which cannot be released before our own control ends needs no peel.
    if first and impact<first and first<impact+stun then return first end
end

local function underHeroAttack(ally)
    if ally:WasRecentlyDamagedByAnyHero(2) then return true end
    for _,shot in pairs(ally:GetIncomingTrackingProjectiles() or {}) do
        local source=shot.caster
        if shot.is_attack and source and not source:IsNull() and source:CanBeSeen()
            and source:IsHero() and source:GetTeam()~=ally:GetTeam() then return true end
    end
    return false
end

function J.GetLanePeelTarget(bot,ability,allies,enemies)
    if not eligibleForTradeRetreat(bot,DotaTime()) or not ability:IsFullyCastable()
        or bot:GetMana()<ability:GetManaCost() or bot:GetCurrentActiveAbility()
        or J.CanNotUseAbility(bot) or J.IsAttacking(bot) or bot:IsInvisible()
        or bot:HasModifier("modifier_flask_healing") or J.HasFiniteLife(bot) then return end
    local best,deadline
    for _,ally in ipairs(allies) do
        if ally~=bot and J.IsValidHero(ally) and ally:GetTeam()==bot:GetTeam()
            and not ally:IsIllusion() and not ally:IsInvulnerable() and not ally:IsChanneling()
            and ally:GetActiveMode()==BOT_MODE_RETREAT and underHeroAttack(ally)
            and GetUnitToUnitDistance(bot,ally)<=1200 then
            local emergency,risk=J.ShouldDisengageLane(bot)
            local obs=bot.publicInterruptCasts
            if emergency or not risk or risk.laneExit or risk.fieldPresent or risk.unknownProjectile
                or not obs or obs.sampledAt~=DotaTime()
                or bot:GetHealth()-risk.damage<bot:GetMaxHealth()*laneTradeHealthReserve then return end
            for _,enemy in ipairs(enemies) do
                if J.IsValidHero(enemy) and enemy:GetTeam()~=bot:GetTeam()
                    and J.CanCastOnNonMagicImmune(enemy) and J.CanCastOnTargetAdvanced(enemy)
                    and not enemy:HasModifier("modifier_teleporting") then
                    local h=obs.sources[J.GetObservedSourceKey(bot,enemy)]
                    local at=h and lanePeelDeadline(bot,ally,enemy,ability,h)
                    if at and (not deadline or at<deadline or
                        (at==deadline and enemy:GetPlayerID()<best:GetPlayerID())) then
                        best,deadline=enemy,at
                    end
                end
            end
        end
    end
    if best and not J.HasLaningCreepShot(bot,ability:GetCastPoint(),true) then return best end
end

-- A selected deny must not consume the only chance to stop an
-- approaching disable. Compare our impact to their release, not to the
-- later arrival of a projectile that can no longer be interrupted.
function J.GetLaneDenyCover(bot,ability,deny)
    if not deny or deny:IsNull() or not deny:CanBeSeen() or not deny:IsAlive()
        or deny:GetTeam()~=bot:GetTeam() or not isUnownedLaneCreep(deny)
        or deny:GetHealth()>=deny:GetMaxHealth()*0.5 or deny:IsAttackImmune() or deny:IsInvulnerable()
        or not eligibleForTradeRetreat(bot,DotaTime()) or bot:GetAttackRange()>=326
        or not ability or not ability:IsFullyCastable() or bot:IsInvisible() or bot:IsDisarmed()
        or bot:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
        or bot:GetMana()<ability:GetManaCost() or J.CanNotUseAbility(bot) or J.IsAttacking(bot) or bot:GetCurrentActiveAbility()
        or not bot:WasRecentlyDamagedByAnyHero(2.0) then return end
    local mode=bot:GetActiveMode()
    if mode~=BOT_MODE_TEAM_ROAM and mode~=BOT_MODE_LANING then return end
    local chosen,attacking=bot:GetTarget(),bot:GetAttackTarget()
    if (chosen or attacking)~=deny or (attacking and attacking~=deny)
        or GetUnitToUnitDistance(bot,deny)>bot:GetAttackRange()+50 then return end
    local speed,point=ability:GetSpecialValueFloat("blast_speed"),ability:GetCastPoint()
    if not (speed>0 and speed<math.huge and point>=0) then return end
    local delay=J.GetAttackProDelayTime(bot,deny)
    if not (delay>0 and delay<=bot:GetSecondsPerAttack())
        or not J.WillKillTarget(deny,bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL,delay,true) then return end
    local emergency,risk=J.ShouldDisengageLane(bot)
    if emergency or not risk or risk.laneExit or not crossfire(bot,risk) then return end
    local observed=bot.publicInterruptCasts
    if not observed or observed.sampledAt~=DotaTime() then return end
    local first,caster
    for enemy in pairs(risk.heroThreatSources) do
        if not enemy:IsNull() and enemy:CanBeSeen() and J.IsValidHero(enemy) then
            local history=observed.sources[J.GetObservedSourceKey(bot,enemy)]
            local active=enemy:GetCurrentActiveAbility()
            local target=active and enemy:GetAbilityTarget()
            for slot=0,5 do
                local control=enemy:GetAbilityInSlot(slot)
                local name=control and control:GetName()
                if availableLaneControl(bot,enemy,history,active,target,control,name,false,false) then
                    local _,release=visibleControlHitTime(bot,enemy,control,true)
                    if not first or release<first then first,caster=release,enemy end
                end
            end
        end
    end
    if not caster or not bot:WasRecentlyDamagedByHero(caster,2.0)
        or not J.CanCastOnNonMagicImmune(caster) or not J.CanCastOnTargetAdvanced(caster)
        or J.IsDisabled(caster) then return end
    local distance=GetUnitToUnitDistance(bot,caster)
    if distance>ability:GetCastRange() then return end
    -- Require immediate cover to win even at current distance, and
    -- delayed cover to lose even with the pursuer closing at full speed.
    local now=point+distance/speed
    local after=point+delay
    local move=math.max(0,caster:GetCurrentMovementSpeed())
    local late=after+math.max(0,distance-move*after)/(speed+move)
    if now>=first or late<=first then return end
    local longer=J.GetVisibleThreatBudget(bot,laneTradeRiskWindow+bot:GetSecondsPerAttack(),nil,true)
    if bot:GetHealth()-longer.damage>=bot:GetMaxHealth()*laneTradeHealthReserve then return end
    return caster
end

function J.IsEndingLaneTrade(bot, includeEmergency)
    local at=DotaTime()
    if not eligibleForTradeRetreat(bot,at)
        and not (includeEmergency and ownsSideLaneLeg(bot,at)) then return false end
    local emergency,risk=J.ShouldDisengageLane(bot)
    -- Emergency withdrawal can own the move without an ordinary laneExit.
    return (includeEmergency and emergency==true) or (risk~=nil and risk.laneExit~=nil)
end


function J.CanNotUseAbility( bot )

	return not bot:IsAlive()
			or J.HasQueuedAction( bot )
			or bot:IsInvulnerable()
			or bot:IsCastingAbility()
			or bot:IsUsingAbility()
			or bot:IsChanneling()
			or bot:IsSilenced()
			or bot:IsStunned()
			or bot:IsHexed()
			or bot:IsNightmared()
			or bot:HasModifier( "modifier_doom_bringer_doom" )
			or bot:HasModifier( 'modifier_item_forcestaff_active' )

end



--友军生物数量
function J.GetUnitAllyCountAroundEnemyTarget( target, nRadius )

	local targetLoc = target:GetLocation()
	local heroCount = J.GetNearbyAroundLocationUnitCount( false, true, nRadius, targetLoc )
	local creepCount = J.GetNearbyAroundLocationUnitCount( false, false, nRadius, targetLoc )

	return heroCount + creepCount

end


--敌军生物数量
function J.GetAroundTargetEnemyUnitCount( target, nRadius )

	local targetLoc = target:GetLocation()
	local heroCount = J.GetNearbyAroundLocationUnitCount( true, true, nRadius, targetLoc )
	local creepCount = J.GetNearbyAroundLocationUnitCount( true, false, nRadius, targetLoc )

	return heroCount + creepCount

end


--敌军英雄数量
function J.GetAroundTargetEnemyHeroCount( target, nRadius )

	return J.GetNearbyAroundLocationUnitCount( true, true, nRadius, target:GetLocation() )

end


--通用数量
function J.GetNearbyAroundLocationUnitCount( bEnemy, bHero, nRadius, vLoc )

	local bot = GetBot()
	local nCount = 0
	local unitList = {}

	if bHero
	then
		unitList = bot:GetNearbyHeroes( 1600, bEnemy, BOT_MODE_NONE )
	else
		unitList = bot:GetNearbyCreeps( 1600, bEnemy )
	end

	for _, u in pairs( unitList )
	do
		if u:IsAlive()
			and GetUnitToLocationDistance( u, vLoc ) <= nRadius
		then
			nCount = nCount + 1
		end
	end

	return nCount

end


-- Opt-in evidence before the existing queue preparer can clear a native
-- attack. This observes only own/public inputs and never plans or commands.
function J.TraceLaneSpellIntent(bot,ability,target,motive)
    if bot.xingyiLaneSafetyTrace~=true then return end
    local function describe(unit)
        if unit==nil then return "none",-1,-1 end
        if unit:IsNull() then return "null",-1,-1 end
        if not unit:CanBeSeen() then return "fog",-1,-1 end
        return unit:GetUnitName(),unit:GetHealth(),GetUnitToUnitDistance(bot,unit)
    end
    local attackName,attackHP,attackDistance=describe(bot:GetAttackTarget())
    local name=describe(target)
    local label=tostring(motive or "unknown"):gsub("%s","_")
    print(string.format("[XY spell-intent] t=%.3f hero=%s ability=%s motive=%s phase=before-prepare action=%d activity=%d cycle=%.3f point=%.3f interval=%.3f lastAttack=%.3f attackTarget=%s attackHP=%d attackDistance=%.1f target=%s",
        DotaTime(),bot:GetUnitName(),ability:GetName(),label,bot:GetCurrentActionType(),bot:GetAnimActivity(),bot:GetAnimCycle(),
        bot:GetAttackPoint(),bot:GetSecondsPerAttack(),bot:GetLastAttackTime(),attackName,attackHP,attackDistance,name))
end

-- Ordinary lane pokes share one read-only admission decision. The existing
-- hero coordinator owns the single spell action; this planner never moves.
-- A last-mana blast can join a real attack, not a target selection.
-- This is only a nomination for normal trade admission, never a solo kill.
local function laneBurstTarget(bot,ability,target)
    if not target or ability:GetName()~="skeleton_king_hellfire_blast"
        or not eligibleForTradeRetreat(bot,DotaTime()) or not J.IsGoingOnSomeone(bot)
        or not J.IsValidHero(target) or target:GetTeam()==bot:GetTeam() or target:IsAttackImmune()
        or bot:IsDisarmed() or bot:IsRooted() or bot:GetMana()<ability:GetManaCost()
        or target:HasModifier("modifier_teleporting") or target:GetCurrentActiveAbility()
        or J.IsDisabled(target) or J.HasImminentLaneStun(bot,target,ability) then return end
    local distance=GetUnitToUnitDistance(bot,target)
    if distance>ability:GetCastRange() or not bot:IsFacingLocation(target:GetLocation(),45) then return end
    local speed=controlProjectileSpeed(ability)
    local point,stun=ability:GetCastPoint(),ability:GetSpecialValueFloat("blast_stun_duration")
    local move=math.max(0,target:GetCurrentMovementSpeed())
    if speed<=move or stun<=0 or bot:GetCurrentMovementSpeed()<=0 then return end
    -- Use the longer flight against a fleeing target to budget healing and
    -- the approach. The attack timer runs during the cast and subsequent walk.
    local impact=(point*speed+distance)/(speed-move)
    local walk=math.max(0,distance+move*impact-bot:GetAttackRange())/bot:GetCurrentMovementSpeed()
    local ready=bot:GetLastAttackTime()+bot:GetSecondsPerAttack()-GameTime()
    local swing=bot:GetAttackPoint()/math.max(.01,bot:GetAttackSpeed())
    if math.max(ready,point+walk+swing)>impact+stun then return end
    local obs=bot.publicInterruptCasts
    local h=obs and obs.sampledAt==DotaTime() and obs.sources[J.GetObservedSourceKey(bot,target)]
    if not h then return end
    local release=firstPursuitControl(bot,bot,target,h,0)
    if release and release<=impact then return end

    local duration=ability:GetSpecialValueFloat("blast_dot_duration")
    local magic=ability:GetSpecialValueInt("damage")+duration*ability:GetSpecialValueFloat("blast_dot_damage")
    local damage=target:GetActualIncomingDamage(magic*(1+bot:GetSpellAmp()),DAMAGE_TYPE_MAGICAL)
    local life=target:GetHealth()+laneHealing(bot,target,impact,impact+stun+duration)
        +math.max(0,target:GetHealthRegen())*(impact+stun+duration)
    local own=target:GetActualIncomingDamage(bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)
    for _,ally in ipairs(bot:GetNearbyHeroes(900,false,BOT_MODE_NONE)) do
        if ally~=bot and J.IsValidHero(ally) and ally:GetTeam()==bot:GetTeam()
            and not ally:IsIllusion() and not ally:IsDisarmed() and not ally:IsStunned()
            and not ally:IsHexed() and not ally:IsChanneling() and not ally:IsNightmared()
            and not ally:IsCastingAbility() and not ally:IsUsingAbility()
            and ally:GetActiveMode()~=BOT_MODE_RETREAT and not J.IsRetreating(ally)
            and ally:GetAttackTarget()==target and J.IsAttacking(ally)
            and GetUnitToUnitDistance(ally,target)<=ally:GetAttackRange()
            and J.GetAttackProDelayTime(ally,target)<=impact+stun
            and damage+own+target:GetActualIncomingDamage(ally:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)>=life then
            return target
        end
    end
end

-- Delay only a poke direction that would hand a visible opponent a
-- new single-hit deny. A different aim or a secured creep can still pay.
local function shockOffersDeny(bot,spell,damage,target,waves,allies,enemies)
    if not damage or damage<=0 or spell:GetName()~="shadow_shaman_ether_shock"
        or spell:GetSpecialValueInt("targets")<2 then return false end
    local length=spell:GetSpecialValueFloat("end_distance")
    local start,finish=spell:GetSpecialValueFloat("start_radius"),spell:GetSpecialValueFloat("end_radius")
    local p,q=bot:GetLocation(),target:GetLocation()
    local dx,dy=q.x-p.x,q.y-p.y
    local norm=math.sqrt(dx*dx+dy*dy)
    if length<=0 or start<=0 or finish<=0 or norm<=0 then return false end
    -- The cast limit locates the end of the axis, not the last
    -- secondary hit. R410/R411 both hit creeps beyond it. Use the
    -- terminal disk for exposure, not as proof we secure a last hit.
    local function coverage(creep)
        local c=creep:GetLocation()
        local x,y=c.x-p.x,c.y-p.y
        local along,across=(x*dx+y*dy)/norm,math.abs(x*dy-y*dx)/norm
        if along<0 then return false,false end
        if along<=length then
            local inside=across<=start+(finish-start)*along/length
            return inside,inside
        end
        local beyond=along-length
        return beyond*beyond+across*across<=finish*finish,false
    end
    local cast=spell:GetCastPoint()
    local function firstSwing(unit,creep,startAfter)
        local speed=unit:GetAttackSpeed()
        if not (speed>0 and speed<math.huge) then return math.huge end
        local delay=J.GetAttackProDelayTime(unit,creep)
        if startAfter==0 then return delay end
        -- Recovery runs during the cast. Only add the part of the
        -- cast not already paid while waiting to start a new swing.
        local idle=unit:GetLastAttackTime()+unit:GetSecondsPerAttack()
            -unit:GetAttackPoint()/speed-GameTime()
        return delay+math.max(0,startAfter-math.max(0,idle))
    end
    local function losesRace(creep,before,left)
        local deny=math.huge
        for _,enemy in ipairs(enemies) do
            if GetUnitToUnitDistance(enemy,creep)<=J.GetAttackContactRange(enemy,creep)
                and not enemy:IsDisarmed() and not J.IsDisabled(enemy) and not enemy:IsChanneling()
                and not enemy:IsCastingAbility() and not enemy:IsUsingAbility() then
                local hit=creep:GetActualIncomingDamage(enemy:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)
                if left<=hit and before>hit then
                    deny=math.min(deny,firstSwing(enemy,creep,cast))
                end
            end
        end
        if deny==math.huge then return false end
        for _,ally in ipairs(allies) do
            if not ally:IsDisarmed() and not J.IsDisabled(ally)
                and creep:GetActualIncomingDamage(ally:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)>=left
                and firstSwing(ally,creep,ally==bot and cast or 0)<=deny then return false end
        end
        return true
    end
    local offered=false
    local raw=damage*(1+bot:GetSpellAmp())
    for _,creep in ipairs(waves) do
        local exposed,central=false,false
        if creep:GetTeam()~=bot:GetTeam() then exposed,central=coverage(creep) end
        if exposed and not creep:IsInvulnerable() and not creep:IsMagicImmune() then
            local before=creep:GetHealth()+creep:GetHealthRegen()*cast-J.GetVisibleLaneAttackDamage(creep,cast)
            local left=before-creep:GetActualIncomingDamage(raw,DAMAGE_TYPE_MAGICAL)
            if central and before>0 and left<=0 then return false end
            if not offered and left>0 and left<creep:GetMaxHealth()*.5
                and not creep:IsAttackImmune() and losesRace(creep,before,left) then offered=true end
        end
    end
    return offered
end

function J.SelectLanePoke(bot,ability,spillDamage,attackTarget)
    local function done(target,reason,risk)
        if bot.xingyiLaneSafetyTrace==true then
            local at=DotaTime()
            -- Acceptance edges have their own receipt. Rejected polling
            -- cannot hide a success, while an unchanged ready candidate is
            -- sampled at most once per second until its actual dispatch.
            local previous=bot.publicLanePokeReadyTrace
            local ready=target~=nil
            local emitReady=ready and (previous==nil or previous.target~=target
                or previous.ability~=ability or at-previous.at>=1)
            if not ready then bot.publicLanePokeReadyTrace=nil end
            if emitReady or (not ready and (bot.publicLanePokeTraceAt==nil or at-bot.publicLanePokeTraceAt>=1)) then
                if ready then bot.publicLanePokeReadyTrace={at=at,target=target,ability=ability}
                else bot.publicLanePokeTraceAt=at end
                local name,distance="none",-1
                if target~=nil then name=target:GetUnitName();distance=GetUnitToUnitDistance(bot,target) end
                print(string.format("[XY poke] t=%.3f hero=%s mode=%d result=%s target=%s distance=%.1f hp=%d mana=%d risk=%.1f",
                    at,bot:GetUnitName(),bot:GetActiveMode(),reason,name,distance,bot:GetHealth(),bot:GetMana(),risk or -1))
            end
        end
        return target,reason
    end
    if DotaTime()<0 or DotaTime()>600 or bot:GetAssignedLane()==LANE_MID
        or not (J.IsLaning(bot) or (attackTarget~=nil and J.IsGoingOnSomeone(bot))) then
        return done(nil,"outside-lane")
    end
    if ability==nil or not ability:IsFullyCastable() then return done(nil,"spell-not-ready") end
    if J.CanNotUseAbility(bot) or J.IsAttacking(bot) then return done(nil,"committed-action") end
    if bot:GetHealth()<bot:GetMaxHealth()*0.65 or bot:HasModifier("modifier_flask_healing") then
        return done(nil,"recovering")
    end
    -- Bonds remains outside this effect observer. Word healing and harmful
    -- or uncertain applications are distinguished by the shared risk input.
    if bot:HasModifier("modifier_warlock_fatal_bonds") then return done(nil,"active-dot") end
    local cost=ability:GetManaCost()
    if bot:GetMana()-cost<math.max(cost,bot:GetMaxMana()*0.2) then
        if not laneBurstTarget(bot,ability,attackTarget) then return done(nil,"mana-reserve") end
    end
    local risk=J.GetVisibleThreatBudget(bot,math.max(3,ability:GetCastPoint()+bot:GetSecondsPerAttack()+1),nil,true)
    if risk.unknownDot or risk.dotDamage>0 or risk.possibleDotDamage>0 then return done(nil,"active-dot") end
    if risk.unsafe or risk.fieldPresent or bot:GetHealth()-risk.damage<bot:GetMaxHealth()*laneTradeHealthReserve then
        return done(nil,"trade-risk",risk.damage)
    end
    -- A poke cannot acquire a target under a nearby enemy tower and then
    -- quietly grow into a dive. No approach distance is added to cast range.
    for _,tower in pairs(bot:GetNearbyTowers(1000,true)) do
        if tower~=nil and not tower:IsNull() and tower:CanBeSeen() and tower:IsAlive() then
            return done(nil,"enemy-tower",risk.damage)
        end
    end
    local allies={bot};local seen={[bot]=true}
    for _,ally in pairs(bot:GetNearbyHeroes(900,false,BOT_MODE_NONE)) do
        if ally~=nil and not ally:IsNull() and ally:IsAlive() and not ally:IsIllusion()
            and not seen[ally] and GetUnitToUnitDistance(bot,ally)<=900
            and J.GetHP(ally)>=0.35 and not ally:IsChanneling()
            and not ally:HasModifier("modifier_teleporting") and not J.IsRetreating(ally) then
            seen[ally]=true;allies[#allies+1]=ally
        end
    end
    local enemies={}
    for _,enemy in pairs(bot:GetNearbyHeroes(1000,true,BOT_MODE_NONE)) do
        if enemy~=nil and not enemy:IsNull() and enemy:CanBeSeen() and J.IsValidHero(enemy)
            and not J.IsSuspiciousIllusion(enemy) and GetUnitToUnitDistance(bot,enemy)<=1000 then
            enemies[#enemies+1]=enemy
        end
    end
    if #enemies>#allies then return done(nil,"outnumbered",risk.damage) end
    local waves={};local waveSeen={}
    for _,enemySide in ipairs({true,false}) do
        for _,creep in pairs(bot:GetNearbyLaneCreeps(1000,enemySide)) do
            if creep~=nil and not creep:IsNull() and creep:CanBeSeen() and creep:IsAlive()
                and not waveSeen[creep] then
                waveSeen[creep]=true;waves[#waves+1]=creep
            end
        end
    end
    if #waves==0 then return done(nil,"no-wave",risk.damage) end
    local spellDelay=ability:GetCastPoint()+0.6
    local canAttack=not bot:IsDisarmed()
    for _,creep in ipairs(waves) do
        local enemy=creep:GetTeam()~=bot:GetTeam()
        if enemy or creep:GetHealth()<creep:GetMaxHealth()*0.5 then
            for _,ally in ipairs(allies) do
                local distance=GetUnitToUnitDistance(ally,creep)
                local attackRange=ally:GetAttackRange()
                if distance<=attackRange+150 then
                    local delay=J.GetAttackProDelayTime(ally,creep)
                    local damage=ally:GetAttackDamage()
                    if J.WillKillTarget(creep,damage,DAMAGE_TYPE_PHYSICAL,delay+spellDelay) then
                        return done(nil,"last-hit-window",risk.damage)
                    end
                    -- If the creep will die during the spell, the later
                    -- prediction can hide a hit the caster can complete now.
                    if ally==bot and canAttack and distance<=attackRange
                        and not creep:IsAttackImmune() and not creep:IsInvulnerable()
                        and not creep:HasModifier("modifier_fountain_glyph")
                        and J.WillKillTarget(creep,damage,DAMAGE_TYPE_PHYSICAL,delay) then
                        return done(nil,"last-hit-before-poke",risk.damage)
                    end
                    -- Ether Shock can hit a secondary creep. Do not steal a
                    -- nearby ally's possible last hit through the primary hero.
                    if enemy and ally~=bot and (spillDamage or 0)>0
                        and J.CanKillTarget(creep,spillDamage,DAMAGE_TYPE_MAGICAL) then
                        return done(nil,"ally-spill-last-hit",risk.damage)
                    end
                end
            end
        end
    end
    local best,bestScore,offered=nil,-math.huge,false
    for _,enemy in ipairs(enemies) do
        local distance=GetUnitToUnitDistance(bot,enemy)
        if (attackTarget==nil or enemy==attackTarget) and distance<=ability:GetCastRange()
            and J.CanCastOnNonMagicImmune(enemy)
            and J.CanCastOnTargetAdvanced(enemy)
            and (not J.IsDisabled(enemy)
                or not (J.Skill.sStunProjectileAbilityIndex or {})[ability:GetName()]) then
            local nearWave=false
            for _,creep in ipairs(waves) do
                if GetUnitToUnitDistance(bot,creep)<=900 and GetUnitToUnitDistance(enemy,creep)<=650 then nearWave=true;break end
            end
            if nearWave and shockOffersDeny(bot,ability,spillDamage,enemy,waves,allies,enemies) then
                offered=true
            elseif nearWave then
                local score=(1-J.GetHP(enemy))*1000-distance*0.1
                for _,ally in ipairs(allies) do
                    if ally~=bot and J.GetProperTarget(ally)==enemy then score=score+1000 end
                end
                if score>bestScore then best,bestScore=enemy,score end
            end
        end
    end
    return done(best,best~=nil and "ready" or offered and "spill-deny-race" or "no-in-range-target",risk.damage)
end

-- Every ordinary early side-lane Q nomination reaches this final read-only
-- guard before the existing hero coordinator can prepare or submit its queue.
-- Purpose is explicit for kills/interrupts/escape; unclassified hero branches
-- default to ordinary admission, including teamfight and pressure fallbacks.
function J.CanCommitOpeningSpell(bot, ability, target, spillDamage, purpose)
    local at, lane = DotaTime(), bot:GetAssignedLane()
    if at < 0 or at > 600 or (lane ~= LANE_TOP and lane ~= LANE_BOT) then
        return true, "outside-scope"
    end
    if target == nil or target:IsNull() or not target:CanBeSeen() then
        return false, "unavailable-target"
    end
    if not target:IsHero() then return true, "resource-target" end
    if purpose == "interrupt" or purpose == "kill" then return true, purpose end
    if purpose == "peel" then
        local ally=bot:GetNearbyHeroes(1200,false,BOT_MODE_NONE)
        return J.GetLanePeelTarget(bot,ability,ally,{target})==target, "peel"
    end
    if purpose == "escape" then
        -- Defensive cover never turns a retreat into an approach command.
        return GetUnitToUnitDistance(bot,target) <= ability:GetCastRange(), "in-range-cover"
    end
    local accepted, reason = J.SelectLanePoke(bot, ability, spillDamage, target)
    return accepted == target, reason
end

function J.GetAttackEnemysAllyCreepCount( target, nRadius )

	local bot = GetBot()
	local nAllyCreeps = bot:GetNearbyCreeps( nRadius, false )
	local nAttackEnemyCount = 0
	for _, creep in pairs( nAllyCreeps )
	do
		if creep:IsAlive()
			and creep:CanBeSeen()
			and creep:GetAttackTarget() == target
		then
			nAttackEnemyCount = nAttackEnemyCount + 1
		end
	end

	return nAttackEnemyCount

end

--帮助AI控制的英雄（bot）找到周围最脆弱且可以被施加法术的单位（英雄或小兵）
function J.GetVulnerableWeakestUnit( bot, bHero, bEnemy, nRadius )

	local unitList = {}
	local weakest = nil
	local weakestHP = 999999--10000
	if bHero
	then
		unitList = bot:GetNearbyHeroes( nRadius, bEnemy, BOT_MODE_NONE )
	else
		unitList = bot:GetNearbyLaneCreeps( nRadius, bEnemy )
	end

	for _, u in pairs( unitList )
	do
		if u:GetHealth() < weakestHP
			and J.CanCastOnNonMagicImmune( u )
		then
			weakest = u
			weakestHP = u:GetHealth()
		end
	end

	return weakest

end


function J.GetVulnerableUnitNearLoc( bot, bHero, bEnemy, nCastRange, nRadius, vLoc )

	local unitList = {}
	local weakest = nil
	local weakestHP = 99999--10000

	if bHero
	then
		unitList = bot:GetNearbyHeroes( nCastRange, bEnemy, BOT_MODE_NONE )
	else
		unitList = bot:GetNearbyLaneCreeps( nCastRange, bEnemy )
	end

	for _, u in pairs( unitList )
	do
		if GetUnitToLocationDistance( u, vLoc ) < nRadius
			and u:GetHealth() < weakestHP
			and J.CanCastOnNonMagicImmune( u )
		then
			weakest = u
			weakestHP = u:GetHealth()
		end
	end

	return weakest

end


function J.GetAoeEnemyHeroLocation( bot, nCastRange, nRadius, nCount )

	local nAoe = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0 )

	if nAoe.count >= nCount
	then
		local nEnemyHeroList = J.GetEnemyList( bot, 1600 )
		local nTrueCount = 0
		for _, enemy in pairs( nEnemyHeroList )
		do
			if GetUnitToLocationDistance( enemy, nAoe.targetloc ) <= nRadius
				and not enemy:IsMagicImmune()
			then
				nTrueCount = nTrueCount + 1
			end
		end

		if nTrueCount >= nCount
		then
			return nAoe.targetLoc
		end
	end

	return nil

end


function J.IsWithoutTarget( bot )

	return bot:CanBeSeen()
			and bot:GetAttackTarget() == nil
			and ( bot:GetTeam() == GetBot():GetTeam() and bot:GetTarget() == nil ) 
end

--帮助AI控制的英雄（bot）获取有效的攻击/施法目标
function J.GetProperTarget( bot )

	local target = nil
	
	if ( bot:GetTeam() == GetBot():GetTeam() )
	then
		target = bot:GetTarget()
	end

	if target == nil and bot:CanBeSeen()
	then
		target = bot:GetAttackTarget()
	end

	if target ~= nil
		and target:GetTeam() == bot:GetTeam()
		and ( target:IsHero() or target:IsBuilding() )
	then
		target = nil
	end

	return target

end


function J.IsAllyCanKill( target, purpose )
    if purpose=="interrupt" and target:HasModifier("modifier_teleporting") then
        -- Attacking the TP target is not a promise of several more hits.
        -- Only a shot already in flight can release this interrupt.
        local remaining=J.GetModifierTime(target,"modifier_teleporting")
        return remaining>0 and J.HasLethalShotBefore(target,remaining)
    end

	if target:GetHealth() / target:GetMaxHealth() > 0.38
	then
		return false
	end

	local nTotalDamage = 0
	local nDamageType = DAMAGE_TYPE_PHYSICAL
	local nTeamMember = GetTeamPlayers( GetTeam() )
	for i = 1, #nTeamMember
	do
		local ally = GetTeamMember( i )
		if ally ~= nil and ally:IsAlive() and ally:CanBeSeen()
			and ( ally:GetAttackTarget() == target )
			and GetUnitToUnitDistance( ally, target ) <= ally:GetAttackRange() + 50
		then
			nTotalDamage = nTotalDamage + ally:GetAttackDamage()
		end
	end

	nTotalDamage = nTotalDamage * 2.44 + J.GetAttackProjectileDamageByRange( target, 1200 )

	if J.CanKillTarget( target, nTotalDamage, nDamageType )
	then
		return true
	end

	return false

end


function J.IsOtherAllyCanKillTarget( bot, target )

	if target:GetHealth() / target:GetMaxHealth() > 0.38
	then
		return false
	end

	local nTotalDamage = 0
	local nDamageType = DAMAGE_TYPE_PHYSICAL
	local nTeamMember = GetTeamPlayers( GetTeam() )

	for i = 1, #nTeamMember
	do
		local ally = GetTeamMember( i )
		if ally ~= nil
			and ally ~= bot
			and ally:IsAlive()
			and not J.IsDisabled( ally )
			and ally:GetHealth() / ally:GetMaxHealth() > 0.15
			and ally:IsFacingLocation( target:GetLocation(), 20 )
			and GetUnitToUnitDistance( ally, target ) <= ally:GetAttackRange() + 50
		then
			local allyTarget = J.GetProperTarget( ally )
			if allyTarget == nil or allyTarget == target or J.IsHumanPlayer( ally )
			then
				local allyDamageTime = J.IsHumanPlayer( ally ) and 6.0 or 2.0
				nTotalDamage = nTotalDamage + ally:GetEstimatedDamageToTarget( true, target, allyDamageTime, DAMAGE_TYPE_PHYSICAL )
			end
		end
	end

	if nTotalDamage > target:GetHealth()
	then
		return true
	end

	return false
end


function J.GetAlliesNearLoc( vLoc, nRadius )

	local allies = {}
	for i = 1, 5
	do
		local member = GetTeamMember( i )
		if member ~= nil
			and member:IsAlive()
			and GetUnitToLocationDistance( member, vLoc ) <= nRadius
		then
			table.insert( allies, member )
		end
	end

	return allies

end


function J.IsAllyHeroBetweenAllyAndEnemy( hAlly, hEnemy, vLoc, nRadius )

	local vStart = hAlly:GetLocation()
	local vEnd = vLoc
	local heroList = hAlly:GetNearbyHeroes( 1600, false, BOT_MODE_NONE )
	for i, hero in pairs( heroList )
	do
		if hero ~= hAlly
		then
			local tResult = PointToLineDistance( vStart, vEnd, hero:GetLocation() )
			if tResult ~= nil
				and tResult.within
				and tResult.distance <= nRadius + 50
			then
				return true
			end
		end
	end

	heroList = hEnemy:GetNearbyHeroes( 1600, true, BOT_MODE_NONE )
	for i, hero in pairs( heroList )
	do
		if hero ~= hAlly
		then
			local tResult = PointToLineDistance( vStart, vEnd, hero:GetLocation() )
			if tResult ~= nil
				and tResult.within
				and tResult.distance <= nRadius + 50
			then
				return true
			end
		end
	end

	return false

end


function J.IsSandKingThere( bot, nCastRange, fTime )

	return false

end


function J.GetUltimateAbility( bot )

	return bot:GetAbilityInSlot( 5 )

end


function J.CanUseRefresherShard( bot )

	local ult = J.GetUltimateAbility( bot )

	if ult ~= nil
		and ult:IsPassive() == false
	then
		local ultCD = ult:GetCooldown()
		local manaCost = ult:GetManaCost()
		if bot:GetMana() >= manaCost
			and ult:GetCooldownTimeRemaining() >= ultCD / 2
		then
			return true
		end
	end

	return false

end


function J.GetMostUltimateCDUnit()

	local unit = nil
	local maxCD = 0
	for i, id in pairs( GetTeamPlayers( GetTeam() ) )
	do
		if IsHeroAlive( id )
		then
			local member = GetTeamMember( i )
			if member ~= nil and member:IsAlive()
				and member:GetUnitName() ~= "npc_dota_hero_nevermore"
				and member:GetUnitName() ~= "npc_dota_hero_arc_warden"
			then
				if member:GetUnitName() == "npc_dota_hero_silencer" or member:GetUnitName() == "npc_dota_hero_warlock"
				then
					return member
				end
				local ult = J.GetUltimateAbility( member )
				if ult ~= nil
					and ult:IsPassive() == false
					and ult:GetCooldown() >= maxCD
				then
					unit = member
					maxCD = ult:GetCooldown()
				end
			end
		end
	end

	return unit

end


function J.GetPickUltimateScepterUnit()

	local unit = nil
	local maxNetWorth = 0
	for i, id in pairs( GetTeamPlayers( GetTeam() ) )
	do
		if IsHeroAlive( id )
		then
			local member = GetTeamMember( i )
			if member ~= nil and member:IsAlive()
				and not member:HasScepter()
				and ( member:GetPrimaryAttribute() == ATTRIBUTE_INTELLECT
					 or not member:IsBot() )
			then
				if not member:IsBot()
				then
					return member
				end

				if member:GetUnitName() ~= "npc_dota_hero_warlock"
					and member:GetUnitName() ~= "npc_dota_hero_zuus"
					and ( member:GetItemInSlot( 8 ) == nil or member:GetItemInSlot( 7 ) == nil )
				then
					local mNetWorth = member:GetNetWorth()
					if mNetWorth >= maxNetWorth
					then
						unit = member
						maxNetWorth = mNetWorth
					end
				end
			end
		end
	end

	return unit

end


function J.CanUseRefresherOrb( bot )

	local ult = J.GetUltimateAbility( bot )

	if ult ~= nil
		and ult:IsPassive() == false
	then
		local ultCD = ult:GetCooldown()
		local manaCost = ult:GetManaCost()
		if bot:GetMana() >= manaCost + 375
			and ult:GetCooldownTimeRemaining() >= ultCD / 2
		then
			return true
		end
	end

	return false
end


function J.IsSuspiciousIllusion( npcTarget )

	if not npcTarget:IsHero()
		or npcTarget:IsCastingAbility()
		or npcTarget:IsUsingAbility()
		or npcTarget:IsChanneling()
		-- or npcTarget:HasModifier( "modifier_item_satanic_unholy" )
		-- or npcTarget:HasModifier( "modifier_item_mask_of_madness_berserk" )
		-- or npcTarget:HasModifier( "modifier_black_king_bar_immune" )
		-- or npcTarget:HasModifier( "modifier_rune_doubledamage" )
		-- or npcTarget:HasModifier( "modifier_rune_regen" )
		-- or npcTarget:HasModifier( "modifier_rune_haste" )
		-- or npcTarget:HasModifier( "modifier_rune_arcane" )
		-- or npcTarget:HasModifier( "modifier_item_phase_boots_active" )
	then
		return false
	end

	local bot = GetBot()

	if npcTarget:GetTeam() == bot:GetTeam()
	then
		return npcTarget:IsIllusion() or npcTarget:HasModifier( "modifier_arc_warden_tempest_double" )
	elseif npcTarget:GetTeam() == GetOpposingTeam()
	then

		if npcTarget:HasModifier( 'modifier_illusion' )
			or npcTarget:HasModifier( 'modifier_phantom_lancer_doppelwalk_illusion' )
			or npcTarget:HasModifier( 'modifier_phantom_lancer_juxtapose_illusion' )
			or npcTarget:HasModifier( 'modifier_darkseer_wallofreplica_illusion' )
			or npcTarget:HasModifier( 'modifier_terrorblade_conjureimage' )
		then
			return true
		end

		local tID = npcTarget:GetPlayerID()

		if not IsHeroAlive( tID )
		then
			return true
		end

		if GetHeroLevel( tID ) > npcTarget:GetLevel()
		then
			return true
		end
		--[[
		if GetSelectedHeroName( tID ) ~= "npc_dota_hero_morphling"
			and GetSelectedHeroName( tID ) ~= npcTarget:GetUnitName()
		then
			return true
		end
		--]]
	end

	return false

end


function J.CanCastAbilityOnTarget( npcTarget, bIgnoreMagicImmune )

	return npcTarget:CanBeSeen()
			and ( bIgnoreMagicImmune or not npcTarget:IsMagicImmune() )
			and not npcTarget:IsInvulnerable()
			and not J.IsSuspiciousIllusion( npcTarget )
			and not J.HasForbiddenModifier( npcTarget )
			-- and not J.IsAllyCanKill( npcTarget )

end


function J.CanCastOnMagicImmune( npcTarget )

	return npcTarget:CanBeSeen()
			and not npcTarget:IsInvulnerable()
			and not J.IsSuspiciousIllusion( npcTarget )
			and not J.HasForbiddenModifier( npcTarget )
			and not J.IsAllyCanKill( npcTarget )

end


function J.CanCastOnNonMagicImmune( npcTarget, purpose )

	return npcTarget:CanBeSeen()
			and not npcTarget:IsMagicImmune()
			and not npcTarget:IsInvulnerable()
			and not J.IsSuspiciousIllusion( npcTarget )
			and not J.HasForbiddenModifier( npcTarget )
			and not J.IsAllyCanKill( npcTarget, purpose )

end


function J.CanCastOnTargetAdvanced( npcTarget )

	if npcTarget:GetUnitName() == 'npc_dota_hero_antimage' --and npcTarget:IsBot()
	then

		if npcTarget:HasModifier( "modifier_antimage_spell_shield" )
			and J.GetModifierTime( npcTarget, "modifier_antimage_spell_shield" ) > 0.27
		then
			return false
		end

		if npcTarget:IsSilenced()
			or npcTarget:IsStunned()
			or npcTarget:IsHexed()
			or npcTarget:IsNightmared()
			or npcTarget:IsChanneling()
			or J.IsTaunted( npcTarget )
			or npcTarget:GetMana() < 45
			or ( npcTarget:HasModifier( "modifier_antimage_spell_shield" )
				and J.GetModifierTime( npcTarget, "modifier_antimage_spell_shield" ) < 0.27 )
		then
			if not npcTarget:HasModifier( "modifier_item_sphere_target" )
				and not npcTarget:HasModifier( "modifier_item_lotus_orb_active" )
				and not npcTarget:HasModifier( "modifier_item_aeon_disk_buff" )
				and ( not npcTarget:HasModifier( "modifier_dazzle_shallow_grave" ) or npcTarget:GetHealth() > 300 )
			then
				return true
			end
		end

		return false
	end

	return not npcTarget:HasModifier( "modifier_item_sphere_target" )
			and not npcTarget:HasModifier( "modifier_antimage_spell_shield" )
			and not npcTarget:HasModifier( "modifier_item_lotus_orb_active" )
			and not npcTarget:HasModifier( "modifier_item_aeon_disk_buff" )
			and ( not npcTarget:HasModifier( "modifier_dazzle_shallow_grave" ) or npcTarget:GetHealth() > 300 )

end


--加入时间后的进阶函数
function J.CanCastUnitSpellOnTarget( npcTarget, nDelay )

	for _, modifier in pairs( J.Buff["hero_has_spell_shield"] )
	do
		if npcTarget:HasModifier( modifier )
			and J.GetModifierTime( npcTarget, modifier ) >= nDelay
		then
			return false
		end
	end

	return true

end


function J.CanKillTarget( npcTarget, dmg, dmgType )

	return npcTarget:GetActualIncomingDamage( dmg, dmgType ) >= npcTarget:GetHealth()

end


--未计算技能增强
function J.WillKillTarget( npcTarget, dmg, dmgType, nDelay, visibleOnly )

	local targetHealth = npcTarget:GetHealth() + npcTarget:GetHealthRegen() * nDelay + 0.8

	local nRealBonus = visibleOnly == true and J.GetVisibleLaneAttackDamage(npcTarget,nDelay)
		or J.GetTotalAttackWillRealDamage( npcTarget, nDelay )

	local nTotalDamage = npcTarget:GetActualIncomingDamage( dmg, dmgType ) + nRealBonus

	return nTotalDamage > targetHealth and nRealBonus < targetHealth - 1

end


--未计算技能增强
function J.WillMixedDamageKillTarget( npcTarget, nPhysicalDamge, nMagicalDamage, nPureDamage, nDelay )

	local targetHealth = npcTarget:GetHealth() + npcTarget:GetHealthRegen() * nDelay + 0.8

	local nRealBonus = J.GetTotalAttackWillRealDamage( npcTarget, nDelay )

	local nRealPhysicalDamge = npcTarget:GetActualIncomingDamage( nPhysicalDamge, DAMAGE_TYPE_PHYSICAL )

	local nRealMagicalDamge = npcTarget:GetActualIncomingDamage( nMagicalDamage, DAMAGE_TYPE_MAGICAL )

	local nRealPureDamge = npcTarget:GetActualIncomingDamage( nPureDamage, DAMAGE_TYPE_PURE )

	local nTotalDamage = nRealPhysicalDamge + nRealMagicalDamge + nRealPureDamge + nRealBonus

	return nTotalDamage > targetHealth and nRealBonus < targetHealth - 1

end

--计算了技能增强
function J.WillMagicKillTarget( bot, npcTarget, dmg, nDelay )

	local nDamageType = DAMAGE_TYPE_MAGICAL

	local MagicResistReduce = 1 - npcTarget:GetMagicResist()

	if MagicResistReduce < 0.05 then MagicResistReduce = 0.05 end

	local HealthBack = npcTarget:GetHealthRegen() * nDelay

	local EstDamage = dmg * ( 1 + bot:GetSpellAmp() ) - HealthBack / MagicResistReduce

	if npcTarget:HasModifier( "modifier_medusa_mana_shield" )
	then
		local EstDamageMaxReduce = EstDamage * 0.98
		if npcTarget:GetMana() * 2.8 >= EstDamageMaxReduce
		then
			EstDamage = EstDamage * 0.04
		else
			EstDamage = EstDamage * 0.02 + EstDamageMaxReduce - npcTarget:GetMana() * 2.8
		end
	end

	if npcTarget:GetUnitName() == "npc_dota_hero_bristleback"
		and not npcTarget:IsFacingLocation( bot:GetLocation(), 120 )
	then
		EstDamage = EstDamage * 0.7
	end

	if npcTarget:HasModifier( "modifier_kunkka_ghost_ship_damage_delay" )
	then
		local buffTime = J.GetModifierTime( npcTarget, "modifier_kunkka_ghost_ship_damage_delay" )
		if buffTime >= nDelay then EstDamage = EstDamage * 0.55 end
	end

	if npcTarget:HasModifier( "modifier_templar_assassin_refraction_absorb" )
	then
		local buffTime = J.GetModifierTime( npcTarget, "modifier_templar_assassin_refraction_absorb" )
		if buffTime >= nDelay then EstDamage = 0 end
	end

	local nRealDamage = npcTarget:GetActualIncomingDamage( EstDamage, nDamageType )

	return nRealDamage >= npcTarget:GetHealth() + laneHealing(bot,npcTarget,nDelay)

end


function J.HasForbiddenModifier( npcTarget )

	for _, mod in pairs( J.Buff['enemy_is_immune'] )
	do
		if npcTarget:HasModifier( mod )
		then
			return true
		end
	end

	if npcTarget:IsHero()
	then
		local enemies = npcTarget:GetNearbyHeroes( 800, false, BOT_MODE_NONE )
		if enemies ~= nil and #enemies >= 2
		then
			for _, mod in pairs( J.Buff['enemy_is_undead'] )
			do
				if npcTarget:HasModifier( mod )
				then
					return true
				end
			end
		end
		
		if not npcTarget:IsBot()
		then
			
			local nID = npcTarget:GetPlayerID()
			local nKillCount = GetHeroKills( nID )
			local nDeathCount = GetHeroDeaths( nID )
			
			if nDeathCount >= 6 
				and nKillCount <= 6
				and nKillCount / nDeathCount <= 0.5
			then
				return true
			end
		
		end
		
	else
		if npcTarget:HasModifier( "modifier_crystal_maiden_frostbite" )
			or npcTarget:HasModifier( "modifier_fountain_glyph" )
		then
			return true
		end
	end
	
	return false
end


function J.ShouldEscape( bot )

	local tableNearbyAttackAllies = bot:GetNearbyHeroes( 800, false, BOT_MODE_ATTACK )

	if #tableNearbyAttackAllies > 0 and J.GetHP( bot ) > 0.16 then return false end

	local tableNearbyEnemyHeroes = bot:GetNearbyHeroes( 1000, true, BOT_MODE_NONE )
	if bot:WasRecentlyDamagedByAnyHero( 2.0 )
		or bot:WasRecentlyDamagedByTower( 2.0 )
		or #tableNearbyEnemyHeroes >= 2
	then
		return true
	end
end


function J.IsDisabled( npcTarget )

	if npcTarget:GetTeam() ~= GetTeam()
	then
		return npcTarget:IsRooted()
				or npcTarget:IsStunned()
				or npcTarget:IsHexed()
				or npcTarget:IsNightmared()
				or J.IsTaunted( npcTarget )
	else

		if npcTarget:IsStunned() and J.GetRemainStunTime( npcTarget ) > 0.8
		then
			return true
		end

		if npcTarget:IsSilenced()
			and not npcTarget:HasModifier( "modifier_item_mask_of_madness_berserk" )
			and J.IsWithoutTarget( npcTarget )
		then
			return true
		end

		return npcTarget:IsRooted()
				or npcTarget:IsHexed()
				or npcTarget:IsNightmared()
				or J.IsTaunted( npcTarget )

	end

end


function J.IsTaunted( npcTarget )

	return npcTarget:HasModifier( "modifier_axe_berserkers_call" )
		or npcTarget:HasModifier( "modifier_legion_commander_duel" )
		or npcTarget:HasModifier( "modifier_winter_wyvern_winters_curse" )
		or npcTarget:HasModifier( "modifier_winter_wyvern_winters_curse_aura" )

end


function J.IsInRange( bot, npcTarget, nRadius )

	return GetUnitToUnitDistance( bot, npcTarget ) <= nRadius

end


function J.IsInLocRange( npcTarget, nLoc, nRadius )

	return GetUnitToLocationDistance( npcTarget, nLoc ) <= nRadius

end


function J.IsInTeamFight( bot, nRadius )

	if nRadius == nil or nRadius > 1600 then nRadius = 1600 end

	local attackModeAllyList = bot:GetNearbyHeroes( nRadius, false, BOT_MODE_ATTACK )

	return #attackModeAllyList >= 2 and bot:GetActiveMode() ~= BOT_MODE_RETREAT

end


function J.IsRetreating( bot )


	local mode = bot:GetActiveMode()
	local modeDesire = bot:GetActiveModeDesire()
	local bDamagedByAnyHero = bot:WasRecentlyDamagedByAnyHero( 2.0 )

	return ( mode == BOT_MODE_RETREAT and modeDesire >= BOT_MODE_DESIRE_HIGH and bot:DistanceFromFountain() > 600 )
		 or ( mode == BOT_MODE_EVASIVE_MANEUVERS and bDamagedByAnyHero )
		 or ( bot:HasModifier( 'modifier_bloodseeker_rupture' ) and bDamagedByAnyHero )
		 or ( mode == BOT_MODE_FARM and modeDesire > BOT_MODE_DESIRE_ABSOLUTE )
		
end


function J.IsGoingOnSomeone( bot )

	local mode = bot:GetActiveMode()

	return mode == BOT_MODE_ROAM
		or mode == BOT_MODE_TEAM_ROAM
		or mode == BOT_MODE_ATTACK
		or mode == BOT_MODE_DEFEND_ALLY

end


function J.IsDefending( bot )

	local mode = bot:GetActiveMode()

	return mode == BOT_MODE_DEFEND_TOWER_TOP
		or mode == BOT_MODE_DEFEND_TOWER_MID
		or mode == BOT_MODE_DEFEND_TOWER_BOT

end


function J.IsPushing( bot )

	local mode = bot:GetActiveMode()

	return mode == BOT_MODE_PUSH_TOWER_TOP
		or mode == BOT_MODE_PUSH_TOWER_MID
		or mode == BOT_MODE_PUSH_TOWER_BOT

end


function J.IsLaning( bot )

	local mode = bot:GetActiveMode()

	return mode == BOT_MODE_LANING

end


function J.IsDoingRoshan( bot )

	local mode = bot:GetActiveMode()

	return mode == BOT_MODE_ROSHAN

end


function J.IsFarming( bot )

	local mode = bot:GetActiveMode()
	local nTarget = J.GetProperTarget( bot )

	return mode == BOT_MODE_FARM
			or ( nTarget ~= nil
					and nTarget:IsAlive()
					and nTarget:GetTeam() == TEAM_NEUTRAL
					and not J.IsRoshan( nTarget ) )
end


function J.IsShopping( bot )

	local mode = bot:GetActiveMode()

	return mode == BOT_MODE_RUNE
		or mode == BOT_MODE_SECRET_SHOP
		or mode == BOT_MODE_SIDE_SHOP

end


function J.GetTeamFountain()

	local Team = GetTeam()
	if Team == TEAM_DIRE
	then
		return DB
	else
		return RB
	end

end


function J.GetEnemyFountain()

	local Team = GetTeam()

	if Team == TEAM_DIRE
	then
		return RB
	else
		return DB
	end

end


function J.GetComboItem( bot, sItemName )

	local Slot = bot:FindItemSlot( sItemName )

	if Slot >= 0 and Slot <= 5
	then
		return bot:GetItemInSlot( Slot )
	end

end


function J.HasItem( bot, sItemName )

	local Slot = bot:FindItemSlot( sItemName )

	if Slot >= 0 and Slot <= 5 then	return true end

	return false

end


function J.IsItemAvailable( sItemName )

	local bot = GetBot()

	local slot = bot:FindItemSlot( sItemName )

	if slot >= 0 and slot <= 5
	then
		return bot:GetItemInSlot( slot )
	end

end


function J.GetMostHpUnit( unitList )

	local mostHpUnit = nil
	local maxHP = 0
	for _, unit in pairs( unitList )
	do
		local uHp = unit:GetHealth()
		if uHp > maxHP
		then
			mostHpUnit = unit
			maxHP = uHp
		end
	end

	return mostHpUnit

end


function J.GetLeastHpUnit( unitList )

	local leastHpUnit = nil
	local minHP = 999999

	for _, unit in pairs( unitList )
	do
		local uHp = unit:GetHealth()
		if uHp < minHP
		then
			leastHpUnit = unit
			minHP = uHp
		end
	end

	return leastHpUnit

end


function J.IsAllowedToSpam( bot, nManaCost )

	if bot:HasModifier( "modifier_silencer_curse_of_the_silent" ) then return false end

	if bot:HasModifier( "modifier_rune_regen" ) then return true end

	return ( bot:GetMana() - nManaCost ) / bot:GetMaxMana() >= fKeepManaPercent

end


function J.IsAllyUnitSpell( sAbilityName )

	return J.Skill['sAllyUnitAbilityIndex'][sAbilityName] == true

end


function J.IsProjectileUnitSpell( sAbilityName )

	return J.Skill['sProjectileAbilityIndex'][sAbilityName] == true


end


function J.IsOnlyProjectileSpell( sAbilityName )

	return J.Skill['sOnlyProjectileAbilityIndex'][sAbilityName] == true

end


function J.IsStunProjectileSpell( sAbilityName )

	return J.Skill['sStunProjectileAbilityIndex'][sAbilityName] == true

end


function J.IsWillBeCastUnitTargetSpell( bot, nRadius )

	if nRadius > 1600 then nRadius = 1600 end

	local enemyList = bot:GetNearbyHeroes( nRadius, true, BOT_MODE_NONE )
	for _, npcEnemy in pairs( enemyList )
	do
		if npcEnemy ~= nil and npcEnemy:IsAlive()
			and ( npcEnemy:IsCastingAbility() or npcEnemy:IsUsingAbility() )
			and npcEnemy:IsFacingLocation( bot:GetLocation(), 20 )
		then
			local nAbility = npcEnemy:GetCurrentActiveAbility()
			if nAbility ~= nil
				and nAbility:GetBehavior() == ABILITY_BEHAVIOR_UNIT_TARGET
			then
				local sAbilityName = nAbility:GetName()
				if not J.IsAllyUnitSpell( sAbilityName )
				then
					if J.IsInRange( npcEnemy, bot, 330 )
						or not J.IsProjectileUnitSpell( sAbilityName )
					then
						if not J.IsHumanPlayer( npcEnemy )
						then
							return true
						else
							local nCycle = npcEnemy:GetAnimCycle()
							local nPoint = nAbility:GetCastPoint()
							if nCycle > 0.1 and nPoint * ( 1 - nCycle ) < 0.27 --极限时机0.26
							then
								return true
							end
						end
					end
				end
			end
		end
	end

	return false

end


function J.IsWillBeCastPointSpell( bot, nRadius )

	local enemyList = bot:GetNearbyHeroes( nRadius, true, BOT_MODE_NONE )

	for _, npcEnemy in pairs( enemyList )
	do
		if npcEnemy ~= nil and npcEnemy:IsAlive()
			and ( npcEnemy:IsCastingAbility() or npcEnemy:IsUsingAbility() )
			and npcEnemy:IsFacingLocation( bot:GetLocation(), 50 )
		then
			local nAbility = npcEnemy:GetCurrentActiveAbility()
			if nAbility ~= nil
			then
				if nAbility:GetBehavior() == ABILITY_BEHAVIOR_POINT
					or nAbility:GetBehavior() == ABILITY_BEHAVIOR_NO_TARGET
					or nAbility:GetBehavior() == 48
				then
					return true
				end
			end
		end
	end

	return false

end


--可躲避敌方非攻击弹道
function J.IsProjectileIncoming( bot, range )

	local incProj = bot:GetIncomingTrackingProjectiles()
	for _, p in pairs( incProj )
	do
		if p.is_dodgeable
			and not p.is_attack
			and GetUnitToLocationDistance( bot, p.location ) < range
			and ( p.caster == nil or p.caster:GetTeam() ~= GetTeam() )
			and ( p.ability ~= nil
					and not J.IsOnlyProjectileSpell( p.ability:GetName() )
					and ( p.ability:GetName() ~= "medusa_mystic_snake"
							or p.caster == nil
							or p.caster:GetUnitName() == "npc_dota_hero_medusa" ) )
		then
			return true
		end
	end

	return false

end


--可反弹敌方非攻击弹道
function J.IsUnitTargetProjectileIncoming( bot, range )

	local incProj = bot:GetIncomingTrackingProjectiles()
	for _, p in pairs( incProj )
	do
		if not p.is_attack
			and GetUnitToLocationDistance( bot, p.location ) < range
			and ( p.caster == nil
				 or ( p.caster:GetTeam() ~= bot:GetTeam()
					 and p.caster:IsHero()
					 and p.caster:GetUnitName() ~= "npc_dota_hero_antimage"
					 and p.caster:GetUnitName() ~= "npc_dota_hero_templar_assassin" ) )
			and ( p.ability ~= nil
				 and ( p.ability:GetName() ~= "medusa_mystic_snake"
						or p.caster == nil
						or p.caster:GetUnitName() == "npc_dota_hero_medusa" ) )
			and ( p.ability:GetBehavior() == ABILITY_BEHAVIOR_UNIT_TARGET
				 or not J.IsOnlyProjectileSpell( p.ability:GetName() ) )
		then
			return true
		end
	end

	return false

end


--将被眩晕的弹道
function J.IsStunProjectileIncoming( bot, range )

	local incProj = bot:GetIncomingTrackingProjectiles()
	for _, p in pairs( incProj )
	do
		if not p.is_attack
			and GetUnitToLocationDistance( bot, p.location ) < range
			and p.ability ~= nil
			and J.IsStunProjectileSpell( p.ability:GetName() )
		then
			return true
		end
	end

	return false

end


--攻击弹道
function J.IsAttackProjectileIncoming( bot, range )

	local incProj = bot:GetIncomingTrackingProjectiles()
	for _, p in pairs( incProj )
	do
		if p.is_attack
			and GetUnitToLocationDistance( bot, p.location ) < range
		then
			return true
		end
	end

	return false

end


--非攻击敌方弹道
function J.IsNotAttackProjectileIncoming( bot, range )

	local incProj = bot:GetIncomingTrackingProjectiles()
	for _, p in pairs( incProj )
	do
		if not p.is_attack
			and GetUnitToLocationDistance( bot, p.location ) < range
			and ( p.caster == nil or p.caster:GetTeam() ~= bot:GetTeam() )
			and ( p.ability ~= nil
					and ( p.ability:GetName() ~= "medusa_mystic_snake"
							or p.caster == nil
							or p.caster:GetUnitName() == "npc_dota_hero_medusa" ) )
		then
			return true
		end
	end

	return false

end


--以下可少算但不可多算
function J.GetAttackProDelayTime( bot, nCreep, priorWalk )

	local botName = bot:GetUnitName()
	local botAttackRange = bot:GetAttackRange()
	local botAttackPoint = bot:GetAttackPoint()
	local botAttackSpeed = bot:GetAttackSpeed()
	local botProSpeed = bot:GetAttackProjectileSpeed()
	local botMoveSpeed = bot:GetCurrentMovementSpeed()
	local botAttackPointTime = botAttackPoint / botAttackSpeed
	local botAttackIdleTime = bot:GetSecondsPerAttack() - botAttackPointTime
	local nLastAttackRemainIdleTime = 0

	if GameTime() - bot:GetLastAttackTime() < botAttackIdleTime
	then
		nLastAttackRemainIdleTime = botAttackIdleTime - ( GameTime() - bot:GetLastAttackTime() )
	end

	local nAttackDamageDelayTime = botAttackPointTime + nLastAttackRemainIdleTime * 0.98
    local walkTime = priorWalk or 0
    local inWindup = false
	local nDist = GetUnitToUnitDistance( bot, nCreep )

	if bot:CanBeSeen()
		and bot:GetAttackTarget() == nCreep
		and bot:GetAnimActivity() == 1503
		and bot:GetAnimCycle() < botAttackPoint
	then
		inWindup = true
		nAttackDamageDelayTime = 0.9 * ( botAttackPoint - bot:GetAnimCycle() ) / botAttackSpeed
	end

	if botAttackRange > 320 or botName == "npc_dota_hero_templar_assassin"
	then

		local ignoreDist = 39
		if bot:GetPrimaryAttribute() == ATTRIBUTE_INTELLECT then ignoreDist = 59 end

		local projectMoveDist = nDist - ignoreDist

		if projectMoveDist < 0 then projectMoveDist = 0 end

		if projectMoveDist > botAttackRange then projectMoveDist = botAttackRange - 32 end

		nAttackDamageDelayTime = nAttackDamageDelayTime + projectMoveDist / botProSpeed

		if nDist > botAttackRange + ignoreDist / 1.2 and botName ~= "npc_dota_hero_sniper"
		then
			walkTime = walkTime + ( nDist - botAttackRange - ignoreDist / 1.2 ) / botMoveSpeed
		end

	end

	if botAttackRange < 326
		and nDist > botAttackRange + 50
		and botName ~= "npc_dota_hero_templar_assassin"
	then
		walkTime = walkTime + ( nDist - botAttackRange - 50 ) / botMoveSpeed
	end

	-- The attack timer keeps running during the approach. Preserve
    -- the existing attack point, projectile flight and windup calculation.
    if walkTime > 0 and not inWindup and nLastAttackRemainIdleTime > 0
        and bot == GetBot() and eligibleForTradeRetreat(bot, DotaTime())
        and nCreep:GetTeam() == GetOpposingTeam() and nCreep:CanBeSeen()
        and isUnownedLaneCreep(nCreep) then
        walkTime = math.max(0, walkTime - nLastAttackRemainIdleTime * 0.98)
    end
    return nAttackDamageDelayTime + walkTime

end


--当前点 * 攻击间隔 / 1.0 = 当前时
function J.GetCreepAttackActivityWillRealDamage( nUnit, nTime )

	local bot = GetBot()
	local botLV = bot:GetLevel()
	local gameTime = GameTime()
	local nDamage = 0
	local othersBeEnemy = true

	if nUnit:GetTeam() ~= bot:GetTeam() then othersBeEnemy = false end

	local nCreeps = bot:GetNearbyLaneCreeps( 1600, othersBeEnemy )
	for _, creep in pairs( nCreeps )
	do
		if creep:CanBeSeen()
			and creep:GetAttackTarget() == nUnit
			and creep:GetAnimActivity() == 1503
			and creep:GetLastAttackTime() < gameTime - 0.2
		then
			local attackPoint	= creep:GetAttackPoint()
			local animCycle	 = creep:GetAnimCycle()
			local attackPerTime = creep:GetSecondsPerAttack()

			if ( J.IsKeyWordUnit( 'melee', creep )
                or (J.IsKeyWordUnit('flagbearer',creep) and isUnownedLaneCreep(creep)
                    and eligibleForTradeRetreat(bot,DotaTime()) and isUnownedLaneCreep(nUnit)
                    and creep:IsAlive() and not creep:IsDisarmed() and not creep:IsStunned()) )
                and animCycle < attackPoint
				and ( attackPoint - animCycle ) * attackPerTime < nTime * ( 0.99 - botLV / 300 )
			then
				nDamage = nDamage + creep:GetAttackDamage() * 1
			end

			if J.IsKeyWordUnit( 'ranged', creep )
				and animCycle < attackPoint
			then
				local nDist = GetUnitToUnitDistance( creep, nUnit ) - 22
				local nProjectSpeed = creep:GetAttackProjectileSpeed()
				local nProjectTime = nDist / ( nProjectSpeed + 1 )
				if ( attackPoint - animCycle ) * attackPerTime + nProjectTime < nTime * ( 0.98 - botLV / 200 )
				then
					nDamage = nDamage + creep:GetAttackDamage() * 1
				end
			end

			if J.IsKeyWordUnit( 'siege', creep )
				and animCycle < 0.292 --0.285
			then
				local nDist = GetUnitToUnitDistance( creep, nUnit ) - 28
				local nProjectSpeed = creep:GetAttackProjectileSpeed()
				local nProjectTime = nDist / ( nProjectSpeed + 1 )
				if ( 0.292 - animCycle ) * 0.699 / 0.292 + nProjectTime < nTime * ( 0.9 - botLV / 150 )
				then
					nDamage = nDamage + creep:GetAttackDamage() * 1
				end
			end

		end
	end

	return nUnit:GetActualIncomingDamage( nDamage, DAMAGE_TYPE_PHYSICAL )

end


-- Retained target only. One visible enemy hero projectile must already
-- suffice, even allowing the creep to run away from the projectile and
-- towards us. Never combine duplicate rows or project a future deny.
local function denyBeforeNewHit(bot, creep, caster, distance, speed, hit)
    if caster:GetTeam()~=creep:GetTeam() or not caster:IsHero() or caster:IsIllusion()
        or hit<=0 or creep:GetActualIncomingDamage(hit,DAMAGE_TYPE_PHYSICAL)<creep:GetHealth() then return false end
    local move,run=bot:GetCurrentMovementSpeed(),creep:GetCurrentMovementSpeed()
    if move<=0 or run<0 or speed<=run then return false end
    local reach=math.max(bot:GetAttackRange()+50,(J.GetAttackContactRange(bot,creep)))
    local gap=GetUnitToUnitDistance(bot,creep)-reach
    if gap<=0 then return false end
    -- No current windup. Give the new swing every advantage: overlap
    -- approach and attack point, ignoring cooldown and our own flight.
    local rate=bot:GetAttackSpeed()
    local point=rate>0 and bot:GetAttackPoint()/rate or 0
    local earliest=math.max(gap/(move+run),point)
    local arrival=distance*1.02/((speed-run)*0.95)
    return arrival<earliest and creep:GetActualIncomingDamage(hit,DAMAGE_TYPE_PHYSICAL)
        >=creep:GetHealth()+math.max(0,creep:GetHealthRegen())*arrival
end

-- A lane last hit needs the tower arrival time, not the discounted
-- projectile window used by the existing spell/hero estimates.
local function projectileAttackDamage(unit, delay, lane, towerImpacts, closingBot)
    local damage, towerDamage, denied = 0, 0, false
    for _, p in pairs(unit:GetIncomingTrackingProjectiles()) do
        local caster = p.caster
        if p.is_attack and caster ~= nil
            and (not lane or (not caster:IsNull() and caster:CanBeSeen() and p.location ~= nil)) then
            local speed = caster:GetAttackProjectileSpeed()
            local distance = GetUnitToLocationDistance(unit, p.location)
            if lane and caster:IsTower() then
                if caster:GetTeam() ~= unit:GetTeam() and speed > 0 and distance / speed <= delay then
                    local hit = caster:GetAttackDamage()
                    damage, towerDamage = damage + hit, towerDamage + hit
                    if towerImpacts then towerImpacts[#towerImpacts+1]=distance/speed end
                end
            else
                if caster:IsTower() then speed = speed * 0.93 end
                if speed * delay * 0.95 > distance * 1.02 then
                    local hit = caster:GetAttackDamage()
                    damage = damage + hit
                    if closingBot and not denied then
                        denied=denyBeforeNewHit(closingBot,unit,caster,distance,speed,hit)
                    end
                end
            end
        end
    end
    return damage, towerDamage, denied
end

function J.HasLethalShotBefore(target,seconds)
    if target:IsAttackImmune() then return false end
    local raw,seen=0,{}
    for _,p in pairs(target:GetIncomingTrackingProjectiles() or {}) do
        local u=p.caster
        if p.is_attack and p.location and u and not u:IsNull() and u:CanBeSeen() and u:GetTeam()==GetTeam() then
            -- A player may be represented by multiple handles. Credit at
            -- most one visible basic attack per source before the deadline.
            local id=u:IsHero() and u:GetPlayerID() or u
            local speed=u:GetAttackProjectileSpeed()
            if not seen[id] and speed>0 and GetUnitToLocationDistance(target,p.location)<seconds*speed then
                raw=raw+u:GetAttackDamage()
                seen[id]=true
            end
        end
    end
    return raw>0 and target:GetActualIncomingDamage(raw,DAMAGE_TYPE_PHYSICAL)
        >=target:GetHealth()+math.max(0,target:GetHealthRegen())*seconds
end

-- The lane path verifies a visible, non-null source and a projectile
-- location before reading launch speed, attack damage or target distance.
function J.GetVisibleLaneAttackDamage(unit,delay)
    local raw = projectileAttackDamage(unit,delay,true)
    return unit:GetActualIncomingDamage(raw,DAMAGE_TYPE_PHYSICAL)
        + J.GetCreepAttackActivityWillRealDamage(unit,delay)
end

function J.GetCreepAttackProjectileWillRealDamage(unit, delay)
    local raw = projectileAttackDamage(unit, delay, false)
    return unit:GetActualIncomingDamage(raw, DAMAGE_TYPE_PHYSICAL)
end

-- Only the currently visible swing, never a future attack inferred from
-- aggro alone. Reject the release frame and any lingering backswing.
local function towerWindupDamage(tower, creep, delay)
    if tower == nil or tower:IsNull() or not tower:CanBeSeen()
        or not tower:IsAlive() or not tower:IsTower() or tower:GetTeam() ~= GetTeam() or tower:IsDisarmed()
        or tower:IsStunned() or tower:GetAttackTarget() ~= creep then return 0 end
    local activity = tower:GetAnimActivity()
    if not activity or (activity ~= 1503 and activity ~= ACTIVITY_ATTACK and activity ~= ACTIVITY_ATTACK2) then return 0 end
    local speed, projectile = tower:GetAttackSpeed(), tower:GetAttackProjectileSpeed()
    local interval, point = tower:GetSecondsPerAttack(), tower:GetAttackPoint()
    local cycle, last = tower:GetAnimCycle(), tower:GetLastAttackTime()
    if not (speed > 0 and projectile > 0 and interval > 0 and point > 0 and last >= 0
        and cycle > 0 and cycle < 1) then return 0 end
    local windup, elapsed = point / speed, GameTime() - last
    local remaining = windup - cycle * interval
    if windup >= interval or remaining <= 0 or elapsed < interval - windup then return 0 end
    local arrival = math.max(remaining, interval - elapsed) + GetUnitToUnitDistance(tower, creep) / projectile
    if arrival <= delay then return tower:GetAttackDamage(),arrival end
    return 0
end

-- nil leaves other roles, targets and callers on their existing estimate.
-- Recheck tower-assisted deaths and denies beating a fresh attack.
-- Supplying an impact list is a read-only forecast, not an attack bid.
function J.GetLaneTowerLastHit(bot, creep, damage, delay, towerImpacts)
    if bot ~= GetBot() or not eligibleForTradeRetreat(bot, DotaTime())
        or creep == nil or creep:IsNull() or not creep:CanBeSeen() or not creep:IsAlive()
        or creep:GetTeam() ~= GetOpposingTeam() or not isUnownedLaneCreep(creep) then return nil end
    if not damage and bot:GetAttackTarget() ~= nil and J.IsAttacking(bot) then
        return {locked=true}
    end
    delay = delay or J.GetAttackProDelayTime(bot, creep)
    local closingBot = not damage and not towerImpacts and not J.IsAttacking(bot) and bot or nil
    local raw, towerDamage, denied = projectileAttackDamage(creep, delay, true, towerImpacts, closingBot)
    for _, tower in pairs(bot:GetNearbyTowers(1600, false)) do
        local swing, arrival = towerWindupDamage(tower, creep, delay)
        if arrival and towerImpacts then towerImpacts[#towerImpacts+1]=arrival end
        raw, towerDamage = raw + swing, towerDamage + swing
    end
    if not damage and towerDamage == 0 then
        if denied then return {towerDamage=0,expires=true} end
        return nil
    end
    local incoming = creep:GetActualIncomingDamage(raw, DAMAGE_TYPE_PHYSICAL)
        + J.GetCreepAttackActivityWillRealDamage(creep, delay)
    local hp = creep:GetHealth() + creep:GetHealthRegen() * delay
    local targetHealth = hp + 0.8 -- Same margin as WillKillTarget for a new bid.
    if not towerImpacts and bot.xingyiLaneSafetyTrace==true and towerDamage>0 then
        local t=DotaTime()
        local phase=damage and "candidate" or "recheck"
        local last=bot.publicTowerHitTrace
        if not last or last.creep~=creep or t-last.t>=0.25 or last.expired~=(incoming>=hp) then
            bot.publicTowerHitTrace={t=t,creep=creep,expired=incoming>=hp}
            print(string.format("[XY tower-hit] t=%.3f hero=%s phase=%s creep=%s distance=%.1f delay=%.3f hp=%.1f towerRaw=%.1f incoming=%.1f expires=%s",
                t,bot:GetUnitName(),phase,creep:GetUnitName(),GetUnitToUnitDistance(bot,creep),
                delay,hp,towerDamage,incoming,tostring(incoming>=hp)))
        end
    end
    return {
        towerDamage = towerDamage,
        expires = towerDamage > 0 and incoming >= hp,
        canLastHit = damage and incoming < targetHealth - 1
            and incoming + creep:GetActualIncomingDamage(damage, DAMAGE_TYPE_PHYSICAL) > targetHealth,
    }
end

-- A Tango approach occupies at least the walk to cast range. Compare the
-- existing attack forecast now and after that delay, without bidding for
-- the creep, predicting another tower release or retaining a target.
local function towerHitDuringWalk(bot,creep,walk,risk)
    if not creep or creep:IsNull() or not creep:CanBeSeen() or not creep:IsAlive()
        or creep:GetTeam()~=GetOpposingTeam() or not isUnownedLaneCreep(creep)
        or creep:IsInvulnerable() or creep:IsAttackImmune() then return false end
    local extra=GetUnitToUnitDistance(bot,creep)-bot:GetAttackRange()
    -- The smallest ordinary lane picker allowance is range + 200.
    -- For a step or a wounded actor protect only an already executable
    -- hit in quiet conditions. This check never orders the step itself.
    local narrow=extra>0 or J.GetHP(bot)<=0.5
    if narrow then
        if extra>200 or risk.damage~=0 or #bot:GetNearbyHeroes(900,true,BOT_MODE_NONE)>0 then return false end
        -- The ordinary pickers yield to nearby humans. Do not wait for
        -- a bid that those pickers are not allowed to make.
        for _,ally in pairs(bot:GetNearbyHeroes(900,false,BOT_MODE_NONE)) do
            if not ally:IsBot() then return false end
        end
    end
    local eta=J.GetAttackProDelayTime(bot,creep)
    if narrow and eta>walk then return false end
    local delayed=J.GetAttackProDelayTime(bot,creep,walk)
    if delayed<=eta then return false end
    local damage=bot:GetAttackDamage()
    local first=J.GetLaneTowerLastHit(bot,creep,damage,eta,{})
    if not first or first.expires then return false end
    local impacts={}
    local later=J.GetLaneTowerLastHit(bot,creep,damage,delayed,impacts)
    if not later or later.towerDamage<=0 then return false end
    if narrow then return first.canLastHit and later.expires end
    if first.canLastHit or later.canLastHit then return true end
    -- The window may both open and close during the walk.
    for _,t in ipairs(impacts) do
        if t>eta and t<delayed then
            local hit=J.GetLaneTowerLastHit(bot,creep,damage,t,{})
            if hit and hit.canLastHit then return true end
        end
    end
    return false
end

-- A tree order walks to cast range. During recent hero damage screen
-- that segment against every visible nearby enemy with the same contact
-- allowance used by short retreats. A tree farther away can still be safe.
function J.TangoApproachesEnemy(bot, tree, distance, range)
    local walk = distance - math.max(0,range or 0)
    if walk<=0 or not inSideLaneWindow(bot,DotaTime()) or not bot:WasRecentlyDamagedByAnyHero(2) then return false end
    local point
    for _,enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}) do
        if J.IsValidHero(enemy) and enemy:GetTeam()==GetOpposingTeam()
            and GetUnitToUnitDistance(bot,enemy)<=1600 and not J.IsSuspiciousIllusion(enemy) then
            point = point or J.GetLocationTowardDistanceLocation(bot,tree,walk)
            if not keepsClearOfCamp(bot:GetLocation(),point,{laneContact(bot,enemy)}) then return true end
        end
    end
    return false
end

function J.TangoWouldMissTowerHit(bot, walk)
    if walk<=0 or bot~=GetBot() or not eligibleForTradeRetreat(bot,DotaTime())
        or (not J.IsLaning(bot) and bot:GetActiveMode()~=BOT_MODE_TEAM_ROAM)
        or bot:IsDisarmed() or bot:IsRooted() or bot:IsInvisible()
        or bot:WasRecentlyDamagedByAnyHero(2) then return false end
    local emergency,risk=J.ShouldDisengageLane(bot)
    if emergency or not risk or risk.laneExit or risk.unsafe or risk.fieldPresent
        or not risk.damage or bot:GetHealth()-risk.damage<=bot:GetMaxHealth()*laneTradeHealthReserve then return false end
    for _,tower in pairs(bot:GetNearbyTowers(1600,false)) do
        if not tower:IsNull() and tower:CanBeSeen() and tower:IsAlive()
            and tower:IsTower() and tower:GetTeam()==bot:GetTeam()
            and towerHitDuringWalk(bot,tower:GetAttackTarget(),walk,risk) then return true end
    end
    return false
end

function J.GetTotalAttackWillRealDamage( nUnit, nTime )

	 return J.GetCreepAttackProjectileWillRealDamage( nUnit, nTime ) + J.GetCreepAttackActivityWillRealDamage( nUnit, nTime )

end


function J.GetAttackProjectileDamageByRange( nUnit, nRadius )

	local nDamage = 0
	local incProj = nUnit:GetIncomingTrackingProjectiles()
	for _, p in pairs( incProj )
	do
		if p.is_attack and p.location and p.caster ~= nil
            and not p.caster:IsNull() and p.caster:CanBeSeen()
			and GetUnitToLocationDistance( nUnit, p.location ) < nRadius
		then
			nDamage = nDamage + p.caster:GetAttackDamage() * 1
		end
	end

	return nDamage

end


function J.GetCorrectLoc( npcTarget, fDelay )

	local nStability = npcTarget:GetMovementDirectionStability()

	local vFirst = npcTarget:GetLocation()
	local vFuture = npcTarget:GetExtrapolatedLocation( fDelay )
	local vMidFutrue = ( vFirst + vFuture ) * 0.5
	local vLowFutrue = ( vFirst + vMidFutrue ) * 0.5
	local vHighFutrue = ( vFuture + vMidFutrue ) * 0.5


	if nStability < 0.5
	then
		return vLowFutrue
	elseif nStability < 0.7
	then
		return vMidFutrue
	elseif nStability < 0.9
	then
		return vHighFutrue
	end

	return vFuture
end


function J.GetEscapeLoc()

	local bot = GetBot()
	local team = GetTeam()

	if bot:DistanceFromFountain() > 2500
	then
		return GetAncient( team ):GetLocation()
	else
		if team == TEAM_DIRE
		then
			return DB
		else
			return RB
		end
	end

end


function J.IsStuck2( bot )

	if bot.stuckLoc ~= nil and bot.stuckTime ~= nil
	then
		local EAd = GetUnitToUnitDistance( bot, GetAncient( GetOpposingTeam() ) )
		if DotaTime() > bot.stuckTime + 5.0 and GetUnitToLocationDistance( bot, bot.stuckLoc ) < 25
			and bot:GetCurrentActionType() == BOT_ACTION_TYPE_MOVE_TO and EAd > 2200
		then
			print( bot:GetUnitName().." is stuck" )
			--DebugPause()
			return true
		end
	end

	return false

end


function J.IsStuck( bot )

	if bot.stuckLoc ~= nil and bot.stuckTime ~= nil and bot:CanBeSeen()
	then
		local attackTarget = bot:GetAttackTarget()
		local EAd = GetUnitToUnitDistance( bot, GetAncient( GetOpposingTeam() ) )
		local TAd = GetUnitToUnitDistance( bot, GetAncient( GetTeam() ) )
		local Et = bot:GetNearbyTowers( 450, true )
		local At = bot:GetNearbyTowers( 450, false )
		if bot:GetCurrentActionType() == BOT_ACTION_TYPE_MOVE_TO
			and attackTarget == nil and EAd > 2200 and TAd > 2200 and #Et == 0 and #At == 0
			and DotaTime() > bot.stuckTime + 5.0
			and GetUnitToLocationDistance( bot, bot.stuckLoc ) < 25
		then
			print( bot:GetUnitName().." is stuck" )
			return true
		end
	end

	return false

end


function J.IsExistInTable( u, tUnit )

	for _, t in pairs( tUnit )
	do
		if u == t
		then
			return true
		end
	end

	return false

end


function J.CombineTwoTable( tableA, tableB )

	local targetTable = tableA
	local Num = #tableA

	for i, u in pairs( tableB )
	do
		targetTable[Num + i] = u
	end

	return targetTable
end


function J.GetInvUnitInLocCount( bot, nRadius, nFindRadius, vLocation, pierceImmune )

	local nUnits = 0
	if nRadius > 1600 then nRadius = 1600 end
	local unitList = bot:GetNearbyHeroes( nRadius, true, BOT_MODE_NONE )
	for _, u in pairs( unitList ) do
		if ( ( pierceImmune and J.CanCastOnMagicImmune( u ) )
			 or ( not pierceImmune and J.CanCastOnNonMagicImmune( u ) ) )
			and GetUnitToLocationDistance( u, vLocation ) <= nFindRadius
		then
			nUnits = nUnits + 1
		end
	end

	return nUnits

end


function J.GetInLocLaneCreepCount( bot, nRadius, nFindRadius, vLocation )

	local nUnits = 0
	if nRadius > 1600 then nRadius = 1600 end
	local unitList = bot:GetNearbyLaneCreeps( nRadius, true )
	for _, u in pairs( unitList ) do
		if GetUnitToLocationDistance( u, vLocation ) <= nFindRadius
		then
			nUnits = nUnits + 1
		end
	end

	return nUnits

end


function J.GetInvUnitCount( pierceImmune, unitList )

	local nUnits = 0
	if unitList ~= nil
	then
		for _, u in pairs( unitList )
		do
			if ( pierceImmune and J.CanCastOnMagicImmune( u ) )
				or ( not pierceImmune and J.CanCastOnNonMagicImmune( u ) )
			then
				nUnits = nUnits + 1
			end
		end
	end

	return nUnits

end


--------------------------------------------------ew functions 2018.12.7

function J.GetDistanceFromEnemyFountain( bot )

	local EnemyFountain = J.GetEnemyFountain()
	local Distance = GetUnitToLocationDistance( bot, EnemyFountain )

	return Distance

end


function J.GetDistanceFromAllyFountain( bot )

	local OurFountain = J.GetTeamFountain()
	local Distance = GetUnitToLocationDistance( bot, OurFountain )

	return Distance

end


function J.GetDistanceFromAncient( bot, bEnemy )

	local targetAncient = GetAncient( GetTeam() )

	if bEnemy then targetAncient = GetAncient( GetOpposingTeam() ) end

	return GetUnitToUnitDistance( bot, targetAncient )

end


function J.GetAroundTargetAllyHeroCount( target, nRadius )

	local heroList = J.GetAlliesNearLoc( target:GetLocation(), nRadius )

	return #heroList

end


function J.GetAroundTargetOtherAllyHeroCount( bot, target, nRadius )

	local heroList = J.GetAlliesNearLoc( target:GetLocation(), nRadius )

	if GetUnitToUnitDistance( bot, target ) <= nRadius
	then
		return #heroList - 1
	end

	return #heroList

end


function J.GetAllyCreepNearLoc( bot, vLoc, nRadius )

	local AllyCreepsAll = bot:GetNearbyCreeps( 1600, false )
	local allyCreepList = { }

	for _, creep in pairs( AllyCreepsAll )
	do
		if creep ~= nil
			and creep:IsAlive()
			and GetUnitToLocationDistance( creep, vLoc ) <= nRadius
		then
			table.insert( allyCreepList, creep )
		end
	end

	return allyCreepList

end


function J.GetAllyUnitCountAroundEnemyTarget( bot, target, nRadius )

	local heroList = J.GetAlliesNearLoc( target:GetLocation(), nRadius )
	local creepList = J.GetAllyCreepNearLoc( bot, target:GetLocation(), nRadius )

	return #heroList + #creepList

end


function J.GetAroundBotUnitList( bot, nRadius, bEnemy )

	if nRadius > 1600 then nRadius = 1600 end

	local heroList = bot:GetNearbyHeroes( nRadius, bEnemy, BOT_MODE_NONE )
	local creepList = bot:GetNearbyCreeps( nRadius, bEnemy )
	local unitList = {}

	if #heroList > 0 and #creepList > 0
	then
		unitList = heroList
		for i = 1, #creepList
		do
			table.insert( unitList, creepList[1] )
		end
	elseif #heroList == 0
	then
		unitList = creepList
	elseif #creepList == 0
	then
		unitList = heroList
	end

	return unitList

end


function J.GetLocationToLocationDistance( fLoc, sLoc )

	local x1 = fLoc.x
	local x2 = sLoc.x
	local y1 = fLoc.y
	local y2 = sLoc.y

	return math.sqrt( math.pow( ( y2-y1 ), 2 ) + math.pow( ( x2-x1 ), 2 ) )

end


function J.GetUnitTowardDistanceLocation( bot, towardTarget, nDistance )

	local npcBotLocation = bot:GetLocation()
	local tempVector = ( towardTarget:GetLocation() - npcBotLocation ) / GetUnitToUnitDistance( bot, towardTarget )

	return npcBotLocation + nDistance * tempVector

end


function J.GetLocationTowardDistanceLocation( bot, towardLocation, nDistance )

	local npcBotLocation = bot:GetLocation()
	local tempVector = ( towardLocation - npcBotLocation ) / GetUnitToLocationDistance( bot, towardLocation )

	return npcBotLocation + nDistance * tempVector

end


function J.GetFaceTowardDistanceLocation( bot, nDistance )

	local npcBotLocation = bot:GetLocation()
	local tempRadians = bot:GetFacing() * math.pi / 180
	local tempVector = Vector( math.cos( tempRadians ), math.sin( tempRadians ) )

	return npcBotLocation + nDistance * tempVector

end


function J.SetBotPing( vLoc )

	GetBot():ActionImmediate_Ping( vLoc.x, vLoc.y, false )

end


function J.SetBotPrint( sMessage, vLoc, bReport, bPing )

	local bot = GetBot()

	local nTime = J.GetOne( DotaTime() / 10 )* 10
	local sTime = ( J.GetOne( nTime / 600 )* 10 )..":"..( nTime%60 )
	local sTeam = GetTeam() == TEAM_DIRE and "夜魇" or "天辉"

	if bDebugMode
	then

		print( sTeam..sTime.." "..J.Chat.GetNormName( bot ).." "..sMessage )

		if bReport then bot:ActionImmediate_Chat( sTime.."_"..sMessage, true ) end

		if bPing then bot:ActionImmediate_Ping( vLoc.x, vLoc.y, false ) end

	end

end


function J.SetReportMotive( bDebugFile, sMotive )

	if bDebugMode and bDebugFile and sMotive ~= nil
	then

		local nTime = J.GetOne( DotaTime() / 10 ) * 10
		local sTime = ( J.GetOne( nTime / 600 ) * 10 )..":"..( nTime%60 )
		local sTeam = GetTeam() == TEAM_DIRE and "夜魇 " or "天辉 "

		GetBot():ActionImmediate_Chat( sTime.."_"..sMotive, true )

		print( sTeam..sTime.." "..J.Chat.GetNormName( GetBot() ).." "..sMotive )

	end

end


function J.GetCastLocation( bot, npcTarget, nCastRange, nRadius )

	local nDistance = GetUnitToUnitDistance( bot, npcTarget )

	if nDistance <= nCastRange
	then
		return npcTarget:GetLocation()
	end

	if nDistance <= nCastRange + nRadius - 120
	then
		return J.GetUnitTowardDistanceLocation( bot, npcTarget, nCastRange )
	end

	if nDistance < nCastRange + nRadius - 18
		and ( ( J.IsDisabled( npcTarget ) or npcTarget:GetCurrentMovementSpeed() <= 160 )
				or npcTarget:IsFacingLocation( bot:GetLocation(), 45 )
				or ( bot:IsFacingLocation( npcTarget:GetLocation(), 45 ) and npcTarget:GetCurrentMovementSpeed() <= 220 ) )
	then
		return J.GetUnitTowardDistanceLocation( bot, npcTarget, nCastRange +18 )
	end

	if nDistance < nCastRange + nRadius + 28
		and npcTarget:IsFacingLocation( bot:GetLocation(), 30 )
		and bot:IsFacingLocation( npcTarget:GetLocation(), 30 )
		and npcTarget:GetMovementDirectionStability() > 0.95
		and npcTarget:GetCurrentMovementSpeed() >= 300
	then
		return J.GetUnitTowardDistanceLocation( bot, npcTarget, nCastRange + 18 )
	end

	return nil

end


function J.GetDelayCastLocation( bot, npcTarget, nCastRange, nRadius, nTime )

	local nFutureLoc = J.GetCorrectLoc( npcTarget, nTime )
	local nDistance = GetUnitToLocationDistance( bot, nFutureLoc )

	if nDistance > nCastRange + nRadius - 16
	then
		return nil
	end

	if nDistance > nCastRange - nRadius * 0.38
	then
		return J.GetLocationTowardDistanceLocation( bot, nFutureLoc, nCastRange +8 )
	end

	return nFutureLoc

end


function J.GetOne( number )

	return math.floor( number * 10 ) / 10

end


function J.GetTwo( number )

	return math.floor( number * 100 ) / 100

end


function J.SetQueueToInvisible( bot )

	if bot:IsAlive()
		and not bot:IsInvisible()
		and not bot:HasModifier( "modifier_item_dustofappearance" )
	then
		local enemyTowerList = bot:GetNearbyTowers( 888, true )

		if enemyTowerList[1] ~= nil then return end

		local itemAmulet = J.IsItemAvailable( 'item_shadow_amulet' )
		if itemAmulet ~= nil
			and itemAmulet:IsFullyCastable()
		then
			bot:ActionQueue_UseAbilityOnEntity( itemAmulet, bot )
			return
		end
	
		local itemGlimer = J.IsItemAvailable( 'item_glimmer_cape' )
		if itemGlimer ~= nil and itemGlimer:IsFullyCastable()
		then
			bot:ActionQueue_UseAbilityOnEntity( itemGlimer, bot )
			return
		end

		local itemInvisSword = J.IsItemAvailable( 'item_invis_sword' )
		if itemInvisSword ~= nil and itemInvisSword:IsFullyCastable()
		then
			bot:ActionQueue_UseAbility( itemInvisSword )
			return
		end

		local itemSilverEdge = J.IsItemAvailable( 'item_silver_edge' )
		if itemSilverEdge ~= nil and itemSilverEdge:IsFullyCastable()
		then
			bot:ActionQueue_UseAbility( itemSilverEdge )
			return
		end

	end


end


function J.SetQueueSwitchPtToINT( bot )

	local pt = J.IsItemAvailable( "item_power_treads" )
	if pt ~= nil and pt:IsFullyCastable()
	then
		if pt:GetPowerTreadsStat() == ATTRIBUTE_INTELLECT
		then
			bot:ActionQueue_UseAbility( pt )
			bot:ActionQueue_UseAbility( pt )
			return
		elseif pt:GetPowerTreadsStat() == ATTRIBUTE_STRENGTH
			then
				bot:ActionQueue_UseAbility( pt )
				return
		end
	end

end


function J.SetQueueUseSoulRing( bot )

	local sr = J.IsItemAvailable( "item_soul_ring" )

	if sr ~= nil and sr:IsFullyCastable()
	then
		local nEnemyCount = J.GetEnemyCount( bot, 1600 )
		local botHP = J.GetHP( bot )
		local botMP = J.GetMP( bot )
		if botHP > 0.35 + 0.1 * nEnemyCount
			and botMP < 0.99 - 0.1 * nEnemyCount
			and ( nEnemyCount <= 2 or botHP > botMP * 2.5 )
		then
			bot:ActionQueue_UseAbility( sr )
			return
		end
	end

end


function J.SetQueuePtToINT( bot, bSoulRingUsed )

	bot:Action_ClearActions( true )

	if bSoulRingUsed then J.SetQueueUseSoulRing( bot ) end

	if not J.IsPTReady( bot, ATTRIBUTE_INTELLECT )
	then
		J.SetQueueSwitchPtToINT( bot )
	end

end


function J.IsPTReady( bot, status )

	if not bot:IsAlive()
		or bot:IsMuted()
		or bot:IsChanneling()
		or bot:IsInvisible()
		or bot:GetHealth() / bot:GetMaxHealth() < 0.2
	then
		return true
	end

	if status == ATTRIBUTE_INTELLECT
	then
		status = ATTRIBUTE_AGILITY
	elseif status == ATTRIBUTE_AGILITY
		then
			status = ATTRIBUTE_INTELLECT
	end

	local pt = J.IsItemAvailable( "item_power_treads" )
	if pt ~= nil and pt:IsFullyCastable()
	then
		if pt:GetPowerTreadsStat() ~= status
		then
			return false
		end
	end

	return true

end


function J.ShouldSwitchPTStat( bot, pt )

	local ptStatus = pt:GetPowerTreadsStat()
	local botAttribute = bot:GetPrimaryAttribute()
	
	
	if ptStatus == ATTRIBUTE_INTELLECT
	then
		ptStatus = ATTRIBUTE_AGILITY
	elseif ptStatus == ATTRIBUTE_AGILITY
		then
			ptStatus = ATTRIBUTE_INTELLECT
	end
	
	if botAttribute ~= ATTRIBUTE_INTELLECT
		and botAttribute ~= ATTRIBUTE_STRENGTH
		and botAttribute ~= ATTRIBUTE_AGILITY
	then
		return ptStatus ~= ATTRIBUTE_STRENGTH
	end

	return botAttribute ~= ptStatus

end


function J.IsOtherAllysTarget( unit )

	local bot = GetBot()
	local hAllyList = bot:GetNearbyHeroes( 800, false, BOT_MODE_NONE )

	if #hAllyList <= 1 then return false end

	for _, ally in pairs( hAllyList )
	do
		if J.IsValid( ally )
			and ally ~= bot
			and not ally:IsIllusion()
			and ( J.GetProperTarget( ally ) == unit
					or ( not ally:IsBot() and ally:IsFacingLocation( unit:GetLocation(), 20 ) ) )
		then
			return true
		end
	end

	return false

end


function J.IsAllysTarget( unit )

	local bot = GetBot()
	local hAllyList = bot:GetNearbyHeroes( 800, false, BOT_MODE_NONE )

	for _, ally in pairs( hAllyList )
	do
		if J.IsValid( ally )
			and not ally:IsIllusion()
			and ( J.GetProperTarget( ally ) == unit
					or ( not ally:IsBot() and ally:IsFacingLocation( unit:GetLocation(), 12 ) ) )
		then
			return true
		end
	end

	return false

end


function J.IsKeyWordUnit( keyWord, uUnit )

	if string.find( uUnit:GetUnitName(), keyWord ) ~= nil
	then
		return true
	end

	return false
end


function J.IsHumanPlayer( nUnit )

	return not nUnit:IsBot() -- or IsPlayerBot( nUnit:GetPlayerID() )

end


function J.IsValid( nTarget )

	return nTarget ~= nil
			and not nTarget:IsNull()
			and nTarget:CanBeSeen()
			and nTarget:IsAlive()
			and not nTarget:IsBuilding()

end


function J.IsValidHero( nTarget )

	return nTarget ~= nil
			and not nTarget:IsNull()
			and nTarget:CanBeSeen()
			and nTarget:IsAlive()
			and nTarget:IsHero()
end


function J.IsValidBuilding( nTarget )

	return nTarget ~= nil
			and not nTarget:IsNull()
			and nTarget:CanBeSeen()
			and nTarget:IsAlive()
			and nTarget:IsBuilding()

end


function J.IsRoshan( nTarget )

	return nTarget ~= nil
			and not nTarget:IsNull()
			and nTarget:CanBeSeen()
			and nTarget:IsAlive()
			and string.find( nTarget:GetUnitName(), "roshan" ) ~= nil

end


function J.IsMoving( bot )

	if not bot:IsAlive() then return false end

	local vLocation = bot:GetExtrapolatedLocation( 0.6 )
	if GetUnitToLocationDistance( bot, vLocation ) > bot:GetCurrentMovementSpeed() * 0.45
	then
		return true
	end

	return false

end


function J.IsRunning( bot )

	if not bot:IsAlive() then return false end

	return bot:GetAnimActivity() == ACTIVITY_RUN

end


function J.IsAttacking( bot )

	local nAnimActivity = bot:GetAnimActivity()

	if nAnimActivity ~= ACTIVITY_ATTACK
		and nAnimActivity ~= ACTIVITY_ATTACK2
	then
		return false
	end

	if bot:GetAttackPoint() > bot:GetAnimCycle() * 0.99
	then
		return true
	end

	return false
end


function J.IsChasingTarget( bot, nTarget )

	if J.IsRunning( bot )
		and J.IsRunning( nTarget )
		and bot:IsFacingLocation( nTarget:GetLocation(), 20 )
		and not nTarget:IsFacingLocation( bot:GetLocation(), 150 )
	then
		return true
	end

	return false

end


function J.IsRealInvisible( bot )

	local enemyTowerList = bot:GetNearbyTowers( 880, true )

	if bot:IsInvisible()
		and not bot:HasModifier( 'modifier_item_dustofappearance' )
		and not bot:HasModifier( 'modifier_bloodseeker_thirst_vision' )
		and not bot:HasModifier( 'modifier_slardar_amplify_damage' )
		and not bot:HasModifier( 'modifier_sniper_assassinate' )
		and not bot:HasModifier( 'modifier_bounty_hunter_track' )
		and #enemyTowerList == 0
	then
		return true
	end


	return false

end


function J.GetModifierTime( bot, sModifierName )

	if not bot:HasModifier( sModifierName ) then return 0 end

	local npcModifier = bot:NumModifiers()
	for i = 0, npcModifier
	do
		if bot:GetModifierName( i ) == sModifierName
		then
			return bot:GetModifierRemainingDuration( i )
		end
	end

	return 0

end


function J.GetModifierCount( bot, sModifierName )

	if not bot:HasModifier( sModifierName ) then return 0 end

	local npcModifier = bot:NumModifiers()
	for i = 0, npcModifier
	do
		if bot:GetModifierName( i ) == sModifierName
		then
			return bot:GetModifierStackCount( i )
		end
	end

	return 0

end




function J.GetRemainStunTime( bot )

	if not bot:HasModifier( "modifier_stunned" ) then return 0 end

	local npcModifier = bot:NumModifiers()
	for i = 0, npcModifier
	do
		if bot:GetModifierName( i ) == "modifier_stunned"
		then
			return bot:GetModifierRemainingDuration( i )
		end
	end

	return 0

end


function J.IsTeamActivityCount( bot, nCount )

	local numPlayer = GetTeamPlayers( GetTeam() )
	for i = 1, #numPlayer
	do
		local member = GetTeamMember( i )
		if member ~= nil and member:IsAlive()
		then
			if J.GetAllyCount( member, 1600 ) >= nCount
			then
				return true
			end
		end
	end

	return false

end


function J.GetSpecialModeAllies( bot, nDistance, nMode )

	local allyList = {}
	local numPlayer = GetTeamPlayers( GetTeam() )
	for i = 1, #numPlayer
	do
		local member = GetTeamMember( i )
		if member ~= nil and member:IsAlive()
		then
			if member:GetActiveMode() == nMode
				and GetUnitToUnitDistance( member, bot ) <= nDistance
			then
				table.insert( allyList, member )
			end
		end
	end

	return allyList

end


function J.GetSpecialModeAlliesCount( nMode )

	local allyList = J.GetSpecialModeAllies( GetBot(), 99999, nMode )

	return #allyList

end


function J.GetTeamFightLocation( bot )

	local targetLocation = nil
	local numPlayer = GetTeamPlayers( GetTeam() )

	for i = 1, #numPlayer
	do
		local member = GetTeamMember( i )
		if member ~= nil and member:IsAlive()
			and J.IsInTeamFight( member, 1500 )
			and J.GetEnemyCount( member, 1400 ) >= 2
		then
			local allyList = J.GetSpecialModeAllies( member, 1400, BOT_MODE_ATTACK )
			targetLocation = J.GetCenterOfUnits( allyList )
			break
		end
	end

	return targetLocation

end


function J.GetTeamFightAlliesCount( bot )

	local numPlayer = GetTeamPlayers( GetTeam() )
	local nCount = 0
	for i = 1, #numPlayer
	do
		local member = GetTeamMember( i )
		if member ~= nil and member:IsAlive()
			and J.IsInTeamFight( member, 1200 )
			and J.GetEnemyCount( member, 1400 ) >= 2
		then
			nCount = J.GetSpecialModeAlliesCount( BOT_MODE_ATTACK )
			break
		end
	end

	return nCount

end


function J.GetCenterOfUnits( nUnits )

	if #nUnits == 0
	then
		return Vector( 0.0, 0.0 )
	end

	local sum = Vector( 0.0, 0.0 )
	local num = 0

	for _, unit in pairs( nUnits )
	do
		if unit ~= nil
			and unit:IsAlive()
		then
			sum = sum + unit:GetLocation()
			num = num + 1
		end
	end

	if num == 0 then return Vector( 0.0, 0.0 ) end

	return sum / num

end


function J.GetMostFarmLaneDesire()

	local nTopDesire = GetFarmLaneDesire( LANE_TOP )
	local nMidDesire = GetFarmLaneDesire( LANE_MID )
	local nBotDesire = GetFarmLaneDesire( LANE_BOT )

	if nTopDesire > nMidDesire and nTopDesire > nBotDesire
	then
		return LANE_TOP, nTopDesire
	end

	if nBotDesire > nMidDesire and nBotDesire > nTopDesire
	then
		return LANE_BOT, nBotDesire
	end

	return LANE_MID, nMidDesire

end


function J.GetMostDefendLaneDesire()

	local nTopDesire = GetDefendLaneDesire( LANE_TOP )
	local nMidDesire = GetDefendLaneDesire( LANE_MID )
	local nBotDesire = GetDefendLaneDesire( LANE_BOT )

	if nTopDesire > nMidDesire and nTopDesire > nBotDesire
	then
		return LANE_TOP, nTopDesire
	end

	if nBotDesire > nMidDesire and nBotDesire > nTopDesire
	then
		return LANE_BOT, nBotDesire
	end

	return LANE_MID, nMidDesire

end


function J.GetMostPushLaneDesire()

	local nTopDesire = GetPushLaneDesire( LANE_TOP )
	local nMidDesire = GetPushLaneDesire( LANE_MID )
	local nBotDesire = GetPushLaneDesire( LANE_BOT )

	if nTopDesire > nMidDesire and nTopDesire > nBotDesire
	then
		return LANE_TOP, nTopDesire
	end

	if nBotDesire > nMidDesire and nBotDesire > nTopDesire
	then
		return LANE_BOT, nBotDesire
	end

	return LANE_MID, nMidDesire

end


function J.GetNearestLaneFrontLocation( nUnitLoc, bEnemy, fDeltaFromFront )

	local nTeam = GetTeam()
	if bEnemy then nTeam = GetOpposingTeam() end

	local nTopLoc = GetLaneFrontLocation( nTeam, LANE_TOP, fDeltaFromFront )
	local nMidLoc = GetLaneFrontLocation( nTeam, LANE_MID, fDeltaFromFront )
	local nBotLoc = GetLaneFrontLocation( nTeam, LANE_BOT, fDeltaFromFront )

	local nTopDist = J.GetLocationToLocationDistance( nUnitLoc, nTopLoc )
	local nMidDist = J.GetLocationToLocationDistance( nUnitLoc, nMidLoc )
	local nBotDist = J.GetLocationToLocationDistance( nUnitLoc, nBotLoc )

	if nTopDist < nMidDist and nTopDist < nBotDist
	then
		return nTopLoc
	end

	if nBotDist < nMidDist and nBotDist < nTopDist
	then
		return nBotLoc
	end

	return nMidLoc

end


function J.GetAttackableWeakestUnit( bot, nRadius, bHero, bEnemy )

	local unitList = {}
	local weakest = nil
	local weakestHP = 99999--10000

	if bHero
	then
		unitList = bot:GetNearbyHeroes( nRadius, bEnemy, BOT_MODE_NONE )
	else
		unitList = bot:GetNearbyLaneCreeps( nRadius, bEnemy )
	end

	for _, unit in pairs( unitList )
	do
		if J.IsValid( unit )
			and unit:GetHealth() < weakestHP
			and not unit:IsAttackImmune()
			and not unit:IsInvulnerable()
			and not J.HasForbiddenModifier( unit )
			and not J.IsSuspiciousIllusion( unit )
			--and not J.IsAllyCanKill( unit )
		then
			weakest = unit
			weakestHP = unit:GetHealth()
		end
	end

	return weakest

end


function J.CanBeAttacked( npcTarget )

	return not npcTarget:IsAttackImmune()
			and not npcTarget:IsInvulnerable()
			and not J.HasForbiddenModifier( npcTarget )

end


function J.GetHP( bot )

	return bot:GetHealth() / bot:GetMaxHealth()

end


function J.GetMP( bot )
	if bot:GetUnitName() == "npc_dota_hero_huskar"then
		return bot:GetHealth() / bot:GetMaxHealth()
	end
	return bot:GetMana() / bot:GetMaxMana()

end


function J.GetAllyList( bot, nRadius )

	if nRadius > 1600 then nRadius = 1600 end

	local nRealAllyList = {}
	local nCandidate = bot:GetNearbyHeroes( nRadius, false, BOT_MODE_NONE )
	if #nCandidate <= 1 then return nCandidate end

	for _, ally in pairs( nCandidate )
	do
		if ally ~= nil and ally:IsAlive()
			and not ally:IsIllusion()
		then
			table.insert( nRealAllyList, ally )
		end
	end

	return nRealAllyList

end


function J.GetAllyCount( bot, nRadius )

	local nRealAllyList = J.GetAllyList( bot, nRadius )

	return #nRealAllyList

end


function J.GetAroundEnemyHeroList( nRadius )

	if nRadius > 1600 then nRadius = 1600 end

	return GetBot():GetNearbyHeroes( nRadius, true, BOT_MODE_NONE )

end


function J.GetAroundCreepList( nRadius, bEnemy, bNeutral, bLaneCreep )

	local bot = GetBot()
	if nRadius > 1600 then nRadius = 1600 end
	local creepList = {}

	if bNeutral
	then
		creepList = bot:GetNearbyNeutralCreeps( nRadius )
	elseif bLaneCreep
	then
		creepList = bot:GetNearbyLaneCreeps( nRadius, bEnemy )
	else
		creepList = bot:GetNearbyCreeps( nRadius, bEnemy )
	end

	return creepList

end


function J.GetAroundBuildingList( nRadius, bEnemy, bTower, bShrine, bFiller, bBarrack, bAcient )

	local bot = GetBot()
	if nRadius > 1600 then nRadius = 1600 end
	local buildingList = {}

	-- GetNearbyBarracks( nRadius, bEnemies )
	-- GetNearbyTowers( nRadius, bEnemies )
	-- GetNearbyShrines( nRadius, bEnemies )
	-- GetNearbyFillers( nRadius, bEnemies )
	-- GetAncient( nTeam )

	return buildingList

end


function J.GetEnemyList( bot, nRadius )

	if nRadius > 1600 then nRadius = 1600 end
	local nRealEnemyList = {}
	local nCandidate = bot:GetNearbyHeroes( nRadius, true, BOT_MODE_NONE )
	if nCandidate[1] == nil then return nCandidate end

	for _, enemy in pairs( nCandidate )
	do
		if enemy ~= nil and enemy:IsAlive()
			and not J.IsSuspiciousIllusion( enemy )
		then
			table.insert( nRealEnemyList, enemy )
		end
	end

	return nRealEnemyList

end


function J.GetEnemyCount( bot, nRadius )

	local nRealEnemyList = J.GetEnemyList( bot, nRadius )

	return #nRealEnemyList

end


function J.ConsiderTarget()

	local bot = GetBot()

	if not J.IsRunning( bot )
		or bot:HasModifier( "modifier_item_hurricane_pike_range" )
	then return end

	local npcTarget = J.GetProperTarget( bot )
	if not J.IsValidHero( npcTarget ) then return end

	local nAttackRange = bot:GetAttackRange() + 69
	if nAttackRange > 1600 then nAttackRange = 1600 end
	if nAttackRange < 300 then nAttackRange = 350 end

	local nInAttackRangeWeakestEnemyHero = J.GetAttackableWeakestUnit( bot, nAttackRange, true, true )

	if J.IsValidHero( nInAttackRangeWeakestEnemyHero )
		and ( GetUnitToUnitDistance( npcTarget, bot ) > nAttackRange or J.HasForbiddenModifier( npcTarget ) )
	then
		bot:SetTarget( nInAttackRangeWeakestEnemyHero )
		return
	end

end


function J.IsHaveAegis( bot )

	return bot:FindItemSlot( "item_aegis" ) >= 0

end


function J.IsLocHaveTower( nRadius, bEnemy, nLoc )

	local nTeam = GetTeam()
	if bEnemy then nTeam = GetOpposingTeam() end

	if ( not bEnemy and J.GetLocationToLocationDistance( nLoc, J.GetTeamFountain() ) < 2500 )
		or ( bEnemy and J.GetLocationToLocationDistance( nLoc, J.GetEnemyFountain() ) < 2500 )
	then
		return true
	end

	for i = 0, 10
	do
		local tower = GetTower( nTeam, i )
		if tower ~= nil and GetUnitToLocationDistance( tower, nLoc ) <= nRadius
		then
			 return true
		end
	end

	return false

end


function J.GetNearbyLocationToTp( nLoc )

	local nTeam = GetTeam()
	local nFountain = J.GetTeamFountain()

	if J.GetLocationToLocationDistance( nLoc, nFountain ) <= 2500
	then
		return nLoc
	end

	local targetTower = nil
	local minDist = 99999
	for i=0, 10, 1 do
		local tower = GetTower( nTeam, i )
		if tower ~= nil
			and GetUnitToLocationDistance( tower, nLoc ) < minDist
		then
			 targetTower = tower
			 minDist = GetUnitToLocationDistance( tower, nLoc )
		end
	end

	local watchTowerList = J.Site.GetAllWatchTower()
	for _, watchTower in pairs( watchTowerList )
	do
		if watchTower ~= nil
			and watchTower:GetTeam() == nTeam
			and GetUnitToLocationDistance( watchTower, nLoc ) < minDist - 1300
			and ( not J.IsEnemyHeroAroundLocation( watchTower:GetLocation(), 600 )
					or J.IsAllyHeroAroundLocation( watchTower:GetLocation(), 600 ) )
		then
			 targetTower = watchTower
			 minDist = GetUnitToLocationDistance( watchTower, nLoc ) + 1300
		end
	end

	if targetTower ~= nil
	then
		return J.GetLocationTowardDistanceLocation( targetTower, nLoc, 575 )
	end

	return nFountain

end


function J.IsEnemyFacingUnit( bot, nRadius, nDegrees )

	local nLoc = bot:GetLocation()

	if nRadius > 1600 then nRadius = 1600 end
	local nEnemyHeroes = bot:GetNearbyHeroes( nRadius, true, BOT_MODE_NONE )
	for _, enemy in pairs( nEnemyHeroes )
	do
		if J.IsValid( enemy )
			and enemy:IsFacingLocation( nLoc, nDegrees )
		then
			return true
		end
	end

	return false

end


function J.IsAllyFacingUnit( bot, nRadius, nDegrees )

	local nLoc = bot:GetLocation()
	local numPlayer = GetTeamPlayers( GetTeam() )
	for i = 1, #numPlayer
	do
		local member = GetTeamMember( i )
		if member ~= nil
			and member ~= bot
			and GetUnitToUnitDistance( member, bot ) <= nRadius
			and member:IsFacingLocation( nLoc, nDegrees )
		then
			return true
		end
	end

	return false

end


function J.IsEnemyTargetUnit( nUnit, nRadius )

	if nRadius > 1600 then nRadius = 1600 end
	local nEnemyHeroes = GetBot():GetNearbyHeroes( nRadius, true, BOT_MODE_NONE )
	for _, enemy in pairs( nEnemyHeroes )
	do
		if J.IsValid( enemy )
			and J.GetProperTarget( enemy ) == nUnit
		then
			return true
		end
	end

	return false

end


function J.IsCastingUltimateAbility( bot )

	if bot:IsCastingAbility() or bot:IsUsingAbility()
	then
		local nAbility = bot:GetCurrentActiveAbility()
		if nAbility ~= nil
			and nAbility:IsUltimate()
		then
			return true
		end
	end

	return false

end


function J.IsInAllyArea( bot )

	local hAllyAcient = GetAncient( GetTeam() )
	local hEnemyAcient = GetAncient( GetOpposingTeam() )
	
	if GetUnitToUnitDistance( bot, hAllyAcient ) + 768 < GetUnitToUnitDistance( bot, hEnemyAcient )
	then
		return true
	end
	
	return false

end


function J.IsInEnemyArea( bot )

	local hAllyAcient = GetAncient( GetTeam() )
	local hEnemyAcient = GetAncient( GetOpposingTeam() )
	
	if GetUnitToUnitDistance( bot, hEnemyAcient ) + 1280 < GetUnitToUnitDistance( bot, hAllyAcient )
	then
		return true
	end
	
	return false

end


function J.IsAllyHeroAroundLocation( vLoc, nRadius )

	for i = 1, 5
	do
		local npcAlly = GetTeamMember( i )
		if npcAlly ~= nil
			and npcAlly:IsAlive()
			and GetUnitToLocationDistance( npcAlly, vLoc ) <= nRadius
		then
			return true
		end
	end

	return false

end


function J.IsEnemyHeroAroundLocation( vLoc, nRadius )

	for i, id in pairs( GetTeamPlayers( GetOpposingTeam() ) )
	do
		if IsHeroAlive( id ) then
			local info = GetHeroLastSeenInfo( id )
			if info ~= nil then
				local dInfo = info[1]
				if dInfo ~= nil
					and J.GetLocationToLocationDistance( vLoc, dInfo.location ) <= nRadius
					and dInfo.time_since_seen < 2.0
				then
					return true
				end
			end
		end
	end

	return false

end


function J.GetNumOfAliveHeroes( bEnemy )

	local count = 0
	local nTeam = GetTeam()
	if bEnemy then nTeam = GetOpposingTeam() end

	for i, id in pairs( GetTeamPlayers( nTeam ) )
	do
		if IsHeroAlive( id )
		then
			count = count + 1
		end
	end

	return count

end


function J.GetAverageLevel( bEnemy )

	local count = 0
	local sum = 0
	local nTeam = GetTeam()
	if bEnemy then nTeam = GetOpposingTeam() end

	for i, id in pairs( GetTeamPlayers( nTeam ) )
	do
		sum = sum + GetHeroLevel( id )
		count = count + 1
	end

	return sum / count

end


function J.GetNumOfTeamTotalKills( bEnemy )

	local count = 0
	local nTeam = GetOpposingTeam()
	if bEnemy then nTeam = GetTeam() end

	for i, id in pairs( GetTeamPlayers( nTeam ) )
	do
		count = count + GetHeroDeaths( id )
	end

	return count

end


function J.ConsiderForMkbDisassembleMask( bot )

	if bot.maskDismantleDone == nil then bot.maskDismantleDone = false end
	if bot.staffUnlockDone == nil then bot.staffUnlockDone = false end
	if bot.lifestealUnlockDone == nil then bot.lifestealUnlockDone = false end
	if bot.dismantleCheckTime == nil then bot.dismantleCheckTime = 600 end

	if bot.staffUnlockDone then return end

	if bot.dismantleCheckTime < DotaTime() + 1.0
	then
		bot.dismantleCheckTime = DotaTime()

		local mask	 = bot:FindItemSlot( "item_mask_of_madness" )
		local claymore = bot:FindItemSlot( "item_claymore" )
		local reaver	= bot:FindItemSlot( "item_reaver" )

		if not bot.maskDismantleDone
			and ( bot:GetItemInSlot( 6 ) == nil or bot:GetItemInSlot( 7 ) == nil or bot:GetItemInSlot( 8 ) == nil )
		then

			if mask >= 0 and mask <= 8
				and ( ( reaver >= 0 and reaver <= 8 ) or ( claymore >= 0 and claymore <= 8 ) )
				and ( bot:GetGold() >= 1400 or bot:GetStashValue() >= 1400 or bot:GetCourierValue() >= 1400 )
			then
				if bDebugMode then print( bot:GetUnitName().." mask Dismantle1" ) end
				bot.maskDismantleDone = true
				bot:ActionImmediate_DisassembleItem( bot:GetItemInSlot( mask ) )
				return
			end

			if mask >= 0 and mask <= 8
				and claymore >= 0 and reaver >= 0
			then
				if bDebugMode then print( bot:GetUnitName().." mask Dismantle2" ) end
				bot.maskDismantleDone = true
				bot:ActionImmediate_DisassembleItem( bot:GetItemInSlot( mask ) )
				return
			end
		end

		if not bot.maskDismantleDone then return end

		local lifesteal = bot:FindItemSlot( "item_lifesteal" )
		local staff = bot:FindItemSlot( "item_quarterstaff" )

		if lifesteal >= 0
			and not bot.lifestealUnlockDone
		then
			if bDebugMode then print( bot:GetUnitName().." lifestealUnlockDone" ) end
			bot.lifestealUnlockDone = true
			bot:ActionImmediate_SetItemCombineLock( bot:GetItemInSlot( lifesteal ), false )
			return
		end

		local satanic = bot:FindItemSlot( "item_satanic" )

		if satanic >= 0 and staff >= 0 and not bot.staffUnlockDone
		then
			if bDebugMode then print( bot:GetUnitName().." staffUnlockDone" ) end
			bot.staffUnlockDone = true
			bot:ActionImmediate_SetItemCombineLock( bot:GetItemInSlot( staff ), false )
			return
		end

	end
end


local LastActionTime = {}
function J.HasNotActionLast( nCD, nNumber )

	if LastActionTime[nNumber] == nil then LastActionTime[nNumber] = -90 end

	if DotaTime() > LastActionTime[nNumber] + nCD
	then
		LastActionTime[nNumber] = DotaTime()
		return true
	end

	return false

end


function J.GetCastDelay( bot, unit, nPointTime, nProjectSpeed )

	local nDist = GetUnitToUnitDistance( bot, unit )

	local nDistTime = 0
	if nProjectSpeed ~= 0 then nDistTime = nDist / nProjectSpeed end

	return nPointTime + nDistTime

end


-- A visible stationary teleport has a public deadline. This is an optimistic
-- arrival bound: walking to the real cast range + cast point + remaining flight.
-- Failing it proves the interrupt is too late; passing is not a path/turn guarantee.
function J.CanBreakTeleport(bot, unit, nPointTime, nProjectSpeed, nCastRange)
    if unit==nil or unit:IsNull() or not unit:CanBeSeen() then return false end
    if not unit:HasModifier("modifier_teleporting") then return true end
    local remaining=J.GetModifierTime(unit,"modifier_teleporting")
    if remaining<=0 then return false end
    local distance=GetUnitToUnitDistance(bot,unit)
    local range=math.max(0,nCastRange or distance)
    local walk=math.max(0,distance-range)
    local walkTime=0
    if walk>0 then
        local speed=bot:GetCurrentMovementSpeed()
        if bot:IsRooted() or speed<=0 then return false end
        walkTime=walk/speed
    end
    local flight=nProjectSpeed>0 and math.min(distance,range)/nProjectSpeed or 0
    return walkTime+nPointTime+flight<remaining
end


----------
---
---
---
local maxAddedRange = 200
local maxGetRange = 1600
function J.GetProperCastRange(bIgnore, hUnit, abilityCR)
	local attackRng = hUnit:GetAttackRange();
	if bIgnore then
		return abilityCR;
	elseif abilityCR <= attackRng then
		return attackRng + maxAddedRange;
	elseif abilityCR + maxAddedRange <= maxGetRange then
		return abilityCR + maxAddedRange;
	elseif abilityCR > maxGetRange then
		return maxGetRange;
	else
		return abilityCR;
	end
end



function J.GetNearbyHeroes(bot, nRadius, bEnemy, bBotMode)
    -- 参数处理：如果没有指定AI模式，默认设为BOT_MODE_NONE
    if not bBotMode then bBotMode = BOT_MODE_NONE end
    
    -- 调用原始方法获取附近英雄列表
    local nearby = bot:GetNearbyHeroes(nRadius, bEnemy, bBotMode)
    
    -- 如果原始方法返回nil（异常情况），直接返回
    if not nearby then
        return nearby
    end

    -- 初始化过滤后的英雄表
    local heroes = {}
    
    -- 遍历原始返回的英雄列表进行过滤
    for _, hero in pairs(nearby) do
        -- 有效性检查：必须是有效英雄单位
        if J.IsValidHero(hero) then
            -- 排除米波的克隆体
            if not J.IsMeepoClone(hero) then
                -- 排除弧影守卫的分身（如果当前bot不是分身）
                if not bot:HasModifier('modifier_arc_warden_tempest_double') then
                    -- 将有效英雄加入结果表
                    table.insert(heroes, hero)
                end
            end
        end
    end
    
    -- 返回过滤后的英雄列表
    return heroes

    -- 以下是注释掉的原始缓存逻辑（存在潜在问题）
    --[[
    -- 限制最大搜索半径（防止过大范围的性能问题）
    if nRadius > 1600 then nRadius = 1600 end

    -- 初始化缓存表（按敌我分类）
    bot.nearbyHeroes = bot.nearbyHeroes or { ally = {}, enemy = {} }
    local cacheNearbyTable = bEnemy and bot.nearbyHeroes.enemy or bot.nearbyHeroes.ally

    -- 获取当前时间
    local currentTime = DotaTime()

    -- 检查缓存是否需要更新
    if cacheNearbyTable[nRadius] == nil or
        currentTime - cacheNearbyTable[nRadius].time >= nearByHeroCacheDuration then
        -- 更新缓存
        cacheNearbyTable[nRadius] = {
            time = currentTime,
            heroes = bot:GetNearbyHeroes(nRadius, bEnemy, BOT_MODE_NONE)
        }
    end

    -- 返回缓存结果
    return cacheNearbyTable[nRadius].heroes
    ]]--
end



function J.IsNotSelf(bot, ally)
	if bot:GetUnitName() ~= ally:GetUnitName()
	then
		return true
	end

	return false
end


function J.IsMeepoClone(hero)
	if J.IsValidHero(hero)
	and hero:GetUnitName() == 'npc_dota_hero_meepo'
	then
		for i = 0, 5
		do
			local hItem = hero:GetItemInSlot(i)

			if hItem ~= nil
			and not (hItem:GetName() == 'item_boots'
					or hItem:GetName() == 'item_tranquil_boots'
					or hItem:GetName() == 'item_arcane_boots'
					or hItem:GetName() == 'item_power_treads'
					or hItem:GetName() == 'item_phase_boots'
					or hItem:GetName() == 'item_travel_boots'
					or hItem:GetName() == 'item_boots_of_bearing'
					or hItem:GetName() == 'item_guardian_greaves'
					or hItem:GetName() == 'item_travel_boots_2'
				)  
			then
				return false
			end
		end

		return true
    end
end





function J.IsLocationInChrono(loc)
	for _, enemyHero in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES))
	do
		if J.IsValidHero(enemyHero)
		and not J.IsSuspiciousIllusion(enemyHero)
		and GetUnitToLocationDistance(enemyHero, loc) < 300
		and enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
		then
			return true
		end
	end

	for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
	do
		if J.IsValidHero(allyHero)
		and not allyHero:IsIllusion()
		and GetUnitToLocationDistance(allyHero, loc) < 300
		and (allyHero:HasModifier('modifier_faceless_void_chronosphere_freeze'))
		then
			return true
		end
	end

	return false
end

function J.IsLocationInBlackHole(loc)
	for _, enemyHero in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES))
	do
		if J.IsValidHero(enemyHero)
		and not J.IsSuspiciousIllusion(enemyHero)
		and GetUnitToLocationDistance(enemyHero, loc) < 300
		and (enemyHero:HasModifier('modifier_enigma_black_hole_pull')
			or enemyHero:HasModifier('modifier_enigma_black_hole_pull_scepter'))
		then
			return true
		end
	end

	return false
end

function J.IsEnemyChronosphereInLocation(loc)
	local nRadius = 500

	for _, unit in pairs(GetUnitList(UNIT_LIST_ALLIES))
	do
		if J.IsValid(unit)
		and GetUnitToLocationDistance(unit, loc) <= nRadius
		and unit:HasModifier('modifier_faceless_void_chronosphere_freeze')
		then
			return true
		end
	end

	return false
end

function J.IsEnemyBlackHoleInLocation(loc)
	local nRadius = 500

	for _, unit in pairs(GetUnitList(UNIT_LIST_ALLIES))
	do
		if J.IsValid(unit)
		and GetUnitToLocationDistance(unit, loc) <= nRadius
		and (unit:HasModifier('modifier_enigma_black_hole_pull') or unit:HasModifier('modifier_enigma_black_hole_pull_scepter'))
		then
			return true
		end
	end

	return false
end



function J.IsLocationInArena(loc, radius)
	for _, enemyHero in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES))
	do
		if J.IsValidHero(enemyHero)
		and not J.IsSuspiciousIllusion(enemyHero)
		and GetUnitToLocationDistance(enemyHero, loc) < radius
		and (enemyHero:HasModifier('modifier_mars_arena_of_blood_leash')
			or enemyHero:HasModifier('modifier_mars_arena_of_blood_animation'))
		then
			return true
		end
	end

	for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
	do
		if J.IsValidHero(allyHero)
		and not allyHero:IsIllusion()
		and GetUnitToLocationDistance(allyHero, loc) < radius
		and (allyHero:HasModifier('modifier_mars_arena_of_blood_animation'))
		then
			return true
		end
	end

	return false
end

function J.GetMeepos()
	local Meepos = {}

	for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
	do
		if J.IsValidHero(allyHero)
		and allyHero:GetUnitName() == 'npc_dota_hero_meepo'
		and not J.IsSuspiciousIllusion(allyHero)
		then
			table.insert(Meepos, allyHero)
		end
	end

	return Meepos
end	












--------------
return J
