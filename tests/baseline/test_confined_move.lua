-- R491, 752.333 onward. Replay positions, HP and unchanged attack timestamp.
-- Mode and move action are sampled in the client log. Routes are synthetic.
local scene=dofile("tests/baseline/opening_trade_fixture.lua")
local frames={{-3880,5002,962},{-3948,4939,943},{-3880,4974,884},
    {-3948,4977,845},{-4033,5071,831},{-3964,5015,760},{-3825,4936,730}}
local passed,failed=0,0
local function sample(s,i)
    local b=s.bot.v
    s.clock=751.333+i;s.game=s.clock+154.9
    b.x,b.y,b.hp=unpack(frames[i])
end
local function check(label,fn)
    local s=scene()
    s.env.BOT_ACTION_TYPE_IDLE=1
    s.enemies={}
    local b=s.bot.v
    b.name,b.action,b.mode,b.last,b.maxhp="npc_dota_hero_skeleton_king",2,19,904.2001,1290
    local ok,msg=pcall(fn,s,b)
    if ok then passed=passed+1 else failed=failed+1;print(label,msg)end
end
local function ready(s)
    for i=1,5 do sample(s,i);assert(s.roam.GetDesire()~=1.1)end
    sample(s,6);assert(s.roam.GetDesire()==1.1)
end
check("R491 one order, bounded hold and release",function(s,b)
    ready(s);b.mode=16;s.roam.OnStart();s.roam.Think()
    local m=s.movements()
    assert(#m==1 and m[1].x<b.x)
    s.clock=s.clock+.3
    assert(s.roam.GetDesire()==1.1);s.roam.Think()
    assert(#s.movements()==1)
    s.clock=s.clock+.6;b.x=m[1].x+50
    assert(s.roam.GetDesire()~=1.1)
end)
check("cleared movement on mode entry",function(s,b)
    ready(s);b.mode=16;b.action=1;s.clock=s.clock+.033
    s.roam.OnStart();s.roam.Think();assert(#s.movements()==1)
end)
check("visible threat behind does not veto escape",function(s,b)
    ready(s);s.enemies={s.unit{team=3,hero=true,x=b.x+150,y=b.y}}
    s.roam.Think();assert(#s.movements()==1)
end)
check("new cast releases submitted exit",function(s,b)
    ready(s);s.roam.Think();s.clock=s.clock+.2
    s.bot.IsChanneling=function()return true end
    assert(s.roam.GetDesire()~=1.1 and #s.movements()==1)
end)
check("timeout under blocked path",function(s,b)
    ready(s);s.roam.Think();s.clock=s.clock+4
    assert(#s.movements()==1 and s.roam.GetDesire()~=1.1)
end)
for _,entry in ipairs({
    {"progress",function(s,b,i)b.x=b.x-200*i end},
    {"kite",function(s,b,i)b.last=b.last+i end},
    {"low cost",function(s,b,i)b.hp=950-i end},
    {"one hit",function(s,b,i)b.hp=i==1 and 950 or 600 end},
    {"no continuous observations",function(s,b,i)s.clock=s.clock+i end},
    {"laning",function(s,b,i)s.clock=s.clock-300 end},
    {"already retreating",function(s,b,i)b.mode=s.env.BOT_MODE_RETREAT end},
    {"other hero, healthy",function(s,b)b.name="npc_dota_hero_sniper";b.hp=900 end}
}) do
    check(entry[1],function(s,b)
        for i=1,#frames do sample(s,i);entry[2](s,b,i)
            local _,r=s.x.RetreatDecision(false)
            assert(not (r and r.laneExit and r.laneExit.reason=="confined-move"))
        end
    end)
end
for _,entry in ipairs({
    {"windup",function(s,b)b.activity=s.env.ACTIVITY_ATTACK end},
    {"attack landed",function(s,b)b.last=909 end},
    {"other action",function(s,b)b.action=4 end},
    {"queued order",function(s,b)b.queued=1 end},
    {"teleport",function(s,b)b.modifiers={modifier_teleporting=true}end},
    {"casting",function(s)s.bot.IsCastingAbility=function()return true end end},
    {"channel",function(s)s.bot.IsChanneling=function()return true end end},
    {"root",function(s,b)b.rooted=true end},
    {"recovered",function(s,b)b.hp=1050 end},
    {"displaced",function(s,b)b.x=b.x-400 end},
    {"blocked",function(s)s.env.IsLocationPassable=function()return false end end},
    {"fountain",function(s,b)b.fountain=150 end},
    {"enemy in first step",function(s,b)s.enemies={s.unit{team=3,hero=true,x=b.x-120,y=b.y}}end},
    {"enemy ahead",function(s,b)s.enemies={s.unit{team=3,hero=true,x=b.x-400,y=b.y}}end},
    {"tower ahead",function(s,b)s.towers={s.unit{team=3,tower=true,x=b.x-800,y=b.y,range=700}}end},
    {"dead",function(s,b)b.dead=true end}
}) do
    check(entry[1].." before dispatch",function(s,b)
        ready(s);entry[2](s,b);s.clock=s.clock+.033
        s.roam.Think();assert(#s.movements()==0)
    end)
end
print(string.format("Confined movement: %d passed, %d failed",passed,failed))
assert(failed==0)
