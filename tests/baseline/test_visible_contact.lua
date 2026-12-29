-- Positions and HP from Radiant visible-state frames. Orders, route geometry,
-- enemy handles and windup are fixtures, not claims about individual ticks.
local scene=dofile("tests/baseline/opening_trade_fixture.lua")
local passed,failed=0,0
local function setup()
    local s=scene()
    local e,b=s.env,s.bot.v
    e.TEAM_DIRE=3
    e.BOT_MODE_RETREAT,e.BOT_MODE_ATTACK,e.BOT_MODE_PUSH_TOWER_TOP=4,2,8
    e.BOT_ACTION_TYPE_ATTACK=4
    s.clock=1731.7
    b.x,b.y,b.hp,b.maxhp,b.mode,b.action=2666,5442,3011,3100,2,4
    s.j.GetTeamFountain=function()return {x=-7175,y=-6670}end
    s.nearby={}
    s.members={s.bot}
    local function hero(p,team,id)
        return s.unit{hero=true,team=team,pid=id,x=p[1],y=p[2],hp=p[3]}
    end
    function s.place(allies,enemies)
        s.members,s.allies,s.enemies={s.bot},{},{}
        for i,p in ipairs(allies)do
            local h=hero(p,2,i)
            s.members[i+1]=h
            if e.GetUnitToUnitDistance(s.bot,h)<=1200 then table.insert(s.allies,h)end
        end
        for i,p in ipairs(enemies)do s.enemies[i]=hero(p,3,4+i) end
        b.target=s.enemies[1]
    end
    s.place({{2640,5335,1632},{2331,5693,1521},{2910,2907,2220}},
        {{2800,5435,1470},{3961,5678,1480},{3953,5774,2130},{3684,5667,1260},{3625,5557,1420}})
    e.GetTeamPlayers=function(team)return team==2 and {0,1,2,3,4} or {5,6,7,8,9}end
    e.IsHeroAlive=function(id)return id>=5 or s.members[id+1]~=nil end
    e.GetTeamMember=function(i)return s.members[i]end
    return s
end
local function check(k,fn)
    local ok,err=pcall(fn,setup())
    if ok then passed=passed+1 else failed=failed+1;print(k,err) end
