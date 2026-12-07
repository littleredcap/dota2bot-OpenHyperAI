----------------------------------------------------------------------------------------------------
--- The Creation Come From: BOT EXPERIMENT Credit:FURIOUSPUPPY
--- BOT EXPERIMENT Author: Arizona Fauzie 2018.11.21
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=837040016
--- Refactor: 决明子 Email: dota2jmz@163.com 微博@Dota2_决明子
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1573671599
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1627071163
----------------------------------------------------------------------------------------------------
local X = {}
local bDebugMode = ( 1 == 1 )
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sOutfitType = J.Item.GetOutfitType( bot )

local tTalentTreeList = {
						['t25'] = {10, 0},
						['t20'] = {0, 10},
						['t15'] = {0, 10},
						['t10'] = {0, 10},
}

local tAllAbilityBuildList = {
						{2,3,2,1,2,6,2,3,3,3,6,1,1,1,6},
}

local nAbilityBuildList = J.Skill.GetRandomBuild( tAllAbilityBuildList )

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local tOutFitList = {}

tOutFitList['outfit_carry'] = {

	"item_sven_outfit",
	"item_hand_of_midas",
	"item_echo_sabre",
	"item_blink",
	"item_black_king_bar",
	"item_satanic",
	"item_greater_crit",
	"item_abyssal_blade",

}

tOutFitList['outfit_mid'] = tOutFitList['outfit_carry']

tOutFitList['outfit_priest'] = tOutFitList['outfit_carry']

tOutFitList['outfit_mage'] = tOutFitList['outfit_carry']

tOutFitList['outfit_tank'] = tOutFitList['outfit_carry']

X['sBuyList'] = tOutFitList[sOutfitType]

X['sSellList'] = {

	"item_echo_sabre",
	"item_quelling_blade",

	"item_black_king_bar",
	"item_magic_wand",

	"item_greater_crit",
	"item_hand_of_midas",

	"item_abyssal_blade",
	"item_blink",

}


if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = true

function X.MinionThink( hMinionUnit )

	if Minion.IsValidUnit( hMinionUnit )
	then
		Minion.IllusionThink( hMinionUnit )
	end

end

--[[


--]]

local abilityQ = bot:GetAbilityByName( sAbilityList[1] )
local abilityW = bot:GetAbilityByName( sAbilityList[2] )
local abilityE = bot:GetAbilityByName( sAbilityList[3] )
local abilityR = bot:GetAbilityByName( sAbilityList[6] )
local talent2 = bot:GetAbilityByName( sTalentList[2] )
local talent6 = bot:GetAbilityByName( sTalentList[6] )

local castQDesire, castQTarget
local castWDesire, castWTarget
local castEDesire, castETarget
local castRDesire, castRTarget

local nKeepMana, nMP, nHP, nLV, hEnemyList, hAllyList, botTarget, sMotive
local aetherRange = 0


function X.SkillsComplement()

	if J.CanNotUseAbility( bot ) or bot:IsInvisible() then return end

	nKeepMana = 400
	aetherRange = 0
	nLV = bot:GetLevel()
	nMP = bot:GetMana() / bot:GetMaxMana()
	nHP = bot:GetHealth() / bot:GetMaxHealth()
	botTarget = J.GetProperTarget( bot )
	hEnemyList = bot:GetNearbyHeroes( 1600, true, BOT_MODE_NONE )
	hAllyList = J.GetAlliesNearLoc( bot:GetLocation(), 1600 )


	--计算天赋可能带来的通用变化
	local aether = J.IsItemAvailable( "item_aether_lens" )
	aetherRange = aether ~= nil and aether:GetSpecialValueInt( "cast_range_bonus" ) or 0
	if talent2:IsTrained() then aetherRange = aetherRange + talent2:GetSpecialValueInt( "value" ) end


	castQDesire, castQTarget, sMotive = X.ConsiderQ()
	if castQDesire > 0
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityQ, castQTarget )
		return
	end

	castWDesire, castWTarget, sMotive = X.ConsiderW()
	if castWDesire > 0
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityW, castWTarget )
		return
	end

	castEDesire, castETarget, sMotive = X.ConsiderE()
	if castEDesire > 0
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityE, castETarget )
		return
	end

	castRDesire, sMotive = X.ConsiderR()
	if castRDesire > 0
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbility( abilityR )
		return
	end

end


function X.ConsiderQ()


	if not abilityQ:IsFullyCastable() then return 0 end

	local nSkillLV = abilityQ:GetLevel()
	local nCastRange = abilityQ:GetCastRange()
	local nRadius = abilityQ:GetSpecialValueInt( 'radius' )
	local nCastPoint = abilityQ:GetCastPoint()
	local nManaCost = abilityQ:GetManaCost()
	local nDamage = abilityQ:GetSpecialValueInt( 'dam' )
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetAroundEnemyHeroList( nCastRange )
	local nInBonusEnemyList = J.GetAroundEnemyHeroList( nCastRange + nRadius / 2 )
	local hCastTarget = nil
	local sCastMotive = nil

