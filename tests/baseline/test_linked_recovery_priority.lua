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
local bonds,tango='modifier_warlock_fatal_bonds','modifier_tango_heal'
local function covered(remaining)
    local s=setup()
    s.bot.GetHealthRegen=function()return 10 end
    s.bot.modifiers={[bonds]=true};s.bot.modifierDurations={[bonds]=6.8}
    s:observe(72,196.667);s.bot.modifierDurations[bonds]=6.734;s:observe(62,196.733)
    s.bot.modifiers[tango]=true;s.bot.modifierDurations={[bonds]=5.8,[tango]=16};s:observe(63,197.667)
    s.bot.modifierDurations={[bonds]=3.6,[tango]=13.8};s:observe(88,199.867)
    s.bot.modifierDurations={[bonds]=3.5,[tango]=remaining or 13.7};s:observe(89,199.967)
    return s
end
test('R418 quiet 3.234s is not a free Salve with Tango through Bonds expiry',function()
    local s=covered();local ok,r=s.j.CanSustainRecovery(s.bot,s.flask)
    assert(not ok and r.recoveryReason=='linked-tango-cover' and s:selectFlask()==0)
end)
test('R418 item dispatch rechecks covered link',function()
    local s=covered();assert(s:submitFlask()==false and #s.commands==0)
end)
test('R418 no invented risk, lane loss or ordinary retreat TP while waiting',function()
    local s=covered();local r=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(not r.linkedHealthLossAge and not r.unsafe and not r.lethal and r.damage==0 and s:selectTP()==0)
end)
test('R418 link removed after 2 point hit releases Salve even with active Tango',function()
    local s=covered();s.bot.modifierDurations[bonds]=0.8;s:observe(87,202.667);assert(s:selectFlask()==0)
    s.bot.modifiers[bonds]=nil;s:observe(95,203.467);assert(s:selectFlask()>0)
    s:submitFlask();assert(#s.commands==1 and s.commands[1].item=='item_flask')
end)
test('Tango expiry before link keeps the ordinary decision',function()
    local s=covered(3.4);assert(s:selectFlask()>0)
end)
test('Tango lasting exactly to expiry is sufficient',function()
    local s=covered(3.5);assert(s:selectFlask()==0)
end)
test('invalid timers do not manufacture coverage',function()
    for _,key in ipairs({bonds,tango})do for _,x in ipairs({0,-1,0/0,math.huge})do
        local s=covered();s.bot.modifierDurations[key]=x;assert(s:selectFlask()>0)
    end end
end)
test('a quiet refreshed link cannot inherit an earlier deadline',function()
    local s=covered();s.bot.modifierDurations[bonds]=11;assert(s:selectFlask()>0)
end)
test('stale coverage cannot survive an observation gap or rewound clock',function()
    for _,at in ipairs({203.2,196})do
        local s=covered();s.bot.modifierDurations[bonds]=.267;s:observe(95,at);assert(s:selectFlask()>0)
    end
end)
test('a quiet link with no witnessed loss and no net regen both allow ordinary healing',function()
    local s=covered();s.bot.publicLinkedRecoveryLoss=nil;assert(s:selectFlask()>0)
    s=covered();s.bot.GetHealthRegen=function()return 0 end;assert(s:selectFlask()>0)
end)
test('Tango protection does not override an urgent defense TP',function()
    local s=covered();s:submitTP('立即TP守家');assert(#s.commands==1 and s.commands[1].item=='item_tpscroll')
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

-- Replay geometry, with measured budgets injected at the shared safety
-- boundary. The actual TP selector, motive, item writer and lane predicates run.
local function laneCase(tower)
    local s=setup();s.items.item_flask=nil
    s.j.IsValidHero=s.actualIsValidHero
    s.env.LANE_TOP=1;s.env.LANE_BOT=3;s.lane=3;s.bot.GetAssignedLane=function()return s.lane end
    s.bot.WasRecentlyDamagedByTower=function()return false end
    s.bot.GetItemInSlot=function()return nil end
    s.risk={damage=tower and 0 or 164,heroDamage=tower and 0 or 164,unsafe=false,fieldPresent=false}
    s.j.GetTeleportDecision=function()return {canStart=true,risk=s.risk}end
    s.j.ShouldDisengageLane=function()return s.emergency,s.risk end
    s.clock=tower and 462.333 or 270.3;s.apiDamageAge=tower and 5 or .033
    s.bot.hp=tower and 331 or 569;s.bot.maxhp=tower and 1010 or 930
    s.bot.level=tower and 5 or 4
    s.nearby=tower and {s.unit(1534)} or {s.unit(723),s.unit(985)}
    s.nearby[1].GetPlayerID=function()return 6 end
    if s.nearby[2] then s.nearby[2].GetPlayerID=function()return 9 end end
    s.ally=s.unit(329);s.ally.team=2;s.ally.GetPlayerID=function()return 3 end
    s.allies=tower and {s.bot} or {s.bot,s.ally}
    s.creep=s.unit(535);s.creep.hero=false;s.creep.name='npc_dota_creep_badguys_melee'
    s.creep.GetPlayerID=function()return -1 end
    s.env.GetAmountAlongLane=function()return {distance=100}end
    s.bot.GetNearbyLaneCreeps=function()return tower and {} or {s.creep}end
    if tower then
        s.bot.modifiers={modifier_tower_aura_bonus=true}
        s.tower=s.unit(240);s.tower.team=2;s.tower.hero=false;s.tower.range=700
        s.bot.GetNearbyTowers=function(_,_,enemy)return enemy and {} or {s.tower}end
        s.env.COURIER_STATE_DELIVERING_ITEMS=3;s.delivery=3
        s.env.GetCourierState=function()return s.delivery end
        s.courier=s.unit(-2680);s.bot.theCourier=s.courier
        s.stock=s.ability('item_tango');s.stock.IsNull=function()return false end
        s.stock.GetCurrentCharges=function()return 3 end
        s.courier.GetItemInSlot=function(_,slot)if slot==1 then return s.stock end end
    end
    function s:escape()
        local d,_,_,m=self:selectTP();assert(d>0 and m=='撤退:2','lost real escape')
        self:submitTP(m);assert(#self.commands==1)
    end
    return s
end
test('R355 4m30 supported wave is retained with 405 of 930 HP after risk',function()
    local s=laneCase(false);assert(s:selectTP()==0);assert(#s.commands==0)
end)
test('R355 7m42 tower cover with real incoming healing keeps the scroll',function()
    local s=laneCase(true);assert(s:selectTP()==0);assert(#s.commands==0)
end)
test('a current alternative is rechecked by the sole TP writer',function()
    for _,tower in ipairs({true,false})do local s=laneCase(tower)
        assert(s:submitTP('撤退:2')==false and #s.commands==0)
    end
end)
test('a real escape still wins below the existing lane reserve',function()
    local s=laneCase(false);s.risk.damage=295;s:escape()
end)
test('unsafe field and ongoing linked loss are not ordinary support',function()
    local s=laneCase(false);s.risk.fieldPresent=true;s:escape()
    s=laneCase(false);s.risk.linkedHealthLossAge=.1;s:escape()
end)
test('unresolved pressure on a previous leg does not give up escape TP',function()
    local s=laneCase(false);s.risk.laneExit={reason='unresolved-observed-contact'};s:escape()
end)
test('headcount from fog alone does not certify cover',function()
    local s=laneCase(false);s.nearby[2].visible=false
    s.nearby[2].GetHealth=function()error('fog access')end;s:escape()
end)
test('duplicate handles do not replace a missing second enemy',function()
    local s=laneCase(false);s.nearby[2].GetPlayerID=s.nearby[1].GetPlayerID;s:escape()
end)
test('visible extra attackers and an ally leaving by TP do not count as cover',function()
    local s=laneCase(false);s.nearby[3]=s.unit(1000);s.nearby[3].GetPlayerID=function()return 5 end;s:escape()
    s=laneCase(false);s.ally.modifiers={modifier_teleporting=true};s:escape()
end)
test('no actual ally or only illusion, low HP or dead ally preserves escape',function()
    for _,k in ipairs({'dead','illusion','hp','visible'})do local s=laneCase(false)
        s.ally[k]=true;if k=='hp'then s.ally.hp=1 elseif k=='visible'then s.ally.visible=false end;s:escape()
    end
end)
test('no visible lane wave preserves the original escape',function()
    local s=laneCase(false);s.creep.visible=false;s:escape()
end)
test('tower protection needs active delivery not stash stock',function()
    local s=laneCase(true);s.stock=nil;s:escape()
    s=laneCase(true);s.delivery=4;s:escape()
    s=laneCase(true);s.courier.dead=true;s:escape()
end)
test('an enemy closing or active damage at the tower preserves escape',function()
    local s=laneCase(true);s.nearby[1].x=520;s:escape()
    s=laneCase(true);s.risk.damage=10;s:escape()
end)
test('missing tower and a newly damaged hero are not quiet cover',function()
    local s=laneCase(true);s.tower.dead=true;s:escape()
    s=laneCase(true);s.apiDamageAge=1;s:escape()
end)
test('late delivery outside the return walk and no receive space do not veto',function()
    local s=laneCase(true);s.courier.x=-11000;s:escape()
    s=laneCase(true);s.bot.GetItemInSlot=function()return s.stock end;s:escape()
end)
test('delivery never protects critically low health or locks a later decision',function()
    local s=laneCase(true);assert(s:selectTP()==0);s.bot.hp=240;s.clock=s.clock+.3;s:escape()
end)
test('non-escape TP orders pass both cover alternatives',function()
    for _,tower in ipairs({true,false})do local s=laneCase(tower);s:submitTP('立即TP守家');assert(#s.commands==1)end
end)
test('mid and post-lane escapes keep prior behavior',function()
    local s=laneCase(false);s.lane=2;s:escape()
    s=laneCase(true);s.clock=600;s:escape()
end)

for _,err in ipairs(errors)do print('FAIL '..err)end
print(string.format('Linked recovery priority: %d passed, %d failed',passed,#errors));assert(#errors==0)
