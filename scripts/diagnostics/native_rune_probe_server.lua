-- Controlled API capability test only; never part of graded Bot behavior.
local mode=GameRules:GetGameModeEntity()
assert(mode~=nil,"missing native game mode")
print("[XY rune-probe-server] armed targetGameSeconds=121 north=-1640,1112 south=1180,-1216")
mode:SetContextThink("xy_rune_api_probe_r381",function()
    local t=GameRules:GetDOTATime(false,false)
    if t<121 then return 0.03 end
    for _,hero in pairs(HeroList:GetAllHeroes()) do
        if hero:GetTeamNumber()==2 and hero:GetPlayerOwnerID()==0 then
            if not hero:IsAlive() then print("[XY rune-probe-server] failed actor-dead");return nil end
            local old=hero:GetAbsOrigin()
            hero:Stop()
            FindClearSpaceForUnit(hero,Vector(1180,-1216,57.302),true)
            hero:SetHealth(hero:GetMaxHealth())
            hero:SetMana(hero:GetMaxMana())
            AddFOWViewer(2,Vector(-1640,1112,41.302),500,60,false)
            AddFOWViewer(2,Vector(1180,-1216,57.302),500,60,false)
            print(string.format("[XY rune-probe-server] t=%.3f setup-complete actor=%d name=%s old=%.2f,%.2f new=%.2f,%.2f",
                t,hero:GetPlayerOwnerID(),hero:GetUnitName(),old.x,old.y,hero:GetAbsOrigin().x,hero:GetAbsOrigin().y))
            return nil
        end
    end
    print("[XY rune-probe-server] failed actor-missing")
    return nil
end,0)
