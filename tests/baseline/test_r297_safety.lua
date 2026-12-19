local fixture=dofile('tests/baseline/patch742_fixture.lua')
local scene=dofile('tests/baseline/fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local function up(fn,key)
    for i=1,80 do local k,v=debug.getupvalue(fn,i);if not k then break end;if k==key then return v end end
    error('missing real upvalue '..key)
end
local function setup()
    local s=fixture('sniper');s.clock=264.4;s.bot.hp=200;s.bot.maxhp=800;s.bot.level=6
    s.bot.DistanceFromFountain=function()return 6500 end
    s.j.GetMP=function()return 1 end;s.j.GetAllyCount=function()return 1 end
    s.env.BOT_MODE_LANING=1;s.env.BOT_MODE_RETREAT=2;s.env.BOT_MODE_DESIRE_MODERATE=.5;s.env.BOT_MODE_DESIRE_HIGH=.75
    s.bot.GetItemInSlot=function()return nil end
    function s:loadItemHandlers()
        self:loadGeneric();local x=up(up(self.env.BuybackUsageThink,'ItemUsageComplement'),'X')
        x.CanJuke=function()return true end;x.GetNumHeroWithinRange=function()return #self.nearby end
        x.IsFarmingAlways=function()return false end;self.j.Role.ShouldTpToFarm=function()return false end
        return x.ConsiderItemDesire,x
    end
    return s
end
local function field(s)
    local e=s.unit(800);e.mana=0;e.damage=0;e.abilities={[0]=s.ability('sniper_shrapnel')}
    s.nearby={e};s.bot.modifiers={modifier_sniper_shrapnel_slow=true};return e
end
local function minion(s)
    local u=s.unit(100);u.hero=false;u.damage=60;u.range=150;u.target=s.bot;u.IsBuilding=function()return false end;return u
end
local function retreat(s)
    s.bot.v.hp=10;s.enemies={s.unit{hero=true,team=3,x=100,range=600,damage=100}}
    s.j.GetTeamFountain=function()return{x=-6000,y=-6000}end
    s.j.GetLocationTowardDistanceLocation=function()return{x=-600,y=-600}end
end

test('observed field persists after caster visibility is lost without private reads',function()
    local s=setup();local e=field(s);s.bot.recent=true;assert(s.j.GetVisibleThreatBudget(s.bot,3).fieldDamage==90)
    e.visible=false;e.GetMana=function()error('fog mana')end;e.GetLocation=function()error('fog location')end
    e.GetAbilityInSlot=function()error('fog abilities')end;e.GetAbilityByName=function()error('fog field')end
    assert(s.j.GetVisibleThreatBudget(s.bot,3).fieldDamage==90)
end)
test('field history still applies when the caster leaves the current unit list',function()
    local s=setup();field(s);s.bot.recent=true;s.j.GetVisibleThreatBudget(s.bot,3);s.nearby={}
    assert(s.j.GetVisibleThreatBudget(s.bot,3).fieldDamage==90)
end)
test('cached public amp is retained without reading a hidden source again',function()
    local s=setup();local e=field(s);s.bot.recent=true;e.GetSpellAmp=function()return .5 end
    assert(s.j.GetVisibleThreatBudget(s.bot,3).fieldDamage==135)
    e.visible=false;e.GetSpellAmp=function()error('private amp')end
    assert(s.j.GetVisibleThreatBudget(s.bot,3).fieldDamage==135)
end)
test('own modifier does not disappear from risk when recent-damage flag is false',function()
    local s=setup();field(s);s.bot.recent=false
    assert(s.j.GetVisibleThreatBudget(s.bot,3).fieldDamage==90)
end)
test('unknown active field is unsafe without fabricated lethal damage',function()
    local s=setup();s.bot.modifiers={modifier_sniper_shrapnel_slow=true}
    local r=s.j.GetVisibleThreatBudget(s.bot,3);assert(r.unknownField and r.unsafe and not r.lethal and r.damage==0)
end)
test('a missing modifier clears cached field values before a separate application',function()
    local s=setup();field(s);s.bot.recent=true;s.j.GetVisibleThreatBudget(s.bot,3)
    s.bot.modifiers={};s.nearby={};assert(s.j.GetVisibleThreatBudget(s.bot,3).fieldDamage==0)
    s.bot.modifiers={modifier_sniper_shrapnel_slow=true};assert(s.j.GetVisibleThreatBudget(s.bot,3).unknownField)
end)
test('death clears retained public effect observations',function()
    local s=setup();field(s);s.bot.recent=true;s.j.GetVisibleThreatBudget(s.bot,3)
    s.bot.IsAlive=function()return false end;s.j.GetVisibleThreatBudget(s.bot,3)
    assert(s.bot.publicGroundThreat==nil)
end)
test('active fields add, while two copies of one field are counted once',function()
    local s=setup();local e=field(s);local v=s.unit(900);v.mana=0;v.damage=0;v.abilities={[0]=s.ability('viper_nethertoxin')}
    s.nearby={e,e,v};s.bot.recent=true;s.bot.modifiers.modifier_viper_nethertoxin=true
    assert(s.j.GetVisibleThreatBudget(s.bot,3).fieldDamage==195)
end)
test('past hero damage alone does not create an imaginary ground field',function()
    local s=setup();s.bot.recent=true;assert(s.j.GetVisibleThreatBudget(s.bot,3).fieldDamage==0)
end)
test('visible lane creeps actually focusing the hero enter the lethal budget',function()
    local s=setup();local c=minion(s);s.bot.GetNearbyCreeps=function()return{c}end;s.bot.hp=100
    local r=s.j.GetVisibleThreatBudget(s.bot,3);assert(r.minionDamage==120 and r.lethal)
end)
test('visible neutral focus closes the R297 low-health TP omission',function()
    local s=setup();local c=minion(s);s.bot.GetNearbyNeutralCreeps=function()return{c}end;s.bot.hp=21
    assert(s.j.GetVisibleThreatBudget(s.bot,3).lethal)
end)
test('nearby creeps fighting someone else do not fabricate incoming damage',function()
    local s=setup();local c=minion(s);c.target=s.unit(0);s.bot.GetNearbyCreeps=function()return{c}end
    assert(s.j.GetVisibleThreatBudget(s.bot,3).damage==0)
end)
test('one neutral returned in both queries is counted only once',function()
    local s=setup();local c=minion(s);s.bot.GetNearbyCreeps=function()return{c}end;s.bot.GetNearbyNeutralCreeps=function()return{c}end
    assert(s.j.GetVisibleThreatBudget(s.bot,3).minionDamage==120)
end)
test('hidden minion is discarded before target, damage or position reads',function()
    local s=setup();local c=minion(s);c.visible=false;c.GetLocation=function()error('fog creep')end;c.GetAttackTarget=function()error('fog focus')end
    s.bot.GetNearbyCreeps=function()return{c}end;assert(s.j.GetVisibleThreatBudget(s.bot,3).damage==0)
end)
test('current resistance and regeneration apply to focused minion damage',function()
    local s=setup();local c=minion(s);s.bot.GetNearbyCreeps=function()return{c}end;s.bot.hp=40;s.bot.regen=10
    s.bot.GetActualIncomingDamage=function(_,d)return d*.5 end
    local r=s.j.GetVisibleThreatBudget(s.bot,3);assert(r.minionDamage==60 and not r.lethal)
end)
test('a flask is denied while a known modifier remains even without recent-hero flag',function()
    local s=setup();s.bot.modifiers={modifier_sniper_shrapnel_slow=true};s.bot.recent=false
    local items=s:loadItemHandlers();assert(items.item_flask({})==0)
end)
test('an uncontested low-health flask remains available',function()
    local s=setup();s.bot.recent=false;local items=s:loadItemHandlers();local d,target=items.item_flask({})
    assert(d>0 and target==s.bot)
end)
test('a damaging projectile prevents starting interruptible recovery',function()
    local s=setup();local c=minion(s);s.bot.projectiles={{caster=c,is_attack=true}}
    assert(not s.j.CanSustainRecovery(s.bot));local items=s:loadItemHandlers();assert(items.item_flask({})==0)
end)
test('support cannot waste a flask on an ally standing in the damage field',function()
    local s=setup();s.bot.hp=800;local ally=s.unit(100);ally.team=2;ally.hp=100;ally.maxhp=800
    ally.modifiers={modifier_sniper_shrapnel_slow=true};s.allies={s.bot,ally};local items=s:loadItemHandlers()
    assert(items.item_flask({})==0)
end)
test('safe low-health ally still receives support recovery',function()
    local s=setup();s.bot.hp=800;local ally=s.unit(100);ally.team=2;ally.hp=100;ally.maxhp=800;s.allies={s.bot,ally}
    local items=s:loadItemHandlers();local d,target=items.item_flask({});assert(d>0 and target==ally)
end)
test('flask submission rechecks a target whose situation changed after selection',function()
    local s=setup();local items,x=s:loadItemHandlers();assert(items.item_flask({})>0)
    s.bot.modifiers={modifier_sniper_shrapnel_slow=true};local calls=0;s.bot.Action_UseAbilityOnEntity=function()calls=calls+1 end
    x.SetUseItem({GetName=function()return'item_flask'end},s.bot,'unit');assert(calls==0)
end)
test('safe flask submission emits one action',function()
    local s=setup();local _,x=s:loadItemHandlers();local calls=0;s.bot.Action_UseAbilityOnEntity=function()calls=calls+1 end
    x.SetUseItem({GetName=function()return'item_flask'end},s.bot,'unit');assert(calls==1)
end)
test('a known-hazard unknown-value field cannot start a TP via recovery fallback',function()
    local s=setup();s.bot.hp=100;s.bot.recent=true;s.bot.GetActiveMode=function()return 2 end;s.bot.GetActiveModeDesire=function()return .8 end
    s.bot.modifiers={modifier_sniper_shrapnel_slow=true};local items=s:loadItemHandlers()
    assert(items.item_tpscroll(s.ability('item_tpscroll'))==0)
end)
test('focused neutral damage cannot start the low-health TP',function()
    local s=setup();local c=minion(s);s.bot.GetNearbyNeutralCreeps=function()return{c}end;s.bot.hp=21
    s.bot.GetActiveMode=function()return 2 end;s.bot.GetActiveModeDesire=function()return .8 end
    local items=s:loadItemHandlers();assert(items.item_tpscroll(s.ability('item_tpscroll'))==0)
end)
test('lethal retreat clears queued stale work and submits the sole movement',function()
    local s=scene();retreat(s);s.bot.v.queued=1;s.roam.GetDesire();s.roam.Think()
    local clear,move=0,0;for _,a in ipairs(s.actions)do if a[1]=='clear'then clear=clear+1 elseif a[1]=='move'then move=move+1 end end
    assert(clear==1 and move==1)
end)
test('ignore-queue is explicit; the ordinary action constraint remains unchanged',function()
    local s=scene();s.bot.v.queued=1;assert(s.j.CanNotUseAction(s.bot));assert(not s.j.CanNotUseAction(s.bot,true))
end)
test('unrelated active channel is protected from queued-work clearing',function()
    local s=scene();retreat(s);s.bot.v.queued=1;s.bot.v.channel=true;s.roam.GetDesire();s.roam.Think()
    for _,a in ipairs(s.actions)do assert(a[1]~='clear' and a[1]~='move')end
end)
test('safe started last hit retains its action and is not replaced by retreat',function()
    local s=scene();s.bot.v.hp=700;s.nearby={s.unit{hp=20,team=3,x=100}};s.roam.GetDesire();s.roam.Think()
    assert(s.actions[#s.actions][1]=='attack');for _,a in ipairs(s.actions)do assert(a[1]~='clear')end
end)
test('disabled trace cannot add logging or mode queries to a risk check',function()
    local s=setup();s.env.print=function()error('trace should be opt-in')end;s.bot.GetActiveMode=function()error('trace mode read')end
    s.j.GetVisibleThreatBudget(s.bot,3)
end)
test('selected retreat diagnostic calls the command submitted, with no execution claim',function()
    local s=scene();retreat(s);s.bot.xingyiLaneSafetyTrace=true;local lines={};s.env.print=function(x)lines[#lines+1]=x end
    s.roam.GetDesire();s.roam.Think();local found=false
    for _,line in ipairs(lines)do if line:find('event=retreat-move-submitted',1,true)then found=true;assert(line:find('dest=',1,true))end end
    assert(found)
end)
test('TP submission rechecks a newly unsafe field before writing the action',function()
    local s=setup();local _,x=s:loadItemHandlers();s.bot.modifiers={modifier_sniper_shrapnel_slow=true}
    local calls=0;s.bot.Action_UseAbilityOnLocation=function()calls=calls+1 end
    x.SetUseItem(s.ability('item_tpscroll'),{x=-6000,y=-6000},'ground');assert(calls==0)
end)
test('safe TP submission still writes exactly one action',function()
    local s=setup();local _,x=s:loadItemHandlers();local calls=0;s.bot.Action_UseAbilityOnLocation=function()calls=calls+1 end
    x.SetUseItem(s.ability('item_tpscroll'),{x=-6000,y=-6000},'ground');assert(calls==1)
end)
test('a hostile projectile remains unsafe after its source becomes hidden',function()
    local s=setup();local e=minion(s);e.visible=false;e.GetLocation=function()error('fog position')end;e.GetAttackDamage=function()error('fog attack')end
    s.bot.projectiles={{caster=e,is_attack=true}};local r=s.j.GetVisibleThreatBudget(s.bot,3)
    assert(r.unknownProjectile and r.unsafe and not r.lethal and r.damage==0)
end)
test('unknown hostile projectile blocks interruptible recovery',function()
    local s=setup();local e=minion(s);e.visible=false;s.bot.projectiles={{caster=e,is_attack=true}}
    local items=s:loadItemHandlers();assert(items.item_flask({})==0)
end)
test('an allied tracking projectile is not invented as enemy damage',function()
    local s=setup();local e=minion(s);e.team=2;e.visible=false;s.bot.projectiles={{caster=e,is_attack=true}}
    local r=s.j.GetVisibleThreatBudget(s.bot,3);assert(r.damage==0 and not r.unknownProjectile)
end)
test('focused minion attacks and their already-launched projectile are not double counted',function()
    local s=setup();local c=minion(s);s.bot.GetNearbyCreeps=function()return{c}end;s.bot.projectiles={{caster=c,is_attack=true}}
    local r=s.j.GetVisibleThreatBudget(s.bot,3);assert(r.minionDamage==120 and r.projectileDamage==60 and r.damage==120)
end)
test('unknown hostile projectile blocks TP at the submission boundary',function()
    local s=setup();local _,x=s:loadItemHandlers();local e=minion(s);e.visible=false;s.bot.projectiles={{caster=e,is_attack=true}}
    local calls=0;s.bot.Action_UseAbilityOnLocation=function()calls=calls+1 end
    x.SetUseItem(s.ability('item_tpscroll'),{x=-6000,y=-6000},'ground');assert(calls==0)
end)
test('denied flask does not claim an item action and hide the next usable item',function()
    local s=setup();local _,x=s:loadItemHandlers();local itemLoop=up(s.env.BuybackUsageThink,'ItemUsageComplement')
    s.bot.modifiers={modifier_sniper_shrapnel_slow=true};for _,method in ipairs({'IsMuted','IsHexed','IsStunned','IsUsingAbility','IsCastingAbility'})do s.bot[method]=function()return false end end
    s.bot.NumQueuedActions=function()return 0 end
    x.SetStashItemTimeUpdate=function()end;x.WillBreakInvisible=function()return false end;x.IsItemInStash=function()return false end
    local flask={GetName=function()return'item_flask'end,IsFullyCastable=function()return true end}
    local wand={GetName=function()return'item_magic_wand'end,IsFullyCastable=function()return true end}
    s.bot.GetItemInSlot=function(_,slot)return slot==5 and flask or(slot==4 and wand or nil)end
    x.ConsiderItemDesire.item_flask=function()return .8,s.bot,'unit'end
    x.ConsiderItemDesire.item_magic_wand=function()return .8,s.bot,'none'end
    local commands={};s.bot.Action_UseAbility=function(_,item)commands[#commands+1]=item:GetName()end
    s.bot.Action_UseAbilityOnEntity=function(_,item)commands[#commands+1]=item:GetName()end
    assert(itemLoop()==5 and #commands==1 and commands[1]=='item_magic_wand')
end)
test('an invalid incoming caster is uncertain without querying its private state',function()
    local s=setup();local e=minion(s);e.IsNull=function()return true end;e.GetTeam=function()error('invalid caster')end
    s.bot.projectiles={{caster=e,is_attack=true}};assert(s.j.GetVisibleThreatBudget(s.bot,3).unknownProjectile)
end)
test('enabled trace ignores a stale target and emits at most one event per second',function()
    local s=scene();s.bot.xingyiLaneSafetyTrace=true;local target=s.unit();target.IsNull=function()return true end
    target.GetTeam=function()error('stale target')end;s.bot.v.target=target;local lines={};s.env.print=function(x)lines[#lines+1]=x end
    s.j.TraceLaneSafety(s.bot,'probe',{});s.j.TraceLaneSafety(s.bot,'probe',{});assert(#lines==1)
    s.clock=s.clock+1;s.j.TraceLaneSafety(s.bot,'probe',{});assert(#lines==2)
end)
test('a flask cannot be submitted to a dead or missing target',function()
    local s=setup();local _,x=s:loadItemHandlers();local calls=0;s.bot.Action_UseAbilityOnEntity=function()calls=calls+1 end
    local flask={GetName=function()return'item_flask'end};s.bot.dead=true
    x.SetUseItem(flask,s.bot,'unit');x.SetUseItem(flask,nil,'unit');assert(calls==0)
end)
test('actual non-building validity guard must not exclude tower focus',function()
    local s=setup();s.j.IsValid=s.actualIsValid;s.j.IsValidHero=s.actualIsValidHero
    local tower=minion(s);tower.range=700;tower.damage=100;tower.IsBuilding=function()return true end
    s.bot.GetNearbyTowers=function()return{tower}end;s.bot.hp=150
    local r=s.j.GetVisibleThreatBudget(s.bot,3);assert(r.towerDamage==200 and r.lethal)
end)
test('actual tower firing elsewhere remains a safe counterexample',function()
    local s=setup();s.j.IsValid=s.actualIsValid;s.j.IsValidHero=s.actualIsValidHero
    local tower=minion(s);tower.range=700;tower.damage=100;tower.IsBuilding=function()return true end;tower.target=s.unit(0)
    s.bot.GetNearbyTowers=function()return{tower}end;assert(s.j.GetVisibleThreatBudget(s.bot,3).towerDamage==0)
end)
test('unknown flight blocks stationary recovery without replacing a safe last hit',function()
    local s=scene();s.bot.v.hp=700;s.nearby={s.unit{hp=20,team=3,x=100}}
    local source=s.unit{hero=true,team=3,hidden=true};s.bot.v.projectiles={{caster=source,is_attack=true}}
    s.roam.GetDesire();s.roam.Think();assert(s.actions[#s.actions][1]=='attack')
    local withdraw,risk=s.j.ShouldDisengageLane(s.bot);assert(not withdraw and risk.unknownProjectile and risk.unsafe)
end)
test('selected field exit stays selected after risk drops, until the public effect clears',function()
    local s=scene();retreat(s);s.bot.v.modifiers={modifier_sniper_shrapnel_slow=true};s.enemies={}
    s.roam.GetDesire();s.roam.Think();assert(s.bot.publicLaneFieldExit==true)
    local e=s.unit{hero=true,team=3,x=100,damage=0};e.GetAbilityByName=function(_,name)
        if name=='sniper_shrapnel'then return{IsTrained=function()return true end,GetSpecialValueFloat=function()return 30 end}end
    end
    s.enemies={e};s.bot.v.hp=700;s.clock=s.clock+.1;assert(s.j.ShouldDisengageLane(s.bot))
    s.bot.v.modifiers={};s.clock=s.clock+.1;assert(not s.j.ShouldDisengageLane(s.bot));assert(s.bot.publicLaneFieldExit==nil)
end)
test('a safety proposal that was never executed does not acquire field-exit ownership',function()
    local s=scene();retreat(s);s.bot.v.modifiers={modifier_sniper_shrapnel_slow=true};s.enemies={};s.roam.GetDesire()
    assert(s.bot.publicLaneFieldExit==nil)
    local e=s.unit{hero=true,team=3,x=100,damage=0};e.GetAbilityByName=function(_,name)
        if name=='sniper_shrapnel'then return{IsTrained=function()return true end,GetSpecialValueFloat=function()return 30 end}end
    end
    s.enemies={e};s.bot.v.hp=700;s.clock=s.clock+.1;assert(not s.j.ShouldDisengageLane(s.bot))
end)
-- R397: the original physical observer must cover the visible catalogue,
-- independently of the nearby creep categories or a ground-effect modifier.
local function catalogueScene()
 local s=setup();s.j.IsValid=s.actualIsValid;s.j.IsValidHero=s.actualIsValidHero
 s.env.UNIT_LIST_ENEMIES=3;local original=s.env.GetUnitList
 s.catalogue={};s.env.GetUnitList=function(kind)if kind==3 then return s.catalogue end;return original(kind)end
 local u=minion(s);s.catalogue={u};return s,u
end
test('catalogue-only focused attacker counts without a ground effect',function()
 local s,u=catalogueScene();assert(s.j.GetVisibleThreatBudget(s.bot,3).minionDamage==120)
end)
test('same visible source in three catalogues is counted once',function()
 local s,u=catalogueScene();s.bot.GetNearbyCreeps=function()return{u}end;s.bot.GetNearbyNeutralCreeps=function()return{u}end
 assert(s.j.GetVisibleThreatBudget(s.bot,3).minionDamage==120)
end)
test('two identical summoned bodies remain two independent sources',function()
 local s,u=catalogueScene();local v=minion(s);s.catalogue={u,v}
 assert(s.j.GetVisibleThreatBudget(s.bot,3).minionDamage==240)
end)
test('hidden catalogue body is rejected before private input reads',function()
 local s,u=catalogueScene();u.visible=false
 for _,k in ipairs({'GetTeam','GetLocation','GetAttackTarget','GetAttackDamage'})do u[k]=function()error('hidden source '..k)end end
 assert(s.j.GetVisibleThreatBudget(s.bot,3).damage==0)
end)
test('far visible catalogue body has no focus or damage query',function()
 local s,u=catalogueScene();u.x=1201;u.GetAttackTarget=function()error('far focus')end;u.GetAttackDamage=function()error('far damage')end
 assert(s.j.GetVisibleThreatBudget(s.bot,3).damage==0)
end)
test('dead catalogue body does not add attacks',function()
 local s,u=catalogueScene();u.dead=true;assert(s.j.GetVisibleThreatBudget(s.bot,3).damage==0)
end)
test('buildings stay in their original tower observer',function()
 local s,u=catalogueScene();u.IsBuilding=function()return true end
 assert(s.j.GetVisibleThreatBudget(s.bot,3).minionDamage==0)
end)
test('allied body cannot become hostile through catalogue overlap',function()
 local s,u=catalogueScene();u.team=2;assert(s.j.GetVisibleThreatBudget(s.bot,3).damage==0)
end)
test('summon firing at someone else does not fabricate focus',function()
 local s,u=catalogueScene();u.target=s.unit(0);assert(s.j.GetVisibleThreatBudget(s.bot,3).damage==0)
end)
test('disarmed focused catalogue body has no physical budget',function()
 local s,u=catalogueScene();u.IsDisarmed=function()return true end;assert(s.j.GetVisibleThreatBudget(s.bot,3).damage==0)
end)
test('focused neutral remains hostile independently of ownership',function()
 local s,u=catalogueScene();u.team=4;assert(s.j.GetVisibleThreatBudget(s.bot,3).minionDamage==120)
end)
test('first attack after the horizon does not create damage now',function()
 local s,u=catalogueScene();u.GetAttackPoint=function()return 4 end;assert(s.j.GetVisibleThreatBudget(s.bot,3).damage==0)
end)
test('catalogue attack and its existing shot use the original floor once',function()
 local s,u=catalogueScene();s.bot.projectiles={{caster=u,is_attack=true}}
 local r=s.j.GetVisibleThreatBudget(s.bot,3,nil,true);assert(r.minionDamage==120 and r.projectileDamage==60 and r.damage==120)
end)
test('target change releases physical focus on the next observation',function()
 local s,u=catalogueScene();assert(s.j.GetVisibleThreatBudget(s.bot,3).damage==120)
 s.clock=s.clock+.1;u.target=s.unit(0);assert(s.j.GetVisibleThreatBudget(s.bot,3).damage==0)
end)
test('lost vision never retains private live summon stats',function()
 local s,u=catalogueScene();assert(s.j.GetVisibleThreatBudget(s.bot,3).damage==120)
 s.clock=s.clock+.1;u.visible=false;u.GetAttackDamage=function()error('fog damage')end;u.GetLocation=function()error('fog location')end
 assert(s.j.GetVisibleThreatBudget(s.bot,3).damage==0)
end)
test('original observer radius includes a visible boundary source',function()
 local s,u=catalogueScene();u.x=1200;u.range=1400
 assert(s.j.GetVisibleThreatBudget(s.bot,3).minionDamage==120)
end)
test('zero damage catalogue units do not create a lethal warning',function()
 local s,u=catalogueScene();u.damage=0;local r=s.j.GetVisibleThreatBudget(s.bot,3);assert(r.damage==0 and not r.lethal)
end)
test('nonfocused catalogue aura still supplies the original active field',function()
 local s,u=catalogueScene();u.target=s.unit(0);u.damage=0;u.abilities={[0]=s.ability('sniper_shrapnel')}
 s.bot.modifiers={modifier_sniper_shrapnel_slow=true};local r=s.j.GetVisibleThreatBudget(s.bot,3)
 assert(r.fieldDamage==90 and r.minionDamage==0)
end)
test('heroes in the full catalogue are not recounted as minions',function()
 local s,u=catalogueScene();u.hero=true;u.mana=0;s.nearby={u}
 local r=s.j.GetVisibleThreatBudget(s.bot,3);assert(r.heroDamage==120 and r.minionDamage==0 and r.damage==120)
end)
test('catalogue-only lethal focus reaches the original stationary admission',function()
 local s,u=catalogueScene();s.bot.hp=100
 local r=s.j.GetVisibleThreatBudget(s.bot,3,3);assert(r.lethal and r.unsafe and r.lethalMinionSources[u])
end)
local function aimedSniper()
    local s=setup();s.bot.hp=1000
    local e=s.unit(100);e.name='npc_dota_hero_sniper';e.damage=60;e.range=600;e.mana=0
    local h,a=s.ability('sniper_headshot'),s.ability('sniper_take_aim')
    h.level=2;h.special={damage=50};a.special={headshot_chance=100}
    e.abilities={[0]=h,[1]=a};e.modifiers={modifier_sniper_take_aim_bonus=true}
    e.modifierDurations={modifier_sniper_take_aim_bonus=3}
    e.PassivesDisabled=function()return false end;s.nearby={e}
    return s,e,h,a
end

test('visible active Take Aim includes guaranteed Headshot on both reachable attacks',function()
    local s=aimedSniper();local risk=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    assert(risk.heroDamage==220,'expected2*(60+50),got '..risk.heroDamage)
end)

test('expiring Take Aim includes only attacks released before expiry',function()
    local s,e=aimedSniper();e.modifierDurations.modifier_sniper_take_aim_bonus=.9
    local risk=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    assert(risk.heroDamage==170,'expected2*60+50,got '..risk.heroDamage)
end)

test('no active modifier preserves random-proc uncertainty and avoids ability reads',function()
    local s,e=aimedSniper();e.modifiers={};e.GetAbilityByName=function()error('no effect read')end
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120)
end)
test('expired effect is not renewed by its nominal duration',function()
    local s,e=aimedSniper();e.modifierDurations.modifier_sniper_take_aim_bonus=0
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120)
end)
test('unknown remaining duration does not certify future guaranteed hits',function()
    local s,e=aimedSniper();e.modifierDurations={}
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120)
end)
test('an attack released exactly when the effect ends has no guaranteed bonus',function()
    local s,e=aimedSniper();e.modifierDurations.modifier_sniper_take_aim_bonus=.3
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120)
end)
test('untrained passive supplies no guaranteed damage',function()
    local s,e,h=aimedSniper();h.level=0;h.trained=false
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120)
end)
test('a broken passive supplies no guaranteed damage',function()
    local s,e=aimedSniper();e.PassivesDisabled=function()return true end
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120)
end)
test('disarmed attacker still has no physical budget',function()
    local s,e=aimedSniper();e.IsDisarmed=function()return true end
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==0)
end)
test('a chance below100 is not deterministic',function()
    local s,e,h,a=aimedSniper();a.special.headshot_chance=99
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120)
end)
test('hidden caster is discarded before reading its buff or abilities',function()
    local s,e=aimedSniper();e.visible=false;e.HasModifier=function()error('hidden modifier')end;e.GetAbilityByName=function()error('hidden ability')end
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==0)
end)
test('walking past effect expiry keeps ordinary physical hits',function()
    local s,e=aimedSniper();e.x=1100;e.modifierDurations.modifier_sniper_take_aim_bonus=1
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==60)
end)
test('walking contact before expiry counts only that release',function()
    local s,e=aimedSniper();e.x=1100;e.modifierDurations.modifier_sniper_take_aim_bonus=2
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==110)
end)
test('resistance applies once to ordinary and guaranteed physical damage',function()
    local s=aimedSniper();s.bot.GetActualIncomingDamage=function(_,n)return n*.5 end
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==110)
end)
test('only observed active effect changes lethal admission',function()
    local s,e=aimedSniper();s.bot.hp=200
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).lethal)
    e.modifiers={};assert(not s.j.GetVisibleThreatBudget(s.bot,3,nil,true).lethal)
