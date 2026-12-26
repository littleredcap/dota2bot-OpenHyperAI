-- Actual R308-shaped inputs and real shared risk + Salve motive/submission.
-- Item values: CRC-checked build7014 items.txt, health_regen30/buff_duration13.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err) end
end
local function up(fn,key)
    for i=1,80 do local k,v=debug.getupvalue(fn,i);if not k then break end;if k==key then return v end end
    error('missing actual upvalue '..key)
end
local function setup(hero)
    local s=fixture(hero or 'sniper');s.clock=261.5;s.bot.hp=373;s.bot.maxhp=800;s.commands={}
    s.env.ACTIVITY_ATTACK=1503;s.env.ACTIVITY_ATTACK2=1504
    s.bot.DistanceFromFountain=function()return s.fountainDistance or 6500 end
    s.bot.GetAnimActivity=function()return s.attack and 1503 or 0 end
    s.bot.Action_UseAbilityOnEntity=function(_,item,target)s.commands[#s.commands+1]={item:GetName(),target}end
    s.bot.Action_MoveToLocation=function()error('Salve acquired a movement writer')end
    s.bot.GetNearbyHeroes=function(_,radius,enemy)
        local result={}
        for _,u in ipairs(enemy and s.nearby or s.allies)do
            if math.abs(u.x-s.bot.x)<=radius then result[#result+1]=u end
        end
        return result
    end
    s:loadGeneric();s.x=up(up(s.env.BuybackUsageThink,'ItemUsageComplement'),'X')
    s.flask=s.ability('item_flask')
    s.flask.special={health_regen=30,buff_duration=13,AbilityCastRange=250}
    function s:select()return self.x.ConsiderItemDesire.item_flask(self.flask)end
    function s:submit(target)return self.x.SetUseItem(self.flask,target or self.bot,'unit')end
    function s:wave(damage,owner,name)
        local u=self.unit(100);u.hero=false;u.name=name or 'npc_dota_creep_badguys_ranged';u.damage=damage or 20
        u.GetPlayerID=function()return owner==nil and -1 or owner end
        u.range=500;u.target=self.bot;self.bot.GetNearbyCreeps=function()return {u}end
        return u
    end
    return s
end

test('actual self Salve value is390 without a fixed500 deficit',function()
    local s=setup();local total,rate=s.j.GetFlaskHealing(s.flask,s.bot);assert(total==390 and rate==30)
end)
test('ally Salve has the same13seconds and half15regen',function()
    local s=setup();local ally=s.unit(100);local total,rate=s.j.GetFlaskHealing(s.flask,ally);assert(total==195 and rate==15)
end)
test('unreadable item values retain conservative historical thresholds',function()
    local s=setup();assert(s.j.GetFlaskHealing({},s.bot)==500);assert(s.j.GetFlaskHealing({},s.unit(100))==550)
end)
test('R3084m21s own Sniper427missing can select an otherwise safe full Salve',function()
    local s=setup();local d,t=s:select();assert(d>0 and t==s.bot)
end)
test('less than a complete heal remains reserved',function()
    local s=setup();s.bot.hp=411;assert(s:select()==0)
end)
test('exact complete heal need is sufficient',function()
    local s=setup();s.bot.hp=410;assert(s:select()>0)
end)
test('R3081m58s WK can recover through nonbreaking low lane-chip',function()
    local s=setup('skeleton_king');s.clock=118;s.bot.hp=383;s.bot.maxhp=820;s.bot.regen=7
    local u=s:wave(19);u.GetSecondsPerAttack=function()return 1.05 end
    local allowed,r=s.j.CanSustainRecovery(s.bot,s.flask)
    assert(allowed and r.minionDamage==57 and r.recoveryChipDamage==57 and r.recoveryBreakDamage==0)
    local d,t=s:select();assert(d>0 and t==s.bot)
end)
test('chip above actual total regen still denies recovery',function()
    local s=setup();local u=s:wave(60);u.GetSecondsPerAttack=function()return .5 end
    local a,r=s.j.CanSustainRecovery(s.bot,s.flask);assert(not a and r.recoveryReason=='chip-exceeds-recovery')
end)
test('chip lethal before recovery is never treated as a good Salve trade',function()
    local s=setup();s.bot.hp=30;s:wave(20);assert(not s.j.CanSustainRecovery(s.bot,s.flask))
end)
test('player-controlled lane creep damage remains breaking',function()
    local s=setup();s:wave(20,3);local a,r=s.j.CanSustainRecovery(s.bot,s.flask)
    assert(not a and r.recoveryBreakDamage==40 and r.recoveryChipDamage==0)
end)
test('unknown owner does not become a natural creep',function()
    local s=setup();local u=s:wave(20);u.GetPlayerID=function()return nil end
    assert(not s.j.CanSustainRecovery(s.bot,s.flask))
end)
test('neutral summon and Roshan names remain conservative',function()
    for _,name in ipairs({'npc_dota_neutral_centaur_khan','npc_dota_warlock_golem','npc_dota_roshan'})do
        local s=setup();s:wave(20,-1,name);assert(not s.j.CanSustainRecovery(s.bot,s.flask),name)
    end
end)
test('nearby hero retaliation still denies Salve',function()
    local s=setup();s.nearby={s.unit(300)};assert(not s.j.CanSustainRecovery(s.bot,s.flask));assert(s:select()==0)
end)
test('known ongoing harmful ground field still denies Salve',function()
    local s=setup();s.bot.modifiers={modifier_sniper_shrapnel_slow=true}
    assert(not s.j.CanSustainRecovery(s.bot,s.flask));s:submit();assert(#s.commands==0)
end)
test('uncertain Word remains unsafe without an invented source',function()
    local s=setup();s.bot.modifiers={modifier_warlock_shadow_word=true};assert(not s.j.CanSustainRecovery(s.bot,s.flask))
end)
test('unknown incoming projectile still denies recovery',function()
    local s=setup();s.bot.projectiles={{is_attack=true}};assert(not s.j.CanSustainRecovery(s.bot,s.flask))
end)
test('a visible natural ranged projectile shares nonbreaking chip qualification',function()
    local s=setup();local u=s:wave(20);s.bot.GetNearbyCreeps=function()return {}end
    s.bot.projectiles={{caster=u,is_attack=true}};local a,r=s.j.CanSustainRecovery(s.bot,s.flask)
    assert(a and r.recoveryChipDamage==20 and r.recoveryBreakDamage==0)
end)
test('a hero ranged projectile cannot be subtracted as natural chip',function()
    local s=setup();local u=s.unit(1500);s.bot.projectiles={{caster=u,is_attack=true}}
    assert(not s.j.CanSustainRecovery(s.bot,s.flask))
end)
test('natural chip never erases simultaneous hero damage',function()
    local s=setup();s:wave(20);s.nearby={s.unit(200)};local a,r=s.j.CanSustainRecovery(s.bot,s.flask)
    assert(not a and r.recoveryBreakDamage>0 and r.recoveryChipDamage==40)
end)
test('ordinary survival keeps counting all lane damage for retreat and TP',function()
    local s=setup();s.bot.hp=30;s:wave(20);local r=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(r.damage==40 and r.minionDamage==40 and r.lethal and r.disengage)
end)
test('finite-life state cannot consume a self Salve even with zero enemy damage',function()
    local s=setup('skeleton_king');s.bot.hp=1;s.bot.modifiers={modifier_skeleton_king_reincarnation_scepter_active=true}
    local a,r=s.j.CanSustainRecovery(s.bot,s.flask);assert(not a and r.recoveryReason=='finite-life')
    assert(s:select()==0);s:submit();assert(#s.commands==0)
end)
test('finite-life allied target also rejects pure recovery',function()
    local s=setup('warlock');s.bot.hp=800;local ally=s.unit(100);ally.team=2;ally.hp=1
    ally.modifiers={modifier_skeleton_king_reincarnation_scepter_active=true};s.allies={s.bot,ally}
    assert(s:select()==0);s:submit(ally);assert(#s.commands==0)
end)
test('an ally in real250cast range can use a full195heal deficit',function()
    local s=setup('warlock');s.bot.hp=800;local ally=s.unit(240);ally.team=2;ally.hp=800;ally.maxhp=1000;s.allies={s.bot,ally}
    local d,t=s:select();assert(d>0 and t==ally);s:submit(t);assert(#s.commands==1 and s.commands[1][2]==ally)
end)
test('an ally beyond actual Salve range does not acquire an approach order',function()
    local s=setup('warlock');s.bot.hp=800;local ally=s.unit(251);ally.team=2;ally.hp=100;s.allies={s.bot,ally};assert(s:select()==0)
end)
test('caster attack windup is protected at selection and final submission',function()
    local s=setup();s.attack=true;assert(s:select()==0);assert(s:submit()==false and #s.commands==0)
end)
test('safe recovery issues exactly one entity action without movement',function()
    local s=setup();local d,t=s:select();assert(d>0);s:submit(t);assert(#s.commands==1 and s.commands[1][1]=='item_flask')
end)
test('changed target safety between selection and dispatch is rechecked',function()
    local s=setup();assert(s:select()>0);s.bot.modifiers={modifier_sniper_shrapnel_slow=true};assert(s:submit()==false and #s.commands==0)
end)
test('existing flask modifier never restarts a second consumable',function()
    local s=setup();s.bot.hp=100;s.bot.modifiers={modifier_flask_healing=true};assert(s:select()==0)
end)
test('fountain recovery remains excluded',function()
    local s=setup();s.bot.hp=100;s.fountainDistance=1000;assert(s:select()==0)
end)
test('unseen projectile caster is not read to classify chip',function()
    local s=setup();local u=s:wave(20);u.visible=false
    u.GetPlayerID=function()error('fog owner read')end;u.GetUnitName=function()error('fog name read')end
    s.bot.GetNearbyCreeps=function()return {}end;s.bot.projectiles={{caster=u,is_attack=true}}
    assert(not s.j.CanSustainRecovery(s.bot,s.flask))
end)
test('an unfocused lane creep does not create damage or recovery work',function()
    local s=setup();local u=s:wave(20);u.target=nil;local a,r=s.j.CanSustainRecovery(s.bot,s.flask)
    assert(a and r.damage==0 and r.recoveryChipDamage==0)
end)
local function delayed(name,distance)
 local s=setup('skeleton_king');s.clock=404.7
 local u=s:wave(20,9,name);u.x=distance;u.target=nil
 s.j.GetVisibleThreatBudget(s.bot,3)
 s.bot.GetNearbyCreeps=function()return{}end
 u.GetLocation=function()error('stale imp read')end
 s.clock=404.767
 return s
end
for _,case in ipairs({{'npc_dota_warlock_minor_imp',400,.3},{'npc_dota_warlock_major_imp',600,.2}})do
 test('R413 delayed explosion '..case[1],function()
  local s=delayed(case[1],case[2]-10)
  local allowed,r=s.j.CanSustainRecovery(s.bot,s.flask)
  assert(not allowed and r.damage==0 and r.recoveryReason=='recent-salve-contact')
  assert(s:select()==0);s:submit();assert(#s.commands==0)
  s.clock=404.7+case[3]+.01;assert(s:select()>0)
 end)
 test('outside the blast '..case[1],function()
  local s=delayed(case[1],case[2]+1);assert(s:select()>0)
 end)
 test('walk clear '..case[1],function()
  local s=delayed(case[1],case[2]-10);s.bot.x=-20;assert(s:select()>0)
 end)
end
local function contact(x)
 local s=setup();s.clock=254.5
 local u=s.unit(x);u.range=758;u.damage=62;u.GetSecondsPerAttack=function()return 1.1 end
 s.nearby={u};s.j.GetVisibleThreatBudget(s.bot,3);s.clock=255.033;s.nearby={}
 return s,u
end
test('R413 ranged threat disappears before Salve, no fog read or synthetic damage',function()
 local s,u=contact(750);u.GetLocation=function()error('fog')end
 u.GetAttackDamage=function()error('fog damage')end
 local ok,r=s.j.CanSustainRecovery(s.bot,s.flask)
 assert(not ok and r.damage==0 and r.recoveryReason=='recent-salve-contact')
 s:submit();assert(#s.commands==0)
 s.clock=255.61;assert(s:select()>0)
end)
test('a new visible location clears a stale ranged threat',function()
 local s,u=contact(750);u.x=2800;s.nearby={u};s.j.GetVisibleThreatBudget(s.bot,3)
 s.nearby={};assert(s:select()>0)
end)
test('R413 polling without vision cannot renew contact',function()
 local s=contact(750)
 for i=1,5 do s.clock=255+i*.1;assert(s:select()==0)end
 s.clock=255.7;assert(s:select()>0)
end)
test('time reset discards old evidence',function()
 local s=contact(750);s.clock=243;assert(s:select()>0)
end)
test('unseen ranged unit creates no contact',function()
 local s=setup();local u=s.unit(200);u.visible=false;u.range=758
 u.GetAttackDamage=function()error('hidden')end
 s.nearby={u};s.j.GetVisibleThreatBudget(s.bot,3);s.nearby={}
 assert(s:select()>0)
end)
test('far ranged unit creates no contact',function()
 local s=contact(950);assert(s:select()>0)
end)
local function pursuingSummon()
    local s=setup('dragon_knight');s.clock=327.233
    s.bot.hp,s.bot.maxhp=581,980
    local u=s:wave(31,7,'npc_dota_wraith_king_skeleton_warrior')
    u.range=109;u.x=198;u.GetSecondsPerAttack=function()return 1.2 end
    s.j.GetVisibleThreatBudget(s.bot,3)
    s.bot.GetNearbyCreeps=function()return{}end
    u.GetLocation=function()error('stale summon read')end
    s.clock=329.567;s.bot.hp=585
    return s
end
test('R419 focus disappears before self Salve',function()
    local s=pursuingSummon();local ok,r=s.j.CanSustainRecovery(s.bot,s.flask)
    assert(not ok and r.recoveryReason=='recent-summon-focus' and r.damage==0 and not r.unsafe)
    assert(s:select()==0)
end)
test('R419 focused summon veto rechecked at issue',function()
    local s=pursuingSummon();assert(s:submit()==false and #s.commands==0)
end)
test('stale focus expires and polling cannot renew it',function()
    local s=pursuingSummon();s:select();s.clock=330.5;assert(s:select()>0)
end)
test('walking out of reach releases recovery',function()
    local s=pursuingSummon();s.bot.x=-1300;assert(s:select()>0)
end)
test('no focus or normal creep does not create a summon veto',function()
    for _,owned in ipairs({true,false})do
        local s=setup();local u=s:wave(19,owned and 7 or -1)
        if owned then u.target=nil end
        s.j.GetVisibleThreatBudget(s.bot,3);s.bot.GetNearbyCreeps=function()return{}end
        assert(s:select()>0)
    end
end)
local function underCover()
    local s=setup('shadow_shaman');s.clock=568.8
    s.bot.hp,s.bot.maxhp=443,860
    s.bot.publicLaneRetreat={sideSafety=true,started=567.6,deadline=570.446,goal={kind='cover'},destination={x=19,y=311}}
    return s
end
test('R419 no Salve in a quiet sample partway to cover',function()
    local s=underCover();assert(s:select()==0)
end)
test('new retreat overrides stale Salve intent without ordering movement',function()
    local s=underCover();assert(s:submit()==false and #s.commands==0)
end)
test('a completed, expired or unrelated leg does not own recovery',function()
    for _,mutate in ipairs({function(q)q.completed=true end,function(q)q.started=570 end,
        function(q)q.deadline=568.8 end,function(q)q.sideSafety=false end,
        function(q)q.goal.kind='fountain' end,function(q)q.destination={x=95,y=0}end})do
        local s=underCover();mutate(s.bot.publicLaneRetreat);assert(s:select()>0)
    end
end)
local link='modifier_warlock_fatal_bonds'
local function linkedPair()
    local s=setup('warlock');s.bot.hp=800;s.clock=585.4
    local wk,ss=s.unit(70),s.unit(580)
    for _,u in ipairs({wk,ss})do
        u.team=2;u.modifiers={[link]=true};u.modifierDurations={[link]=3.4}
    end
    wk.hp,wk.maxhp=262,1070;ss.hp=520
    s.allies={s.bot,wk,ss}
    return s,wk,ss
end
test('R419 teleported donor sees linked pair without personal loss history',function()
    local s,wk=linkedPair();local ok,r=s.j.CanSustainRecovery(wk,s.flask)
    assert(not ok and r.damage==0 and r.recoveryReason=='shared-link-gift');assert(s:select()==0)
end)
test('new shared link at dispatch vetoes ally gift',function()
    local s,wk=linkedPair();assert(s:submit(wk)==false and #s.commands==0)
end)
test('R419 release after effect expires and preserve healthy donor',function()
    local s,wk=linkedPair();s.clock=588.81;wk.modifiers={};local d,t=s:select()
    assert(d>0 and t==wk);s:submit(t);assert(#s.commands==1)
end)
test('different instance, unlinked ally, illusion and unreadable timer are not shared evidence',function()
    for _,mutate in ipairs({function(u)u.modifiers={}end,function(u)u.illusion=true end,
        function(u)u.x=1000 end,function(u)u.modifierDurations[link]=1 end,function(u)u.modifierDurations[link]=-1 end,
        function(u)u.visible=false;u.HasModifier=function()error('fog read')end end})do
        local s,wk,ss=linkedPair();mutate(ss);assert(s.j.CanSustainRecovery(wk,s.flask))
    end
end)
test('long link alone cannot defer a full gift indefinitely',function()
    local s,wk,ss=linkedPair();wk.modifierDurations[link]=4.1;ss.modifierDurations[link]=4.1
    assert(s.j.CanSustainRecovery(wk,s.flask))
end)
for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('R309 recovery eligibility: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'R309 recovery regression')
