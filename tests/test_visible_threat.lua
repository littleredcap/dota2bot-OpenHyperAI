local function value(n) return function() return n end end
local no, yes = value(false), value(true)
local now, landingUnits = 277.6, {}
local env = setmetatable({
    DotaTime=function() return now end, GameTime=function() return now end, GetScriptDirectory=function() return 'bots' end,
    GetUnitToLocationDistance=function(e, p) return math.abs(e.x-p) end,
    GetUnitToUnitDistance=function(a, b) return math.abs(a.x-b.x) end,
    IsLocationVisible=yes, GetUnitList=function() return landingUnits end, UNIT_LIST_ENEMY_CREEPS=3,
    DAMAGE_TYPE_PHYSICAL=1, DAMAGE_TYPE_MAGICAL=2, DAMAGE_TYPE_PURE=4,
    ABILITY_BEHAVIOR_UNIT_TARGET=8, ABILITY_BEHAVIOR_POINT=16, ABILITY_TARGET_TEAM_ENEMY=2,
}, {__index=_G})
local threat = setfenv(assert(loadfile('bots/FunLib/visible_threat.lua')), env)()
local j = {IsValidHero=yes, IsSuspiciousIllusion=no, IsStunProjectileSpell=function(n)
        return n=='dragon_knight_dragon_tail' or n=='sniper_assassinate'
    end,
    GetFightHardControlRemaining=function(e) return e.disabled or 0 end,
    GetLocationToLocationDistance=function(a,b) return math.abs(a-b) end,
    Utils={AbilityBehaviorHasFlag=function(n,flag) return n==flag end}}
local bot = {GetLocation=value(0), IsMagicImmune=no, GetActualIncomingDamage=function(_, raw) return raw * 0.75 end,
    GetHealth=value(341), GetHealthRegen=value(4), x=0, WasRecentlyDamagedByAnyHero=no, HasModifier=no,
    GetNearbyCreeps=function() return {} end, GetNearbyTowers=function() return {} end}
local function caster(id, x, mana, range, cost, name)
    local ability={GetName=value(name), IsNull=no, IsTrained=yes, IsHidden=no, IsPassive=no,
        GetManaCost=value(cost), GetBehavior=value(8), GetTargetTeam=value(2), GetTargetFlags=value(0), GetCastRange=value(range),
        GetCastPoint=value(0.2), GetAOERadius=value(0), GetDamageType=value(2), GetAbilityDamage=value(70),
        GetSpecialValueFloat=value(0), GetSpecialValueInt=value(0), IsItem=no,
        GetCooldown=function() error('opponent cooldown queries are rejected by the client') end}
    local e={x=x,mana=mana,visible=true,GetPlayerID=value(id),CanBeSeen=function(self) return self.visible end,
        IsRooted=no,IsSilenced=no,IsCastingAbility=no,IsChanneling=no,IsUsingAbility=no,IsDisarmed=no,
        NumModifiers=function(self) return self.effect and 1 or 0 end,
        GetModifierName=function(self) return self.effect end,GetModifierRemainingDuration=function(self) return self.duration end,
        GetCurrentMovementSpeed=value(290),GetAttackDamage=value(62),GetSecondsPerAttack=value(1.5),
        GetAttackPoint=value(0.45), GetAttackSpeed=value(1), GetAttackRange=value(150),GetMana=function(self) return self.mana end,
        GetStunDuration=value(1.5), GetAbilityInSlot=function(_, slot) if slot==0 then return ability end end,
        GetCurrentActiveAbility=value(ability),GetEstimatedDamageToTarget=function(self, available, _, t, types)
            assert(available and t>0 and types==6);return self.magic or 40
        end}
    return e
end
local dk = caster(7,692,196,150,70,'dragon_knight_dragon_tail')
do
    local attacker = caster(7,100,0,150,70,'dragon_knight_dragon_tail')
    attacker.GetAttackPoint, attacker.GetAttackSpeed, attacker.GetSecondsPerAttack = value(0.5), value(2), value(0.85)
    local hit = bot:GetActualIncomingDamage(attacker:GetAttackDamage(), DAMAGE_TYPE_PHYSICAL or 1)
    assert(threat.Evaluate(j,bot,{attacker},0,0.30,false)==hit,
        'a fast visible attacker releases inside the window before its unscaled base attack point')
    assert(threat.Evaluate(j,bot,{attacker},0,1.10,false)==2*hit,
        'the next full interval is measured from the speed-adjusted first attack')
    attacker.GetAttackSpeed=value(200)
    assert(threat.Evaluate(j,bot,{attacker},0,0.30,false)==hit,
        'integer attack-speed observations use the same existing normalization')
    attacker.GetAttackSpeed,attacker.GetSecondsPerAttack=value(0.5),value(3.4)
    assert(threat.Evaluate(j,bot,{attacker},0,0.70,false)==0,
        'a slowed attacker cannot deal a first attack before its actual windup finishes')
    attacker.visible=false
    attacker.GetAttackSpeed=function() error('hidden attack speed is not public input') end
    assert(threat.Evaluate(j,bot,{attacker},0,1.6,false)==0)
