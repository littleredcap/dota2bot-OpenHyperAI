
local function read(path)
    local f = assert(io.open(path,'r'))
    local src = f:read('*a'); f:close()
    return src
end
local src = read('bots/FunLib/jmz_func.lua')
local start = assert(src:find('local function LaneContactPeel', 1, true))
local stop = assert(src:find('function J.HasRecentlySeenFightUltimate', start, true))
local responses = assert(loadstring(src:sub(start,stop-1)))
local model = assert(loadfile('bots/FunLib/side_lane_contact.lua'))()

local function fixture()
    local s = {time=420, damage=190, close=true, safeExit=200, shotRisk=0}
    local j = {}
    local function unit(id, loc, reach, hp)
        local u = {id=id, loc=loc, reach=reach, hp=hp, extrap=loc}
        u.GetPlayerID=function(x) return x.id end
        u.GetAssignedLane=function() return 1 end
        u.GetLocation=function(x) return x.loc end
        u.GetExtrapolatedLocation=function(x) return x.extrap end
        u.GetAttackTarget=function(x) return x.target end
        u.GetAttackRange=function(x) return x.reach end
        u.GetHealth=function(x) return x.hp end
        u.GetHealthRegen=function() return 0 end
        u.GetAttackDamage=function() return 95 end
        u.GetActualIncomingDamage=function(_,d) return d end
        u.IsRooted=function() return false end
        u.IsBot=function() return true end
        u.GetActiveMode=function() return 5 end
        u.CanBeSeen=function(x) return not x.hidden end
        u.IsDisarmed=function() return false end
        u.WasRecentlyDamagedByAnyHero=function() return s.hit end
        u.WasRecentlyDamagedByTower=function() return false end
        u.GetNearbyLaneCreeps=function() return s.creep and {s.creep} or {} end
        return u
    end
    local bot, ally, a, b = unit(1,0,150,900), unit(2,-50,580,850),
        unit(10,420,500,850), unit(11,460,150,800)
    s.bot, s.ally, s.a, s.b = bot, ally, a, b
    local function distance(u, v) return math.abs(u.loc-v.loc) end
    local function no() return false end
    j.IsInLaningPhase=function() return true end
    j.IsDisabled=no
    j.IsSuspiciousIllusion=no
    j.IsRetreating=no
    j.GetHP=function(u) return u.hp/1000 end
    j.IsValid=function(u) return u~=nil end
    j.IsValidHero=j.IsValid
    j.IsValidBuilding=j.IsValid
    j.CanBeAttacked=j.IsValid
    j.CanFollowLaneFight=j.IsValid
    j.IsInRange=function(u,v,r) return distance(u,v)<=r end
    j.GetLocationToLocationDistance=function(a,b) return math.abs(a-b) end
    j.GetVisibleThreatAt=function(_,_,_,horizon)
        if horizon<0.6 then return s.shotRisk,s.shotControl,2 end
        return s.damage,s.control,2
    end
    j.HasPendingLaningLastHit=function(u) return u.hasLastHit end
    j.IsFinishingLaningAttack=no
    j.GetLaningLastHitTarget=function()
        assert(not s.noSecondPicker,'a shared resource observation must not be replaced by another picker scan')
        return s.creep
    end
    j.GetLaningAttackDamage=function() return 80 end
    j.GetLanePartner=function(u) return u==bot and ally or bot end
    j.GetVisibleLaneClash=function() return 100 end
    j.GetLastSeenEnemiesNearLoc=function() return s.unseen and {1,2,3} or {} end
    j.GetFightHardControlRemaining=function(u) return u.controlled or 0 end
    j.CanCastOnNonMagicImmune=j.IsValid
    j.CanCastOnTargetAdvanced=j.IsValid
    j.Utils={AbilityBehaviorHasFlag=function(a,b) return a==b end}
    for _,u in ipairs({bot,ally}) do
        u.HasModifier=no
        u.IsSilenced=no
        u.GetAbilityInSlot=function(x,slot) if slot==0 then return x.spell end end
    end
    j.GetAttackProDelayTime=function() return .33,s.windup or .27,s.wait or 0 end
    j.GetSideLaneYieldPoint=function(_,_,_,_,confirmed)
        assert(confirmed,'adapter must not route a mere feint')
        return s.safeExit,true
    end
    local env=setmetatable({J=j, LANE_TOP=1,LANE_BOT=3,BOT_MODE_LANING=5,DAMAGE_TYPE_PHYSICAL=1,
        DotaTime=function() return s.time end, GetUnitToUnitDistance=distance,
        GetUnitToLocationDistance=function(u,p) return math.abs(u.loc-p) end,
        GetScriptDirectory=function() return 'bots' end, require=function() return model end,
        GetHeightLevel=function() return 1 end,
        ABILITY_BEHAVIOR_UNIT_TARGET=8, ABILITY_TARGET_TEAM_ENEMY=2,
        VisibleThreat={ControlCue=function(_,enemy,victim) return enemy.cue and enemy.cue[victim] end,
            IsControl=function() return true end},
        LaneTradeCreepHarm=function() return s.creepDanger or 0 end,
        ShortDamageProfile=function() return {low=65,typical=100,high=150} end,
    },{__index=_G})
    setfenv(responses,env)()
    function s.tick(delta, closing, who, resource)
        s.time=s.time+delta
        a.extrap=a.loc-(closing and 100 or 0)
        b.extrap=b.loc-(closing and 100 or 0)
        return j.GetSideLaneContactResponse(who or bot,{a,b},nil,false,nil,resource)
    end
    return s
