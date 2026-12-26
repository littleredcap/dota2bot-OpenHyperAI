----------------------------------------------------------------------------------------------------
--- The Creation Come From: BOT EXPERIMENT Credit:FURIOUSPUPPY
--- BOT EXPERIMENT Author: Arizona Fauzie 2018.11.21
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=837040016
--- Refactor: 决明子 Email: dota2jmz@163.com 微博@Dota2_决明子
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1573671599
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1627071163
----------------------------------------------------------------------------------------------------
local X = {}
local bDebugMode = ( 1 == 10 )
local bot = GetBot()


local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sOutfitType = J.Item.GetOutfitType( bot )

local tTalentTreeList = {
						['t25'] = {10, 0},
						['t20'] = {10, 0},
						['t15'] = {10, 0},
						['t10'] = {0, 10},
}

local tAllAbilityBuildList = {
						{2,3,1,1,1,6,1,3,3,3,6,2,2,2,6},
}

local nAbilityBuildList = J.Skill.GetRandomBuild( tAllAbilityBuildList )

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local tOutFitList = {}

tOutFitList['outfit_carry'] = {

	"item_bristleback_outfit",
	"item_soul_ring",
	"item_blade_mail",
	"item_armlet",
	"item_aghanims_shard",
	"item_heavens_halberd",
	"item_black_king_bar",
	"item_satanic",
	"item_travel_boots",
--	"item_heart",
	"item_abyssal_blade",
	"item_moon_shard",
	"item_travel_boots_2",
	"item_ultimate_scepter_2",

}

tOutFitList['outfit_mid'] = tOutFitList['outfit_carry']

tOutFitList['outfit_priest'] = tOutFitList['outfit_carry']

tOutFitList['outfit_mage'] = tOutFitList['outfit_carry']

tOutFitList['outfit_tank'] = {

	"item_dragon_knight_outfit",
	"item_crimson_guard",
	"item_armlet",
	"item_aghanims_shard",
	"item_heavens_halberd",
	"item_travel_boots",
	"item_assault",
	"item_heart",
	"item_moon_shard",
	"item_travel_boots_2",
	"item_ultimate_scepter_2",
	"item_black_king_bar",


}

X['sBuyList'] = tOutFitList[sOutfitType]

