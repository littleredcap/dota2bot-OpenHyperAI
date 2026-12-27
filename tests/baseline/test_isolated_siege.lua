-- R486 14:58.1. Actual position/health/tower, synthetic visible damage
-- split. The replay did not capture the Lua attack handle after 10:15.
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local function scene()
    local s=opening()
    s.clock,s.game=898.1,1053
    local b=s.bot.v
    b.name="npc_dota_hero_sniper"
    b.x,b.y,b.hp,b.maxhp,b.range,b.damage=616,245,556,1280,850,92
    b.action,b.mode,b.interval,b.towerAge=4,16,0.72,0.3
    s.bot.GetAssignedLane=function()return 2 end
    s.env.BOT_ACTION_TYPE_ATTACK=4
    s.tower=s.unit{building=true,tower=true,team=3,x=832,y=848,hp=357,range=700,
        interval=.82,point=.1,damage=46,attackTarget=s.bot,multiplier=.27}
    b.attackTarget=s.tower
    b.target=s.nearby[1]
    s.towers={s.tower}
    s.enemy=s.unit{hero=true,team=3,x=1170,y=490,hp=1200,range=650,
        attackTarget=s.bot,damage=115,interval=1.1,point=.2}
    s.enemies={s.enemy}
    return s
end
local passed,failed=0,0
local function test(label,fn)
    local ok,err=pcall(fn,scene())
    if ok then passed=passed+1 else failed=failed+1;print(label,err) end
end
test("R486 isolated, real budget and move",function(s)
    assert(s.roam.GetDesire()==1.25)
    s.roam.Think()
    assert(#s.movements()==1 and s.movements()[1].x<616)
end)
test("selection survives cleared attack",function(s)
    assert(s.roam.GetDesire()==1.25)
    s.clock=898.133;s.bot.v.attackTarget=nil
    s.roam.Think()
    assert(#s.movements()==1)
end)
local cases={
    {"healthy first contact",function(s)s.bot.v.hp=1280 end},
    {"tower changes target",function(s)s.tower.v.attackTarget=s.nearby[1] end},
    {"last projectile only",function(s)s.tower.v.attackTarget=nil end},
    {"no recent focus",function(s)s.bot.v.towerAge=nil end},
    {"no hero follow-up",function(s)s.enemies={} end},
    {"tower out of vision",function(s)s.tower.v.hidden=true end},
    {"tower finish",function(s)s.tower.v.hp=20 end},
    {"hero attack",function(s)s.bot.v.attackTarget=s.enemy end},
    {"creep attack",function(s)s.bot.v.attackTarget=s.nearby[1] end},
    {"R486 coordinated tier two",function(s)s.allies={s.unit{hero=true,pid=2}} end},
    {"queued cast",function(s)s.bot.v.queued=1 end},
    {"root",function(s)s.bot.v.rooted=true end},
    {"lost tower range",function(s)s.bot.v.x=0 end},
    {"channel",function(s)s.bot.IsChanneling=function()return true end end},
    {"TP",function(s)s.bot.v.modifiers={modifier_teleporting=true}end},
    {"unwalkable",function(s)s.env.IsLocationPassable=function()return false end end},
    {"wrong direction",function(s)s.j.GetLocationTowardDistanceLocation=function()return {x=832,y=848} end end},
}
for _,row in ipairs(cases) do
    test(row[1],function(s)
        row[2](s)
        assert(s.roam.GetDesire()~=1.25)
    end)
    test(row[1].." changes before Think",function(s)
        assert(s.roam.GetDesire()==1.25)
        row[2](s);s.clock=898.133;s.roam.Think()
        assert(#s.movements()==0)
    end)
end
test("non-sniper plus own illusion",function(s)
    s.bot.v.name='npc_dota_hero_shadow_shaman'
    s.allies={s.bot,s.unit{hero=true,pid=3,illusion=true}}
    assert(s.roam.GetDesire()==1.25)
    s.roam.Think()
    assert(#s.movements()==1)
end)
test("expired handoff",function(s)
    assert(s.roam.GetDesire()==1.25)
    s.clock=898.4;s.bot.v.attackTarget=nil;s.roam.Think()
    assert(#s.movements()==0)
end)
print(string.format("Isolated siege: %d passed, %d failed",passed,failed))
assert(failed==0)
