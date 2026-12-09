local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local function up(fn,key)
    for i=1,80 do local k,v=debug.getupvalue(fn,i);if not k then break end;if k==key then return v end end
    error('missing actual upvalue '..key)
end
local function setup()
    local s=fixture('skeleton_king');s.clock=208;s.commands={};s.waves={};s.towers={}
    s.env.BOT_MODE_LANING=1;s.env.BOT_MODE_RUNE=11;s.env.LANE_TOP=1;s.env.LANE_MID=2;s.env.LANE_BOT=3
    s.env.TOWER_TOP_1=0;s.env.TOWER_TOP_2=1;s.env.TOWER_BOT_1=6;s.env.TOWER_BOT_2=7;s.env.UNIT_LIST_ALLIED_CREEPS=9
    s.env.ACTIVITY_ATTACK=1503;s.env.ACTIVITY_ATTACK2=1504
    s.bot.hp=1000;s.bot.maxhp=1000;s.bot.mana=1000
    s.bot.DistanceFromFountain=function()return s.base or 0 end
    s.bot.GetAssignedLane=function()return s.lane or 3 end
    s.bot.GetActiveMode=function()return s.mode or 1 end
    s.bot.NumQueuedActions=function()return s.queued or 0 end
    s.bot.GetAnimActivity=function()return s.attack and 1503 or 0 end
    s.bot.GetTarget=function()return nil end
    s.bot.Action_UseAbilityOnLocation=function(_,item,loc)s.commands[#s.commands+1]={item:GetName(),loc}end
    s.bot.Action_UseAbilityOnEntity=function(_,item,u)s.commands[#s.commands+1]={item:GetName(),u}end
    s.bot.Action_MoveToLocation=function()error('planner gained movement writer')end
    s.env.GetUnitList=function(kind)if kind==9 then return s.waves elseif kind==1 then return s.allies else return s.nearby end end
    s.env.GetAmountAlongLane=function(_,loc)return {amount=.3,distance=loc.wrongLane and 3000 or 0}end
    s.env.GetTower=function(_,index)return s.towers[index]end
    s.env.IsLocationPassable=function()return not s.impassable end
    s.j.GetTeamFountain=function()return s.env.Vector(0,0)end
    s.j.IsEnemyHeroAroundLocation=function()return s.recentEnemy==true end
    s:loadGeneric();s.x=up(up(s.env.BuybackUsageThink,'ItemUsageComplement'),'X')
    s.tp=s.ability('item_tpscroll');s.tp.castable=true;s.tp.special={AbilityChannelTime=3}
    s.flask=s.ability('item_flask');s.flask.special={health_regen=30,buff_duration=13,AbilityCastRange=250}
    local tower=s.unit(7000);tower.team=2;tower.hp=2000;tower.maxhp=2000;s.towers[6]=tower;s.tower=tower
    for i=1,3 do
        local creep=s.unit(7800+i*50);creep.hero=false;creep.team=2;creep.name='npc_dota_creep_goodguys_melee'
        creep.GetPlayerID=function()return -1 end;s.waves[i]=creep
    end
    function s:intent()return self.j.GetLaneReturnTeleport(self.bot,self.tp)end
    return s
end
local harmful={'modifier_warlock_golem_permanent_immolation_debuff','modifier_skeleton_king_hellfire_blast','modifier_shadow_shaman_shackles'}
for _,modifier in ipairs(harmful)do
    test('own persistent damage denies Salve: '..modifier,function()
        local s=setup();s.bot.hp=400;s.bot.modifiers={[modifier]=true}
        local allowed,r=s.j.CanSustainRecovery(s.bot,s.flask)
        assert(not allowed and (r.recoveryReason=='active-damage:'..modifier or (modifier==harmful[1] and r.fieldPresent)))
        assert(s.x.SetUseItem(s.flask,s.bot,'unit')==false and #s.commands==0)
    end)
    test('allied persistent damage denies Salve: '..modifier,function()
        local s=setup();local ally=s.unit(100);ally.team=2;ally.hp=700;ally.modifiers={[modifier]=true}
        assert(not s.j.CanSustainRecovery(ally,s.flask));assert(s.x.SetUseItem(s.flask,ally,'unit')==false)
    end)
end
test('R309595.2 allied Golem aura blocks the newly affordable222deficit Salve',function()
    local s=setup();s.base=6500;s.bot.hp=1000
    local ally=s.unit(100);ally.team=2;ally.hp=968;ally.maxhp=1190
    ally.modifiers={modifier_warlock_golem_permanent_immolation_debuff=true};s.allies={s.bot,ally}
    assert(s.x.ConsiderItemDesire.item_flask(s.flask)==0)
end)
test('active damage in fog is read only from our target modifier',function()
    local s=setup();s.bot.modifiers={[harmful[1]]=true};local unseen=s.unit(100);unseen.visible=false
    unseen.GetAbilityByName=function()error('fog ability read')end;unseen.GetLocation=function()error('fog location read')end;s.nearby={unseen}
    assert(not s.j.CanSustainRecovery(s.bot,s.flask))
end)
test('aura clearing immediately releases recovery without a timer',function()
    local s=setup();s.bot.modifiers={[harmful[1]]=true};assert(not s.j.CanSustainRecovery(s.bot,s.flask))
    s.bot.modifiers={};assert(s.j.CanSustainRecovery(s.bot,s.flask))
end)
test('recovery veto does not invent damage or force a healthy fighter to retreat',function()
    local s=setup();s.bot.modifiers={[harmful[1]]=true}
    local golem=s.unit(250);golem.hero=false;golem.target=nil
    local aura=s.ability('warlock_golem_permanent_immolation');aura.special={aura_damage=30};golem.abilities={[0]=aura}
    s.bot.GetNearbyCreeps=function()return{golem}end
    local r=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(r.damage==90 and not r.disengage and #s.commands==0)
end)
test('non-damaging stun slow and conditional Bonds alone do not become ticking damage',function()
    local s=setup();s.bot.modifiers={stunned=true,modifier_sniper_headshot_slow=true,modifier_warlock_fatal_bonds=true}
    assert(s.j.CanSustainRecovery(s.bot,s.flask))
end)
test('R309208 full ready side-laner receives a safe behind-tower return intent',function()
    local s=setup();local loc,why,saving=s:intent();assert(loc and loc.x==6750 and why=='lane-return' and saving>15 and #s.commands==0)
end)
test('R309374 second independent ready return also qualifies',function()
    local s=setup();s.clock=374;assert(s:intent())
end)
test('healthy support on its assigned side lane may return too',function()
    local s=setup();s.bot.name='npc_dota_hero_shadow_shaman';assert(s:intent())
end)
test('mid native lane is unchanged',function()local s=setup();s.lane=2;assert(not s:intent())end)
test('top returns use top towers rather than bottom wave',function()
    local s=setup();s.lane=1;assert(not s:intent());s.towers[0]=s.tower;assert(s:intent())
end)
test('cooldown cannot be bypassed by return intent',function()local s=setup();s.tp.castable=false;assert(not s:intent())end)
test('low mana and incomplete healing remain at home',function()
    local s=setup();s.bot.mana=799;assert(not s:intent());s.bot.mana=1000;s.bot.hp=899;assert(not s:intent())
end)
test('return planner cannot acquire a nearby active lane or a non-lane task',function()
    local s=setup();s.base=1601;assert(not s:intent());s.base=0;s.mode=11;assert(not s:intent())
end)
test('pre-horn and post-laning return remain unchanged',function()
    local s=setup();s.clock=-1;assert(not s:intent());s.clock=601;assert(not s:intent())
end)
test('last-hit windup queued action and casting cannot be interrupted',function()
    local s=setup();s.attack=true;assert(not s:intent());s.attack=false;s.queued=1;assert(not s:intent())
    s.queued=0;s.bot.casting=true;assert(not s:intent())
end)
test('dead or damaged tower cannot nominate a return',function()
    local s=setup();s.tower.dead=true;assert(not s:intent());s.tower.dead=false;s.tower.recent=true;assert(not s:intent())
    s.tower.recent=false;s.tower.hp=999;assert(not s:intent())
end)
test('empty lane and lone bait creep do not justify a long TP',function()
    local s=setup();s.waves={};assert(not s:intent());s.waves={s.unit(7800)};assert(not s:intent())
end)
test('wrong-lane path projection cannot justify TP',function()
    local s=setup();s.env.GetAmountAlongLane=function()return{amount=.3,distance=3000}end;assert(not s:intent())
end)
test('invalid projection is not interpreted as a safe wave',function()
    local s=setup();s.env.GetAmountAlongLane=function()return nil end;assert(not s:intent())
end)
test('recent public enemy memory and visible landing threat both deny',function()
    local s=setup();s.recentEnemy=true;assert(not s:intent());s.recentEnemy=false;s.nearby={s.unit(6750)};assert(not s:intent())
end)
test('unseen enemy current position is never queried',function()
    local s=setup();local u=s.unit(6750);u.visible=false;u.GetLocation=function()error('fog position read')end;s.nearby={u};assert(s:intent())
end)
test('blocked destination and too-small travel gain decline TP',function()
    local s=setup();s.impassable=true;assert(not s:intent());s.impassable=false;s.bot.x=5000;assert(not s:intent())
end)
test('real TP selection and final item writer carry the lane-return motive',function()
    local s=setup();local desire,loc,kind,motive=s.x.ConsiderItemDesire.item_tpscroll(s.tp)
    assert(desire>0 and kind=='ground' and motive=='LANE-RETURN')
    assert(s.x.SetUseItem(s.tp,loc,kind,motive)~=false and #s.commands==1)
end)
test('destination danger appearing after selection prevents actual submission',function()
    local s=setup();local loc=s:intent();s.recentEnemy=true
    assert(s.x.SetUseItem(s.tp,loc,'ground','LANE-RETURN')==false and #s.commands==0)
end)
test('stale tower or vanished wave prevents actual submission',function()
    local s=setup();local loc=s:intent();s.tower.dead=true
    assert(s.x.SetUseItem(s.tp,loc,'ground','LANE-RETURN')==false);s.tower.dead=false;s.waves={}
    assert(s.x.SetUseItem(s.tp,loc,'ground','LANE-RETURN')==false and #s.commands==0)
end)
test('forged mismatched return point is rejected without changing old recovery TP',function()
    local s=setup();assert(s.x.SetUseItem(s.tp,{x=9999,y=0},'ground','LANE-RETURN')==false)
    assert(s.x.SetUseItem(s.tp,{x=0,y=0},'ground')~=false and #s.commands==1)
end)
for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('R310 recovery/return: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'R310 followup regression')