X['sSellList'] = {

	"item_power_treads",
	"item_quelling_blade",

	"item_heart",
	"item_magic_wand",
	
	"item_travel_boots",
	"item_magic_wand",

	'item_heart',
	'item_armlet',

	"item_assault",
	"item_ancient_janggo",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_tank' }, {"item_power_treads", 'item_quelling_blade'} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )


X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink( hMinionUnit )

	if Minion.IsValidUnit( hMinionUnit )
	then
		Minion.IllusionThink( hMinionUnit )
	end

end

--[[

npc_dota_hero_dragon_knight

"Ability1"		"dragon_knight_breathe_fire"
"Ability2"		"dragon_knight_dragon_tail"
"Ability3"		"dragon_knight_dragon_blood"
"Ability4"		"generic_hidden"
"Ability5"		"generic_hidden"
"Ability6"		"dragon_knight_elder_dragon_form"
"Ability10"		"special_bonus_mp_regen_3"
"Ability11"		"special_bonus_unique_dragon_knight_3"
"Ability12"		"special_bonus_attack_damage_30"
"Ability13"		"special_bonus_hp_350"
"Ability14"		"special_bonus_gold_income_30"
"Ability15"		"special_bonus_strength_25"
"Ability16"		"special_bonus_unique_dragon_knight"
"Ability17"		"special_bonus_unique_dragon_knight_2"

modifier_dragonknight_breathefire_reduction
modifier_dragon_knight_dragon_blood_aura
modifier_dragon_knight_dragon_blood
modifier_dragon_knight_dragon_form
modifier_dragon_knight_corrosive_breath
modifier_dragon_knight_corrosive_breath_dot
modifier_dragon_knight_splash_attack
modifier_dragon_knight_frost_breath
modifier_dragon_knight_frost_breath_slow

--]]


local abilityQ = bot:GetAbilityByName( sAbilityList[1] )
local abilityW = bot:GetAbilityByName( sAbilityList[2] )
local abilityAS = bot:GetAbilityByName( sAbilityList[4] )
local abilityR = bot:GetAbilityByName( sAbilityList[6] )


local castQDesire, castQLocation
local castWDesire, castWTarget
local castRDesire
local castASDesire, castASTarget

local nKeepMana, nMP, nHP, nLV, hEnemyHeroList


local tailApproach=240
local function tailRange()
    local base=abilityW:GetCastRange()
    return bot:GetAttackRange()>300 and 400 or base,base
end

local function traceTail(entry,event,target)
    if not entry or bot.xingyiLaneSafetyTrace~=true then return end
    local now=DotaTime()
    if now<0 or now>=600 then return end
    local last=bot.xyTailApproachTrace
    if last and last.event==event and last.entry==entry and now>=last.at and now-last.at<1 then return end
    bot.xyTailApproachTrace={event=event,entry=entry,at=now}
    local range,base=tailRange()
    print(string.format("[XY tail-approach] t=%.3f hero=%s mode=%s entry=%s event=%s target=%s distance=%.1f castRange=%.1f ordinaryLimit=%.1f",
        now,bot:GetUnitName(),tostring(bot:GetActiveMode()),entry,event,target:GetUnitName(),
        GetUnitToUnitDistance(bot,target),base,range+tailApproach))
end

-- A unit-target order outside cast range can keep chasing even after
-- the target has left the original approach. Commit one fixed point
-- instead. An actual cast always needs a fresh decision in reach.
local tailStep
local function laneTail()
    local at,lane=DotaTime(),bot:GetAssignedLane()
    return at>=0 and at<600 and (lane==LANE_TOP or lane==LANE_BOT)
end

local function withdrawing()
    local mode=bot:GetActiveMode()
    local leg=bot.publicLaneRetreat
    local sample=bot.publicLaneThreat
    local risk=sample and sample.at==DotaTime() and sample.risk
    return mode==BOT_MODE_RETREAT or mode==BOT_MODE_EVASIVE_MANEUVERS or J.IsRetreating(bot)
        or (leg and not leg.completed and DotaTime()<leg.deadline)
        or (risk and (risk.disengage or risk.laneExit or risk.unsafe or (risk.towerDamage or 0)>0))
end

local function takeTailStep(target,entry)
    if not laneTail() or (entry~="attack" and entry~="fight" and entry~="retreat") then return false end
    local range=tailRange()
    local distance=GetUnitToUnitDistance(bot,target)
    if distance<=range then tailStep=nil;return false end
    if J.CanKillTarget(target,math.max(abilityW:GetAbilityDamage(),abilityW:GetSpecialValueFloat("damage")),DAMAGE_TYPE_MAGICAL) then return false end
    local now=DotaTime()
    if entry=="retreat" or withdrawing() or J.IsAttacking(bot) or bot:IsRooted()
        or bot:WasRecentlyDamagedByTower(2) or distance>range+tailApproach then return true end
    if tailStep and now>=tailStep.last and now-tailStep.last<bot:GetSecondsPerAttack() then
        tailStep.last=now
        return true
    end
    local point=J.GetLocationTowardDistanceLocation(bot,target:GetLocation(),distance-range)
    if not IsLocationPassable(point) then return true end
    for _,tower in pairs(bot:GetNearbyTowers(1600,true)) do
        if J.IsValidBuilding(tower) and tower:GetTeam()==GetOpposingTeam()
            and tower:GetAttackTarget()==bot then return true end
    end
    bot:Action_MoveToLocation(point)
    tailStep={last=now}
    traceTail(entry,"step",target)
    return true
end

function X.SkillsComplement()


	if J.CanNotUseAbility( bot ) or bot:IsInvisible() then return end


	nKeepMana = 400
	nMP = bot:GetMana()/bot:GetMaxMana()
	nHP = bot:GetHealth()/bot:GetMaxHealth()
	nLV = bot:GetLevel()
	hEnemyHeroList = bot:GetNearbyHeroes( 1600, true, BOT_MODE_NONE )


	castRDesire = X.ConsiderR()
	if ( castRDesire > 0 )
	then

		J.SetQueuePtToINT( bot, false )

		bot:ActionQueue_UseAbility( abilityR )
		return

	end

	castQDesire, castQLocation = X.ConsiderQ()
	if ( castQDesire > 0 )
	then

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityQ, castQLocation )
		return
	end

	local defensiveTail, tailEntry
	castWDesire, castWTarget, defensiveTail, tailEntry = X.ConsiderW()
	if ( castWDesire > 0 )
	then

		-- The defensive cast already has mana. Do not pay life for Soul Ring.
		if defensiveTail and bot.xingyiLaneSafetyTrace == true then
            print(string.format("[XY defensive-tail] t=%.3f hp=%d mana=%.1f target=%s distance=%.1f",
                DotaTime(),bot:GetHealth(),bot:GetMana(),castWTarget:GetUnitName(),GetUnitToUnitDistance(bot,castWTarget)))
        end
        if takeTailStep(castWTarget,tailEntry) then return end
        J.SetQueuePtToINT( bot, not defensiveTail )

		bot:ActionQueue_UseAbilityOnEntity( abilityW, castWTarget )
		traceTail(tailEntry,"queued",castWTarget)
		return
	end
	
	castASDesire, castASTarget = X.ConsiderAS()
	if ( castASDesire > 0 )
	then
		
		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityAS, castASTarget )
		return

	end


