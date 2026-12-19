-- R358. The replay confirms movement after pickup, not the rune type or
-- the engine's failure reason. Generic direct-pickup boundaries below use a
-- known non-Water type; R388 unknown South input is tested in handoff cases.
local fixture=dofile('tests/baseline/rune_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)
    local ok,msg=pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(msg) end
end
local function setup(distance)
    local s=fixture()
    s.now=183.433;s.bot.x=distance or 1512.4;s.bot.hp=754;s.bot.maxhp=780
    for i=0,3 do s.locations[i]=s.env.Vector(i==1 and 0 or 5000,0,0) end
    s.statuses[1]=s.env.RUNE_STATUS_AVAILABLE
    s.env.RUNE_WATER=81 -- arbitrary test constant, no hardcoded live type
    s.env.RUNE_DOUBLEDAMAGE=82;s.kind=82 -- known other type retains native Rune path
    s.env.IsLocationVisible=function()return not s.fog end
    s.env.GetRuneType=function(id)
        assert(not s.fog and s.statuses[id]==s.env.RUNE_STATUS_AVAILABLE,'unobserved rune read')
        assert(id==1,'another rune cannot borrow a type')
        return s.kind
    end
    s.bot.GetCurrentMovementSpeed=function()return 285 end
    s.bot.GetMana=function()return s.mana or 387 end
    s.bot.GetMaxMana=function()return 387 end
    function s:step(t,x)
        self.now,self.bot.x=t,x
        assert(self.rune.GetDesire()>0,'missing rune bid')
        self.rune.Think()
    end
    function s:reject()
        local before=#self.actions
        assert(self.rune.GetDesire()==0,'unexpected rune bid')
        self.rune.Think()
        assert(before==#self.actions,'rejected rune submitted a command')
    end
    return s
end

test('generic known-other proximity drift 49 to 68 to 88 keeps pickup until original expiry',function()
    local s=setup()
    s:step(183.433,1512.4);s:step(188.967,49.4)
    assert(#s.actions==2 and s.actions[2][1]=='pickup')
    s:step(189.100,68.3);s:step(190.233,88.6);s:step(190.533,22.1);s:step(191.300,64.4)
    assert(#s.actions==2,'replaced live pickup')
    s.now=191.767;s:reject()
end)
test('a finished or rejected pickup allows another approach under the old deadline',function()
    local s=setup()
    s:step(188.967,49.4);s.bot.action=s.env.BOT_ACTION_TYPE_IDLE
    s:step(189.100,68.3);assert(s.actions[2][1]=='move')
    s:step(190.533,22.1);assert(s.actions[3][1]=='pickup')
end)
test('another candidate cannot overwrite a still live pickup',function()
    local s=setup()
    s:step(188.967,49.4)
    s.locations[2]=s.env.Vector(100,0,0);s.statuses[2]=1
    s:step(189.100,170);assert(#s.actions==1)
    s.statuses[1]=2;s:step(189.200,170)
    assert(s.actions[2][1]=='move' and s.actions[2][2]==s.locations[2])
end)
test('a new cycle cannot inherit an old pickup action',function()
    local s=setup()
    s:step(238,49);s:step(240.1,150);assert(s.actions[2][1]=='move')
end)
test('close visible attacker blocks a bid even inside the old 400-unit shortcut',function()
    local s=setup(70)
    local enemy=s.unit(330);enemy.target=s.bot
    s.bot.GetNearbyHeroes=function()return{enemy}end
    s:reject()
    enemy.target=nil;s:step(188.967,49.4)
    enemy.target=s.bot;s.now=189.1;s.bot.x=68.3;s:reject()
    assert(#s.actions==1,'threat release must not emit a cancel or move')
end)
test('lost sight never reads hidden attack target',function()
    local s=setup(70)
    local enemy=s.unit(310);enemy.CanBeSeen=function()return false end
    enemy.GetAttackTarget=function()error('fog read')end
    s.bot.GetNearbyHeroes=function()return{enemy}end
    s:step(188.967,49.4);assert(s.actions[1][1]=='pickup')
end)
test('safety is rechecked between selection and submission',function()
    local s=setup(40);assert(s.rune.GetDesire()>0)
    local enemy=s.unit(300);enemy.target=s.bot
    s.bot.GetNearbyHeroes=function()return{enemy}end
    s.rune.Think();assert(#s.actions==0)
end)
test('near-full without Bottle defers only a confirmed long Water trip',function()
    local s=setup();s.kind=s.env.RUNE_WATER;s:reject()
    s:step(184,380);assert(s.actions[1][1]=='move')
    s:step(185,40);assert(#s.actions==1 and s.rune.GetDesire()==0,'South Water contact must yield to native Item without a direct Rune call')
end)
test('real HP or mana need keeps Water travel',function()
    local s=setup();s.kind=s.env.RUNE_WATER;s.bot.hp=451;s:step(241.9,1544)
    s=setup();s.kind=s.env.RUNE_WATER;s.mana=250;s:step(183.433,1512)
end)
test('empty Bottle before OnStart remains eligible',function()
    local s=setup();s.kind=s.env.RUNE_WATER
    s.bot.FindItemSlot=function(_,item)return item=='item_bottle' and 0 or -1 end
    s.bot.GetItemSlotType=function(_,slot)return slot==0 and s.env.ITEM_SLOT_TYPE_MAIN or -1 end
    s.bot.GetItemInSlot=function()return{IsFullyCastable=function()return false end,
        GetCurrentCharges=function()return 0 end}end
    assert(s.rune.GetDesire()>0)
    s.rune.OnStart();s.rune.Think();assert(s.actions[1][1]=='move')
end)
test('no inferred Water from clock or missing API, stale sight or unknown type',function()
    local s=setup();s.env.RUNE_WATER=nil;s.env.GetRuneType=nil;s:step(183.433,1512)
    s=setup();s.fog=true;s.kind=s.env.RUNE_WATER;s:step(183.433,1512)
    s=setup();s.kind=nil;s:step(183.433,1512)
    s=setup();s.statuses[1]=0;s:step(237,1512)
end)
test('other river runes and a real bounty remain actionable',function()
    for kind=1,7 do
        local s=setup();s.kind=kind;s:step(183.433,1512)
        assert(s.actions[1][1]=='move')
    end
    local s=setup();s.kind=s.env.RUNE_WATER
    s.locations[3]=s.env.Vector(-40,0,0);s.statuses[3]=1
    s:step(183.433,1512);assert(s.actions[1][2]==s.locations[3])
end)
assert(#errors==0,table.concat(errors,'\n'))
print(string.format('R358 rune pickup: %d passed, 0 failed',passed))
