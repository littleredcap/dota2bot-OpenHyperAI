----------------------------------------------------------------------------------------------------
--- The Creation Come From: BOT EXPERIMENT Credit:FURIOUSPUPPY
--- BOT EXPERIMENT Author: Arizona Fauzie 2018.11.21
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=837040016
--- Refactor: 决明子 Email: dota2jmz@163.com 微博@Dota2_决明子
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1573671599
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1627071163
--------------------------------------------------------------------------------------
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
                        ['t15'] = {0, 10},
                        ['t10'] = {10, 0},
}

local tAllAbilityBuildList = {
    {1,3,2,3,1,6,3,3,1,1,6,1,2,2,6},
}

local nAbilityBuildList = J.Skill.GetRandomBuild( tAllAbilityBuildList )

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local tOutFitList = {}


tOutFitList['outfit_carry'] = {

	"item_spectre_outfit",
	"item_manta",
	"item_basher",
	"item_butterfly",
	"item_heart",
	"item_abyssal_blade",
	"item_aghanims_shard",
    "item_moon_shard",
	"item_black_king_bar",
	--"item_monkey_king_bar",
	"item_travel_boots",
--	"item_satanic",
	"item_travel_boots_2",
    "item_ultimate_scepter_2",

}

tOutFitList['outfit_mid'] = tOutFitList['outfit_carry']

tOutFitList['outfit_priest'] = tOutFitList['outfit_carry']

tOutFitList['outfit_mage'] = tOutFitList['outfit_carry']

tOutFitList['outfit_tank'] = tOutFitList['outfit_carry']

X['sBuyList'] = tOutFitList[sOutfitType]
X['sSellList'] = {

    "item_butterfly",
    "item_quelling_blade",

	"item_butterfly",
	"item_bracer",

    "item_butterfly",
    "item_wraith_band",

    "item_manta",
	"item_magic_wand",

	"item_travel_boots",
	"item_magic_wand",

    "item_travel_boots_2",
    "item_power_treads",

}
if J.Role.IsPvNMode() or J.Role.IsAllShadow() then
   X['sBuyList'], X['sSellList'] = { 'PvN_melee_carry' }, {"item_power_treads", 'item_quelling_blade'} 
    print("这里")
end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

print( X['sBuyList'])
for index, value in ipairs(X['sBuyList']) do
    print(index, value) 
    
end


X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink( hMinionUnit )

    Minion.MinionThink(hMinionUnit)

end


--[[

npc_dota_hero_spectre

"Ability1"		"spectre_spectral_dagger"
"Ability2"		"spectre_desolate"
"Ability3"		"spectre_dispersion"
"Ability4"		"spectre_reality"
"Ability5"		"spectre_haunt"
"Ability6"		"spectre_haunt_single"
"Ability7"		"spectre_spectral"
"Ability10"		"special_bonus_unique_spectre"
"Ability11"		"special_bonus_hp_regen_5"
"Ability12"		"special_bonus_unique_spectre_2"
"Ability13"		"special_bonus_unique_spectre_6"
"Ability14"		"special_bonus_hp_350"
"Ability15"		"special_bonus_unique_spectre_3"
"Ability16"		"special_bonus_unique_spectre_4"
"Ability17"		"special_bonus_unique_spectre_5"

modifier_spectre_arcana
modifier_spectre_desolate
modifier_spectre_spectral_dagger_path
modifier_spectre_spectral_dagger
modifier_spectre_spectral_dagger_in_path
modifier_spectre_spectral_dagger_path_phased
modifier_spectre_spectral_dagger_path_activity_* modifier
modifier_spectre_desolate_blind
modifier_spectre_dispersion
modifier_spectre_dispersion_memory
modifier_spectre_dispersion_boost
modifier_spectre_haunt
modifier_spectre_spectral_dagger_illusions
modifier_spectre_arcana_kill_effect


--]]


local abilityQ = bot:GetAbilityByName( sAbilityList[1] ) --spectre_spectral_dagger 幽鬼之刃
local abilityW = bot:GetAbilityByName( sAbilityList[2] ) --spectre_desolate 荒芜
local abilityE = bot:GetAbilityByName( sAbilityList[3] ) --spectre_dispersion 折射
local abilityR = bot:GetAbilityByName( sAbilityList[6] ) --spectre_haunt_single 如影随形
local abilityF = bot:GetAbilityByName( sAbilityList[5] ) --spectre_haunt 鬼影重重
local abilityD = bot:GetAbilityByName( sAbilityList[4] ) --spectre_reality   空降

