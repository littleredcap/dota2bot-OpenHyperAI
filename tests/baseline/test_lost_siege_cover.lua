-- R521/R522 replay locations, synthetic frame transitions. The replay
-- does not expose the precise time Lua observed the death or the queue.
local scene=dofile("tests/baseline/opening_trade_fixture.lua")
local passed,failed=0,0
local function setup()
    local s=scene()
    local e,b=s.env,s.bot.v
    e.TEAM_DIRE=3
    e.BOT_MODE_RETREAT,e.BOT_MODE_ATTACK,e.BOT_MODE_PUSH_TOWER_BOT=4,2,10
    e.BOT_ACTION_TYPE_ATTACK=4
    s.enemies,s.nearby={},{}
    s.clock=1784.3
    b.x,b.y,b.hp,b.maxhp,b.mode,b.action=3472,2749,1440,1440,10,2
    s.friend=s.unit{hero=true,pid=1,x=5855,y=2980}
    s.live={[0]=true,[1]=true,[2]=true,[5]=true,[6]=true,[7]=true,[8]=true,[9]=true}
    e.GetTeamPlayers=function(team)return team==2 and {0,1,2,3,4} or {5,6,7,8,9} end
    e.IsHeroAlive=function(id)return s.live[id]==true end
    e.GetTeamMember=function(i)return i==1 and s.bot or i==2 and s.friend or nil end
    s.j.GetTeamFountain=function()return {x=-7175,y=-6670}end
    return s
end
local function fall(s,delay)
    assert(not select(2,s.x.RetreatDecision()))
    s.clock=s.clock+(delay or .3)
    s.live[1]=false
    s.friend.v.dead=true
end
local function check(name,fn)
    local ok,err=pcall(fn,setup())
    if ok then passed=passed+1 else failed=failed+1;print(name,err)end
end
local function take(s)
    assert(s.roam.GetDesire()==1.1,"no withdrawal selected")
    s.bot.v.mode=16
    s.roam.OnStart()
    s.roam.Think()
    local p=s.movements()[1]
    assert(p and p.x<s.bot.v.x and p.y<s.bot.v.y)
    assert(#s.actions==2 and s.actions[1][1]=="target" and s.actions[1][2]==nil)
end
check("R521 29:45 isolated push before a visible enemy arrives",function(s)
    fall(s);take(s)
    s.clock=s.clock+.03;s.roam.Think()
    assert(#s.movements()==1)
    s.bot.v.x,s.bot.v.y=3000,2390
    s.clock=s.clock+1.7
    s.roam.Think()
    assert(#s.movements()==2)
    s.clock=s.clock+8
    assert(not select(2,s.x.RetreatDecision()))
end)
check("R522 33:37 survivor after melee barracks",function(s)
    s.clock=2016.2
    local b=s.bot.v
    b.x,b.y,b.mode,b.action,b.hp=5818,2172,16,4,1385
    s.friend.v.x,s.friend.v.y=4863,3797
    s.live[2],s.live[8],s.live[9]=false,false,false
    fall(s);take(s)
end)
check("R520 opposite lane tower",function(s)
    s.bot.v.x,s.bot.v.y=6350,92
    s.friend.v.x,s.friend.v.y=2227,1452
    fall(s);assert(not select(2,s.x.RetreatDecision()))
end)
check("R522 upper lane counterkill with backup approaching",function(s)
    s.bot.v.x,s.bot.v.y=-84,4663
    s.friend.v.x,s.friend.v.y=33,5296
    fall(s);assert(not select(2,s.x.RetreatDecision()))
end)
check("R522 28:50 free farm while other lane collapses",function(s)
    s.bot.v.x,s.bot.v.y=6046,1295
    s.friend.v.x,s.friend.v.y=2973,2817
    fall(s);assert(not select(2,s.x.RetreatDecision()))
end)
check("no confirmed live position",function(s)
    s.live[1]=false
    assert(not select(2,s.x.RetreatDecision()))
end)
check("stale ally location",function(s)
    fall(s,2);assert(not select(2,s.x.RetreatDecision()))
end)
check("same player illusion is not support",function(s)
    s.allies={s.unit{hero=true,pid=2,illusion=true}}
    fall(s);take(s)
end)
check("blocked first choice",function(s)
    fall(s);s.env.IsLocationPassable=function(p)return p.y>2680 end
    local _,risk=s.x.RetreatDecision()
    assert(risk and risk.laneExit.destination.x<s.bot.v.x)
end)
local changes={
    {"revived",function(s)s.live[1]=true;s.friend.v.dead=false end},
    {"cover",function(s)s.allies={s.unit{hero=true,pid=2}}end},
    {"even trade",function(s)s.live[8],s.live[9]=false,false end},
    {"unknown lineup",function(s)s.env.GetTeamPlayers=function()return {}end end},
    {"new orders",function(s)s.bot.v.queued=1 end},
    {"windup",function(s)s.bot.v.activity=1503;s.bot.v.cycle=.1 end},
    {"teleport",function(s)s.bot.v.modifiers={modifier_teleporting=true}end},
    {"casting",function(s)s.bot.v.casting=true end},
    {"channel",function(s)s.bot.v.channel=true end},
    {"rooted",function(s)s.bot.v.rooted=true end},
    {"retreat",function(s)s.bot.v.mode=4 end},
    {"evasion",function(s)s.bot.v.mode=17 end},
    {"no path",function(s)s.env.IsLocationPassable=function()return false end end},
    {"finish tower",function(s)s.bot.v.attackTarget=s.unit{building=true,team=3,x=3510,y=2750,hp=25}end},
    {"finish hero",function(s)s.bot.v.target=s.unit{hero=true,team=3,x=3510,y=2750,hp=25}end},
    {"out of area",function(s)s.bot.v.x=150 end},
    {"expired",function(s)s.clock=s.clock+9 end},
}
for _,v in ipairs(changes) do
    check("decline "..v[1],function(s)
        fall(s);v[2](s)
        assert(not select(2,s.x.RetreatDecision()))
    end)
    check("release "..v[1],function(s)
        fall(s);assert(s.roam.GetDesire()==1.1)
        s.bot.v.mode=16;s.roam.OnStart()
        v[2](s);s.roam.Think()
        assert(#s.actions==0)
    end)
end
print(string.format("Lost siege cover: %d passed, %d failed",passed,failed))
assert(failed==0)
