-- R373, 0:39. Sample before the uncommitted attack. The replay
-- identifies the channel, projectile and unit. Damage rolls are fitted.
local fixture=dofile('tests/baseline/fixture.lua')
local function setup()
    local s=fixture()
    local b,e=s.bot.v,s.env
    s.clock,s.game=39.2,196.2
    e.LANE_TOP,e.LANE_MID,e.LANE_BOT=1,2,3
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT,e.BOT_MODE_TEAM_ROAM,e.BOT_MODE_EVASIVE_MANEUVERS=2,4,16,17
    e.ACTIVITY_ATTACK,e.ACTIVITY_ATTACK2=1503,1504
    e.BOT_ACTION_TYPE_ATTACK,e.BOT_ACTION_TYPE_NONE,e.BOT_ACTION_TYPE_MOVE_TO=4,0,2
    e.BOT_MODE_DESIRE_HIGH=.75
    e.GetHeroLevel=function()return 1 end
    s.j.Skill={sStunProjectileAbilityIndex={}}
    s.bot.IsMagicImmune=function()return false end
    e.GetAmountAlongLane=function()return {distance=0}end
    e.IsLocationPassable=function()return true end
    b.x,b.y,b.hp,b.maxhp,b.mana,b.mode,b.action,b.activity=6068,-5439,679,720,220,1,2,1502
    b.lane,b.fountain,b.level,b.range,b.point,b.speed,b.interval=3,12000,1,150,.56,1.2,1.5
    b.damage,b.move,b.last,b.pid=67,310,0,2
    function s.bot:GetNetWorth()return 900 end
    function s.bot:GetActiveModeDesire()return .5 end
    function s.bot:WasRecentlyDamagedByTower()return false end
    s.j.GetDistanceFromEnemyFountain=function()return 10000 end
    s.x.GetEnemyCourier=function()return nil end
    s.risk={damage=326,heroDamage=274,minionDamage=52,dotDamage=0,possibleDotDamage=0,disengage=false,fieldPresent=false,unsafe=false}
    s.realThreatBudget=s.j.GetVisibleThreatBudget
    s.j.GetVisibleThreatBudget=function()return s.risk end
    local function ally(v)
        local a=s.unit(v)
        function a:GetCurrentActiveAbility()return self.v.active end
        function a:GetActiveModeDesire()return .75 end
        return a
    end
    s.d=s.unit{team=2,pid=-1,name='npc_dota_creep_goodguys_melee',x=5922,y=-5497,hp=116,maxhp=550,multiplier=.89}
    s.ss=ally{hero=true,team=2,pid=3,name='npc_dota_hero_shadow_shaman',x=5727,y=-5549,level=1,range=400,damage=74,
        activity=1522,mode=16,hp=639,maxhp=720,point=.3,speed=1.2,interval=1.4,last=195.267,channel=true}
    -- Remaining time exposed by the engine was not logged. Exercise a
    -- shorter assumed hold and vary it, never feed the actual end tick.
    s.lock='modifier_shadow_shaman_shackles'
    s.ss.v.active={GetName=function()return 'shadow_shaman_shackles'end}
    s.dk=ally{hero=true,team=3,pid=6,name='npc_dota_hero_dragon_knight',x=6108,y=-5213,hp=599,maxhp=720,level=1,range=150,
        stunned=true,modifiers={[s.lock]=true},modifierNames={s.lock},modifierDurations={[s.lock]=1.65}}
    s.wl=ally{hero=true,team=3,pid=9,name='npc_dota_hero_warlock',x=5986,y=-4994,hp=680,maxhp=720,level=1,range=600}
    s.shot=s.unit{team=3,pid=-1,range=500,damage=39,name='npc_dota_creep_badguys_ranged'}
    s.d.v.projectiles={{caster=s.shot,location={x=5948,y=-5500},is_attack=true}}
    s.allies,s.enemies,s.nearby,s.friendly,s.attackers={s.bot,s.ss},{s.dk,s.wl},{},{s.d},{s.d}
    s.j.GetUnitTowardDistanceLocation=function(u,v,step)
        local x,y=u:GetLocation(),v:GetLocation()
        local k=step/e.GetUnitToUnitDistance(u,v)
        return e.Vector(x.x+(y.x-x.x)*k,x.y+(y.y-x.y)*k,0)
    end
    function s:step(delta)
        self.clock,self.game=self.clock+delta,self.game+delta
        self.dk.v.modifierDurations[self.lock]=self.dk.v.modifierDurations[self.lock]-delta
    end
    function s:free()
        local v=self.ss.v
        v.channel,v.active,v.activity,v.last=false,nil,1500,0
    end
    -- Legacy timing cases isolate raw contact with zero extra radii.
    -- The explicit public-radius cases below cover actual contact geometry.
    s.bot.v.boundRadius,s.dk.v.boundRadius=0,0
    s.bot.xingyiLaneSafetyTrace=false
    s.trace={}
    s.env.print=function(v)s.trace[#s.trace+1]=v end
    function s:issued(kind,unit)
        local n=0
        for _,cmd in ipairs(self.actions) do
            if cmd[1]==kind and (not unit or cmd[2]==unit) then n=n+1 end
        end
        return n
    end
    function s:near()
        b.x,b.y=6100,-5340
    end
    function s:act()
        local desire=self.roam.GetDesire()
        if desire>0 then self.roam.Think() end
        return desire
    end
    return s
end
local passed,errors=0,{}
local function test(name,run)
    local ok,err=pcall(run)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err) end
