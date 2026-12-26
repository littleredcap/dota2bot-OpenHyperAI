-- R371 3:01.733. Tail was queued toward WK at 453, changed direction
-- and never landed. Reproduce an over-inclusive first list explicitly.
-- Its exact cause is not visible in the match. In the 1:27.900 control
-- sample a 280-distance order did connect at 88.500.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local tail='dragon_knight_dragon_tail'
local function no()return false end
local function forbidden()error('private or hidden input')end
local function scene()
    local s=fixture('dragon_knight')
    local e,j,b=s.env,s.j,s.bot
    e.BOT_MODE_LANING,e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT=1,2,4
    e.BOT_MODE_TEAM_ROAM,e.BOT_MODE_EVASIVE_MANEUVERS=16,17
    e.BOT_MODE_DESIRE_HIGH,e.LANE_TOP,e.LANE_MID,e.LANE_BOT=.75,1,2,3
    e.IsHeroAlive=function()return true end
    e.GetHeroLevel=function()return 2 end
    local requireStub=e.require
    e.require=function()return {}end
    local real=setfenv(assert(loadfile(e.GetScriptDirectory()..'/FunLib/jmz_func.lua')),e)()
    e.require=requireStub
    real.Buff.enemy_is_immune={};real.Buff.enemy_is_undead={}
    j.CanNotUseAbility,j.SetQueuePtToINT=s.actualCanNotUseAbility,s.actualSetQueuePtToINT
    for _,name in ipairs({'CanCastOnNonMagicImmune','CanCastOnTargetAdvanced','IsDisabled','IsSuspiciousIllusion',
        'IsValidHero','IsValid','IsGoingOnSomeone','IsRetreating','GetProperTarget','CanKillTarget','IsInRange'}) do
        j[name]=real[name]
    end
    s.clock=181.733
    b.mode,b.hp,b.maxhp,b.level,b.mana,b.range,b.recent=4,285,860,2,339,150,true
    function b:GetActiveMode() return self.mode end
    function b:GetActiveModeDesire() return .95 end
    function b:GetAssignedLane() return e.LANE_TOP end
    function b:GetTarget() return self.intent end
    function b:NumQueuedActions() return self.queued or 0 end
    s.wk,s.ss=s.unit(453),s.unit(745)
    s.wk.name,s.ss.name='npc_dota_hero_skeleton_king','npc_dota_hero_shadow_shaman'
    s.wk.hp,s.ss.hp,s.wk.damage,s.ss.damage=530,491,70,50
    s.wk.IsIllusion,s.ss.IsIllusion=forbidden,forbidden
    s.nearby={s.wk,s.ss}
    for _,u in ipairs({b,s.wk,s.ss}) do
        u.IsHexed,u.IsNightmared,u.IsMuted,u.IsBuilding=no,no,no,no
        function u:IsStunned()return self.stunned==true end
        function u:IsChanneling()return self.channel==true end
        function u:GetEstimatedDamageToTarget()return self.damage end
    end
    s.w=s:activate(tail)
    -- The first entry deliberately survives the radius query even if
    -- farther away. Exact current distance remains available separately.
    function b:GetNearbyHeroes(radius,enemy)
        if not enemy then return {} end
        if radius~=800 and radius~=1600 then s.query=radius end
        local result={}
        for _,u in ipairs(s.nearby) do
            if u==s.wk or u.x<=radius then result[#result+1]=u end
        end
        return result
    end
    function b:Action_MoveToLocation(point)s.actions[#s.actions+1]={'move',point}end
    s.trace={}
    e.print=function(line) s.trace[#s.trace+1]=line end
    return s
end
local passed,failed=0,{}
local function test(name,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else failed[#failed+1]=name..' '..tostring(err) end
end
local function moveThenContact(s,target)
    local range=s.w:GetCastRange()
    s.module.SkillsComplement()
    local a=s.actions[1]
    assert(#s.actions==1 and a[1]=='move' and not s.cleared,'unbounded cast instead of step')
    local point=a[2]
    local d=s.env.GetUnitToLocationDistance(s.bot,point)
    assert(d<=240.001 and d>0 and math.abs(s.env.GetUnitToLocationDistance(target,point)-range)<.001)
    s.clock=s.clock+.15;s.module.SkillsComplement()
    assert(#s.actions==1,'repeated step')
    s.bot.x,s.bot.y=target.x-range+1,target.y
    s.clock=s.clock+.45
    s.module.SkillsComplement()
    assert(#s.actions==2 and s.actions[2][1]=='entity' and s.actions[2][3]==target,'lost in-range followup')
end
local function run(s,expected)
    s.module.SkillsComplement()
    if expected then
        local a=s.actions[1]
        assert(#s.actions==1 and a[1]=='entity' and a[2]==tail and a[3]==expected,'wrong Tail order')
    else
        assert(#s.actions==0 and not s.cleared,'replaced an existing order')
    end
end
test('R371 long retreat order',function()
    local s=scene()
    assert(s.w:GetCastRange()==150 and s.w:GetManaCost()==70 and s.wk.x==453)
    run(s)
    assert(s.query==390 and #s.trace==0)
end)
test('R371 short retreat order',function()
    local s=scene()
    s.clock,s.wk.x,s.bot.hp,s.bot.maxhp,s.bot.mana=87.9,280,188,700,303
    run(s)
    assert(s.query==390)
    s.wk.x=140;s.clock=88.5;run(s,s.wk)
end)
for _,case in ipairs({
    {'near',150,true},
    {'exact limit',390,true},
    {'one unit beyond',391,false},
    {'projected enemy already moved out',453,false},
}) do
    for _,mode in ipairs({'retreat','fight','attack'}) do
        test(mode..' '..case[1],function()
            local s=scene()
            s.wk.x=case[2]
            if mode~='retreat' then s.bot.mode=2 end
            if mode=='fight' then s.fight=true end
            if mode=='attack' then s.bot.intent=s.wk end
            if mode~='retreat' and case[2]==390 then moveThenContact(s,s.wk)
            else run(s,case[3] and case[2]<=150 and s.wk) end
        end)
    end
end
test('evasion in combat',function()
    local s=scene()
    s.bot.mode=17
    run(s)
end)
for _,mode in ipairs({'retreat','fight'}) do
    test(mode..' stale first does not hide a second valid pursuer',function()
        local s=scene()
        if mode=='fight' then s.fight,s.bot.mode=true,2 end
        s.ss.x=135
        run(s,s.ss)
    end)
end
test('wider interrupt retains priority over a closer pursuer',function()
    local s=scene()
    s.wk.x,s.ss.x,s.ss.channel=135,453,true
    run(s,s.ss)
end)
test('interrupt by the first entry',function()
    local s=scene()
    s.wk.channel=true
    run(s,s.wk)
end)
test('immediate finish',function()
    local s=scene()
    s.wk.x,s.wk.hp=134,32
    function s.w:GetAbilityDamage() return 60 end
    run(s,s.wk)
end)
test('ranged form uses the existing ordinary window',function()
    local s=scene()
    s.bot.range=500
    run(s)
    s.wk.x=400;run(s,s.wk)
    assert(s.query==640)
end)
test('a larger observed cast range is respected',function()
    local s=scene()
    s.w.special={AbilityCastRange=240}
    run(s)
    assert(s.query==480)
    s.wk.x=240;run(s,s.wk)
end)
test('ranged form also rechecks its outer edge',function()
    local s=scene()
    s.bot.range,s.wk.x=500,641
    run(s)
end)
for _,case in ipairs({
    {'unseen',function(s)
        s.wk.visible=false;s.wk.GetLocation,s.wk.GetHealth,s.wk.GetMana=forbidden,forbidden,forbidden
    end},
    {'disabled',function(s) s.wk.x,s.wk.stunned=142,true end},
    {'already queued',function(s) s.wk.x,s.bot.queued=137,1 end},
    {'casting',function(s) s.wk.x,s.bot.casting=137,true end},
    {'channeling',function(s) s.wk.x,s.bot.channel=137,true end},
    {'not castable',function(s) s.wk.x,s.w.castable=137,false end},
}) do
    test(case[1],function() local s=scene();case[2](s);run(s) end)
end
test('repeated observations and later contact',function()
    local s=scene()
    s.bot.xingyiLaneSafetyTrace=true
    for i=1,3 do
        assert(s.module.ConsiderW()==0)
        s.clock=s.clock+1/30
    end
    assert(#s.trace==1 and s.trace[1]:find('entry=retreat event=blocked-range',1,true))
    assert(s.trace[1]:find('distance=453.0 castRange=150.0 ordinaryLimit=390.0',1,true))
    assert(#s.actions==0 and not s.cleared)
    s.wk.x=280
    run(s)
    assert(#s.trace==2 and s.trace[2]:find('blocked-withdrawal',1,true))
    s.wk.x=140
    run(s,s.wk)
    assert(#s.trace==3 and s.trace[3]:find('entry=retreat event=queued',1,true))
end)
for _,err in ipairs(failed) do print(err) end
print(string.format('Tail retreat: %d passed, %d failed',passed,#failed))
assert(#failed==0)