end
do
    local range = 150
    local tail = dk:GetAbilityInSlot(0)
    tail.GetCastRange = function() return range end
    dk.GetAbilityByName = function() return tail end
    dk.HasModifier = function(self) return self.dragon end
    dk.IsFacingLocation = function(self) return self.facing end
    dk.GetExtrapolatedLocation = function(self) return self.future or self.x end
    dk.facing, dk.x, dk.future = true, 540, 430
    assert(not threat.ControlCue(j,dk,bot),'melee Dragon Tail cannot instantly threaten that position')
    range,dk.dragon=450,true
    assert(threat.ControlCue(j,dk,bot)=='spacing','actual ranged reach and continued advance trigger spacing')
    dk.future=dk.x
    assert(not threat.ControlCue(j,dk,bot),'form alone is not a cast or a pursuit')
    dk.x,dk.IsCastingAbility=470,yes
    assert(threat.ControlCue(j,dk,bot)=='windup','visible hostile control windup and plausible range')
    dk.facing=false
    assert(not threat.ControlCue(j,dk,bot),'facing away is not an imminent cast on this bot')
    dk.x,dk.IsCastingAbility=692,no
    tail.GetCastRange=value(150)
end
local enemies = {dk}
local f=assert(io.open('bots/FunLib/jmz_func.lua','rb'));local src=f:read('*a');f:close()
local a=assert(src:find('function J.GetVisibleThreatAt',1,true))
local b=assert(src:find('function J.IsLaningUnderPressure',a,true))
local c=assert(src:find('function J.IsSiegeSummon',1,true))
local d=assert(src:find('function J.GetOuterTowerThreat',c,true))
env.J,env.VisibleThreat=j,threat
setfenv(assert(loadstring(src:sub(a,b-1))),env)()
setfenv(assert(loadstring(src:sub(c,d-1))),env)()
do
    local first=assert(src:find('local function GetAttackSpeedMultiplier(',1,true))
    local last=assert(src:find('function J.GetCreepAttackActivityWillRealDamage(',first,true))
    local previousTiming,previousAttacking=j.GetAttackProDelayTime,j.IsAttacking
    setfenv(assert(loadstring(src:sub(first,last-1))),env)()
    j.IsAttacking=function(actor) return actor.attacking end
    local attacker=caster(27,100,0,150,70,'dragon_knight_dragon_tail')
    attacker.GetAttackPoint,attacker.GetAttackSpeed=value(.5),value(2)
    attacker.GetSecondsPerAttack=value(.85)
    attacker.GetLastAttackTime=value(now-1)
    attacker.GetAnimCycle=value(.4)
    attacker.GetAttackProjectileSpeed=value(0)
    attacker.GetAttackTarget=function() return attacker.target end
    attacker.attacking,attacker.target=true,bot
    local hit=bot:GetActualIncomingDamage(attacker:GetAttackDamage(),1)
    assert(threat.Evaluate(j,bot,{attacker},0,.10,false)==hit,
        'a real observed enemy swing with 0.05 seconds left is not restarted at its full 0.25-second windup')
    assert(threat.Evaluate(j,bot,{attacker},0,.92,false)==2*hit,
        'following attack intervals start from the actually committed first release')
    local oldSeen,oldHull=bot.CanBeSeen,bot.GetBoundingRadius
    bot.CanBeSeen,bot.GetBoundingRadius=yes,value(24)
    attacker.x,attacker.GetAttackRange,attacker.GetBoundingRadius=181,value(150),value(24)
    assert(select(2,j.GetAttackProDelayTime(attacker,bot,true))>0,
        'an actually committed swing within public native contact range has no fictitious approach time')
    assert(threat.Evaluate(j,bot,{attacker},0,.10,false)==hit,
        'the visible risk window includes an already committed attack outside base range but inside both public radii')
    attacker.x,attacker.GetBoundingRadius=100,nil
    bot.CanBeSeen,bot.GetBoundingRadius=oldSeen,oldHull
    attacker.target={}
    assert(threat.Evaluate(j,bot,{attacker},0,.10,false)==0,
        'an enemy committed to another unit cannot reuse that swing against this bot')
    attacker.target,attacker.attacking=bot,false
    assert(threat.Evaluate(j,bot,{attacker},0,.10,false)==0,
        'a stale target pointer without a current windup grants no early attack')
    attacker.visible=false
    attacker.GetAttackTarget=function() error('hidden target is not public input') end
    assert(threat.Evaluate(j,bot,{attacker},0,.10,false)==0)
    j.GetAttackProDelayTime,j.IsAttacking=previousTiming,previousAttacking
