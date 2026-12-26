local scene=dofile('tests/baseline/fixture.lua')
local s=scene();s.env.Think=nil;s.env.GetDesire=nil
setfenv(assert(loadfile(s.env.GetScriptDirectory()..'/mode_laning_generic.lua')),s.env)()
assert(s.env.Think==nil,'native Lane has no Lua movement/last-hit executor')
for _,v in ipairs({{-80,1,.268},{10,7,.268},{11,7,.446},{540,7,.446},{541,7,.369},{600,11,.369},{721,17,.228},{721,18,0}})do
    s.clock,s.bot.v.level=v[1],v[2]
    assert(s.env.GetDesire()==v[3],'unchanged native Lane priority boundary')
end
local passed,errors=9,{}
local function check(name,fn)
    local x=scene();local e,b=x.env,x.bot
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT,e.BOT_MODE_TEAM_ROAM=2,4,16
    e.LANE_TOP,e.LANE_MID,e.LANE_BOT=1,2,3
    e.ACTIVITY_ATTACK,e.ACTIVITY_ATTACK2=1503,1504
    e.BOT_ACTION_TYPE_MOVE_TO,e.BOT_ACTION_TYPE_ATTACK=2,4
    e.Think,e.GetDesire=nil,nil
    x.clock=285.433
    b.v.lane,b.v.mode,b.v.action,b.v.activity,b.v.level=3,2,4,1502,5
    x.victim=x.unit{hero=true,hp=14,team=3,x=13390,name='npc_dota_hero_shadow_shaman'}
    b.v.target=x.victim
    x.friendly={x.unit{x=1400,team=2}}
    setfenv(assert(loadfile(e.GetScriptDirectory()..'/mode_laning_generic.lua')),e)()
    local ok,why=pcall(function()
        fn(x,b,e)
        assert(#x.actions==0 and not e.Think,'bid changed orders or replaced native Lane')
    end)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why)end
end
check('R421 WK distant walk',function(x,b,e)
    assert(e.GetDesire()>1 and e.GetDesire()<1.1 and b:GetTarget()==x.victim)
end)
check('R421 SS moving with an enemy wave',function(x,b,e)
    b.v.range,b.v.lane,b.v.action=400,1,2
    x.friendly={};x.nearby={x.unit{x=500,team=3}}
    assert(e.GetDesire()>1)
end)
check('only the handoff can briefly bridge a released target',function(x,b,e)
    assert(e.GetDesire()>1)
    b.v.mode,b.v.target=1,nil
    x.clock=286;assert(e.GetDesire()>1)
    x.clock=286.8;assert(e.GetDesire()==.446)
end)
check('no bridge for a new creep shot',function(x,b,e)
    assert(e.GetDesire()>1)
    b.v.mode,b.v.target=1,x.friendly[1]
    assert(e.GetDesire()==.446)
end)
for name,edit in pairs({
    fog=function(x)x.victim.v.hidden=true;function x.victim:GetLocation()error('fog')end end,
    waveGone=function(x)x.friendly={}end,
    near=function(x)x.victim.v.x=1300 end,
    timely=function(x,b)x.victim.v.x=4500;b.v.move=450 end,
    mid=function(x,b)b.v.lane=2 end,
    queued=function(x,b)b.v.queued=1 end,
    cast=function(x,b)b.v.casting=true end,
    teleport=function(x,b)b.v.channel=true end,
    closeEnemy=function(x)x.enemies={x.unit{x=400,team=3,hero=true}}end,
    released=function(x,b)b.v.target=nil end,
    dead=function(x)x.victim.v.dead=true end,
    ally=function(x)x.victim.v.team=2 end,
    nonhero=function(x)x.victim.v.hero=false end,
    windup=function(x,b)b.v.activity=1503 end,
    firing=function(x,b)b.v.attackTarget=x.friendly[1]end,
    retreat=function(x,b)b.v.mode=4 end,
    roam=function(x,b)b.v.mode=16 end,
    lane=function(x,b)b.v.mode=1 end,
    idle=function(x,b)b.v.action=1 end,
})do check(name,function(x,b,e)edit(x,b);assert(e.GetDesire()==.446)end)end
check('ten minute boundary',function(x,b,e)x.clock=600;assert(e.GetDesire()==.369)end)
for _,msg in ipairs(errors)do io.stderr:write('FAIL '..msg..'\n')end
print(string.format('Native lane priority/ownership: %d passed, %d failed',passed,#errors))
assert(#errors==0)
