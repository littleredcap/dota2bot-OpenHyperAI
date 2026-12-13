-- Dedicated ungraded API experiment only; insert after existing local bot=GetBot().
local xyProbeSubmitted,xyProbeTraceAt,xyProbeMoveAt=false,nil,nil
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
            print(string.format("[XY rune-api-probe] t=%.3f event=setup-move version=single-remaining-v1 actor=%d role=%s distance=%.2f",
                t,bot:GetPlayerID(),role,gap))
        end
        if role=="vision" and t>=121 and dn<=250 and ns==RUNE_STATUS_AVAILABLE and ss==RUNE_STATUS_AVAILABLE and nv and sv then
            bot:Action_PickUpRune(RUNE_POWERUP_1)
            xyProbeSubmitted=true
            print(string.format("[XY rune-api-probe] t=%.3f event=scout-submitted actor=%d argument=%d",t,bot:GetPlayerID(),RUNE_POWERUP_1))
        end
        if role=="pickup" and t>=121 and ds<=64 and ns==RUNE_STATUS_MISSING and ss==RUNE_STATUS_AVAILABLE and nv and sv then
            local here=bot:GetLocation()
            print(string.format("[XY rune-api-probe] t=%.3f event=before version=single-remaining-v1 actor=%d argument=%d northStatus=%d southStatus=%d northVisible=%s southVisible=%s northDistance=%.2f southDistance=%.2f action=%s queued=%d pos=%.3f,%.3f",
                t,bot:GetPlayerID(),RUNE_POWERUP_2,ns,ss,tostring(nv),tostring(sv),dn,ds,tostring(bot:GetCurrentActionType()),bot:NumQueuedActions(),here.x,here.y))
            bot:Action_PickUpRune(RUNE_POWERUP_2)
            xyProbeSubmitted=true
            print(string.format("[XY rune-api-probe] t=%.3f event=after version=single-remaining-v1 actor=%d action=%s queued=%d",
                t,bot:GetPlayerID(),tostring(bot:GetCurrentActionType()),bot:NumQueuedActions()))
        end
    end
    if not xyProbeTraceAt or t-xyProbeTraceAt>=0.25 then
        xyProbeTraceAt=t
        local here=bot:GetLocation()
        print(string.format("[XY rune-api-probe] t=%.3f event=observe version=single-remaining-v1 actor=%d role=%s issued=%s northStatus=%d southStatus=%d northVisible=%s southVisible=%s northDistance=%.2f southDistance=%.2f action=%s queued=%d pos=%.3f,%.3f hp=%d mana=%.1f",
            t,bot:GetPlayerID(),role,tostring(xyProbeSubmitted),ns,ss,tostring(nv),tostring(sv),dn,ds,tostring(bot:GetCurrentActionType()),bot:NumQueuedActions(),here.x,here.y,bot:GetHealth(),bot:GetMana()))
    end
end