end
j.GetEnemiesNearLoc=function() return enemies end
j.GetLastSeenEnemiesNearLoc=function() return {} end
j.GetCreepAttackProjectileWillRealDamage=value(0)
j.GetHP=value(0.6)
j.GetModifierTime=function(unit) return unit.modifierTime or 0 end
j.IsInRange=function(a,b,gap) return math.abs(a.x-b.x)<=gap end
j.IsStunProjectileIncoming=no
assert(not j.CanStartTeleportHere(bot),'4:37: a nonlethal melee stun can arrive during the scroll')
bot.IsMagicImmune=yes
assert(j.CanStartTeleportHere(bot),'debuff immunity protects the channel against a non-piercing stun')
dk:GetAbilityInSlot(0).GetTargetFlags=value(16)
assert(not j.CanStartTeleportHere(bot),'keep respecting a control that pierces debuff immunity')
dk:GetAbilityInSlot(0).GetTargetFlags=value(0)
bot.IsMagicImmune=no
dk.mana=69
assert(j.CanStartTeleportHere(bot),'the same low-mana opponent can neither stun nor kill')
j.IsStunProjectileIncoming=yes
assert(not j.CanStartTeleportHere(bot),'a stun already in flight remains dangerous after the caster spent its mana')
j.IsStunProjectileIncoming=no
dk.mana,dk.x=196,1200
assert(j.CanStartTeleportHere(bot),'the control cannot reach before the channel finishes')
dk.x,dk.IsRooted=692,yes
dk.effect,dk.duration='modifier_rooted',4
assert(j.CanStartTeleportHere(bot),'an immobilized melee opponent cannot close the gap')
dk.IsRooted,dk.IsSilenced=no,yes
dk.effect='modifier_silence'
assert(j.CanStartTeleportHere(bot),'a silenced enemy cannot cast a stun')
dk.duration=0.3
assert(not j.CanStartTeleportHere(bot),'a short silence wears off before the enemy reaches stun range')
dk.IsSilenced,dk.GetStunDuration=no,value(0)
assert(not j.CanStartTeleportHere(bot),'a reachable named stun remains a threat despite a zero aggregate estimate')
dk.GetStunDuration,dk.IsUsingAbility=value(1.5),yes
assert(not j.CanStartTeleportHere(bot),'a visible, affordable control remains possible without teammate-only cooldown data')
do
    local other = caster(8, 850, 0, 700, 110, 'warlock_shadow_word')
    enemies = {dk, other}
    assert(not j.CanStartTeleportHere(bot), 'the reachable stun makes this channel unsafe')
    enemies = {other}
    j.GetLastSeenEnemiesNearLoc = function() return {dk:GetPlayerID()} end
    now = now + 0.9
    assert(not j.CanStartTeleportHere(bot), '7:52: keep the unsafe origin when only one of two contacts drops from sight')
    now = now + 1
    assert(not j.CanStartTeleportHere(bot), 'a rejected-request timer cannot expire still-fresh missing contact')
    j.GetLastSeenEnemiesNearLoc=function() return {} end
    assert(j.CanStartTeleportHere(bot), 'public contact expiry releases the channel without retaining an old denial')
    enemies, j.GetLastSeenEnemiesNearLoc = {dk}, function() return {} end
end
do
    local wandCharges, wandSlot = 1, 0
    local dk = caster(7, 790, 57, 225, 70, 'dragon_knight_dragon_tail')
    local wand = {IsNull=no, GetName=value('item_magic_wand'),
        GetCurrentCharges=function() return wandCharges end,
        GetSpecialValueInt=function(_,name) assert(name=='restore_per_charge'); return 15 end,
        IsFullyCastable=function() error('do not ask an enemy item for cooldown information') end}
    dk.GetItemInSlot=function(_,slot) if slot==wandSlot then return wand end end
    local prev, previousHit = enemies, bot.WasRecentlyDamagedByAnyHero
    enemies, bot.WasRecentlyDamagedByAnyHero = {dk}, yes
    local function allow()
        bot.ohaUnsafeChannel=nil
        return j.CanStartTeleportHere(bot)
    end
    assert(not allow(),'6:12: one visible Wand charge funds a reachable Dragon Tail before TP finishes')
    wandCharges=0
    assert(allow(),'keep the quiet escape with no visible charges')
    wandCharges,wandSlot=1,6
    assert(allow(),'a visible Wand in the backpack is not an immediate refill')
    wandSlot,dk.mana=0,54
    assert(allow(),'one charge cannot fund a farther mana shortfall')
    wandCharges,dk.mana=5,0
    assert(not allow(),'one activation consumes all five visible Wand charges and can fund the control')
    wandCharges,dk.mana=4,0
    assert(allow(),'four visible charges cannot pay the same seventy-mana control')
    local firstItem=dk.GetItemInSlot
    local secondWand={IsNull=no,GetName=value('item_magic_stick'),GetCurrentCharges=value(5),
        GetSpecialValueInt=value(15),IsFullyCastable=function() error('private enemy readiness') end}
    wandCharges=1
    dk.GetItemInSlot=function(unit,slot) if slot==1 then return secondWand end;return firstItem(unit,slot) end
    assert(not allow(),'the strongest single visible activation is used regardless of inventory order')
    dk.GetItemInSlot=firstItem
    wandCharges=1
    dk.mana,dk.x=57,1250
    assert(allow(),'the affordable control must be able to reach the stationary channel')
    dk.x,dk.visible=790,false
    assert(allow(),'do not use fogged inventory, mana or position')
    dk.visible,bot.IsMagicImmune=true,yes
    assert(allow(),'a non-piercing funded stun does not stop a protected escape')
    enemies,bot.WasRecentlyDamagedByAnyHero,bot.IsMagicImmune=prev,previousHit,no