end

do
    local s=fixture();s.creep={};s.noSecondPicker=true
    local resource={target=s.creep,approach=false}
    assert(s.tick(.10,true,nil,resource)=='lane')
    assert(s.tick(.18,true,nil,resource)=='lane')
    assert(s.tick(.18,true,nil,resource)=='lane','the actual contact consumer uses the common ready resource')
    s.shotControl=true
    assert(s.tick(.02,true,nil,resource)=='yield','a shared ready resource still cannot forbid an imminent control exit')
end

do
    local s=fixture()
    for _=1,5 do
        assert(s.tick(.10,true)=='lane','step in alone is not proof of commitment')
        assert(s.tick(.12,false)=='lane','each feint must drop all accumulated confidence')
    end
    s.creep={}
    assert(s.tick(.10,true)=='lane')
    assert(s.tick(.18,true)=='lane')
    assert(s.tick(.18,true)=='lane','a safe immediate last hit survives even sustained soft pressure')
    s.shotControl=true
    assert(s.tick(.02,true)=='yield','an immediate stun may trump a last hit')
    s.creep=nil
    assert(s.tick(.02,false)=='lane','stop yielding when both break contact')
end

do
    local s=fixture()
    s.a.target,s.b.target=s.bot,s.bot
    assert(s.tick(.2,false)=='yield','melee target steps away rather than retaliating')
    s.bot.reach=570
    local kind,point,target=s.tick(.1,false)
    assert(kind=='kite' and point==200 and target==s.a,'ranged one-shot is bounded by actual release time')
    s.wait=.25
    assert(s.tick(.1,false)=='yield','do not wait to fire as enemies close')
    s.wait=0; s.shotControl=true
    assert(s.tick(.1,false)=='yield','do not stand still in an immediate interrupt window')
    s.shotControl=false; s.creepDanger=55
    assert(s.tick(.1,false)=='yield','creep aggro is part of the price of firing')
    s.safeExit=nil
    assert(s.tick(.1,false)==nil,'no verified escape point, hand back to existing safety')
end

do
    local s=fixture()
    s.damage=58
    s.a.loc,s.a.hp=130,160
    assert(s.tick(.11,false)=='lane' and s.bot.ohaLaneFocusOffer.target==s.a,
        'ask for one attainable focus, not a solo charge')
    local order,_,target=s.tick(.11,false,s.ally)
    assert(order=='focus' and target==s.a,'partner must agree on the same target')
    assert(s.tick(.11,false)=='focus')
    s.ally.hasLastHit=true
    assert(s.tick(.11,false)=='lane','new commitment to the wave invalidates shared focus')
    s.ally.hasLastHit=false
    s.unseen=true
    assert(s.tick(.11,false)=='lane','a known missing reinforcement invalidates the 2v2 assumption')
    s.unseen=false; s.damage=810; s.a.target=s.bot; s.b.target=s.bot
    assert(s.tick(.11,false)=='yield' and not s.bot.ohaLaneFocusOffer,'emergency safety trumps the focus request')
end
do
    local s=fixture()
    s.bot.reach=550
    s.a.cue={[s.bot]='windup'}
    s.creep={}
    assert(s.tick(.01,false)=='yield','an in-range aimed control beats an otherwise immediate last hit')
    s.a.cue=nil; s.creep=nil
    assert(s.tick(.01,false)=='lane','cancelled windup is not a persistent order to yield')
    s.a.cue={[s.bot]='spacing'}
    assert(s.tick(.01,false)=='yield','observed reach change plus closing can justify a short step')
    s.a.cue={[s.ally]='windup'}
    s.b.target=s.ally
    s.a.loc,s.b.loc=330,350
    local kind,_,target=s.tick(.01,false)
    assert(kind=='peel-shot' and target==s.b,'interrupt focus with a safe shot when a control spell is unavailable')
    local function val(v) return function() return v end end
    local a={IsNull=val(false), IsUltimate=val(false), IsPassive=val(false), IsHidden=val(false),
        GetChannelTime=val(0), IsFullyCastable=val(true), GetBehavior=val(8),
        GetTargetTeam=val(2), GetCastRange=val(500), GetCastPoint=val(.18), GetSpecialValueInt=val(0)}
    s.bot.spell=a
    s.b.target=nil
    local preempt,_,caster=s.tick(.01,false)
    assert(preempt=='peel-cast' and caster==s.a,'an observed control windup on the partner does not require a following auto-attack')
    s.a.cue=nil
    assert(s.tick(.01,false)=='lane','no peel from proximity alone')
    s.a.cue={[s.ally]='windup'}
    s.b.target=s.ally
    local kind2,_,target2,unused,unused2,spell=s.tick(.01,false)
    assert(kind2=='peel-cast' and target2==s.b and spell==a,'real ready control is preferred over a right click')
    s.a.cue={[s.ally]='windup',[s.bot]='windup'}
    assert(s.tick(.01,false)=='yield','uncertain shared facing cone is not a cue to stand and cast')
    s.a.cue=nil
    s.ally.controlled=1.2
    assert(s.tick(.01,false)=='peel-cast','an observed stun and follow-up also trigger rescue')
    s.shotControl=true
    assert(s.tick(.01,false)=='lane','do not cast or stop for a shot when the rescuer can immediately be disabled')
end
print('PASS: side-lane contact: feints, immediate last hits, scoped yield, ranged shot, and two-way focus')
