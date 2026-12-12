-- R357. Exercise the actual Salve selector, risk check and submission writer.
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
local function tango(unit,remaining,regen)
    unit.modifiers={modifier_tango_heal=true}
    unit.modifierDurations={modifier_tango_heal=remaining}
    unit.regen=regen
end
local function setup(hero)
    local s=fixture(hero or 'shadow_shaman')
    s.clock=579.1;s.bot.hp=800;s.bot.maxhp=800;s.commands={}
    s.env.ACTIVITY_ATTACK=1503;s.env.ACTIVITY_ATTACK2=1504
    s.bot.DistanceFromFountain=function()return 6500 end
    s.bot.GetAnimActivity=function()return 0 end
    s.bot.Action_UseAbilityOnEntity=function(_,item,target)
        assert(item:GetName()=='item_flask');s.commands[#s.commands+1]=target
    end
    s.bot.Action_MoveToLocation=function()error('unexpected move while healing')end
    s.ally=s.unit(180);s.ally.team=2;s.ally.hp=858;s.ally.maxhp=1070
    -- +13 HP/sec from samples before the cast, already inclusive of Tango.
    tango(s.ally,588.467-s.clock,13)
    s.allies={s.bot,s.ally}
    s:loadGeneric();s.x=up(up(s.env.BuybackUsageThink,'ItemUsageComplement'),'X')
    s.flask=s.ability('item_flask');s.flask.special={health_regen=30,buff_duration=13,AbilityCastRange=250}
    function s:select()return self.x.ConsiderItemDesire.item_flask(self.flask)end
    function s:submit(target)return self.x.SetUseItem(self.flask,target,'unit')end
    function s:allowed(target)
        local d,t=self:select();assert(d>0 and t==target,'did not select intended recipient')
        self:submit(t);assert(#self.commands==1 and self.commands[1]==target,'lost valid Salve')
    end
    function s:reason()
        local _,risk=self.j.CanSustainRecovery(self.ally,self.flask);return risk.recoveryReason
    end
    return s
end
test('R357 579.100 safe ally at 858/1070 with 9.367s left defers the gift',function()
    local s=setup();assert(s:reason()=='ally-tango-overlap');assert(s:select()==0)
    s:submit(s.ally);assert(#s.commands==0)
    s.clock=s.clock+2;s.ally.hp=884;tango(s.ally,7.367,13);assert(s:select()==0)
end)
test('Tango acquired after selection is rechecked by the only writer',function()
    local s=setup();s.ally.modifiers={};local d,t=s:select();assert(d>0 and t==s.ally)
    tango(s.ally,9.367,13);s:submit(t);assert(#s.commands==0)
    s.ally.hp=630;s:allowed(s.ally)
end)
test('R357 160.033 self at 268/740 keeps Salve on top of Tango',function()
    local s=setup('skeleton_king');s.clock=160.033;s.bot.hp=268;s.bot.maxhp=740
    tango(s.bot,175.6-s.clock,13);s:allowed(s.bot)
end)
test('another needy recipient is still selected',function()
    local s=setup();local other=s.unit(200);other.team=2;other.hp=900;other.maxhp=1150
    s.allies={s.bot,s.ally,other};s:allowed(other)
end)
test('no active Tango leaves the base rule unchanged',function()
    local s=setup();s.ally.modifiers={};s:allowed(s.ally)
end)
test('missing invalid or almost expired duration has no assumed future healing',function()
    for _,left in ipairs({-1,0,1,7.5,math.huge,0/0}) do
        local s=setup();tango(s.ally,left,13);s:allowed(s.ally)
    end
end)
test('do not count an inferred Tango rate on top of reported regen',function()
    for _,regen in ipairs({0,4,6,math.huge}) do
        local s=setup();tango(s.ally,9.367,regen);s:allowed(s.ally)
    end
end)
test('insufficient healing before either buff expires keeps the gift',function()
    local s=setup();s.flask.special.buff_duration=7;s:allowed(s.ally)
end)
test('severity and damage pressure outweigh a possible projected cap',function()
    local s=setup();s.ally.hp=208;s.ally.maxhp=420;s:allowed(s.ally)
    s=setup();s.ally.hp=820;s:allowed(s.ally)
    s=setup();s.ally.hp=240;s:allowed(s.ally)
end)
test('unreadable special values do not create an overlap veto',function()
    local s=setup();s.flask.special={};assert(s:reason()=='ready')
end)
test('nonbreaking lane chip still permits needed recovery',function()
    local s=setup();local u=s.unit(220);u.hero=false;u.name='npc_dota_creep_badguys_ranged'
    u.GetPlayerID=function()return -1 end;u.damage=10;u.target=s.ally;u.range=500
    s.ally.GetNearbyCreeps=function()return {u}end
    local ok,r=s.j.CanSustainRecovery(s.ally,s.flask)
    assert(ok and r.recoveryChipDamage>0 and r.recoveryReason=='ready');s:allowed(s.ally)
end)
test('recent damage still blocks selection and live projectile still blocks submission',function()
    local s=setup();s.ally.recent=true;assert(s:select()==0)
    s.ally.recent=false;s.ally.projectiles={{is_attack=true}}
    assert(s:reason()=='active-or-unknown-damage');s:submit(s.ally);assert(#s.commands==0)
end)
assert(#errors==0,table.concat(errors,'\n'))
print(string.format('Ally Salve overlap: %d passed, 0 failed',passed))
