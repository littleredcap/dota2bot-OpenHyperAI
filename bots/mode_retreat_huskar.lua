
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
if GetBot():IsInvulnerable() or not GetBot():IsHero() or not string.find(GetBot():GetUnitName(), "hero") or  GetBot():IsIllusion() then
	return;
end

-- local tpLoc = nil
-- local sCastType = 'ground'
-- local hEffectTarget = nil
-- local sCastMotive = nil
-- local nMinTPDistance = 5500
-- local nMode = bot:GetActiveMode()
-- local nModeDesire = bot:GetActiveModeDesire()
-- local botLocation = bot:GetLocation()
-- local botHP = J.GetHP( bot )
-- local botMP = J.GetMP( bot )
-- local nEnemyCount = X.GetNumHeroWithinRange( 1600 )
-- local nAllyCount = J.GetAllyCount( bot, 1600 )
-- local itemFlask = J.IsItemAvailable( "item_flask" )



local x = 0;
local mode ;
local bot = GetBot()
local currentHealth;
local maxHealth;
local threshold;
local tpLoc;
local sCastType;
local baseThreshold;
local healthRegen;
local enemies;
local enemyCount;
local hasHighBurst = false;


-- 敌方高爆发英雄列表
local HIGH_BURST_HEROES = {
    "npc_dota_hero_lion",
    "npc_dota_hero_lina",
    "npc_dota_hero_leshrac",
    "npc_dota_hero_skywrath_mage"
}

local function contains(table, value)
    for _, v in pairs(table) do
        if v == value  then
            return true
        end
    end
    return false
end


-- 动态血量阈值计算
local function CalculateHealthThreshold()
     baseThreshold = 0.15  -- 基础15%血量
     healthRegen = bot:GetHealthRegen()
     enemies = bot:GetNearbyHeroes(1400, true, BOT_MODE_NONE)
     enemyCount = #enemies
     hasHighBurst = false
 
    -- 检测高爆发英雄
    local hasHighBurst = false
    for _, enemy in pairs(enemies) do
        if contains(HIGH_BURST_HEROES, enemy:GetUnitName()) 
            and enemy:IsHero() and not enemy:IsIllusion() 
            and enemy:GetHealth() / enemy:GetMaxHealth() > 0.5 then
            hasHighBurst = true
            break  -- 发现后立即退出循环
        end
    end
    local regenModifier = 0
    if healthRegen > 0 then
        -- 每秒恢复1%最大生命值时，增加5%阈值
        -- 可根据实际需要调整这个比例
        regenModifier = math.min(healthRegen / maxHealth * 5, 0.2)  -- 最大增加20%阈值
    end;
    -- 动态调整阈值
    local thresholdModifier = 1 + regenModifier 
    if enemyCount > 2 then
        thresholdModifier = thresholdModifier - 0.05  -- 每多1个敌人减5%
    end
    if hasHighBurst then
        thresholdModifier = thresholdModifier - 0.1  -- 存在高爆发英雄再减20%
    end
 
    return baseThreshold * thresholdModifier
end
 
-- 撤退条件检测
local function ShouldRetreat()
     currentHealth = bot:GetHealth()
     maxHealth = bot:GetMaxHealth()
     threshold = CalculateHealthThreshold()
 
    -- 血量低于动态阈值时触发撤退
    return currentHealth / maxHealth < threshold
end
 




