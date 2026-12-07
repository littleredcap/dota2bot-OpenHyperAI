local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,failed=0,{}
local function test(name,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else failed[#failed+1]=name..': '..tostring(err)end
end
local function eq(a,b)assert(a==b,tostring(a)..' ~= '..tostring(b))end
local function near(a,b)assert(math.abs(a-b)<.00001,tostring(a)..' ~= '..tostring(b))end
local function target(s,x,hp)local u=s.unit(x);u.hp=hp or 1000;s.target=u;s.nearby={u};return u end
local function upvalue(fn,name)
    for i=1,100 do local k,v=debug.getupvalue(fn,i);if not k then break end;if k==name then return v end end
    error('missing actual upvalue '..name)
end

for build=1,3 do test('T01 PA build '..build,function()
    local s=fixture('phantom_assassin',build);local n=0
    for _,name in ipairs(s.module.sSkillList)do assert(name~='phantom_assassin_blur');if name=='phantom_assassin_immaterial'then n=n+1 end end
    eq(n,4)
end)end
test('T01 invalid innate head no longer blocks a learnable skill',function()
    local s=fixture('phantom_assassin');local q=s.abilities.phantom_assassin_stifling_dagger;q.level=0;q.upgrade=true
    local list={'phantom_assassin_blur',q.name};assert(s.j.Skill.TryLevelUp(s.bot,list));eq(#list,0);eq(s.actions[1][2],q.name)
end)
test('T01 actual generic callback reaches the guarded leveling path',function()
    local s=fixture('phantom_assassin');local q=s.abilities.phantom_assassin_stifling_dagger;q.level=0;q.upgrade=true
    s.module.sSkillList={'phantom_assassin_blur',q.name};s:loadGeneric()
    local level=upvalue(s.env.AbilityLevelUpThink,'AbilityLevelUpComplement');level()
    eq(#s.actions,1);eq(s.actions[1][2],q.name);eq(#s.module.sSkillList,0)
end)
test('T01 level gate must retain the ultimate and not skip to another skill',function()
    local s=fixture('phantom_assassin');local ult=s.abilities.phantom_assassin_coup_de_grace;ult.level=0
    local list={ult.name,'phantom_assassin_stifling_dagger'};assert(not s.j.Skill.TryLevelUp(s.bot,list));eq(#list,2);eq(#s.actions,0)
end)
test('T01 maxed head skips; hidden conditional and missing handles wait',function()
    local s=fixture('phantom_assassin');local q=s.abilities.phantom_assassin_stifling_dagger;q.level=4
    local w=s.abilities.phantom_assassin_phantom_strike;w.level=0;w.hidden=true;w.upgrade=true
    local list={q.name,w.name};assert(not s.j.Skill.TryLevelUp(s.bot,list));eq(#list,1);eq(#s.actions,0)
    list={'not_attached_yet',w.name};assert(not s.j.Skill.TryLevelUp(s.bot,list));eq(#list,2)
end)
test('T02 Spectre ranks match 4/4/4/3 learnable abilities',function()
    local s=fixture('spectre');local counts={}
    for _,name in ipairs(s.module.sSkillList)do counts[name]=(counts[name]or 0)+1 end
    eq(counts.spectre_spectral_dagger,4);eq(counts.spectre_shadow_step,4);eq(counts.spectre_dispersion,4);eq(counts.spectre_haunt,3)
end)
test('T02 Shadow Step visible local target at range boundary',function()
    local s=fixture('spectre');s:activate('spectre_shadow_step');s.going=true;target(s,1000)
    local desire,u=s.module.ConsiderR();assert(desire>0);eq(u,s.target)
end)
test('T02 Shadow Step rejects 1001 range and invisible target',function()
    local s=fixture('spectre');s:activate('spectre_shadow_step');s.going=true;target(s,1001)
    eq(s.module.ConsiderR(),0);s.target.x=900;s.target.visible=false;eq(s.module.ConsiderR(),0)
end)
test('T02 Haunt is no-target even with Shadow Step ready',function()
    local s=fixture('spectre');s:activate('spectre_haunt');s:activate('spectre_shadow_step');s:only('ConsiderF')
    local ally=s.unit(2000);ally.going=true;ally.team=2;ally.target=s.unit(2300);s.allies={s.bot,ally};s.nearby={ally.target}
    s.module.SkillsComplement();eq(s.actions[1][1],'none');eq(s.actions[1][2],'spectre_haunt')
end)
test('T02 Reality does not read a target location after vision is lost',function()
    local s=fixture('spectre');local reality=s.module.ConsiderD;s:activate('spectre_shadow_step');s:only('ConsiderR');s.going=true;target(s,900)
    s.module.SkillsComplement();s:activate('spectre_reality');s.clock=s.clock+.1;s.target.visible=false
    s.target.GetLocation=function()error('read lost enemy location')end
    eq(reality(),0)
end)
test('T03 Bloodrage uses self-only API during an actual attack opportunity',function()
    local s=fixture('bloodseeker');s:activate('bloodseeker_bloodrage');s:only('ConsiderQ');s.going=true;target(s,400)
    s.module.SkillsComplement();eq(s.actions[1][1],'none');eq(s.actions[1][2],'bloodseeker_bloodrage')
end)
test('T03 ally fighting alone does not authorize idle self-buff',function()
    local s=fixture('bloodseeker');s:activate('bloodseeker_bloodrage');s.push=true;target(s,100)
    local ally=s.unit(50);ally.team=2;ally.target=s.target;ally.damage=200;s.allies={s.bot,ally}
    eq(s.module.ConsiderQ(),0)
end)
test('T04 Guardian Angel no-target action',function()
    local s=fixture('omniknight');s:activate('omniknight_guardian_angel');s:only('ConsiderR');s.going=true
    local u=target(s,400);u.target=s.bot;s.bot.hp=300;s.bot.recent=true
    s.module.SkillsComplement();eq(s.actions[1][1],'none');eq(s.actions[1][2],'omniknight_guardian_angel')
end)
test('T04 local Angel cannot protect remote allies; Scepter global can',function()
    local s=fixture('omniknight');s:activate('omniknight_guardian_angel');s:only('ConsiderR');s.fight=true
    for i=1,2 do local u=s.unit(2000+i*100);u.team=2;u.hp=300;u.recent=true;s.allies[#s.allies+1]=u end
    s.nearby={s.unit(2200),s.unit(2250),s.unit(2300)}
    s.module.SkillsComplement();eq(#s.actions,0);s.scepter=true;s.module.SkillsComplement();eq(#s.actions,1);eq(s.actions[1][1],'none')
end)
test('T05 Scepter no longer changes Last Word to point API',function()
    local s=fixture('silencer');s:activate('silencer_last_word');s:only('ConsiderE');s.scepter=true;local u=target(s,400)
    s.module.ConsiderE=function()return .8,u end
    s.module.SkillsComplement();eq(s.actions[1][1],'entity');eq(s.actions[1][2],'silencer_last_word')
end)
test('T06 Goo remains unit-targeted with Scepter and current 650 range',function()
    local s=fixture('bristleback');s:activate('bristleback_viscous_nasal_goo');s:only('ConsiderQ');s.scepter=true;s.going=true;target(s,650)
    s.module.SkillsComplement();eq(s.actions[1][1],'entity');eq(s.actions[1][2],'bristleback_viscous_nasal_goo')
end)
test('T06 Goo cannot target beyond current range',function()
    local s=fixture('bristleback');s:activate('bristleback_viscous_nasal_goo');s:only('ConsiderQ');s.scepter=true;s.going=true;target(s,651)
    s.module.SkillsComplement();eq(#s.actions,0)
end)
test('T07 magical grasp counts 0.2s ticks and float delay',function()
    local s=fixture('medusa');s:activate('medusa_gorgon_grasp');s:only('ConsiderE');target(s,500,100)
    s.module.SkillsComplement();eq(s.kills[1].kind,2);eq(s.kills[1].damage,108);near(s.extrapolation,1)
end)
test('T07 missing tick interval does not divide by zero or invent ticks',function()
    local s=fixture('medusa');local a=s:activate('medusa_gorgon_grasp');a.special={damage_interval=0};s:only('ConsiderE');target(s,500,50)
    s.module.SkillsComplement();eq(s.kills[1].damage,60)
end)
test('T08 Spark Wraith current damage key and 1.5s activation',function()
    local s=fixture('arc_warden');s:activate('arc_warden_spark_wraith');target(s,500,50)
    local ok,desire=pcall(s.module.ConsiderE);eq(s.kills[1].damage,100);assert(ok and desire>0);near(s.extrapolation,1.6)
end)
test('T09 Macropyre width 500 is radius 250 for AoE search',function()
    local s=fixture('jakiro');s:activate('jakiro_macropyre');s.push=true;s.nearby={s.unit(500)}
    assert(s.module.ConsiderR()>0);eq(s.aoe.radius,250)
end)
test('T10 Anchor Smash includes current attack range plus 225',function()
    local s=fixture('tidehunter');s:activate('tidehunter_anchor_smash');s:only('ConsiderE');target(s,300,20)
    s.module.SkillsComplement();eq(s.aroundRanges[1],335);eq(s.actions[1][2],'tidehunter_anchor_smash')
    s.bot.range=325;s.actions={};s.aroundRanges={};s.module.SkillsComplement();eq(s.aroundRanges[1],510)
end)
test('T11 Epicenter first and final pulse use current base and increment',function()
    local s=fixture('sand_king');s:activate('sandking_epicenter');s:only('ConsiderR');s.fight=true
    local u=target(s,290);u.mana=0;local v=s.unit(300);v.mana=0;s.nearby={u,v};s.allies={s.bot,s.unit(0)}
    local ranges={};local old=s.j.IsInRange;s.j.IsInRange=function(a,b,r)ranges[#ranges+1]=r;return old(a,b,r)end
    s.module.SkillsComplement();local found=false;for _,r in ipairs(ranges)do if math.abs(r-296.5)<.00001 then found=true end end;assert(found,'final radius 593 must feed decision boundary')
end)
test('T12 Unrefined Fireblast base plus fractional Strength multiplier',function()
    local s=fixture('ogre_magi');s:activate('ogre_magi_unrefined_fireblast');s:only('ConsiderD');s.scepter=true;target(s,400,200)
    s.j.WillMagicKillTarget=function(_,u,damage)s.kills[#s.kills+1]={damage=damage};return u.hp<=damage end
    s.module.SkillsComplement();assert(#s.actions>0);eq(s.actions[1][2],'ogre_magi_unrefined_fireblast');near(s.kills[1].damage,225*2.38)
end)
test('T13 Dazzle cooldown talent cannot inflate Poison Touch damage',function()
    local s=fixture('dazzle');s:activate('dazzle_poison_touch');s:only('ConsiderQ');target(s,400,10)
    local talent=s.abilities.special_bonus_unique_dazzle_nothl_projection_cooldown;talent.trained=true;talent.special={value=10000}
    s.module.SkillsComplement();local a=s.abilities.dazzle_poison_touch;eq(s.kills[1].damage,a:GetSpecialValueInt('damage')*a:GetSpecialValueInt('duration'))
end)
test('T13 Shadow Fiend heal talent cannot increase Shadowraze damage',function()
    local s=fixture('nevermore');local a=s:activate('nevermore_shadowraze1');local u=target(s,200,10)
    local talent=s.abilities.special_bonus_unique_nevermore_frenzy_heal_per_soul;talent.trained=true;talent.special={value=10000}
    local consider=s.module.Consider;s:only('none');s.module.SkillsComplement();s.bot.mana=0
    s.module.IsUnitCanBeKill=function(_,damage)s.kills[#s.kills+1]={damage=damage};return true end
    consider(a,200);eq(s.kills[1].damage,a:GetSpecialValueInt('shadowraze_damage'))
end)
test('T13 Zeus reads talent-adjusted damage once',function()
    local s=fixture('zuus');local a=s:activate('zuus_thundergods_wrath');s:only('ConsiderR');local u=target(s,400,400)
    local talent=s.abilities.special_bonus_unique_zeus_2;talent.trained=true;talent.special={value=10000}
    local jump=s.abilities.special_bonus_unique_zeus_jump_charges;jump.trained=true;jump.special={value=10000}
    s.module.SkillsComplement();near(s.kills[1].damage,a:GetSpecialValueInt('damage')+u.hp*.09)
end)
for _,hero in ipairs({'dazzle','tidehunter','jakiro'})do test('T14 live lens bonus and removal '..hero,function()
    local s=fixture(hero);s:only('none');local lens=s.ability('item_aether_lens');s.items.item_aether_lens=lens
    s.module.SkillsComplement();eq(upvalue(s.module.SkillsComplement,'aetherRange'),200)
    lens.special={cast_range_bonus=275};s.module.SkillsComplement();eq(upvalue(s.module.SkillsComplement,'aetherRange'),275)
    s.items.item_aether_lens=nil;s.module.SkillsComplement();eq(upvalue(s.module.SkillsComplement,'aetherRange'),0)
end)end
test('T15 Bristleback default item queue advances from Lotus to Heart',function()
    local s=fixture('bristleback');local list=s.module.sBuyList;local lotus,heart
    for i,name in ipairs(list)do assert(name~='item_eternal_shroud');if name=='item_lotus_orb'then lotus=i end;if name=='item_heart'then heart=i end end
    eq(heart,lotus+1)
end)
for _,err in ipairs(failed)do io.stderr:write('FAIL '..err..'\n')end
print('Patch 7.42a actual-module regressions: '..passed..' passed, '..#failed..' failed')
assert(#failed==0,'patch compatibility regressions failed')