local talent2 = bot:GetAbilityByName( sTalentList[2] )
local talent6 = bot:GetAbilityByName( sTalentList[6] )

local castQDesire, castQTarget , castQType
local castWDesire, castWTarget
local castEDesire
local castRDesire, castRTarget
local castDDesire, castDLocation
local castFDesire, castFLocation

local nKeepMana, nMP, nHP, nLV, hEnemyList, hAllyList, botTarget, sMotive
local aetherRange = 0

local ShadowStepCastTime = -1
local ShadowStepDuration = 0
local ShadowStepEnemyTarget = nil
local LocationAoE
local HauntCastTime = -1
local HauntDuration = 0

function X.SkillsComplement()


    nKeepMana = 0;--400
	aetherRange = 0
	nLV = bot:GetLevel()
	nMP = bot:GetMana()/bot:GetMaxMana()
	nHP = bot:GetHealth()/bot:GetMaxHealth()
	botTarget = J.GetProperTarget( bot )
	hEnemyList = bot:GetNearbyHeroes( 1600, true, BOT_MODE_NONE )
	hAllyList = J.GetAlliesNearLoc( bot:GetLocation(), 1600 )


	if J.CanNotUseAbility( bot ) or bot:IsInvisible() then return end

    castDDesire, castDLocation = X.ConsiderD()
    if castDDesire > 0
    then
        bot:Action_UseAbilityOnLocation(abilityD, castDLocation)
        return
    end

    castRDesire, castRTarget = X.ConsiderR()
    if castRDesire > 0
    then
        bot:Action_UseAbilityOnEntity(abilityR, castRTarget)
        ShadowStepCastTime = DotaTime()
        return
    end

    castFDesire = X.ConsiderF()
    if castFDesire > 0
    then
        bot:Action_UseAbility(abilityF)
        HauntCastTime = DotaTime()
        return
    end

    castQDesire, castQTarget, castQType = X.ConsiderQ()
    if castQDesire > 0
    then
        if castQType == 'unit'
        then
            bot:Action_UseAbilityOnEntity(abilityQ, castQTarget)
        else
            bot:Action_UseAbilityOnLocation(abilityQ, castQTarget)
        end

        return
    end

    castEDesire = X.ConsiderE()
    if castEDesire > 0
    then
        bot:Action_UseAbility(abilityE)
        return
    end

end

