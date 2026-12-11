local scene=dofile('tests/baseline/fixture.lua')
return function()
    local s = scene()
    s.actualGeometryToward = s.j.GetLocationTowardDistanceLocation
    s.clock = 400
    s.env.LANE_TOP, s.env.LANE_MID, s.env.LANE_BOT = 1, 2, 3
    s.env.BOT_MODE_TEAM_ROAM, s.env.BOT_MODE_EVASIVE_MANEUVERS = 16, 17
    s.env.BOT_ACTION_TYPE_MOVE_TO = 2
    s.env.ACTIVITY_ATTACK, s.env.ACTIVITY_ATTACK2 = 1503, 1504
    s.env.IsLocationPassable = function() return true end
    s.env.GetAmountAlongLane = function() return {distance=0} end
    s.j.GetTeamFountain = function() return {x=-6000,y=0} end
    s.j.GetLocationTowardDistanceLocation = function(bot, _, step)
        return {x=bot:GetLocation().x-step,y=bot:GetLocation().y}
    end
    s.bot.GetAssignedLane = function() return 3 end
    s.bot.v.hp, s.bot.v.maxhp, s.bot.v.fountain = 509, 1010, 6000
    s.bot.v.recentDamage = true
    s.enemies = {s.unit {hero=true, team=3, x=200, range=200, damage=76, interval=1.1}}
    s.nearby = {s.unit {pid=-1, x=160}}
    s.x.SupportFindTarget = function() return nil,0 end
    s.x.CarryFindTarget = function() return nil,0 end
    s.x.ShouldAttackTowerCreep = function() return 0,nil end
    local function movements()
        local out = {}
        for _, call in ipairs(s.actions) do if call[1]=='move' then out[#out+1]=call[2] end end
        return out
    end
    s.movements = movements
    return s
end