end

function X.ConsiderQ()

	if ( not abilityQ:IsFullyCastable() ) then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nRadius = abilityQ:GetSpecialValueInt( 'end_radius' )
	local nCastRange = abilityQ:GetSpecialValueInt( 'range' )
	local nCastPoint = abilityQ:GetCastPoint()
	local nManaCost = abilityQ:GetManaCost()
	local nDamage = abilityQ:GetAbilityDamage()

	local tableNearbyEnemyHeroes = bot:GetNearbyHeroes( nCastRange + 150, true, BOT_MODE_NONE )
	local nEnemysHeroesInView = bot:GetNearbyHeroes( 1600, true, BOT_MODE_NONE )


	for _, npcEnemy in pairs( tableNearbyEnemyHeroes )
	do
		if J.CanCastOnNonMagicImmune( npcEnemy )
			and J.CanKillTarget( npcEnemy, nDamage, DAMAGE_TYPE_MAGICAL )
		then
			return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation()
		end
	end

	if J.IsFarming( bot ) and bot:GetMana() > 150
	then
		local npcTarget = J.GetProperTarget( bot )
		if J.IsValid( npcTarget )
			and npcTarget:GetTeam() == TEAM_NEUTRAL
			and npcTarget:GetMagicResist() < 0.4
		then
			local locationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
			if ( locationAoE.count >= 2 )
			then
				return BOT_ACTION_DESIRE_HIGH, locationAoE.targetloc
			end
		end
	end


	if J.IsRetreating( bot )
	then
		local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange - 100, nRadius, 0, 0 )
		if ( locationAoE.count >= 2 )
		then
			return BOT_ACTION_DESIRE_LOW, locationAoE.targetloc
		end
		if J.IsValidHero( tableNearbyEnemyHeroes[1] )
			and J.CanCastOnNonMagicImmune( tableNearbyEnemyHeroes[1] )
			and J.IsInRange( bot, tableNearbyEnemyHeroes[1], nCastRange - 100 )
		then
			return BOT_ACTION_DESIRE_HIGH, tableNearbyEnemyHeroes[1]:GetLocation()
		end
	end

	if ( bot:GetActiveMode() == BOT_MODE_ROSHAN )
	then
		local npcTarget = bot:GetAttackTarget()
		if ( J.IsRoshan( npcTarget ) and J.IsInRange( npcTarget, bot, nCastRange ) )
		then
			return BOT_ACTION_DESIRE_HIGH, npcTarget:GetLocation()
		end
	end

	if ( J.IsPushing( bot ) or J.IsDefending( bot ) or J.IsFarming( bot ) )
		and J.IsAllowedToSpam( bot, nManaCost * 0.3 )
		and bot:GetLevel() >= 6
		and #nEnemysHeroesInView == 0
	then
		local laneCreepList = bot:GetNearbyLaneCreeps( nCastRange + 200, true )
		local allyHeroes = bot:GetNearbyHeroes( 1000, true, BOT_MODE_NONE )
		if #laneCreepList >= 2
			and #allyHeroes <= 2
			and J.IsValid( laneCreepList[1] )
			and not laneCreepList[1]:HasModifier( "modifier_fountain_glyph" )
		then
			local locationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius, 0, nDamage )
			if ( locationAoE.count >= 2 and #laneCreepList >= 2  and bot:GetLevel() < 25 and #allyHeroes == 1 )
			then
				return BOT_ACTION_DESIRE_HIGH, locationAoE.targetloc
			end
			local locationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
			if ( locationAoE.count >= 4 and #laneCreepList >= 4 )
			then
				return BOT_ACTION_DESIRE_HIGH, locationAoE.targetloc
			end
		end
	end

	if J.IsInTeamFight( bot, 1200 )
	then
		local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius - 30, 0, 0 )
		if ( locationAoE.count >= 2 )
		then
			return BOT_ACTION_DESIRE_HIGH, locationAoE.targetloc
		end

		local npcMostDangerousEnemy = nil
		local nMostDangerousDamage = 0
		for _, npcEnemy in pairs( tableNearbyEnemyHeroes )
		do
			if J.IsValid( npcEnemy )
				and J.IsInRange( npcEnemy, bot, nCastRange )
				and J.CanCastOnNonMagicImmune( npcEnemy )
			then
				local npcEnemyDamage = npcEnemy:GetEstimatedDamageToTarget( false, bot, 3.0, DAMAGE_TYPE_PHYSICAL )
				if ( npcEnemyDamage > nMostDangerousDamage )
				then
					nMostDangerousDamage = npcEnemyDamage
					npcMostDangerousEnemy = npcEnemy
				end
			end
		end

		if ( npcMostDangerousEnemy ~= nil )
		then
			return BOT_ACTION_DESIRE_HIGH, npcMostDangerousEnemy:GetExtrapolatedLocation( nCastPoint )
		end
	end


	if J.IsGoingOnSomeone( bot )
	then
		local npcTarget = J.GetProperTarget( bot )
		if J.IsValidHero( npcTarget )
			and J.CanCastOnNonMagicImmune( npcTarget )
			and J.IsInRange( npcTarget, bot, nCastRange - 100 )
		then
			return BOT_ACTION_DESIRE_HIGH, npcTarget:GetExtrapolatedLocation( nCastPoint )
		end
	end

	if bot:GetLevel() < 18
	then
		local laneCreepList = bot:GetNearbyLaneCreeps( nCastRange + 200, true )
		local allyHeroes = bot:GetNearbyHeroes( 1000, true, BOT_MODE_NONE )
		if #laneCreepList >= 3
			and #allyHeroes < 3
			and J.IsValid( laneCreepList[1] )
			and not laneCreepList[1]:HasModifier( "modifier_fountain_glyph" )
		then
			local locationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius, 0, nDamage )
			if ( locationAoE.count >= 3 and #laneCreepList >= 3 )
			then
				return BOT_ACTION_DESIRE_HIGH, locationAoE.targetloc
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0

end

-- An uncommitted Tail order can walk into a tower before casting. Check
-- the first cast position against the same +32 margin as lane retreats.
-- Interrupts, finishes and a stationary defensive stun retain priority.
local function tailWouldDive(target,range)
    if not laneTail() then return false end
    local walk=GetUnitToUnitDistance(bot,target)-range
    if walk<=0 then return false end
    for _,tower in pairs(bot:GetNearbyTowers(1600,true)) do
        if J.IsValidBuilding(tower) and tower:GetTeam()==GetOpposingTeam()
            and GetUnitToUnitDistance(target,tower)<=tower:GetAttackRange() then
            local contact=J.GetLocationTowardDistanceLocation(bot,target:GetLocation(),walk)
            local distance=GetUnitToLocationDistance(tower,contact)
            local radius=tower:GetAttackRange()
            if distance<=radius+32 and distance<GetUnitToUnitDistance(bot,tower) then
                local damage=math.max(abilityW:GetAbilityDamage(),abilityW:GetSpecialValueFloat("damage"))
                if J.CanKillTarget(target,damage,DAMAGE_TYPE_MAGICAL) then return false end
                local duration=abilityW:GetSpecialValueFloat("stun_duration")
                for _,ally in pairs(J.GetAlliesNearLoc(target:GetLocation(),radius)) do
                    if ally~=bot and J.IsValidHero(ally) and not J.IsSuspiciousIllusion(ally)
                        and not ally:IsStunned() and not J.IsDisabled(ally) and not ally:IsDisarmed()
                        and not ally:IsChanneling() and ally:GetActiveMode()~=BOT_MODE_RETREAT
                        and GetUnitToUnitDistance(ally,target)<=ally:GetAttackRange()
                            +ally:GetCurrentMovementSpeed()*math.max(0,duration-ally:GetAttackPoint()) then return false end
                end
                for _,enemy in pairs(bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE)) do
                    if enemy~=target and J.IsValidHero(enemy) and enemy:GetTeam()==GetOpposingTeam()
                        and enemy:GetPlayerID()~=target:GetPlayerID() and not J.IsSuspiciousIllusion(enemy)
                        and GetUnitToLocationDistance(enemy,contact)<=radius then return true end
                end
            end
        end
    end
    return false
