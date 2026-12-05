-- Real pressure picker and Lane consumer. Risk values are explicit public
-- observation fixtures, not a reconstruction of a replay's missing cooldowns.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local source=read('tests/test_7_42_laning_decisions.lua')
local stop=assert(source:find('\nlocal function expect(',1,true))
local fixture=assert(loadstring(source:sub(1,stop-1)..'\nreturn fixture'))()
local checks=0
local function check(value,why)checks=checks+1;assert(value,why)end
local function yes()return true end
local function no()return false end
local function scene()
    local s,e,creep,target,b,tower=fixture(false,false)
    local j=e.J
    s.partner,s.partnerHP,s.enemy,s.creepHP=true,.9,true,300
    s.allies={creep,creep};s.enemyCreep=creep
    target.GetAttackRange=function()return 150 end
    target.CanBeSeen=yes;target.IsFacingLocation=yes
    local second=setmetatable({x=600,CanBeSeen=yes,GetAttackRange=function()return 500 end},{__index=target})
    s.secondEnemy=second;s.enemies={target,second}
    s.enemyTower=tower
    s.riskDamage,s.riskControl=40,false
    j.GetVisibleThreatAt=function(actor,enemies,point,seconds,checkInterrupt)
        check(actor==b and #enemies==2 and point==b:GetLocation(),'the real stationary point and both opponents enter risk')
        s.riskCalls=(s.riskCalls or 0)+1
        if checkInterrupt then s.riskSeconds=seconds;s.interruptRequested=true end
        return s.riskDamage,s.riskControl,2
    end
    return s,e,target,b,second,creep
end

do
    local s,e,target,b=scene()
    check(e.J.GetSideLanePressureTarget(b,s.enemies,nil,b:GetAttackRange())==target,
        'a safe stationary ranged shot must not be vetoed solely by a second nearby hero')
    check(s.riskCalls>0 and s.interruptRequested==true and s.riskSeconds==1.25,
        'existing damage and control evidence qualifies the bounded stationary shot')
    check(#s.orders==0,'the pressure picker never sends an order')
end

for _,reason in ipairs({'damage','control','unknown-damage','unknown-control','nan','negative',
    'projectile','creep','core-retreat','core-away','no-screen','pressure','low-health',
    'hidden-target','hidden-opponent','unknown-sight','unseen-reinforcement','tower','uphill','off-wave','step'}) do
    local s,e,target,b,second,creep=scene();local j=e.J
    if reason=='damage' then s.riskDamage=b:GetHealth()*.24
    elseif reason=='control' then s.riskControl=true
    elseif reason=='unknown-damage' then s.riskDamage=nil
    elseif reason=='unknown-control' then s.riskControl=nil
    elseif reason=='nan' then s.riskDamage=0/0
    elseif reason=='negative' then s.riskDamage=-1
    elseif reason=='projectile' then s.creepProjectiles=b:GetHealth()*.24
    elseif reason=='creep' then s.creepAttackDamage=300
    elseif reason=='core-retreat' then s.partnerRetreat=true
    elseif reason=='core-away' then s.partner=false
    elseif reason=='no-screen' then s.allies={}
    elseif reason=='pressure' then s.pressure=true
    elseif reason=='low-health' then s.hp=.6
    elseif reason=='hidden-target' then
        target.CanBeSeen=no
        for _,name in ipairs({'GetAttackRange','GetLocation','GetMana','GetHealth','GetAttackTarget'}) do
            target[name]=function()error('hidden target state read: '..name)end
        end
    elseif reason=='hidden-opponent' then
        second.CanBeSeen=no
        for _,name in ipairs({'GetAttackRange','GetLocation','GetMana','GetHealth','GetAttackTarget'}) do
            second[name]=function()error('hidden second hero state read: '..name)end
        end
    elseif reason=='unknown-sight' then second.CanBeSeen=false
    elseif reason=='unseen-reinforcement' then j.GetLastSeenEnemiesNearLoc=function()return {6,7,8}end
    elseif reason=='uphill' then s.uphill=true
    elseif reason=='off-wave' then target.x=700
    elseif reason=='step' then target.x=550 end
    local result=reason=='step' and j.GetSideLanePressureStep(b,s.enemies,nil)
        or j.GetSideLanePressureTarget(b,s.enemies,reason=='tower' and s.enemyTower or nil,b:GetAttackRange())
    check(result==nil,'stationary admission retains the real refusal: '..reason)
    check(#s.orders==0,'a refused bid creates no order: '..reason)
end

do
    local s,e,target,b=scene()
    s.creepHP=300
    e.GetDesire();e.Think()
    check(#s.orders==1 and s.orders[1][1]=='attack' and s.orders[1][2]==target,
        'the actual selected Lane consumer issues the one stationary pressure hit')
    s.attackTarget=target;s.attacking=true
    local before=#s.orders;e.Think()
    check(#s.orders==before,'an existing attack is protected rather than duplicated')
end

do
    local s,e,target,b,second,creep=scene()
    s.creepHP=30
    e.GetDesire();e.Think()
    check(#s.orders==1 and s.orders[1][1]=='attack' and s.orders[1][2]==target,
        'a support may harass while the available core owns the local last hit, without stealing it')
end

do
    local s,e,target,b,second,creep=scene()
    s.creepHP=30;s.partnerDisarmed=true
    e.GetDesire();e.Think()
    check(#s.orders==1 and s.orders[1][1]=='attack' and s.orders[1][2]==creep,
        'when the core cannot collect, the supports necessary creep takes priority over harassment')
    check(not e.J.CanSpendLaneTradeTime(b,nil,s.enemies,b:GetSecondsPerAttack()),
        'the production time budget protects the supports own due creep')
end

do
    local s,e,target,b,second,creep=scene()
    s.creepHP=30;s.partnerDisarmed=true;s.attackTarget=creep;s.attacking=true
    e.GetDesire();e.Think()
    check(#s.orders==0,'the actual Lane consumer preserves an existing creep windup')
end

do
    local s,e,target,b=scene()
    e.J.Customize={TraceEngineDispatch=true,TraceSideLaneExit=true}
    check(e.J.GetSideLanePressureTarget(b,s.enemies,nil,b:GetAttackRange())==target and #s.orders==0,
        'an unavailable optional trace formatter cannot change qualification or dispatch')
end

do
    local s,e,target,b,second=scene()
    e.J.IsSuspiciousIllusion=function(unit)return unit==second end
    second.GetAttackRange=function()error('an excluded visible illusion does not need a range query')end
    check(e.J.GetSideLanePressureTarget(b,s.enemies,nil,b:GetAttackRange())==target,
        'the existing exclusion of a confirmed visible illusion is preserved')
end

do
    local text=read('tests/test_visible_threat.lua')
    local at=assert(text:find('\ndo\n',1,true))
    local caster,model,riskJ=assert(loadstring(text:sub(1,at-1)..'\nreturn caster,threat,j'))()
    local s,e,target,b,second=scene();local j=e.J
    for _,pair in ipairs({{target,caster(7,260,0,150,70,'dragon_knight_dragon_tail')},
        {second,caster(8,600,0,650,70,'shadow_shaman_voodoo')}}) do
        for name,value in pairs(pair[2]) do pair[1][name]=value end
    end
    second.GetAttackRange=function()return 500 end
    b.IsMagicImmune=no
    j.GetFightHardControlRemaining=riskJ.GetFightHardControlRemaining
    j.IsStunProjectileSpell=riskJ.IsStunProjectileSpell
    j.Utils.AbilityBehaviorHasFlag=riskJ.Utils.AbilityBehaviorHasFlag
    j.GetVisibleThreatAt=function(actor,enemies,point,seconds,interrupt)
        return model.Evaluate(j,actor,enemies,point,seconds,interrupt)
    end
    check(j.GetSideLanePressureTarget(b,s.enemies,nil,b:GetAttackRange())==target,
        'the actual visible-threat model admits affordable attacks when the visible second hero has no spell mana')
    second.mana=100
    check(j.GetSideLanePressureTarget(b,s.enemies,nil,b:GetAttackRange())==nil,
        'visible mana that enables reachable control changes the same production admission to refusal')
    second.disabled=2
    check(j.GetSideLanePressureTarget(b,s.enemies,nil,b:GetAttackRange())==target,
        'a publicly observed disable covering the exposure removes that real control window')
end

print('PASS: stationary ranged lane trade through actual pressure and Lane consumers, '..checks..' checks')
