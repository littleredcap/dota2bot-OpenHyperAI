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

local abilityQ = bot:GetAbilityByName("tiny_avalanche")
local abilityW = bot:GetAbilityByName("tiny_toss")
local abilityE = bot:GetAbilityByName("tiny_tree_grab")
local abilityR = bot:GetAbilityByName("tiny_grow")

local function enemy(u)
    return J.IsValid(u) and u:CanBeSeen() and u:GetTeam() ~= bot:GetTeam()
        and u:GetUnitName() ~= "npc_dota_roshan" and J.CanCastOnNonMagicImmune(u)
end

function X.SkillsComplement()
    if J.CanNotUseAbility(bot) or bot:IsInvisible() then return end
    local q,loc = X.ConsiderQ()
    if q > 0 then
        J.SetQueuePtToINT(bot,true)
        bot:ActionQueue_UseAbilityOnLocation(abilityQ,loc)
        return
    end
    local w,target = X.ConsiderW()
    if w > 0 then
        J.SetQueuePtToINT(bot,true)
        bot:ActionQueue_UseAbilityOnEntity(abilityW,target)
        return
    end
    local e,tree = X.ConsiderE()
    if e > 0 then
        bot:ActionQueue_UseAbilityOnTree(abilityE,tree)
        return
    end
end

function X.ConsiderQ()
    if not abilityQ:IsFullyCastable() then return 0 end
    local range = abilityQ:GetCastRange()
    local lens = J.IsItemAvailable("item_aether_lens")
    if lens ~= nil then range = range + lens:GetSpecialValueInt("cast_range_bonus") end
    local radius = abilityQ:GetSpecialValueInt("radius")
    local damage = abilityQ:GetSpecialValueInt("avalanche_damage")
    local delay = abilityQ:GetCastPoint() + abilityQ:GetSpecialValueFloat("total_duration")
    local target = J.GetProperTarget(bot)
    for _,u in pairs(bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE)) do
        if enemy(u) then
            local loc = J.GetCastLocation(bot,u,range,radius)
            if loc ~= nil and (u:IsChanneling() or J.WillMagicKillTarget(bot,u,damage,delay)
                or J.IsGoingOnSomeone(bot) and u == target
                or J.IsRetreating(bot) and bot:WasRecentlyDamagedByHero(u,3.0)) then
                return BOT_ACTION_DESIRE_HIGH,loc
            end
        end
    end
    if J.IsInTeamFight(bot,1200) then
        local aoe = bot:FindAoELocation(true,true,bot:GetLocation(),range,radius,abilityQ:GetCastPoint(),0)
        if aoe ~= nil and aoe.count >= 2 then return BOT_ACTION_DESIRE_HIGH,aoe.targetloc end
    end
    if (J.IsFarming(bot) or J.IsPushing(bot) or J.IsDefending(bot))
        and bot:GetMana()/bot:GetMaxMana() > 0.65 then
        local aoe = bot:FindAoELocation(true,false,bot:GetLocation(),range,radius,abilityQ:GetCastPoint(),damage)
        if aoe ~= nil and aoe.count >= 3 then return BOT_ACTION_DESIRE_HIGH,aoe.targetloc end
    end
    return 0
end

function X.ConsiderW()
    if not abilityW:IsFullyCastable() then return 0 end
    local grab = abilityW:GetSpecialValueInt("grab_radius")
    local closest,distance = nil,math.huge
    local function inspect(list)
        for _,u in pairs(list) do
            if u ~= bot and J.IsValid(u) and u:CanBeSeen() and not u:IsInvulnerable() then
                local d = GetUnitToUnitDistance(bot,u)
                if d <= grab and (d < distance or d == distance and u:GetTeam() == bot:GetTeam()) then closest,distance = u,d end
            end
        end
    end
    inspect(bot:GetNearbyHeroes(grab,true,BOT_MODE_NONE))
    inspect(bot:GetNearbyHeroes(grab,false,BOT_MODE_NONE))
    inspect(bot:GetNearbyCreeps(grab,true))
    inspect(bot:GetNearbyCreeps(grab,false))
    inspect(bot:GetNearbyNeutralCreeps(grab))
    -- Do not accidentally throw the carry or an allied creep. Throw an enemy
    -- vertically onto itself; more ambitious relocation needs separate evidence.
    if not enemy(closest) or not J.CanCastOnTargetAdvanced(closest)
        or not J.IsInRange(bot,closest,abilityW:GetCastRange()) then return 0 end
    local damage = abilityW:GetSpecialValueInt("toss_damage")
    if abilityR:IsTrained() then damage = damage + abilityR:GetSpecialValueInt("toss_bonus_damage") end
    if closest:IsHero() and (J.IsGoingOnSomeone(bot) or J.IsInTeamFight(bot,1000)
        or J.IsRetreating(bot) and bot:WasRecentlyDamagedByHero(closest,3.0)
        or J.WillMagicKillTarget(bot,closest,damage,abilityW:GetCastPoint()+abilityW:GetSpecialValueFloat("duration"))) then
        return BOT_ACTION_DESIRE_HIGH,closest
    end
    return 0
end

function X.ConsiderE()
    if not abilityE:IsFullyCastable() or bot:HasModifier("modifier_tiny_tree_grab")
        or J.IsRetreating(bot) then return 0 end
    local target = bot:GetAttackTarget()
    if not enemy(target) or not J.IsInRange(bot,target,abilityE:GetSpecialValueInt("attack_range")) then return 0 end
    local range = abilityE:GetCastRange()
    for _,tree in pairs(bot:GetNearbyTrees(range)) do
        if GetUnitToLocationDistance(bot,GetTreeLocation(tree)) <= range then
            return BOT_ACTION_DESIRE_HIGH,tree
        end
    end
    return 0
end

-- Grow is passive; it never owns an action.
function X.ConsiderR() return 0 end

return X
