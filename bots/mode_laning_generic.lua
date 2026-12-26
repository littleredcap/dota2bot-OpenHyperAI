---------------------------------------------------------------------------
--- The Creation Come From: A Beginner AI 
--- Author: 决明子 Email: dota2jmz@163.com 微博@Dota2_决明子
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1573671599
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1627071163
---------------------------------------------------------------------------
if GetBot():IsInvulnerable() or not GetBot():IsHero() or not string.find(GetBot():GetUnitName(), "hero") or GetBot():IsIllusion() then
	return
end

local X = {}
local bot = GetBot()


-- Prefer the native lane executor over walking across the map to a
-- visible low hero. Never clear orders, reissue attacks or query fog.
local handoffUntil
local function keepLocalWave(at)
    local mode=bot:GetActiveMode()
    local bridging=handoffUntil and at<handoffUntil and mode==BOT_MODE_LANING
    if mode~=BOT_MODE_ATTACK and not bridging then handoffUntil=nil;return false end
    local lane=bot:GetAssignedLane()
    if lane~=LANE_TOP and lane~=LANE_BOT then return false end
    local action=bot:GetCurrentActionType()
    if not bot:IsAlive() or bot:NumQueuedActions()>0 or bot:IsCastingAbility()
        or bot:IsUsingAbility() or bot:IsChanneling() or bot:GetAttackTarget()
        or bot:GetAnimActivity()==ACTIVITY_ATTACK or bot:GetAnimActivity()==ACTIVITY_ATTACK2
        or (action~=BOT_ACTION_TYPE_ATTACK and action~=BOT_ACTION_TYPE_MOVE_TO) then return false end
    local target=bot:GetTarget()
    if target then
        if target:IsNull() or not target:CanBeSeen() or not target:IsAlive()
            or not target:IsHero() or target:GetTeam()~=GetOpposingTeam() then return false end
        local distance=GetUnitToUnitDistance(bot,target)
        local speed=bot:GetCurrentMovementSpeed()
        if speed<=0 or distance<=3200 or distance-bot:GetAttackRange()<=12*speed then return false end
    elseif not bridging then return false end
    if #bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE)>0 then return false end
    if #bot:GetNearbyLaneCreeps(1600,false)==0 and #bot:GetNearbyLaneCreeps(1600,true)==0 then return false end
    if not bridging and (not handoffUntil or at>=handoffUntil) then
        handoffUntil=at+1.2
        if bot.xingyiLaneSafetyTrace then
            print(string.format("[XY remote-lane] t=%.3f hero=%s distance=%.0f action=%d",
                at,bot:GetUnitName(),GetUnitToUnitDistance(bot,target),action))
        end
    end
    return true
end

function GetDesire()

	local currentTime = DotaTime()
	local botLV = bot:GetLevel()
    if currentTime>10 and currentTime<600 then
        if keepLocalWave(currentTime) then return BOT_MODE_DESIRE_ABSOLUTE*1.01 end
        handoffUntil=nil
    end

	if currentTime <= 10
	then
		return 0.268
	end
	
	if currentTime <= 9 * 60
		and botLV <= 7
	then
		return 0.446
	end
	
	if currentTime <= 12 * 60
		and botLV <= 11
	then
		return 0.369
	end
	
	if botLV <= 17
	then
		return 0.228
	end

	return 0

end
-- dota2jmz@163.com QQ:2462331592..
