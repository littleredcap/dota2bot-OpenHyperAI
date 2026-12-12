-- Diagnostic injection only. Insert after the existing local bot=GetBot().
local xyProbeSubmitted,xyProbeTraceAt=false,nil
local function xyProbeActive()
    local t=DotaTime()
    return t>=121 and t<175 and GetTeam()==TEAM_RADIANT
        and type(bot.GetPlayerID)=="function" and bot:GetPlayerID()==0
end
local function xyProbeThink()
    local t=DotaTime()
    local south=GetRuneSpawnLocation(RUNE_POWERUP_2)
    local north=GetRuneSpawnLocation(RUNE_POWERUP_1)
    local ds=GetUnitToLocationDistance(bot,south)
    local dn=GetUnitToLocationDistance(bot,north)
    local ns,ss=GetRuneStatus(RUNE_POWERUP_1),GetRuneStatus(RUNE_POWERUP_2)
    if not xyProbeSubmitted and ds<=64 and ns==RUNE_STATUS_AVAILABLE and ss==RUNE_STATUS_AVAILABLE then
        local here=bot:GetLocation()
        print(string.format("[XY rune-api-probe] t=%.3f event=before actor=%d argument=%d northStatus=%d southStatus=%d northDistance=%.2f southDistance=%.2f action=%s queued=%d pos=%.3f,%.3f",
            t,bot:GetPlayerID(),RUNE_POWERUP_2,ns,ss,dn,ds,tostring(bot:GetCurrentActionType()),bot:NumQueuedActions(),here.x,here.y))
        bot:Action_PickUpRune(RUNE_POWERUP_2)
        xyProbeSubmitted=true
        print(string.format("[XY rune-api-probe] t=%.3f event=after action=%s queued=%d",t,tostring(bot:GetCurrentActionType()),bot:NumQueuedActions()))
    end
    if not xyProbeTraceAt or t-xyProbeTraceAt>=0.25 then
        xyProbeTraceAt=t
        local here=bot:GetLocation()
        print(string.format("[XY rune-api-probe] t=%.3f event=observe issued=%s northStatus=%d southStatus=%d northDistance=%.2f southDistance=%.2f action=%s queued=%d pos=%.3f,%.3f hp=%d mana=%.1f",
            t,tostring(xyProbeSubmitted),ns,ss,dn,ds,tostring(bot:GetCurrentActionType()),bot:NumQueuedActions(),here.x,here.y,bot:GetHealth(),bot:GetMana()))
    end
end