end)
test('spell occupation cannot move expiring guaranteed attacks back to now',function()
    local s,e=aimedSniper();e.modifierDurations.modifier_sniper_take_aim_bonus=1
    local a=s.ability('sniper_shrapnel');a.special={damage=100,AbilityCastPoint=.8,AbilityManaCost=0,AbilityCastRange=700}
    a.GetAbilityDamage=function()return 100 end;e.abilities[2]=a
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==220)
end)
test('validating a visible attack effect never reads private enemy cooldown',function()
    local s,e,h,a=aimedSniper();h.GetCooldownTimeRemaining=function()error('private')end;a.GetCooldownTimeRemaining=function()error('private')end
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==220)
end)
test('risk calculation never emits a corrective attack or movement',function()
    local s,e=aimedSniper();s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    assert(#s.actions==0 and not s.cleared)
end)
test('missing visible passive does not fabricate a damage value',function()
    local s,e=aimedSniper();e.abilities[0]=nil
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120)
end)
test('missing visible active does not assume unchanged mechanics',function()
    local s,e=aimedSniper();e.abilities[1]=nil
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120)
end)
test('nonfinite effect damage is rejected',function()
    local s,e,h=aimedSniper();h.special.damage=math.huge
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120)
end)
test('NaN effect damage is rejected',function()
    local s,e,h=aimedSniper();h.special.damage=0/0
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120)
end)
test('nonfinite modifier duration is rejected',function()
    local s,e=aimedSniper();e.modifierDurations.modifier_sniper_take_aim_bonus=math.huge
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120)
end)
test('TP risk also includes already-active guaranteed physical hits',function()
    local s=aimedSniper();assert(s.j.GetVisibleThreatBudget(s.bot,3,3).heroDamage==220)
end)

