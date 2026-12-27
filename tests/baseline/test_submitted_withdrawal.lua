-- R490. Times, HP and displacement come from the movement and admission logs.
-- Synthetic attack stats cross the lethal boundary without a mode override.
local opening=dofile("tests/baseline/opening_trade_fixture.lua")
local passed,failed=0,0
local function scene()
    local s=opening()
    s.clock,s.game=655.167,811.3
    local b=s.bot.v
    b.hp,b.maxhp,b.move,b.regen,b.x,b.y=371,1190,355,7,0,0
    b.action,b.mode,b.activity=2,1,1502
    s.nearby={}
    local enemy=s.enemies[1].v
    enemy.x,enemy.range,enemy.damage,enemy.interval,enemy.point=450,600,175,1,.3
    return s
end
local function issue(s)
    local b=s.bot.v
    assert(s.roam.GetDesire()==1.25,"missing emergency bid")
    assert(not s.bot.publicLaneRetreat and #s.actions==0)
    b.mode=s.env.BOT_MODE_TEAM_ROAM
    s.roam.Think()
    assert(#s.movements()==1 and s.movements()[1].x==-600,"move was not issued")
    s.clock=655.4
    b.hp,b.x=373,-47
    s.enemies[1].v.damage=131
end
local function test(name,fn)
    local s=scene()
    local ok,err=pcall(fn,s,s.bot.v,s.enemies[1].v)
    if ok then passed=passed+1 else failed=failed+1;print(name,err) end
end
test("47 units of progress do not discharge a lethal withdrawal",function(s,b)
    issue(s)
    local emergency,r=s.j.ShouldDisengageLane(s.bot)
    assert(not emergency and r.damage==393,"expected momentary clearance")
    assert(r.laneExit and r.laneExit.destination.x==-600,"released at risk boundary")
    assert(s.roam.GetDesire()==1.1)
    local deadline=s.bot.publicLaneRetreat.deadline
    s.roam.Think()
    assert(s.bot.publicLaneRetreat.deadline==deadline)
    assert(s.movements()[#s.movements()].x==-600)
end)
test("other side, other hero",function(s,b)
    function s.bot:GetAssignedLane() return 1 end
    b.name="npc_dota_hero_dragon_knight"
    issue(s)
    assert(s.roam.GetDesire()==1.1 and s.bot.publicLaneRetreat.lane==1)
end)
test("same deadline on a new danger sample",function(s,b,g)
    issue(s)
    local leg=assert(s.bot.publicLaneRetreat)
    local deadline=leg.deadline
    g.damage=180
    s.clock=655.733
    assert(s.roam.GetDesire()==1.25);s.roam.Think()
    assert(s.bot.publicLaneRetreat==leg and leg.deadline==deadline)
end)
test("no new leg on a desire query",function(s)
    assert(s.roam.GetDesire()==1.25 and not s.bot.publicLaneRetreat)
end)
test("arrival ends commitment even at low reserve",function(s,b)
    issue(s);b.x=-575
    local _,r=s.j.ShouldDisengageLane(s.bot)
    assert(not r.laneExit and not s.bot.publicLaneRetreat)
end)
test("expired leg cannot keep renewing",function(s)
    issue(s);s.clock=659
    local _,r=s.j.ShouldDisengageLane(s.bot)
    assert(not r.laneExit and not s.bot.publicLaneRetreat)
end)
test("safe shot releases early",function(s,b,g)
    issue(s);b.hp=1150
    s.j.HasLaningCreepShot=function()return true end
    local _,r=s.j.ShouldDisengageLane(s.bot)
    assert(not s.bot.publicLaneRetreat and not r.laneExit)
end)
test("recovery frees a safe return",function(s,b,g)
    issue(s);b.hp=1150;g.damage=5
    local _,r=s.j.ShouldDisengageLane(s.bot)
    assert(not s.bot.publicLaneRetreat and not r.laneExit)
end)
test("death releases",function(s,b)
    issue(s);b.dead=true;s.j.ShouldDisengageLane(s.bot)
    assert(not s.bot.publicLaneRetreat)
end)
test("lane change releases",function(s)
    issue(s);function s.bot:GetAssignedLane() return 2 end
    s.j.ShouldDisengageLane(s.bot);assert(not s.bot.publicLaneRetreat)
end)
test("mid is unaffected",function(s)
    function s.bot:GetAssignedLane()return 2 end
    issue(s);assert(not s.bot.publicLaneRetreat)
end)
test("nonlethal and nonhero bids cannot start a leg",function(s)
    for _,r in ipairs({{lethal=true,disengage=true,heroDamage=0},
        {lethal=false,disengage=true,heroDamage=200},{heroDamage=400,lethal=true,disengage=false}}) do
        s.j.NoteLaneRetreatSubmission(s.bot,{x=-600,y=0},r)
        assert(not s.bot.publicLaneRetreat)
    end
end)
test("impassable destination is never retained",function(s)
    s.env.IsLocationPassable=function()return false end
    s.j.NoteLaneRetreatSubmission(s.bot,{x=-600,y=0},{lethal=true,disengage=true,heroDamage=420})
    assert(not s.bot.publicLaneRetreat)
end)
test("post-lane danger ends at the existing cutoff",function(s)
    issue(s);s.clock=720.1
    assert(not s.j.ShouldDisengageLane(s.bot) and not s.bot.publicLaneRetreat)
end)
test("no proactive admission after 600",function(s)
    for _,t in ipairs({600,610,701,720}) do
        s.clock=t
        assert(not s.j.RequiresLaneRetreatRoute(s.bot))
    end
end)
print(string.format("Submitted withdrawal: %d passed, %d failed",passed,failed))
assert(failed==0)