function X.ConsiderQ()

    local nCastRange = J.GetProperCastRange(false, bot, abilityQ:GetCastRange())
    local nCastPoint = abilityQ:GetCastPoint()
    local nRadius = abilityQ:GetSpecialValueInt('path_radius')
    local nDamage = abilityQ:GetSpecialValueInt('damage')
    local nSpeed = abilityQ:GetSpecialValueInt('speed')
    --local botTarget = J.GetProperTarget(bot)
	local hEffectTarget = nil
	local sCastMotive = nil
    local sCastType = 'ground'

 

        --优先解决卡住问题 --沿用跳刀机制
        if J.IsStuck( bot ) then
            hEffectTarget = J.GetLocationTowardDistanceLocation( bot, GetAncient( GetTeam() ):GetLocation(), 1100 )
	
            return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType
        end

        local nEnemyHeroList = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
        -- 获取施法范围内敌方英雄列表

        for _, npcEnemy in pairs(nEnemyHeroList) do
            if J.IsValidHero(npcEnemy) 
            and J.CanCastOnNonMagicImmune(npcEnemy) 
            -- 检查目标有效性（非魔免）
            and J.CanKillTarget(npcEnemy, nDamage, DAMAGE_TYPE_PURE)
            -- 检查是否能纯伤害击杀
            and not J.IsSuspiciousIllusion(npcEnemy)
            -- 排除可疑幻象
            and not npcEnemy:HasModifier('modifier_abaddon_borrowed_time')
            and not npcEnemy:HasModifier('modifier_dazzle_shallow_grave')
            and not npcEnemy:HasModifier('modifier_necrolyte_reapers_scythe')
            and not npcEnemy:HasModifier('modifier_oracle_false_promise_timer')
            and not npcEnemy:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                -- 排除各种无敌/免疫状态
                if J.CanKillTarget(npcEnemy, nDamage, DAMAGE_TYPE_MAGICAL) then
                    -- 若魔法伤害可击杀（考虑魔抗）
                    local loc = (GetUnitToUnitDistance(bot, npcEnemy) / nSpeed) + nCastPoint
                    -- 计算预判位置：敌我距离/技能速度 + 施法前摇时间
                    if J.IsInRange(bot, npcEnemy, nCastRange / 2 - 150) then
                        -- 若目标在近战范围内
                        loc = npcEnemy:GetLocation()
                        -- 直接瞄准当前位置
                    end
                    return BOT_ACTION_DESIRE_HIGH, loc, 'loc'
                    -- 返回高欲望动作：攻击计算后的位置
                end
     
                if J.CanKillTarget(npcEnemy, nDamage, DAMAGE_TYPE_PURE) then
                    -- 若纯伤害可击杀（无视魔抗）
                    return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'unit'
                    -- 直接瞄准英雄单位
                end
            end
        end

        if J.IsInTeamFight(bot, 1600) then
            -- 检查X码内是否有团队战斗
               LocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
            -- 寻找最优AOE施法位置（考虑敌方单位密度）
                if  LocationAoE.count >= 2 then
                    -- 若能命中至少2个敌人
                    return BOT_ACTION_DESIRE_HIGH,  LocationAoE.targetloc, 'loc'
                    -- 返回高欲望AOE施法动作
            end
        end

        if J.IsGoingOnSomeone(bot) then
            -- 检查AI是否在追击目标
            if J.IsValid(botTarget) 
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(bot, botTarget, nCastRange)
            and not J.IsSuspiciousIllusion(botTarget)
            and not J.IsDisabled(botTarget)
            -- 检查目标有效性（非残疾状态）
            and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
            and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            and not botTarget:HasModifier('modifier_oracle_false_promise_timer')
            and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1400, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 1400, false, BOT_MODE_NONE)
                -- 获取目标附近的友军和敌军数量
     
                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil 
                and #nInRangeAlly >= #nTargetInRangeAlly then
                    -- 若友军数量 >= 敌军数量（目标被集火）
                    return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
                    -- 优先攻击该目标
                end
            end
        end
        if J.IsRetreating(bot) then
            -- 检查AI是否在撤退
            local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)
            -- 获取附近的友军和敌军数量
     
            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil 
            and J.IsValidHero(nInRangeEnemy[1])
            and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
            and not J.IsDisabled(nInRangeEnemy[1]) then
                -- 检查最近敌方英雄有效性
                local nTargetInRangeAlly = J.GetNearbyHeroes(nInRangeEnemy[1], 1200, false, BOT_MODE_NONE)
                -- 获取该敌方英雄附近的友军数量
     
                if nTargetInRangeAlly ~= nil 
                and ((#nTargetInRangeAlly > #nInRangeAlly) 
                    or (bot:WasRecentlyDamagedByAnyHero(1.5))) then
                    -- 若敌方增援更多 或 AI最近被攻击
                    return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1], 'unit'
                    -- 攻击最近敌方英雄以干扰
                end
            end
            for _, enemyHero in pairs(nEnemyHeroList) do
                if J.IsValidHero(enemyHero) 
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.IsInRange(bot, enemyHero, nCastRange)
                and J.IsChasingTarget(enemyHero, bot)
                -- 检查敌方是否在追击AI
                and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL) then
                    local loc = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint
                    if J.IsInRange(bot, enemyHero, nCastRange / 2 - 150) then
                        loc = enemyHero:GetLocation()
                    end
                    return BOT_ACTION_DESIRE_HIGH, loc, 'loc'
                end
            end
        end

        if (J.IsPushing(bot) or J.IsDefending(bot)) then
            -- 检查AI是否在推线或防守
            local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)
            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, true)
            -- 寻找能命中多个小兵的位置
     
            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4 
            and nLocationAoE.count >= 4 then
                -- 若能命中至少4个小兵
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'loc'
            end
     
            nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
            -- 重新寻找更宽泛的AOE位置（可能包括英雄）
            if nLocationAoE.count >= 1 then
                -- 若能命中至少1个单位
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'loc'
            end
        end
     
        if J.IsFarming(bot) then
            -- 检查AI是否在打野
            local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)
     
            if J.IsAttacking(bot) 
            and J.GetMP(bot) > 0.45 then
                -- 若正在攻击且魔法值充足
                local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nRadius)
                -- 获取附近野怪
                if nNeutralCreeps ~= nil 
                and ((#nNeutralCreeps >= 3 and nLocationAoE.count >= 3) 
                    or (#nNeutralCreeps >= 2 and nNeutralCreeps[1]:IsAncientCreep() and nLocationAoE.count >= 2)) then
                    -- 若能命中多个野怪（优先大野怪）
                    return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'loc'
                end
     
                local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, true)
                -- 获取附近敌方小兵
                if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3 
                and nLocationAoE.count >= 3 then
                    -- 若能命中多个小兵
                    return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'loc'
                end
            end
        end
        if J.IsLaning(bot) then
            -- 检查AI是否在线上
            local canKill = 0
            local creepList = {}
            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
            -- 获取线上敌方小兵
            for _, creep in pairs(nEnemyLaneCreeps) do
                if J.IsValid(creep) 
                and creep:GetHealth() <= nDamage then
                    -- 统计可被一击必杀的小兵
                    canKill = canKill + 1
                    table.insert(creepList, creep)
                end
            end
     
            if canKill >= 2 
            and J.GetMP(bot) > 0.25 
            and nInRangeEnemy ~= nil and #nInRangeEnemy >= 1 then
                -- 若能击杀至少2个小兵，魔法值充足，且有敌方英雄在附近
                return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(creepList)
                -- 返回攻击小兵聚集中心的动作
            end
        end
     
        if J.IsDoingRoshan(bot) then
            -- 检查AI是否在打肉山
            if J.IsRoshan(botTarget) 
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(bot, botTarget, 500)
            and J.IsAttacking(bot) then
                -- 若目标为肉山且在500码内
                return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), 'loc'
            end
        end

    return BOT_ACTION_DESIRE_NONE , 0 ,0

end;            

function X.ConsiderE()
    -- 定义函数，用于AI考虑是否使用折射技能

    if abilityE:IsPassive() 
    or abilityE:IsHidden() 
    or not abilityE:IsFullyCastable() 
    then
        -- 检查技能是否为被动/隐藏状态 或 不可释放（魔法/冷却不足）
        return BOT_ACTION_DESIRE_NONE
        -- 若满足任一条件，返回无欲望执行动作
    end
    local nCastRange = 800
    -- 获取AI当前合适的攻击目标

    if J.IsGoingOnSomeone(bot) then
        -- 检查AI是否在追击目标
        if J.IsValid(botTarget) then
            -- 检查目标有效性
            local nInRangeAlly = J.GetNearbyHeroes(botTarget, 800, true, BOT_MODE_NONE)
            -- 获取目标周围800码内的友军数量
            local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 800, false, BOT_MODE_NONE)
            -- 获取目标周围800码内的敌军数量

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil 
            and #nInRangeAlly >= #nTargetInRangeAlly then
                -- 若友军数量 >= 敌军数量（目标被集火）
                return BOT_ACTION_DESIRE_HIGH
                -- 返回高欲望动作：开启技能
            end
        end
    end

    if J.IsRetreating(bot) 
    and bot:WasRecentlyDamagedByAnyHero(2) then
        -- 检查AI是否在撤退 且 最近2秒内被英雄攻击
        return BOT_ACTION_DESIRE_HIGH
        -- 返回高欲望动作：开启分散技能（反击/干扰）
    end

    if J.IsDoingRoshan(bot) then
        -- 检查AI是否在攻击肉山
        if J.IsRoshan(botTarget) 
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot) then
            -- 若目标为肉山、非魔免、在500码内且正在攻击
            return BOT_ACTION_DESIRE_HIGH
            -- 返回高欲望动作：开启技能
        end
    end



	local nInRangeEnmyList = bot:GetNearbyHeroes( nCastRange, true, BOT_MODE_NONE )
	if J.IsNotAttackProjectileIncoming( bot, 366 )
		and #nInRangeEnmyList >= 1
	then
		return BOT_ACTION_DESIRE_HIGH
	end

	for _, npcEnemy in pairs( nInRangeEnmyList )
	do
            --快死了要开技能
        if bot:WasRecentlyDamagedByHero( npcEnemy, 3.0 ) 
        and J.GetHP( bot ) < 0.20 
        and npcEnemy:GetAttackTarget() == bot then
            return BOT_ACTION_DESIRE_HIGH
        end

		if J.IsValidHero( npcEnemy )
			--and J.CanCastOnNonMagicImmune( npcEnemy )
			and npcEnemy:GetAttackTarget() == bot
			and ( bot:WasRecentlyDamagedByHero( npcEnemy, 5.0 )
				 or J.IsAttackProjectileIncoming( bot, 1000 ) )
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

    return BOT_ACTION_DESIRE_NONE
    -- 默认返回无欲望执行动作
