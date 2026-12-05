local X = {}

local bot = GetBot()
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Localization = require( GetScriptDirectory()..'/FunLib/localization' )
local Customize = require( GetScriptDirectory()..'/Customize/general' )

local Tormentor = nil
local TormentorLocation = 0
local vWaitingLocation = 0
local nRestForSeconds = 5

local tormentorMessageTime = 0
local canDoTormentor = false
local canVisitTormentor = false

if bot.tormentor_state == nil then bot.tormentor_state = false end
if bot.tormentor_kill_time == nil then bot.tormentor_kill_time = 0 end

local function HasNearbyThreat()
    return #J.GetLastSeenEnemiesNearLoc(bot:GetLocation(), 1200) > 0
        or #J.GetLastSeenEnemiesNearLoc(TormentorLocation, 1200) > 0
        or #J.GetEnemiesNearLoc(bot:GetLocation(), 1200) > 0
        or #J.GetEnemiesNearLoc(TormentorLocation, 1200) > 0
end

function GetDesire()
	if type(J.Customize)=='table' and J.Customize.UnifiedSideLaneController then
		local bid=require(GetScriptDirectory()..'/FunLib/side_lane_controller').OptionalBid(J,bot,BOT_MODE_SIDE_SHOP)
		if bid~=nil then return bid end
	end
	-- local cacheKey = 'GetSideShopDesire'..tostring(bot:GetPlayerID())
	-- local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.6 * (1 + Customize.ThinkLess))
	-- if DotaTime() > 30 and cachedVar ~= nil then return cachedVar end
	canDoTormentor = false
	local res = GetDesireHelper()
	canVisitTormentor = res > BOT_MODE_DESIRE_NONE
	-- J.Utils.SetCachedVars(cacheKey, res)
	return res
