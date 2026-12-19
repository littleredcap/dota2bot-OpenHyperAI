local xyProbeSubmitted,xyProbeTraceAt,xyProbeMoveAt=false,nil,nil
local xyProbeYieldLogged=false
local xyProbeSpendAttempted=false
local function xyProbeRole()
    local t=DotaTime()
    if GetTeam()~=TEAM_RADIANT or not bot:IsAlive() or type(bot.GetPlayerID)~="function" then return nil end
    local p=bot:GetPlayerID()
    if p==0 and t>=100 and t<175 then return "pickup" end
    if p==4 and t>=75 and t<175 then return "vision" end
end
local function xyProbeActive()return xyProbeRole()~=nil end

local function xyProbeThink()
    local t,role=DotaTime(),xyProbeRole()
    if role=="pickup" and t>=121 then return end
    if bot:IsChanneling() or bot:NumQueuedActions()>0 or bot:IsCastingAbility() or bot:IsUsingAbility()
        or (type(J.IsAttacking)=="function" and J.IsAttacking(bot)) then return end
    if role=="pickup" and t>=116 and not xyProbeSpendAttempted then
        xyProbeSpendAttempted=true
        local spell=type(bot.GetAbilityByName)=="function" and bot:GetAbilityByName("sniper_take_aim")
        local trained=spell and spell:IsTrained() or false
        local hidden=spell and spell:IsHidden() or false
        local ready=spell and spell:IsFullyCastable() or false
        local passive=spell and spell:IsPassive() or false
        local cost=spell and spell:GetManaCost() or 0
        local level=spell and spell:GetLevel() or -1
        if trained and not hidden and ready and not passive and cost>0 then
            print(string.format("[XY native-yield-spend] t=%.3f event=submitted ability=sniper_take_aim level=%d manaCost=%.1f hp=%d mana=%.1f maxmana=%.1f",
                t,level,cost,bot:GetHealth(),bot:GetMana(),bot:GetMaxMana()))
            bot:Action_UseAbility(spell)
            return
        end
        print(string.format("[XY native-yield-spend] t=%.3f event=unavailable ability=sniper_take_aim level=%d trained=%s hidden=%s ready=%s passive=%s manaCost=%.1f",
            t,level,tostring(trained),tostring(hidden),tostring(ready),tostring(passive),cost))
    end
    local south=GetRuneSpawnLocation(RUNE_POWERUP_2)
    local north=GetRuneSpawnLocation(RUNE_POWERUP_1)
    local ds,dn=GetUnitToLocationDistance(bot,south),GetUnitToLocationDistance(bot,north)
    local ns,ss=GetRuneStatus(RUNE_POWERUP_1),GetRuneStatus(RUNE_POWERUP_2)
    local nv=type(IsLocationVisible)=="function" and IsLocationVisible(north)
    local sv=type(IsLocationVisible)=="function" and IsLocationVisible(south)
    local destination=south
    if role=="vision" then destination=north+Vector(200,0,0) end
    -- Public normal movement only. After the one native call the pickup actor
    -- must not be moved, stopped, retried or forced back to this planned point.
    if not xyProbeSubmitted then
        local gap=GetUnitToLocationDistance(bot,destination)
        if gap>32 and (not xyProbeMoveAt or t-xyProbeMoveAt>=1) then
            bot:Action_MoveToLocation(destination)
            xyProbeMoveAt=t
            print(string.format("[XY rune-api-probe] t=%.3f event=setup-move version=native-yield-mana-v3 actor=%d role=%s distance=%.2f",
                t,bot:GetPlayerID(),role,gap))
        end

    end
    if not xyProbeTraceAt or t-xyProbeTraceAt>=0.25 then
        xyProbeTraceAt=t
        local here=bot:GetLocation()
        print(string.format("[XY rune-api-probe] t=%.3f event=observe version=native-yield-mana-v3 actor=%d role=%s issued=%s northStatus=%d southStatus=%d northVisible=%s southVisible=%s northDistance=%.2f southDistance=%.2f action=%s queued=%d pos=%.3f,%.3f hp=%d mana=%.1f",
            t,bot:GetPlayerID(),role,tostring(xyProbeSubmitted),ns,ss,tostring(nv),tostring(sv),dn,ds,tostring(bot:GetCurrentActionType()),bot:NumQueuedActions(),here.x,here.y,bot:GetHealth(),bot:GetMana()))
    end
end


-- A diagnostic bid only releases to the normal engine arbiter. No order and
-- no retained acquisition state is created in candidate evaluation.
local function xyProbeDesireOverride()
    if not xyProbeActive() then return nil end
    if xyProbeRole()~="pickup" or DotaTime()<121 then return 1.90 end
    if not xyProbeYieldLogged then
        xyProbeYieldLogged=true
        local south,north=GetRuneSpawnLocation(RUNE_POWERUP_2),GetRuneSpawnLocation(RUNE_POWERUP_1)
        local ns,ss=GetRuneStatus(RUNE_POWERUP_1),GetRuneStatus(RUNE_POWERUP_2)
        local here=bot:GetLocation()
        local nv,sv=IsLocationVisible(north),IsLocationVisible(south)
        print(string.format("[XY rune-api-probe] t=%.3f event=before version=native-yield-mana-v3 actor=0 argument=-1 northStatus=%d southStatus=%d northVisible=%s southVisible=%s northDistance=%.2f southDistance=%.2f action=%s queued=%d mode=%s pos=%.3f,%.3f itemMode=%s",
            DotaTime(),ns,ss,tostring(nv),tostring(sv),GetUnitToLocationDistance(bot,north),GetUnitToLocationDistance(bot,south),tostring(bot:GetCurrentActionType()),bot:NumQueuedActions(),tostring(bot:GetActiveMode()),here.x,here.y,tostring(BOT_MODE_ITEM)))
    end
    return 0
end