end
local function check(v,msg)assert(v,msg or 'unexpected decision')end
test('replay 39.2: channel cannot supply a joint deny',function()
    local s=setup()
    check(not s.x.CanAttackTogether(s.ss))
    check(not s.x.IsLastHitCreep(s.d,s.bot:GetAttackDamage()+3))
    check(s.x.IsLastHitCreep(s.d,s.bot:GetAttackDamage()+s.ss:GetAttackDamage()))
    s:act()
    check(s.bot.v.target==nil and s:issued('attack')==0)
end)
test('same inputs with independent ready ally allow the joint deny',function()
    local s=setup();s:free()
    check(s:act()==.75)
    check(s:issued('attack',s.d)==1 and s:issued('move')==0)
end)
test('support role uses the same budget',function()
    local s=setup()
    s.x.IsSpecialCarry=function()return false end
    s.x.IsSpecialSupport=function()return true end
    s:act();check(s:issued('attack',s.d)==0)
    local t=setup();t:free()
    t.x.IsSpecialCarry=s.x.IsSpecialCarry;t.x.IsSpecialSupport=s.x.IsSpecialSupport
    t:act();check(t:issued('attack',t.d)==1)
end)
test('the same shortfall after the projectile has landed',function()
    local s=setup();s.d.v.projectiles={};s.d.v.hp=81
    s:act();check(s:issued('attack',s.d)==0)
end)
test('an actual solo deny precedes pressure',function()
    local s=setup();s.d.v.projectiles={};s.d.v.hp=40
    s:act();check(s:issued('attack',s.d)==1 and s:issued('move')==0)
end)
test('an actual last hit precedes pressure',function()
    local s=setup()
    local c=s.unit{team=3,pid=-1,x=6060,y=-5400,hp=33}
    s.nearby={c};s:act();check(s:issued('attack',c)==1 and s:issued('move')==0)
end)
for _,field in ipairs({'using','casting','stunned','disarmed','hexed','rooted','nightmared','invulnerable','invisible','hidden','illusion','dead'})do
    test('no joint estimate for '..field,function()
        local s=setup();s:free()
        s.ss.v[field]=true
        check(not s.x.CanAttackTogether(s.ss))
        s:act();check(s:issued('attack',s.d)==0)
    end)
end
for _,mode in ipairs({'active','retreat','teleport','attack cooldown','other attack','no second hero','other team'})do
    test('unavailable '..mode,function()
        local s=setup();s:free()
        if mode=='active' then s.ss.v.active={IsInAbilityPhase=function()return true end}
        elseif mode=='retreat' then s.ss.v.mode=4
        elseif mode=='teleport' then s.ss.v.modifiers={modifier_teleporting=true}
        elseif mode=='attack cooldown' then s.ss.v.last=s.game-.05
        elseif mode=='other attack' then s.ss.v.attackTarget=s.wl
        elseif mode=='other team' then s.ss.v.team=3
        else s.allies={s.bot} end
        s:act();check(s:issued('attack',s.d)==0)
    end)
end
test('one player per contribution even through two ally handles',function()
    local s=setup();s:free();s.ss.v.pid=s.bot.v.pid
    s:act();check(s:issued('attack',s.d)==0)
end)
local function picked()
    local s=setup();s:free()
    check(s.roam.GetDesire()==.75 and s.bot.v.target==s.d)
    s:step(.033)
    return s
end
for _,name in ipairs({'ally channels','ally leaves','ally retargets','ally dies','ally walks away','ally disarmed','ally has just fired','both too weak','new owner'})do
    test('before submission '..name,function()
        local s=picked()
        if name=='ally channels' then s.ss.v.channel=true
        elseif name=='ally leaves' then s.allies={s.bot}
        elseif name=='ally retargets' then s.ss.v.target=s.dk
        elseif name=='ally dies' then s.ss.v.dead=true
        elseif name=='ally walks away' then s.ss.v.x=4100
        elseif name=='ally disarmed' then s.ss.v.disarmed=true
        elseif name=='ally has just fired' then s.ss.v.last=s.game
        elseif name=='both too weak' then s.d.v.hp=201
        elseif name=='new owner' then s.bot.v.target=s.dk end
        s.roam.Think()
        check(s:issued('attack')==0 and s:issued('clear')==0)
        check(s.bot.v.target==(name=='new owner' and s.dk or nil))
    end)