end

-- A nearby query can contain a unit beyond its requested radius.
-- Check the actual distance before ranking, clearing the current order
-- or walking back into danger. Interrupts use their own wider window.
local function ordinaryTailAllowed(target,range,entry)
    if not J.IsValidHero(target) or target:GetTeam()~=GetOpposingTeam()
        or not J.CanCastOnNonMagicImmune(target) or not J.CanCastOnTargetAdvanced(target)
        or J.IsDisabled(target) then return false end
    if not J.IsInRange(bot,target,range+tailApproach) then
        traceTail(entry,"blocked-range",target)
        return false
    end
    if laneTail() and not J.IsInRange(bot,target,range) and (entry=="retreat" or withdrawing()) then
        traceTail(entry,"blocked-withdrawal",target)
        return false
    end
    if tailWouldDive(target,range) then
        traceTail(entry,"blocked-tower",target)
        return false
    end
    return true
end

function X.ConsiderW()

	if ( not abilityW:IsFullyCastable() ) then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nCastRange = tailRange()
	local nManaCost = abilityW:GetManaCost()
	local nDamage = abilityW:GetAbilityDamage()
	local tableNearbyEnemyHeroes = bot:GetNearbyHeroes( nCastRange + tailApproach, true, BOT_MODE_NONE )

	for _, npcEnemy in pairs( tableNearbyEnemyHeroes )
	do
		if J.CanCastOnNonMagicImmune( npcEnemy )
			and J.CanCastOnTargetAdvanced( npcEnemy )
			and ( J.CanKillTarget( npcEnemy, nDamage, DAMAGE_TYPE_MAGICAL ) or npcEnemy:IsChanneling() )
		then
			return BOT_ACTION_DESIRE_HIGH, npcEnemy, false, npcEnemy:IsChanneling() and "interrupt" or "finish"
		end
	end


	local nEnemysHeroesInView = bot:GetNearbyHeroes( 800, true, BOT_MODE_NONE )
	if #nEnemysHeroesInView > 0 then
		for i=1, #nEnemysHeroesInView do
			if J.IsValid( nEnemysHeroesInView[i] )
				and J.CanCastOnNonMagicImmune( nEnemysHeroesInView[i] )
				and J.CanCastOnTargetAdvanced( nEnemysHeroesInView[i] )
				and nEnemysHeroesInView[i]:IsChanneling()
			then
				return BOT_ACTION_DESIRE_HIGH, nEnemysHeroesInView[i], false, "interrupt"
			end
		end
	end

	if J.IsInTeamFight( bot, 1200 )
	then
		local npcMostDangerousEnemy = nil
		local nMostDangerousDamage = 0

		for _, npcEnemy in pairs( tableNearbyEnemyHeroes )
		do
			if ordinaryTailAllowed(npcEnemy,nCastRange,"fight")
				and not npcEnemy:IsDisarmed()
			then
				local npcEnemyDamage = npcEnemy:GetEstimatedDamageToTarget( false, bot, 3.0, DAMAGE_TYPE_PHYSICAL )
				if ( npcEnemyDamage > nMostDangerousDamage )
				then
					nMostDangerousDamage = npcEnemyDamage
					npcMostDangerousEnemy = npcEnemy
				end
			end
		end

		if ( npcMostDangerousEnemy ~= nil )
		then
			return BOT_ACTION_DESIRE_HIGH, npcMostDangerousEnemy, false, "fight"
		end
	end


	if J.IsRetreating( bot )
	then
		for _, enemy in ipairs( tableNearbyEnemyHeroes ) do
			if ordinaryTailAllowed(enemy,nCastRange,"retreat") then
				return BOT_ACTION_DESIRE_HIGH, enemy, false, "retreat"
			end
		end
	end

	if ( bot:GetActiveMode() == BOT_MODE_ROSHAN )
	then
		local npcTarget = bot:GetAttackTarget()
		if ( J.IsRoshan( npcTarget )
			and J.IsInRange( npcTarget, bot, nCastRange + 150 )
			and not J.IsDisabled( npcTarget ) )
		then
			return BOT_ACTION_DESIRE_LOW, npcTarget
		end
	end

	if J.IsGoingOnSomeone( bot )
	then
		local npcTarget = J.GetProperTarget( bot )
		if ordinaryTailAllowed(npcTarget,nCastRange,"attack")
		then
			return BOT_ACTION_DESIRE_HIGH, npcTarget, false, "attack"
		end
	end

	-- Native lane movement can still be under pursuit. Spend Dragon Tail
	-- only on a current threat already in reach, never walk back to cast.
	if J.IsLaning( bot ) and DotaTime() >= 0 and DotaTime() < 600
		and ( bot:GetAssignedLane() == LANE_TOP or bot:GetAssignedLane() == LANE_BOT )
		and bot:GetCurrentActionType() == BOT_ACTION_TYPE_MOVE_TO
		and bot:GetMana() >= nManaCost and not bot:GetCurrentActiveAbility()
		and not bot:GetTarget() and not bot:GetAttackTarget() and not J.IsAttacking( bot )
		and bot:WasRecentlyDamagedByAnyHero( 2.0 )
	then
		local _, risk = J.ShouldDisengageLane( bot )
		if risk and bot:GetHealth() - risk.damage < bot:GetMaxHealth() * 0.30 then
			for enemy in pairs( risk.heroThreatSources ) do
				if J.IsValidHero( enemy ) and J.IsInRange( bot, enemy, abilityW:GetCastRange() )
					and bot:WasRecentlyDamagedByHero( enemy, 2.0 )
					and J.CanCastOnNonMagicImmune( enemy ) and J.CanCastOnTargetAdvanced( enemy )
					and not J.IsDisabled( enemy ) and not enemy:IsDisarmed()
					and not J.IsChasingTarget( bot, enemy )
				then
					local victim = enemy:GetAttackTarget()
					if victim == bot or ( not victim and J.IsChasingTarget( enemy, bot ) ) then
						return BOT_ACTION_DESIRE_HIGH, enemy, true
					end
				end
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0

