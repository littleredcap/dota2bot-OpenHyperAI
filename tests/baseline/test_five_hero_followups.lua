local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local function setup(hero)
    local s=fixture(hero);s.env.BOT_MODE_LANING=1;s.env.BOT_MODE_ATTACK=3;s.env.BOT_MODE_RETREAT=2
    s.bot.GetActiveMode=function()return 3 end;s.j.ConsiderForMkbDisassembleMask=function()end
    s.bot.GetNearbyHeroes=function(self,radius,enemy)
        local out={};for _,u in pairs(enemy and s.nearby or s.allies)do if s.env.GetUnitToUnitDistance(self,u)<=radius then out[#out+1]=u end end;return out
    end
    function s:warm()
        local restore={};for k,v in pairs(self.module)do if k:find('Consider',1,true)==1 then restore[k]=v;self.module[k]=function()return 0 end end end
        self.module.SkillsComplement();for k,v in pairs(restore)do self.module[k]=v end
    end
    return s
end
test('F01 DK has no focus but a valid single teamfight enemy',function()
    local s=setup('dragon_knight');local q=s:activate('dragon_knight_breathe_fire');q.GetAbilityDamage=function()return 80 end
    local u=s.unit(500);u.GetEstimatedDamageToTarget=function()return 100 end;s.nearby={u};s.fight=true;s:warm()
    s.bot.FindAoELocation=function()return{count=1,targetloc=u:GetLocation()}end
    local d,loc=s.module.ConsiderQ();assert(d>0 and loc.x==500)
end)
test('F01 DK empty teamfight cannot dereference a nonexistent candidate',function()
    local s=setup('dragon_knight');s:activate('dragon_knight_breathe_fire');s.fight=true;s:warm()
    s.bot.FindAoELocation=function()return{count=0,targetloc={x=0,y=0}}end;assert(s.module.ConsiderQ()==0)
end)
test('F02 Sniper uses valid count=2 without a focus target',function()
    local s=setup('sniper');s:activate('sniper_shrapnel');s.nearby={s.unit(600),s.unit(700)};s.j.GetInLocLaneCreepCount=function()return 0 end
    s.bot.FindAoELocation=function(_,_,hero)return{count=hero and 2 or 0,targetloc={x=650,y=0,z=0}}end;s:warm()
    assert(s.module.ConsiderQ()>0)
end)
test('F02 Sniper nil AoE result is safe',function()
    local s=setup('sniper');s:activate('sniper_shrapnel');s.nearby={s.unit(600),s.unit(700)};s.bot.FindAoELocation=function()return nil end;s:warm()
    assert(s.module.ConsiderQ()==0)
end)
test('F03 ready Bonds alone cannot cancel Upheaval',function()
    local s=setup('warlock');s:activate('warlock_fatal_bonds');s.activeAbility=s.abilities.warlock_upheaval
    s.bot.IsChanneling=function()return true end;s.nearby={s.unit(500)};s.module.SkillsComplement();assert(not s.cleared and #s.actions==0)
end)
test('F03 actual interrupt opportunity may cancel Upheaval',function()
    local s=setup('warlock');s:activate('warlock_rain_of_chaos');s.activeAbility=s.abilities.warlock_upheaval
    local u=s.unit(500);u.IsChanneling=function()return true end;s.nearby={u};s.bot.IsChanneling=function()return true end
    s.module.SkillsComplement();assert(s.cleared)
end)
test('F03 unrelated channel and teleport are preserved',function()
    local s=setup('warlock');s:activate('warlock_fatal_bonds');s.activeAbility=s.ability('item_meteor_hammer');s.bot.IsChanneling=function()return true end
    s.module.SkillsComplement();assert(not s.cleared)
    s.activeAbility=s.abilities.warlock_upheaval;s.bot.modifiers={modifier_teleporting=true};s.module.SkillsComplement();assert(not s.cleared)
end)
test('F03 empty Upheaval may end',function()
    local s=setup('warlock');s.activeAbility=s.abilities.warlock_upheaval;s.bot.IsChanneling=function()return true end
    s.module.SkillsComplement();assert(s.cleared)
end)
test('F03 ready Word with no target does not block a useful Upheaval',function()
    local s=setup('warlock');s:activate('warlock_upheaval');s:activate('warlock_shadow_word');s.fight=true
    local a,b=s.unit(400),s.unit(450);a.modifiers={modifier_warlock_shadow_word=true};b.modifiers=a.modifiers;s.nearby={a,b}
    s.module.SkillsComplement();assert(s.actions[1][2]=='warlock_upheaval')
end)
test('F03 unusable Bonds does not block in-range ultimate',function()
    local s=setup('warlock');s:activate('warlock_rain_of_chaos');s:activate('warlock_fatal_bonds');s.nearby={s.unit(1150),s.unit(1200)};s.fight=true
    s.module.SkillsComplement();assert(s.actions[1][2]=='warlock_rain_of_chaos')
end)
test('F03 actual useful Bonds still precedes ordinary ultimate',function()
    local s=setup('warlock');s:activate('warlock_rain_of_chaos');s:activate('warlock_fatal_bonds');s.nearby={s.unit(500),s.unit(550)};s.fight=true
    s.module.SkillsComplement();assert(s.actions[1][2]=='warlock_fatal_bonds')
end)
test('F03 emergency ultimate cannot be displaced by a refresher sequence',function()
    local s=setup('warlock');s:activate('warlock_rain_of_chaos');local u=s.unit(500);u.IsChanneling=function()return true end;s.nearby={u}
    local ref=s.ability('item_refresher');ref.castable=true;s.items.item_refresher=ref
    s.bot.ActionQueue_UseAbility=function(_,a)assert(a==ref);s.actions[#s.actions+1]={'none',a:GetName()}end
    local loc=setmetatable({x=900,y=0,z=0},{__add=function(a)return a end});s.env.RandomVector=function()return {}end
    s.module.ConsiderRFR=function()return 0.8,loc end
    s.module.SkillsComplement();assert(#s.actions==1 and s.actions[1][2]=='warlock_rain_of_chaos' and s.actions[1][3].x==500)
end)
test('F04 unavailable chain parameters fail closed',function()
    local s=setup('warlock');local q=s:activate('warlock_fatal_bonds');q.GetSpecialValueInt=function()return 0 end
    s.nearby={s.unit(500),s.unit(550)};s.fight=true;assert(s.module.ConsiderQ()==0)
end)
test('F04 Bonds chooses the hero cluster, not list first',function()
    local s=setup('warlock');s:activate('warlock_fatal_bonds');local a,b,c=s.unit(-900),s.unit(500),s.unit(550);s.nearby={a,b,c};s.fight=true
    local d,u=s.module.ConsiderQ();assert(d>0 and u~=a)
end)
test('F04 Bonds models several jumps, not a single circle',function()
    local s=setup('warlock');s:activate('warlock_fatal_bonds');local a,b,c,d=s.unit(-900),s.unit(-250),s.unit(400),s.unit(1050)
    s.nearby={a,b,c,d};s.fight=true;local desire,picked=s.module.ConsiderQ();assert(desire>0 and picked==a)
end)
test('F04 Bonds can start on a legal creep to reach distant heroes',function()
    local s=setup('warlock');s:activate('warlock_fatal_bonds');local a,b,creep=s.unit(1100),s.unit(1200),s.unit(950);creep.hero=false
    s.nearby={a,b};s.bot.GetNearbyCreeps=function()return{creep}end;s.fight=true;local d,u=s.module.ConsiderQ();assert(d>0 and u==creep)
end)
test('F04 no new heroes means no pointless relink',function()
    local s=setup('warlock');s:activate('warlock_fatal_bonds');local a,b=s.unit(500),s.unit(550)
    a.modifiers={modifier_warlock_fatal_bonds=true};b.modifiers=a.modifiers;s.nearby={a,b};s.fight=true;assert(s.module.ConsiderQ()==0)
end)
test('F04 hidden unit locations are never queried',function()
    local s=setup('warlock');s:activate('warlock_fatal_bonds');local a,b=s.unit(500),s.unit(550);b.visible=false;b.GetLocation=function()error('hidden enemy query')end
    s.nearby={a,b};s.fight=true
    -- The API normally filters invisible enemies; emulate a stale handle too.
    s.bot.GetNearbyHeroes=function()return s.nearby end;assert(s.module.ConsiderQ()==0)
end)
test('F05 150HP cannot be killed by 120 raw spell damage',function()
    local s=setup('skeleton_king');s.bot.level=3;local q=s:activate('skeleton_king_hellfire_blast');local u=s.unit(500);u.hp=150;u.IsFacingLocation=function()return false end;s.nearby={u}
    s.j.GetAttackEnemysAllyCreepCount=function()return 0 end
    local reads={};s.j.WillMagicKillTarget=function(_,target,damage,delay)reads[#reads+1]={damage=damage,delay=delay};return damage>target.hp end
    s:warm();assert(s.module.ConsiderQ()==0);assert(reads[1].damage==80 and reads[2].damage==120)
    assert(reads[2].delay>2.4)
end)
test('F05 recovery during projectile and DOT prevents a false kill',function()
    local s=setup('skeleton_king');s.bot.level=3;s:activate('skeleton_king_hellfire_blast');local u=s.unit(500);u.hp=110;u.IsFacingLocation=function()return false end;s.nearby={u}
    s.j.GetAttackEnemysAllyCreepCount=function()return 0 end
    s.j.WillMagicKillTarget=function(_,target,damage,delay)return damage>target.hp+delay*10 end;s:warm();assert(s.module.ConsiderQ()==0)
end)
test('F06 Ether Shock API includes talent once at each level',function()
    for level=1,4 do
        local s=setup('shadow_shaman');s.bot.level=25;local q=s:activate('shadow_shaman_ether_shock',level);s.nearby={s.unit(400)}
        local t=s.abilities.special_bonus_unique_shadow_shaman_3;t.trained=true;t.special={value=250};s:warm();s.module.ConsiderQ()
        assert(s.kills[1].damage==q:GetSpecialValueInt('damage'))
    end
end)
test('F07 all roles defer the unimplemented Shard',function()
    for _,role in ipairs({'outfit_carry','outfit_mid','outfit_tank','outfit_priest','outfit_mage'})do
        local s=fixture('shadow_shaman',nil,role);for _,item in ipairs(s.module.sBuyList)do assert(item~='item_aghanims_shard')end
    end
end)
for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('Five-hero followups: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'five-hero followup regression')
