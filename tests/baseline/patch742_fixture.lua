local data = dofile('tests/baseline/patch742_data.lua')
local flags = {NO_TARGET=4,UNIT_TARGET=8,POINT=16,NOT_LEARNABLE=64,PASSIVE=2,HIDDEN=1}
return function(hero, choice, outfit)
    local root = os.getenv('COMPAT_BOTS') or 'bots'
    local s={hero=hero,actions={},kills={},nearby={},allies={},items={},clock=100,going=false,retreat=false}
    local function vec(x,y) return {x=x,y=y or 0,z=0} end
    local function distance(a,b) local x,y=a:GetLocation(),b:GetLocation();return math.sqrt((x.x-y.x)^2+(x.y-y.y)^2)end
    local function value(raw,level)
        if type(raw)=='table' then raw=raw.value end
        if raw==nil then return 0 end
        local values={};for n in tostring(raw):gmatch('[^ ]+')do values[#values+1]=tonumber(n) or 0 end
        return values[math.max(1,math.min(level,#values))] or 0
    end
    local function ability(name)
        local d=data.abilities[name]or {};local level=name:find('special_bonus_',1,true)==1 and 0 or 1
        local a={name=name,d=d,level=level,castable=false,trained=false}
        function a:GetName()return name end
        function a:GetLevel()return self.level end
        function a:GetMaxLevel()return tonumber(d.MaxLevel)or(d.AbilityType=='ABILITY_TYPE_ULTIMATE'and 3 or 4)end
        function a:GetBehavior()
            local n=0;for k,bit in pairs(flags)do if (d.AbilityBehavior or ''):find('DOTA_ABILITY_BEHAVIOR_'..k,1,true)then n=n+bit end end
            return n
        end
        function a:GetTargetType()return 3 end
        function a:GetTargetTeam()
            local team=d.AbilityUnitTargetTeam or ''
            if team:find('BOTH',1,true)then return 3 end
            if team:find('FRIENDLY',1,true)then return 1 end
            if team:find('ENEMY',1,true)then return 2 end
            return 0
        end
        function a:GetDamageType()
            local kind=d.AbilityUnitDamageType or ''
            return kind:find('PHYSICAL',1,true)and 1 or(kind:find('PURE',1,true)and 4 or 2)
        end
        function a:IsPassive()return (d.AbilityBehavior or ''):find('PASSIVE',1,true)~=nil end
        function a:IsTalent()return name:find('special_bonus_',1,true)==1 end
        function a:IsHidden()return self.hidden==true end
        function a:IsTrained()return self.trained or self.level>0 end
        function a:IsFullyCastable()return self.castable end
        function a:IsInAbilityPhase()return self.phase==true end
        function a:CanAbilityBeUpgraded()return self.upgrade==true end
        function a:GetSpecialValueFloat(k)
            local raw=(d.AbilityValues or {})[k] or d[k]
            local n=value(raw,self.level)
            if self.special and self.special[k]~=nil then return self.special[k] end
            if type(raw)=='table'then
                for bonus,v in pairs(raw)do
                    local enabled=bonus=='special_bonus_scepter'and s.scepter or(s.abilities[bonus]and s.abilities[bonus].trained)
                    if enabled and type(v)=='string'then
                        if v:sub(1,1)=='='then n=value(v:sub(2),self.level)
                        elseif v:sub(1,1)=='+'or v:sub(1,1)=='-'then n=n+value(v,self.level)end
                    end
                end
            end
            return n
        end
        function a:GetSpecialValueInt(k)local n=self:GetSpecialValueFloat(k);return n<0 and math.ceil(n)or math.floor(n)end
        function a:GetCastRange()return self:GetSpecialValueFloat('AbilityCastRange')end
        function a:GetCastPoint()return self:GetSpecialValueFloat('AbilityCastPoint')end
        function a:GetManaCost()return self:GetSpecialValueFloat('AbilityManaCost')end
        function a:GetCooldown()return self:GetSpecialValueFloat('AbilityCooldown')end
        function a:GetCooldownTimeRemaining()return 999 end
        function a:GetChannelTime()return self:GetSpecialValueFloat('AbilityChannelTime')end
        function a:GetAOERadius()return self:GetSpecialValueInt('radius')end
        function a:GetAbilityDamage()return self:GetSpecialValueFloat('AbilityDamage')end
        function a:GetAutoCastState()return false end
        function a:ToggleAutoCast()assert((d.AbilityBehavior or ''):find('AUTOCAST',1,true),name..' is not autocast')end
        function a:GetToggleState()return false end
        return a
    end
    s.ability=ability;s.abilities={}
    for _,name in pairs(assert(data.heroes[hero],hero))do s.abilities[name]=ability(name)end
    local function unit(x)
        local u={x=x or 0,hp=1000,maxhp=1000,hero=true,team=3,visible=true,damage=50,level=10}
        function u:GetBoundingRadius()if self.boundRadius==nil then return 16 end;return self.boundRadius end
        function u:GetLocation()return vec(self.x)end
        function u:GetHealth()return self.hp end
        function u:GetMaxHealth()return self.maxhp end
        function u:GetMana()return self.mana or 1000 end
        function u:GetMaxMana()return 1000 end
        function u:GetLevel()return self.level end
        function u:GetAbilityPoints()return 1 end
        function u:GetCurrentActionType()return 0 end
        function u:GetUnitName()return self.name or 'npc_dota_hero_axe'end
        function u:GetPlayerID()return 0 end
        function u:GetPrimaryAttribute()return 0 end
        function u:GetAttributeValue()return self.strength or 50 end
        function u:GetHealthRegen()return self.regen or 0 end
        function u:GetManaRegen()return 1 end
        function u:IsBot()return true end
        function u:IsRooted()return false end
        function u:IsHexed()return self.hexed==true end
        function u:WasRecentlyDamagedByTower(age)return self.towerAge~=nil and self.towerAge<=age end
        function u:IsStunned()return self.stunned==true end
        function u:IsNightmared()return self.nightmared==true end
        function u:IsFacingLocation()return true end
        function u:GetActiveModeDesire()return 0 end
        function u:SetTarget(t)self.target=t end
        function u:GetTeam()return self.team end
        function u:GetAttackDamage()return self.damage end
        function u:GetSpellAmp()return 0 end
        function u:GetAttackRange()return self.range or 150 end
        function u:GetCurrentMovementSpeed()return 300 end
        function u:GetAttackPoint()return 0.3 end
        function u:GetAttackSpeed()return 1 end
        function u:GetAttackProjectileSpeed()return 3000 end
        function u:GetLastAttackTime()return 0 end
        function u:GetAnimCycle()return 0 end
        function u:GetAssignedLane()return 0 end
        function u:DistanceFromFountain()return self.fountainDistance or 4000 end
        function u:GetSecondsPerAttack()return 1.5 end
        function u:GetMovementDirectionStability()return 1 end
        function u:GetAnimActivity()return 0 end
        function u:GetTarget()return self.selectedTarget end
        function u:GetAttackTarget()return self.target end
        function u:GetActiveMode()return 1 end
        function u:GetNetWorth()return 6000 end
        function u:IsHero()return self.hero end
        function u:IsTower()return false end
        function u:IsAlive()return not self.dead end
        function u:IsNull()return false end
        function u:CanBeSeen()return self.visible end
        function u:IsIllusion()return self.illusion==true end
        function u:IsInvisible()return false end
        function u:IsInvulnerable()return false end
        function u:IsAttackImmune()return false end
        function u:IsMagicImmune()return false end
        function u:IsDisarmed()return false end
        function u:IsSilenced()return false end
        function u:IsChanneling()return false end
        function u:GetCurrentActiveAbility()return self.activeAbility or (self==s.bot and s.activeAbility) or nil end
        function u:GetAbilityTarget()return self.abilityTarget end
        function u:IsCastingAbility()return self.casting==true end
        function u:IsUsingAbility()return self.using==true end
        function u:NumModifiers()
            self.modifierNames={}
            for name in pairs(self.modifiers or {})do
                for i=1,(self.modifierCounts and self.modifierCounts[name] or 1)do self.modifierNames[#self.modifierNames+1]=name end
            end
            table.sort(self.modifierNames);return #self.modifierNames
        end
        function u:GetModifierName(index)return self.modifierNames[index+1]end
        function u:GetModifierRemainingDuration(index)return (self.modifierDurations or {})[self:GetModifierName(index)] or -1 end
        function u:WasRecentlyDamagedByAnyHero()return self.recent==true end
        function u:WasRecentlyDamagedByHero()return self.recent==true end
        function u:HasModifier(k)return self.modifiers and self.modifiers[k]or false end
        function u:HasScepter()return s.scepter==true end
        function u:GetNearbyHeroes(_,enemy)return enemy and s.nearby or s.allies end
        function u:GetNearbyCreeps()return {}end
        function u:GetNearbyLaneCreeps()return {}end
        function u:GetNearbyTowers()return {}end
        function u:GetNearbyNeutralCreeps()return {}end
        function u:GetNearbyTrees()return {}end
        function u:GetIncomingTrackingProjectiles()return self.projectiles or {}end
        function u:GetRespawnTime()return 0 end
        function u:GetActualIncomingDamage(n,kind)s.incoming={damage=n,kind=kind};return n end
        function u:GetExtrapolatedLocation(delay)s.extrapolation=delay;return self:GetLocation()end
        function u:FindAoELocation(_,_,_,_,radius,delay)s.aoe={radius=radius,delay=delay};return {count=2,targetloc=vec(500)}end
        function u:GetAbilityInSlot(index)
            if self~=s.bot then return self.abilities and self.abilities[index]or nil end
            local name=data.heroes[hero][index+1];return name and s.abilities[name]or nil
        end
        function u:GetAbilityByName(name)
            if self~=s.bot then
                for _,a in pairs(self.abilities or {})do if a:GetName()==name then return a end end
                return nil
            end
            return s.abilities[name]
        end
        function u:ActionImmediate_LevelAbility(name)s.actions[#s.actions+1]={'level',name}end
        function u:Action_ClearActions()s.cleared=true end
        local function action(kind,a,target)
            assert(a,'missing action ability')
            local expected=kind=='entity'and'UNIT_TARGET'or(kind=='point'and'POINT'or'NO_TARGET')
            assert((a.d.AbilityBehavior or ''):find(expected,1,true),a.name..' cannot cast as '..kind)
            s.actions[#s.actions+1]={kind,a.name,target}
        end
        function u:ActionQueue_UseAbility(a)action('none',a)end
        function u:Action_UseAbility(a)action('none',a)end
        function u:ActionQueue_UseAbilityOnEntity(a,t)action('entity',a,t)end
        function u:Action_UseAbilityOnEntity(a,t)action('entity',a,t)end
        function u:ActionQueue_UseAbilityOnLocation(a,t)action('point',a,t)end
        function u:ActionQueue_UseAbilityOnTree(a,t)assert(a.d.AbilityUnitTargetType:find('TREE',1,true));s.actions[#s.actions+1]={'tree',a.name,t}end
        function u:Action_UseAbilityOnLocation(a,t)action('point',a,t)end
        return u
    end
    s.unit=unit;s.bot=unit(0);s.bot.name='npc_dota_hero_'..hero;s.bot.team=2;s.allies={s.bot}
    local e=setmetatable({GetBot=function()return s.bot end,GetScriptDirectory=function()return root end,
        GetGameMode=function()return 1 end,RandomInt=function(a,b)return choice and choice<=b and choice or a end,
        GetTeam=function()return 2 end,GetOpposingTeam=function()return 3 end,
        GetTeamPlayers=function()return {}end,GetUnitList=function(kind)return kind==1 and s.allies or s.nearby end,
        GetTeamMember=function(i)return s.allies[i]end,DotaTime=function()return s.clock end,
        Vector=vec,GetUnitToUnitDistance=distance,GetUnitToLocationDistance=function(u,v)local p=u:GetLocation();return math.sqrt((p.x-v.x)^2+(p.y-v.y)^2)end,
        DAMAGE_TYPE_PHYSICAL=1,DAMAGE_TYPE_MAGICAL=2,DAMAGE_TYPE_PURE=4,ATTRIBUTE_STRENGTH=0,
        BOT_ACTION_DESIRE_NONE=0,BOT_ACTION_DESIRE_LOW=.2,BOT_ACTION_DESIRE_MODERATE=.5,BOT_ACTION_DESIRE_HIGH=.8,
        BOT_MODE_NONE=0,BOT_MODE_ROSHAN=99,UNIT_LIST_ALLIED_HEROES=1,UNIT_LIST_ENEMY_HEROES=2,
        ABILITY_BEHAVIOR_NOT_LEARNABLE=64,print=function()end,
        GetGameState=function()return 2 end,GAME_STATE_PRE_GAME=1,GAME_STATE_GAME_IN_PROGRESS=2},{__index=_G})
    e.GetLinearProjectiles=function()return s.linear or {}end
    e._G=e;e.require=function()return {}end
    e.IsLocationPassable=function()return true end
    local j=setfenv(assert(loadfile(root..'/FunLib/jmz_func.lua')),e)()
    -- Native Vectors support arithmetic; this fixture uses plain coordinate
    -- tables. Supply the same finite geometry to newly exercised safety routes.
    j.GetLocationTowardDistanceLocation=function(u,to,step)
        local from=u:GetLocation()
        local dx,dy=to.x-from.x,to.y-from.y
        local d=math.sqrt(dx*dx+dy*dy)
        if d==0 then return {x=from.x,y=from.y} end
        return {x=from.x+dx/d*step,y=from.y+dy/d*step}
    end
    j.Skill=setfenv(assert(loadfile(root..'/FunLib/aba_skill.lua')),e)()
    j.Item.GetOutfitType=function()return outfit or 'outfit_carry'end
    j.Role.IsPvNMode=function()return false end;j.Role.IsAllShadow=function()return false end
    j.SetUserHeroInit=function(...)return ...end
    s.actualCanKillTarget=j.CanKillTarget
    s.actualWillMagicKillTarget=j.WillMagicKillTarget
    s.actualCanNotUseAbility=j.CanNotUseAbility
    s.actualSetQueuePtToINT=j.SetQueuePtToINT
    j.CanNotUseAbility=function()return false end;j.SetQueuePtToINT=function()end;j.SetReportMotive=function()end
    j.IsItemAvailable=function(name)return s.items[name]end
    j.IsGoingOnSomeone=function(u)return u.going or (u==s.bot and s.going)end
    j.IsRetreating=function()return s.retreat end;j.IsPushing=function()return s.push end
    j.IsDefending=function()return s.defend end;j.IsFarming=function()return s.farm end
    j.IsInTeamFight=function()return s.fight end;j.GetProperTarget=function()return s.target end
    j.GetAlliesNearLoc=function(loc,radius)
        local out={};for _,u in pairs(s.allies)do if e.GetUnitToLocationDistance(u,loc)<=radius then out[#out+1]=u end end;return out
    end
    s.actualIsValid=j.IsValid;s.actualIsValidHero=j.IsValidHero
    j.IsValid=function(u)return u~=nil and not u.dead end
    j.IsValidHero=function(u)return u~=nil and u.hero and not u.dead end
    j.CanCastOnMagicImmune=function()return true end;j.CanCastOnNonMagicImmune=function()return true end
    j.CanCastOnTargetAdvanced=function()return true end;j.IsDisabled=function()return false end
    j.IsSuspiciousIllusion=function(u)return u.illusion==true end
    j.IsLocationInChrono=function()return false end;j.IsLocationInBlackHole=function()return false end
    j.IsInRange=function(a,b,r)return distance(a,b)<=r end
    j.GetHP=function(u)return u.hp/u.maxhp end
    j.CanKillTarget=function(target,damage,kind)s.kills[#s.kills+1]={damage=damage,kind=kind};return target.hp<=damage end
    j.GetCorrectLoc=function(u,delay)s.extrapolation=delay;return u:GetLocation()end
    j.GetProperCastRange=function(_,_,range)return range end
    j.GetAroundEnemyHeroList=function(range)
        s.aroundRange=range;s.aroundRanges=s.aroundRanges or {};s.aroundRanges[#s.aroundRanges+1]=range
        local out={};for _,u in pairs(s.nearby)do if distance(s.bot,u)<=range then out[#out+1]=u end end;return out
    end
    j.GetEnemyList=function()return s.nearby end
    j.IsAllowedToSpam=function()return true end
    j.GetTeamFightLocation=function()return nil end
    j.GetAoeEnemyHeroLocation=function()return nil end
    j.GetFaceTowardDistanceLocation=function(_,dist)return vec(dist)end
    j.IsUnitNearLoc=function(u,loc,radius)return e.GetUnitToLocationDistance(u,loc)<=radius end
    j.IsOtherAllyCanKillTarget=function()return false end
    j.WillMagicKillTarget=function(_,target,damage)s.kills[#s.kills+1]={damage=damage,kind=2};return false end
    j.GetInvUnitCount=function()return 0 end
    j.IsHaveAegis=function()return false end
    j.ConsiderForMkbDisassembleMask=function()end
    j.Chat.GetNormName=function()return 'hero'end
    e.require=function(path)assert(path==root..'/FunLib/jmz_func',path);return j end
    e.dofile=function(path)
        if path==root..'/BotLib/hero_'..hero then return s.module end
        assert(path==root..'/FunLib/aba_minion',path);return {}
    end
    s.env=e;s.j=j
    s.module=setfenv(assert(loadfile(root..'/BotLib/hero_'..hero..'.lua')),e)()
    function s:loadGeneric()setfenv(assert(loadfile(root..'/ability_item_usage_generic.lua')),e)()end
    function s:activate(name,level)local a=assert(self.abilities[name],name);a.castable=true;a.level=level or 1;return a end
    function s:only(name)
        for k in pairs(self.module)do if k:match('^Consider')and k~=name then self.module[k]=function()return 0 end end end
    end
    return s
end