local RB = Vector(-7174.000000, -6671.00000, 0.000000)
local DB = Vector(7023.000000, 6450.000000, 0.000000)
function GetDesire()
    --死了就死了
     if not bot:IsAlive() then
     return BOT_MODE_DESIRE_NONE;
     end
    mode = bot:GetActiveMode();
  --  print(bot:GetUnitName()); --在运行
  
    --哈斯卡不在泉水挂机
    if mode == BOT_MODE_RETREAT and bot:GetMaxMana() == 0 and bot:DistanceFromFountain() < 800 
    and (bot:GetHealth()/bot:GetMaxHealth()) > 0.8
    and bot:GetActiveModeDesire() >= BOT_MODE_DESIRE_LOW
    then
        return BOT_MODE_DESIRE_NONE;
    end

    --有盾 有骷髅王大 有开撒旦 有薄葬 有神域大 跑不过了就干他,不是因为电狗草莓干扰
    -- or bot:HasModifier('modifier_abaddon_borrowed_time') omg加入

    if J.IsHaveAegis( bot )
        or bot:HasModifier('modifier_skeleton_king_reincarnation_scepter_active') 
        or bot:HasModifier('modifier_item_satanic_unholy')
        or (J.GetModifierTime(bot, 'modifier_dazzle_shallow_grave') > 0.5 and J.GetHP(bot) > 0.10)
        or J.GetModifierTime(bot, 'modifier_oracle_false_promise_timer') > 0.5
        or (bot:GetCurrentMovementSpeed() < 260 and not bot:HasModifier("modifier_arc_warden_spark_wraith_purge"))
        then
            return BOT_ACTION_DESIRE_NONE
        end

    --不打断持续施法,正在释放技能.
    if J.GetHP(bot) > 0.15 and
       (bot:IsUsingAbility() or bot:IsChanneling()) 
    then 
        return BOT_ACTION_DESIRE_NONE   ;   
    end;

    -- nFrinedHeroes = J.GetNearbyHeroes(bot, 1500, false, BOT_MODE_NONE)
    -- nEnemyHeroes = J.GetNearbyHeroes(bot, 1500, true, BOT_MODE_NONE)
	-- targetBot = J.GetProperTarget( bot )

    -- WeOffensivePower = 0;
    -- EnemyOffensivePower = 0;

    




-----血量低于8%强制逃跑
 if bot:GetHealth()/bot:GetMaxHealth() < 0.08 then
    return BOT_MODE_DESIRE_ABSOLUTE;--1.0
   end;


-----先判断血量,第一,只要血量低于一定范围,再检测附是否有敌人
------------------------------
    if ShouldRetreat() then
    return BOT_MODE_DESIRE_HIGH ;
    end


------------------
    return BOT_MODE_DESIRE_NONE ;
end











function OnStart()

end

function OnEnd()
    
end

function Think()
    
        if bot:GetTeam() == TEAM_RADIANT
        then
            --print("进入撤退")
            bot:Action_MoveToLocation(RB);

        else
           --print("进入撤退2")
            bot:Action_MoveToLocation(DB);

    end;
