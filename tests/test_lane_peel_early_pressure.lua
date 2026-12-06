-- The real public peel selector: a verified hit windup matters before the
-- core loses 30% HP. A target pointer alone is not an attack or a chase permit.
local f=assert(io.open('bots/FunLib/jmz_func.lua','rb'));local src=f:read('*a');f:close()
local a=assert(src:find('function J.GetLaningPeelTarget(',1,true))
local z=assert(src:find('-- A visible early siege wave',a,true))
local n=0
local function check(v,why)n=n+1;assert(v,why)end
local function scene()
    local s={hp=.95,windup=true,range=true};local ally,enemy,bot={},{},{}
    ally.WasRecentlyDamagedByAnyHero=function()return s.hit==true end
    ally.WasRecentlyDamagedByHero=function()return s.hit==true end
    enemy.CanBeSeen=function()return not s.hidden end
    enemy.GetAttackTarget=function()check(not s.hidden,'no hidden target read');return not s.otherTarget and ally or bot end
    enemy.GetAttackRange=function()return 600 end
    enemy.GetAttackDamage=function()return 55 end
    enemy.GetSecondsPerAttack=function()return 1.5 end
    enemy.IsDisarmed=function()return s.disarmed==true end
    local j={IsValidHero=function()return true end,IsInLaningPhase=function()return true end,
        GetHP=function()return s.hp end,IsRetreating=function()return false end,
        IsSuspiciousIllusion=function()return false end,IsInRange=function()return s.range end,
        IsAttacking=function()return s.windup end,IsChasingTarget=function()return false end,
        IsDisabled=function()return s.disabled==true end,CanCastOnNonMagicImmune=function()return true end,
        CanCastOnTargetAdvanced=function()return true end}
    local e={J=j,GetUnitToUnitDistance=function()return 300 end};setmetatable(e,{__index=_G})
    setfenv(assert(loadstring(src:sub(a,z-1))),e)()
    function s:pick(anticipate)return j.GetLaningPeelTarget(bot,ally,{enemy},600,anticipate)end
    s.enemy=enemy
    return s
end
do local s=scene();check(s:pick(true)==s.enemy,'protect a healthy core from a verified current attacker before losing the lane body')end
for _,why in ipairs({'pointer-only','another-target','out-of-range','disabled','disarmed','hidden','not-anticipating'})do
    local s=scene()
    if why=='pointer-only'then s.windup=false
    elseif why=='another-target'then s.otherTarget=true
    elseif why=='out-of-range'then s.range=false
    elseif why=='disabled'then s.disabled=true
    elseif why=='disarmed'then s.disarmed=true
    elseif why=='hidden'then s.hidden=true end
    check(s:pick(why~='not-anticipating')==nil,'peel does not invent an opportunity: '..why)
end
do local s=scene();s.hp=.5;s.hit=true;s.windup=false;check(s:pick(false)==s.enemy,'an already hurt core retains the existing reactive peel')end
do
    local file=assert(io.open('tests/test_7_42_ability_parameters.lua','rb'));local fixture=file:read('*a');file:close()
    local start=assert(fixture:find('\nlocal j = {',1,true))
    local loadHero,ability=assert(loadstring(fixture:sub(1,start-1)..'\nreturn loadHero,ability'))()
    local function no()return false end;local function yes()return true end
    local enemy,core={},{}
    local shock=ability({damage=100});shock.GetLevel=function()return 1 end;shock.GetManaCost=function()return 100 end
    local b={GetNearbyTowers=function()return {}end}
    local j={GetNearbyHeroes=function()return {enemy}end,IsValid=yes,CanCastOnNonMagicImmune=yes,
        CanCastOnTargetAdvanced=yes,WillMagicKillTarget=no,IsDefending=no,IsInTeamFight=no,
        IsGoingOnSomeone=no,IsRetreating=no,IsLaning=no,IsInLaningPhase=yes,
        GetLanePartner=function()return core end,
        GetLaningPeelTarget=function(_,ally)check(ally==core,'the peel concerns the actual lane partner');return enemy end}
    local hero=loadHero('shadow_shaman',{shock=shock},b,j,{'shock','hex','shackles','wards'},'pos_5')
    for i=1,100 do
        local name=debug.getupvalue(hero.ConsiderQ,i)
        if not name then break end
        if name=='nMP' then debug.setupvalue(hero.ConsiderQ,i,.35)end
    end
    local desire,target=hero.ConsiderQ()
    check(desire>0 and target==enemy,'a fully castable protective Shock works below half mana and outside the ordinary Lane context')