test('NaN proc chance cannot certify a guaranteed effect',function()
    local s,e,h,a=aimedSniper();a.special.headshot_chance=0/0
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120)
end)
test('infinite proc chance cannot certify a guaranteed effect',function()
    local s,e,h,a=aimedSniper();a.special.headshot_chance=math.huge
    assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120)
end)
test('short control counterfactual retains its own now-based time origin',function()
    local s,e=aimedSniper();s.bot.name='npc_dota_hero_skeleton_king';e.modifierDurations.modifier_sniper_take_aim_bonus=1
    local risk=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    assert(risk.heroObservations[e].controlBudget(.2,1.5)==110)
end)
test('control postponing the second hit does not erase the earlier guaranteed release',function()
    local s,e=aimedSniper();s.bot.name='npc_dota_hero_skeleton_king';e.modifierDurations.modifier_sniper_take_aim_bonus=1
    local risk=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    assert(risk.heroObservations[e].controlBudget(1.2,2.5)==60)
end)
test('legacy channel alternative starts its physical window after the cast point',function()
    local s,e=aimedSniper();e.mana=125;e.modifierDurations.modifier_sniper_take_aim_bonus=.9
    local a=s.ability('shadow_shaman_shackles');a.GetAbilityDamage=function()return 200 end
    a.GetSpecialValueFloat=function(_,k)if k=='channel_time'then return 2.4 elseif k=='damage'then return 200 else return 0 end end
    a.GetChannelTime=function()return 2.4 end;a.GetCastPoint=function()return .3 end;a.GetCastRange=function()return 450 end;a.GetManaCost=function()return 125 end
    e.abilities[2]=a;assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==370)