end

do
    local sniper = caster(10, 2120, 700, 3000, 175, 'sniper_assassinate')
    sniper:GetAbilityInSlot(0).GetCastPoint = value(2)
    j.GetEnemiesNearLoc = function(point, radius)
        assert(point == bot:GetLocation())
        return radius >= sniper.x and {sniper} or {}
    end
    assert(not j.CanStartTeleportHere(bot),'24:43: a visible long-range interrupt outside the nearby-hero cap')
    sniper.mana = 40
    assert(j.CanStartTeleportHere(bot),'out of mana, the distant sniper cannot interrupt')
    sniper.visible = false
    bot.HasModifier = function(_, name) return name == 'modifier_sniper_assassinate' end
    assert(not j.CanStartTeleportHere(bot),'a visible lock-on already marks the channel origin as dangerous')
    bot.HasModifier, j.GetEnemiesNearLoc = no, function() return enemies end
end
do
    local sniper = caster(10, 591, 0, 3000, 175, 'sniper_assassinate')
    sniper.GetAttackRange, sniper.GetAttackDamage, sniper.GetSecondsPerAttack = value(550), value(86), value(1.4)
    local currentHP, maxFraction, regen = bot.GetHealth, j.GetHP, bot.GetHealthRegen
    bot.GetHealth, j.GetHP, bot.GetHealthRegen = value(145), value(145 / 780), value(0)
    bot.WasRecentlyDamagedByAnyHero = yes
    j.GetEnemiesNearLoc = function() return {sniper} end
    assert(not j.CanStartTeleportHere(bot), '5:03: a critical hero needs margin against a single reachable attacker')
    bot.WasRecentlyDamagedByAnyHero = no
    assert(j.CanStartTeleportHere(bot), 'the extra margin is limited to a recent chase')
    bot.ohaUnsafeChannel = nil
    bot.GetHealth, j.GetHP, bot.GetHealthRegen = currentHP, maxFraction, regen
    j.GetEnemiesNearLoc = function() return enemies end
end
do
    local sniper = caster(10, 681, 0, 3000, 175, 'sniper_assassinate')
    sniper.GetAttackRange, sniper.GetAttackDamage, sniper.GetSecondsPerAttack = value(550), value(100), value(1.2)
    sniper.GetTeam, sniper.IsNull = value(3), no
    local oldHealth, oldFraction, oldRegen, oldTeam = bot.GetHealth, j.GetHP, bot.GetHealthRegen, bot.GetTeam
    bot.GetHealth, j.GetHP, bot.GetHealthRegen, bot.GetTeam = value(250), value(250 / 780), value(4), value(2)
    bot.WasRecentlyDamagedByAnyHero = yes
    j.GetEnemiesNearLoc = function() return {sniper} end
    local zone = {location=210, radius=400, caster=sniper, ability={IsNull=no, GetName=value('sniper_shrapnel')}}
    env.GetAvoidanceZones = function() return {zone} end
    assert(not j.CanStartTeleportHere(bot), '5:15: a visible damaging zone and ranged pursuit make the channel lethal')
    env.IsLocationVisible = function(point) return point ~= 210 end
    assert(j.CanStartTeleportHere(bot), 'an unobserved new damage zone cannot change the decision')
    env.IsLocationVisible, env.GetAvoidanceZones = yes, nil
    bot.HasModifier = function(_, name) return name == 'modifier_sniper_shrapnel_slow' end
    assert(not j.CanStartTeleportHere(bot), 'current damage still counts when the zone center is unobserved')
    bot.HasModifier, bot.WasRecentlyDamagedByAnyHero, bot.ohaUnsafeChannel = no, no, nil
    bot.GetHealth, j.GetHP, bot.GetHealthRegen, bot.GetTeam = oldHealth, oldFraction, oldRegen, oldTeam
    j.GetEnemiesNearLoc = function() return enemies end