end
test('shared ally target still available',function()
    local s=picked();s.ss.v.target=s.d;s.roam.Think()
    check(s:issued('attack',s.d)==1)
end)
test('one hit becomes enough while the ally starts channeling',function()
    local s=picked();s.ss.v.channel=true;s.d.v.hp=80;s.roam.Think()
    check(s:issued('attack',s.d)==1)
end)
test('an active attack is not canceled',function()
    local s=picked();s.ss.v.channel=true
    s.bot.v.activity,s.bot.v.cycle,s.bot.v.attackTarget=1503,.06,s.d
    s.roam.Think()
    check(s.bot.v.target==s.d and s:issued('clear')==0 and s:issued('attack')==0)
end)
test('stale sticky bid cannot survive second arbitration',function()
    local s=picked();s.ss.v.channel=true;s:act()
    check(s.bot.v.target~=s.d and s:issued('attack')==0)
end)
test('normal solo deny is independent of ally status',function()
    local s=setup();s.d.v.hp=51;s.d.v.projectiles={}
    check(s.roam.GetDesire()>.8)
    s.ss.v.stunned=true;s.roam.Think()
    check(s:issued('attack',s.d)==1)
end)
test('39.2, one bounded step then one confirmed swing',function()
    local s=setup()
    local b=s.bot.v
    s.bot.xingyiLaneSafetyTrace=true
    check(s:act()==.9)
    check(#s.actions==1 and s.actions[1][1]=='move')
    local p=s.actions[1][2]
    local walk=s.env.GetUnitToLocationDistance(s.bot,p)
    check(walk>86 and walk<95 and s.env.GetUnitToLocationDistance(s.dk,p)<=150)
    check(b.target==nil and s:issued('clear')==0)
    s:step(.033);b.mode=16
    s:act();check(#s.actions==1)
    s:step(.28);b.x,b.y=p.x,p.y
    s:act();check(#s.actions==2 and s:issued('attack',s.dk)==1 and s.actions[2][3]==true)
    check(s.trace[#s.trace]:find('stage=attack',1,true))
    s:step(.033);s:act();s.roam.Think();check(#s.actions==2)
    check(s:issued('clear')==0 and not b.target)
end)
test('already in range, no move and no repeated attack',function()
    local s=setup();s:near();s:act();s:step(.04);s:act()
    check(s:issued('attack',s.dk)==1 and s:issued('move')==0)
end)
test('no renewal while stalled',function()
    local s=setup();s:act()
    for i=1,18 do s:step(.075);s:act() end
    check(#s.actions==1 and s:issued('move')==1)
end)
test('release on mode end, no renewed approach on returning to lane',function()
    local s=setup();s:act();s.roam.OnEnd();s:near();s:step(.033);s:act()
    check(#s.actions==1 and s:issued('move')==1)
end)
test('attack and step use current observations and not old channel target',function()
    local s=setup();s:act();s:step(.11)
    s.ss.v.channel=false;s:near();s:act()
    check(#s.actions==1 and s:issued('move')==1)
end)
test('at next observation a last hit is more important',function()
    local s=setup();s:act();s:step(.31);s:near()
    local c=s.unit{team=3,pid=-1,x=6073,y=-5360,hp=32}
    s.nearby={c};s:act()
    check(s:issued('attack',s.dk)==0 and s:issued('attack',c)==1)
end)
local function changed(scenario,change)
    test('decline '..scenario,function()
        local s=setup()
        change(s,s.bot.v,s.dk.v,s.ss.v)
        s:act()
        check(s:issued('attack',s.dk)==0 and s:issued('move')==0)
    end)
end
changed('different lane',function(s,b)b.lane=2 end)
changed('after 10 minutes',function(s)s.clock=600 end)
changed('dead channeler',function(s,b,d,l)l.dead=true end)
changed('retreating caster',function(s,b,d,l)l.mode=4 end)
changed('low caster health',function(s,b,d,l)l.hp=180 end)
changed('unseen caster',function(s,b,d,l)l.hidden=true end)
changed('illusion channeler',function(s,b,d,l)l.illusion=true end)
changed('unrelated cast',function(s,b,d,l)l.active={GetName=function()return 'teleport'end}end)
changed('no visible cast',function(s,b,d,l)l.active=nil end)
changed('unrelated control',function(s,b,d)d.modifiers={}end)
changed('target hidden',function(s,b,d)d.hidden=true end)
changed('stale modifier after release',function(s,b,d)d.stunned=false end)
changed('target dies',function(s,b,d)d.dead=true end)
changed('target illusion',function(s,b,d)d.modifiers.modifier_illusion=true end)
changed('attack immune target',function(s,b,d)d.immune=true end)
changed('no remaining time observation',function(s)s.dk.NumModifiers=function()return 0 end end)
changed('expired',function(s,b,d)d.modifierDurations[s.lock]=0 end)
changed('unknown duration',function(s,b,d)d.modifierDurations[s.lock]=-1 end)
changed('too late for approach and return',function(s,b,d)d.modifierDurations[s.lock]=1 end)
changed('too far',function(s,b,d)d.y=-5177 end)
changed('no wave',function(s)s.friendly={};s.attackers={} end)
changed('enemy tower',function(s)s.towers={s.unit{team=3,x=6715,y=-5439,tower=true,building=true}} end)
changed('blocked step',function(s)s.env.IsLocationPassable=function()return false end end)
changed('rooted actor',function(s,b)b.rooted=true end)
changed('disarmed actor',function(s,b)b.disarmed=true end)
changed('casting actor',function(s,b)b.casting=true end)
changed('queued action',function(s,b)b.queued=1 end)
changed('not ready before contact',function(s,b)b.last=s.game-.08 end)
changed('unknown projectile',function(s)s.risk.unknownProjectile=true end)
changed('damage in progress',function(s)s.risk.dotDamage=45 end)
changed('possible damage in progress',function(s)s.risk.possibleDotDamage=2 end)
changed('active field',function(s)s.risk.fieldPresent=true end)
changed('existing move to retreat',function(s,b)b.mode=4 end)
changed('risk too high after clearing',function(s)s.risk.damage=480 end)
changed('bonds',function(s,b)b.modifiers={modifier_warlock_fatal_bonds=true} end)
changed('salve',function(s,b)b.modifiers={modifier_flask_healing=true} end)
changed('low health',function(s,b)b.hp=425 end)
changed('actor using attack mode',function(s,b)b.mode=2 end)
changed('already committed',function(s,b)b.action=4;b.activity=1503;b.attackTarget=s.d;b.cycle=.04 end)
changed('new attack target',function(s,b)b.attackTarget=s.wl end)
changed('three opponents',function(s)s.enemies[3]=s.unit{team=3,hero=true,x=6220,y=-5230,pid=7} end)
for _,kind in ipairs({'visibility','commitment','channeling','duration','claim','position','cast','damage','emergency creep','approach'})do
    test('disappears between GetDesire and Think: '..kind,function()
        local s=setup();check(s.roam.GetDesire()==.9)
        local b,d,l=s.bot.v,s.dk.v,s.ss.v
        s:step(.033)
        if kind=='visibility'then d.hidden=true
        elseif kind=='commitment'then b.activity=1503;b.cycle=.06
        elseif kind=='channeling'then l.channel=false
        elseif kind=='duration'then d.modifierDurations[s.lock]=.2
        elseif kind=='claim'then b.target=s.wl
        elseif kind=='position'then d.y=-5100
        elseif kind=='cast'then b.using=true
        elseif kind=='damage'then s.risk.damage=520
        elseif kind=='emergency creep'then s.d.v.hp=53
        elseif kind=='approach'then s.env.IsLocationPassable=function()return false end end
        s.roam.Think()
        check(#s.actions==0)
        if kind=='claim' then check(b.target==s.wl) end
    end)
end
test('repeated queries do not count one caster twice',function()
    local s=setup();s:free();s.allies={s.bot,s.bot,s.ss,s.ss}
    s.d.v.hp,s.d.v.projectiles=180,{}
    s:act();check(s:issued('attack',s.d)==0)
end)
test('tower focus with an unavailable helper is not a joint hit',function()
    local s=setup()
    local c=s.unit{team=3,pid=-1,x=6065,y=-5360,hp=110}
    local t=s.unit{team=2,tower=true,building=true,x=5430,y=-5800,attackTarget=c,damage=142}
    s.nearby,s.towers={c},{t}
    check(not s.x.GetJointCreepTarget(68))
    s:free()
    check(s.x.GetJointCreepTarget(68)==c)
    s.ss.v.stunned=true
    check(not s.x.GetJointCreepTarget(68))
end)
test('the second actor can see the first actor selecting this exact creep',function()
    local s=setup();s:free()
    s.ss.v.target=s.d
    s:act()
    check(s:issued('attack',s.d)==1)
end)
test('do not join a partner who is sufficient alone',function()
    local s=setup();s:free()
    s.ss.v.target,s.ss.v.damage=s.d,119
    s:act();check(s:issued('attack',s.d)==0)
end)
test('visible incoming disable from the other hero cancels the approach',function()
    local s=setup()
    local spell={GetName=function()return 'shadow_shaman_voodoo'end,IsTrained=function()return true end,
        IsHidden=function()return false end,IsPassive=function()return false end,
        GetSpecialValueInt=function()return 0 end,GetSpecialValueFloat=function()return 0 end,
        GetProjectileSpeed=function()return 0 end}
    s.bot.v.projectiles={{caster=s.wl,is_attack=false,ability=spell,location={x=6080,y=-5400}}}
    s:act();check(#s.actions==0)
end)
test('R374 a follow-up deny becomes individually available',function()
    local s=setup()
    s.clock,s.game=543.1,710.2
    local b=s.bot.v
    b.hp,b.maxhp,b.last,b.level,b.damage=813,1100,709.167,5,72
    s.ss.v.hp,s.ss.v.level=839,5
    s.d.v.name,s.d.v.hp,s.d.v.maxhp='npc_dota_creep_goodguys_ranged',25,300
    s.d.v.projectiles={}
    s.dk.v.modifierDurations[s.lock]=.1
    s.risk.damage=457
    s:act()
    check(s:issued('attack',s.d)==1 and s:issued('move')==0)
end)
test('R373 second hold is for retreat, not a new attack',function()
    local s=setup()
    s.clock=55;s.risk.damage=487;s.bot.v.hp=587;s.bot.v.mode=4
    s:near();s:act()
    check(s:issued('attack',s.dk)==0)
end)
test('newer target and ordinary orders have priority',function()
    local s=setup();s:near()
    check(s.roam.GetDesire()==.9)
    s.bot.v.target=s.wl;s.roam.Think()
    check(#s.actions==0 and s.bot.v.target==s.wl)
end)
test('no access to a hidden opponent',function()
    local s=setup()
    s.dk.v.hidden=true
    function s.dk:GetModifierRemainingDuration()error('hidden duration')end
    function s.dk:GetHealth()error('hidden hp')end
    function s.dk:GetLocation()error('hidden position')end
    s:act();check(s:issued('move')==0 and s:issued('attack')==0)
end)
test('public ID only, no foreign skill cooldown used',function()
    local s=setup()
    for _,u in ipairs({s.wl,s.dk})do
        function u:GetAbilityInSlot(i)
            if i==0 then
                return {IsTrained=function()return false end,GetName=function()return 'test_skill' end,
                    GetCooldownTimeRemaining=function()error('enemy cooldown')end}
            end
        end
    end
    s:act();check(s:issued('move')==1)
end)
test('a human teammate cannot be volunteered for a paired attack',function()
    local s=setup();s:free();s.ss.v.human=true
    s:act();check(s:issued('attack',s.d)==0)
end)
test('the help that would land after creep death does not count',function()
    local s=setup();s:free();s.ss.v.projectileSpeed=160
    s.d.v.projectiles[2]={caster=s.unit{team=3,damage=120,projectileSpeed=900},is_attack=true,
        location={x=s.d.v.x+810,y=s.d.v.y}}
    s:act();check(s:issued('attack',s.d)==0)
end)
test('the current ally cannot be used twice after joining another creep',function()
    local s=setup();s:free()
    s.ss.v.target=s.unit{team=2,pid=-1,name='npc_dota_creep_goodguys_melee',x=5933,y=-5534,hp=55}
    s:act();check(s:issued('attack',s.d)==0)
end)
test('middle and post-lane do not inherit the new pair policy',function()
    local s=setup();s.bot.v.lane=2;check(s.x.CanAttackTogether(s.ss))
    s.bot.v.lane=1;s.clock=600;check(s.x.CanAttackTogether(s.ss))
end)
local function refresh(s,newPlayer)
    local u=s.unit(s.dk.v)
    if newPlayer then u.v.pid=newPlayer end
    s.dk,s.enemies[1]=u,u
end
test('refreshed visible hero handle between step and contact',function()
    local s=setup();s:act()
    check(s:issued('move')==1)
    s:step(.31);s:near();refresh(s);s:act()
    check(s:issued('attack',s.dk)==1)
end)
test('refreshed visible hero handle between bid and execution',function()
    local s=setup();s:near()
    check(s.roam.GetDesire()==.9)
    s:step(.033);refresh(s);s.roam.Think()
    check(s:issued('attack',s.dk)==1)
end)
test('same hero name on another player is a different target',function()
    local s=setup();s:near();check(s.roam.GetDesire()==.9)
    s:step(.033);refresh(s,7);s.roam.Think()
    check(#s.actions==0)
end)
test('ambiguous identity cannot authorize a short step',function()
    local s=setup()
    s.dk.v.pid=-1
    s:act();check(#s.actions==0)
end)
local function held(kind)
    local s=setup()
    s:free()
    s.d.v.hp=240
    s.bot.v.mode=2
    s.bot.v.target=s.dk
    s.lock=kind or 'modifier_stunned'
    s.dk.v.modifiers={[s.lock]=true}
    s.dk.v.modifierDurations={[s.lock]=1.65}
    s.dk.v.stunned=s.lock=='modifier_stunned'
    s.dk.v.hexed=not s.dk.v.stunned
    s:near()
    return s
end
test('one in-range swing after an observed stun, same current target',function()
    local s=held()
    s:act()
    check(s:issued('attack',s.dk)==1 and s:issued('move')==0)
end)
test('one in-range swing after hex',function()
    local s=held('modifier_shadow_shaman_voodoo')
    s:act()
    check(s:issued('attack',s.dk)==1)
end)
test('attack cooldown and windup can finish within the observed hold',function()
    local s=setup();s:near()
    s.bot.v.last=s.game-.8
    s:act()
    check(s:issued('attack',s.dk)==1)
end)
test('same selected target in attack mode can finish an allied channel',function()
    local s=setup();s:near()
    s.bot.v.mode,s.bot.v.target=2,s.dk
    s:act();check(s:issued('attack',s.dk)==1)
end)
test('a confirmed engine attack can wait without resubmission',function()
    local s=setup();s:near()
    local b=s.bot.v
    b.last=s.game-.8
    s:act();check(s:issued('attack',s.dk)==1)
    s:step(.1);b.mode,b.action,b.attackTarget=16,4,s.dk
    check(s:act()==.9 and #s.actions==1)
    s:step(.15)
    check(s:act()==.9 and #s.actions==1)
    s:step(.5);b.last=s.game
    check(s:act()==0 and #s.actions==1)
end)
test('submission alone cannot retain the mode',function()
    local s=setup();s:near();s.bot.v.last=s.game-.8
    s:act();s:step(.05);check(s:act()==0 and #s.actions==1)
end)
test('a new last hit can preempt the waiting attack',function()
    local s=setup();s:near();s.bot.v.last=s.game-.8
    s:act()
    s:step(.1);s.bot.v.mode,s.bot.v.action,s.bot.v.attackTarget=16,4,s.dk
    local c=s.unit{team=3,pid=-1,x=6073,y=-5360,hp=32}
    s.nearby={c}
    s:act()
    check(s:issued('attack',c)==1 and s:issued('attack',s.dk)==1)
end)
local function waiting()
    local s=setup();s:near();s.bot.v.last=s.game-.8
    s:act()
    check(s:issued('attack',s.dk)==1)
    s:step(.1);s.bot.v.mode,s.bot.v.action,s.bot.v.attackTarget=16,4,s.dk
    return s
end
test('early channel release cancels only the waiting engine order',function()
    local s=waiting();s.ss.v.channel=false
    s:act();check(s:issued('clear')==1 and s:issued('attack')==1)
    check(s.actions[#s.actions][2]==false,'hard clear')
    s:step(.05);s:act();check(s:issued('clear')==1)
end)
test('unplanned target displacement cannot start a chase',function()
    local s=waiting();s.dk.v.y=s.dk.v.y+200
    s:act();check(s:issued('clear')==1 and s:issued('move')==0)
end)
test('a begun windup survives early release',function()
    local s=waiting();s.bot.v.activity,s.bot.v.cycle=1503,.02
    s.ss.v.channel=false
    s:act();check(s:issued('clear')==0 and s:issued('attack')==1)
end)
test('mode handoff releases the waiting claim',function()
    local s=waiting();s.roam.OnEnd()
    check(s:act()==0 and s:issued('clear')==0)
end)
test('a different current task cannot be cleared',function()
    local s=waiting();s.bot.v.target=s.wl
    s:act();check(s:issued('clear')==0 and s.bot.v.target==s.wl)
end)
test('timeout cannot renew the pending swing',function()
    local s=waiting();s:step(.8)
    s:act();check(s:issued('clear')==1 and s:issued('attack')==1)
end)
test('waiting on a different engine target has no ownership',function()
    local s=waiting();s.bot.v.attackTarget=s.wl
    s.ss.v.channel=false
    s:act();check(s:issued('clear')==0)
end)
test('current unseen target can be released without hidden-state queries',function()
    local s=waiting();s.dk.v.hidden=true
    function s.dk:GetLocation()error('hidden position')end
    function s.dk:GetModifierRemainingDuration()error('hidden duration')end
    s:act();check(s:issued('clear')==1)
end)
test('stun with no remaining duration cannot nominate a hit',function()
    local s=held();s.dk.v.modifierDurations={}
    s:act();check(#s.actions==0)
end)
test('free root alone cannot suppress a caster',function()
    local s=held();s.dk.v.stunned=false;s.dk.v.rooted=true
    s.dk.v.modifiers={modifier_rooted=true}
    s.dk.v.modifierDurations={modifier_rooted=3}
    s:act();check(#s.actions==0)
end)
test('waiting too long still loses the opportunity',function()
    local s=setup();s:near();s.bot.v.last=s.game+.4
    s:act();check(#s.actions==0)
end)
test('ordinary current target is preserved',function()
    local s=held();s.bot.v.target=s.wl
    s:act();check(#s.actions==0 and s.bot.v.target==s.wl)
end)
test('a short step must still precede the exact target attack',function()
    local s=held()
    s.bot.v.y=s.bot.v.y-60
    s:act();check(s:issued('move')==1 and s:issued('attack')==0)
    local point=s.actions[1][2]
    s:step(.25);s.bot.v.mode,s.bot.v.x,s.bot.v.y=16,point.x,point.y
    s:act();check(s:issued('attack',s.dk)==1)
end)
test('attack mode without a selected hero cannot acquire one',function()
    local s=held();s.bot.v.target=nil
    s:act();check(#s.actions==0)
end)
test('a new queued spell releases the old waiting claim',function()
    local s=waiting();s.bot.v.queued=1
    s:act();check(s:issued('clear')==0)
    s.bot.v.queued=0;s.ss.v.channel=false
    s:step(.05);check(s:act()==0 and s:issued('clear')==0)
end)
test('same target selected by another attack after a handoff is not reclaimed',function()
    local s=waiting();s.bot.v.attackTarget=s.wl;s:act()
    s.bot.v.attackTarget=s.dk;s.ss.v.channel=false
    s:step(.05);check(s:act()==0 and s:issued('clear')==0)
end)
test('repeated public source in the hero scan cannot hide the opportunity',function()
    local s=held();s.enemies={s.dk,s.wl,s.dk}
    s:act();check(s:issued('attack',s.dk)==1)
end)

local function ranged()
    local s=setup()
    s:free()
    local b=s.bot.v
    b.name,b.range,b.point,b.speed,b.interval='npc_dota_hero_shadow_shaman',400,.3,1.2,1.417
    s.x.IsSpecialCarry=function()return false end
    s.x.IsSpecialSupport=function()return true end
    s.ss.v.name='npc_dota_hero_skeleton_king'
    s.d.v.hp=400
    s.dk.v.stunned,s.dk.v.modifiers=false,{}
    return s
end
test('idle ranged support spends one in-range attack without walking',function()
    local s=ranged()
    s:act()
    check(s:issued('attack',s.dk)==1 and s:issued('move')==0)
end)
test('a ranged poke does not move to extend its reach',function()
    local s=ranged();s.dk.v.y=-5000;s.wl.v.y=-4900
    s:act();check(#s.actions==0)
end)
test('an own last hit precedes the hero attack',function()
    local s=ranged()
    local c=s.unit{team=3,pid=-1,x=6073,y=-5360,hp=32}
    s.nearby={c};s:act()
    check(s:issued('attack',c)==1 and s:issued('attack',s.dk)==0)
end)
test('a nearby core tail hit blocks the otherwise idle support shot',function()
    local s=ranged()
    s.ss.v.x,s.ss.v.y=6068,-5439
    local c=s.unit{team=3,pid=-1,x=6070,y=-5400,hp=32}
    local normal=s.bot.GetNearbyLaneCreeps
    function s.ss:GetNearbyLaneCreeps(_,enemy)return enemy and {c}or{}end
    function s.ss:GetAttackPoint()return .2 end
    function s.ss:GetAttackSpeed()return 1 end
    function s.ss:GetAttackProjectileSpeed()return 900 end
    function s.ss:GetLastAttackTime()return 0 end
    function s.ss:GetSecondsPerAttack()return 1.5 end
    s:act();check(#s.actions==0)
end)
test('enemy creeps that may switch aggro are included',function()
    local s=ranged()
    s.attackers={s.unit{team=3,pid=-1,name='npc_dota_creep_badguys_melee',
        x=6068,y=-5439,damage=150,range=150,point=.1,interval=1.5}}
    s:act();check(#s.actions==0)
end)
test('an already focused creep is not charged a second time',function()
    local s=ranged()
    s.attackers={s.unit{team=3,pid=-1,name='npc_dota_creep_badguys_melee',
        x=6068,y=-5439,damage=150,range=150,point=.1,interval=1.5,attackTarget=s.bot}}
    s:act();check(s:issued('attack',s.dk)==1)
end)
test('a nearby disabled ally is not promised as reinforcement',function()
    local s=ranged();s.ss.v.stunned=true
    s:act();check(#s.actions==0)
end)
test('a currently busy allied shot can be joined on the same hero',function()
    local s=ranged()
    s.ss.v.activity,s.ss.v.cycle,s.ss.v.attackTarget=1503,.05,s.dk
    s:act();check(s:issued('attack',s.dk)==1)
end)
test('a nearby enemy disable can close the free-shot window',function()
    local s=ranged()
    local kit=dofile('tests/baseline/patch742_fixture.lua')('skeleton_king')
    local a=kit.ability('dragon_knight_dragon_tail')
    a.trained=true
    function a:GetCooldownTimeRemaining()error('private cooldown')end
    function s.dk:GetAbilityInSlot(i)if i==1 then return a end end
    function s.dk:GetMana()return 100 end
    s:act();check(#s.actions==0)
end)
test('a current spell or resource task is not replaced',function()
    local s=ranged();s.bot.v.target=s.d
    s:act();check(s:issued('attack',s.dk)==0 and s.bot.v.target==s.d)
end)
test('attack immunity leaves no fallback chase',function()
    local s=ranged()
    s.dk.v.immune,s.wl.v.immune=true,true
    s:act();check(#s.actions==0)
end)
test('reflecting damage is not treated as a free shot',function()
    local s=ranged()
    s.dk.v.modifiers={modifier_item_blade_mail_reflect=true};s.wl.v.immune=true
    s:act();check(#s.actions==0)
end)
test('normal attack mode remains with its existing owner',function()
    local s=ranged();s.bot.v.mode=2
    s:act();check(#s.actions==0)
end)
test('no ordinary shot while the previous attack is cooling down',function()
    local s=ranged();s.bot.v.last=s.game
    s:act();check(#s.actions==0)
end)
test('an ordinary ranged attack is observed without waiting for enemy control',function()
    local s=ranged();s:act();check(#s.actions==1)
    s:step(.05);s.bot.v.mode,s.bot.v.action,s.bot.v.attackTarget=16,4,s.dk
    check(s:act()==.9 and #s.actions==1)
    s:step(.1);s.bot.v.activity,s.bot.v.cycle=1503,.02
    check(s:act()==.9 and #s.actions==1)
    s:step(.15);s.bot.v.last=s.game
    check(s:act()==0 and #s.actions==1)
end)
test('ranged target displacement releases the original order',function()
    local s=ranged();s:act()
    s:step(.05);s.bot.v.mode,s.bot.v.action,s.bot.v.attackTarget=16,4,s.dk
    s.dk.v.y=-5000
    s:act();check(s:issued('clear')==1 and s:issued('move')==0)
end)
test('a hidden opponent is not queried for a ranged candidate',function()
    local s=ranged();s.dk.v.hidden=true;s.wl.v.immune=true
    function s.dk:GetHealthRegen()error('fog regen')end
    function s.dk:GetLocation()error('fog position')end
    s:act();check(#s.actions==0)
end)
test('a new last hit still preempts the pending ranged shot',function()
    local s=ranged();s:act()
    s:step(.05);s.bot.v.mode,s.bot.v.action,s.bot.v.attackTarget=16,4,s.dk
    local c=s.unit{team=3,pid=-1,x=6073,y=-5360,hp=32}
    s.nearby={c};s:act()
    check(s:issued('attack',c)==1 and s:issued('attack',s.dk)==1)
end)
local function tail(s,mp)
    local kit=dofile('tests/baseline/patch742_fixture.lua')('skeleton_king')
    local a=kit.ability('dragon_knight_dragon_tail')
    a.trained=true
    function a:GetCooldownTimeRemaining()error('private cooldown')end
    function s.dk:GetAbilityInSlot(i)if i==1 then return a end end
    function s.dk:GetMana()return mp end
    return a
end
test('a publicly spent lane control does not block the free swing',function()
    local s=ranged();local a=tail(s,100)
    s:act();check(#s.actions==0)
    local obs=s.bot.publicInterruptCasts
    local key=s.j.GetObservedSourceKey(s.bot,s.dk)
    obs.sources[key].untilReady[a:GetName()]={at=s.clock+5,level=a:GetLevel(),laneOnly=true}
    s:step(.033)
    s:act();check(s:issued('attack',s.dk)==1)
end)
local function wand(s,n)
    local item={}
    function item:GetName()return 'item_magic_wand' end
    function item:GetCurrentCharges()return n end
    function item:IsTrained()return true end
    function item:IsHidden()return false end
    function item:IsPassive()return false end
    function item:GetSpecialValueFloat()return 0 end
    function item:IsFullyCastable()error('private enemy castability')end
    function s.dk:GetItemInSlot(i)if i==3 then return item end end
end
test('a visible charge can make the countercontrol immediate',function()
    local s=ranged();tail(s,60);wand(s,1)
    s:act();check(#s.actions==0)
end)
test('empty charges and insufficient mana leave the ordinary attack available',function()
    local s=ranged();tail(s,60);wand(s,0)
    s:act();check(s:issued('attack',s.dk)==1)
end)
test('melee follow-up uses the same publicly witnessed cooldown',function()
    local s=setup()
    s.dk.v.name='npc_dota_hero_warlock'
    s.wl.v.name='npc_dota_hero_dragon_knight'
    local kit=dofile('tests/baseline/patch742_fixture.lua')('skeleton_king')
    local a=kit.ability('dragon_knight_dragon_tail');a.trained=true
    function a:GetCooldownTimeRemaining()error('private cooldown')end
    function s.wl:GetAbilityInSlot(i)if i==1 then return a end end
    function s.wl:GetMana()return 200 end
    s:act();check(#s.actions==0)
    local key=s.j.GetObservedSourceKey(s.bot,s.wl)
    s.bot.publicInterruptCasts.sources[key].untilReady[a:GetName()]={at=s.clock+5,level=a:GetLevel(),laneOnly=true}
    s:step(.033);s:act();check(s:issued('move')==1)
end)
test('friendly lane creeps cannot add hostile aggro damage',function()
    local s=ranged()
    s.d.v.damage=1000
    s.attackers={s.d}
    s:act();check(s:issued('attack',s.dk)==1)
end)

local function contactScene(distance)
    local s=setup()
    local b,d=s.bot.v,s.dk.v
    b.x,b.y,b.hp,b.maxhp,b.last,b.boundRadius=0,0,1000,1000,0,24
    d.x,d.y,d.boundRadius=distance,0,24
    d.modifierDurations[s.lock]=2.4
    s.ss.v.x,s.ss.v.y=-120,0
    s.wl.v.x,s.wl.v.y=2500,0
    s.enemies={s.dk};s.attackers={}
    s.d.v.x,s.d.v.y,s.d.v.hp,s.d.v.projectiles=100,100,500,{}
    s.nearby={};s.friendly={s.d}
    s.risk.damage,s.risk.heroDamage,s.risk.minionDamage=0,0,0
    return s
end
test('7029 stationary melee contact at188 submits one hit without a move',function()
    local s=contactScene(188);s:act()
    check(s:issued('attack',s.dk)==1 and s:issued('move')==0)
end)
test('the exact public contact boundary remains in range',function()
    local s=contactScene(198);s:act()
    check(s:issued('attack',s.dk)==1 and s:issued('move')==0)
end)
test('one unit beyond contact still needs the existing bounded step',function()
    local s=contactScene(199);s:act()
    check(s:issued('attack',s.dk)==0 and s:issued('move')==1)
end)
test('the sum is read from current bodies instead of a fixed fifty',function()
    local s=contactScene(180);s.dk.v.boundRadius=8;s:act()
    check(s:issued('attack',s.dk)==1 and s:issued('move')==0)
end)
test('a larger public body has its own contact radius',function()
    local s=contactScene(210);s.dk.v.boundRadius=48;s:act()
    check(s:issued('attack',s.dk)==1 and s:issued('move')==0)
end)
test('missing target radius falls back to nominal contact without inventing a body',function()
    local s=contactScene(188);s.dk.GetBoundingRadius=nil
    local range,known=s.j.GetAttackContactRange(s.bot,s.dk)
    check(range==150 and not known);s:act()
    check(s:issued('attack',s.dk)==0 and s:issued('move')==1)
end)
for _,bad in ipairs({-1,math.huge,0/0})do
 test('invalid public radius cannot widen contact '..tostring(bad),function()
    local s=contactScene(188);s.dk.v.boundRadius=bad
    local range,known=s.j.GetAttackContactRange(s.bot,s.dk)
    check(range==150 and not known)
 end)
end
test('a failed getter does not become zero-radius certification',function()
    local s=contactScene(188);s.dk.GetBoundingRadius=function()error('unavailable radius')end
    local range,known=s.j.GetAttackContactRange(s.bot,s.dk)
    check(range==150 and not known)
end)
test('a hidden target never discloses its body',function()
    local s=contactScene(188);s.dk.v.hidden=true
    s.dk.GetBoundingRadius=function()error('hidden radius')end
    local range,known=s.j.GetAttackContactRange(s.bot,s.dk)
    check(range==150 and not known)
end)
test('a hidden attacker never discloses either range or body',function()
    local s=contactScene(188);s.dk.v.hidden=true
    s.dk.GetAttackRange=function()error('hidden attack range')end
    local range,known=s.j.GetAttackContactRange(s.dk,s.bot)
    check(range==0 and not known)
end)
test('confirmed waiting attack at188 is retained without an extra move or cancel',function()
    local s=contactScene(188);s:act();check(s:issued('attack',s.dk)==1)
    s.bot.v.attackTarget,s.bot.v.action,s.bot.v.activity,s.bot.v.mode=s.dk,4,1500,16
    s:step(.033);s:act()
    check(s:issued('attack',s.dk)==1 and s:issued('move')==0 and s:issued('clear')==0)
end)
test('leaving actual contact still cancels our unstarted waiting hit once',function()
    local s=contactScene(188);s:act();check(s:issued('attack',s.dk)==1)
    s.bot.v.attackTarget,s.bot.v.action,s.bot.v.activity,s.bot.v.mode=s.dk,4,1500,16
    s.dk.v.x=240;s:step(.033);s:act()
    check(s:issued('clear')==1 and s:issued('attack',s.dk)==1)
end)
test('begun windup at contact is not canceled',function()
    local s=contactScene(188);s:act()
    s.bot.v.attackTarget,s.bot.v.action,s.bot.v.activity,s.bot.v.mode=s.dk,4,1503,16
    s:step(.033);s:act();check(s:issued('clear')==0)
end)
test('one short step is measured from contact and then hands off to one hit',function()
    local s=contactScene(260);s:act()
    check(s:issued('move')==1 and s:issued('attack',s.dk)==0)
    local point=s.actions[1][2]
    check(math.abs(s.env.GetUnitToLocationDistance(s.bot,point)-74)<.001)
    s:step(.24);s.bot.v.x,s.bot.v.y,s.bot.v.mode=point.x,point.y,16
    s:act();check(s:issued('attack',s.dk)==1 and s:issued('move')==1)
end)
test('beyond the same short-step allowance remains rejected',function()
    local s=contactScene(310);s:act();check(#s.actions==0)
end)
test('contact avoids walking away the last valid control window',function()
    local s=contactScene(188);s.dk.v.modifierDurations[s.lock]=.7
    s:act();check(s:issued('attack',s.dk)==1 and s:issued('move')==0)
end)
test('insufficient time for a real windup is still rejected',function()
    local s=contactScene(188);s.dk.v.modifierDurations[s.lock]=.3
    s:act();check(#s.actions==0)
end)
test('a current deny is not displaced by expanded contact',function()
    local s=contactScene(188);s.d.v.hp=30;s:act()
    check(s:issued('attack',s.dk)==0)
end)
local function rangedContact(distance)
    local s=ranged();local b=s.bot.v
    b.x,b.y,b.hp,b.maxhp,b.last,b.boundRadius=0,0,1000,1000,0,24
    s.dk.v.x,s.dk.v.y,s.dk.v.boundRadius=distance,0,24
    s.wl.v.x,s.wl.v.y=2500,0
    s.ss.v.x,s.ss.v.y=-120,0
    s.enemies={s.dk};s.attackers={};s.nearby={}
    s.d.v.x,s.d.v.y,s.d.v.hp,s.d.v.projectiles=100,100,500,{}
    s.risk.damage,s.risk.heroDamage,s.risk.minionDamage=0,0,0
    return s
end
test('idle ranged attack at440 uses real contact and stays in place',function()
    local s=rangedContact(440);s:act()
    check(s:issued('attack',s.dk)==1 and s:issued('move')==0)
end)
test('a ranged target beyond contact does not create a chase',function()
    local s=rangedContact(449);s:act()
    check(s:issued('attack',s.dk)==0 and s:issued('move')==0)
end)
local function physicalScene(distance,range,radius,tower)
    local s=contactScene(distance)
    s.nearby,s.friendly,s.attackers,s.allies={},{},{},{s.bot}
    s.bot.v.x,s.bot.v.y,s.bot.v.boundRadius=0,0,24
    local u=s.dk
    u.v.x,u.v.y,u.v.range,u.v.boundRadius=distance,0,range,radius
    u.v.stunned,u.v.modifiers,u.v.damage,u.v.point=false,{},100,.5
    u.v.team,u.v.attackTarget=3,s.bot
    if tower then
        u.v.hero,u.v.building,u.v.tower=false,true,true
        s.enemies={};s.towers={u}
    else s.enemies={u};s.towers={}end
    return s,u
end
test('enemy melee damage uses the same public contact at190',function()
    local s=physicalScene(190,150,24,false)
    local risk=s.realThreatBudget(s.bot,.51,nil,true)
    check(risk.heroDamage==100 and risk.damage==100 and not risk.unknownPhysicalContact)
end)
test('enemy ranged damage uses the same public contact at640',function()
    local s=physicalScene(640,600,24,false)
    local risk=s.realThreatBudget(s.bot,.51,nil,true)
    check(risk.heroDamage==100 and risk.damage==100)
end)
test('a visible tower at800 is not out of range just because panel range is700',function()
    local s=physicalScene(800,700,144,true)
    local risk=s.realThreatBudget(s.bot,.51,nil,true)
    check(risk.towerDamage==100 and risk.damage==100)
end)
test('missing physical geometry denies a new stationary commitment without invented lethal damage',function()
    local s,u=physicalScene(190,150,24,false);u.GetBoundingRadius=nil
    local risk=s.realThreatBudget(s.bot,.51,nil,true)
    check(risk.unknownPhysicalContact and risk.unsafe and not risk.disengage)
end)

test('finite radii that overflow when added do not certify contact',function()
    local s=contactScene(188);s.bot.v.boundRadius,s.dk.v.boundRadius=1e308,1e308
    local range,known=s.j.GetAttackContactRange(s.bot,s.dk)
    check(range==150 and not known)
end)

-- R418 183.867 follow-up. Nearest pre-order wave snapshot at
-- 183.533, hero health and threat from 183.667. Creep rolls are fitted.
local function counterHits()
    local s=setup();s.clock,s.game=183.867,329.9
    local b,d=s.bot.v,s.dk.v
    b.x,b.y,b.hp,b.maxhp,b.boundRadius=6023,-4616,523,740,24
    d.x,d.y,d.hp,d.maxhp,d.boundRadius=6067,-4457,772,860,24
    d.modifiers={modifier_stunned=true,modifier_skeleton_king_hellfire_blast=true}
    d.modifierNames={'modifier_stunned'};d.modifierDurations={modifier_stunned=1}
    s:free();s.friendly={};s.d.v.projectiles={}
    s.risk.damage,s.risk.heroDamage,s.risk.minionDamage=256.2,256.2,0
    s.attackers={}
    for _,distance in ipairs({187,238,240})do
        local u=s.unit{team=3,pid=-1,name='npc_dota_creep_badguys_melee',x=b.x+distance,y=b.y,
            hp=392,maxhp=550,range=100,damage=14,interval=1.2,point=.56,move=325}
        s.attackers[#s.attackers+1]=u
    end
    s.nearby=s.attackers
    return s
end
test('R418 extra exposure breaks the reserve on a nonlethal attack',function()
    local s=counterHits();s:act();check(s:issued('attack',s.dk)==0 and s:issued('move')==0)
end)
test('R418 do not spend a lethal reserve on an optional finisher',function()
    local s=counterHits();s.dk.v.hp=10;for _,u in ipairs(s.attackers)do u.v.damage=95 end
    s:act();check(s:issued('attack',s.dk)==0)
end)
test('R418 no hidden creep location is read',function()
    local s=counterHits()
    for _,u in ipairs(s.attackers)do
        u.v.hidden=true;u.GetAttackTarget=function()error('hidden target read')end
    end
    s.friendly={s.d};s.d.v.x=s.bot.v.x+310;s.d.v.y=s.bot.v.y;s.nearby={}
    s:act();check(s:issued('attack',s.dk)==1)
end)
test('R418 preserve a safe hit in the same wave',function()
    local s=counterHits();s.bot.v.hp=735;s:act();check(s:issued('attack',s.dk)==1)
end)
test('R418 preserve a confirmed lethal swing',function()
    local s=counterHits();s.dk.v.hp=10;s:act();check(s:issued('attack',s.dk)==1)
end)
test('R418 focus already priced does not enter exposure twice',function()
    local s=counterHits();for _,u in ipairs(s.attackers)do u.v.attackTarget=s.bot end
    s.risk.minionDamage=84;s.risk.heroDamage=172.2;s:act();check(s:issued('attack',s.dk)==1)
end)
test('R418 new visible creeps between bid and issue veto the hit',function()
    local s=counterHits();local a=s.attackers;s.attackers={}
    check(s.roam.GetDesire()>0);s.attackers=a;s.roam.Think();check(s:issued('attack',s.dk)==0)
end)
test('R418 duplicates only count once',function()
    local s=counterHits();local u=s.attackers[1];s.attackers={u,u,u}
    s:act();check(s:issued('attack',s.dk)==1)
end)
test('R418 far units do not deny the hit',function()
    local s=counterHits();for _,u in ipairs(s.attackers)do u.v.x=s.bot.v.x+510 end
    s:act();check(s:issued('attack',s.dk)==1)
end)
test('R418 preserve a ready last hit instead of hitting the disabled hero',function()
    local s=counterHits();s.attackers[1].v.hp=5;s.attackers[1].v.x=s.bot.v.x+90
    s:act();check(s:issued('attack',s.dk)==0)
end)
print('Lane paired creep and control: '..passed..' passed, '..#errors..' failed')
if #errors>0 then error(table.concat(errors,'\n')) end
