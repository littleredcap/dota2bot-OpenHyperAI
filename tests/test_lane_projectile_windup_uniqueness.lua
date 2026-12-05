-- Production timing + impact collectors, with explicit public API boundaries.
local f=assert(io.open('bots/FunLib/jmz_func.lua','rb'))
local source=f:read('*a'):gsub('\r\n','\n');f:close()
local function section(a,b)
    local first=assert(source:find(a,1,true));return source:sub(first,assert(source:find(b,first+#a,true))-1)
end
local production=section('local function LaneAttackDamage(','function J.IsFinishingLaningAttack(')
    ..section('local function GetAttackSpeedMultiplier(','function J.GetAttackProjectileDamageByRange(')
local checks=0
local function check(v,why)checks=checks+1;assert(v,why)end
local function yes()return true end
local function no()return false end
local function scene()
    local s={now=100,last=99.95,cycle=.1,projectileX=100,visible=true,targetVisible=true,attacking=true}
    local target={x=300};local caster={x=0}
    target.GetLocation=function()return target.x end
    target.CanBeSeen=function()return s.targetVisible end
    target.GetHealth=function()return 105 end
    target.GetActualIncomingDamage=function(_,damage)return damage end
    target.GetUnitName=function()return 'npc_dota_badguys_siege' end
    target.GetTeam=function()return 3 end
    caster.GetLocation=function()return caster.x end
    caster.GetAttackSpeed=function()return 100 end
    caster.GetAttackPoint=function()return .5 end
    caster.GetAttackRange=function()return 600 end
    caster.GetCurrentMovementSpeed=function()return 300 end
    caster.GetLastAttackTime=function()return s.last end
    caster.GetSecondsPerAttack=function()return 1 end
    caster.GetAttackTarget=function()return target end
    caster.GetAnimCycle=function()return s.cycle end
    caster.GetAnimActivity=function()return 1503 end
    caster.GetAttackProjectileSpeed=function()return 1000 end
    caster.GetAttackDamage=function()return 40 end
    caster.GetAttackCombatProficiency=function()return 1 end
    caster.CanBeSeen=function()return s.visible end
    caster.IsFacingLocation=yes;caster.IsTower=no;caster.IsHero=no
    caster.GetUnitName=function()return 'npc_dota_creep_goodguys_ranged' end
    caster.GetTeam=function()return 2 end
    local projectile={is_attack=true,caster=caster,location=s.projectileX}
    target.GetIncomingTrackingProjectiles=function()s.projectileReads=(s.projectileReads or 0)+1;return s.projectiles or {projectile} end
    local viewer={GetLevel=function()return 5 end,GetTeam=function()return 2 end,
        GetNearbyLaneCreeps=function()return {caster}end}
    local j={IsAttacking=function(u)return u==caster and s.attacking end,
        IsKeyWordUnit=function(word,u)return u:GetUnitName():find(word,1,true)~=nil end}
    local env=setmetatable({J=j,GameTime=function()return s.now end,GetBot=function()return viewer end,
        GetScriptDirectory=function()return 'bots' end,
        GetUnitToUnitDistance=function(a,b)return math.abs(a.x-b.x)end,
        GetUnitToLocationDistance=function(a,b)return math.abs(a.x-b)end},{__index=_G})
    setfenv(assert(loadstring(production)),env)()
    s.j,s.target,s.caster,s.projectile=j,target,caster,projectile
    s.forecast=function()
        local evidence,impacts={},{}
        local damage=j.GetTotalAttackWillRealDamage(target,.8,true,evidence,impacts)
        return damage,evidence,impacts
    end
    return s
end
do
    local s=scene();local damage,evidence,impacts=s.forecast()
    check(damage==40 and #impacts==1,
        'a released lane-creep missile is not also forecast as another windup actual='..damage)
    check(evidence.projectile==40 and evidence.creep==0,'the real projectile retains damage and the phantom windup contributes zero')
    check(s.j.GetAttackProDelayTime(s.caster,s.target,true)==0,'current-swing prediction does not manufacture a second released hit')
    local _,release,wait=s.j.GetAttackProDelayTime(s.caster,s.target)
    check(wait>0 and release>.8,'ordinary next-swing prediction still includes its real recovery')
end
for _,kind in ipairs({'first-windup','different-caster','nonattack-projectile','recovered-next-swing','no-attacking','future-release-clock','late-projectile'})do
    local s=scene();local expected=40
    if kind=='first-windup' then s.projectiles={}
    elseif kind=='different-caster' then
        local other=setmetatable({GetAttackDamage=function()return 30 end},{__index=s.caster})
        s.projectile.caster=other;expected=70
    elseif kind=='nonattack-projectile' then s.projectile.is_attack=false
    elseif kind=='recovered-next-swing' then s.last=98;expected=80
    elseif kind=='no-attacking' then s.attacking=false
    elseif kind=='future-release-clock' then s.last=101;expected=80
    elseif kind=='late-projectile' then s.projectile.location=-1000;expected=0 end
    local damage=s.forecast()
    check(damage==expected,'preserve the genuine impact boundary: '..kind..' actual='..damage)
end
for _,kind in ipairs({'hero','tower','untracked-creep'})do
    local s=scene()
    if kind=='hero' then s.caster.IsHero=yes
    elseif kind=='tower' then s.caster.IsTower=yes end
    check(s.forecast()==40,'the same observed release proof is not specific to a Lua ordered hero: '..kind)
end
for _,kind in ipairs({'hidden-target','hidden-actor'})do
    local s=scene()
    if kind=='hidden-target' then s.targetVisible=false else s.visible=false end
    s.target.GetIncomingTrackingProjectiles=function()error('do not inspect a hidden release proof')end
    local ok,impact=pcall(s.j.GetAttackProDelayTime,s.caster,s.target,true)
    check(ok,'unknown release proof must not trigger new projectile reads: '..kind..' result='..tostring(impact))
    if kind=='hidden-actor' then check(impact==0,'hidden actor retains the existing no-contact current-swing result') end
end
do
    local s=scene();s.visible=false
    check(s.forecast()==0,'the impact collectors still exclude hidden attackers')
end
do
    local s=scene()
    check(s.j.GetTotalAttackWillRealDamage(s.target,.8,false)==40,
        'legacy non-lane collector behavior is unchanged by the lane current-swing proof')
    s.last=98
    check(s.j.GetTotalAttackWillRealDamage(s.target,.8,false)==80,'legacy recovered swing remains counted alongside an old projectile')
end
print('PASS: '..checks..' projectile and current-windup uniqueness checks')
