local fixture=dofile('tests/baseline/patch742_fixture.lua')
local scene=dofile('tests/baseline/fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local function up(fn,key,value)
    for i=1,80 do local k,v=debug.getupvalue(fn,i);if k==nil then break end;if k==key then if value~=nil then debug.setupvalue(fn,i,value)end;return v end end
    error('missing real upvalue '..key)
end
local function setup()
    local s=fixture('sniper');s.env.BOT_MODE_LANING=1;s.env.BOT_MODE_RETREAT=2;s.env.BOT_MODE_RUNE=4
    s.env.BOT_MODE_DESIRE_MODERATE=0.5;s.env.BOT_MODE_DESIRE_HIGH=0.75
    s.clock=437.4;s.bot.hp=193;s.bot.maxhp=880;s.bot.recent=true;s.bot.level=6
    local e=s.unit(760);e.mana=350;e.damage=48;e.range=550;e.name='npc_dota_hero_sniper'
    local r=s.ability('sniper_assassinate');r.level=1;e.abilities={[5]=r};s.nearby={e};s.enemy=e
    s.j.GetTeamFountain=function()return{x=-6600,y=-6400,z=0}end
    s.j.GetMP=function()return 1 end;s.j.GetAllyCount=function()return 1 end
    s.bot.DistanceFromFountain=function()return 6500 end
    s.bot.GetItemInSlot=function()return nil end
    function s:loadItemHandlers()
        s:loadGeneric();local item=up(s.env.BuybackUsageThink,'ItemUsageComplement');local x=up(item,'X')
        x.CanJuke=function()return true end;x.GetNumHeroWithinRange=function()return #s.nearby end
        x.IsFarmingAlways=function()return false end;s.j.Role.ShouldTpToFarm=function()return false end
        return x.ConsiderItemDesire
    end
    return s
end
test('R296 7:17 visible affordable Assassinate exceeds 193 HP',function()
    local s=setup();local r=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(r.lethal and r.spellDamage==300 and r.damage>=300)
end)
test('visible mana, not hidden enemy cooldown, limits the spell budget',function()
    local s=setup();s.enemy.mana=174;s.enemy.damage=0
    s.enemy.abilities[5].IsFullyCastable=function()error('private cooldown queried')end
    assert(not s.j.GetVisibleThreatBudget(s.bot,3).lethal)
    s.enemy.mana=175;assert(s.j.GetVisibleThreatBudget(s.bot,3).lethal)
end)
test('untrained ultimate cannot create an imaginary threat',function()
    local s=setup();s.enemy.abilities[5].level=0;s.enemy.damage=0
    assert(not s.j.GetVisibleThreatBudget(s.bot,3).lethal)
end)
test('hidden handle is filtered before reading position/mana/skills',function()
    local s=setup();s.enemy.visible=false;s.enemy.GetLocation=function()error('fog position')end;s.enemy.GetMana=function()error('fog mana')end
    assert(not s.j.GetVisibleThreatBudget(s.bot,3).lethal)
end)
test('spell windup and projectile arrival must fit the horizon',function()
    local s=setup();s.enemy.damage=0;assert(not s.j.GetVisibleThreatBudget(s.bot,2).lethal)
    assert(s.j.GetVisibleThreatBudget(s.bot,2.5).lethal)
end)
test('a visible long-range caster outside the nearby-hero query is still considered',function()
    local s=setup();s.enemy.x=2500;s.enemy.damage=0
    assert(s.j.GetVisibleThreatBudget(s.bot,3).damage==300)
end)
test('different active damage fields add rather than replace each other',function()
    local s=setup();s.enemy.mana=0;s.enemy.damage=0;s.enemy.abilities[0]=s.ability('sniper_shrapnel')
    local v=s.unit(500);v.mana=0;v.damage=0;v.abilities={[0]=s.ability('viper_nethertoxin')};s.nearby={s.enemy,v}
    s.bot.modifiers={modifier_sniper_shrapnel_slow=true,modifier_viper_nethertoxin=true}
    assert(s.j.GetVisibleThreatBudget(s.bot,3).fieldDamage==195)
end)
test('spell windup replaces attacks rather than double counting a full window',function()
    local s=setup();s.enemy.x=0;s.enemy.range=600;s.enemy.damage=100
    s.enemy.GetAttackPoint=function()return 0.3 end;s.enemy.GetSecondsPerAttack=function()return 1 end
    local r=s.j.GetVisibleThreatBudget(s.bot,3);assert(r.damage==400)
end)
test('regeneration and resistance participate in survival, without raw-damage kills',function()
    local s=setup();s.enemy.damage=0;s.bot.hp=230;s.bot.regen=10
    s.bot.GetActualIncomingDamage=function(_,d,k)return k==2 and d*0.75 or d end
    assert(not s.j.GetVisibleThreatBudget(s.bot,3).lethal)
end)
test('already paid Shrapnel persists with an empty caster mana pool',function()
    local s=setup();s.enemy.mana=0;s.enemy.damage=0;s.enemy.abilities[0]=s.ability('sniper_shrapnel');s.enemy.abilities[0].level=1
    s.bot.modifiers={modifier_sniper_shrapnel_slow=true};s.bot.hp=50
    local r=s.j.GetVisibleThreatBudget(s.bot,3);assert(r.fieldDamage==90 and r.lethal)
end)
test('a present Shrapnel modifier remains hazardous without the recent-damage flag',function()
    local s=setup();s.enemy.mana=0;s.enemy.damage=0;s.enemy.abilities[0]=s.ability('sniper_shrapnel');s.bot.modifiers={modifier_sniper_shrapnel_slow=true};s.bot.recent=false
    assert(s.j.GetVisibleThreatBudget(s.bot,3).fieldDamage==90)
end)
test('R296 exposed tower focus enters the same budget',function()
    local s=setup();s.nearby={};local tower=s.unit(400);tower.damage=150;tower.target=s.bot;tower.hero=false;tower.range=700
    s.bot.GetNearbyTowers=function()return{tower}end;s.bot.hp=200
    assert(s.j.GetVisibleThreatBudget(s.bot,3).towerDamage==300)
    assert(s.j.ShouldDisengageLane(s.bot))
end)
test('a tower firing at allied creeps is not fabricated as incoming focus',function()
    local s=setup();s.nearby={};local tower=s.unit(400);tower.damage=500;tower.hero=false;tower.range=700
    s.bot.GetNearbyTowers=function()return{tower}end;assert(not s.j.ShouldDisengageLane(s.bot))
end)
test('a launched projectile still matters after leaving the tower attack radius',function()
    local s=setup();s.nearby={};s.bot.hp=80;local tower=s.unit(1000);tower.hero=false;tower.damage=100
    s.bot.projectiles={{caster=tower,is_attack=true}}
    assert(s.j.GetVisibleThreatBudget(s.bot,3).lethal)
end)
test('an incoming hit is a floor rather than an extra copy of future attacks',function()
    local s=setup();s.enemy.abilities={};s.enemy.x=0;s.enemy.damage=100;s.enemy.range=600
    s.bot.projectiles={{caster=s.enemy,is_attack=true}};local r=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(r.projectileDamage==100 and r.damage==200)
end)
test('R296 retained last-hit target cannot bypass current lethal danger',function()
    local s=scene();s.clock=437.4;s.bot.v.hp=700;s.bot.v.maxhp=880
    local creep=s.unit{hp=20,team=3,x=100};s.nearby={creep};assert(s.roam.GetDesire()>0)
    s.bot.v.hp=90;s.enemies={s.unit{hero=true,team=3,x=100,range=600,damage=100,interval=1}}
    assert(s.roam.GetDesire()==1.25);s.j.GetTeamFountain=function()return{x=-6000,y=-6000}end
    s.j.GetLocationTowardDistanceLocation=function()return{x=-600,y=-600}end
    s.roam.Think();assert(s.actions[#s.actions][1]=='move')
end)
test('selected Think rechecks danger even if a last-hit desire was just selected',function()
    local s=scene();s.clock=437.4;s.bot.v.hp=700;s.bot.v.maxhp=880;s.nearby={s.unit{hp=20,team=3,x=100}};s.roam.GetDesire()
    s.bot.v.hp=90;s.enemies={s.unit{hero=true,team=3,x=100,range=600,damage=100,interval=1}}
    s.j.GetTeamFountain=function()return{x=-6000,y=-6000}end;s.j.GetLocationTowardDistanceLocation=function()return{x=-600,y=-600}end
    s.roam.Think();assert(s.actions[#s.actions][1]=='move')
end)
test('normal started attack is preserved when no lethal threat exists',function()
    local s=scene();s.bot.v.hp=700;s.nearby={s.unit{hp=20,team=3,x=100}};s.roam.GetDesire();s.roam.Think()
    assert(s.actions[#s.actions][1]=='attack');for _,a in ipairs(s.actions)do assert(a[1]~='clear')end
end)
test('temporary safety ownership is released when current inputs become safe',function()
    local s=scene();s.bot.v.hp=10;s.enemies={s.unit{hero=true,team=3,x=100,range=600,damage=100}};assert(s.roam.GetDesire()==1.25)
    s.bot.v.hp=700;s.enemies={};s.nearby={s.unit{hp=20,team=3,x=100}};assert(s.roam.GetDesire()==1)
    s.roam.Think();assert(s.actions[#s.actions][1]=='attack')
end)
test('unrelated active channel is preserved by action constraints',function()
    local s=scene();s.bot.v.hp=10;s.bot.v.channel=true;s.enemies={s.unit{hero=true,team=3,x=100,range=600,damage=100}};s.roam.GetDesire();local n=#s.actions;s.roam.Think();assert(#s.actions==n)
end)
test('R296 recovery fallback cannot begin a lethal TP merely because CanJuke says yes',function()
    local s=setup();s.bot.hp=157;local items=s:loadItemHandlers();local tp=s.ability('item_tpscroll')
    assert(items.item_tpscroll(tp)==0)
end)
test('an uncontested safe recovery TP remains available',function()
    local s=setup();s.nearby={};s.bot.hp=100;s.retreat=true;s.bot.GetActiveMode=function()return 2 end;s.bot.GetActiveModeDesire=function()return 0.8 end
    local items=s:loadItemHandlers();local handler=items.item_tpscroll;up(handler,'nMode',2)
    assert(handler(s.ability('item_tpscroll'))>0)
end)
test('R296 Faerie Fire is used before the 90-HP trap, in any combat mode',function()
    local s=setup();s.bot.hp=293;local items=s:loadItemHandlers();local fire={GetSpecialValueInt=function()return 85 end,GetName=function()return'item_faerie_fire'end}
    assert(items.item_faerie_fire(fire)>0)
end)
test('Faerie Fire is not consumed at healthy HP, at fountain, or without a combat window',function()
    local s=setup();local items=s:loadItemHandlers();local fire={GetSpecialValueInt=function()return 85 end,GetName=function()return'item_faerie_fire'end}
    s.bot.hp=850;assert(items.item_faerie_fire(fire)==0)
    s.bot.hp=190;s.bot.recent=false;s.nearby={};assert(items.item_faerie_fire(fire)==0)
    s.bot.recent=true;s.bot.DistanceFromFountain=function()return 500 end;assert(items.item_faerie_fire(fire)==0)
end)
test('Sniper cannot commit offense in the observed lethal window',function()
    local s=setup();s:activate('sniper_shrapnel');s:activate('sniper_take_aim');s:activate('sniper_assassinate')
    assert(s.module.ConsiderQ()==0 and s.module.ConsiderE()==0 and s.module.ConsiderR()==0)
end)
test('actual Sniper coordinator refuses the observed extra Q instead of queueing it',function()
    local s=setup();s:activate('sniper_shrapnel',3);s.target=s.enemy
    s.j.GetUnitTowardDistanceLocation=function(_,_,d)return{x=d,y=0,z=0}end
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('one engine tick shares the risk observation, but healing and a new tick invalidate it',function()
    local s=setup();local reads=0;s.enemy.GetMana=function()reads=reads+1;return 350 end
    assert(s.j.ShouldDisengageLane(s.bot));local first=reads
    assert(s.j.ShouldDisengageLane(s.bot));assert(reads==first)
    s.bot.hp=800;assert(not s.j.ShouldDisengageLane(s.bot));assert(reads>first)
    local second=reads;s.clock=s.clock+0.1;s.j.ShouldDisengageLane(s.bot);assert(reads>second)
end)
test('lane safety admission does not rewrite later teamfight ownership',function()
    local s=setup();s.clock=721;assert(not s.j.ShouldDisengageLane(s.bot))
end)
for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('R296 survival: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'R296 survival regression')