end
function GetDesireHelper()
	if (bot.ohaOuterTowerHoldUntil or 0) > DotaTime() or J.IsDoingRoshan(bot) then
		return BOT_MODE_DESIRE_NONE
	end
	-- 如果在打高地 就别撤退去干别的
	if J.Utils.IsTeamPushingSecondTierOrHighGround(bot) then
		return BOT_MODE_DESIRE_NONE
	end
	local enemiesAtAncient = J.Utils.CountEnemyHeroesNear(GetAncient(GetTeam()):GetLocation(), 3200)
    if enemiesAtAncient >= 1 then
        return BOT_MODE_DESIRE_NONE
    end
    -- 核心已经很肥 不需要浪费时间去打tormentor
    if J.GetCoresAverageNetworth() >= 23000 then
        return BOT_MODE_DESIRE_NONE
    end

    J.Utils['GameStates'] = J.Utils['GameStates'] or {}
    J.Utils['GameStates']['defendPings'] = J.Utils['GameStates']['defendPings'] or { pingedTime = GameTime() }
    if GameTime() - J.Utils['GameStates']['defendPings'].pingedTime <= 5.0 then
		return BOT_MODE_DESIRE_NONE
	end

    -- update vars for tormentor
    TormentorLocation = J.GetTormentorLocation(GetTeam())
    vWaitingLocation = J.GetTormentorWaitingLocation(GetTeam())
    if HasNearbyThreat() then
        return BOT_MODE_DESIRE_NONE
    end
    if DotaTime() > 300 and DotaTime() - bot.tormentor_kill_time <= nRestForSeconds then
        return BOT_MODE_DESIRE_VERYHIGH
    end

    local tAllyInTormentorLocation = J.GetAlliesNearLoc(TormentorLocation, 900)
    local tAllyInTormentorWaitLocation = J.GetAlliesNearLoc(vWaitingLocation, 900)
    local tInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1600)
    local nAliveAlly = 0

    local nTormentorSpawnInterval = J.IsModeTurbo() and 5 or 10
    local nTormentorSpawnTime = J.IsModeTurbo() and 10 or 15

    local nHumanCountInLoc = 0
    local nAttackingTormentorCount = 0
    local nCoreCountInLoc = 0
    local nSuppCountInLoc = 0
    local bHumanInTeam = false

    local nAveCoreLevel = 0
    local nAveSuppLevel = 0
    local nCores, nSupports = 0, 0

    for i = 1, #GetTeamPlayers( GetTeam() ) do
        local member = GetTeamMember(i)
        if member ~= nil then
            local memberLevel = member:GetLevel()

            if member:IsAlive() then
                nAliveAlly = nAliveAlly + 1

                if not member:IsBot() then
                    if bot.tormentor_state == false and J.IsValidHero(member) then
                        if GetUnitToLocationDistance(member, TormentorLocation) <= 1300
                        and IsLocationVisible(TormentorLocation)
                        then
                            local nNeutralCreeps = member:GetNearbyNeutralCreeps(1300)
                            for j = #nNeutralCreeps, 1, -1 do
                                if J.IsValid(nNeutralCreeps[j]) and string.find(nNeutralCreeps[j]:GetUnitName(), 'miniboss') then
                                    bot.tormentor_state = true
                                end
                            end
                        end
                    end

                    if GetUnitToLocationDistance(member, TormentorLocation) <= 1600
                    or GetUnitToLocationDistance(member, vWaitingLocation) <= 1600
                    then
                        nHumanCountInLoc = nHumanCountInLoc + 1
                    end
                end

                -- attacking tormentor count
                local memberTarget = J.GetProperTarget(member)
                if J.IsTormentor(memberTarget) and J.IsAttacking(member) then
                    nAttackingTormentorCount = nAttackingTormentorCount + 1
                end

                if J.IsCore(member) then
                    if GetUnitToLocationDistance(member, TormentorLocation) <= 900
                    or GetUnitToLocationDistance(member, vWaitingLocation) <= 900
                    then
                        nCoreCountInLoc = nCoreCountInLoc + 1
                    end
                else
                    if GetUnitToLocationDistance(member, TormentorLocation) <= 900
                    or GetUnitToLocationDistance(member, vWaitingLocation) <= 900
                    then
                        nSuppCountInLoc = nSuppCountInLoc + 1
                    end
                end
            end

            -- get average levels
            if J.IsCore(member) then
                nAveCoreLevel, nCores = nAveCoreLevel + memberLevel, nCores + 1
            else
                nAveSuppLevel, nSupports = nAveSuppLevel + memberLevel, nSupports + 1
            end

            -- update tormentor state
            if member.tormentor_state == true then
                bot.tormentor_state = true
            end

            --update kill time
            if member.tormentor_kill_time ~= nil
            and member.tormentor_kill_time > 0
            and member.tormentor_kill_time > bot.tormentor_kill_time
            then
                bot.tormentor_kill_time = member.tormentor_kill_time
            end

            if not member:IsBot() and not bHumanInTeam then
                bHumanInTeam = true
            end
        end
    end

    if #tAllyInTormentorLocation <= 1 and nHumanCountInLoc == 0
    and DotaTime() > (J.IsModeTurbo() and (25 * 60) or (40 * 60)) then
        return BOT_MODE_DESIRE_NONE
    end

    local hEnemyAncient = GetAncient(GetOpposingTeam())
    if #tAllyInTormentorLocation <= 1 and nHumanCountInLoc == 0
    and GetUnitToLocationDistance(bot, TormentorLocation) > 1600
    and (GetUnitToUnitDistance(bot, hEnemyAncient) < 4000
        and J.GetEnemiesAroundAncient(bot, 4000) > 0
        or (J.IsDoingRoshan(bot) and bot:GetActiveModeDesire() >= BOT_MODE_DESIRE_HIGH)
    ) then
        return BOT_MODE_DESIRE_NONE
    end

    if #J.GetEnemiesNearLoc(GetAncient(GetTeam()):GetLocation(), 2000) >= 2
    or (GetTower(GetTeam(), TOWER_TOP_3) == nil or GetTower(GetTeam(), TOWER_MID_3) == nil or GetTower(GetTeam(), TOWER_BOT_3) == nil) -- stop when any these towers fall
    then
        return BOT_MODE_DESIRE_NONE
    end

    nAveCoreLevel = nAveCoreLevel / math.max(1, nCores)
    nAveSuppLevel = nAveSuppLevel / math.max(1, nSupports)

    if nAveSuppLevel < 11 then
        return BOT_MODE_DESIRE_NONE
    end

    local bGoodRightClickDamage = X.HasEnoughAttackDamage()

    -- TODO: reduce wasting time waiting for someone as the location is very far now
    -- Someone go check Tormentor
    if DotaTime() >= nTormentorSpawnTime * 60 and (DotaTime() - bot.tormentor_kill_time) >= nTormentorSpawnInterval * 60 then
        if not X.IsTormentorAlive() and bot.tormentor_state ~= true then
            if (nAveCoreLevel >= 13 and nAveSuppLevel >= 11)
            and GetUnitToUnitDistance(bot, hEnemyAncient) > 4000
            and bGoodRightClickDamage
            then
                local ally = nil
                local allyDist = 3401
                for i = 1, #GetTeamPlayers( GetTeam() ) do
                    local member = GetTeamMember(i)
                    if J.IsValidHero(member) and member:IsBot() and not J.IsCore(member)
                        and J.GetHP(member) >= 0.55 and not J.IsRetreating(member)
                        and (member.ohaOuterTowerHoldUntil or 0) <= DotaTime() then
                        local memberDist = GetUnitToLocationDistance(member, TormentorLocation)
                        if memberDist < allyDist then
                            ally = member
                            allyDist = memberDist
                        end
                    end
                end

                if ally ~= nil and bot == ally and bot.tormentor_state == false then
                    local tInRangeAlly = J.GetAlliesNearLoc(bot:GetLocation(), 1200)
                    if not J.IsRealInvisible(bot) and (#tInRangeEnemy > #tInRangeAlly) then
                        return BOT_MODE_DESIRE_LOW
                    else
                        return BOT_MODE_DESIRE_VERYHIGH
                    end
                end
            end
        else
            bot.tormentor_state = true
        end
    else
        bot.tormentor_state = false
    end

    if bot.tormentor_state == true
    and bGoodRightClickDamage
    and nAveCoreLevel >= 13
    and nAveSuppLevel >= 11
    and (not bHumanInTeam or (bHumanInTeam and X.DidHumanPingedOrAtLocation()))
    and (  (bot.tormentor_kill_time == 0 and nAliveAlly >= 5)
        or (bot.tormentor_kill_time == 0 and nAliveAlly >= 4 and nCoreCountInLoc >= 3 and nSuppCountInLoc >= 1)
        or (bot.tormentor_kill_time > 0 and nAliveAlly >= 3 and J.GetAliveAllyCoreCount() >= 2)
        or (nAttackingTormentorCount >= 2 and nCoreCountInLoc >= 2)
    ) then
        if not X.IsTeamHealthy() then
            return BOT_MODE_DESIRE_NONE
        end
        if GetUnitToLocationDistance(bot, vWaitingLocation) > 3400 and nAttackingTormentorCount < 2 then
            return BOT_MODE_DESIRE_NONE
        end

        if J.GetHP(bot) < 0.3
        and not bot:HasModifier('modifier_item_crimson_guard_extra')
        and J.IsTormentor(Tormentor)
        and J.GetHP(Tormentor) > 0.3 then
            return BOT_MODE_DESIRE_NONE
        end

        canDoTormentor = true
        local nDesire = 0.9

        if (#tAllyInTormentorLocation >= 2 or #tAllyInTormentorWaitLocation >= 2)
        or nCoreCountInLoc >= 1
        or nSuppCountInLoc >= 2
        or nHumanCountInLoc >= 1 then
            nDesire = 0.9
        else
            nDesire = 0.75
        end

        return nDesire
    end

    return BOT_MODE_DESIRE_NONE
end

local fNextMovementTime = 0
local fStillAlive = 0
local tormentorOrder
function OnEnd()
    if J.IsTormentor(bot:GetAttackTarget()) then J.CancelOwnedAction(bot, tormentorOrder) end
    tormentorOrder = nil
end

function Think()
	if type(J.Customize)=='table' and J.Customize.UnifiedSideLaneController
		and require(GetScriptDirectory()..'/FunLib/side_lane_controller').OptionalThink(J,bot,BOT_MODE_SIDE_SHOP) then return end
    if J.CanNotUseAction(bot) then return end
    if not canVisitTormentor or HasNearbyThreat()
        or (canDoTormentor and (not X.IsTeamHealthy() or not X.HasEnoughAttackDamage())) then
        OnEnd()
        return
    end
    if J.IsTormentor(bot:GetAttackTarget()) and not X.IsEnoughAllies(TormentorLocation, 900) then
        OnEnd()
        return
    end
    if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "side_shop") then return end
    if DotaTime() - bot.tormentor_kill_time <= nRestForSeconds then
        bot:Action_MoveToLocation(TormentorLocation + RandomVector(50))
        return
    end

    if bot.tormentor_state == true and GetUnitToLocationDistance(bot, TormentorLocation) > 800 and GetUnitToLocationDistance(bot, TormentorLocation) < 1800 then
        local nLaneCreeps = bot:GetNearbyLaneCreeps(Min(1600, bot:GetAttackRange() + 300), true)
        if J.IsValid(nLaneCreeps[1])
        and J.CanBeAttacked(nLaneCreeps[1])
        then
            bot:Action_AttackUnit(nLaneCreeps[1], true)
            return
        end
    end

    if bot.tormentor_state == true and not X.IsEnoughAllies(vWaitingLocation, 1600) then
        if X.GetClosestBot() == bot and DotaTime() > fStillAlive + 15.0 then
            if GetUnitToLocationDistance(bot, TormentorLocation) <= 350 and IsLocationVisible(TormentorLocation) then
                if X.IsTormentorAlive() then
                    fStillAlive = DotaTime()
                else
                    bot.tormentor_kill_time = DotaTime()
                    bot.tormentor_state = false
                    return
                end
            end

            bot:Action_MoveToLocation(TormentorLocation)
            return
        end

        if DotaTime() >= fNextMovementTime then
            bot:Action_MoveToLocation(vWaitingLocation + RandomVector(300))
            fNextMovementTime = DotaTime() + RandomFloat(0.05, 0.2)
            return
        end
    else
        if GetUnitToLocationDistance(bot, TormentorLocation) > bot:GetAttackRange() + 50 then
            bot:Action_MoveToLocation(TormentorLocation)
            return
        else
            local tCreeps = bot:GetNearbyNeutralCreeps(900)
            for _, c in pairs(tCreeps) do
                if J.IsValid(c) and string.find(c:GetUnitName(), 'miniboss') then
                    Tormentor = c
                    if GetUnitToUnitDistance(bot, c) > bot:GetAttackRange() + 50 then
                        bot:Action_MoveDirectly(TormentorLocation)
                        return
                    else
                        if canDoTormentor and X.IsEnoughAllies(TormentorLocation, 900) then
                            tormentorOrder = J.IssueOwnedAction(bot, 'tormentor', 'Action_AttackUnit', c, true)
                            return
                        end
                    end

                    if J.GetFirstBotInTeam() == bot and canDoTormentor and (DotaTime() > tormentorMessageTime + 15) then
                        tormentorMessageTime = DotaTime()
                        bot:ActionImmediate_Chat(Localization.Get('can_try_tormentor'), false)
                        bot:ActionImmediate_Ping(c:GetLocation().x, c:GetLocation().y, true)
                        return
                    end
                end
            end
        end
    end
end

function X.IsTormentorAlive()
    if IsLocationVisible(TormentorLocation) then
        for i = 1, #GetTeamPlayers( GetTeam() ) do
            local member = GetTeamMember(i)
            if member ~= nil and member:IsAlive() then
                if GetUnitToLocationDistance(member, TormentorLocation) <= 350 then
                    local nNeutralCreeps = member:GetNearbyNeutralCreeps(900)
                    for j = #nNeutralCreeps, 1, -1 do
                        if J.IsValid(nNeutralCreeps[j]) and string.find(nNeutralCreeps[j]:GetUnitName(), 'miniboss') then
                            return true
                        end
                    end

                    member.tormentor_kill_time = DotaTime()
                end
            end
        end
	end

	return false
end

function X.IsEnoughAllies(vLocation, nRadius)
    local nAllyCount = 0
    local nCoreCountInLoc2 = 0
    local nSuppCountInLoc2 = 0
	for i = 1, #GetTeamPlayers( GetTeam() ) do
		local member = GetTeamMember(i)
		if member ~= nil and member:IsAlive() and (member.ohaOuterTowerHoldUntil or 0) <= DotaTime()
            and J.GetHP(member) >= 0.48 and not J.IsRetreating(member) then
            if GetUnitToLocationDistance(member, vLocation) <= nRadius then
                nAllyCount = nAllyCount + 1
                if J.IsCore(member) then
                    nCoreCountInLoc2 = nCoreCountInLoc2 + 1
                else
                    nSuppCountInLoc2 = nSuppCountInLoc2 + 1
                end
            end
		end
	end

	return ((bot.tormentor_kill_time == 0 and nAllyCount >= 5)
         or (bot.tormentor_kill_time == 0 and nAllyCount >= 4 and nCoreCountInLoc2 >= 2 and nSuppCountInLoc2 >= 1)
         or (bot.tormentor_kill_time > 0 and nAllyCount >= 3))
    and nCoreCountInLoc2 >= 2
    and X.HasEnoughAttackDamage(vLocation, nRadius)
end

function X.GetClosestBot()
    local hUnitList = J.GetAlliesNearLoc(vWaitingLocation, 2800)
    local hTarget = nil
    local hTargetDistance = math.huge
    for _, unit in pairs(hUnitList) do
        if J.IsValidHero(unit) and unit:IsBot() and not J.IsRetreating(unit)
            and GetUnitToLocationDistance(unit, TormentorLocation) < 2000 then
            local unitDistance = GetUnitToLocationDistance(unit, TormentorLocation)
            local cost = unitDistance * (1.5 - 0.5 * J.GetHP(unit))
            if hTargetDistance > cost then
                hTargetDistance = cost
                hTarget = unit
            end
        end
    end

    if hTarget ~= nil then
        return hTarget
    end
    return nil
end

function X.IsTeamHealthy()
	local nHealthyAlly = 0
	for i = 1, #GetTeamPlayers( GetTeam() ) do
		local member = GetTeamMember(i)
		if J.IsValid(member) and (J.GetHP(member) > 0.5 or not member:IsBot()) then
			nHealthyAlly = nHealthyAlly + 1
		end
	end

	return nHealthyAlly >= J.GetNumOfAliveHeroes(false)
end

function X.HasEnoughAttackDamage(location, radius)
    local totalAttackDamage = 0
    for i = 1, #GetTeamPlayers( GetTeam() ) do
		local member = GetTeamMember(i)
		if member ~= nil
        and J.IsValidHero(member) and J.GetHP(member) >= 0.48 and not J.IsRetreating(member)
        and J.IsCore(member)
        and (member.ohaOuterTowerHoldUntil or 0) <= DotaTime()
        and not J.CanNotUseAction(member) and not member:IsDisarmed() and not member:IsHexed()
        and not member:HasModifier('modifier_teleporting')
        and (location == nil or GetUnitToLocationDistance(member, location) <= radius)
        then
            local weight = J.GetPosition(member) == 1 and 0.50 or 0.25
            totalAttackDamage = totalAttackDamage + weight * member:GetAttackDamage() * member:GetAttackSpeed()
		end
	end
    return totalAttackDamage >= 400.0
end

local bHumanPinged = false
function X.DidHumanPingedOrAtLocation()
    local human, ping = J.GetHumanPing()
    if bot.tormentor_state == true and human and ping and not bHumanPinged then
        if J.GetDistance(ping.location, vWaitingLocation) <= 800
        or J.GetDistance(ping.location, TormentorLocation) <= 800
        then
            if GameTime() < ping.time + 15 then
                bHumanPinged = true
            end
        end
    end

    if bot.tormentor_state == false then
        bHumanPinged = false
    elseif bot.tormentor_state == true and bHumanPinged then
        return true
    end

    return false
end
