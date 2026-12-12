-- R373, 277.833. Ready Mortal Strike changes the single-hit decision.
-- Use actual Roam, tower prediction, physical mitigation and order submission.
local fixture=dofile('tests/baseline/fixture.lua')
local function scene()
    local s=fixture()
    s.clock,s.game=277.833,434.833
    s.env.LANE_TOP,s.env.LANE_MID,s.env.LANE_BOT=1,2,3
    s.env.ACTIVITY_ATTACK,s.env.ACTIVITY_ATTACK2=1503,1504
    s.env.BOT_MODE_ATTACK,s.env.BOT_MODE_RETREAT,s.env.BOT_MODE_TEAM_ROAM,s.env.BOT_MODE_EVASIVE_MANEUVERS=2,4,16,17
    local b=s.bot
    b.v.lane,b.v.fountain,b.v.level=3,9000,3
    b.v.hp,b.v.maxhp,b.v.damage,b.v.range=586,930,75,150
    b.v.point,b.v.speed,b.v.interval,b.v.move=.56,1.23,1.38,310
    b.v.last,b.v.mode,b.v.action,b.v.activity=s.game-55,1,1,1500
    b.v.items={item_quelling_blade=2}
    b.GetNetWorth=function()return 1450 end
    b.GetActiveModeDesire=function()return .4 end
    b.WasRecentlyDamagedByTower=function()return false end
    local lookup=b.GetAbilityByName
    s.strike={cd=0,mult=160}
    function s.strike:IsTrained()return not self.untrained end
    function s.strike:IsHidden()return self.hidden==true end
    function s.strike:GetCooldownTimeRemaining()return self.cd end
    function s.strike:GetSpecialValueInt(name)assert(name=='crit_mult');return self.mult end
    function b:GetAbilityByName(name)
        if name=='skeleton_king_mortal_strike' then return s.strike end
        return lookup(self,name)
    end
    s.j.GetDistanceFromEnemyFountain=function()return 10000 end
    s.risk={heroDamage=238,damage=238,disengage=false,fieldPresent=false,unsafe=false}
    s.j.GetVisibleThreatBudget=function()return s.risk end
    s.x.GetEnemyCourier=function()return nil end
    s.c=s.unit{team=3,x=47,hp=155,maxhp=550,regen=3.5,pid=-1,name='npc_dota_creep_badguys_melee',multiplier=8/9}
    s.t=s.unit{team=2,x=777,hp=1600,maxhp=1800,tower=true,building=true,name='npc_dota_goodguys_tower1_bot',
        attackTarget=s.c,activity=0,range=700,damage=90,interval=.9/1.1,last=s.game-.8,point=.6,speed=1.1,projectileSpeed=750}
    s.c.v.projectiles={{is_attack=true,caster=s.t,location={x=116,y=0}}}
    s.towers,s.nearby={s.t},{s.c}
    function s:pick()
        return self.x.GetNearbyLastHitCreep(true,true,self.x.GetAttackDamageToCreep(b)-1.2,580,b)
    end
    function s:expectAttack(target)
        self.roam.Think()
        local count=0
        for _,order in ipairs(self.actions) do
            if order[1]=='attack' then
                assert(order[2]==target and order[3]==true,'wrong recipient')
                count=count+1
            else assert(order[1]=='target','unexpected '..order[1]) end
        end
        assert(count==(target and 1 or 0),'unexpected order count')
    end
    return s