end)

-- Current7045 Wyrm's Wrath magic_damage is a deterministic, breakable
-- magical component. R403 SS damage events show8 per rank1 proc; these
-- isolated two-hit fixtures are not a reconstruction of either whole death.
local function wrathDK()
 local s=setup();s.bot.hp=1000
 local e=s.unit(100);e.name='npc_dota_hero_dragon_knight';e.damage=60;e.range=150;e.mana=0
 local a=s.ability('dragon_knight_wyrms_wrath');a.special={magic_damage=10};a.level=1
 e.abilities={[0]=a};e.PassivesDisabled=function()return false end;s.nearby={e}
 s.bot.GetActualIncomingDamage=function(_,n,kind)if kind==2 then return n*.75 else return n end end
 return s,e,a
end
test('trained Wyrms Wrath adds magical damage to reachable lane attacks',function()
 local s=wrathDK();local risk=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
 assert(risk.heroDamage==135,'two physical120 plus magical15,got '..risk.heroDamage)
end)
test('trained Wyrms Wrath also reaches original stationary TP admission',function()
 local s=wrathDK();assert(s.j.GetVisibleThreatBudget(s.bot,3,3).heroDamage==135)
end)

for _,value in ipairs({10,20,30,40})do
 test('Wyrms current API damage '..value..' retains magical type',function()
  local s,e,a=wrathDK();a.special.magic_damage=value
  assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120+value*1.5)
 end)