end


function X.ConsiderD()
    -- 定义函数，用于AI考虑是否使用

    if abilityD:IsHidden() 
    or not abilityD:IsTrained() 
    or not abilityD:IsFullyCastable() 
    then
        -- 检查技能是否为隐藏状态、未学习 或 不可释放（魔法/冷却不足）
        return BOT_ACTION_DESIRE_NONE, 0
        -- 若满足任一条件，返回无欲望执行动作
    end

    HauntDuration = abilityF:GetSpecialValueFloat('duration')
    ShadowStepDuration = abilityR:GetSpecialValueFloat('duration')
    -- 获取关联技能（Haunt和ShadowStep）的持续时间

    if DotaTime() < ShadowStepCastTime + ShadowStepDuration then
        -- 检查是否处于ShadowStep（影步）的持续时间内
        if ShadowStepEnemyTarget ~= nil 
        and J.IsValid(ShadowStepEnemyTarget) then
            -- 若存在有效的敌方目标
            return BOT_ACTION_DESIRE_HIGH, ShadowStepEnemyTarget:GetLocation()
            -- 返回高欲望动作：传送到敌方目标位置
        end

        -- 以下代码用于寻找幻象进行传送
        for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)) do
            
            local nInRangeEnemy = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)
            -- 获取AI周围1600码内的敌方英雄数量
            if (nInRangeEnemy ~= nil and #nInRangeEnemy == 0) 
            or (bot:WasRecentlyDamagedByAnyHero(2.5)) then
                -- 若附近无敌人 或 最近2.5秒内被攻击（需要逃生）
                local targetIlu = nil
                local maxDist = 100000
                -- 初始化幻象目标和最大距离

                if J.IsValidHero(allyHero) 
                and allyHero:GetUnitName() == 'npc_dota_hero_spectre'
                and (allyHero:IsIllusion() 
                    or J.IsSuspiciousIllusion(allyHero))
                and J.IsNotSelf(bot, allyHero) then
                    -- 检查是否为幻象（包括可疑幻象）
                    local dist = GetUnitToLocationDistance(allyHero, J.GetEscapeLoc())
                    -- 计算幻象到逃生位置的距离
                    if dist < maxDist then
                        maxDist = dist
                        targetIlu = allyHero
                        -- 更新最近的幻象目标
                    end
                end

                if targetIlu ~= nil then
                    return BOT_ACTION_DESIRE_HIGH, targetIlu:GetLocation()
                    -- 若找到幻象，传送到其位置
                end
            end
        end
    end

    if DotaTime() < HauntCastTime + HauntDuration then
        -- 检查是否处于Haunt（鬼影重重）的持续时间内
        for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)) do
            if J.IsValidHero(allyHero) 
            and not J.IsSuspiciousIllusion(allyHero)
            and not J.IsMeepoClone(allyHero) then
                -- 检查有效友方英雄（非幻象/米波克隆）
                local allyTarget = allyHero:GetAttackTarget()
                -- 获取友方英雄的攻击目标

                if J.IsGoingOnSomeone(allyHero) 
                and not J.IsInRange(bot, allyHero, 1300)
                and not J.IsRetreating(bot)
                and not J.IsGoingOnSomeone(bot)
                and J.IsValid(allyTarget)
                and not J.IsSuspiciousIllusion(allyTarget)
                and not J.IsLocationInChrono(allyTarget:GetLocation())
                and not J.IsLocationInBlackHole(allyTarget:GetLocation())
                and not (GetUnitToLocationDistance(allyTarget, GetAncient(GetOpposingTeam()):GetLocation()) < 200) then
                    -- 复杂条件判断：友方在追击目标、AI不在附近、AI未在撤退、目标有效、不在敌方关键技能区域、不在敌方基地附近
                    local nInRangeAlly = J.GetNearbyHeroes(allyHero, 1200, true, BOT_MODE_NONE)
                    local nTargetInRangeAlly = J.GetNearbyHeroes(allyHero, 1200, false, BOT_MODE_NONE)
                    -- 获取友方和目标附近的友军/敌军数量

                    if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil 
                    and #nInRangeAlly + 1 >= #nTargetInRangeAlly
                    and not (#nInRangeAlly + 1 >= 2 and #nTargetInRangeAlly <= 1) then
                        -- 若友军数量+1 >= 敌军数量（考虑AI加入后），且不满足特定数量组合
                        return BOT_ACTION_DESIRE_HIGH, allyTarget:GetLocation()
                        -- 传送到友方追击的目标位置
                    end
                end
            end

            local nInRangeEnemy =J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)
            if (nInRangeEnemy ~= nil and #nInRangeEnemy == 0) 
            or (bot:WasRecentlyDamagedByAnyHero(2.5)) then
                local targetIlu = nil
                local maxDist = 100000

                if J.IsValidHero(allyHero) 
                and allyHero:GetUnitName() == 'npc_dota_hero_spectre'
                and (allyHero:IsIllusion() 
                    or J.IsSuspiciousIllusion(allyHero))
                and J.IsNotSelf(bot, allyHero) then
                    local dist = GetUnitToLocationDistance(allyHero, J.GetEscapeLoc())
                    if dist < maxDist then
                        maxDist = dist
                        targetIlu = allyHero
                    end
                end

                if targetIlu ~= nil then
                    return BOT_ACTION_DESIRE_HIGH, targetIlu:GetLocation()
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
    -- 默认返回无欲望执行动作
end



function X.ConsiderR()
     -- 定义函数，用于AI考虑是否使用技能
 
     if not abilityR:IsFullyCastable() then
         -- 检查技能是否不可释放
         return BOT_ACTION_DESIRE_NONE, nil
         -- 若满足任一条件，返回无欲望执行动作
     end
  
     ShadowStepDuration = abilityR:GetSpecialValueFloat('duration')
     -- 获取技能的持续时间
     local nTeamFightLocation = J.GetTeamFightLocation(bot)
     -- 获取当前团队战斗位置
  
     if J.IsGoingOnSomeone(bot) then
         -- 检查AI是否在追击目标
         local weakestTarget = J.GetVulnerableWeakestUnit(bot, true, true, 1600)
         -- 获取1600码内最脆弱且可被攻击的单位
  
         if J.IsValid(weakestTarget) 
         and GetUnitToUnitDistance(bot, weakestTarget) > 600
         and not J.IsSuspiciousIllusion(weakestTarget)
         and not J.IsLocationInChrono(weakestTarget:GetLocation())
         and not J.IsLocationInBlackHole(weakestTarget:GetLocation()) then
             -- 检查目标有效性：非幻象、不在虚空大招/黑洞区域
             local nInRangeAlly = J.GetNearbyHeroes(weakestTarget, 1200, true, BOT_MODE_NONE)
             local nTargetInRangeAlly = J.GetNearbyHeroes(weakestTarget, 1200, false, BOT_MODE_NONE)
             -- 获取目标周围1200码内的友军和敌军数量
  
             if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil 
             and #nInRangeAlly >= #nTargetInRangeAlly
             and not (#nInRangeAlly >= 2 and #nTargetInRangeAlly <= 1) then
                 -- 若友军数量 >= 敌军数量，且不满足特定劣势组合
                 ShadowStepEnemyTarget = weakestTarget
                 -- 记录敌方目标
                 return BOT_ACTION_DESIRE_HIGH, weakestTarget
                 -- 返回高欲望动作：传送到最脆弱目标位置
             end
         end
     end
  
     if nTeamFightLocation ~= nil 
     and GetUnitToLocationDistance(bot, nTeamFightLocation) > 1600
     and bot:GetLevel() >= 6
     and bot:GetNetWorth() > 5000
     and not J.IsRetreating(bot)
     and not J.IsGoingOnSomeone(bot) then
         -- 检查团队战斗存在、AI距离战斗位置>1600码、等级>=6、经济>5000、未在撤退/追击
         local nHealth = 99999
         local weakestTarget = J.GetVulnerableWeakestUnit(bot, true, true, 1600)
         local nEnemyHeroes = J.GetNearbyHeroes(weakestTarget, 1200, true, BOT_MODE_NONE)
         -- 获取战斗位置附近1200码内的敌方英雄
  
         for _, enemyHero in pairs(nEnemyHeroes) do
             if J.IsValidHero(enemyHero)
             and not J.IsSuspiciousIllusion(enemyHero)
             and not J.IsLocationInChrono(enemyHero:GetLocation())
             and not J.IsLocationInBlackHole(enemyHero:GetLocation()) then
                 -- 检查有效敌方英雄（非幻象、不在关键技能区域）
                 local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                 local nInRangeEnemy = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)
                 -- 获取敌方英雄周围的友军和敌军数量
  
                 if nHealth > enemyHero:GetHealth()
                 and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
                 and #nInRangeAlly >= #nInRangeEnemy then
                     -- 若当前敌方英雄血量更低，且友军数量 >= 敌军数量
                     nHealth = enemyHero:GetHealth()
                     weakestTarget = enemyHero
                     -- 更新最脆弱目标
                 end
             end
         end
  
         if weakestTarget ~= nil then
             ShadowStepEnemyTarget = weakestTarget
             return BOT_ACTION_DESIRE_HIGH, weakestTarget
             -- 传送到最脆弱敌方英雄位置
         end
     end
  
     return BOT_ACTION_DESIRE_NONE, nil
     -- 默认返回无欲望执行动作
 end

function X.ConsiderF()
    -- 定义函数，用于AI考虑是否使用鬼影重重（Haunt）技能（恐怖利刃的大招）

    if not abilityF:IsTrained() 
    or not abilityF:IsFullyCastable()
    or abilityF:IsHidden()
    or ShadowStep:IsFullyCastable() then
        -- 检查技能是否未学习、不可释放、隐藏状态、影步可用
        return BOT_ACTION_DESIRE_NONE
        -- 若满足任一条件，返回无欲望执行动作
    end

    HauntDuration = abilityF:GetSpecialValueFloat('duration')
    -- 获取鬼影重重技能的持续时间

    for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)) do
        -- 遍历所有友方英雄
        if J.IsValidHero(allyHero) 
        and not J.IsSuspiciousIllusion(allyHero)
        and not J.IsMeepoClone(allyHero) then
            -- 检查有效友方英雄（非幻象/米波克隆）
            local allyTarget = allyHero:GetAttackTarget()
            -- 获取友方英雄的攻击目标

            if J.IsGoingOnSomeone(allyHero) 
            and not J.IsInRange(bot, allyHero, 1300)
            and not J.IsRetreating(bot)
            and not J.IsGoingOnSomeone(bot)
            and J.IsValid(allyTarget)
            and not J.IsSuspiciousIllusion(allyTarget)
            and not J.IsLocationInChrono(allyTarget:GetLocation())
            and not J.IsLocationInBlackHole(allyTarget:GetLocation()) then
                -- 复杂条件判断：
                -- 友方在追击目标、AI不在附近、AI未在撤退、AI未在追击、目标有效、不在敌方关键技能区域
                local nInRangeAlly = J.GetNearbyHeroes(allyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(allyHero, 1200, false, BOT_MODE_NONE)
                -- 获取友方和目标附近的友军/敌军数量

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil 
                and #nInRangeAlly + 1 >= #nTargetInRangeAlly
                and not (#nInRangeAlly + 1 >= 2 and #nTargetInRangeAlly <= 1) then
                    -- 若友军数量+1 >= 敌军数量（考虑AI加入后），且不满足特定数量组合
                    return BOT_ACTION_DESIRE_HIGH
                    -- 返回高欲望动作：释放鬼影重重支援友方
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
    -- 默认返回无欲望执行动作
end

return X