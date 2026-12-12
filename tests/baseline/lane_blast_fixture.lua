local fixture=dofile('tests/baseline/fixture.lua')
local cards=dofile('tests/baseline/patch742_fixture.lua')
local function forbidden()error('private or hidden input')end
local function scene()
    local s=fixture()
    local e,j,bot,b=s.env,s.j,s.bot,s.bot.v
    local kit=cards('skeleton_king')
    s.clock,s.game=567.367,723.933
    e.LANE_TOP,e.LANE_MID,e.LANE_BOT=1,2,3
    e.BOT_MODE_ATTACK,e.BOT_MODE_RETREAT,e.BOT_MODE_TEAM_ROAM,e.BOT_MODE_EVASIVE_MANEUVERS=2,4,16,17
    e.BOT_ACTION_TYPE_NONE,e.BOT_ACTION_TYPE_MOVE_TO,e.BOT_ACTION_TYPE_ATTACK=0,2,4
    e.ACTIVITY_RUN,e.ACTIVITY_ATTACK,e.ACTIVITY_ATTACK2=1502,1503,1504
    e.BOT_ACTION_DESIRE_NONE,e.BOT_ACTION_DESIRE_HIGH,e.BOT_MODE_DESIRE_HIGH=0,.8,.75
    e.DAMAGE_TYPE_MAGICAL,e.DAMAGE_TYPE_PURE=2,3
    e.GetAmountAlongLane=function()return {distance=0}end
    e.IsLocationPassable=function()return true end
    e.GetHeroLevel=function()return 5 end
    b.x,b.y,b.pid,b.level,b.hp,b.maxhp,b.mana,b.regen=5934,-4911,2,5,689,1070,327,5
    b.action,b.activity,b.mode,b.lane,b.fountain,b.recentDamage=4,1502,16,3,12300,true
    b.range,b.damage,b.speed,b.interval,b.point,b.move,b.last=150,67,1.27,1.417,.56,310,711.5334
    s.dk=s.unit{hero=true,team=3,pid=6,name='npc_dota_hero_dragon_knight',x=6317,y=-4604,
        level=5,hp=1100,maxhp=1100,damage=67,interval=1.25,point=.3,range=150,move=365,mana=212}
    s.wl=s.unit{hero=true,team=3,pid=9,name='npc_dota_hero_warlock',x=6078,y=-4156,
        level=5,hp=675,maxhp=860,damage=60,interval=1.46,point=.3,range=600,move=330,mana=499}
    s.c=s.unit{team=2,pid=-1,hp=43,maxhp=300,name='npc_dota_creep_goodguys_ranged',x=b.x,y=b.y+192}
    s.enemies,s.friendly,s.recent={s.dk,s.wl},{s.c},s.dk
    s.stun=kit.ability('dragon_knight_dragon_tail')
    s.word=kit.ability('warlock_shadow_word');s.word.level=3
    s.stun.GetCooldownTimeRemaining,s.word.GetCooldownTimeRemaining=forbidden,forbidden
    function s.dk:GetAbilityInSlot(i)if i==1 then return s.stun end end
    function s.wl:GetAbilityInSlot(i)if i==1 then return s.word end end
    for _,u in ipairs({s.dk,s.wl,s.c,bot})do
        function u:IsFacingLocation()return true end
        function u:GetMagicResist()return .28 end
        function u:GetMana()return self.v.mana end
        function u:IsMagicImmune()return self.v.magicImmune==true end
        function u:IsSilenced()return self.v.silenced==true end
        function u:GetActiveModeDesire()return .97 end
        function u:GetCurrentActiveAbility()return self.v.active end
        function u:GetAbilityTarget()return self.v.abilityTarget end
        function u:GetNetWorth()return 3200 end
    end
    function bot:WasRecentlyDamagedByHero(u)return b.recentDamage and u==s.recent end
    function bot:GetMaxMana()return 387 end
    function bot:IsMuted()return false end
    function bot:GetNearbyHeroes(radius,enemy)
        local list={}
        for _,u in ipairs(enemy and s.enemies or s.allies)do
            if u:CanBeSeen() and e.GetUnitToUnitDistance(self,u)<=radius then list[#list+1]=u end
        end
        return list
    end
    function bot:GetActualIncomingDamage(d,k)return k==2 and math.floor(d*.72+.5) or d end
    function bot:GetAbilityByName(name)return kit.abilities[name] end
    function bot:GetAbilityInSlot(i)return kit.bot:GetAbilityInSlot(i)end
    function bot:ActionQueue_UseAbilityOnEntity(a,u)
        s.actions[#s.actions+1]={'cast',a,u};b.queued=1
    end
    s.trace={};bot.xingyiLaneSafetyTrace=true
    e.print=function(line)s.trace[#s.trace+1]=line end
    j.Skill,j.Item,j.Role=kit.j.Skill,kit.j.Item,kit.j.Role
    j.Buff.enemy_is_immune,j.Buff.enemy_is_undead={},{}
    j.SetUserHeroInit=kit.j.SetUserHeroInit
    j.IsItemAvailable=kit.j.IsItemAvailable
    j.GetDistanceFromEnemyFountain=function()return 10000 end
    j.GetTeamFountain=function()return {x=-7175,y=-6670}end
    j.GetLocationTowardDistanceLocation=function(u,p,d)
        local here=u:GetLocation();local k=d/e.GetUnitToLocationDistance(u,p)
        return e.Vector(here.x+k*(p.x-here.x),here.y+k*(p.y-here.y),0)
    end
    e.dofile=kit.env.dofile
    s.module=setfenv(assert(loadfile(e.GetScriptDirectory()..'/BotLib/hero_skeleton_king.lua')),e)()
    s.q=kit:activate('skeleton_king_hellfire_blast',3)
    b.target=s.c
    return s
end

return scene