end
for _,case in ipairs({
 {'untrained',function(s,e,a)a.level=0;a.trained=false;a.GetSpecialValueFloat=function()error('untrained level read')end end},
 {'missing',function(s,e)e.abilities={}end},
 {'zero',function(s,e,a)a.special.magic_damage=0 end},
 {'negative',function(s,e,a)a.special.magic_damage=-10 end},
 {'infinite',function(s,e,a)a.special.magic_damage=math.huge end},
 {'NaN',function(s,e,a)a.special.magic_damage=0/0 end},
 {'broken',function(s,e)e.PassivesDisabled=function()return true end end},
 {'other owner',function(s,e)e.name='npc_dota_hero_axe' end},
})do
 test('Wyrms excludes '..case[1],function()
  local s,e,a=wrathDK();case[2](s,e,a)
  assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120)
 end)
end
test('Wyrms hidden attacker cannot expose passive level or special value',function()
 local s,e=wrathDK();e.visible=false;e.GetUnitName=function()error('hidden name')end;e.GetAbilityByName=function()error('hidden passive')end
 assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==0)
end)
test('Wyrms suspicious illusion never supplies a hero attack plan',function()
 local s,e=wrathDK();e.illusion=true;assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==0)
end)
test('Wyrms disarmed source cannot deal either component',function()
 local s,e=wrathDK();e.IsDisarmed=function()return true end
 assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==0)
