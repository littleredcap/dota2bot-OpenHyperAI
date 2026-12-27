-- R488, 11:41.1 to 11:44.3. Observed actor HP, distance and target HP.
-- Synthetic attack statistics exercise the existing three-second damage model.
local opening=dofile("tests/baseline/opening_trade_fixture.lua")
local function scene()
    local s=opening()
    s.clock,s.game=701.1,857.33
    s.env.BOT_ACTION_TYPE_ATTACK=4
    s.enemies={}
    local b=s.bot.v
    b.hp,b.maxhp,b.x,b.move,b.range=202,1330,0,350,150
    b.action,b.mode=2,s.env.BOT_MODE_RETREAT
    local g=s.unit{name="npc_dota_warlock_golem",team=3,x=225,range=225,hp=1479,
        attackTarget=s.bot,move=320,damage=78,interval=1,point=.15}
    s.g=g;s.attackers={g}
    s.arm=function()
        local emergency,risk=s.j.ShouldDisengageLane(s.bot)
        assert(emergency and risk.lethalMinionSources[g],"initial threat not confirmed")
        s.j.NoteLaneRetreatSubmission(s.bot,{x=-600,y=0},risk)
        s.clock=703.967
        b.hp,b.mode,b.action,b.target=86,s.env.BOT_MODE_ATTACK,4,g
        g.v.attackTarget,g.v.x=nil,325
    end
    return s
end
local passed,failed=0,0
local function test(label,fn)
    local s=scene()
    local ok,err=pcall(fn,s,s.bot.v,s.g.v)
    if not ok then failed=failed+1;print(label,err) else passed=passed+1 end
end
test("abort a lethal return, then move through TeamRoam",function(s,b)
    s.arm()
    assert(s.roam.GetDesire()==1.25)
    b.mode=s.env.BOT_MODE_TEAM_ROAM;b.target=nil;b.action=2
    s.clock=704.0
    s.roam.Think()
    assert(#s.movements()==1 and s.movements()[1].x<0)
end)
test("no qualifying withdrawal",function(s,b,g)
    s.clock=703.967;b.hp=86;b.mode=s.env.BOT_MODE_ATTACK;b.action=4;b.target=s.g;g.attackTarget=nil
    assert(not s.j.ShouldDisengageLane(s.bot))
end)
test("independent of hero and summon name",function(s,b,g)
    b.name="npc_dota_hero_dragon_knight";g.name="npc_dota_beastmaster_boar"
    s.arm();assert(s.j.ShouldDisengageLane(s.bot))
end)
test("mode changes within one tick",function(s,b)
    s.arm();b.mode=s.env.BOT_MODE_RETREAT
    assert(not s.j.ShouldDisengageLane(s.bot))
    b.mode=s.env.BOT_MODE_ATTACK
    assert(s.j.ShouldDisengageLane(s.bot))
end)
test("no refresh from polls or preventive move",function(s)
    s.arm()
    local unsafe,r=s.j.ShouldDisengageLane(s.bot)
    assert(unsafe)
    s.j.NoteLaneRetreatSubmission(s.bot,{x=-600,y=0},r)
    s.clock=704.11
    assert(not s.j.ShouldDisengageLane(s.bot))
end)
local cases={
    {"out of vision",function(s,b,g) g.hidden=true end},
    {"dead summon",function(s,b,g) g.dead=true end},
    {"current friendly",function(s,b,g) g.team=2 end},
    {"different target",function(s,b) b.target=s.unit{name=s.g.v.name,team=3,x=325,hp=1479}end},
    {"no current target",function(s,b)b.target=nil end},
    {"has a different live attack",function(s,b)b.attackTarget=s.nearby[1]end},
    {"now healthy",function(s,b)b.hp=800 end},
    {"no longer lethal",function(s,b,g)g.damage=10 end},
    {"instant finish",function(s,b,g)g.hp=1 end},
    {"ranged already in reach",function(s,b)b.range=600 end},
    {"no attack command",function(s,b)b.action=2 end},
    {"not initiating pursuit",function(s,b)b.mode=s.env.BOT_MODE_RETREAT end},
    {"in cast",function(s,b)b.casting=true end},
    {"not a melee threat to approach",function(s,b,g)g.range=50;b.range=180 end},
    {"time reversal",function(s)s.clock=700 end},
    {"expired",function(s)s.clock=704.2 end},
    {"death resets withdrawal",function(s,b)b.dead=true;s.j.ShouldDisengageLane(s.bot);b.dead=false end},
}
for _,case in ipairs(cases) do
    test(case[1],function(s,b,g)
        s.arm();case[2](s,b,g)
        assert(not s.j.ShouldDisengageLane(s.bot))
    end)
end
test("lost sight before dispatch",function(s,b,g)
    s.arm();assert(s.roam.GetDesire()==1.25)
    s.clock=704;b.target=nil;b.mode=s.env.BOT_MODE_TEAM_ROAM;g.hidden=true
    s.roam.Think();assert(#s.movements()==0)
end)
test("safe finish before dispatch",function(s,b,g)
    s.arm();assert(s.roam.GetDesire()==1.25)
    s.clock=704;b.target=nil;b.mode=s.env.BOT_MODE_TEAM_ROAM;g.hp=1
    s.roam.Think();assert(#s.movements()==0)
end)
print(string.format("Summon withdrawal: %d passed, %d failed",passed,failed))
assert(failed==0)
