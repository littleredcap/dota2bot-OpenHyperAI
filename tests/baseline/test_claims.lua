local scene=dofile('tests/baseline/fixture.lua')
local n=0
local function check(v,why)n=n+1;assert(v,why)end
do
    local s=scene();local creep=s.unit{hp=40,team=3};s.nearby={creep}
    local core=s.unit{hero=true,target=creep,attackTarget=creep}
    s.allies={core}
    check(not s.x.IsAllysTarget(creep),'reference does not reserve from fewer than two nearby allied handles')
    check(s.x.GetNearbyLastHitCreep(false,true,50,800,s.bot)==creep,'a nearby core target alone does not make this reference support wait')
    s.allies={core,s.unit{hero=true}}
    check(s.x.IsAllysTarget(creep),'with two nearby allied handles an actual target is a claim')
    check(s.x.GetNearbyLastHitCreep(false,true,50,800,s.bot)==nil,'ordinary reference acquisition respects the actual claim')
    check(s.x.GetNearbyLastHitCreep(true,true,50,800,s.bot)==creep,'the original explicit ignore-ally caller remains explicit')
    core.v.target,core.v.attackTarget=nil,nil
    core.ohaLaningAttackTarget=creep;core.ohaUnifiedSideLane={decision={kind='lastHit'}}
    check(not s.x.IsAllysTarget(creep),'an OHA private planned reservation cannot invent a reference claim')
    check(s.x.GetNearbyLastHitCreep(false,true,50,800,s.bot)==creep,'no pending private handover is required')
    core.v.attackTarget=creep;core.v.illusion=true
    check(not s.x.IsAllysTarget(creep),'a friendly illusion does not own the core claim')
    s.allies={}
    check(s.x.GetNearbyLastHitCreep(false,true,50,800,s.bot)==creep,'absent core leaves an immediately collectible resource')
end
do
    local s=scene()
    check(not s.x.HasHumanAlly(s.bot),'all-bot context does not suppress support collection')
end
do
    local s=scene();local human=s.unit{hero=true}
    human.IsBot=function()return false end
    s.env.GetTeamPlayers=function()return {10}end
    s.env.IsPlayerBot=function()return false end
    s.allies={human}
    check(s.x.HasHumanAlly(s.bot),'nearby human teammate keeps the original support courtesy')
    s.allies={}
    check(not s.x.HasHumanAlly(s.bot),'distant human does not erase all local resource work')
end
print('PASS reference lane claims '..n..' checks')