end
--[[
    --撤退
	if nMode == BOT_MODE_RETREAT
    and nModeDesire >= BOT_MODE_DESIRE_MODERATE
    and bot:GetLevel() >= 3
    and not bot:HasModifier( "modifier_arc_warden_tempest_double" )
    then

    --第一种情况:无敌人无大药回家恢复
    if botHP < 0.19
        and ( bot:WasRecentlyDamagedByAnyHero( 8.0 ) or botHP < 0.12 )
        and bot:GetUnitName() ~= 'npc_dota_hero_huskar'
        and ( bot:GetUnitName() ~= 'npc_dota_hero_slark' or bot:GetLevel() <= 5 )
        and nEnemyCount == 0
        and itemFlask == nil
        and not bot:HasModifier( "modifier_tango_heal" )
        and not bot:HasModifier( "modifier_flask_healing" )
        and not bot:HasModifier( "modifier_juggernaut_healing_ward_heal" )
        and not bot:HasModifier( "modifier_item_urn_heal" )
        and not bot:HasModifier( "modifier_item_spirit_vessel_heal" )
        and bot:DistanceFromFountain() > nMinTPDistance
    then
        tpLoc = J.GetTeamFountain()
        sCastMotive = '撤退:1'
        return BOT_ACTION_DESIRE_HIGH, tpLoc, sCastType, sCastMotive
    end


    --第二种情况:有多个敌人但可以卡视野TP
    local nAttackAllyList = bot:GetNearbyHeroes( 1500, false, BOT_MODE_ATTACK )
    if botHP < ( 0.15 + 0.24 * nEnemyCount )
        and #nAttackAllyList == 0
        and bot:WasRecentlyDamagedByAnyHero( 6.0 )
        and X.CanJuke()
        and nEnemyCount <= ( botHP < 0.4 and 2 or 3 )
        and nAllyCount <= 2
        and itemFlask == nil
        and not bot:HasModifier( "modifier_tango_heal" )
        and not bot:HasModifier( "modifier_flask_healing" )
        and not bot:HasModifier( "modifier_item_urn_heal" )
        and not bot:HasModifier( "modifier_item_spirit_vessel_heal" )
        and not bot:HasModifier( "modifier_juggernaut_healing_ward_heal" )
        and bot:DistanceFromFountain() > nMinTPDistance - 600
    then
        tpLoc = J.GetTeamFountain()
        sCastMotive = '撤退:2'
        return BOT_ACTION_DESIRE_HIGH, tpLoc, sCastType, sCastMotive
    end


    --第三种情况:只有一个敌人直接T回家
    if ( botHP < 0.34 or botHP + botMP < 0.43 )
        and #nAttackAllyList == 0
        and bot:GetLevel() >= 9
        and X.CanJuke()
        and nEnemyCount <= 1
        and nAllyCount <= 2
        and itemFlask == nil
        and bot:GetAttackTarget() == nil
        and bot:GetUnitName() ~= 'npc_dota_hero_huskar'
        and bot:GetUnitName() ~= 'npc_dota_hero_slark'
        and not bot:HasModifier( "modifier_flask_healing" )
        and not bot:HasModifier( "modifier_clarity_potion" )
        and not bot:HasModifier( "modifier_filler_heal" )
        and not bot:HasModifier( "modifier_item_urn_heal" )
        and not bot:HasModifier( "modifier_item_spirit_vessel_heal" )
        and not bot:HasModifier( "modifier_juggernaut_healing_ward_heal" )
        and not bot:HasModifier( "modifier_bottle_regeneration" )
        and not bot:HasModifier( "modifier_tango_heal" )
        and bot:DistanceFromFountain() > nMinTPDistance - 600
    then
        tpLoc = J.GetTeamFountain()
        sCastMotive = '撤退:3'
        return BOT_ACTION_DESIRE_HIGH, tpLoc, sCastType, sCastMotive
    end
end
--]]



 
    -- print("mode_retreat_generic.lua")
    -- mode = bot:GetActiveMode();
    -- x = bot:GetActiveModeDesire();
    -- if bot:GetMaxMana() == 0 and bot:DistanceFromFountain() < 600 
    -- and mode ==BOT_MODE_RETREAT then --and bot:GetHealthPercent() >90 
    -- print("哈斯卡")
    -- print(x)
    -- return BOT_MODE_DESIRE_VERYLOW ;
    -- end;

    -- -- if mode == BOT_MODE_RETREAT then
        
    -- --     return bot:GetActiveModeDesire();
    
    -- -- end
    -- --return x ;


-- 执行撤退行为
local function ExecuteRetreat()
    -- 停止使用牺牲技能
    bot:Action_StopUsingAbility(ABILITY_NAMES["牺牲"])
    
    -- 向泉水方向移动
    local fountain = bot:GetFountain()
    bot:Action_MoveToLocation(fountain:GetLocation())
    
    -- 保持攻击最近敌人以维持被动
    local target = bot:FindNearestEnemy()
    if target and bot:GetAttackRange() > bot:GetDistanceToPlayer(target) then
        bot:Action_AttackUnit(target, true)
    end
    
    -- 使用活血术恢复生命
    if bot:HasAbility(ABILITY_NAMES["活血术"]) and bot:GetCooldown(ABILITY_NAMES["活血术"]) == 0 then
        bot:Action_UseAbility(ABILITY_NAMES["活血术"])
    end
    
    -- 优先使用BKB免疫控制
    if bot:HasItem("item_black_king_bar") and not bot:IsUsingAbility("item_black_king_bar") then
        bot:Action_UseItem("item_black_king_bar")
    end
end