end
do
    local file=assert(io.open('tests/test_7_42_ability_parameters.lua','rb'));local fixture=file:read('*a');file:close()
    local start=assert(fixture:find('\nlocal j = {',1,true))
    local loadHero,ability=assert(loadstring(fixture:sub(1,start-1)..'\nreturn loadHero,ability'))()
    local s={attacking=true,inRange=true,delay=0,hp=.8};local target={}
    target.CanBeSeen=function()return not s.hidden end
    local partner={GetAttackTarget=function()return target end}
    local shackle=ability({})
    local j={IsInLaningPhase=function()return true end,CanCastAbility=function()return true end,
        GetLanePartner=function()return partner end,GetLaningPeelTarget=function()end,
        IsValidHero=function()return true end,IsSuspiciousIllusion=function()return false end,
        IsAttacking=function()return s.attacking end,IsInRange=function()return s.inRange end,
        IsDisabled=function()return false end,
        CanCastOnNonMagicImmune=function()return true end,CanCastOnTargetAdvanced=function()return true end,
        HasLaneFightFollowUp=function()return true end,GetFightDisableDelay=function()return s.delay end}
    j.GetVisibleThreatAt=function(_,targets)return s.damage or 0,s.other and targets[1]~=target and #targets>0 and not s.noInterrupt or false end
    j.GetSideSupportNonHeroDamage=function()return s.nonhero or 0 end
    j.GetCreepAttackProjectileWillRealDamage=function()return s.projectile or 0 end
    j.GetLaneOngoingEffectCoverage=function()return {kind=s.effects or 'none'}end
    j.AllowsLaneResourceEffectAdmission=function()return not s.effects end
    local b={WasRecentlyDamagedByAnyHero=function()return s.hit==true end,
        GetLocation=function()return {}end,GetHealth=function()return s.hp*1000 end}
    local hero=loadHero('shadow_shaman',{shackles=shackle},b,j,{'shock','hex','shackles','wards'},'pos_5')
    local function observe()
        for i=1,100 do
            local name=debug.getupvalue(hero.SkillsComplement,i)
            if not name then break end
            if name=='nHP'then debug.setupvalue(hero.SkillsComplement,i,s.hp)
            elseif name=='hEnemyList'then debug.setupvalue(hero.SkillsComplement,i,s.other and {target,{CanBeSeen=function()return true end,GetAttackRange=function()return 600 end}} or {target})end
        end
    end
    observe()
    check(hero.GetLaneShacklesTarget()==target,'a healthy support chains from a teammate actual attack without an Attack-mode requirement')
    for _,why in ipairs({'no-attack','out-of-range','long-disable','hidden','lethal-body-risk','second-threat','unknown-effects','projectile'})do
        s.attacking,s.inRange,s.delay,s.hidden,s.hit,s.hp,s.other,s.damage,s.projectile,s.effects=true,true,0,false,false,.8,false,0,0,nil
        if why=='no-attack'then s.attacking=false
        elseif why=='out-of-range'then s.inRange=false
        elseif why=='long-disable'then s.delay=3
        elseif why=='hidden'then s.hidden=true
        elseif why=='lethal-body-risk'then s.hp=.4;s.damage=250
        elseif why=='second-threat'then s.other=true
        elseif why=='unknown-effects'then s.effects='ownership-unknown'
        else s.projectile=900 end
        observe();check(hero.GetLaneShacklesTarget()==nil,'stationary follow-up preserves '..why)
    end
    s.attacking,s.inRange,s.delay,s.hidden,s.hp,s.other,s.damage,s.projectile,s.effects=true,true,0,false,.4,true,0,0,nil
    s.noInterrupt=true;s.hit=true;observe()
    check(hero.GetLaneShacklesTarget()==target,'low HP and past damage do not veto a fully qualified channel when the other enemy cannot interrupt')
    s.noInterrupt=false
    check(hero.GetLaneShacklesTarget()==nil,'the same nearby enemy with an available interrupt does veto the channel')
end
print('PASS: early lane peel ('..n..' checks).')
