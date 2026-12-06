-- Competing impacts earlier than our hit cannot disappear in the last tick.
-- Exercise all three real collectors and their chronological HP forecast.
local f=assert(io.open(arg[1] or 'bots/FunLib/jmz_func.lua','rb'))
local source=f:read('*a');f:close()
local function section(first,last)
    local a=assert(source:find(first,1,true));return source:sub(a,assert(source:find(last,a+#first,true))-1)
end
local now,eta,release,mode,seen,regen=100,.48,.2,'none',true,0
local J={};local creep,caster,observer
creep={GetHealth=function()return 50 end,GetMaxHealth=function()return 50 end,
    GetHealthRegen=function()return regen end,GetTeam=function()return 3 end,
    GetActualIncomingDamage=function(_,n)return n end,
    GetIncomingTrackingProjectiles=function()
        return mode=='projectile'and {{is_attack=true,caster=caster,location=eta*1000}} or {}
    end}
caster={GetAttackTarget=function()return creep end,GetTeam=function()return 2 end,
    CanBeSeen=function()return seen end,GetAttackDamage=function()return 60 end,
    GetAttackCombatProficiency=function()return 1 end,IsTower=function()return false end,
    GetAttackProjectileSpeed=function()return 1000 end,GetUnitName=function()return 'observed-attacker' end}
observer={GetTeam=function()return 2 end,GetLevel=function()return 1 end,
    GetNearbyLaneCreeps=function()return mode=='creep'and {caster}or {}end}
J.IsAttacking=function()return true end
J.HasPendingLaningLastHit=function()return false end
J.GetAttackProDelayTime=function()return eta,release,0 end
local env=setmetatable({J=J,DAMAGE_TYPE_PHYSICAL=1,GetBot=function()return observer end,
    GameTime=function()return now end,GetUnitToLocationDistance=function(_,p)return p end},{__index=_G})
local code=section('local function LaneAttackDamage(','function J.IssueLaningAttack(')
    ..section('local function GetLaneCreepHealthAt(','local function CanReserveLaneCreepShot(')
    ..section('function J.GetCreepAttackActivityWillRealDamage(', 'function J.GetAttackProjectileDamageByRange(')
local health=setfenv(assert(loadstring(code..'\nreturn GetLaneCreepHealthAt')),env)()
local n=0
local function check(v,why)n=n+1;assert(v,why)end
for _,kind in ipairs({'hero','creep','projectile'})do
    mode=kind
    for _,arrival in ipairs({.48,.499,.5})do
        eta=arrival;local impacts={};local evidence={}
        local remaining=health(creep,.5,kind=='hero'and {caster}or {},nil,evidence)
        check(remaining<=0,kind..': earlier or simultaneous lethal impact must not become a collectible creep')
    end
    eta=.501
    check(health(creep,.5,kind=='hero'and {caster}or {})==50,kind..': genuinely later damage must not erase our earlier hit')
end
mode='creep';eta=.48;release=0
check(health(creep,.5,{})==50,'an absent committed windup is not a fabricated future attack')
mode='projectile';release=.2;seen=false
check(health(creep,.5,{})==50,'hidden projectile casters retain the existing visibility boundary')
seen=true;regen=100
check(health(creep,.5,{})<=0,'regen after an earlier lethal impact cannot resurrect the creep')
print('PASS: '..n..' chronological last-tick impact boundary checks')
