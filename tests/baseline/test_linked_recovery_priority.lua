local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,run)local ok,err=pcall(run);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local function up(fn,key)
    for i=1,80 do local k,v=debug.getupvalue(fn,i);if not k then break end;if k==key then return v end end
    error('missing actual upvalue '..key)
end
local function setup()
    local s=fixture('skeleton_king');s.clock=388.067;s.mode=2;s.apiDamageAge=4;s.commands={}
    s.env.BOT_MODE_LANING=1;s.env.BOT_MODE_RETREAT=2;s.env.BOT_MODE_ATTACK=3;s.env.BOT_MODE_RUNE=99
    s.env.BOT_MODE_DESIRE_MODERATE=.5;s.env.BOT_MODE_DESIRE_HIGH=.75
    s.env.ACTIVITY_ATTACK=1503;s.env.ACTIVITY_ATTACK2=1504
    s.bot.hp,s.bot.maxhp,s.bot.level=167,1010,4
    s.bot.GetActiveMode=function()return s.mode end;s.bot.GetActiveModeDesire=function()return .8 end
    s.bot.GetAnimActivity=function()return s.attack and 1503 or 0 end
    s.bot.NumQueuedActions=function()return 0 end
    s.bot.DistanceFromFountain=function()return 6500 end
    s.bot.WasRecentlyDamagedByAnyHero=function(_,window)return s.apiDamageAge<=window end
    s.bot.GetNearbyHeroes=function(_,range,enemy,mode)
        if not enemy and mode==s.env.BOT_MODE_ATTACK then return {} end
        local out={};for _,u in ipairs(enemy and s.nearby or s.allies)do if math.abs(u.x-s.bot.x)<=range then out[#out+1]=u end end;return out
    end
    s.bot.Action_UseAbilityOnEntity=function(_,item,target)s.commands[#s.commands+1]={kind='entity',item=item:GetName(),target=target}end
    s.bot.Action_UseAbilityOnLocation=function(_,item,target)s.commands[#s.commands+1]={kind='location',item=item:GetName(),target=target}end
    s.bot.Action_MoveToLocation=function()error('recovery added a movement writer')end
    s.j.GetMP=function()return s.mp or 1 end;s.j.GetAllyCount=function()return 1 end
    s.j.GetTeamFountain=function()return {x=-7200,y=-6700}end
    s.j.GetAttackProjectileDamageByRange=function()return 0 end
    s:loadGeneric();s.x=up(up(s.env.BuybackUsageThink,'ItemUsageComplement'),'X')
    s.x.CanJuke=function()return true end;s.x.GetNumHeroWithinRange=function()return #s.nearby end
    s.x.IsFarmingAlways=function()return false end;s.j.Role.ShouldTpToFarm=function()return false end
    s.j.Role.ShouldTpToDefend=function()return false end
    s.j.GetTeamFightLocation=function()return nil end
    s.flask=s.ability('item_flask');s.flask.castable=true;s.flask.special={health_regen=30,buff_duration=13,AbilityCastRange=250}
    s.scroll=s.ability('item_tpscroll');s.scroll.GetChannelTime=function()return 3 end;s.scroll.GetCastPoint=function()return 0 end
    s.items.item_flask=s.flask
    function s:observe(hp,time,maxhp)
        self.bot.hp=hp;self.clock=time;self.bot.maxhp=maxhp or self.bot.maxhp
        return self.j.GetVisibleThreatBudget(self.bot,3)
    end
    function s:linkedLoss()
        self.bot.modifiers={modifier_warlock_fatal_bonds=true,modifier_warlock_shadow_word=true}
        self:observe(184,387.5);self.bot.modifiers.modifier_warlock_shadow_word=nil;self:observe(167,388.067)
    end
    function s:selectFlask()return self.x.ConsiderItemDesire.item_flask(self.flask)end
    function s:selectTP()return self.x.ConsiderItemDesire.item_tpscroll(self.scroll)end
    function s:submitFlask()return self.x.SetUseItem(self.flask,self.bot,'unit','自己吃')end
    function s:submitTP(motive)return self.x.SetUseItem(self.scroll,self.j.GetTeamFountain(),'ground',motive or '撤退:1')end
    return s
end
test('R347 observed184to167HP while linked rejects Salve even when recentHero3s is false',function()
    local s=setup();s:linkedLoss();assert(not s.bot:WasRecentlyDamagedByAnyHero(3.2))
    assert(not s.j.CanSustainRecovery(s.bot,s.flask));assert(s:selectFlask()==0)
end)
test('linked loss between candidate and dispatch rejects the actual Salve action',function()
    local s=setup();assert(s:selectFlask()>0);s:linkedLoss();assert(s:submitFlask()==false and #s.commands==0)
end)
test('a quiet conditional link can still use Salve',function()
    local s=setup();s.bot.modifiers={modifier_warlock_fatal_bonds=true};s:observe(167,388.067);s:observe(168,389)
    assert(s:selectFlask()>0);s:submitFlask();assert(#s.commands==1 and s.commands[1].item=='item_flask')
end)
test('observed linked loss does not become fabricated global lethal DOT',function()
    local s=setup();s:linkedLoss();local r=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(r.damage==0 and not r.lethal and not r.unsafe and r.dotDamage==0 and not r.unknownDot)
end)
test('plain health loss without a link preserves ordinary recovery',function()
    local s=setup();s:observe(184,387.5);s:observe(167,388.067);assert(s:selectFlask()>0)
end)
test('unchanged polling does not renew linked risk forever',function()
    local s=setup();s:linkedLoss()
    for _,t in ipairs({388.5,389,389.5,390,390.5,391,391.3})do s:observe(167,t)end
    assert(s:selectFlask()>0)
end)
test('ending the link clears its recovery uncertainty',function()
    local s=setup();s:linkedLoss();s.bot.modifiers={};s:observe(166,388.1);assert(s:selectFlask()>0)
end)
test('a maximumHP change is not assumed to be linked damage',function()
    local s=setup();s.bot.modifiers={modifier_warlock_fatal_bonds=true};s:observe(200,387,1200);s:observe(167,388,1010)
    assert(s:selectFlask()>0)
end)
test('a stat change cannot erase already observed linked loss',function()
    local s=setup();s:linkedLoss();s:observe(180,388.1,1100);assert(s:selectFlask()==0)
end)
test('a new isolated sample after a long observation gap does not inherit stale loss',function()
    local s=setup();s:linkedLoss();s:observe(150,400);assert(s:selectFlask()>0)
end)
test('linked loss does not read a caster hidden by fog',function()
    local s=setup();local e=s.unit(100);e.visible=false
    for _,k in ipairs({'GetMana','GetLocation','GetAbilityInSlot','GetSpellAmp'})do e[k]=function()error('fog read')end end
    s.nearby={e};s:linkedLoss();assert(not s.j.CanSustainRecovery(s.bot,s.flask))
end)
test('unusable held Salve yields to original retreat1TP',function()
    local s=setup();s:linkedLoss();local d,loc,kind,motive=s:selectTP();assert(d>0 and motive=='撤退:1');s:submitTP(motive);assert(#s.commands==1 and s.commands[1].item=='item_tpscroll')
end)
test('a genuinely usable Salve keeps priority over a recovery TP',function()
    local s=setup();assert(s:selectFlask()>0);assert(s:selectTP()==0)
end)
test('the legitimate28percent lowHP lane window is not forced home',function()
    local s=setup();s.bot.hp=222;s.bot.maxhp=780;s.apiDamageAge=100;s.bot.modifiers={modifier_warlock_fatal_bonds=true}
    s:observe(223,387);s:observe(222,388);assert(s:selectTP()==0)
end)
test('a current Salve cooldown is not usable recovery that vetoes TP',function()
    local s=setup();s.flask.castable=false;local d,_,_,m=s:selectTP();assert(d>0 and m=='撤退:1')
end)
test('a just delivered usable Salve is rechecked before recovery TP dispatch',function()
    local s=setup();s.items.item_flask=nil;local d,_,_,m=s:selectTP();assert(d>0);s.items.item_flask=s.flask
    assert(s:submitTP(m)==false and #s.commands==0)
end)
test('usable Salve does not veto urgent tower-defense TP motives',function()
    local s=setup();s:submitTP('立即TP守家');assert(#s.commands==1 and s.commands[1].item=='item_tpscroll')
end)
test('an active Tango keeps its existing no-recoveryTP protection',function()
    local s=setup();s:linkedLoss();s.bot.modifiers.modifier_tango_heal=true;assert(s:selectTP()==0)
end)
test('unusable Salve also releases original retreat2TP with nearby nonthreatening foe',function()
    local s=setup();s.bot.hp=350;local e=s.unit(800);e.damage=0;e.mana=0;e.abilities={};s.nearby={e}
    local d,_,_,m=s:selectTP();assert(d>0 and m=='撤退:2')
end)
test('unusable Salve also releases original retreat3TP',function()
    local s=setup();s.bot.level=9;s.bot.hp=260;s.apiDamageAge=100;s:linkedLoss();s.bot.hp=260
    local d,_,_,m=s:selectTP();assert(d>0 and m=='撤退:3')
end)
test('mode-independent recoveryTP also uses actual Salve availability',function()
    local s=setup();s.mode=1;s.bot.level=6;s:linkedLoss()
    local d,_,_,m=s:selectTP();assert(d>0 and m=='回复状态')
end)
test('an unsafe TP is still rejected even when Salve is unusable',function()
    local s=setup();s:linkedLoss();s.bot.modifiers.modifier_sniper_shrapnel_slow=true;assert(s:selectTP()==0)
end)
test('death clears observations before a separate linked life',function()
    local s=setup();s:linkedLoss();s.bot.IsAlive=function()return false end;s.j.GetVisibleThreatBudget(s.bot,3)
    s.bot.IsAlive=function()return true end;s:observe(160,389);assert(s:selectFlask()>0)
end)
test('clock reversal does not carry a loss from the previous timeline',function()
    local s=setup();s:linkedLoss();s:observe(160,100);assert(s:selectFlask()>0)
end)
test('a calm link does not remove ordinary nonbreaking lane-chip recovery',function()
    local s=setup();s.bot.modifiers={modifier_warlock_fatal_bonds=true};s:observe(167,387);s:observe(168,388)
    local creep=s.unit(100);creep.hero=false;creep.name='npc_dota_creep_badguys_ranged';creep.damage=10;creep.range=500;creep.target=s.bot
    creep.GetPlayerID=function()return -1 end;s.bot.GetNearbyCreeps=function()return {creep}end
    assert(s:selectFlask()>0)
end)
test('a removed link followed by a new calm link does not inherit its old loss',function()
    local s=setup();s:linkedLoss();s.bot.modifiers={};s:observe(167,388.1)
    s.bot.modifiers={modifier_warlock_fatal_bonds=true};s:observe(167,388.2);assert(s:selectFlask()>0)
end)
test('a destroyed inventory handle cannot block TP or be queried for readiness',function()
    local s=setup();s.flask.IsNull=function()return true end
    s.flask.IsFullyCastable=function()error('readiness queried on destroyed item')end
    local d,_,_,m=s:selectTP();assert(d>0 and m=='撤退:1')
end)
for _,err in ipairs(errors)do print('FAIL '..err)end
print(string.format('Linked recovery priority: %d passed, %d failed',passed,#errors));assert(#errors==0)
