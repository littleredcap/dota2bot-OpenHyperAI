-- Strict engine observations for the actual imported common/Roam code.
-- Missing methods fail instead of silently turning unknown inputs into zero.
return function(initialHero)
    local root=os.getenv("COMPAT_BOTS") or "bots"
    local s={clock=100,game=300,nearby={},allies={},projectiles={},radiusReads={}}
    s.actions={}
    local function unit(v)
        v=v or {};local u={v=v}
        local getters={GetHealth={'hp',40},GetMaxHealth={'maxhp',550},GetHealthRegen={'regen',0},
            GetAttackRange={'range',150},GetAttackPoint={'point',.5},GetAttackSpeed={'speed',1},
            GetAttackProjectileSpeed={'projectileSpeed',900},GetCurrentMovementSpeed={'move',300},
            GetSecondsPerAttack={'interval',1.7},GetLastAttackTime={'last',0},GetAnimActivity={'activity',0},
            GetAnimCycle={'cycle',0},GetAttackDamage={'damage',50},GetTeam={'team',2},
            GetUnitName={'name','npc_dota_creep_badguys_melee'},GetLevel={'level',3},
            GetPrimaryAttribute={'attribute',0},GetPlayerID={'pid',0},GetActiveMode={'mode',1}}
        for method,pair in pairs(getters)do
            local k,default=pair[1],pair[2];u[method]=function()local x=v[k];if x==nil then return default end;return x end
        end
        function u:GetBoundingRadius()local x=v.boundRadius;if x==nil then return 16 end;return x end
        function u:GetLocation()return {x=v.x or 0,y=v.y or 0}end
        function u:IsAlive()return v.dead~=true end
        function u:CanBeSeen()return v.hidden~=true end
        function u:IsNull()return false end
        function u:IsHero()return v.hero==true end
        function u:IsBuilding()return v.building==true end
        function u:IsBot()return v.human~=true end
        function u:IsIllusion()return v.illusion==true end
        function u:IsInvulnerable()return v.invulnerable==true end
        function u:IsAttackImmune()return v.immune==true end
        function u:IsCourier()return false end
        function u:IsTower()return v.tower==true end
        function u:IsUsingAbility()return v.using==true end
        function u:IsCastingAbility()return v.casting==true end
        function u:IsChanneling()return v.channel==true end
        function u:IsStunned()return v.stunned==true end
        function u:IsDisarmed()return v.disarmed==true end
        function u:IsHexed()return v.hexed==true end
        function u:IsNightmared()return v.nightmared==true end
        function u:IsRooted()return v.rooted==true end
        function u:IsInvisible()return v.invisible==true end
        function u:NumQueuedActions()return v.queued or 0 end
        function u:GetCurrentActionType()return v.action or 0 end
        function u:DistanceFromFountain()return v.fountain or 0 end
        function u:GetAssignedLane()return v.lane or 0 end
        function u:GetAbilityByName()return {IsInAbilityPhase=function()return false end,IsFullyCastable=function()return false end,GetCooldownTimeRemaining=function()return 999 end}end
        function u:SetTarget(target)v.target=target;s.actions[#s.actions+1]={'target',target}end
        function u:Action_AttackUnit(target,once)s.actions[#s.actions+1]={'attack',target,once}end
        function u:Action_ClearActions(stop)s.actions[#s.actions+1]={'clear',stop}end
        function u:HasModifier(name)return v.modifiers and v.modifiers[name]or false end
        function u:GetAttackTarget()return v.attackTarget end
        function u:GetTarget()return v.target end
        function u:GetActualIncomingDamage(dmg)return dmg*(v.multiplier or 1)end
        function u:GetIncomingTrackingProjectiles()return v.projectiles or {}end
        function u:GetNearbyLaneCreeps(radius,enemy)
            s.radiusReads[#s.radiusReads+1]=radius
            return enemy and s.nearby or s.friendly or {}
        end
        function u:GetNearbyHeroes(_,enemy)return enemy and s.enemies or s.allies end
        function u:GetNearbyTowers()return s.towers or {}end
        function u:GetNearbyCreeps()return s.attackers or {}end
        function u:GetNearbyNeutralCreeps()return s.neutrals or {}end
        function u:GetAbilityInSlot()return nil end
        function u:GetCurrentActiveAbility()return nil end
        function u:NumModifiers()
            v.modifierNames={};for name in pairs(v.modifiers or {})do v.modifierNames[#v.modifierNames+1]=name end
            table.sort(v.modifierNames);return #v.modifierNames
        end
        function u:GetModifierName(i)return v.modifierNames[i+1]end
        function u:GetModifierRemainingDuration(i)return (v.modifierDurations or {})[self:GetModifierName(i)] or -1 end
        function u:GetSpellAmp()return 0 end
        function u:Action_MoveToLocation(loc)s.actions[#s.actions+1]={'move',loc}end
        function u:WasRecentlyDamagedByAnyHero()return v.recentDamage==true end
        function u:WasRecentlyDamagedByTower(age)return v.towerAge~=nil and v.towerAge<=age end
        function u:FindItemSlot(name)return v.items and v.items[name]or -1 end
        function u:GetItemSlotType(slot)return slot>=0 and 0 or -1 end
        return u
    end
    s.unit=unit;s.bot=unit{hero=true,name=initialHero or 'npc_dota_hero_skeleton_king',pid=0}
    local function dist(a,b)local x,y=a:GetLocation(),b:GetLocation();return math.sqrt((x.x-y.x)^2+(x.y-y.y)^2)end
    local e=setmetatable({GetBot=function()return s.bot end,GetScriptDirectory=function()return root end,
        GetTeam=function()return 2 end,GetOpposingTeam=function()return 3 end,GetTeamPlayers=function()return {}end,
        DotaTime=function()return s.clock end,GameTime=function()return s.game end,
        GetGameMode=function()return 1 end,GetUnitList=function(k)return k==2 and s.enemies or(k==1 and s.allies or {})end,Vector=function(x,y,z)return {x=x,y=y,z=z}end,
        IsHeroAlive=function()return true end,GetHeroLevel=function()return 3 end,UNIT_LIST_ENEMY_HEROES=2,UNIT_LIST_ALLIED_HEROES=1,
        GetUnitToUnitDistance=dist,GetUnitToLocationDistance=function(a,b)local x=a:GetLocation();return math.sqrt((x.x-b.x)^2+(x.y-b.y)^2)end,
        DAMAGE_TYPE_PHYSICAL=1,ATTRIBUTE_INTELLECT=2,ITEM_SLOT_TYPE_MAIN=0,
        BOT_MODE_NONE=0,BOT_MODE_LANING=1,BOT_MODE_RETREAT=2,BOT_MODE_ATTACK=3,
        BOT_ACTION_TYPE_DELAY=99,BOT_MODE_DESIRE_NONE=0,BOT_MODE_DESIRE_ABSOLUTE=1,
        BOT_MODE_DESIRE_VERYHIGH=.9,GAMEMODE_1V1MID=21,print=function()end}, {__index=_G})
    e.GetLinearProjectiles=function()return s.linear or {}end
    e._G=e
    e.require=function()return {}end
    s.enemies={}
    s.j=setfenv(assert(loadfile(root..'/FunLib/jmz_func.lua')),e)()
    s.j.Role.IsPvNMode=function()return false end
    e.require=function(path)
        assert(path==root..'/FunLib/jmz_func',path);return s.j
    end
    setfenv(assert(loadfile(root..'/mode_team_roam_generic.lua')),e)()
    s.roam={GetDesire=e.GetDesire,Think=e.Think,OnStart=e.OnStart,OnEnd=e.OnEnd}
    for i=1,100 do
        local name,value=debug.getupvalue(s.roam.GetDesire,i)
        if not name then break end
        if name=='X'then s.x=value end
    end
    assert(s.x,'actual reference target picker must be reachable from GetDesire')
    s.env=e
    return s
end
