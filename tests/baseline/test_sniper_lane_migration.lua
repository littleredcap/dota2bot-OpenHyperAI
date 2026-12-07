local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local mt={}
local function vec(x,y,z)return setmetatable({x=x,y=y or 0,z=z or 0},mt)end
mt.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
mt.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
mt.__mul=function(a,b)if type(a)=='number'then return vec(a*b.x,a*b.y,a*b.z)end;return vec(a.x*b,a.y*b,a.z*b)end
mt.__div=function(a,b)return vec(a.x/b,a.y/b,a.z/b)end
local function setup()
    local s=fixture('sniper',1,'outfit_mid')
    s.env.LANE_MID=2;s.env.BOT_MODE_LANING=1;s.env.BOT_MODE_RETREAT=2;s.env.BOT_MODE_ATTACK=3
    s.env.GameTime=function()return s.clock+162 end;s.env.GetHeightLevel=function()return 0 end
    s.env.ACTIVITY_ATTACK=1503;s.env.ACTIVITY_ATTACK2=1504
    s.env.Vector=vec;s.bot.range=600;s.bot.mana=300;s.bot.level=4;s.bot.hp=880;s.bot.maxhp=880
    s.bot.GetLocation=function()return vec(0)end
    s.bot.GetAssignedLane=function()return s.lane or 2 end
    s.bot.GetAttackSpeed=function()return 1 end;s.bot.GetAttackProjectileSpeed=function()return 3000 end
    s.bot.GetLastAttackTime=function()return 0 end;s.bot.GetAnimCycle=function()return 0 end
    s.bot.GetAnimActivity=function()return s.windup and 1503 or 0 end
    s.bot.GetNearbyLaneCreeps=function(_,_,enemy)return enemy and s.creeps or s.allyCreeps end
    s.bot.GetNearbyHeroes=function(_,range,enemy)
        local out={};for _,u in ipairs(enemy and s.nearby or s.allies)do if s.env.GetUnitToUnitDistance(s.bot,u)<=range then out[#out+1]=u end end;return out
    end
    s.creeps={};s.allyCreeps={};s.abilities.sniper_assassinate.level=0
    s.q=s:activate('sniper_shrapnel');s.q.IsInAbilityPhase=function()return s.phase==true end
    function s:creep(x,hp,enemy)
        local c=self.unit(x);c.hero=false;c.name='npc_dota_creep_'..(enemy==false and 'goodguys' or 'badguys')..'_melee'
        c.team=enemy==false and 2 or 3;c.hp=hp or 500;c.maxhp=550;c.GetLocation=function()return vec(c.x)end
        return c
    end
    function s:wave(x)
        self.creeps={self:creep(x or 400,500)};self.allyCreeps={}
        local u=self.unit(x or 400);u.damage=0;u.mana=0;u.range=150;u.GetLocation=function()return vec(u.x)end
        self.nearby={u};self.target=u;self.bot.target=u;self.enemy=u
        return u
    end
    s.j.GetInLocLaneCreepCount=function(_,_,radius,point)
        local count=0;for _,c in ipairs(s.creeps)do if c:CanBeSeen() and s.env.GetUnitToLocationDistance(c,point)<=radius then count=count+1 end end;return count
    end
    function s:warm()
        local saved={};for _,k in ipairs({'ConsiderQ','ConsiderE','ConsiderR','ConsiderAS','ConsiderTarget'})do saved[k]=self.module[k];self.module[k]=function()return 0 end end
        self.module.SkillsComplement();for k,v in pairs(saved)do self.module[k]=v end
    end
    function s:castQ()
        self.module.ConsiderR=function()return 0 end;self.module.ConsiderE=function()return 0 end
        self.module.ConsiderAS=function()return 0 end;self.module.ConsiderTarget=function()end
        self.module.SkillsComplement()
    end
    function s:confirmQ()
        self.phase=true;self.clock=self.clock+0.1;self:warm();self.phase=false
        self.bot.mana=self.bot.mana-self.q:GetManaCost();self.clock=self.clock+0.3;self:warm()
    end
    return s
end
test('mid plan is deterministic and keeps Headshot plus rank-three Shrapnel by level nine',function()
    for _,choice in ipairs({1,2,8,99})do
        local s=fixture('sniper',choice,'outfit_mid');local plan=s.module.sSkillList
        assert(plan[1]=='sniper_headshot' and plan[7]=='sniper_headshot')
        assert(plan[8]=='sniper_shrapnel' and plan[9]=='sniper_shrapnel')
        assert(plan[10]=='special_bonus_unique_sniper_headshot_damage')
    end
end)
test('mid cannot randomly change early gear into a Midas plan',function()
    local s=fixture('sniper',99,'outfit_mid');assert(s.module.sBuyList[1]=='item_mid_outfit')
    assert(not table.concat(s.module.sBuyList,' '):find('item_hand_of_midas',1,true))
end)
test('carry keeps the alternative skill and Midas plans',function()
    local a,b=fixture('sniper',1),fixture('sniper',2);assert(a.module.sSkillList[8]~=b.module.sSkillList[8])
    local c=fixture('sniper',99);assert(table.concat(c.module.sBuyList,' '):find('item_hand_of_midas',1,true))
end)
test('early mana below 280 may cover a hero and creep while reserving the next Q',function()
    local s=setup();s:wave();s.bot.mana=200;s:warm();local d,p=s.module.ConsiderQ();assert(d>0 and p.x==400)
    assert(math.abs(s.extrapolation-1.5)<0.00001,'current cast point plus current damage delay')
end)
test('learned Assassinate mana is reserved',function()
    local s=setup();s:wave();s.abilities.sniper_assassinate.level=1;s.bot.mana=249;s:warm()
    assert(s.module.ConsiderQ()==0);s.bot.mana=250;assert(s.module.ConsiderQ()>0)
end)
test('nearby hero and creep may share an intermediate center',function()
    local s=setup();s:wave(500);s.creeps[1].x=1100;s:warm();local d,p=s.module.ConsiderQ();assert(d>0 and p.x==800)
end)
test('separated hero and wave are not blindly chased',function()
    local s=setup();s:wave(100);s.creeps[1].x=1000;s:warm();assert(s.module.ConsiderQ()==0)
end)
test('an empty hero opportunity does not shove the lane',function()
    local s=setup();s:wave();s.nearby={};s.target=nil;s.bot.target=nil;s:warm();assert(s.module.ConsiderQ()==0)
end)
test('hidden enemy is filtered before prediction',function()
    local s=setup();s:wave();s.enemy.visible=false;s.enemy.GetExtrapolatedLocation=function()error('fog prediction')end
    s.j.GetCorrectLoc=function(u)assert(u:CanBeSeen());return u:GetLocation()end;s:warm();assert(s.module.ConsiderQ()==0)
end)
test('ordinary attack windup cannot be displaced by lane Q',function()
    local s=setup();s:wave();s.windup=true;s:warm();assert(s.module.ConsiderQ()==0)
end)
test('current last hit is preserved',function()
    local s=setup();s:wave();s.creeps[1].hp=40;s:warm();assert(s.module.ConsiderQ()==0)
end)
test('current legal deny is preserved',function()
    local s=setup();s:wave();s.allyCreeps={s:creep(300,40,false)};s:warm();assert(s.module.ConsiderQ()==0)
end)
test('ally above half health does not create a fictitious deny',function()
    local s=setup();s:wave();local c=s:creep(300,40,false);c.maxhp=60;s.allyCreeps={c};s:warm();assert(s.module.ConsiderQ()>0)
end)
test('incoming creep projectile can create a pending last hit',function()
    local s=setup();s:wave();s.creeps[1].hp=100;local a=s:creep(0);a.damage=80;a.GetAttackProjectileSpeed=function()return 1000 end
    s.creeps[1].projectiles={{is_attack=true,caster=a,location=vec(350)}};s:warm();assert(s.module.ConsiderQ()==0)
end)
test('a creep already dying to another projectile is not reserved',function()
    local s=setup();s:wave();s.creeps[1].hp=40;local a=s:creep(0);a.damage=80;a.GetAttackProjectileSpeed=function()return 1000 end
    s.creeps[1].projectiles={{is_attack=true,caster=a,location=vec(350)}};s:warm();assert(s.module.ConsiderQ()>0)
end)
test('Q occupation protects a shot that opens just after the normal impact',function()
    local s=setup();s:wave();s.creeps[1].hp=100;local a=s:creep(0);a.damage=80;a.GetAttackProjectileSpeed=function()return 1000 end
    s.creeps[1].projectiles={{is_attack=true,caster=a,location=vec(-150)}};s:warm();assert(s.module.ConsiderQ()==0)
end)
test('unconfirmed Q submission does not mark a field as active',function()
    local s=setup();s:wave();s:castQ();assert(#s.actions==1 and not s.module.IsAbiltyQCastedHere(vec(400),400))
end)
test('canceled Q can retry without a ten-second phantom field',function()
    local s=setup();s:wave();s:castQ();s.clock=102;s:castQ();assert(#s.actions==2)
end)
test('two confirmed fields are both remembered',function()
    local s=setup();s.bot.mana=600;s:wave(200);s:castQ();s:confirmQ();s.clock=102;s:wave(900);s:castQ();s:confirmQ()
    assert(s.module.IsAbiltyQCastedHere(vec(200),400) and s.module.IsAbiltyQCastedHere(vec(900),400))
end)
test('lane pressure preserves the last estimated charge and later recharge restores it',function()
    local s=setup();s.bot.mana=600;s:wave(200);s:castQ();s:confirmQ();s.clock=102;s:wave(900);s:castQ();s:confirmQ()
    s.clock=104;s:wave(1500);s:warm();assert(s.module.ConsiderQ()==0)
    s.clock=136;s:warm();assert(s.module.ConsiderQ()>0)
end)
test('confirmed fields expire using the current delay and duration',function()
    local s=setup();s:wave();s:castQ();s:confirmQ();s.clock=111.5;assert(s.module.IsAbiltyQCastedHere(vec(400),400))
    s.clock=111.7;assert(not s.module.IsAbiltyQCastedHere(vec(400),400))
end)
test('another active spell cannot confirm a pending Shrapnel via mana loss',function()
    local s=setup();s:wave();s:castQ();s.bot.mana=225;s.clock=100.5;s.activeAbility=s.abilities.sniper_assassinate;s:warm()
    assert(not s.module.IsAbiltyQCastedHere(vec(400),400))
end)
test('out-of-range point never queues a walk-to-cast',function()
    local s=setup();s:wave();s.module.ConsiderR=function()return 0 end;s.module.ConsiderE=function()return 0 end
    s.module.ConsiderQ=function()return .8,vec(1900)end;s.module.ConsiderAS=function()return 0 end
    s.module.SkillsComplement();assert(#s.actions==0)
end)
test('Aim uses an in-range, covered reach advantage before the attack starts',function()
    local s=setup();s:wave(450);s.creeps={s:creep(400),s:creep(420)};s.allyCreeps={s:creep(300,500,false),s:creep(350,500,false)}
    s:activate('sniper_take_aim');s:warm();assert(s.module.ConsiderE()>0)
end)
test('Aim may exploit the visible enemy shot cooldown',function()
    local s=setup();s:wave(450);s.enemy.range=600;s.enemy.target=s.creeps[1];s.enemy.GetLastAttackTime=function()return s.clock+161.8 end
    s.allyCreeps={s:creep(300,500,false),s:creep(350,500,false)};s.creeps[2]=s:creep(420)
    s:activate('sniper_take_aim');s:warm();assert(s.module.ConsiderE()>0)
end)
test('Aim does not cancel a released-order windup',function()
    local s=setup();s:wave();s:activate('sniper_take_aim');s.windup=true;s:warm();assert(s.module.ConsiderE()==0 and not s.cleared)
end)
test('Aim does not spend a last-hit window',function()
    local s=setup();s:wave();s.creeps[1].hp=40;s:activate('sniper_take_aim');s:warm();assert(s.module.ConsiderE()==0)
end)
test('Aim does not slow a low-health retreat or pursue a distant enemy',function()
    local s=setup();s:wave();s:activate('sniper_take_aim');s.bot.hp=440;s:warm();assert(s.module.ConsiderE()==0)
    s.bot.hp=880;s.retreat=true;assert(s.module.ConsiderE()==0)
    s.retreat=false;s.enemy.x=700;assert(s.module.ConsiderE()==0)
end)
test('Aim does not stand in an uncovered enemy wave',function()
    local s=setup();s:wave();s.creeps={s:creep(400),s:creep(420),s:creep(440),s:creep(460)}
    s:activate('sniper_take_aim');s:warm();assert(s.module.ConsiderE()==0)
end)
test('the existing visible-lethal boundary still rejects lane aggression',function()
    local s=setup();s:wave();s.bot.hp=80;s.enemy.damage=200;s.enemy.range=600;s.clock=437.4;s:warm()
    assert(s.module.ConsiderQ()==0);s:activate('sniper_take_aim');assert(s.module.ConsiderE()==0)
end)
test('old field coverage does not grow when Shrapnel levels up',function()
    local s=setup();s:wave();s:castQ();s:confirmQ();s.q.level=4
    assert(not s.module.IsAbiltyQCastedHere(vec(900),475))
end)
test('mana deducted during the cast phase is not forgotten at release',function()
    local s=setup();s:wave();s:castQ();s.phase=true;s.bot.mana=225;s.clock=100.1;s:warm()
    assert(not s.module.IsAbiltyQCastedHere(vec(400),400))
    s.phase=false;s.clock=100.4;s:warm();assert(s.module.IsAbiltyQCastedHere(vec(400),400))
end)
test('unattributed mana loss alone cannot confirm a live Shrapnel field',function()
    local s=setup();s:wave();s:castQ();s.bot.mana=225;s.clock=100.4;s:warm()
    assert(not s.module.IsAbiltyQCastedHere(vec(400),400))
end)
test('the deterministic mid plan can spend all fifteen legal level points',function()
    local s=fixture('sniper',2,'outfit_mid');local data=dofile('tests/baseline/patch742_data.lua')
    local points,spent,tier=0,0,{}
    for slot,name in pairs(data.heroes.sniper)do if name:find('special_bonus_',1,true)==1 then tier[name]=math.floor((slot-10)/2)+1 end end
    for _,a in pairs(s.abilities)do
        a.level=0
        a.CanAbilityBeUpgraded=function(self)
            local minimum=tier[self.name]and(5+tier[self.name]*5)or(self.d.AbilityType=='ABILITY_TYPE_ULTIMATE'and(6+self.level*6)or(1+self.level*2))
            return points>0 and s.bot.level>=minimum and self.level<self:GetMaxLevel()and math.floor(self:GetBehavior()/64)%2==0
        end
    end
    s.bot.GetAbilityPoints=function()return points end
    s.bot.ActionImmediate_LevelAbility=function(_,name)local a=assert(s.abilities[name]);assert(a:CanAbilityBeUpgraded());a.level=a.level+1;points=points-1;spent=spent+1 end
    for level=1,15 do s.bot.level=level;points=points+1;while points>0 do if not s.j.Skill.TryLevelUp(s.bot,s.module.sSkillList)then break end end end
    assert(spent==15 and points==0)
end)
test('Aim rejects unseen, attack-immune and invulnerable targets',function()
    for _,key in ipairs({'hidden','immune','invulnerable'})do
        local s=setup();s:wave(450);s.creeps={s:creep(400),s:creep(420)}
        s.allyCreeps={s:creep(300,500,false),s:creep(350,500,false)};s:activate('sniper_take_aim')
        if key=='hidden'then s.enemy.visible=false
        elseif key=='immune'then s.enemy.IsAttackImmune=function()return true end
        else s.enemy.IsInvulnerable=function()return true end end
        s:warm();assert(s.module.ConsiderE()==0,key)
    end
end)
for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('Sniper OHA lane migration: '..passed..' passed, '..#errors..' failed')
assert(#errors==0)