end
now=now+6;dk.IsUsingAbility=no
local wl=caster(8,854,347,700,110,'warlock_shadow_word')
dk.x,dk.magic,wl.magic=572,75,170
enemies={dk,wl}
local damage,_,contacts=j.GetVisibleThreatAt(bot,enemies,0,4)
assert(damage>=334 and contacts==2,'at the exposed wave two visible opponents can exhaust 334 HP')
dk.mana,wl.mana=0,0
assert(j.GetVisibleThreatAt(bot,enemies,0,4)<334,'out-of-mana opponents still contribute their reachable physical hits')
do
    local oldX,oldY=dk.x,wl.x
    dk.x,wl.x=324,598
    wl.GetAttackRange=value(500)
    dk.GetAttackDamage,wl.GetAttackDamage=value(50),value(50)
    bot.GetHealth,bot.GetHealthRegen,j.GetHP=value(162),value(0),value(162/890)
    assert(not j.CanStartTeleportHere(bot),'a critical hero cannot channel through two reachable attackers on a narrow damage margin')
    enemies={}
    j.GetCreepAttackProjectileWillRealDamage=value(170)
    assert(not j.CanStartTeleportHere(bot),'already released lethal shots remain even when no hero is in sight')
    j.GetCreepAttackProjectileWillRealDamage=value(0)
    assert(not j.CanStartTeleportHere(bot),'a recent dangerous attacker slipping out of sight does not make the same position safe')
    now=now+2
    assert(j.CanStartTeleportHere(bot),'allow a cleared escape point after brief lost contact')
    bot.WasRecentlyDamagedByAnyHero = yes
    j.GetLastSeenEnemiesNearLoc = function() return {8} end
    assert(not j.CanStartTeleportHere(bot),'a critical hero leaves the nearby last-seen chase position before channeling')
    j.GetLastSeenEnemiesNearLoc = function() return {} end
    assert(j.CanStartTeleportHere(bot),'the same critical hero may channel after moving away from the chase')
    enemies={dk}
    dk.x, dk.GetAttackDamage = 140, value(94)
    j.GetHP = value(162 / 600)
    bot.WasRecentlyDamagedByAnyHero = yes
    bot.HasModifier = function(_, name) return name == 'modifier_warlock_fatal_bonds' end
    assert(not j.CanStartTeleportHere(bot),'reserve health for ongoing shared damage even when the enemy is out of mana')
    bot.HasModifier = no
    assert(j.CanStartTeleportHere(bot),'allow the same nonlethal channel after the link wears off')
    bot.WasRecentlyDamagedByAnyHero = no
    enemies={}
    now = now + 2
    bot.HasModifier = function(_, name) return name == 'modifier_skeleton_king_reincarnation_scepter_active' end
    bot.modifierTime = 1.87
    assert(not j.CanStartTeleportHere(bot),'the wraith form ends before the scroll can finish')
    bot.modifierTime = 4.0
    assert(j.CanStartTeleportHere(bot),'a long enough wraith window still permits a safe channel')
    bot.HasModifier = function(_, name) return name == 'modifier_item_urn_damage' end
    bot.GetHealth = value(55)
    assert(not j.CanStartTeleportHere(bot),'an already active urn can kill during the channel without a hero in sight')
    bot.GetHealth, j.GetHP = value(73), value(73 / 1470)
    bot.modifierTime = 2
    bot.HasModifier = function(_, name) return name == 'modifier_dragon_knight_corrosive_breath_dot' end
    bot.WasRecentlyDamagedByAnyHero = yes
    j.GetLastSeenEnemiesNearLoc = function(_, radius) return radius >= 1156 and {10} or {} end
    assert(not j.CanStartTeleportHere(bot),'16:38: active corrosion and a recently seen pursuer make critical HP unsafe')
    j.GetLastSeenEnemiesNearLoc = function() return {} end
    assert(j.CanStartTeleportHere(bot),'corrosion alone is survivable after reaching a cleared point')
    bot.GetHealth = value(28)
    assert(not j.CanStartTeleportHere(bot),'remaining corrosion alone can be lethal in the channel window')
    j.GetHP, bot.WasRecentlyDamagedByAnyHero = value(162 / 890), no
    bot.GetHealth = value(162)
    bot.HasModifier = no
    local golem={x=140,CanBeSeen=yes,IsAlive=yes,IsDisarmed=no,GetAttackTarget=value(bot),
        GetAttackRange=value(150),GetSecondsPerAttack=value(1.4),GetAttackProjectileSpeed=value(0),
        GetLastAttackTime=value(now-1),GetAttackDamage=value(120),GetCurrentMovementSpeed=value(310),
        GetUnitName=value('npc_dota_warlock_golem')}
    now=now+2
    bot.GetNearbyCreeps=value({golem})
    assert(not j.CanStartTeleportHere(bot),'a visible golem hitting the caster can kill during the scroll')
    golem.GetAttackTarget=no
    assert(j.CanStartTeleportHere(bot),'a golem fighting someone else does not add immediate focused damage')
    golem.GetAttackTarget, golem.x = value(bot), 315
    assert(not j.CanStartTeleportHere(bot),'a pursuing summon can walk into reach before the scroll finishes')
    golem.GetAttackTarget, golem.x = no, 140
    landingUnits = {golem}
    assert(not j.CanLandByTeleport(bot,0),'do not land a low-health responder beside the visible summon attacking the tower')
    assert(j.CanLandByTeleport(bot,1300),'a clear position farther behind the tower stays available')
    golem.GetAttackTarget,golem.CanBeSeen=value(bot),no
    assert(j.CanStartTeleportHere(bot),'do not count nonhero attacks using hidden units')
    assert(j.CanLandByTeleport(bot,0),'do not read a hidden summon at the landing point')
    bot.GetNearbyCreeps=function() return {} end
    golem.GetAttackTarget, golem.CanBeSeen, golem.x = no, yes, 290
    golem.GetExtrapolatedLocation = value(100)
    bot.WasRecentlyDamagedByAnyHero = yes
    assert(not j.CanStartTeleportHere(bot),'a visible closing summon can reach an injured caster without an attack target yet')
    bot.WasRecentlyDamagedByAnyHero = no
    bot.HasModifier = function(_, name) return name == 'modifier_warlock_golem_permanent_immolation_debuff' end
    assert(not j.CanStartTeleportHere(bot),'the same lethal summon prevents a scroll when only the summon dealt damage')
    bot.HasModifier = no
    golem.GetExtrapolatedLocation, bot.WasRecentlyDamagedByAnyHero = value(410), no
    assert(j.CanStartTeleportHere(bot),'a departing summon is not an immediate threat')
    local shaman=caster(9,591,280,400,130,'shadow_shaman_shackles')
    enemies={shaman}
    assert(not j.CanStartTeleportHere(bot),'a visible shaman can step into Shackles range during the channel')
    enemies={dk,wl}
    dk.x,wl.x,wl.GetAttackRange=oldX,oldY,value(150)
    dk.GetAttackDamage,wl.GetAttackDamage=value(62),value(62)
    bot.GetHealth,bot.GetHealthRegen,j.GetHP=value(341),value(4),value(0.6)
