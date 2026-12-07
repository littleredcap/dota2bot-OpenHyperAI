local fixture=dofile('tests/baseline/patch742_fixture.lua')
local data=dofile('tests/baseline/patch742_data.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local function setup(hero)
    local s=fixture(hero);s.env.BOT_MODE_LANING=1;s.env.BOT_MODE_ATTACK=3;s.env.BOT_MODE_RETREAT=2;s.env.ATTRIBUTE_AGILITY=1
    s.bot.GetActiveMode=function()return 3 end
    s.bot.GetNearbyHeroes=function(self,radius,enemy)
        local out={};for _,u in pairs(enemy and s.nearby or s.allies)do if s.env.GetUnitToUnitDistance(self,u)<=radius then out[#out+1]=u end end;return out
    end
    function s:warm()
        local restore={};for k,v in pairs(self.module)do if k:find('Consider',1,true)==1 then restore[k]=v;self.module[k]=function()return 0 end end end
        self.module.SkillsComplement();for k,v in pairs(restore)do self.module[k]=v end
    end
    return s
end
test('R01 Tiny Avalanche uses location and current damage',function()
    local s=setup('tiny');s:activate('tiny_avalanche');local u=s.unit(500);u.IsChanneling=function()return true end;s.nearby={u}
    s.module.SkillsComplement();assert(s.actions[1][1]=='point'and s.actions[1][3].x==500)
end)
test('R01 Toss actual selector produces a unit cast',function()
    local s=setup('tiny');s:activate('tiny_toss');local u=s.unit(100);s.nearby={u};s.going=true;s.target=u
    s.module.SkillsComplement();assert(s.actions[1][1]=='entity'and s.actions[1][3]==u)
end)
test('R01 Toss refuses closer ally and creep',function()
    local s=setup('tiny');s:activate('tiny_toss');local u,ally=s.unit(100),s.unit(50);ally.team=2;s.nearby={u};s.allies={s.bot,ally};s.going=true;s.target=u
    s:warm();assert(s.module.ConsiderW()==0)
    s.allies={s.bot};ally.hero=false;s.bot.GetNearbyCreeps=function(_,_,enemy)if enemy then return{}else return{ally}end end
    assert(s.module.ConsiderW()==0)
end)
test('R01 Tree Grab uses tree identifier and never Grow',function()
    local s=setup('tiny');s:activate('tiny_tree_grab');s.bot.target=s.unit(200);s.bot.GetNearbyTrees=function()return{12}end;s.env.GetTreeLocation=function()return{x=100,y=0,z=0}end
    s.module.SkillsComplement();assert(s.actions[1][1]=='tree'and s.actions[1][3]==12);assert(s.module.ConsiderR()==0)
end)
test('R01 Tree Grab does not chase or replace an existing tree',function()
    local s=setup('tiny');s:activate('tiny_tree_grab');s.bot.target=s.unit(600);s.bot.GetNearbyTrees=function()error('must not walk to tree')end
    assert(s.module.ConsiderE()==0);s.bot.target=s.unit(200);s.bot.modifiers={modifier_tiny_tree_grab=true};assert(s.module.ConsiderE()==0)
end)
test('R01 Avalanche kill budget is 90, not placeholder zero',function()
    local s=setup('tiny');s:activate('tiny_avalanche');s.nearby={s.unit(500)}
    s:warm();s.module.ConsiderQ();assert(s.kills[1].damage==90)
end)
test('R02 Viper count=2 enables actual AoE branch',function()
    local s=setup('viper');s:activate('viper_nethertoxin');s.nearby={s.unit(500),s.unit(550)};s.j.GetInLocLaneCreepCount=function()return 0 end;s:warm()
    assert(s.module.ConsiderW()>0)
end)
test('R02 Viper nil AoE safely declines',function()
    local s=setup('viper');s:activate('viper_nethertoxin');s.bot.FindAoELocation=function()return nil end;s:warm();assert(s.module.ConsiderW()==0)
end)
test('R03 Crystal Nova nil AoE safely declines',function()
    local s=setup('crystal_maiden');s:activate('crystal_maiden_crystal_nova');s.bot.FindAoELocation=function()return nil end;s:warm();assert(s.module.ConsiderQ()==0)
end)
test('R04 Lina current damage enters actual selector',function()
    local s=setup('lina');s:activate('lina_dragon_slave');s.nearby={s.unit(400)};s:warm();s.module.ConsiderQ();assert(s.kills[1].damage==65)
end)
test('R05 Scepter cannot zero Sonic Wave damage',function()
    local s=setup('queenofpain');s:activate('queenofpain_sonic_wave');s.scepter=true;s.nearby={s.unit(400)};s.target=s.nearby[1];s.going=true;s:warm();s.module.ConsiderR();assert(s.kills[1].damage==325)
end)
test('R06 Lion base damage, Scepter and kill talent each counted once',function()
    for _,has in ipairs({false,true})do
        local s=setup('lion');local r=s:activate('lion_finger_of_death');s.scepter=has;s.nearby={s.unit(400)}
        local t=s.abilities.special_bonus_unique_lion_8;t.trained=true;t.special={value=20}
        s.j.GetModifierCount=function()return 3 end;s:warm();s.module.ConsiderR()
        assert(s.kills[1].damage==(has and 670 or 570)+120)
    end
end)
test('R07 Cask reads its own bounce radius',function()
    local s=setup('witch_doctor');s:activate('witch_doctor_paralyzing_cask');s.nearby={s.unit(400)};s.fight=true;s:warm();local radius
    s.j.GetAoeEnemyHeroLocation=function(_,_,r)radius=r;return nil end;s.module.ConsiderQ();assert(radius==287.5)
end)
test('R07 Cask cannot assume a return bounce for a kill',function()
    local s=setup('witch_doctor');s:activate('witch_doctor_paralyzing_cask');s.nearby={s.unit(400)};s:warm();s.module.ConsiderQ();assert(s.kills[1].damage==55)
end)
test('R08 Repel uses current regeneration rather than zero',function()
    local s=setup('omniknight');s:activate('omniknight_martyr');local ally=s.unit(200);ally.team=2;ally.hp=990;ally.recent=true;s.allies={ally};s.retreat=true;s:warm();assert(s.module.ConsiderW()==0)
    ally.hp=700;assert(s.module.ConsiderW()>0)
end)
test('R08 Hammer uses flat and percentage damage parameters',function()
    local s=setup('omniknight');s:activate('omniknight_hammer_of_purity');s.bot.damage=100;s.nearby={s.unit(100)};s:warm();s.module.ConsiderE();assert(s.kills[1].damage==55)
end)
test('R09 Blink Strike uses innate backstab before level six',function()
    local s=setup('riki');s:activate('riki_blink_strike');s.bot.level=2;s.abilities.riki_backstab.level=0;s.nearby={s.unit(400)}
    s.abilities.riki_innate_backstab.special={damage_multiplier=0.8}
    s.j.GetNumOfAliveHeroes=function()return 5 end;s.j.WillMixedDamageKillTarget=function(_,physical)s.physical=physical;return false end
    s:warm();s.module.ConsiderW();assert(s.physical==90)
end)
test('R09 Tricks uses actual 425 radius',function()
    local s=setup('riki');s:activate('riki_tricks_of_the_trade');s.fight=true;s:warm();local radius
    s.j.GetLocationTowardDistanceLocation=function()return{x=0,y=0,z=0}end
    s.j.IsNotAttackProjectileIncoming=function()return false end;s.j.IsWithoutTarget=function()return false end
    s.j.GetAoeEnemyHeroLocation=function(_,_,r)radius=r;return nil end;s.module.ConsiderE();assert(radius==425)
end)
test('R10 Lucent Beam ignores Lunar Orbit talent as direct damage',function()
    local s=setup('luna');s:activate('luna_lucent_beam');local t=s.abilities.special_bonus_unique_luna_lunar_orbit_speed_damage;t.trained=true;t.special={value=50}
    s.nearby={s.unit(400)};s:warm();s.module.ConsiderQ();assert(s.kills[1].damage==75)
end)
test('R10 Lunar Orbit casts only on a nearby actual attack target',function()
    local s=setup('luna');s:activate('luna_lunar_orbit');s.bot.target=s.unit(300);s.module.SkillsComplement();assert(s.actions[1][2]=='luna_lunar_orbit')
    s.bot.target=s.unit(800);assert(s.module.ConsiderW()==0);s.bot.target=nil;assert(s.module.ConsiderW()==0)
end)
test('R11 Kraken Shell protects a stationary trade',function()
    local s=setup('tidehunter');s:activate('tidehunter_kraken_shell');s.bot.recent=true;local u=s.unit(200);u.target=s.bot;s.nearby={u}
    s.module.SkillsComplement();assert(s.actions[1][2]=='tidehunter_kraken_shell')
end)
test('R11 Kraken Shell never slows a retreat or activates without an attacker',function()
    local s=setup('tidehunter');s:activate('tidehunter_kraken_shell');s.bot.recent=true;s.nearby={s.unit(200)};assert(s.module.ConsiderW()==0)
    s.nearby[1].target=s.bot;s.retreat=true;assert(s.module.ConsiderW()==0)
end)
test('R12 Frenzy is no-target rather than an obsolete autocast',function()
    local s=setup('nevermore');s:activate('nevermore_frenzy');s.bot.target=s.unit(200);s:only('ConsiderN');s.module.SkillsComplement();assert(s.actions[1][1]=='none'and s.actions[1][2]=='nevermore_frenzy')
end)
test('R12 Frenzy requires useful attacks',function()
    local s=setup('nevermore');s:activate('nevermore_frenzy');assert(s.module.ConsiderN()==0);s.bot.target=s.unit(1000);assert(s.module.ConsiderN()==0)
end)
test('R13 Projection has a point route and safe body prerequisites',function()
    local s=setup('dazzle');s:activate('dazzle_nothl_projection');s:activate('dazzle_poison_touch');s.nearby={s.unit(800)};s.target=s.nearby[1];s.going=true;local ally=s.unit(100);ally.team=2;s.allies={s.bot,ally}
    s.j.GetUnitTowardDistanceLocation=function(_,_,r)return{x=r,y=0,z=0}end
    s.module.SkillsComplement();assert(s.actions[1][1]=='point'and s.actions[1][2]=='dazzle_nothl_projection')
end)
test('R13 Projection never treats exposed body as invulnerable escape',function()
    local s=setup('dazzle');s:activate('dazzle_nothl_projection');s.nearby={s.unit(500)};s.target=s.nearby[1];s.going=true;s.allies={s.bot,s.unit(100)}
    assert(s.module.ConsiderR()==0);s.retreat=true;assert(s.module.ConsiderR()==0)
end)
test('R13 Projection returns when the saved body is threatened',function()
    local s=setup('dazzle');s:activate('dazzle_nothl_projection');s:activate('dazzle_poison_touch');local u=s.unit(800);s.nearby={u};s.target=u;s.going=true;s.allies={s.bot,s.unit(100)}
    s.j.GetUnitTowardDistanceLocation=function(_,_,r)return{x=r,y=0,z=0}end;s.module.SkillsComplement()
    s:activate('dazzle_nothl_projection_end');u.x=100;s.module.SkillsComplement();assert(s.actions[2][2]=='dazzle_nothl_projection_end')
end)
test('R14 Zeus cannot buy the unsupported Lightning Hands Shard',function()
    for _,role in ipairs({'outfit_carry','outfit_mid','outfit_tank','outfit_priest','outfit_mage'})do
        local s=fixture('zuus',nil,role);for _,name in ipairs(s.module.sBuyList)do assert(name~='item_aghanims_shard')end
    end
end)
test('R13 Projection reserves follow-up mana and will not delay saving a weak ally',function()
    local s=setup('dazzle');s:activate('dazzle_nothl_projection');s:activate('dazzle_poison_touch');s.nearby={s.unit(800)};s.target=s.nearby[1];s.going=true;local ally=s.unit(100);ally.hp=100;s.allies={s.bot,ally}
    assert(s.module.ConsiderR()==0);ally.hp=1000;s.bot.mana=110;assert(s.module.ConsiderR()==0)
end)
test('R15 hidden or passive former upgrade slots cannot own actions',function()
    for _,hero in ipairs({'bloodseeker','juggernaut','kunkka'})do
        local s=setup(hero);s.scepter=true
        if s.abilities.generic_hidden then s.abilities.generic_hidden.hidden=true end
        s.nearby={s.unit(100)};s.target=s.nearby[1];s.going=true;s:warm()
        for _,a in pairs(s.abilities)do a.castable=true end
        assert(s.module.ConsiderD()==0)
    end
end)
test('R16 Ogre multicast talent is not spell damage',function()
    local s=setup('ogre_magi');s:activate('ogre_magi_fireblast');local t=s.abilities.special_bonus_unique_ogre_magi_multicast_chance;t.trained=true;t.special={value=25}
    s.nearby={s.unit(400)};s:warm();s.module.ConsiderQ();assert(s.kills[1].damage==100)
end)
test('R16 Lich uses current primary damage and no duplicate nova talent',function()
    local s=setup('lich');s:activate('lich_frost_nova');local t=s.abilities.special_bonus_unique_lich_6;t.trained=true;t.special={value=125}
    s.nearby={s.unit(400)};s:warm();s.module.ConsiderQ();assert(s.kills[1].damage==245)
end)
test('R16 Axe uses API execute threshold, not a strength talent',function()
    local s=setup('axe');s:activate('axe_culling_blade');local u=s.unit(100);u.hp=260;s.nearby={u};s:warm();assert(s.module.ConsiderR()>0)
end)
test('R16 linked and unrelated talents cannot be counted twice',function()
    local specs={{'bane','bane_brain_sap','ConsiderW','special_bonus_unique_bane_2','brain_sap_damage'},
        {'bounty_hunter','bounty_hunter_shuriken_toss','ConsiderQ','special_bonus_unique_bounty_hunter_9','bonus_damage'},
        {'pugna','pugna_nether_blast','ConsiderQ','special_bonus_unique_pugna_2','blast_damage'}}
    for _,v in ipairs(specs)do
        local s=setup(v[1]);local a=s:activate(v[2]);local t=s.abilities[v[4]];t.trained=true;t.special={value=150};s.nearby={s.unit(300)}
        local got;s.j.WillMagicKillTarget=function(_,_,damage)got=damage;return true end
        s:warm();s.module[v[3]]();assert(got==a:GetSpecialValueInt(v[5]),v[1])
    end
end)
test('all 53 native callback routing policies are preserved',function()
    local count=0
    for hero in pairs(data.heroes)do
        local s=fixture(hero);local a,i=function()end,function()end;s.env.AbilityUsageThink=a;s.env.ItemUsageThink=i;s:loadGeneric()
        assert((s.env.AbilityUsageThink==a)==(s.module.bDeafaultAbility==true),hero)
        assert((s.env.ItemUsageThink==i)==(s.module.bDeafaultItem==true),hero);count=count+1
    end
    assert(count==53)
end)
test('all 48 heroes and distinct plans can spend the first 15 points',function()
    local fixed={sniper=true,skeleton_king=true,dragon_knight=true,warlock=true,shadow_shaman=true}
    local heroes,plans=0,0
    for hero in pairs(data.heroes)do if not fixed[hero]then
        heroes=heroes+1;local seen={}
        for choice=1,8 do
            local s=fixture(hero,choice);local key=table.concat(s.module.sSkillList,',')
            if not seen[key]then
                seen[key]=true;plans=plans+1;local points,spent,tier=0,0,{}
                for slot,name in pairs(data.heroes[hero])do if name:find('special_bonus_',1,true)==1 then tier[name]=math.floor((slot-10)/2)+1 end end
                for _,a in pairs(s.abilities)do
                    a.level=0
                    a.CanAbilityBeUpgraded=function(self)
                        local minimum=tier[self.name]and(5+tier[self.name]*5)or(self.d.AbilityType=='ABILITY_TYPE_ULTIMATE'and(6+self.level*6)or(1+self.level*2))
                        return points>0 and s.bot.level>=minimum and self.level<self:GetMaxLevel()and math.floor(self:GetBehavior()/64)%2==0
                    end
                end
                s.bot.GetAbilityPoints=function()return points end
                s.bot.ActionImmediate_LevelAbility=function(_,name)local a=assert(s.abilities[name]);assert(a:CanAbilityBeUpgraded());a.level=a.level+1;points=points-1;spent=spent+1 end
                for level=1,15 do
                    s.bot.level=level;points=points+1
                    while points>0 do if not s.j.Skill.TryLevelUp(s.bot,s.module.sSkillList)then break end end
                end
                assert(spent==15 and points==0,hero..' blocked at '..spent..'/15')
            end
        end
    end end
    assert(heroes==48);print('PASS '..heroes..' remaining heroes / '..plans..' distinct first-15-level plans')
end)
for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('Roster followups: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'roster followup regression')
