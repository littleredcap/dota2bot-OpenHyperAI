-- Compare the real GetDesire -> OnStart -> Think chain with and without
-- the survival diagnostic. R463/R466 clock, HP and budget are recorded;
-- unobserved status, path and shot inputs below are controlled alternatives.
local opening=dofile("tests/baseline/opening_trade_fixture.lua")
local observed=assert(arg[1],"diagnostic bot directory required")
local getenv=os.getenv
local function replay(path,trace,seed,change)
    os.getenv=function(k) if k=="COMPAT_BOTS" then return path end return getenv(k) end
    local s=opening()
    os.getenv=getenv
    local b,e=s.bot.v,s.env
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT=2,4
    e.BOT_ACTION_TYPE_NONE,e.BOT_ACTION_TYPE_IDLE,e.BOT_ACTION_TYPE_ATTACK=0,1,4
    e.BOT_MODE_PUSH_TOWER_TOP,e.BOT_MODE_PUSH_TOWER_MID,e.BOT_MODE_PUSH_TOWER_BOT=19,20,22
    s.bot.GetAssignedLane=function()return e.LANE_TOP end
    s.clock=seed.at
    b.name,b.range,b.mode,b.action,b.activity="npc_dota_hero_warlock",600,1,2,1502
    b.hp,b.maxhp,b.recentDamage=seed.hp,seed.maxhp,true
    s.enemies={s.unit{hero=true,team=3,pid=6,x=428,hp=900,damage=92,range=150},
               s.unit{hero=true,team=3,pid=7,x=542,hp=390,damage=82,range=150}}
    s.nearby={}
    local function risk(d)
        return {damage=d,heroDamage=d,disengage=false,heroThreatSources={
            [s.enemies[1]]=true,[s.enemies[2]]=true}}
    end
    s.risk=risk(seed.d)
    s.j.GetVisibleThreatBudget=function() return s.risk end
    -- The production trace calls extra engine methods. Isolate the new
    -- predicate markers, which must add none, even in the enabled case.
    s.j.TraceLaneSafety=function()end
    s.bot.xingyiLaneSafetyTrace=trace
    local reads={}
    for name,fn in pairs(s.bot) do
        if type(fn)=="function" then
            local key,saved=name,fn
            s.bot[key]=function(...) reads[#reads+1]=key;return saved(...) end
        end
    end
    assert(s.roam.GetDesire()==1.1 and #s.actions==0)
    assert(s.risk.laneExit.reason=="trade-survival-reserve")
    b.mode,b.action=16,1
    s.roam.OnStart()
    s.clock,b.hp,b.activity=seed.at+seed.delay,seed.live,seed.activity
    s.risk=risk(seed.budget)
    if change then change(s,b) end
    s.roam.Think()
    local moves=s.movements()
    local actions={}
    for _,a in ipairs(s.actions)do actions[#actions+1]=a[1] end
    local destination=moves[1] or {}
    local gate=s.risk.xyPursuitGate
    return table.concat(reads,","),table.concat(actions,","),destination.x,destination.y,gate,#moves
end
local cases={
    {"accepted"},
    {"action-locked",function(s,b)b.queued=1 end},
    {"action-locked",function(s,b)b.using=true end},
    {"action-locked",function(s,b)b.stunned=true end},
    {"rooted",function(s,b)b.rooted=true end},
    {"windup",function(s,b)b.activity=1503;b.cycle=0 end},
    {"ability",function(s,b)s.bot.GetCurrentActiveAbility=function()
        return {IsInAbilityPhase=function()return true end} end end},
    {"reserve-restored",function(s,b)b.hp=b.maxhp end},
    {"no-threat",function(s)s.risk.heroDamage=0 end},
    {"no-live-reason",function(s,b)b.recentDamage=false end},
    {"creep-shot",function(s)s.friendly={s.unit{pid=-1,team=2,hp=25,x=300}} end},
    {"creep-shot",function(s)s.nearby={s.unit{pid=-1,team=3,hp=25,x=300}} end},
    {"no-route",function(s)s.env.IsLocationPassable=function()return false end end},
    {"outside-window",function(s)s.clock=600 end},
    {"accepted",function(s)s.friendly={s.unit{pid=-1,team=2,hp=562,maxhp=562,x=540}} end},
    {"accepted",function(s)s.nearby={s.unit{pid=-1,team=3,hp=10,x=250,hidden=true}} end},
}
local count=0
for _,seed in ipairs({
    {at=571.400024,delay=.133362,hp=769,live=770,maxhp=880,d=509,budget=509,activity=1502},
    {at=566.866699,delay=.100037,hp=449,live=406,maxhp=860,d=206,budget=340,activity=1511}
})do
    for _,case in ipairs(cases) do
        for _,on in ipairs({false,true}) do
            local a,b,c,d,g,n=replay("bots",on,seed,case[2])
            local r,q,x,y,h,m=replay(observed,on,seed,case[2])
            assert(not g and a==r and b==q and c==x and d==y and n==m,case[1].." changed reads or actions")
            assert(m==(case[1]=="accepted" and 1 or 0),case[1].." moves="..m)
            assert(h==(on and "survival-"..case[1] or nil),case[1].." got "..tostring(h))
            count=count+1
        end
    end
end
print("Survival receipt diagnostics: "..count.." equivalent")