--打断和击杀
for _, npcEnemy in pairs( nInBonusEnemyList )
do
	if J.IsValid( npcEnemy )
		and J.CanCastOnNonMagicImmune( npcEnemy )
	then
		if npcEnemy:IsChanneling()
		then
			hCastTarget = npcEnemy
			sCastMotive = 'Q-打断'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end

		if J.IsInRange( bot, npcEnemy, nCastRange + nRadius / 2 )
			and J.WillMagicKillTarget( bot, npcEnemy, nDamage, nCastPoint )
		then
			hCastTarget = npcEnemy
			sCastMotive = 'Q-击杀'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end

	end
end


--团战中对血量最低的敌人使用
if J.IsInTeamFight( bot, 1200 )
then
	local npcWeakestEnemy = nil
	local npcWeakestEnemyHealth = 10000

	for _, npcEnemy in pairs( nInRangeEnemyList )
	do
		if J.IsValid( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and not J.IsDisabled( npcEnemy )
		then
			local npcEnemyHealth = npcEnemy:GetHealth()
			if ( npcEnemyHealth < npcWeakestEnemyHealth )
			then
				npcWeakestEnemyHealth = npcEnemyHealth
				npcWeakestEnemy = npcEnemy
			end
		end
	end

	if npcWeakestEnemy ~= nil
	then
		hCastTarget = npcWeakestEnemy
		sCastMotive = 'Q-团战'..J.Chat.GetNormName( hCastTarget )
		return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
	end
end


--受到伤害时保护自己
if bot:WasRecentlyDamagedByAnyHero( 3.0 ) and nLV >= 10
	and bot:GetActiveMode() ~= BOT_MODE_RETREAT
	and #nInRangeEnemyList >= 1
then
	for _, npcEnemy in pairs( nInRangeEnemyList )
	do
		if J.IsValid( npcEnemy )
			 and J.CanCastOnNonMagicImmune( npcEnemy )
			 and not J.IsDisabled( npcEnemy )
			 and not npcEnemy:IsDisarmed()
			 and bot:IsFacingLocation( npcEnemy:GetLocation(), 45 )
		then
			hCastTarget = npcEnemy
			sCastMotive = 'Q-自保'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end
end


--对线期间对线上小兵使用
if bot:GetActiveMode() == BOT_MODE_LANING or ( nLV <= 7 and #hAllyList <= 2 )
then
	local laneCreepList = bot:GetNearbyLaneCreeps( nCastRange + 200, true )
	local keyWord = "ranged"
	for _, creep in pairs( laneCreepList )
	do
		if J.IsValid( creep )
			and not creep:HasModifier( "modifier_fountain_glyph" )
			and J.IsKeyWordUnit( keyWord, creep )
			and J.WillKillTarget( creep, nDamage, nDamageType, nCastPoint )
			and GetUnitToUnitDistance( creep, bot ) > 280
		then
			hCastTarget = creep
			sCastMotive = 'Q-补远'
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end

	if nSkillLV >= 2
		and ( bot:GetMana() > nKeepMana or nMP > 0.9 )
	then
		local keyWord = "melee"
		for _, creep in pairs( laneCreepList )
		do
			if J.IsValid( creep )
				and not creep:HasModifier( "modifier_fountain_glyph" )
				and J.IsKeyWordUnit( keyWord, creep )
				and J.WillKillTarget( creep, nDamage, nDamageType, nCastPoint )
				and GetUnitToUnitDistance( creep, bot ) > 350
			then
				hCastTarget = creep
				sCastMotive = 'Q-补近'
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		end
	end
end


--打架时先手
if J.IsGoingOnSomeone( bot )
then
	if J.IsValidHero( botTarget )
		and J.CanCastOnNonMagicImmune( botTarget )
		and J.IsInRange( botTarget, bot, nCastRange +50 )
		and not J.IsDisabled( botTarget )
		and not botTarget:IsDisarmed()
	then
		if nSkillLV >= 2 or nMP > 0.68 or J.GetHP( botTarget ) < 0.38
		then
			hCastTarget = botTarget
			sCastMotive = 'Q-先手'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end
end


--撤退时保护自己
if J.IsRetreating( bot )
then
	for _, npcEnemy in pairs( nInRangeEnemyList )
	do
		if J.IsValid( npcEnemy )
			and bot:WasRecentlyDamagedByHero( npcEnemy, 5.0 )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and not J.IsDisabled( npcEnemy )
			and not npcEnemy:IsDisarmed()
			and ( #nInBonusEnemyList <= 2 or bot:IsFacingLocation( npcEnemy:GetLocation(), 30 ) )
		then
			hCastTarget = npcEnemy
			sCastMotive = 'Q-撤退'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end
end


--发育时对野怪输出
if J.IsFarming( bot )
	and nSkillLV >= 3
	and J.IsAllowedToSpam( bot, nManaCost * 0.25 )
then
	local neutralCreepList = bot:GetNearbyNeutralCreeps( nCastRange + 100 )

	local targetCreep = J.GetMostHpUnit( neutralCreepList )

	if J.IsValid( targetCreep )
		and not J.IsRoshan( targetCreep )
		and ( #neutralCreepList >= 2 or GetUnitToUnitDistance( targetCreep, bot ) <= 400 )
		and bot:IsFacingLocation( targetCreep:GetLocation(), 40 )
		and ( targetCreep:GetMagicResist() < 0.3 or nMP > 0.9 )
		and not J.CanKillTarget( targetCreep, bot:GetAttackDamage() * 1.88, DAMAGE_TYPE_PHYSICAL )
		and not J.CanKillTarget( targetCreep, nDamage - 10, nDamageType )
	then
		hCastTarget = targetCreep
		sCastMotive = 'Q-打野'
		return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
	end
end


--推进时对小兵用
if ( J.IsPushing( bot ) or J.IsDefending( bot ) or J.IsFarming( bot ) )
	and J.IsAllowedToSpam( bot, nManaCost * 0.32 )
	and ( bot:GetAttackDamage() < 200 or nMP > 0.8 )
	and nSkillLV >= 2 and DotaTime() > 6 * 60
	and #hAllyList <= 2 and #hEnemyList == 0
then
	local laneCreepList = bot:GetNearbyLaneCreeps( nCastRange + 50, true )
	local keyWord = "ranged"
	for _, creep in pairs( laneCreepList )
	do
		if J.IsValid( creep )
			and ( J.IsKeyWordUnit( keyWord, creep ) or nMP > 0.6 )
			and not creep:HasModifier( "modifier_fountain_glyph" )
			and J.WillKillTarget( creep, nDamage, nDamageType, nCastPoint )
			and not J.CanKillTarget( creep, bot:GetAttackDamage() * 1.38, DAMAGE_TYPE_PHYSICAL )
		then
			hCastTarget = creep
			sCastMotive = 'Q-带线'
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end
end


--打肉的时候输出
if bot:GetActiveMode() == BOT_MODE_ROSHAN
	and bot:GetMana() >= 400
then
	if J.IsRoshan( botTarget )
		and not J.IsDisabled( botTarget )
		and not botTarget:IsDisarmed()
		and J.IsInRange( botTarget, bot, nCastRange )
	then
		hCastTarget = botTarget
		sCastMotive = 'Q-肉山'
		return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
	end
end


--通用消耗敌人或受到伤害时保护自己
if ( #hEnemyList > 0 or bot:WasRecentlyDamagedByAnyHero( 3.0 ) )
	and ( bot:GetActiveMode() ~= BOT_MODE_RETREAT or #hAllyList >= 2 )
	and #nInRangeEnemyList >= 1
	and nLV >= 15
then
	for _, npcEnemy in pairs( nInRangeEnemyList )
	do
		if  J.IsValid( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and not J.IsDisabled( npcEnemy )
		then
			hCastTarget = npcEnemy
			sCastMotive = 'Q-通用'
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end
end

	return BOT_ACTION_DESIRE_NONE


end

function X.ConsiderW()


	if not abilityW:IsFullyCastable() then return 0 end

	local nSkillLV = abilityW:GetLevel()
	local nCastRange = abilityW:GetCastRange()
	local nRadius = 600
	local nCastPoint = abilityW:GetCastPoint()
	local nManaCost = abilityW:GetManaCost()
	local nDamage = abilityW:GetSpecialValueInt( 'dam' )
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetAroundEnemyHeroList( nCastRange )
	local nInBonusEnemyList = J.GetAroundEnemyHeroList( nCastRange + 200 )
	local hCastTarget = nil
	local sCastMotive = nil



	return BOT_ACTION_DESIRE_NONE


end

function X.ConsiderE()


	if not abilityE:IsFullyCastable() then return 0 end

	local nSkillLV = abilityE:GetLevel()
	local nCastRange = abilityE:GetCastRange()
	local nRadius = 600
	local nCastPoint = abilityE:GetCastPoint()
	local nManaCost = abilityE:GetManaCost()
	local nDamage = abilityE:GetSpecialValueInt( 'dam' )
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetAroundEnemyHeroList( nCastRange )
	local nInBonusEnemyList = J.GetAroundEnemyHeroList( nCastRange + 200 )
	local hCastTarget = nil
	local sCastMotive = nil



	return BOT_ACTION_DESIRE_NONE


end

function X.ConsiderR()


	if not abilityR:IsFullyCastable() then return 0 end

	local nSkillLV = abilityR:GetLevel()
	local nCastRange = abilityR:GetCastRange()
	local nRadius = 600
	local nCastPoint = abilityR:GetCastPoint()
	local nManaCost = abilityR:GetManaCost()
	local nDamage = abilityR:GetSpecialValueInt( 'dam' )
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetAroundEnemyHeroList( nCastRange )
	local nInBonusEnemyList = J.GetAroundEnemyHeroList( nCastRange + 200 )
	local hCastTarget = nil
	local sCastMotive = nil



	return BOT_ACTION_DESIRE_NONE


end


return X