end

do
    local unit=caster(19,100,200,500,70,'physical_active')
    local spell=unit:GetAbilityInSlot(0)
    spell.GetDamageType=value(1)
    spell.GetAbilityDamage=function() error('enemy-only damage handle unavailable') end
    unit.GetEstimatedDamageToTarget=function(_, _, _, _, kind) return kind==1 and 240 or 0 end
    assert(j.GetVisibleThreatAt(bot,{unit},0,3)==240,'use the allowed estimate for visible physical spells')
end
dk.visible,wl.visible=false,false
assert(j.GetVisibleThreatAt(bot,enemies,0,4)==0,'no enemy combat information from fog')
dk.visible,wl.visible,dk.mana,wl.mana,dk.magic,wl.magic=true,true,200,350,200,240
dk.GetTeam,bot.GetTeam=value(3),value(2)
dk.GetLocation=function(self) return self.x end
bot.GetAttackRange=value(150)
j.IsGoingOnSomeone,j.IsChasingTarget=yes,yes
j.VectorTowards=function(origin, dest, step) return origin+step end
env.GetUnitToUnitDistance=function(_, target) return target.x end
j.GetEnemiesNearLoc=function(point) assert(point==422);return {dk,wl} end
assert(j.IsLethalChaseStep(bot,dk),'do not continue following a target into lethal visible spell ranges')
dk.mana,wl.mana=0,0
assert(not j.IsLethalChaseStep(bot,dk),'the same route remains available when the visible attackers lack mana')
dk.x=120
assert(not j.IsLethalChaseStep(bot,dk),'a hit already in range is not a chase into new ground')