end
local function selectExit(s)
    assert(s.roam.GetDesire()==1.1,"no contact withdrawal")
    assert(#s.actions==0)
    s.bot.v.mode=16
    s.roam.OnStart()
end
local function take(s)
    selectExit(s)
    s.roam.Think()
    local p=s.movements()[1]
    assert(p and p.x<s.bot.v.x and p.y<s.bot.v.y)
    assert(#s.actions==2 and s.actions[1][1]=="target" and s.actions[1][2]==nil)
    s.bot.v.action=2
    s.clock=s.clock+.05
    s.roam.Think()
    assert(#s.actions==2,"reissued a leg")
end
check("R523 28:51.7 visible 3 vs 5 before first death",take)
check("R524 34:57 visible 2 vs 4",function(s)
    s.clock=2097
    s.bot.v.x,s.bot.v.y=2072,4741
    s.place({{1478,4785,2007},{-2318,-3895,2415},{-4901,114,1751},{6385,-1216,1540}},
        {{2127,5055,2237},{2815,5410,325},{2870,5438,468},{2429,5164,1572},{4163,5829,2555}})
    take(s)
end)
check("R524 36:05 visible 1 vs 3",function(s)
    s.bot.v.x,s.bot.v.y=6022,-627
    s.place({{-1125,4553,935}},{{5350,-110,1683},{6012,421,872},{6060,917,1290}})
    take(s)
end)
check("R525 26:29.6 two supports on tower, crowd still concealed",function(s)
    s.bot.v.x,s.bot.v.y,s.bot.v.mode=2775,5785,8
    s.place({{2764,5731,1540}},{{2603,4567,1320},{2597,5511,1550}})
    assert(not select(2,s.x.RetreatDecision()))
end)
check("R523 29:53 reinforcements at 1721",function(s)
    s.place({{2666,3721,1440}},{{2800,5435,1470},{3961,5678,1480},{3953,5774,2130}})
    assert(not select(2,s.x.RetreatDecision()))
end)
check("R525 34:41 take objective with sufficient cover",function(s)
    s.enemies={}
    assert(not select(2,s.x.RetreatDecision()))
end)
check("fresh mode without handoff",function(s)
    s.bot.v.mode=16
    s.roam.Think()
    assert(#s.movements()==0)
end)
check("ignore duplicate and invisible records",function(s)
    s.enemies[5].v.hidden=true
    s.enemies[5].GetLocation=function()error("queried fog")end
    s.enemies[6]=s.enemies[1]
    assert(not select(2,s.x.RetreatDecision()))
end)
check("teammate illusion alone gives no cover",function(s)
    local h=s.unit{hero=true,x=2699,y=5440,pid=3,illusion=true}
    table.insert(s.allies,h)
    take(s)
end)
check("new target before next step",function(s)
    take(s)
    s.clock=s.clock+1
    s.bot.v.target=s.enemies[1]
    s.enemies[1].v.hp=10
    s.roam.Think()
    assert(#s.movements()==1)
end)
check("balanced fight after first move",function(s)
    take(s)
    s.enemies[1].v.dead=true
    s.clock=s.clock+.2
    assert(not select(2,s.x.RetreatDecision()))
end)
check("no stale action after mode end",function(s)
    take(s)
    s.roam.OnEnd()
    assert(not select(2,s.x.RetreatDecision()))
end)
check("queued movement not yet reflected in action label",function(s)
    selectExit(s)
    s.roam.Think()
    s.clock=s.clock+.03
    s.roam.Think()
    assert(#s.movements()==1)
end)
check("stale pending choice never starts a step",function(s)
    selectExit(s)
    s.clock=s.clock+.2
    s.roam.Think()
    assert(#s.actions==0)
end)
check("same selection queried twice",function(s)
    selectExit(s)
    assert(s.roam.GetDesire()==1.1)
    s.roam.Think()
    assert(#s.movements()==1)
end)
check("continued enemy pressure after a step",function(s)
    take(s)
    s.bot.v.x,s.bot.v.y=s.bot.v.x-340,s.bot.v.y-460
    s.clock=s.clock+.5
    s.members[4].v.y=1000
    for _,h in ipairs(s.enemies)do h.v.x,h.v.y=h.v.x-340,h.v.y-460 end
    s.roam.Think()
    assert(#s.movements()==2)
end)
check("stop when our step reaches reinforcement",function(s)
    take(s)
    s.bot.v.x,s.bot.v.y=s.bot.v.x-340,s.bot.v.y-460
    s.clock=s.clock+.5
    for _,h in ipairs(s.enemies)do h.v.x,h.v.y=h.v.x-340,h.v.y-460 end
    assert(not select(2,s.x.RetreatDecision()))
end)
check("no stale movement when the threat changes side",function(s)
    take(s)
    for _,h in ipairs(s.enemies)do
        h.v.x,h.v.y=s.bot.v.x-400,s.bot.v.y-400
    end
    s.clock=s.clock+.3
    assert(not select(2,s.x.RetreatDecision()))
end)
check("do not chase fog with saved group",function(s)
    take(s)
    for _,u in ipairs(s.enemies)do u.v.hidden=true;u.GetLocation=function()error("fog")end end
    assert(not select(2,s.x.RetreatDecision()))
end)
check("withdrawal after attack completes",function(s)
    s.bot.v.activity=1503
    s.bot.v.cycle=.01
    assert(not select(2,s.x.RetreatDecision()))
    s.bot.v.cycle=.94
    take(s)
end)
check("clearance via alternate route",function(s)
    s.env.IsLocationPassable=function(pt)return pt.x>=2500 or pt.y>=5200 end
    selectExit(s)
    s.roam.Think()
    local pt=s.movements()[1]
    assert(pt and s.env.IsLocationPassable(pt))
end)
check("R525 29:31 full team, all five enemy heroes",function(s)
    s.members[4].v.y=4500
    s.members[5]=s.unit{hero=true,pid=4,x=2670,y=5500}
    assert(not select(2,s.x.RetreatDecision()))
end)
check("enemy transfer during mode switch",function(s)
    selectExit(s)
    s.enemies[4].v.x,s.enemies[4].v.y=5000,2500
    s.roam.Think()
    assert(#s.movements()==0)
end)
local changes={
    {"reinforcement",function(s)s.members[4].v.y=4000 end},
    {"newly alive",function(s)s.members[5]=s.unit{hero=true,pid=4,x=2600,y=5500}end},
    {"unknown live position",function(s)s.env.IsHeroAlive=function()return true end end},
    {"unknown roster",function(s)s.env.GetTeamPlayers=function()return {}end end},
    {"enemy blinked out",function(s)s.enemies[1].v.x=5150 end},
    {"enemy gone",function(s)s.enemies[2].v.hidden=true end},
    {"enemy died",function(s)s.enemies[4].v.dead=true end},
    {"illusion",function(s)s.enemies[1].v.illusion=true end},
    {"double",function(s)s.enemies[2].v.pid=5 end},
    {"invulnerable",function(s)s.enemies[2].v.invulnerable=true end},
    {"same side",function(s)s.enemies[2].v.team=2 end},
    {"queued",function(s)s.bot.v.queued=1 end},
    {"windup",function(s)s.bot.v.activity=1503;s.bot.v.cycle=.1 end},
    {"teleport",function(s)s.bot.v.modifiers={modifier_teleporting=true}end},
    {"casting",function(s)s.bot.v.casting=true end},
    {"channel",function(s)s.bot.v.channel=true end},
    {"root",function(s)s.bot.v.rooted=true end},
    {"stun",function(s)s.bot.v.stunned=true end},
    {"retreat",function(s)s.bot.v.mode=4 end},
    {"evade",function(s)s.bot.v.mode=17 end},
    {"push",function(s)s.bot.v.mode=8 end},
    {"blocked",function(s)s.env.IsLocationPassable=function()return false end end},
    {"tower blocks retreat",function(s)s.towers={s.unit{x=2510,y=5280,range=700}}end},
    {"finish hero",function(s)s.enemies[1].v.hp=20 end},
    {"finish building",function(s)s.bot.v.attackTarget=s.unit{building=true,team=3,x=2700,y=5435,hp=30}end},
    {"home side",function(s)
        for _,u in ipairs(s.enemies)do u.v.x,u.v.y=-u.v.x,-u.v.y end
        for _,u in ipairs(s.members)do u.v.x,u.v.y=-u.v.x,-u.v.y end
    end}
}
for _,change in ipairs(changes)do
    check("decline "..change[1],function(s)
        change[2](s)
        assert(not select(2,s.x.RetreatDecision()))
    end)
    check("release "..change[1],function(s)
        selectExit(s)
        change[2](s)
        s.roam.Think()
        assert(#s.actions==0)
    end)
end
print(string.format("Visible contact: %d passed, %d failed",passed,failed))
assert(failed==0)
