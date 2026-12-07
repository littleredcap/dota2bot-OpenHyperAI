local fixture=dofile('tests/baseline/patch742_fixture.lua')
local data=dofile('tests/baseline/patch742_data.lua')
local scep={abaddon=true,abyssal_underlord=true,beastmaster=true,death_prophet=true,juggernaut=true,
    life_stealer=true,lone_druid=true,leshrac=true,meepo=true,morphling=true,pugna=true,sand_king=true,weaver=true,lina=true,templar_assassin=true,tiny=true,viper=true}
local shard={abaddon=true,dazzle=true,death_prophet=true,disruptor=true,meepo=true,monkey_king=true,undying=true,shadow_shaman=true,bounty_hunter=true,crystal_maiden=true,drow_ranger=true,zuus=true}
local count,builds=0,0
for hero in pairs(data.heroes)do
    count=count+1
    for _,outfit in ipairs({'outfit_carry','outfit_mid','outfit_tank','outfit_priest','outfit_mage'})do
        local s=fixture(hero,nil,outfit);builds=builds+1;local ranks={}
        for _,name in ipairs(s.module.sSkillList)do
            if not name:find('special_bonus_',1,true)then
                local a=assert(s.abilities[name],hero..' plan names absent ability '..name)
                assert(math.floor(a:GetBehavior()/64)%2==0,hero..' plans unlearnable '..name)
                ranks[name]=(ranks[name]or 0)+1
                assert(ranks[name]<=a:GetMaxLevel(),hero..' exceeds maximum '..name)
            end
        end
        for _,item in ipairs(s.module.sBuyList)do
            assert(not(scep[hero]and(item=='item_ultimate_scepter'or item=='item_ultimate_scepter_2')),hero..' restored deferred Scepter')
            assert(not(shard[hero]and item=='item_aghanims_shard'),hero..' restored deferred Shard')
            assert(item~='item_eternal_shroud',hero..' buys obsolete Eternal Shroud')
        end
    end
end
assert(count==53 and builds==265)
print('PASS 53 current hero modules / 265 role builds: legal skill ranks, deferred upgrades retained, no obsolete default Shroud')