do
    local priorChase,priorMoving,priorRunning,priorValid=j.IsChasingTarget,j.IsMoving,j.IsRunning,j.IsValid
    local function code(first,last)
        local at=assert(src:find(first,1,true));return src:sub(at,assert(src:find(last,at+#first,true))-1)
    end
    setfenv(assert(loadstring(code('function J.IsMoving(', 'function J.IsAttacking(')
        ..code('function J.IsChasingTarget(', 'function J.IsRealInvisible('))),env)()
    local moving,facing=true,true
    bot.IsAlive=yes;bot.GetCurrentMovementSpeed=value(300)
    bot.GetExtrapolatedLocation=function()return moving and 180 or 0 end
    bot.GetAnimActivity=function()return moving and 1 or 0 end
    bot.IsFacingLocation=function()return facing end
    dk.IsAlive=yes;dk.GetAnimActivity=value(0);dk.IsFacingLocation=yes
    env.ACTIVITY_RUN=1
    j.IsValid=function(unit)return unit~=nil end
    dk.x,dk.mana,dk.magic=572,200,800
    j.GetEnemiesNearLoc=function(point)assert(point==422);return {dk,wl}end
    assert(not j.IsChasingTarget(bot,dk) and j.IsMoving(bot),
        'actual movement can approach a stationary counterattacker without a running chase pair')
    assert(j.IsLethalChaseStep(bot,dk),
        'a forward attack step into lethal visible counterattacks must not require the target to flee')
    dk.GetAnimActivity=value(1);dk.IsFacingLocation=no
    j.GetEnemiesNearLoc=function(point)assert(point==422);return {dk}end
    assert(j.IsChasingTarget(bot,dk) and j.IsLethalChaseStep(bot,dk),
        'one visible lethal opponent must not be excluded from the same projected-step veto')
    dk.GetAnimActivity=value(0);dk.mana=0
    assert(not j.IsLethalChaseStep(bot,dk),'the same forward step remains available when visible mana cannot fund the lethal spell')
    dk.mana=200;moving=false
    assert(not j.IsLethalChaseStep(bot,dk),'a stationary actor does not invent a new approach step')
    moving,facing=true,false
    assert(not j.IsLethalChaseStep(bot,dk),'movement away from the target is not vetoed as an approach')
    facing=true;dk.visible=false
    local location=dk.GetLocation;dk.GetLocation=function()error('hidden target geometry read')end
    assert(not j.IsLethalChaseStep(bot,dk),'hidden target geometry cannot create a projected lethal step')
    dk.GetLocation,dk.visible=location,true
    local file=assert(io.open('bots/mode_retreat_generic.lua','rb'));local retreat=file:read('*a');file:close()
    local at=assert(retreat:find('    if botTarget and not bot:IsChanneling() and J.IsLethalChaseStep',1,true))
    local finish=assert(retreat:find('    if #nEnemyHeroes > 0',at,true))
    env.bot,env.botTarget,env.BOT_MODE_DESIRE_ABSOLUTE=bot,dk,1
    bot.IsChanneling=no
    local bid=setfenv(assert(loadstring('return function() '..retreat:sub(at,finish-1)..' return 0 end')),env)()
    assert(bid()>1 and bot.ohaReinforcementRetreatAt==env.DotaTime(),
        'the actual retreat entry receives the projected lethal advance through its existing priority')
    bot.IsChanneling=yes
    assert(bid()==0,'the projected-step consumer preserves an actual channel')
    bot.IsChanneling=no
    j.IsChasingTarget,j.IsMoving,j.IsRunning,j.IsValid=priorChase,priorMoving,priorRunning,priorValid
    dk.x,dk.mana,dk.magic=120,0,200
end

do
    local unit=caster(31,200,200,500,70,'dragon_knight_dragon_tail')
    unit.IsDisarmed=yes
    local calls={}
    unit.GetEstimatedDamageToTarget=function(_, available, target, window, kind)
        assert(available and target==bot and window>0)
        calls[#calls+1]={window=window,kind=kind}
        return 0
    end
    local damage,control,count=threat.Evaluate(j,bot,{unit},0,1.6,true,false)
    local plainCalls=#calls
    local evidence={}
    local observedDamage,observedControl,observedCount=threat.Evaluate(j,bot,{unit},0,1.6,true,false,evidence)
    assert(damage==observedDamage and control==observedControl and count==observedCount,
        'optional evidence must not change the three threat results')
    assert(plainCalls==1 and #calls==2 and calls[1].window==calls[2].window and calls[1].kind==calls[2].kind,
        'optional evidence must not add or change an estimate API invocation')
    local row=assert(evidence[unit])
    assert(row.physical==0 and row.physicalBase==0 and row.estimate==0
        and row.estimateWindow==calls[2].window and row.available==1.6,
        'breakdown exposes calculated channels and actual magic-estimate window, including a returned zero')
    assert(control and damage==0 and row.physicalEstimateWindow==nil,
        'returned zero plus affordable control is evidence, never a zero-risk guarantee')

    unit:GetAbilityInSlot(0).GetDamageType=value(1)
    unit.GetEstimatedDamageToTarget=function(_, _, _, window, kind)
        calls[#calls+1]={window=window,kind=kind}
        return kind==1 and 123 or 0
    end
    calls={}
    local first,stop,contacts=threat.Evaluate(j,bot,{unit},0,1.6,true,false)
    local baseMagic,basePhysical=calls[1],calls[2]
    evidence={}
    local second,stopAgain,contactsAgain=threat.Evaluate(j,bot,{unit},0,1.6,true,false,evidence)
    row=evidence[unit]
    assert(first==second and stop==stopAgain and contacts==contactsAgain and #calls==4,
        'a physical spell keeps identical output and two API calls per evaluation')
    assert(row.physical==123 and row.physicalBase==0 and row.physicalEstimate==123
        and row.estimateWindow==baseMagic.window and row.physicalEstimateWindow==basePhysical.window
        and calls[3].kind==baseMagic.kind and calls[4].kind==basePhysical.kind,
        'physical estimate evidence records the existing result and exact invocation windows')

    unit.mana=0
    unit.GetEstimatedDamageToTarget=function() error('unavailable spell must not gain an evidence-only API call') end
    evidence={}
    local noDamage,noControl,noContacts=threat.Evaluate(j,bot,{unit},0,1.6,true,false,evidence)
    row=evidence[unit]
    assert(noDamage==0 and not noControl and noContacts==0 and row.estimate==0
        and row.estimateWindow==nil and row.physicalEstimateWindow==nil and row.physicalEstimate==nil,
        'no estimate call is distinct from an API call that returned zero')
    unit.visible=false
    evidence={}
    threat.Evaluate(j,bot,{unit},0,1.6,true,false,evidence)
    assert(next(evidence)==nil,'optional evidence never reads or fabricates hidden enemy estimates')
end
do
    local attacker=caster(39,100,0,150,70,'dragon_knight_dragon_tail')
    attacker.GetLastAttackTime=value(now-.1)
    attacker.GetSecondsPerAttack=value(1.5)
    local hit=bot:GetActualIncomingDamage(attacker:GetAttackDamage(),1)
    assert(threat.Evaluate(j,bot,{attacker},0,.5,false)==0,
        'a visible enemy that just released cannot restart a new attack at its base windup')
    assert(threat.Evaluate(j,bot,{attacker},0,1.41,false)==hit
        and threat.Evaluate(j,bot,{attacker},0,2.91,false)==2*hit,
        'future releases start at the public remaining attack interval')
    attacker.x=440
    assert(threat.Evaluate(j,bot,{attacker},0,1.5,false)==hit,
        'walking into reach overlaps the recovery rather than adding a second cooldown')
    attacker.x,attacker.disabled=100,.7
    assert(threat.Evaluate(j,bot,{attacker},0,1.3,false)==0
        and threat.Evaluate(j,bot,{attacker},0,1.45,false)==hit,
        'existing disable time overlaps recovery without making the next release earlier')
    attacker.disabled=0
    for _,last in ipairs({now+1,math.huge,0/0,'unknown'}) do
        attacker.GetLastAttackTime=value(last)
        assert(threat.Evaluate(j,bot,{attacker},0,.5,false)==hit,
            'unknown or incompatible release clocks retain the conservative original estimate')
    end
    attacker.GetLastAttackTime=function() error('unavailable public release clock') end
    assert(threat.Evaluate(j,bot,{attacker},0,.5,false)==hit,
        'an optional release getter failure cannot break the risk decision')
    attacker.visible=false
    assert(threat.Evaluate(j,bot,{attacker},0,.5,false)==0,
        'a hidden release clock must never be read')
end

do
    local a=assert(src:find('local function GetNonHeroDamageAt(',1,true))
    local b=assert(src:find('-- SUPPORT-ADVANCE owns qualification',a,true))
    local damageAt=setfenv(assert(loadstring(src:sub(a,b-1)..'\nreturn GetNonHeroDamageAt')),env)()
    local unit={x=100,CanBeSeen=yes,IsAlive=yes,IsDisarmed=no,IsRooted=no,
        GetAttackTarget=value(bot),GetAttackRange=value(150),GetSecondsPerAttack=value(.85),
        GetAttackPoint=value(.5),GetAttackSpeed=value(2),GetLastAttackTime=value(now-5),
        GetAttackProjectileSpeed=value(0),GetAttackDamage=value(80),GetCurrentMovementSpeed=value(310)}
    local hit=bot:GetActualIncomingDamage(80,1)
    assert(damageAt(bot,{unit},0,.3,{},false,false)==hit,
        'a fast focused nonhero releases before its unscaled base point')
    unit.GetAttackSpeed=value(200)
    assert(damageAt(bot,{unit},0,.3,{},false,false)==hit,'nonhero integer attack speed uses the same conversion')
    unit.GetAttackSpeed,unit.GetSecondsPerAttack=value(.5),value(3.4)
    assert(damageAt(bot,{unit},0,.7,{},false,false)==0,'a slowed nonhero cannot release before its real windup')
    unit.GetAttackSpeed=function() error('optional nonhero speed missing') end
    assert(damageAt(bot,{unit},0,.7,{},false,false)==hit,'unknown nonhero speed preserves the old base-point estimate')
    unit.CanBeSeen=no
    assert(damageAt(bot,{unit},0,.7,{},false,false)==0,'hidden nonhero speed is not public input')
end

print('PASS: visible mana, available control, cast time, movement and damage at a proposed position')
