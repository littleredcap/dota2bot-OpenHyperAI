-- R375 525.133, last sample before 525.167. Current heading and spell
-- timing are observed. Enemy ability readiness uses public inputs only.
local scene=dofile('tests/baseline/lane_blast_fixture.lua')
local passed,failed=0,{}
local function test(name,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else failed[#failed+1]=name..': '..tostring(err) end
end
local function at(s,mode,hp,mp)
    local b=s.bot.v
    b.x,b.y,b.mode,b.hp,b.mana,b.activity,b.attackTarget,b.target=0,0,mode,hp,mp,1500,nil,nil
    b.action,b.last=0,0
    s.friendly,s.nearby={},{}
    s.ss=s.unit{hero=true,team=2,pid=3,name='npc_dota_hero_shadow_shaman',
        x=632,y=0,mode=4,activity=1502,recentDamage=true,range=400,damage=84,hp=611,maxhp=860}
    function s.ss:IsMagicImmune()return self.v.magicImmune end
    function s.ss:IsFacingLocation()return self.v.turned==true end
    function s.ss:GetActiveModeDesire()return .9 end
    s.allies={s.bot,s.ss}
    function s.dk:GetEstimatedDamageToTarget()return 201 end
    function s.wl:GetEstimatedDamageToTarget()return 180 end
    local scan=s.bot.GetNearbyHeroes
    function s.bot:GetNearbyHeroes(radius,enemy,mode)
        local list=scan(self,radius,enemy)
        if mode~=s.env.BOT_MODE_ATTACK then return list end
        local actors={}
        for _,a in ipairs(list)do
            if a~=s.bot and a:GetActiveMode()==mode then actors[#actors+1]=a end
        end
        return actors
    end
    function s.stun:GetCooldownTimeRemaining()error('private cooldown') end
    s.stun.trained=true
    s.env.GetTeamPlayers=function()return {2,3}end
    s.env.GetTeamMember=function(i)return s.allies[i] end
    function s.bot:WasRecentlyDamagedByTower()return false end
    function s.dk:GetManaRegen()return self.v.mpRegen or 2.39 end
    function s.dk:GetActualIncomingDamage(raw,k)return raw*(k==2 and .72 or .5)end
end
local function cover()
    local s=scene()
    at(s,1,933,131.94)
    s.clock=525.167
    local b,e=s.bot.v,s.dk.v
    b.x,b.y=6405,-3998
    s.ss.v.x,s.ss.v.y=5846,-4292
    e.x,e.y,e.mana,e.activity,e.hexed=6227,-4195,66.81,1502,true
    b.last=s.game-.4;b.damage=81
    s.melee=s.unit{pid=-1,team=3,x=6413,y=-4130,hp=132,maxhp=562}
    s.nearby={s.melee,s.unit{pid=-1,team=3,x=6344,y=-4103,hp=355,maxhp=562}}
    e.modifiers={modifier_shadow_shaman_voodoo=true}
    e.modifierDurations={modifier_shadow_shaman_voodoo=.366}
    s.wl.v.x,s.wl.v.y=6186,-3703
    b.modifiers={modifier_warlock_fatal_bonds=true}
    s.ss.v.modifiers={modifier_warlock_fatal_bonds=true}
    return s
end
local function tp()
    local s=scene()
    at(s,2,805,223)
    s.clock=550.067
    local b,d,y=s.bot.v,s.dk.v,s.ss.v
    b.damage,b.target,b.attackTarget,b.recentDamage=81,s.dk,s.dk,false
    d.x,d.y,d.hp,d.maxhp,d.regen=144,0,95,1240,10.028
    d.channel=true;d.modifiers={modifier_teleporting=true};d.modifierDurations={modifier_teleporting=1.233}
    y.x,y.mode,y.attackTarget,y.activity=-302,2,s.dk,1500
    s.enemies={s.dk}
    return s
end
local function dispatch(s,motive)
    s.module.SkillsComplement()
    local cast,clear=0,0
    for _,a in ipairs(s.actions)do
        if a[1]=='cast'then
            cast=cast+1;assert(a[2]==s.q and a[3]==s.dk,'target')
        elseif a[1]=='clear' then clear=clear+1 end
    end
    local expected=motive and 1 or 0
    assert(cast==expected and clear==expected,'orders '..cast..' clears '..clear..' '..table.concat(s.trace,' / '):sub(-260))
    if motive then
        for _,line in ipairs(s.trace)do
            if line:find('[XY WK-cast]',1,true)and line:find('motive='..motive,1,true)then return end
        end
        error('wrong motive')
    end
end
test('525.167 before hex expires and before mana returns',function()
    local s=cover()
    assert(s.dk:GetMana()<s.stun:GetManaCost() and s.bot:GetMana()<2*s.q:GetManaCost())
    dispatch(s,'ally-cover')
    s.module.SkillsComplement()
    assert(#s.actions==2,'same queued cast twice')
end)
test('pending hero projectile before first direct hit',function()
    local s=cover();s.ss.v.recentDamage=false
    s.ss.v.projectiles={{caster=s.wl,is_attack=true}}
    dispatch(s,'ally-cover')
end)
test('525.533 after hex, just before swapping to a creep',function()
    local s=cover();s.dk.v.hexed=false;s.dk.v.modifiers={}
    s.dk.v.x,s.dk.v.y,s.dk.v.mana=6098,-3998,67.81;s.ss.v.x,s.ss.v.y=5649,-3998
    dispatch(s,'ally-cover')
end)
for _,x in ipairs({
    {'525.800 swing under way',function(s)s.bot.v.activity=1503;s.bot.v.cycle=.09;s.bot.v.attackTarget=s.c end},
    {'526.2 left range',function(s)s.dk.v.x=5869 end},
    {'a later hex',function(s)s.dk.v.modifierDurations.modifier_shadow_shaman_voodoo=1.53 end},
    {'unknown hex duration',function(s)s.dk.v.modifierDurations={} end},
    {'wrong direction',function(s)s.ss.v.turned=true end},
    {'running elsewhere',function(s)s.dk.IsFacingLocation=function()return false end end},
    {'not withdrawing',function(s)s.ss.v.mode=1 end},
    {'no recent contact',function(s)s.ss.v.recentDamage=false end},
    {'unreachable ally',function(s)s.ss.v.x=1390 end},
    {'ally magic immune',function(s)s.ss.v.magicImmune=true end},
    {'dead ally',function(s)s.ss.v.dead=true end},
    {'out of mana beyond the control window',function(s)s.dk.v.mana=42 end},
    {'zero regen',function(s)s.dk.v.mpRegen=0 end},
    {'no trained control',function(s)s.stun.level=0;s.stun.trained=false end},
    {'has already released control',function(s)
        s.j.ShouldDisengageLane(s.bot)
        local h=s.bot.publicInterruptCasts.sources[s.j.GetObservedSourceKey(s.bot,s.dk)]
        h.untilReady[s.stun:GetName()]={at=s.clock+4,level=s.stun:GetLevel()}
    end},
    {'hero cannot afford first cast',function(s)s.bot.v.mana=92;s.q.castable=false end},
    {'active queue',function(s)s.bot.v.queued=1 end},
    {'protected attack',function(s)s.bot.v.activity=1504;s.bot.v.cycle=.02 end},
    {'priority last hit',function(s)s.c.v.x,s.c.v.y=6413,-4130;s.c.v.team=3;s.c.v.hp=20;s.nearby={s.c}end},
    {'enemy already in range and ready',function(s)
        s.dk.v.hexed=false;s.dk.v.modifiers={};s.dk.v.mana=150;s.ss.v.x,s.ss.v.y=6170,-4195
    end},
    {'in flight ally stun',function(s)s.dk.v.projectiles={{caster=s.bot,ability=s.q,location={x=6227,y=-4194},is_attack=false}}end},
    {'not in early window',function(s)s.clock=600 end},
    {'mid lane',function(s)s.bot.v.lane=2 end},
    {'invisible enemy',function(s)
        s.dk.v.hidden=true
        s.dk.GetLocation=function()error('fog position')end
        s.dk.GetMana=function()error('fog mana')end
    end},
    {'target goes immune',function(s)s.dk.v.magicImmune=true end},
    {'no second writer on stale plan',function(s)
        local old=s.module.ConsiderQ
        s.module.ConsiderQ=function(...)
            local d,t,m,p=old(...)
            s.ss.v.mode=1
            return d,t,m,p
        end
    end},
})do test(x[1],function()local s=cover();x[2](s);dispatch(s)end)end
local function movingAway()
    local s=cover()
    s.dk.v.hexed=false;s.dk.v.modifiers={}
    s.ss.v.move,s.dk.v.move=550,250
    return s
end
test('straight escape already outruns an out-of-range pursuer',function()
    dispatch(movingAway())
end)
test('higher move speed does not rule out a control already in range',function()
    local s=movingAway();s.ss.v.x,s.ss.v.y=6170,-4195
    dispatch(s,'ally-cover')
end)
test('R375 temporary hex speed, word and bonds before the first projectile lands',function()
    local s=cover()
    s.dk.v.silenced=true
    s.ss.v.move,s.dk.v.move=330,140
    s.bot.v.modifiers.modifier_warlock_shadow_word=true
    s.bot.v.modifierDurations={modifier_warlock_shadow_word=7}
    s.ss.v.recentDamage=false
    s.ss.v.projectiles={{caster=s.wl,is_attack=true}}
    dispatch(s,'ally-cover')
end)
test('a second control with zero regeneration cannot invalidate the first',function()
    local s=cover()
    s.dk.v.mana=75;s.dk.v.mpRegen=0;s.dk.v.move=140
    function s.dk:GetAbilityInSlot(i)
        if i==1 then return s.stun elseif i==2 then return s.q end
    end
    dispatch(s,'ally-cover')
end)
test('R374 both allies target teleporting enemy, no shots released',function()
    local s=tp()
    assert(s.j.IsAllyCanKill(s.dk),'ordinary targeting model should still apply outside interrupt')
    dispatch(s,'interrupt')
end)
test('positive public duration even if channel boolean lags',function()
    local s=tp();s.dk.v.channel=false;dispatch(s,'interrupt')
end)
test('already launched lethal shot leaves the queue alone',function()
    local s=tp();s.ss.v.damage=250
    s.dk.v.projectiles={{caster=s.ss,location={x=0,y=0},is_attack=true}}
    dispatch(s)
end)
test('shot too late to stop TP',function()
    local s=tp();s.ss.v.damage=250;s.ss.v.projectileSpeed=200
    s.dk.v.projectiles={{caster=s.ss,location={x=-200,y=0},is_attack=true}}
    dispatch(s,'interrupt')
end)
test('missing TP duration',function()local s=tp();s.dk.v.modifierDurations={};dispatch(s)end)
test('late TP',function()local s=tp();s.dk.v.modifierDurations.modifier_teleporting=.35;dispatch(s)end)
test('TP spell block',function()local s=tp();s.dk.v.modifiers.modifier_item_sphere_target=true;dispatch(s)end)
-- A bounded sensitivity case. The ally swing, cooldown evidence and creep
-- geometry must be supplied; a target lock alone cannot promise a follow-up.
local function focus()
    local s=tp()
    s.clock,s.game=543.567,748
    local b,d,y=s.bot.v,s.dk.v,s.ss.v
    b.mana,b.hp,b.move,b.last=215,816,330,s.game-.1
    d.x,d.hp,d.regen,d.channel,d.modifiers,d.move=317,213,10.028,false,{},345
    y.x,y.mode,y.activity,y.cycle,y.point,y.speed,y.projectileSpeed=0,1,1503,.1,.3,1.1,900
    s.c.v.x,s.c.v.y,s.c.v.hp=120,0,430
    s.friendly={s.c}
    s.j.ShouldDisengageLane(s.bot)
    local h=s.bot.publicInterruptCasts.sources[s.j.GetObservedSourceKey(s.bot,s.dk)]
    h.untilReady[s.stun:GetName()]={at=544.367,level=1}
    return s
end
test('R374 543.567 marginal pursuit needs a lower-bound margin',function()
    local s=focus();dispatch(s)
end)
test('a closer exchange with the ally winding up can spend the second-cast reserve',function()
    local s=focus();s.dk.v.x,s.dk.v.hp=255,192
    dispatch(s,'pursuit')
end)
for _,x in ipairs({
    {'ally merely selected a target',function(s)s.ss.v.activity=1500 end},
    {'ally retreated',function(s)s.ss.v.mode=4 end},
    {'ally out of attack range',function(s)s.ss.v.x=-300 end},
    {'ally casting',function(s)s.ss.v.casting=true end},
    {'ally using an item',function(s)s.ss.v.using=true end},
    {'ally asleep',function(s)s.ss.v.nightmared=true end},
    {'ally disabled',function(s)s.ss.v.stunned=true end},
    {'no released-control receipt',function(s)s.bot.publicInterruptCasts.sources[s.j.GetObservedSourceKey(s.bot,s.dk)].untilReady={}end},
    {'not enough time to swing',function(s)s.bot.v.last=s.game;s.bot.v.interval=4 end},
    {'cannot reach enemy',function(s)s.bot.v.move=80 end},
    {'too much regeneration',function(s)s.dk.v.regen=40 end},
    {'too much armor',function(s)s.dk.GetActualIncomingDamage=function(_,d,k)return d*(k==2 and .72 or .12)end end},
    {'active link',function(s)s.bot.v.modifiers={modifier_warlock_fatal_bonds=true} end},
    {'no nearby wave',function(s)s.friendly={} end},
    {'valuable creep',function(s)s.c.v.hp=20 end},
    {'enemy tower',function(s)s.towers={s.unit{tower=true,x=710,team=3}} end},
    {'active recovery',function(s)s.bot.v.modifiers={modifier_flask_healing=true}end},
    {'ally not facing a valid enemy',function(s)s.ss.v.attackTarget=nil end},
})do
    test(x[1],function()local s=focus();s.dk.v.x,s.dk.v.hp=255,192;x[2](s);dispatch(s)end)
end
test('duplicate projectile reference cannot substitute for two attacks',function()
    local s=tp();s.ss.v.damage=120
    local p={caster=s.ss,location={x=0,y=0},is_attack=true}
    s.dk.v.projectiles={p,p}
    dispatch(s,'interrupt')
end)
test('two wrappers for the same shot',function()
    local s=tp();s.ss.v.damage=120
    local a=s.unit{hero=true,pid=3,damage=120}
    s.dk.v.projectiles={{caster=s.ss,location={x=0,y=0},is_attack=true},
                        {caster=a,location={x=0,y=0},is_attack=true}}
    dispatch(s,'interrupt')
end)
test('cannot count attack damage through attack immunity',function()
    local s=tp();s.ss.v.damage=260;s.dk.v.immune=true
    s.dk.v.projectiles={{caster=s.ss,location={x=0,y=0},is_attack=true}}
    dispatch(s,'interrupt')
end)
test('other team or invisible projectiles do not certify a kill',function()
    local s=tp();s.wl.v.damage=280
    local h=s.unit{hero=true,hidden=true}
    function h:GetAttackDamage()error('hidden damage')end
    s.dk.v.projectiles={{caster=s.wl,location={x=0,y=0},is_attack=true},{caster=h,location={x=0,y=0},is_attack=true}}
    dispatch(s,'interrupt')
end)
test('secondary silence outlasts hex',function()
    local s=cover();s.dk.v.modifiers.modifier_silence=true
    s.dk.v.silenced=true;s.dk.v.modifierDurations.modifier_silence=5
    dispatch(s)
end)
test('hex suppression alone does not imply the enemy will stay silenced',function()
    local s=cover();s.dk.v.silenced=true;dispatch(s,'ally-cover')
end)
test('expired disable while facing away',function()
    local s=cover();s.bot.IsFacingLocation=function()return false end
    dispatch(s)
end)
test('reserve reincarnation',function()
    local s=cover();s.bot.v.level=6
    local ultimate=s.bot:GetAbilityByName('skeleton_king_reincarnation')
    ultimate.GetCooldownTimeRemaining=function()return 0 end
    ultimate.GetManaCost=function()return 160 end
    dispatch(s)
end)
test('R373 second heading match, both mana pools insufficient',function()
    local s=cover();s.clock=407.4;s.bot.v.mana=93;s.dk.v.mana=42
    s.dk.v.mpRegen=2.305;s.q.level=2;s.q.castable=false
    dispatch(s)
end)
test('cover release cannot recall a projectile already flying',function()
    local s=cover();s.j.ShouldDisengageLane(s.bot)
    local h=s.bot.publicInterruptCasts.sources[s.j.GetObservedSourceKey(s.bot,s.dk)]
    h.flying[s.stun:GetName()]=true
    dispatch(s)
end)
test('invalidated right before final recheck',function()
    local s=cover();local old=s.module.ConsiderQ
    s.module.ConsiderQ=function(...)
        local d,t,m,p=old(...)
        if s.j.GetLanePeelTarget then assert(p=='peel') end
        s.dk.v.hidden=true
        return d,t,m,p
    end
    dispatch(s)
end)
test('risky self exposure declines nonessential intervention',function()
    local s=cover();s.wl.v.damage=600
    local target=s.j.GetLanePeelTarget and s.j.GetLanePeelTarget(s.bot,s.q,s.allies,s.enemies)
    assert(target==nil)
end)
test('non-TP targeting ignores missing projectile location',function()
    local s=focus()
    s.dk.v.projectiles={{caster=s.ss,is_attack=true}}
    dispatch(s)
end)
test('ordinary target damage ignores hidden attacker',function()
    local s=focus()
    local h=s.unit{hero=true,hidden=true}
    function h:GetAttackDamage()error('hidden projectile damage')end
    s.dk.v.projectiles={{caster=h,is_attack=true,location={x=1,y=0}}}
    dispatch(s)
end)
print(string.format('Lane control handoff: %d passed, %d failed',passed,#failed))
for _,msg in ipairs(failed)do print(msg)end
assert(#failed==0)