end

function X.ConsiderR()


	if ( not abilityR:IsFullyCastable() or J.GetHP( bot ) < 0.25 ) then
		return BOT_ACTION_DESIRE_NONE
	end


	local nCastPoint = abilityR:GetCastPoint()
	local nManaCost = abilityR:GetManaCost()

	if ( J.IsPushing( bot ) or J.IsFarming( bot ) or J.IsDefending( bot ) )
	then
		local tableNearbyEnemyCreeps = bot:GetNearbyCreeps( 800, true )
		local tableNearbyTowers = bot:GetNearbyTowers( 800, true )
		if #tableNearbyEnemyCreeps >= 2 or #tableNearbyTowers >= 1
		then
			return BOT_ACTION_DESIRE_MODERATE
		end
	end

	if J.IsGoingOnSomeone( bot )
	then
		local npcTarget = J.GetProperTarget( bot )
		if J.IsValidHero( npcTarget )
			and J.IsInRange( npcTarget, bot, 800 )
		then
			return BOT_ACTION_DESIRE_MODERATE
		end
	end

	return BOT_ACTION_DESIRE_NONE

end


function X.ConsiderAS()

	if not abilityAS:IsTrained()
		or not abilityAS:IsFullyCastable() 
		or abilityAS:IsHidden()
	then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nRadius = 450
	local nCastRange = abilityAS:GetCastRange()
	local nCastPoint = abilityAS:GetCastPoint()
	local nManaCost = abilityAS:GetManaCost()

	if J.IsRetreating( bot )
	then
		local enemyHeroList = bot:GetNearbyHeroes( nRadius, true, BOT_MODE_NONE )
		local targetHero = enemyHeroList[1]
		if J.IsValidHero( targetHero )
			and J.CanCastOnNonMagicImmune( targetHero )
		then
			return BOT_ACTION_DESIRE_HIGH, bot:GetLocation()
		end		
	end
	

	if J.IsInTeamFight( bot, 1400 )
	then
		local nAoeLoc = J.GetAoeEnemyHeroLocation( bot, nCastRange, nRadius, 2 )
		if nAoeLoc ~= nil
		then
			return BOT_ACTION_DESIRE_HIGH, nAoeLoc
		end		
	end
	

	if J.IsGoingOnSomeone( bot )
	then
		local targetHero = J.GetProperTarget( bot )
		if J.IsValidHero( targetHero )
			and J.IsInRange( bot, targetHero, nCastRange )
			and J.CanCastOnNonMagicImmune( targetHero )
		then
			return BOT_ACTION_DESIRE_HIGH, targetHero:GetLocation()
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0

end


return X
-- dota2jmz@163.com QQ:2462331592..