end
local passed,failed=0,{}
local function check(label,run)
    local ok,err=pcall(run,scene())
    if ok then passed=passed+1 else failed[#failed+1]=label..' '..tostring(err) end
end
check('tower volley still leaves enough HP to require Mortal Strike',function(s)
    assert(s.x.GetAttackDamageToCreep(s.bot)==83,'normal damage changed')
    assert(s:pick()==s.c,'missing single hit')
    assert(s.x.CarryFindTarget(s.bot)==s.c,'carry picker')
    assert(s.roam.GetDesire()==s.env.BOT_MODE_DESIRE_ABSOLUTE and s.bot:GetTarget()==s.c,'selection')
    s:expectAttack(s.c)
end)
check('R373 134.267 no prior tower impact is needed',function(s)
    s.clock=134.267;s.c.v.hp=75;s.c.v.x=41;s.bot.v.damage=69
    s.towers={};s.c.v.projectiles={}
    assert(s:pick()==s.c)
end)
check('ability rank comes from current special value',function(s)
    s.c.v.hp=200
    assert(s:pick()==nil)
    s.strike.mult=200
    assert(s:pick()==s.c)
end)
check('armor and non-critical Quelling Blade remain separate',function(s)
    s.c.v.hp=194 -- 80 incoming + (75*1.6+8-1.2)*8/9, not (83-1.2)*1.6
    assert(s:pick()==nil)
end)
check('tower gets there first',function(s)
    s.c.v.hp=77
    assert(s:pick()==nil)
end)
check('ordinary hit still available on cooldown',function(s)
    s.strike.cd=4;s.c.v.hp=139
    assert(s:pick()==s.c)
end)
check('two hits from Echo Sabre are not one ready hit',function(s)
    s.c.v.hp=235
    local item={IsFullyCastable=function()return true end}
    function s.j.IsItemAvailable(name)if name=='item_echo_sabre' then return item end end
    assert(s.x.CarryFindTarget(s.bot)==nil)
    s.c.v.hp=218
    assert(s.x.CarryFindTarget(s.bot)==s.c)
end)
check('do not raise the tower preparation threshold',function(s)
    s.c.v.hp=155
    local _,target=s.x.ShouldAttackTowerCreep(s.bot)
    assert(target==s.c)
end)
check('do not promote the speculative 1.2 hit test',function(s)
    s.c.v.hp=184
    assert(s.x.GetExceptRangeLastHitCreep(true,81.8*1.2,0,300,s.bot)==nil)
end)
check('never add Mortal Strike to a deny',function(s)
    s.c.v.team=2;s.c.v.name='npc_dota_creep_goodguys_melee';s.c.v.hp=85;s.c.v.projectiles={}
    s.friendly={s.c}
    assert(s.x.GetNearbyLastHitCreep(true,false,78,580,s.bot)==nil)
end)
local function walking(s)
    s.d=s.unit{team=2,x=225,hp=26,maxhp=550,regen=.5,pid=-1,name='npc_dota_creep_goodguys_melee'}
    s.friendly,s.nearby={s.d},{}
    assert(s.roam.GetDesire()>0 and s.bot:GetTarget()==s.d,'walk expected')
    s.nearby={s.c};s.game=s.game+.033;s.clock=s.clock+.033
end
check('tower switch uses the same single-hit estimate',function(s)
    walking(s);s:expectAttack(s.c)
end)
check('tower switch observes current cooldown',function(s)
    walking(s);s.strike.cd=.01;s:expectAttack(s.d)
end)
check('a started deny remains owned',function(s)
    walking(s);s.bot.v.attackTarget=s.d;s.bot.v.activity=1503;s.bot.v.cycle=.1
    s:expectAttack(nil)
end)
check('tower switch never overrides field safety',function(s)
    walking(s);s.risk.fieldPresent=true;s:expectAttack(s.d)
end)
check('new volley expires after selection',function(s)
    assert(s.roam.GetDesire()>0 and s.bot:GetTarget()==s.c)
    s.c.v.hp=77;s:expectAttack(nil)
end)
for label,alter in pairs({
    untrained=function(s)s.strike.untrained=true end,
    hidden=function(s)s.strike.hidden=true end,
    absent=function(s)s.strike=nil end,
    cooldown=function(s)s.strike.cd=.01 end,
    unknownMultiplier=function(s)s.strike.mult=0 end,
    occupied=function(s)s.bot.v.attackTarget=s.unit{hero=true,team=3} end,
    queued=function(s)s.bot.v.queued=1 end,
    broken=function(s)s.bot.PassivesDisabled=function()return true end end,
    illusion=function(s)s.bot.v.illusion=true end,
    owned=function(s)s.c.v.pid=7 end,
    summon=function(s)s.c.v.name='npc_dota_warlock_golem' end,
    otherHero=function(s)s.bot.v.name='npc_dota_hero_shadow_shaman' end,
    mid=function(s)s.bot.v.lane=2 end,
    late=function(s)s.clock=600 end,
    fog=function(s)s.c.v.hidden=true;s.c.GetHealth=function()error('fog read')end end,
}) do
    check(label,function(s)alter(s);assert(s:pick()==nil)end)
end
for _,msg in ipairs(failed) do io.stderr:write(msg..'\n') end
print('ready-mortal-strike: '..passed..' passed, '..#failed..' failed')
assert(#failed==0)
