local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,why=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why)end end
local function setup()
    local s=fixture('skeleton_king');s.clock=120;s.logs={};s.bot.xingyiControlInputTrace=true
    s.env.print=function(line)s.logs[#s.logs+1]=line end
    local enemy=s.unit(175);enemy.name='npc_dota_hero_dragon_knight';enemy.mana=315
    enemy.FindItemSlot=function()return -1 end
    local tail=s.ability('dragon_knight_dragon_tail');tail.level=1;tail.trained=true;enemy.abilities={[0]=tail}
    s.enemy,s.tail,s.nearby=enemy,tail,{enemy}
    s.bot.IsStunned=function()return s.engineStunned==true end
    s.bot.NumQueuedActions=function()return s.queued or 0 end
    function s:trace(stage,context)self.j.TraceControlInputs(self.bot,stage or'buyback-before-skills',context)end
    return s
end
local function contains(s,needle)for _,l in ipairs(s.logs)do if l:find(needle,1,true)then return true end end return false end
test('disabled tracing reads no engine or clock input',function()
    local s=setup();s.bot.xingyiControlInputTrace=false
    s.env.DotaTime=function()error('disabled clock')end;s.env.GetUnitList=function()error('disabled units')end
    s.bot.IsStunned=function()error('disabled stun')end;s:trace();assert(#s.logs==0 and #s.actions==0)
end)
test('probe distinguishes aggregate stun from the generic modifier',function()
    local s=setup();s.engineStunned=true;s:trace('observer',{state={sources={}},elapsed=.1,fresh=true,justStunned=false,stunned=false,enemies=s.nearby,projectiles={}})
    assert(contains(s,'engineStunned=true')and contains(s,'modifierStunnedUsed=false')and contains(s,'justStunned=false'))
end)
test('successful false and nil API values are not reported as errors',function()
    local s=setup();s:trace()
    assert(contains(s,'engineStunned=false')and contains(s,'modifierStunnedProbe=false'))
    assert(contains(s,'activeProbe=none')and contains(s,'phaseProbe=false')and contains(s,'targetProbe=none'))
end)
test('a quiet visible source cannot be mislabeled as no source',function()
    local s=setup();s:trace();local n=#s.logs;s.clock=120.1;s:trace()
    assert(#s.logs==n and not contains(s,'source=none'))
end)
test('a same-time stun edge preserves the actual zero-delta model flags',function()
    local s=setup();s:trace('observer',{state={sampledAt=119.9,stunned=false,sources={}},elapsed=.1,fresh=true,justStunned=false,stunned=false,enemies=s.nearby,projectiles={}})
    s.engineStunned=true;s.bot.modifiers={modifier_stunned=true}
    s:trace('observer',{state={sampledAt=120,stunned=false,sources={}},elapsed=0,fresh=false,justStunned=false,stunned=true,enemies=s.nearby,projectiles={}})
    assert(contains(s,'modelDt=0.000')and contains(s,'fresh=false')and contains(s,'modifierStunnedUsed=true'))
end)
test('callable userdata mana is probed without changing strategy method guards',function()
    local s=setup();local method=newproxy(true);getmetatable(method).__call=function()return 245 end
    s.enemy.GetMana=method;s:trace();assert(contains(s,'manaMethodType=userdata')and contains(s,'manaProbe=245.000'))
end)
test('hidden sources cannot reveal health mana position or skills',function()
    local s=setup();s.enemy.visible=false
    for _,name in ipairs({'GetUnitName','GetHealth','GetMana','GetLocation','GetAbilityInSlot'})do s.enemy[name]=function()error('fog read')end end
    s:trace();assert(#s.logs==1 and contains(s,'source=none')and #s.actions==0)
end)
test('probe API failures cannot escape into bot behavior',function()
    local s=setup();s.enemy.GetMana=function()error('API probe failure')end
    s:trace();assert(contains(s,'manaProbe=error')and #s.actions==0)
end)
test('the observer state and cooldown receipts remain untouched',function()
    local s=setup();local receipt={at=125,level=1};local h={mana=315,sampledAt=119.9,untilReady={dragon_knight_dragon_tail=receipt},flying={}}
    local model={sampledAt=119.9,stunned=false,sources={[s.enemy]=h}};s.bot.publicInterruptCasts=model
    s:trace('observer',{state=model,elapsed=.1,fresh=true,justStunned=false,stunned=false,enemies=s.nearby,projectiles={}})
    assert(model.sampledAt==119.9 and model.stunned==false and h.mana==315 and h.untilReady.dragon_knight_dragon_tail==receipt)
end)
test('a callback gap is recorded separately from the model sampling interval',function()
    local s=setup();s:trace();s.clock=121.7;s:trace()
    assert(contains(s,'callbackGap=1.700'))
    s:trace('observer',{state={sampledAt=121.6,sources={}},elapsed=.1,fresh=true,justStunned=false,stunned=false,enemies=s.nearby,projectiles={}})
    assert(contains(s,'modelDt=0.100'))
end)
test('mana changes and control phases are emitted between heartbeats',function()
    local s=setup();s:trace();local n=#s.logs;s.clock=120.1;s.enemy.mana=245;s.enemy.activeAbility=s.tail;s.tail.phase=true
    s:trace();assert(#s.logs>n and contains(s,'manaProbe=245.000')and contains(s,'phaseProbe=true'))
end)
test('the trace is bounded and cannot grow indefinitely under changing input',function()
    local s=setup()
    for i=1,2600 do s.clock=120+i*.06;s.enemy.mana=i%2==0 and 245 or 315;s:trace()end
    assert(#s.logs==2400 and #s.actions==0)
end)
test('clock rollback resets only diagnostic state',function()
    local s=setup();s:trace();local old=s.bot.publicControlInputTrace;s.clock=100;s:trace()
    assert(s.bot.publicControlInputTrace~=old and #s.actions==0)
end)
test('a queued spell is not inspected or modified as an action',function()
    local s=setup();s.queued=2;s:trace();assert(contains(s,'queued=2.000')and #s.actions==0)
end)
local function up(fn,key,value)
    for i=1,80 do local k=debug.getupvalue(fn,i);if not k then break end
        if k==key then debug.setupvalue(fn,i,value);return end end
    error('missing upvalue '..key)
end
test('generic pre-gate tracing runs during stun without changing the existing action order',function()
    local s=setup();s.engineStunned=true;local order={}
    s.module.SkillsComplement=function()order[#order+1]='skills' end;s:loadGeneric()
    up(s.env.BuybackUsageThink,'ItemUsageComplement',function()order[#order+1]='items'end)
    up(s.env.BuybackUsageThink,'BuybackUsageComplement',function()order[#order+1]='buyback'end)
    up(s.env.BuybackUsageThink,'UseGlyph',function()order[#order+1]='glyph'end)
    s.env.BuybackUsageThink();assert(table.concat(order,',')=='skills,items,buyback,glyph')
    assert(contains(s,'stage=buyback-before-skills')and contains(s,'engineStunned=true')and #s.actions==0)
end)
test('normal control observation decisions are identical with diagnostics enabled',function()
    local values={}
    for _,enabled in ipairs({false,true})do
        local s=setup();s.bot.xingyiControlInputTrace=enabled;s.clock=93.4;s.j.GetVisibleThreatBudget(s.bot,3)
        s.clock=93.467;s.enemy.mana=245;s.bot.modifiers={modifier_stunned=true}
        s.bot.WasRecentlyDamagedByHero=function()return true end;s.j.GetVisibleThreatBudget(s.bot,3)
        local h=s.bot.publicInterruptCasts.sources[s.j.GetObservedSourceKey(s.bot,s.enemy)];local receipt=h.untilReady.dragon_knight_dragon_tail
        values[#values+1]=receipt and receipt.at or 0
    end
    assert(values[1]>0 and values[1]==values[2])
end)
for _,why in ipairs(errors)do io.stderr:write(why,'\n')end
print('Control input diagnostics: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'control-input diagnostics regression')