end)
test('Wyrms zero physical base still retains magical attacks',function()
 local s,e=wrathDK();e.damage=0;assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==15)
end)
test('Wyrms physical armor and magic resistance are applied separately once',function()
 local s=wrathDK();s.bot.GetActualIncomingDamage=function(_,n,kind)if kind==2 then return n*.75 else return n*.5 end end
 assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==75)
end)
test('Wyrms magical immunity does not remove physical base',function()
 local s=wrathDK();s.bot.GetActualIncomingDamage=function(_,n,kind)if kind==2 then return 0 else return n end end
 assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==120)
end)
test('Wyrms magical attack component cannot inherit spell amplification',function()
 local s,e=wrathDK();e.GetSpellAmp=function()error('passive attack is not a cast')end
 assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==135)
end)
test('Wyrms only current special value controls the damage,not hardcoded rank',function()
 local s,e,a=wrathDK();a.special.magic_damage=17
 assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==145.5)
end)
test('Wyrms walk requiring longer than the whole horizon has no hit',function()
 local s,e=wrathDK();e.x=1300
 assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==0)
end)
test('Wyrms late contact counts only the one reachable release',function()
 local s,e=wrathDK();e.x=600
 assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroDamage==67.5)
end)
test('Wyrms control counterfactual shares original scheduled hit count',function()
 local s,e,a=wrathDK();s.bot.name='npc_dota_hero_skeleton_king'
 local risk=s.j.GetVisibleThreatBudget(s.bot,3,nil,true);local with=risk.heroObservations[e].controlBudget(.2,1.5)
 a.level=0;a.trained=false;local base=s.j.GetVisibleThreatBudget(s.bot,3,nil,true).heroObservations[e].controlBudget(.2,1.5)
 assert(base>0 and with==base/60*67.5)
end)
test('Wyrms alternate channel cast uses the same post-cast attack components',function()
 local s,e=wrathDK();e.mana=125
 local a=s.ability('shadow_shaman_shackles');a.GetAbilityDamage=function()return 200 end
 a.GetSpecialValueFloat=function(_,k)if k=='channel_time'then return 2.4 elseif k=='damage'then return 200 else return 0 end end
 a.GetChannelTime=function()return 2.4 end;a.GetCastPoint=function()return .3 end;a.GetCastRange=function()return 450 end;a.GetManaCost=function()return 125 end
 e.abilities[1]=a;local r=s.j.GetVisibleThreatBudget(s.bot,3,nil,true);assert(r.heroDamage==285,'150spell plus120physical plus15magical,got '..r.heroDamage)
end)
test('Wyrms lethal admission changes only when current passive is present',function()
 local s,e,a=wrathDK();s.bot.hp=130;assert(s.j.GetVisibleThreatBudget(s.bot,3,nil,true).lethal)
 a.level=0;a.trained=false;assert(not s.j.GetVisibleThreatBudget(s.bot,3,nil,true).lethal)
end)
test('Wyrms never reads private cooldown and cannot emit commands',function()
 local s,e,a=wrathDK();a.GetCooldownTimeRemaining=function()error('private cooldown')end
 local risk=s.j.GetVisibleThreatBudget(s.bot,3,nil,true);assert(risk.heroDamage==135 and #s.actions==0 and not s.cleared)
end)
for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('R297 safety: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'R297 safety regression')
