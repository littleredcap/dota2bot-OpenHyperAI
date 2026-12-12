-- R370 9137336315. Death delay at 550.100, Tango 419 ordered at
-- 552.633 (18/1070 HP, 480.1 away), used at 553.567, removed with
-- death at 554.367. Replay geometry is simplified to one visible tree.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err) end
end
local function up(fn,name,replace)
    for i=1,100 do
        local k,v=debug.getupvalue(fn,i)
        if k==name then if replace then debug.setupvalue(fn,i,replace) end;return v end
        if not k then break end
    end
    error('missing actual upvalue '..name)
end
local function delayed(unit)
    unit.modifiers={modifier_skeleton_king_reincarnation_scepter_active=true}
end
local function setup(hero)
    local s=fixture(hero or 'skeleton_king')
    local b,e=s.bot,s.env
    s.clock,s.tree,s.slots=552.633,480.1,{}
    b.hp,b.maxhp,b.level,b.recent=18,1070,7,true
    b.GetPlayerID=function()return 2 end
    b.GetAssignedLane=function()return 3 end
    b.GetTarget=function()return nil end
    b.GetActiveMode=function()return 16 end
    b.GetCurrentActionType=function()return 2 end
    b.GetAnimActivity=function()return 1502 end
    b.NumQueuedActions=function()return s.queued or 0 end
    b.IsMuted=function()return false end
    b.IsHexed=b.IsMuted;b.IsStunned=b.IsMuted
    b.GetItemInSlot=function(_,slot)return s.slots[slot]end
    b.GetNearbyTrees=function(_,radius)return s.tree and s.tree<=radius and {419} or {}end
    e.GetTreeLocation=function(id)assert(id==419);return {x=s.tree,y=0}end
    e.IsLocationVisible=function()return true end
    e.IsLocationPassable=function()return true end
    e.LANE_TOP,e.LANE_BOT,e.BOT_MODE_LANING,e.BOT_MODE_TEAM_ROAM=1,3,1,16
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT,e.BOT_ACTION_TYPE_MOVE_TO=2,4,2
    e.ACTIVITY_ATTACK,e.ACTIVITY_ATTACK2=1503,1504
    s.j.Role.fLastGiveTangoTime=-90
    s.j.Item.GetItemCount=function()return 1 end
    s.j.Chat.GetNormName=function(u)return u:GetUnitName()end
    function s:item(name,charges,slot)
        local a=self.ability(name)
        a.castable=true
        a.GetCurrentCharges=function()return charges or 1 end
        a.IsNull=function()return false end
        a.special={AbilityCastRange=165,hp_restore=85,health_regen=30,buff_duration=13}
        self.slots[slot or 0]=a
        self.items[name]=a
        return a
    end
    function s:ally(pid,hp)
        local a=self.unit(120)
        a.name,a.team,a.hp,a.maxhp='npc_dota_hero_shadow_shaman',2,hp or 350,800
        a.GetPlayerID=function()return pid or 3 end
        a.GetAssignedLane=function()return 3 end
        a.GetItemInSlot=function(_,slot)return a.inventory and a.inventory[slot]end
        self.allies[#self.allies+1]=a
        return a
    end
    local function record(kind)
        return function(_,item,t)s.actions[#s.actions+1]={kind,item:GetName(),t}end
    end
    b.Action_UseAbilityOnTree=record('tree')
    b.Action_UseAbilityOnEntity=record('unit')
    b.Action_UseAbility=record('none')
    b.ActionImmediate_SwapItems=function(_,main,pack)s.actions[#s.actions+1]={'swap',main,pack}end
    s.module.SkillsComplement=function()end
    s:loadGeneric()
    up(e.BuybackUsageThink,'BuybackUsageComplement',function()end)
    up(e.BuybackUsageThink,'UseGlyph',function()end)
    s.x=up(up(e.BuybackUsageThink,'ItemUsageComplement'),'X')
    s.x.SetStashItemTimeUpdate=function()end
    s.x.IsItemInStash=function()return false end
    function s:plan(item)return self.x.ConsiderItemDesire[item:GetName()](item)end
    function s:tick()self.env.BuybackUsageThink()end
    function s:one(kind,item,target)
        local a=self.actions[1]
        assert(#self.actions==1 and a[1]==kind and a[2]==item and (not target or target==a[3]),'unexpected item action')
    end
    return s
end

test('R370 forced death does not spend a Tango or walk to tree 419',function()
    local s=setup();s:item('item_tango');delayed(s.bot)
    s:tick();assert(#s.actions==0 and not s.cleared)
end)
test('same low HP, lane and tree remain eligible without forced death',function()
    local s=setup();s:item('item_tango');s:tick();s:one('tree','item_tango',419)
end)
for _,name in ipairs({'item_tango','item_tango_single','item_faerie_fire','item_essence_ring'})do
    test(name..' refuses an active finite-life recipient even in range',function()
        local s=setup('shadow_shaman');local item=s:item(name);s.tree=65;delayed(s.bot)
        assert(s:plan(item)==0);s:tick();assert(#s.actions==0)
    end)
    test(name..' rechecks the active state at the actual writer',function()
        local s=setup();local item=s:item(name)
        local d,t,k,m=s:plan(item);assert(d>0 and t and k)
        delayed(s.bot)
        assert(s.x.SetUseItem(item,t,k,m)==false and #s.actions==0)
    end)
    test(name..' can be used again after the active state ends',function()
        local s=setup();local item=s:item(name);delayed(s.bot)
        assert(s:plan(item)==0)
        s.bot.modifiers={modifier_skeleton_king_reincarnation_scepter=true}
        local d,t,k,m=s:plan(item);assert(d>0 and t and k)
        assert(s.x.SetUseItem(item,t,k,m)~=false);s:one(k,name)
    end)
end
test('an expiring shared charge cannot bypass a denied ordinary heal',function()
    local s=setup();local item=s:item('item_tango_single');s.bot.hp=980;delayed(s.bot)
    assert(s:plan(item)==0)
    s.bot.modifiers={};assert(s:plan(item)>0)
end)
test('no inventory promotion for an unusable shared charge',function()
    local s=setup();s:item('item_tango_single',1,6);delayed(s.bot);s:tick()
    assert(#s.actions==0 and not s.bot.publicSharedTangoSwap)
    s.bot.modifiers={};s:tick();s:one('swap',0,6)
end)
test('skip the most injured finite recipient and save the next ally',function()
    local s=setup();s:item('item_tango',2);delayed(s:ally(3,15));local nextAlly=s:ally(4)
    s:tick();s:one('unit','item_tango',nextAlly)
end)
test('failed gift leaves the normal donor able to heal',function()
    local s=setup();s:item('item_tango',2);delayed(s:ally());s:tick()
    s:one('tree','item_tango',419);assert(s.j.Role.fLastGiveTangoTime==-90)
end)
test('late transition forbids a stale gift without starting the share cooldown',function()
    local s=setup();local a=s:ally();local item=s:item('item_tango',2)
    local d,t,k,m=s:plan(item);assert(d>0 and t==a and k=='unit')
    delayed(a);assert(s.x.SetUseItem(item,t,k,m)==false)
    assert(#s.actions==0 and s.j.Role.fLastGiveTangoTime==-90)
end)
test('a visible normal recipient still benefits from a legal gift by a delayed donor',function()
    local s=setup();local a=s:ally();delayed(s.bot);s:item('item_tango',2)
    s:tick();s:one('unit','item_tango',a);assert(s.j.Role.fLastGiveTangoTime==s.clock)
end)
test('finite donors acquire no new last-charge privilege',function()
    local s=setup();delayed(s.bot);s:ally();local item=s:item('item_tango',1)
    assert(s.x.SetUseItem(item,s.allies[2],'unit')==false)
end)
test('delayed backpack gifts still yield to the existing donor priority',function()
    local s=setup();local a=s:ally();delayed(s.bot);local item=s:item('item_tango',2)
    a.inventory={};for slot=0,5 do a.inventory[slot]=s.ability('item_branches')end
    assert(s.x.SetUseItem(item,a,'unit')==false and #s.actions==0)
end)
test('finite donors cannot bypass the existing withdrawal owner',function()
    local s=setup();local a=s:ally();delayed(s.bot);local item=s:item('item_tango',2)
    s.bot.publicLaneRetreat={started=s.clock-.3,deadline=s.clock+1}
    assert(s.x.SetUseItem(item,a,'unit')==false and #s.actions==0)
end)
test('a lost recipient is rejected before reading its state',function()
    local s=setup();local a=s:ally();a.visible=false
    a.HasModifier=function()error('read invisible ally state')end
    local item=s:item('item_tango',2);assert(s.x.SetUseItem(item,a,'unit')==false)
end)
test('healing salve still excludes self but can rescue a living recipient',function()
    local s=setup();local item=s:item('item_flask');local a=s:ally();s.bot.recent=false;delayed(s.bot)
    local d,t,k,m=s:plan(item);assert(d>0 and t==a and k=='unit')
    assert(s.x.SetUseItem(item,t,k,m)~=false);s:one('unit','item_flask',a)
end)
test('healing salve still rejects an ally entering the delay after selection',function()
    local s=setup();local item=s:item('item_flask');local a=s:ally()
    local d,t,k,m=s:plan(item);assert(d>0 and t==a and k=='unit')
    delayed(a);assert(s.x.SetUseItem(item,t,k,m)==false and #s.actions==0)
end)
test('a rejected self heal does not starve a ready combat item in the same pass',function()
    local s=setup();delayed(s.bot);s:item('item_tango',2,5);s:item('item_magic_stick',2,4)
    s.nearby={s.unit(750)};s:tick();s:one('none','item_magic_stick')
end)
test('other death prevention effects do not imply forced death',function()
    for _,mod in ipairs({'modifier_dazzle_shallow_grave','modifier_oracle_false_promise_timer'})do
        local s=setup();s:item('item_tango');s.bot.modifiers={[mod]=true}
        s:tick();s:one('tree','item_tango',419)
    end
end)

for _,msg in ipairs(errors)do print(msg)end
print(string.format('Spectral recovery: %d passed, %d failed',passed,#errors))
if #errors>0 then os.exit(1) end
