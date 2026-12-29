----------------------------------------------------------------------------------------------------
--- The Creation Come From: BOT EXPERIMENT Credit:FURIOUSPUPPY
--- BOT EXPERIMENT Author: Arizona Fauzie 2018.11.21
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=837040016
--- Refactor: 决明子 Email: dota2jmz@163.com 微博@Dota2_决明子
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1573671599
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1627071163
----------------------------------------------------------------------------------------------------
if GetBot():IsInvulnerable() or not GetBot():IsHero() or not string.find(GetBot():GetUnitName(), "hero") or  GetBot():IsIllusion() then
	return;
end


local bot = GetBot();
local bDebugMode = ( 1 == 10 )
local X = {}

local J = require( GetScriptDirectory()..'/FunLib/jmz_func')

local botName = bot:GetUnitName();
local cAbility = nil;

local targetUnit = nil;
local jointCreep
local selectedRetreat = false;
local edgeStep

-- Accept a pending intent only under the actual selected executor. An
-- already-active mode need not receive another native OnStart. This
-- does not choose a mode, renew the choice, or submit an action.
local function receiveRetreatSelection(choice,origin)
    if bot:GetActiveMode()~=BOT_MODE_TEAM_ROAM or type(choice)~="table"
        or type(choice.pickedAt)~="number" or choice.selectionHandoff~=nil then return choice end
    local at=DotaTime()
    if at<choice.pickedAt or at-choice.pickedAt>0.10 then return choice end
    local received={}
    for key,value in pairs(choice) do received[key]=value end
    received.selectionHandoff={actor=bot,pickedAt=choice.pickedAt,enteredAt=at,used=false,origin=origin}
    if choice.reason=="visible-overmatch" then
        J.TraceLaneSafety(bot,"contact-admitted",{laneExit=received},received.destination)
    end
    return received
end

local towerCreepMode = false;
local towerCreep = nil;
local towerTime =  0;
local towerCreepTime = 0;
local coveredPush, coveredUntil
-- One voluntary approach per tower and observed group. Remember only
-- submitted steps, never bids. A focus change is not a fresh wave.
local steppedCover={}

local beInitDone = false;
local beSpecialSupport = false;
local beSpecialCarry = false;
local beTechies = false;
local beFirstStop = false;
local bePvNMode = false;

local droppedCheck = -90;
local cheeseCheck = -90;
local refShardCheck = -90;
local pickedItem = nil;

-- Discard only our Lua selection. An engine attack, queued action or a
-- newer target from another owner is not ours to cancel.
local function releaseSelection(unit)
    if unit == nil then return end
    if targetUnit == unit then targetUnit = nil end
    if jointCreep == unit then jointCreep = nil end
    if towerCreep == unit then
        coveredPush=nil
        towerCreep=nil; towerCreepMode=false; towerTime=0; towerCreepTime=0
    end
    if bot:GetTarget() == unit then bot:SetTarget(nil) end
end



local function openingEnemyTower(unit)
    local at=DotaTime()
    if at<0 or at>=600 or unit:GetTeam()~=GetOpposingTeam()
        or not unit:IsBuilding() or not unit:IsTower() then return false end
    local lane=bot:GetAssignedLane()
    return lane==LANE_TOP or lane==LANE_BOT
end

-- Optional tower chip shares the current visible budget from GetDesire
-- and Think. Friendly creeps nearby do not establish who tanks the tower.
local function exposedTowerAttack(unit)
    local sample=bot.publicLaneThreat
    local risk=sample and sample.at==DotaTime() and sample.risk
    if not risk or not openingEnemyTower(unit) then return false end
    if bot:GetAttackTarget()==unit and J.IsAttacking(bot) then return false end
    if (risk.towerDamage or 0)>0 or unit:GetAttackTarget()==bot then return true end
    for _,p in pairs(bot:GetIncomingTrackingProjectiles() or {}) do
        if p.is_attack and p.caster==unit then return true end
    end
    if (risk.heroDamage or 0)<=0 then return false end
    -- Do not walk into tower range against two visible spell plans.
    -- An attack-only fallback is not a spell, including when mana is short.
    local reach=bot:GetAttackRange()
    if reach>unit:GetAttackRange() or GetUnitToUnitDistance(bot,unit)<=reach then return false end
    local casters=0
    for _,plan in ipairs(risk.heroPlans or {}) do
        if plan.path and plan.path~="attack" and (plan.damage or 0)>0 then
            casters=casters+1
            if casters>=2 then return true end
        end
    end
    return false
end

local function towerTakesFirst(unit)
    local window = J.GetLaneTowerLastHit(bot, unit)
    return window ~= nil and window.expires == true
end

-- The next uncommitted hit on an enemy lane creep can consume Mortal
-- Strike. Keep this out of deny, Echo Sabre and multi-hit estimates.
local function singleLaneDamage(actor, creep, damage)
    if actor~=bot or actor:GetUnitName()~="npc_dota_hero_skeleton_king"
        or creep:GetTeam()~=GetOpposingTeam() or not J.IsUnownedLaneCreep(creep) then return damage end
    local at,lane=DotaTime(),actor:GetAssignedLane()
    if at<0 or at>=600 or (lane~=LANE_TOP and lane~=LANE_BOT)
        or X.CanNotUseAttack(actor) then return damage end
    return damage+J.GetMortalStrikeBonus(actor)
end

local function canLastHit(bot, creep, damage, kind, delay)
    local window = J.GetLaneTowerLastHit(bot, creep, damage, delay)
    if window ~= nil then return window.canLastHit end
    return J.WillKillTarget(creep, damage, kind, delay)
end

-- Only offer a short approach when the ordinary lane pickers yielded.
-- Each move ends at a bounded waypoint. Losing sight or cover cannot leave
-- an engine attack order running towards a tower from outside attack range.
local function noteCover(event,tower,reason)
    if bot.xingyiLaneSafetyTrace then
        local distance=-1
        local sample=bot.publicLaneThreat
        local risk=sample and sample.at==DotaTime() and sample.risk
        if tower and not tower:IsNull() and tower:CanBeSeen() then distance=GetUnitToUnitDistance(bot,tower) end
        print(string.format("[XY covered-tower] t=%.3f hero=%s event=%s distance=%.1f reason=%s range=%d risk=%.1f",
            DotaTime(),bot:GetUnitName(),event,distance,reason,bot:GetAttackRange(),risk and risk.damage or -1))
    end
end

-- Compare current visible allies with the previous handles, without
-- querying remembered units. New arrivals must provide their own cover.
local function alreadyStepped(previous,creep)
    if previous then
        for _,old in ipairs(previous) do
            if creep==old then return true end
        end
    end
    return false
end

local function enoughCover(count,healthy)
    return count>=3 and healthy>=2
end

local function coveredWindow(tower, plan)
    local at=DotaTime()
    local sample=bot.publicLaneThreat
    local risk=sample and sample.at==at and sample.risk
    if not risk then return false,"stale-risk" end
    if risk.damage~=0 then return false,"damage" end
    if risk.disengage or risk.laneExit or risk.fieldPresent or risk.unknownField or risk.unknownProjectile then
        return false,"unsafe"
    end
    local swing=plan and plan.submitted
    if X.CanNotUseAttack(bot) or bot:GetCurrentActiveAbility()
        or (not swing and (J.IsAttacking(bot) or bot:GetAttackTarget()))
        or bot:WasRecentlyDamagedByAnyHero(2) or J.GetHP(bot)<0.8 then return false,"actor" end
    local mode,action=bot:GetActiveMode(),bot:GetCurrentActionType()
    if mode~=BOT_MODE_LANING and not (plan and mode==BOT_MODE_TEAM_ROAM) then return false,"mode" end
    if swing then
        if bot:GetLastAttackTime()>plan.last then return false,"released" end
        if at<swing or at>=plan.untilTime then return false,"deadline" end
        local selected,attacking=bot:GetTarget(),bot:GetAttackTarget()
        if (selected and selected~=tower) or (attacking and attacking~=tower) then return false,"target-changed" end
        if action==BOT_ACTION_TYPE_ATTACK and attacking==tower then
            plan.confirmed=true
        elseif plan.confirmed or at-swing>0.20 or (action~=BOT_ACTION_TYPE_IDLE
            and action~=BOT_ACTION_TYPE_MOVE_TO and action~=BOT_ACTION_TYPE_ATTACK) then
            return false,"no-attack"
        end
    elseif plan then
        if bot:GetTarget()~=tower then return false,"target-changed" end
        if at>=plan.untilTime then return false,"deadline" end
        if plan.dest and at>=plan.arriveBy and GetUnitToLocationDistance(bot,plan.dest)>35 then return false,"step-timeout" end
        if action~=BOT_ACTION_TYPE_IDLE and not (plan.dest and action==BOT_ACTION_TYPE_MOVE_TO) then return false,"action" end
    elseif bot:GetTarget() or action~=BOT_ACTION_TYPE_IDLE or bot:GetAnimActivity()~=1500 then return false,"busy" end
    if not X.CanBeAttacked(tower) or not openingEnemyTower(tower)
        or tower:HasModifier("modifier_backdoor_protection") then return false,"tower" end
    local range=bot:GetAttackRange()
    local distance=GetUnitToUnitDistance(bot,tower)
    local speed=bot:GetCurrentMovementSpeed()
    if speed<=0 or distance>1200 or (swing and distance>range) then return false,"reach" end
    if #bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE)>0 then return false,"defender" end
    local focus=tower:GetAttackTarget()
    if not focus or focus:IsNull() or not focus:CanBeSeen() or not focus:IsAlive()
        or focus:GetTeam()~=bot:GetTeam() or not J.IsUnownedLaneCreep(focus)
        or GetUnitToUnitDistance(focus,tower)>tower:GetAttackRange() then return false,"focus" end
    local previous=distance>range and not (plan and plan.dest) and steppedCover[tower:GetUnitName()]
    local cover,healthy,fresh,ready,seen={},0,0,0,{}
    for _,c in pairs(bot:GetNearbyLaneCreeps(1600,false)) do
        if not c:IsNull() and c:CanBeSeen() and c:IsAlive()
            and J.IsUnownedLaneCreep(c) and c:GetTeam()==bot:GetTeam()
            and GetUnitToUnitDistance(c,tower)<=tower:GetAttackRange() and not seen[c] then
            seen[c]=true
            cover[#cover+1]=c
            local fit=c:GetHealth()>=c:GetMaxHealth()*0.5
            if fit then healthy=healthy+1 end
            if previous and not alreadyStepped(previous,c) then
                fresh=fresh+1
                if fit then ready=ready+1 end
            end
        end
    end
    if not enoughCover(#cover,healthy) then return false,"cover" end
    -- A melee approach crosses most of tower range. Require extra cover
    -- at departure, then recheck the existing safety floor on every step.
    if range<=320 and distance>range and not (plan and plan.dest)
        and (#cover<5 or healthy<3) then return false,"melee-cover" end
    if not (swing and plan.confirmed and J.IsAttacking(bot))
        and J.HasLaningCreepShot(bot,bot:GetSecondsPerAttack(),true) then return false,"creep-shot" end
    if previous and not enoughCover(fresh,ready) then
        if not plan and not previous.reported then
            previous.reported=true
            noteCover("skip",tower,"same-cover")
        end
        return false,"same-cover"
    end
    return true,distance,range,speed,cover
end

-- A submitted single attack can still be a MOVE on the next frame.
-- Retain the mode only, without reissuing orders or keeping a sticky target.
local coveredSwing
local function retainCoveredSwing()
    if not coveredSwing then return false end
    local ok,reason=coveredWindow(coveredSwing.tower,coveredSwing)
    if not ok then
        noteCover("release",coveredSwing.tower,reason)
        coveredSwing=nil
    end
    return ok
end

local function roleTarget()
    if beSpecialSupport then return X.SupportFindTarget(bot) end
    if beSpecialCarry then return X.CarryFindTarget(bot) end
end

local function stepToCoveredTower(tower,plan)
    local ok,distance,range,speed,cover=coveredWindow(tower,plan)
    if not ok then
        noteCover("yield",tower,distance)
        releaseSelection(tower)
        return
    end
    if distance>range and plan.dest and (plan.final or GetUnitToLocationDistance(bot,plan.dest)>35) then return end
    -- A walking last hit may become viable between GetDesire and Think.
    local other=roleTarget()
    if other and other~=tower and not towerTakesFirst(other) then
        noteCover("priority",tower,"role-target")
        releaseSelection(tower)
        return
    end
    if distance<=range then
        local at,last,cycle=DotaTime(),bot:GetLastAttackTime(),bot:GetSecondsPerAttack()
        coveredUntil=at+cycle
        if X.SubmitSelectedAttack(tower,"tower-creep") then
            local point=bot:GetAttackPoint()/math.max(0.01,bot:GetAttackSpeed())
            local duration=math.max(point,last+cycle-GameTime())+0.20
            coveredSwing={tower=tower,submitted=at,last=last,untilTime=at+math.min(cycle,duration)}
            noteCover("attack",tower,"attack-submitted")
        else noteCover("yield",tower,"attack-rejected") end
        releaseSelection(tower)
        return
    end
    local step=math.min(300,distance-range+25)
    local point=J.GetUnitTowardDistanceLocation(bot,tower,step)
    if not IsLocationPassable(point) then
        noteCover("blocked",tower,"impassable")
        releaseSelection(tower)
        return
    end
    plan.dest=point
    plan.final=step>=distance-range+25
    plan.arriveBy=DotaTime()+step/speed+0.5
    bot:Action_MoveToLocation(plan.dest)
    steppedCover[tower:GetUnitName()]=cover
    noteCover("step",tower,plan.final and "final" or "approach")
end

--可优化补充捡物品的逻辑在这里,移动换物品的逻辑到物品购买里
-- An optional bid after ordinary role, lane and tower work. Never set a
-- sticky hero target or issue an attack order from outside attack range.
local channelPick,channelLeg,channelPending
-- Retain only our engine-confirmed attack. Cancellation is an intent;
-- Think owns the single clear, and a begun windup is never cleared here.
local function retainChannelAttack(risk)
    local leg=channelLeg
    if not leg or not leg.attackAt then return end
    local at=DotaTime()
    if at<leg.attackAt or bot:GetLastAttackTime()>leg.lastRelease then leg.attackAt=nil;return end
    if targetUnit or towerCreepMode or pickedItem or coveredPush or not risk
        or risk.disengage or risk.laneExit or risk.unsafe or risk.fieldPresent
        or risk.unknownDot or (risk.dotDamage or 0)>0 or (risk.possibleDotDamage or 0)>0
        or bot:IsRooted() or bot:IsDisarmed() or bot:IsHexed() or J.CanNotUseAction(bot) then
        leg.attackAt=nil;return
    end
    local target=bot:GetAttackTarget()
    local selected=bot:GetTarget()
    if selected and selected~=target and J.GetObservedSourceKey(bot,selected)~=leg.key then
        leg.attackAt=nil;return
    end
    if target~=leg.attackUnit and (not J.IsValidHero(target) or J.GetObservedSourceKey(bot,target)~=leg.key) then leg.attackAt=nil;return end
    if bot:GetCurrentActionType()~=BOT_ACTION_TYPE_ATTACK then leg.attackAt=nil;return end
    if J.IsAttacking(bot) then
        if at<leg.attackBy and at<leg.ends then return "hold" end
        leg.attackAt=nil;return
    end
    if at>=leg.attackBy or at>=leg.ends or not J.IsValidHero(target)
        or GetUnitToUnitDistance(bot,target)>J.GetAttackContactRange(bot,target)
        or (not leg.ranged and not J.LaneControlHitRemaining(bot,target,leg.attackBy-at-0.2)) then return "cancel" end
    return "hold"
end


local function channelHit(risk)
    if (not beSpecialCarry and not beSpecialSupport) or towerCreepMode or targetUnit or pickedItem or coveredPush or X.CanNotUseAttack(bot) then return end
    local at=DotaTime()
    if channelLeg then
        if at<channelLeg.start or at>=channelLeg.ends then channelLeg=nil
        elseif channelLeg.done or at>=channelLeg.arrive then return end
    end
    local target,step,left,kind=J.LaneControlHit(bot,risk)
    if not target then return end
    local key=J.GetObservedSourceKey(bot,target)
    if type(key)~="string" or (channelLeg and channelLeg.key~=key) then return end
    return key,target,step,left,kind
end

local function submitChannelHit(expected,risk)
    local key,unit,step,left,kind=channelHit(risk)
    if key~=expected then return end
    local at=DotaTime()
    if not channelLeg then
        channelLeg={key=key,start=at,ends=at+left,arrive=at+step/bot:GetCurrentMovementSpeed()+0.2}
    end
    local stage
    if step>0 then
        if channelLeg.stepped then return end
        local point=J.GetUnitTowardDistanceLocation(bot,unit,step)
        if not IsLocationPassable(point) then channelLeg.done=true;return end
        channelLeg.stepped=true
        bot:Action_MoveToLocation(point)
        stage="step"
    else
        channelLeg.done=true
        if not X.SubmitSelectedAttack(unit,"channel-follow") then return end
        channelLeg.lastRelease=bot:GetLastAttackTime()
        channelLeg.attackAt=at
        channelLeg.attackUnit=unit
        channelLeg.ranged=kind=="ranged"
        local point=bot:GetAttackPoint()/math.max(.01,bot:GetAttackSpeed())
        local wait=math.max(0,channelLeg.lastRelease+bot:GetSecondsPerAttack()-GameTime()-point)
        channelLeg.attackBy=math.min(channelLeg.ends,at+wait+point+0.2)
        stage="attack"
    end
    if bot.xingyiLaneSafetyTrace then
        local contact,known,ownRadius,targetRadius=J.GetAttackContactRange(bot,unit)
        print(string.format("[XY channel-follow] t=%.3f hero=%s stage=%s target=%s distance=%.1f left=%.3f contact=%.1f ownRadius=%.1f targetRadius=%.1f contactKnown=%s",
            at,botName,stage,unit:GetUnitName(),GetUnitToUnitDistance(bot,unit),left,contact,ownRadius or -1,targetRadius or -1,tostring(known)))
        if kind then print(string.format("[XY lane-hit] t=%.3f hero=%s kind=%s target=%s",at,botName,kind,unit:GetUnitName())) end
    end
end

local function alreadyCovered(creep)
    for _,ally in pairs(bot:GetNearbyHeroes(1600,false,BOT_MODE_NONE)) do
        if ally~=bot and J.IsValidHero(ally) and not ally:IsIllusion()
            and (ally:GetTarget()==creep or ally:GetAttackTarget()==creep) then return true end
    end
    for _,p in pairs(creep:GetIncomingTrackingProjectiles()) do
        local caster=p.caster
        if p.is_attack and caster and not caster:IsNull() and caster:CanBeSeen()
            and caster:IsHero() and caster:GetTeam()==bot:GetTeam() then return true end
    end
    return false
end

-- A native lane idle can outlast the entire wave outside the normal
-- last-hit scan. Yield to every existing task. Advance once toward the
-- fight between two visible waves, never issue an attack from here.
local idleSince,wavePick,steppedUnit
local function carryScanBonus(level)
    if level>20 then return 330 end
    if level>12 then return 380 end
    return 430
end

local function waveApproach(risk,pick)
    local at,mode=DotaTime(),bot:GetActiveMode()
    if not beSpecialCarry or at<=10 or at>=600 or bot:GetAttackRange()>=326
        or not J.RequiresLaneRetreatRoute(bot) or bot:GetCurrentActionType()~=BOT_ACTION_TYPE_IDLE
        or (mode~=BOT_MODE_LANING and not (pick and mode==BOT_MODE_TEAM_ROAM))
        or bot:GetTarget() or bot:GetAttackTarget() or targetUnit or towerCreepMode or pickedItem
        or not risk or risk.disengage or risk.laneExit or risk.unsafe or risk.damage~=0
        or (risk.possibleDotDamage or 0)>0 or risk.fieldPresent or risk.unknownField or risk.unknownProjectile or risk.unknownDot
        or bot.publicLaneRetreat or J.CanNotUseAction(bot) or J.HasAbilityCommitment(bot)
        or bot:IsRooted() or bot:IsDisarmed() or bot:IsHexed() or J.IsAttacking(bot)
        or bot:GetHealth()<=bot:GetMaxHealth()*.5 or bot:WasRecentlyDamagedByAnyHero(2)
        or #bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE)>0 or #bot:GetNearbyTowers(1600,true)>0
        or J.HasLaningCreepShot(bot,.1,true,J.GetMortalStrikeBonus(bot)) then return end
    local interval=bot:GetSecondsPerAttack()
    if not pick then
        if not idleSince or at<idleSince then idleSince=at end
        if at-idleSince<interval then return false end
    elseif at<pick.at or at-pick.at>interval then return end
    local travel=math.min(600,interval*bot:GetCurrentMovementSpeed())
    local scan=bot:GetAttackRange()+50+carryScanBonus(bot:GetLevel())
    local best
    for _,ally in pairs(bot:GetNearbyLaneCreeps(1600,false)) do
        local creep=J.IsValid(ally) and ally:GetAttackTarget()
        if creep and creep~=steppedUnit and (not pick or creep==pick.unit)
            and J.IsValid(creep) and creep:GetTeam()==GetOpposingTeam() and J.IsUnownedLaneCreep(creep)
            and not creep:IsInvulnerable() and not creep:IsAttackImmune() and not alreadyCovered(creep) then
            local distance=GetUnitToUnitDistance(bot,creep)
            if distance>scan and distance<=scan+travel and (not best or distance<best.distance) then
                local delay=J.GetAttackProDelayTime(bot,creep)
                local left=creep:GetHealth()+creep:GetHealthRegen()*delay-J.GetVisibleLaneAttackDamage(creep,delay)
                local step=math.min(travel,distance-J.GetAttackContactRange(bot,creep))
                local point=J.GetUnitTowardDistanceLocation(bot,creep,step)
                if left>0 and not towerTakesFirst(creep) and IsLocationPassable(point) then
                    best={unit=creep,at=pick and pick.at or at,point=point,distance=distance,step=step}
                end
            end
        end
    end
    return best
end

-- A walkable location can still trap a moving hero among units. Observe
-- net displacement and repeated loss, never just a MOVE_TO label. A short
-- exit shares TeamRoam's selection and single movement writer.
local walk
local function openExit(point)
    if not IsLocationPassable(point) then return false end
    local origin=bot:GetLocation()
    local dx,dy=point.x-origin.x,point.y-origin.y
    local span=dx*dx+dy*dy
    if span<1 then return false end
    local function crosses(unit,radius)
        local loc=unit:GetLocation()
        local x,y=loc.x-origin.x,loc.y-origin.y
        local u=math.min(1,(x*dx+y*dy)/span)
        return u>0 and (x-u*dx)^2+(y-u*dy)^2<radius*radius
    end
    for _,tower in pairs(bot:GetNearbyTowers(1500,true)) do
        if crosses(tower,tower:GetAttackRange()+100) then return false end
    end
    for _,enemy in pairs(bot:GetNearbyHeroes(1200,true,BOT_MODE_NONE)) do
        if enemy:CanBeSeen() and crosses(enemy,600) then return false end
    end
    return true
end

-- Walls made of units are not terrain. Only treat a complete visible ring
-- as impassable. R496 adjacent centres were ~90 apart, a missing ward
-- leaves ~170. Positive cross products put us inside, not beside the ring.
local function breachTarget(point)
    local origin,ring=bot:GetLocation(),{}
    for _,u in pairs(GetUnitList(UNIT_LIST_ENEMIES) or {}) do
        if not u:IsNull() and u:CanBeSeen() and u:IsAlive()
            and u:GetTeam()==GetOpposingTeam() and GetUnitToUnitDistance(bot,u)<=320
            and string.match(u:GetUnitName(),"^npc_dota_shadow_shaman_ward_%d+$") then
            local p=u:GetLocation()
            local x,y=p.x-origin.x,p.y-origin.y
            if x==0 and y==0 then return nil,false end
            ring[#ring+1]={unit=u,x=x,y=y,upper=y>0 or (y==0 and x>0)}
        end
    end
    if #ring<3 then return nil,false end
    table.sort(ring,function(a,b)
        if a.upper~=b.upper then return a.upper end
        return a.x*b.y>a.y*b.x
    end)
    local best,score
    for i,a in ipairs(ring) do
        local b=ring[i%#ring+1]
        if a.x*b.y-a.y*b.x<=0 or (a.x-b.x)^2+(a.y-b.y)^2>115^2 then
            return nil,false
        end
        local u=a.unit
        if not u:IsInvulnerable() and not u:IsAttackImmune()
            and GetUnitToUnitDistance(bot,u)<=J.GetAttackContactRange(bot,u) then
            local distance=GetUnitToLocationDistance(u,point)
            if not best or u:GetHealth()<best:GetHealth()
                or (u:GetHealth()==best:GetHealth() and distance<score) then
                best,score=u,distance
            end
        end
    end
    return best,true
end

local function confinedMove(at,pick)
    local action=bot:GetCurrentActionType()
    local breach=walk and walk.breach
    if breach then
        -- Keep one continuous attack through both hits. Never queue another
        -- attack or hold the mode after control, a new order or an open gap.
        local elapsed=at-walk.sent
        if elapsed<0 or elapsed>walk.limit or bot:GetActiveMode()~=BOT_MODE_TEAM_ROAM
            or bot:IsDisarmed() or bot:IsHexed() or bot:IsRooted()
            or J.CanNotUseAction(bot) or J.HasAbilityCommitment(bot)
            or bot:HasModifier("modifier_teleporting")
            or (elapsed>0.15 and bot:GetAttackTarget()~=breach)
            or breachTarget(walk.point)~=breach then
            walk=nil
            return
        end
        return {reason="confined-move",justSubmitted=true,pickedAt=at,breach=breach}
    end
    local fresh=type(pick)=="table" and pick.reason=="confined-move"
        and bot:GetActiveMode()==BOT_MODE_TEAM_ROAM and at>=pick.pickedAt
        and at-pick.pickedAt<=0.10
    local handoff=fresh and action==BOT_ACTION_TYPE_IDLE
    if (action~=BOT_ACTION_TYPE_MOVE_TO and not handoff)
        or bot:GetActiveMode()==BOT_MODE_RETREAT or bot:IsRooted()
        or bot:HasModifier("modifier_teleporting") or J.CanNotUseAction(bot)
        or J.HasAbilityCommitment(bot) or J.IsAttacking(bot) then
        walk=nil
        return
    end
    local last=bot:GetLastAttackTime()
    if walk and walk.sent then
        if at<walk.sent or at>=walk.sent+3 or last~=walk.attack
            or GetUnitToLocationDistance(bot,walk.point)<=100 then
            walk=nil
            return
        end
        return {reason="confined-move",destination=walk.point,justSubmitted=true,pickedAt=walk.sent}
    end
    local hp=bot:GetHealth()
    if not walk or last~=walk.attack or at<walk.time or at-walk.time>1.25
        or (at-walk.start>6 and not (fresh and at-walk.start<=6.10))
        or GetUnitToLocationDistance(bot,walk.origin)>200 then
        walk={origin=bot:GetLocation(),start=at,time=at,attack=last,hp=hp,previous=hp,hits=0}
        return
    end
    if hp<walk.previous then walk.hits=walk.hits+1;walk.hurt=at end
    walk.previous,walk.time=hp,at
    if at-walk.start<5 or walk.hits<2 or at-walk.hurt>1.25
        or walk.hp-hp<bot:GetMaxHealth()*0.10 then return end
    if bot:DistanceFromFountain()<=600 then return end
    local point=J.GetLocationTowardDistanceLocation(bot,J.GetTeamFountain(),600)
    local ward,closed=breachTarget(point)
    if closed then
        if ward and not bot:IsDisarmed() and not bot:IsHexed() and not bot:IsInvisible() then
            return {reason="confined-move",breach=ward,destination=point,pickedAt=at}
        end
        return
    end
    if openExit(point) then return {reason="confined-move",destination=point,pickedAt=at} end
end

-- One post-lane tower owner. Observe the tower independently of our
-- attack handle: the engine can change tasks while the tower keeps firing.
local exposure
local function towerLock()
    if not bot:WasRecentlyDamagedByTower(2) then return end
    for _,u in pairs(bot:GetNearbyTowers(900,true)) do
        if J.IsValidBuilding(u) and u:IsTower() and u:GetTeam()==GetOpposingTeam()
            and u:GetAttackTarget()==bot and GetUnitToUnitDistance(bot,u)<=u:GetAttackRange() then
            return u
        end
    end
end

local function isolated()
    for _,ally in pairs(bot:GetNearbyHeroes(1200,false,BOT_MODE_NONE)) do
        if ally~=bot and ally:IsAlive() and not ally:IsIllusion()
            and ally:GetPlayerID()~=bot:GetPlayerID() then return false end
    end
    return true
end

-- Move out on this side of the tower first. A direct line toward base
-- can cross back through its centre. Prefer the shortest open way out.
local function outsidePoint(tower,gap)
    if gap<1 then return end
    local p,t=bot:GetLocation(),tower:GetLocation()
    local dx,dy=(p.x-t.x)/gap,(p.y-t.y)/gap
    local radius=tower:GetAttackRange()+100
    local function path(x,y)
        local along=gap*(dx*x+dy*y)
        local step=math.sqrt(radius*radius-gap*gap+along*along)-along
        local dest=Vector(p.x+step*x,p.y+step*y,p.z or 0)
        if IsLocationPassable(Vector(p.x+step*x/2,p.y+step*y/2,p.z or 0))
            and openExit(dest) then return dest end
    end
    local direct=path(dx,dy)
    if direct then return direct end
    local k=math.sqrt(0.5)
    return path((dx-dy)*k,(dx+dy)*k) or path((dx+dy)*k,(dy-dx)*k)
end

local function unattendedExit(at,tower,prior)
    local action=bot:GetCurrentActionType()
    local aim=bot:GetTarget()
    if (action~=BOT_ACTION_TYPE_MOVE_TO and action~=BOT_ACTION_TYPE_IDLE)
        or bot:GetActiveMode()==BOT_MODE_RETREAT or J.IsAttacking(bot)
        or not isolated() or (prior and not prior.unattended)
        or ((J.IsValidHero(aim) or J.IsValidBuilding(aim)) and aim:GetTeam()==GetOpposingTeam()
            and GetUnitToUnitDistance(bot,aim)<=J.GetAttackContactRange(bot,aim)
            and aim:GetHealth()<=aim:GetActualIncomingDamage(bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)) then
        exposure=nil
        return false
    end
    local gap=GetUnitToUnitDistance(bot,tower)
    local interval=tower:GetSecondsPerAttack()
    local last=bot:GetLastAttackTime()
    if not interval or interval<=0 or interval>=math.huge then exposure=nil;return false end
    if not exposure or exposure.tower~=tower or exposure.last~=last
        or at<exposure.time or at-exposure.time>interval then
        exposure={tower=tower,time=at,last=last,start=at,best=gap,progress=at}
        return false
    end
    local e=exposure
    e.time=at
    if gap>e.best then e.best,e.progress=gap,at end
    if e.sent and at-e.sent<interval and bot:GetActiveMode()==BOT_MODE_TEAM_ROAM
        and openExit(e.point) then
        return false,{laneExit={reason="unattended-tower",unattended=true,siegeTower=tower,
            destination=e.point,pickedAt=e.sent,justSubmitted=true}}
    end
    local _,_,radius=J.GetAttackContactRange(bot,tower)
    -- Wait for a full attack interval without a productive order. Preserve
    -- outgoing movement unless it actually reverses or stops making progress.
    if at-e.start<interval or (at-e.progress<interval and gap>=e.best-(radius or 0)) then
        return false
    end
    local point=outsidePoint(tower,gap)
    if not point then return false end
    local exit={reason="unattended-tower",unattended=true,siegeTower=tower,
        destination=point,pickedAt=prior and prior.pickedAt or at}
    local risk={laneExit=exit}
    J.TraceLaneSafety(bot,exit.reason,risk,point)
    return false,risk
end

local function towerFireExit(at,pick)
    local tower=towerLock()
    if not tower or bot:HasModifier("modifier_teleporting") or J.HasAbilityCommitment(bot)
        or J.CanNotUseAction(bot) or bot:IsRooted() then exposure=nil;return false end
    local attack=bot:GetAttackTarget()
    local prior=type(pick)=="table" and pick.siegeTower and pick
    if prior and (at<prior.pickedAt or at-prior.pickedAt>0.10
        or bot:GetActiveMode()~=BOT_MODE_TEAM_ROAM) then prior=nil end
    if prior and (prior.siegeTower~=tower or (prior.unattended and attack)) then
        exposure=nil
        return false
    end
    local target=attack or (prior and not prior.unattended and (prior.tradeTarget or prior.siegeTower))
    if not target then return unattendedExit(at,tower,prior) end
    exposure=nil
    local trading=J.IsValidHero(target)
    if trading then
        if target:GetTeam()~=GetOpposingTeam() or target:IsIllusion()
            or J.IsAttacking(bot) or bot:GetActiveMode()==BOT_MODE_RETREAT
            or bot:GetAttackRange()<tower:GetAttackRange()
            or (attack and bot:GetCurrentActionType()~=BOT_ACTION_TYPE_ATTACK)
            or (not attack and (bot:GetCurrentActionType()~=BOT_ACTION_TYPE_IDLE
                or (bot:GetTarget() and bot:GetTarget()~=target)))
            or (prior and prior.tradeTarget~=target)
            or target:GetHealth()<=target:GetActualIncomingDamage(bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)
            then return false end
    elseif target~=tower or (prior and prior.tradeTarget) or not isolated()
        or tower:GetHealth()<=tower:GetActualIncomingDamage(bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)
        then return false end

    -- For hero trades, leave only when the escape window alone is lethal.
    -- Isolated siege includes the prospective extra attack as before.
    local risk=J.GetVisibleThreatBudget(bot,trading and 3 or 3+bot:GetSecondsPerAttack())
    if not risk.lethal or risk.towerDamage<=0 or risk.heroDamage<=0 then return false end
    local point=J.GetLocationTowardDistanceLocation(bot,J.GetTeamFountain(),600)
    local gap=GetUnitToLocationDistance(tower,point)
    if not IsLocationPassable(point) or gap<=GetUnitToUnitDistance(bot,tower) then return false end
    if trading and (gap<=tower:GetAttackRange()
        or not IsLocationPassable(J.GetLocationTowardDistanceLocation(bot,J.GetTeamFountain(),300))
        or GetUnitToLocationDistance(target,point)<GetUnitToUnitDistance(bot,target))
        then return false end
    local reason=trading and "ranged-tower-trade" or "isolated-siege"
    risk.laneExit={reason=reason,siegeTower=tower,tradeTarget=trading and target or nil,
        pickedAt=prior and prior.pickedAt or at,destination=point}
    J.TraceLaneSafety(bot,reason,risk,point)
    return true,risk
end

-- A collapsed siege is local to where our allies actually fell. Deaths
-- elsewhere must not call off a split push. Never sample a dead handle or
-- locate an enemy by roster. The scoreboard supplies only the live counts.
local siegeAllies={}
local function lostSiegeCover(at)
    local team=GetTeamPlayers(GetTeam())
    if #team~=5 then siegeAllies={};return end
    local loss,gap
    for i,id in ipairs(team) do
        if id~=bot:GetPlayerID() then
            local seen=siegeAllies[id]
            if IsHeroAlive(id) then
                local ally=GetTeamMember(i)
                if ally and not ally:IsNull() and ally:GetPlayerID()==id
                    and ally:IsAlive() and not ally:IsIllusion()
                    and J.GetDistanceFromEnemyFountain(ally)<=4800 then
                    local entry=seen or {}
                    entry.pos,entry.at,entry.fell=ally:GetLocation(),at,nil
                    entry.sent,entry.point=nil,nil
                    siegeAllies[id]=entry
                else
                    siegeAllies[id]=nil
                end
            elseif seen then
                if not seen.fell and at>=seen.at and at-seen.at<=1 then seen.fell=at end
                if not seen.fell or at<seen.fell or at-seen.fell>8 then
                    siegeAllies[id]=nil
                else
                    local d=GetUnitToLocationDistance(bot,seen.pos)
                    -- Join within two support radii. Finish a submitted
                    -- withdrawal one radius farther out to avoid a U-turn.
                    if d<=(seen.sent and 3600 or 2400) and (not gap or d<gap) then
                        loss,gap=seen,d
                    end
                end
            end
        end
    end
    if not loss or #GetTeamPlayers(GetOpposingTeam())~=5 then return end
    local alive=J.GetNumOfAliveHeroes(false)
    if alive<1 or alive>2 or J.GetNumOfAliveHeroes(true)<alive+2 or not isolated() then return end
    return loss
end

-- A live fight can turn before a nearby ally dies. Only release an
-- offensive attack. Count visible opposing players in contact, but give
-- allied reinforcements another 800 units before discounting them.
local contactLeg
local function visibleOvermatch(at,mode,pick)
    -- Admission carries only permission to re-evaluate the first step.
    -- Do not carry a target, destination or headcount across callbacks.
    local prior=mode==BOT_MODE_TEAM_ROAM and type(pick)=="table"
        and pick.reason=="visible-overmatch" and J.IsFreshRetreatSelection(bot,pick,at)
    if contactLeg and (at<contactLeg.sent or at-contactLeg.sent>=1
        or mode~=BOT_MODE_TEAM_ROAM) then contactLeg=nil end
    if mode~=BOT_MODE_ATTACK and not (mode==BOT_MODE_TEAM_ROAM and (prior or contactLeg)) then return end
    if J.GetDistanceFromEnemyFountain(bot)>=J.GetDistanceFromAllyFountain(bot) then return end
    local enemies=bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE)
    if #enemies<3 then return end
    local seen,count,x,y={},0,0,0
    for _,u in pairs(enemies) do
        if J.IsValidHero(u) and u:GetTeam()==GetOpposingTeam() and not u:IsIllusion()
            and not u:IsInvulnerable() and GetUnitToUnitDistance(bot,u)<=1600 then
            local id=u:GetPlayerID()
            if id>=0 and not seen[id] then
                seen[id]=true
                local p=u:GetLocation()
                count,x,y=count+1,x+p.x,y+p.y
            end
        end
    end
    if count<3 then return end
    local team=GetTeamPlayers(GetTeam())
    if #team~=5 then return end
    local friends=1
    for i,id in ipairs(team) do
        if id~=bot:GetPlayerID() and IsHeroAlive(id) then
            local ally=GetTeamMember(i)
            if not J.IsValidHero(ally) or ally:GetPlayerID()~=id or ally:IsIllusion() then return end
            if GetUnitToUnitDistance(bot,ally)<=2400 then friends=friends+1 end
        end
    end
    if count<friends+2 then return end
    return {pos={x=x/count,y=y/count},contact=true,
        sent=contactLeg and contactLeg.sent,point=contactLeg and contactLeg.point},
        prior and not contactLeg and pick or nil
end

local function contactWithdrawal(at,loss,pick)
    local mode=bot:GetActiveMode()
    local admitted
    if not loss then loss,admitted=visibleOvermatch(at,mode,pick) end
    if not loss then return end
    if mode~=BOT_MODE_ATTACK and mode~=BOT_MODE_LANING and mode~=BOT_MODE_TEAM_ROAM
        and mode~=BOT_MODE_PUSH_TOWER_TOP and mode~=BOT_MODE_PUSH_TOWER_MID
        and mode~=BOT_MODE_PUSH_TOWER_BOT then return end
    if J.CanNotUseAction(bot) or bot:IsRooted() or J.HasAbilityCommitment(bot)
        or J.IsAttacking(bot) or bot:HasModifier("modifier_teleporting") then return end
    local function finish(u)
        return (J.IsValidHero(u) or J.IsValidBuilding(u)) and u:GetTeam()==GetOpposingTeam()
            and not u:IsInvulnerable() and not u:IsAttackImmune() and not bot:IsDisarmed()
            and GetUnitToUnitDistance(bot,u)<=J.GetAttackContactRange(bot,u)
            and u:GetHealth()<=u:GetActualIncomingDamage(bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)
    end
    if finish(bot:GetAttackTarget()) or finish(bot:GetTarget()) then return end
    local p,home=bot:GetLocation(),J.GetTeamFountain()
    local dx,dy=home.x-p.x,home.y-p.y
    local distance=math.sqrt(dx*dx+dy*dy)
    if distance<600 then return end
    local function safe(point)
        local x,y=point.x-p.x,point.y-p.y
        return x*(p.x-loss.pos.x)+y*(p.y-loss.pos.y)>=0
            and IsLocationPassable(Vector(p.x+x/2,p.y+y/2,p.z or 0)) and openExit(point)
    end
    local function step(x,y)
        local point=Vector(p.x+x,p.y+y,p.z or 0)
        if safe(point) then return point end
    end
    local hold=loss.sent and at-loss.sent<1 and mode==BOT_MODE_TEAM_ROAM
        and (bot:GetCurrentActionType()==BOT_ACTION_TYPE_MOVE_TO
            or (loss.contact and at-loss.sent<=0.10))
        and GetUnitToLocationDistance(bot,loss.point)>100 and safe(loss.point)
    dx,dy=600*dx/distance,600*dy/distance
    local k=math.sqrt(.5)
    local point=hold and loss.point or step(dx,dy) or step((dx-dy)*k,(dx+dy)*k)
        or step((dx+dy)*k,(dy-dx)*k)
    if not point then return end
    local reason=loss.contact and "visible-overmatch" or "lost-siege-cover"
    local risk={laneExit={reason=reason,loss=loss,
        pickedAt=admitted and admitted.pickedAt or at,
        selectionHandoff=admitted and admitted.selectionHandoff or nil,
        destination=point,justSubmitted=hold}}
    if not hold then J.TraceLaneSafety(bot,reason,risk,point) end
    return risk
end

function X.RetreatDecision(pick)
    local emergency,risk=J.ShouldDisengageLane(bot,pick)
    local at=DotaTime()
    if at<=12*60 or emergency or risk or not bot:IsAlive() then
        walk,exposure=nil,nil
        return emergency,risk
    end
    local loss=lostSiegeCover(at)
    local exit=confinedMove(at,pick)
    if exit then exposure=nil;return false,{laneExit=exit} end
    local urgent,towerRisk=towerFireExit(at,pick)
    if urgent or towerRisk then return urgent,towerRisk end
    return false,contactWithdrawal(at,loss,pick)
end

function GetDesire()
    local prior=wavePick
    wavePick=nil
    if prior~=false then idleSince=nil end
    channelPick=nil
    channelPending=false
    -- A query during the actual mode switch must not discard its fresh
    -- pending selection. Outside this mode, read a new live proposal.
    local handoff=bot:GetActiveMode()==BOT_MODE_TEAM_ROAM and selectedRetreat or false
    selectedRetreat = false
    if bot:IsAlive() then
        local emergency, risk = X.RetreatDecision(handoff)
        if emergency or (risk and risk.laneExit) then coveredSwing=nil end
        if emergency then
            if bot:HasModifier("modifier_teleporting") or not J.RequiresLaneRetreatRoute(bot)
                or J.GetLaneRetreatDestination(bot,risk)~=nil then
                selectedRetreat = receiveRetreatSelection(risk and risk.laneExit or true,"active-mode")
                return BOT_MODE_DESIRE_ABSOLUTE * 1.25
            end
            return BOT_MODE_DESIRE_NONE
        end
        if risk and risk.laneExit and risk.laneExit.breach and risk.laneExit.justSubmitted then
            return BOT_MODE_DESIRE_ABSOLUTE * 1.10
        end
        if risk and risk.laneExit and not J.CanNotUseAction(bot)
            and not bot:IsRooted() and not J.IsAttacking(bot) and not J.HasAbilityCommitment(bot) then
            selectedRetreat = receiveRetreatSelection(risk and risk.laneExit or true,"active-mode")
            return BOT_MODE_DESIRE_ABSOLUTE * 1.10
        end
        if retainCoveredSwing() then return BOT_MODE_DESIRE_ABSOLUTE*0.9 end
    else
        walk,exposure=nil,nil
        siegeAllies={}
        contactLeg=nil
        coveredSwing=nil
        bot.publicLaneRetreat = nil
        bot.publicTowerContact = nil
    end


	if not beInitDone 
	then
		beInitDone = true
		beTechies = string.find(botName, "techies")
		--if bot == GetTeamMember(5) and GetTeam() == TEAM_DIRE then beTechies = true end
		bePvNMode = J.Role.IsPvNMode()
		beSpecialCarry = X.IsSpecialCarry(bot)
		beSpecialSupport = X.IsSpecialSupport(bot)	
	end
	
	if not bot:IsAlive() or bot:GetCurrentActionType() == BOT_ACTION_TYPE_DELAY then
		return BOT_MODE_DESIRE_NONE;
	end
	
	--捡碎片
	if bot:GetLevel() > 15 then
		if DotaTime() >= droppedCheck + 2.0 then
			local mostCDHero = J.GetMostUltimateCDUnit();
			if mostCDHero ~= nil and mostCDHero:IsBot() and bot == mostCDHero and J.Item.GetEmptyInventoryAmount(bot) > 0 then
				local item = nil;
				local dropped = GetDroppedItemList();
				for _,drop in pairs(dropped) do
					if drop.item:GetName() == "item_refresher_shard" then
						item = drop;
						break;
					end
				end
				if item ~= nil then
					pickedItem = item;
					return BOT_MODE_DESIRE_VERYHIGH;
				end
			end
			
			
			droppedCheck = DotaTime();
		end	
		
		--交换奶酪格子
		if 	DotaTime() >= cheeseCheck + 2.0 and false
			and bot:GetActiveMode() ~= BOT_MODE_WARD 
		then
			local cSlot = bot:FindItemSlot('item_cheese');
			if bot:GetItemSlotType(cSlot) == ITEM_SLOT_TYPE_BACKPACK then
				local lessValItem = J.Item.GetMainInvLessValItemSlot(bot);
				if lessValItem ~= -1 then
					bot:ActionImmediate_SwapItems( cSlot, lessValItem );
				end
			end
			cheeseCheck = DotaTime();
		end
		
		--交换刷新格子
		if 	DotaTime() >= refShardCheck + 2.0 and false 
			and bot:GetActiveMode() ~= BOT_MODE_WARD 
		then
			local rSlot = bot:FindItemSlot('item_refresher_shard');
			if bot:GetItemSlotType(rSlot) == ITEM_SLOT_TYPE_BACKPACK then
				local lessValItem = J.Item.GetMainInvLessValItemSlot(bot);
				if lessValItem ~= -1 then
					bot:ActionImmediate_SwapItems( rSlot, lessValItem );
				end
			end
			refShardCheck = DotaTime();
		end
	end
	
	
	if GetGameMode() == GAMEMODE_1V1MID and bot:GetAssignedLane() ~= LANE_MID then
		return BOT_MODE_DESIRE_ABSOLUTE;
	end
	
	if beTechies or J.Role['bStopAction'] then return 2.0 end
	
	if botName == "npc_dota_hero_pugna" 
	then
		if cAbility == nil then cAbility = bot:GetAbilityByName( "pugna_life_drain" ) end;
		if cAbility:IsInAbilityPhase() or bot:IsChanneling() then
			return BOT_MODE_DESIRE_ABSOLUTE;
		end	
	elseif botName == "npc_dota_hero_drow_ranger"
		then
			if cAbility == nil then cAbility = bot:GetAbilityByName( "drow_ranger_multishot" ) end;
			if cAbility:IsInAbilityPhase() or bot:IsChanneling() then
				return BOT_MODE_DESIRE_ABSOLUTE;
			end	
	elseif botName == "npc_dota_hero_shadow_shaman"
		then
			if cAbility == nil then cAbility = bot:GetAbilityByName( "shadow_shaman_shackles" ) end;
			if cAbility:IsInAbilityPhase() or bot:IsChanneling() then
				return BOT_MODE_DESIRE_ABSOLUTE;
			end	
	end
	
    -- Recheck before the sticky target and tower-preparation bids.
    if targetUnit and (not X.CanBeAttacked(targetUnit) or towerTakesFirst(targetUnit) or not X.StillHasJointHit(targetUnit)) then releaseSelection(targetUnit) end
    if towerCreepMode and not coveredPush and towerCreep and (not X.CanBeAttacked(towerCreep) or towerTakesFirst(towerCreep)) then releaseSelection(towerCreep) end

    local npcTarget,targetDesire,joint=roleTarget()
    if npcTarget and not towerTakesFirst(npcTarget) then
        if coveredPush then noteCover("priority",towerCreep,"role-target");releaseSelection(towerCreep) end
        if joint or jointCreep~=npcTarget then jointCreep=joint and npcTarget or nil end
        targetUnit=npcTarget
        bot:SetTarget(npcTarget)
        return targetDesire
    end

	if bot:IsAlive() and bot:DistanceFromFountain() > 4600
	then
        if coveredPush then
            local allowed,reason=coveredWindow(towerCreep,coveredPush)
            if allowed then return BOT_MODE_DESIRE_ABSOLUTE*0.9 end
            noteCover("yield",towerCreep,reason)
            releaseSelection(towerCreep)
            return BOT_MODE_DESIRE_NONE
        end
		if towerTime ~= 0 and X.IsValid(towerCreep)
			and DotaTime() < towerTime + towerCreepTime
		then
			return BOT_MODE_DESIRE_ABSOLUTE *0.9;
		else
			towerTime = 0;
			towerCreepMode = false;
		end
		
        if (not coveredUntil or DotaTime()>=coveredUntil)
            and BOT_ACTION_TYPE_IDLE and bot:GetCurrentActionType()==BOT_ACTION_TYPE_IDLE
            and bot:GetLevel()>2 and bot:GetActiveMode()==BOT_MODE_LANING
            and DotaTime()>=0 and DotaTime()<600 and bot:GetAssignedLane()~=LANE_MID then
            local candidate=bot:GetNearbyTowers(1200,true)[1]
            if candidate then
                local ok,distance,range,speed=coveredWindow(candidate)
                if ok then
                    towerCreep,towerCreepMode=candidate,true
                    coveredPush={untilTime=DotaTime()+math.max(0,distance-range+25)/speed+bot:GetSecondsPerAttack()}
                    coveredUntil=coveredPush.untilTime
                    bot:SetTarget(candidate)
                    noteCover("selected",candidate,distance>range and "approach" or "in-range")
                    return BOT_MODE_DESIRE_ABSOLUTE*0.9
                end
            end
        end
		towerCreepTime,towerCreep = X.ShouldAttackTowerCreep(bot);
		if towerCreepTime ~= 0 and towerCreep ~= nil and not towerTakesFirst(towerCreep)
		then
			if towerTime == 0 then 
				towerTime = DotaTime(); 
				towerCreepMode = true;
			end
			bot:SetTarget(towerCreep);
			return BOT_MODE_DESIRE_ABSOLUTE *0.9;
		end
	end
    local sample=bot.publicLaneThreat
    if sample and sample.at==DotaTime() then
        channelPending=retainChannelAttack(sample.risk)
        if channelPending then return BOT_MODE_DESIRE_VERYHIGH end
        channelPick=channelHit(sample.risk)
        if channelPick then return BOT_MODE_DESIRE_VERYHIGH end
        wavePick=waveApproach(sample.risk,prior or nil)
        if wavePick then return BOT_MODE_DESIRE_HIGH end
    end
    return 0.0;
	
end


function OnStart()
    selectedRetreat=receiveRetreatSelection(selectedRetreat,"mode-start")
end

function OnEnd()
    contactLeg=nil
    walk,exposure=nil,nil
    idleSince,wavePick=nil,nil
    edgeStep=nil
    coveredSwing=nil
    local receipt=type(selectedRetreat)=="table" and selectedRetreat.selectionHandoff
    if type(receipt)=="table" then receipt.used=true end
    channelPick=nil
    jointCreep=nil
    if channelLeg then channelLeg.done=true;channelLeg.attackAt=nil end
    selectedRetreat = false
    if bot.publicLaneRetreat then bot.publicLaneRetreat.stationary=nil end
    if coveredPush then noteCover("yield",towerCreep,"mode-end") end
    coveredPush=nil

	pickedItem = nil;
    local current=bot:GetTarget()
    if current~=nil and (current==targetUnit or current==towerCreep) then bot:SetTarget(nil) end
    targetUnit=nil;
    towerCreep=nil;
	towerTime = 0;
	towerCreepTime = 0;
	towerCreepMode = false;
	
end


function Think()
    -- Recheck the shared decision before the only escape movement writer.
    local receipt=type(selectedRetreat)=="table" and selectedRetreat.selectionHandoff
    if not bot:IsAlive() then
        walk,exposure=nil,nil
        siegeAllies={}
        contactLeg=nil
        coveredSwing=nil
        if type(receipt)=="table" then receipt.used=true end
        selectedRetreat=false
        return
    end
    local proposal=type(selectedRetreat)=="table" and selectedRetreat.breach
    local emergency, risk = X.RetreatDecision(selectedRetreat)
    local exit = risk and risk.laneExit
    if type(selectedRetreat)=="table" and selectedRetreat.reason=="visible-overmatch" then
        local event
        if not J.IsFreshRetreatSelection(bot,selectedRetreat,DotaTime()) then
            event="contact-not-admitted"
        elseif not exit or exit.reason~="visible-overmatch" then
            event="contact-released"
        elseif DotaTime()-selectedRetreat.pickedAt>0.10 then
            event="contact-first-think-delayed"
        end
        if event then J.TraceLaneSafety(bot,event,{laneExit=selectedRetreat},exit and exit.destination) end
    end
    if type(receipt)=="table" then receipt.used=true end
    local alternate = bot.publicLaneRetreat and J.RecheckLaneRetreatProgress(bot,risk)
    if selectedRetreat or emergency or exit then
        coveredSwing=nil
        channelPick=nil
        if channelLeg then channelLeg.done=true;channelLeg.attackAt=nil end
        if coveredPush then noteCover("yield",towerCreep,"retreat");releaseSelection(towerCreep) end
        selectedRetreat = false
        if not emergency and not exit then return end
        -- A just-redirected order can still be queued while the engine
        -- switches action labels, even after a same-frame health refresh.
        if (exit and exit.justSubmitted)
            or (bot.publicLaneRetreat and bot.publicLaneRetreat.redirectedAt==DotaTime()) then return end
        if emergency and bot:HasModifier("modifier_teleporting") then
            bot:Action_ClearActions(true)
        end
        if J.CanNotUseAction(bot, emergency) or bot:IsRooted() or J.HasAbilityCommitment(bot)
            or (not emergency and J.IsAttacking(bot)) then return end
        if not emergency and not alternate and (proposal or (exit and exit.breach)) then
            if proposal and exit and exit.breach==proposal then
                walk={sent=DotaTime(),breach=proposal,point=exit.destination,
                    limit=2*bot:GetSecondsPerAttack()+0.5}
                bot:Action_AttackUnit(proposal,false)
                J.TraceLaneSafety(bot,"confined-ward-submitted",risk,proposal:GetLocation())
            end
            return
        end
        if not alternate and exit and exit.reason == "finish-retreat-leg"
            and bot:GetCurrentActionType() == BOT_ACTION_TYPE_MOVE_TO then return end
        local destination = alternate or J.GetLaneRetreatDestination(bot,risk)
        if destination==nil then return end
        if emergency and bot:NumQueuedActions() > 0 then bot:Action_ClearActions(true) end
        targetUnit = nil
        bot:SetTarget(nil)
        bot.publicLaneFieldExit = risk.fieldPresent and not (exit and exit.midField) or nil
        bot:Action_MoveToLocation(destination)
        if exit and exit.loss then
            exit.loss.sent,exit.loss.point=DotaTime(),destination
            if exit.loss.contact then contactLeg=exit.loss end
        end
        if exit and exit.unattended and exposure then
            exposure.sent,exposure.point=DotaTime(),destination
            exposure.best,exposure.progress=GetUnitToUnitDistance(bot,exit.siegeTower),exposure.sent
        end
        if exit and exit.reason=="confined-move" then
            walk.sent,walk.point=DotaTime(),destination
        end
        J.NoteLaneRetreatSubmission(bot, destination, risk, alternate~=nil)
        J.TraceLaneSafety(bot, "retreat-move-submitted", risk, destination)
        return
    end
    if retainCoveredSwing() then return end


	if ( GetGameMode() == GAMEMODE_1V1MID and bot:GetAssignedLane() ~= LANE_MID )
		or beTechies 
	then
		if bot:GetAnimActivity() ~= ACTIVITY_IDLE
		then 
			bot:Action_ClearActions(true) 
		end
		return
	end
	
    if coveredPush then
        if J.CanNotUseAction(bot) then noteCover("yield",towerCreep,"action");releaseSelection(towerCreep); return end
        stepToCoveredTower(towerCreep,coveredPush)
        return
    end
	if J.CanNotUseAction(bot) then return end
	
    if channelPending then
        local still=retainChannelAttack(risk)
        channelPending=false
        if still=="cancel" and bot:GetActiveMode()==BOT_MODE_TEAM_ROAM and not J.IsAttacking(bot) then
            bot:Action_ClearActions(false)
            channelLeg.attackAt=nil
        end
        return
    end
    if channelPick then
        local expected=channelPick
        channelPick=nil
        submitChannelHit(expected,risk)
        return
    end
    if wavePick then
        local nextStep=waveApproach(risk,wavePick)
        wavePick=nil
        if nextStep then
            steppedUnit=nextStep.unit
            bot:Action_MoveToLocation(nextStep.point)
            if bot.xingyiLaneSafetyTrace then
                print(string.format("[XY idle-wave] t=%.3f hero=%s creep=%s distance=%.1f step=%.1f",
                    DotaTime(),botName,nextStep.unit:GetUnitName(),nextStep.distance,nextStep.step))
            end
        end
        return
    end
    if towerCreepMode
    then
		X.SubmitSelectedAttack(towerCreep,"tower-creep");
		return;	
	end

	if pickedItem ~= nil then
		if not pickedItem.item:IsNull() then  print(botName.." picking up item"..pickedItem.item:GetName()); end
		if GetUnitToLocationDistance(bot, pickedItem.location) > 500 then
			bot:Action_MoveToLocation(pickedItem.location);
			return
		else
			bot:Action_PickUpItem(pickedItem.item);
			return
		end
	end
	
	if (beSpecialCarry or beSpecialSupport)
		and targetUnit ~= nil
	then
		X.SubmitSelectedAttack(targetUnit,"selected");
		return;	
	end
	
end


-- A walking deny can outlive the opportunity that selected it. Only
-- reconsider it at submission, using current claims and the same tower ETA.
-- A previously selected deny is rechecked only by its existing writer.
-- A contested flagbearer can become a one-hit last hit during the approach.
local function contestedFlag(creep,deny,distance,range,damage,risk)
    if not J.IsKeyWordUnit("flagbearer",creep) or J.IsKeyWordUnit("flagbearer",deny)
        or not risk.damage or bot:GetHealth()-risk.damage<bot:GetMaxHealth()*0.30
        or not J.CanKillTarget(creep,damage,DAMAGE_TYPE_PHYSICAL) then return false end
    local point=bot:GetAttackPoint()/math.max(0.01,bot:GetAttackSpeed())
    if GameTime()-bot:GetLastAttackTime()<bot:GetSecondsPerAttack()-point then return false end
    if distance>range then
        -- Never extend a walk or head elsewhere. Allow only a ready melee
        -- swing on the same short approach, outside enemy tower reach.
        if range>=326 or distance>GetUnitToUnitDistance(bot,deny)
            or GetUnitToUnitDistance(creep,deny)>range then return false end
        for _,tower in pairs(bot:GetNearbyTowers(1600,true)) do
            if J.IsValidBuilding(tower) and GetUnitToUnitDistance(tower,bot)<=
                tower:GetAttackRange()+distance-range+32 then return false end
        end
    end
    for _,enemy in pairs(bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE)) do
        if J.IsValidHero(enemy) and enemy:GetTeam()==GetOpposingTeam() and not J.IsSuspiciousIllusion(enemy)
            and not enemy:IsDisarmed() and not enemy:IsStunned() and not enemy:IsHexed()
            and GetUnitToUnitDistance(enemy,creep)<=enemy:GetAttackRange()+50 then return true end
    end
    return false
end

local function lastHitBeforeDeny(deny,risk)
    local range=bot:GetAttackRange()
    if risk.unsafe or risk.fieldPresent or risk.laneExit or risk.disengage
        or bot:GetActiveMode()==BOT_MODE_RETREAT or bot:GetAttackTarget()~=nil
        or X.CanNotUseAttack(bot) or (J.GetHP(bot)<=0.5 and bot:WasRecentlyDamagedByAnyHero(2.0))
        or not X.IsModeSuitToHitCreep(bot) or X.HasHumanAlly(bot) then return nil end
    local damage=X.GetAttackDamageToCreep(bot)-(beSpecialSupport and 2 or 1.2)
    local walking=GetUnitToUnitDistance(bot,deny)>range+50
    local radius=range<326 and range+50+0.10*bot:GetCurrentMovementSpeed() or range
    local towerHit
    for _,creep in pairs(bot:GetNearbyLaneCreeps(radius,true)) do
        if X.CanBeAttacked(creep) and J.IsUnownedLaneCreep(creep) and creep:GetTeam()==GetOpposingTeam() then
            local distance=GetUnitToUnitDistance(bot,creep)
            if distance<=radius and (J.IsKeyWordUnit("flagbearer",creep) or (walking and distance<=range)) then
                local strike=singleLaneDamage(bot,creep,damage)
                local hit=J.GetLaneTowerLastHit(bot,creep,strike)
                if hit and hit.canLastHit and not alreadyCovered(creep) then
                    if contestedFlag(creep,deny,distance,range,strike,risk) then return creep,"flag" end
                    if not towerHit and walking and distance<=range and hit.towerDamage>0 then towerHit=creep end
                end
            end
        end
    end
    return towerHit,"tower"
end



-- Both existing Think attack paths share the same final public eligibility
-- check. A discarded Lua selection never cancels an engine swing or a queue.
-- Let SkillsComplement run first for one tick only. The selected
-- creep stays explicit for its fresh check. Never cast or queue here.
local deferredDeny
local function reserveCoverTick(unit)
    if botName~="npc_dota_hero_skeleton_king" or unit:GetTeam()~=bot:GetTeam()
        or not J.IsUnownedLaneCreep(unit) or bot:GetTarget()~=unit then return false end
    if deferredDeny and deferredDeny.unit==unit then return deferredDeny.at==DotaTime() end
    local blast=bot:GetAbilityByName("skeleton_king_hellfire_blast")
    if not blast or J.ShouldSaveReincarnationMana(bot,blast,bot:GetAbilityByName("skeleton_king_reincarnation"))
        or not J.GetLaneDenyCover(bot,blast,unit) then return false end
    deferredDeny={at=DotaTime(),unit=unit}
    if bot.xingyiLaneSafetyTrace then
        print(string.format("[XY deny-cover] t=%.3f hero=%s stage=wait creep=%s",DotaTime(),botName,unit:GetUnitName()))
    end
    return true
end

-- Clip an uncovered walk at the tower boundary. A moving creep can
-- come to us. Never issue an attack order that can chase it past the edge.
-- Recompute from visible geometry on every selection and submission.
local function towerFarmEdge(unit)
    if unit:GetTeam()~=GetOpposingTeam() or not J.IsUnownedLaneCreep(unit)
        or bot:GetAttackRange()>=326 or not J.RequiresLaneRetreatRoute(bot)
        or J.IsAttacking(bot) or DotaTime()>=600 then return end
    local reach=J.GetAttackContactRange(bot,unit)
    local distance=GetUnitToUnitDistance(bot,unit)
    if distance<=reach then return end
    local limit=distance-reach
    local exposed=false
    for _,tower in pairs(bot:GetNearbyTowers(1600,true)) do
        if J.IsValidBuilding(tower) and openingEnemyTower(tower)
            and not tower:IsDisarmed() and not tower:IsStunned() then
            local tank=tower:GetAttackTarget()
            if not tank or tank==bot or tank:IsNull() or not tank:CanBeSeen() or not tank:IsAlive() then
                local radius=J.GetAttackContactRange(tower,bot)
                local free=GetUnitToUnitDistance(bot,tower)-radius
                if free>0 and free<=limit then
                    local a,b,c=bot:GetLocation(),unit:GetLocation(),tower:GetLocation()
                    local k=1-reach/distance
                    local x,y=a.x+k*(b.x-a.x)-c.x,a.y+k*(b.y-a.y)-c.y
                    if x*x+y*y<=radius*radius then
                        limit=free
                        exposed=true
                    end
                end
            end
        end
    end
    if not exposed then return end
    if edgeStep and edgeStep.unit==unit and DotaTime()>=edgeStep.deadline then return "skip" end
    if not J.IsRunning(unit) or unit:IsRooted() or unit:IsStunned()
        or not unit:IsFacingLocation(bot:GetLocation(),30) then return "skip" end
    local closing=unit:GetCurrentMovementSpeed()*math.cos(math.rad(30))
    if closing<=0 or distance-reach-limit>closing*bot:GetSecondsPerAttack() then return "skip" end
    local point=J.GetLocationTowardDistanceLocation(bot,unit:GetLocation(),math.max(0,limit-1))
    if not IsLocationPassable(point) then return "skip" end
    return "edge",point
end

function X.SubmitSelectedAttack(unit, source)
    local blocked=bot:IsDisarmed() or bot:IsHexed() or X.WillBreakInvisible(bot)
        or bot:GetCurrentActionType()==BOT_ACTION_TYPE_DELAY
    if blocked or not X.CanBeAttacked(unit) then
        releaseSelection(unit)
        if bot.xingyiLaneSafetyTrace==true then
            local at=DotaTime()
            if bot.publicAttackCommitTraceAt==nil or at-bot.publicAttackCommitTraceAt>=1 then
                bot.publicAttackCommitTraceAt=at
                local name="unavailable"
                if unit~=nil and not unit:IsNull() and unit:CanBeSeen() then name=unit:GetUnitName() end
                print(string.format("[XY attack-commit] t=%.3f hero=%s mode=%d source=%s target=%s result=%s",at,bot:GetUnitName(),bot:GetActiveMode(),source,name,blocked and "caster-blocked" or "target-invalid"))
            end
        end
        return false
    end
    if openingEnemyTower(unit) and J.IsAttacking(bot) then return false end
    local window = J.GetLaneTowerLastHit(bot, unit)
    if window and window.locked then return false end
    if window and window.expires then
        releaseSelection(unit)
        return false
    end
    local sample=bot.publicLaneThreat
    local risk=sample and sample.at==DotaTime() and sample.risk
    if source=="selected" and unit==targetUnit and risk and risk.sideLaneRetreatRouting
        and unit:GetTeam()==bot:GetTeam() and J.IsUnownedLaneCreep(unit) then
        if J.IsAttacking(bot) or bot:GetTarget()~=unit then return false end
        local replacement,why=lastHitBeforeDeny(unit,risk)
        if replacement then
            if bot.xingyiLaneSafetyTrace==true then
                local event=why=="flag" and "flag-switch" or "tower-switch"
                print(string.format("[XY %s] t=%.3f hero=%s deny=%s target=%s hp=%d",event,
                    DotaTime(),bot:GetUnitName(),unit:GetUnitName(),replacement:GetUnitName(),replacement:GetHealth()))
            end
            unit=replacement
            jointCreep=nil
            targetUnit=unit
            bot:SetTarget(unit)
        end
    end
    if source=="selected" and unit==jointCreep and not X.StillHasJointHit(unit) then
        releaseSelection(unit)
        return false
    end
    if source=="selected" or source=="tower-creep" then
        local edge,point=towerFarmEdge(unit)
        if edge then
            if edge=="skip" then releaseSelection(unit);return false end
            if J.CanNotUseAction(bot) or bot:IsRooted() or J.HasAbilityCommitment(bot) then return false end
            if edgeStep and edgeStep.unit==unit then return false end
            edgeStep={unit=unit,deadline=DotaTime()+bot:GetSecondsPerAttack()}
            if bot.xingyiLaneSafetyTrace then
                print(string.format("[XY tower-edge] t=%.3f hero=%s creep=%s distance=%.1f step=%.1f",
                    DotaTime(),botName,unit:GetUnitName(),GetUnitToUnitDistance(bot,unit),GetUnitToLocationDistance(bot,point)))
            end
            bot:Action_MoveToLocation(point)
            return false
        end
    end
    edgeStep=nil
    if reserveCoverTick(unit) then return false end
    bot:Action_AttackUnit(unit,true)
    return true
end

function X.SupportFindTarget( bot )
	
	if X.CanNotUseAttack(bot) or DotaTime() < 0 then return nil,0 end
	
	local IsModeSuitHit = X.IsModeSuitToHitCreep(bot);
	local nAttackRange = bot:GetAttackRange() + 50;
	if nAttackRange > 1200 then nAttackRange = 1200 end
	
	
	local nTarget = J.GetProperTarget(bot);	
	local botHP   = bot:GetHealth()/bot:GetMaxHealth();
	local botMode = bot:GetActiveMode();
	local botLV   = bot:GetLevel();
	local botAD   = bot:GetAttackDamage();
	local botBAD  = X.GetAttackDamageToCreep(bot) - 1; 
	
	
	if X.CanBeAttacked(nTarget) and nTarget == targetUnit
	   and GetUnitToUnitDistance(bot,nTarget) <= 1600
	then
	    if nTarget:GetTeam() == bot:GetTeam() 
		then
			if nTarget:GetHealth() > X.GetLastHitHealth(bot,nTarget)
			then
				return nTarget,BOT_MODE_DESIRE_VERYHIGH * 1.08;
			end
			
			return nTarget,BOT_MODE_DESIRE_VERYHIGH * 1.04;
		end	
		
		if nTarget:IsCourier() 
			and GetUnitToUnitDistance(bot,nTarget) <= nAttackRange + 300
		then
			return nTarget,BOT_MODE_DESIRE_ABSOLUTE *1.5;
		end
		
		if nTarget:IsHero() 
		   and (bot:GetCurrentMovementSpeed() < 300 or botLV >= 25)
		then	
		    return nTarget,BOT_MODE_DESIRE_ABSOLUTE *1.2;
		end
		
		if not nTarget:IsHero() 
		   and GetUnitToUnitDistance(bot,nTarget) < nAttackRange +50
		then
			return nTarget,BOT_MODE_DESIRE_ABSOLUTE *0.98;
		end
		
		if not nTarget:IsHero() 
		   and GetUnitToUnitDistance(bot,nTarget) > nAttackRange +300
		then
			return nTarget,BOT_MODE_DESIRE_ABSOLUTE *0.7;
		end
		
		return nTarget,BOT_MODE_DESIRE_ABSOLUTE *0.96;
	end
	
	
	local enemyCourier = X.GetEnemyCourier(bot, nAttackRange + botLV * 2 + 20 );
	if enemyCourier ~= nil 
		and not enemyCourier:IsAttackImmune()
		and not enemyCourier:IsInvulnerable()
	then
		return enemyCourier,BOT_MODE_DESIRE_ABSOLUTE * 1.5; 
	end		
	
	
	if botMode == BOT_MODE_RETREAT
	   and botLV > 9
	   and not X.CanBeInVisible(bot)
	   and X.ShouldNotRetreat(bot)
	then
	    nTarget = X.WeakestUnitCanBeAttacked(true, true, nAttackRange + 50, bot)
		if nTarget ~= nil 
		then 
		    return nTarget,BOT_MODE_DESIRE_ABSOLUTE * 1.09; 
		end			    
	end
		
	
	local attackDamage = botBAD - 1;
	if  IsModeSuitHit
		and not X.HasHumanAlly( bot )
		and ( botHP > 0.5 or not bot:WasRecentlyDamagedByAnyHero(2.0) )
	then
		local nBonusRange = 400;
		if botLV > 12 then nBonusRange = 300; end
		if botLV > 20 then nBonusRange = 200; end

		nTarget = X.GetNearbyLastHitCreep(false, true, attackDamage, nAttackRange + nBonusRange, bot); -----**************
		if nTarget ~= nil 
		then		
			return nTarget,BOT_MODE_DESIRE_ABSOLUTE; 
		end		
		
		local nEnemyTowers = bot:GetNearbyTowers(nAttackRange + 150,true);
		if X.CanBeAttacked(nEnemyTowers[1])
		   and J.IsWithoutTarget(bot)
		   and X.IsLastHitCreep(nEnemyTowers[1],botAD * 2)
		then 
			return nEnemyTowers[1],BOT_MODE_DESIRE_ABSOLUTE; 
		end	
		
		local nNeutrals = bot:GetNearbyNeutralCreeps(nAttackRange + 150);
		local nAllies = bot:GetNearbyHeroes(1300,false,BOT_MODE_NONE); -----***************
		if J.IsWithoutTarget(bot)
			and botMode ~= BOT_MODE_FARM 
			and #nNeutrals > 0
			and #nAllies <= 1 ----******************
		then			
			for i = 1,#nNeutrals
			do	
				if X.CanBeAttacked(nNeutrals[i])
					and not X.IsAllysTarget(nNeutrals[i])
					and X.IsLastHitCreep(nNeutrals[i],attackDamage)
				then 
					return nNeutrals[i],BOT_MODE_DESIRE_ABSOLUTE; 
				end	
			end
		end
	end
	
	
	local denyDamage = botAD + 3
	local nNearbyEnemyHeroes = bot:GetNearbyHeroes(750,true,BOT_MODE_NONE); -----------*************
	if  IsModeSuitHit 
		and bot:GetLevel() <= 8
		and bot:GetNetWorth() < 13998   -----------*************
		and ( botHP > 0.38 or not bot:WasRecentlyDamagedByAnyHero(3.0))
		and (nNearbyEnemyHeroes[1] == nil or nNearbyEnemyHeroes[1]:GetLevel() < 10) -----------*************
		and bot:DistanceFromFountain() > 3800
		and J.GetDistanceFromEnemyFountain(bot) > 5000
	then
		local nWillAttackCreeps = X.GetExceptRangeLastHitCreep(true, attackDamage *1.5, 0, nAttackRange +60, bot);
		if nWillAttackCreeps == nil 
			or denyDamage > 130
			or not X.IsOthersTarget(nWillAttackCreeps)
			or not X.IsMostAttackDamage(bot)
		then
			nTarget = X.GetNearbyLastHitCreep(false, false, denyDamage, nAttackRange +300, bot); 
			if nTarget ~= nil then 	
				return nTarget,BOT_MODE_DESIRE_ABSOLUTE *0.97; 
			end		
		end
		
		local nAllyTowers = bot:GetNearbyTowers(nAttackRange + 300,false);
		if J.IsWithoutTarget(bot)
		   and #nAllyTowers > 0
		then
			if X.CanBeAttacked(nAllyTowers[1])
			   and J.GetHP(nAllyTowers[1]) < 0.08
			   and X.IsLastHitCreep(nAllyTowers[1],denyDamage * 3)
			then 
				return nAllyTowers[1],BOT_MODE_DESIRE_ABSOLUTE; 
			end	
		end
	end
		
	
	if  IsModeSuitHit 
		and bot:GetLevel() <= 7
		and X.CanAttackTogether(bot)
		and (nNearbyEnemyHeroes[1] == nil or nNearbyEnemyHeroes[1]:GetLevel() < 12)
		and bot:DistanceFromFountain() > 3800
		and J.GetDistanceFromEnemyFountain(bot) > 5000
	 then
        local creep,desire,joint=X.GetJointCreepTarget(denyDamage)
        if creep then return creep,desire,joint end
    end

    local nNearbyEnemyHeroes = bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE);
	local nEnemyLaneCreep = bot:GetNearbyLaneCreeps(1200, true);
	local nWillAttackCreeps = X.GetExceptRangeLastHitCreep(true, attackDamage *1.2, 0, nAttackRange + 120, bot);
	if  IsModeSuitHit
		and botLV >= 6  -----------*************
		and nNearbyEnemyHeroes[1] == nil
		and ( attackDamage > 108 or bot:GetSecondsPerAttack() < 0.7 ) -----------*************
		and ( nWillAttackCreeps == nil or not X.IsMostAttackDamage(bot) or not X.IsOthersTarget(nWillAttackCreeps))
	then
		
		local nEnemyTowers = bot:GetNearbyTowers(900,true);
		
		local nTwoHitCreeps = bot:GetNearbyLaneCreeps(nAttackRange +150, true);
		for _,creep in pairs(nTwoHitCreeps)
		do
			if X.CanBeAttacked(creep)
			   and not X.IsLastHitCreep(creep,attackDamage *1.2)
			   and not X.IsOthersTarget(creep)
			then
				local nAllyLaneCreep = bot:GetNearbyLaneCreeps(600, false);
				if X.IsLastHitCreep(creep,attackDamage *2)
				then
					return creep,BOT_MODE_DESIRE_ABSOLUTE;
				elseif X.IsLastHitCreep(creep,attackDamage *3 - 5) 
						and #nAllyLaneCreep == 0 and botLV >= 3						
					then
						return creep,BOT_MODE_DESIRE_ABSOLUTE *0.9;
				end
			end
		end
				
		if  bot:DistanceFromFountain() > 3800 
			and not bePvNMode and bot:GetLevel() <= 6
			and J.GetDistanceFromEnemyFountain(bot) > 5000
			and nEnemyTowers[1] == nil
			and bot:GetNetWorth() < 19800
			and denyDamage > 110
		then
			local nTwoHitDenyCreeps = bot:GetNearbyCreeps(nAttackRange +120, false);
			for _,creep in pairs(nTwoHitDenyCreeps)
			do
				if X.CanBeAttacked(creep)
				   and creep:GetHealth()/creep:GetMaxHealth() < 0.5
				   and X.IsLastHitCreep(creep,denyDamage *2)
				   and ( not X.IsLastHitCreep(creep,denyDamage *1.2) or #nEnemyLaneCreep == 0 )
				   and not X.IsOthersTarget(creep)
				then
					return creep,BOT_MODE_DESIRE_ABSOLUTE;
				end			
			end
		end	
		
	end	 
	 
    return nil,0;   
end	


function X.CarryFindTarget( bot )
	
	if X.CanNotUseAttack(bot) or DotaTime() < 0 then return nil,0 end
	
	local IsModeSuitHit = X.IsModeSuitToHitCreep(bot);
	local nAttackRange = bot:GetAttackRange() + 50;
	if nAttackRange > 1170 then nAttackRange = 1170 end
	if botName == "npc_dota_hero_templar_assassin" then nAttackRange = nAttackRange + 100 end;
	
	
	local nTarget = J.GetProperTarget(bot);	
	local botHP   = bot:GetHealth()/bot:GetMaxHealth();
	local botMode = bot:GetActiveMode();
	local botLV   = bot:GetLevel();
	local botAD   = bot:GetAttackDamage() - 0.8;
	local botBAD  = X.GetAttackDamageToCreep(bot) - 1.2; 
	
	
	if  X.CanBeAttacked(nTarget) and nTarget == targetUnit
		and GetUnitToUnitDistance(bot,nTarget) <= 1600
	then
	    if nTarget:GetTeam() == bot:GetTeam() 
		then
			if nTarget:GetHealth() > X.GetLastHitHealth(bot,nTarget)
			then
				return nTarget,BOT_MODE_DESIRE_VERYHIGH * 1.08;
			end
			
			return nTarget,BOT_MODE_DESIRE_VERYHIGH * 1.04;
		end	
		
		if nTarget:IsCourier() 
			and GetUnitToUnitDistance(bot,nTarget) <= nAttackRange + 300
		then
			return nTarget,BOT_MODE_DESIRE_ABSOLUTE *1.5;
		end
		
		if nTarget:IsHero() 
		   and (bot:GetCurrentMovementSpeed() < 300 or botLV >= 25)
		then
			if botName == "npc_dota_hero_antimage"
			then
				local bAbility = bot:GetAbilityByName("antimage_blink");
				if bAbility ~= nil and bAbility:IsFullyCastable()
				then
					return nil,BOT_MODE_DESIRE_NONE;
				end
			end		
		    return nTarget,BOT_MODE_DESIRE_ABSOLUTE *1.2;
		end
		
		if not nTarget:IsHero() 
		   and GetUnitToUnitDistance(bot,nTarget) < nAttackRange +50
		then
			return nTarget,BOT_MODE_DESIRE_ABSOLUTE *0.98;
		end
		
		if not nTarget:IsHero() 
		   and GetUnitToUnitDistance(bot,nTarget) > nAttackRange +300
		then
			return nTarget,BOT_MODE_DESIRE_ABSOLUTE *0.7;
		end
		
		return nTarget,BOT_MODE_DESIRE_ABSOLUTE *0.96;
	end
	
	
	if bot:HasModifier('modifier_phantom_lancer_phantom_edge_boost')
	then
		return nil,0 
	end
	
	
	local enemyCourier = X.GetEnemyCourier(bot, nAttackRange + botLV * 2 + 30);
	if enemyCourier ~= nil
		and not enemyCourier:IsAttackImmune()
		and not enemyCourier:IsInvulnerable()
	then
		return enemyCourier,BOT_MODE_DESIRE_ABSOLUTE * 1.5; 
	end		
	
	
	if botMode == BOT_MODE_RETREAT
	   and botName ~= "npc_dota_hero_bristleback"
	   and botLV > 9
	   and not X.CanBeInVisible(bot)
	   and X.ShouldNotRetreat(bot)
	then
	    nTarget = X.WeakestUnitCanBeAttacked(true, true, nAttackRange + 50, bot)
		if nTarget ~= nil 
		then 
		    return nTarget,BOT_MODE_DESIRE_ABSOLUTE * 1.09; 
		end			    
	end
		
	
	local cItem = J.IsItemAvailable("item_echo_sabre")
    if  cItem ~= nil and (cItem:IsFullyCastable() or cItem:GetCooldownTimeRemaining() < bot:GetAttackPoint() +0.8)
		and IsModeSuitHit
		and (botHP > 0.35 or not bot:WasRecentlyDamagedByAnyHero(1.0))
	then
		
		local echoDamage = botBAD *2;
		
		if (cItem:IsFullyCastable() or cItem:GetCooldownTimeRemaining() <  bot:GetAttackPoint())
		then
			nTarget = X.GetNearbyLastHitCreep(true, true, echoDamage, 350, bot, true);
			if nTarget ~= nil then return nTarget,BOT_MODE_DESIRE_ABSOLUTE *0.98; end		
		end
		
		local nEnemyTowers = bot:GetNearbyTowers(1000,true);			
		if (cItem:IsFullyCastable() or cItem:GetCooldownTimeRemaining() <  bot:GetAttackPoint() +0.8)
			and #nEnemyTowers == 0
		then
			for i=400, 580, 60 do
				nTarget = X.GetExceptRangeLastHitCreep(true, echoDamage, 350, i, bot);
				if nTarget ~= nil 
				   then return nTarget,BOT_MODE_DESIRE_HIGH; end					
			end
		end
	end
	
	
	local attackDamage = botBAD;
	if  IsModeSuitHit
		and not X.HasHumanAlly( bot )
		and ( botHP > 0.5 or not bot:WasRecentlyDamagedByAnyHero(2.0))
	then
		local nBonusRange = carryScanBonus(botLV)

		nTarget = X.GetNearbyLastHitCreep(true, true, attackDamage, nAttackRange + nBonusRange, bot); 
		if nTarget ~= nil 
		then
			return nTarget,BOT_MODE_DESIRE_ABSOLUTE; 
		end	
	end
		
	
	local denyDamage = botAD + 3
	local nNearbyEnemyHeroes = bot:GetNearbyHeroes(650,true,BOT_MODE_NONE);
	if  IsModeSuitHit 
		and ( botHP > 0.38 or not bot:WasRecentlyDamagedByAnyHero(3.0))
		and (nNearbyEnemyHeroes[1] == nil or nNearbyEnemyHeroes[1]:GetLevel() < 12)
		and bot:DistanceFromFountain() > 3800
		and J.GetDistanceFromEnemyFountain(bot) > 5000
	then
	
		if bot:GetLevel() <= 8
		then
			local nWillAttackCreeps = X.GetExceptRangeLastHitCreep(true, attackDamage *1.5, 0, nAttackRange +60, bot);
			if nWillAttackCreeps == nil 
				or denyDamage > 130
				or not X.IsOthersTarget(nWillAttackCreeps)
				or not X.IsMostAttackDamage(bot)
			then
				nTarget = X.GetNearbyLastHitCreep(false, false, denyDamage, nAttackRange +300, bot); 
				if nTarget ~= nil then 	
					return nTarget,BOT_MODE_DESIRE_ABSOLUTE *0.97; 
				end		
			end
		end
		

		local nAllyTowers = bot:GetNearbyTowers(nAttackRange + 300, false);
		if J.IsWithoutTarget(bot)
		   and #nAllyTowers > 0
		then
			if X.CanBeAttacked(nAllyTowers[1])
			   and J.GetHP(nAllyTowers[1]) < 0.05
			   and X.IsLastHitCreep(nAllyTowers[1],denyDamage * 3)
			then 
				return nAllyTowers[1],BOT_MODE_DESIRE_ABSOLUTE; 
			end	
		end
	end
		
	if  IsModeSuitHit 
		and bot:GetLevel() <= 8
		and X.CanAttackTogether(bot)
		and (nNearbyEnemyHeroes[1] == nil or nNearbyEnemyHeroes[1]:GetLevel() < 12)
		and bot:DistanceFromFountain() > 3800
		and J.GetDistanceFromEnemyFountain(bot) > 5000
	 then
        local creep,desire,joint=X.GetJointCreepTarget(denyDamage)
        if creep then return creep,desire,joint end
    end

    local nNearbyEnemyHeroes = bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE);
	local nEnemyLaneCreep = bot:GetNearbyLaneCreeps(1200, true);
	local nWillAttackCreeps = X.GetExceptRangeLastHitCreep(true, attackDamage *1.2, 0, nAttackRange + 120, bot);
	if  IsModeSuitHit
		and botLV >= 8
		and nNearbyEnemyHeroes[1] == nil
		and ( attackDamage > 118 or bot:GetSecondsPerAttack() < 0.7 )
		and ( nWillAttackCreeps == nil or not X.IsMostAttackDamage(bot) or not X.IsOthersTarget(nWillAttackCreeps))
	then
		
		local nEnemyTowers = bot:GetNearbyTowers(900,true);
		if botName ~= "npc_dota_hero_templar_assassin"
		then
		
			local nTwoHitCreeps = bot:GetNearbyLaneCreeps(nAttackRange +150, true);
			for _,creep in pairs(nTwoHitCreeps)
			do
				if X.CanBeAttacked(creep)
				   and not X.IsLastHitCreep(creep,attackDamage *1.2)
				   and not X.IsOthersTarget(creep)
				then
					local nAllyLaneCreep = bot:GetNearbyLaneCreeps(600, false);
					if X.IsLastHitCreep(creep,attackDamage *2)
					then
						return creep,BOT_MODE_DESIRE_ABSOLUTE;
					elseif X.IsLastHitCreep(creep,attackDamage *3 - 5) 
							and #nAllyLaneCreep == 0 and botLV >= 3						
						then
							return creep,BOT_MODE_DESIRE_ABSOLUTE *0.9;
					end
				end
			end
			
		end
		
		if  bot:DistanceFromFountain() > 3800 
			and not bePvNMode and bot:GetLevel() <= 6
			and J.GetDistanceFromEnemyFountain(bot) > 5000
			and nEnemyTowers[1] == nil
			and bot:GetNetWorth() < 19800
			and denyDamage > 110
		then
			local nTwoHitDenyCreeps = bot:GetNearbyCreeps(nAttackRange +120, false);
			for _,creep in pairs(nTwoHitDenyCreeps)
			do
				if X.CanBeAttacked(creep)
				   and creep:GetHealth()/creep:GetMaxHealth() < 0.5
				   and X.IsLastHitCreep(creep,denyDamage *2)
				   and ( not X.IsLastHitCreep(creep,denyDamage *1.2) or #nEnemyLaneCreep == 0 )
				   and not X.IsOthersTarget(creep)
				then
					return creep,BOT_MODE_DESIRE_ABSOLUTE;
				end			
			end
		end	
		

		local nEnemysCreeps = bot:GetNearbyCreeps(1600,true)
		local nAttackAlly = J.GetSpecialModeAllies(bot, 2500, BOT_MODE_ATTACK);
		local nTeamFightLocation = J.GetTeamFightLocation(bot);
		local nDefendLane,nDefendDesire = J.GetMostDefendLaneDesire();
		if  X.CanBeAttacked(nEnemysCreeps[1])
			and bot:GetHealth() > 300
			and not X.IsAllysTarget(nEnemysCreeps[1])
			and not J.IsRoshan(nEnemysCreeps[1])
			and (nEnemysCreeps[1]:GetTeam() == TEAM_NEUTRAL or attackDamage > 110)
			and ( not nEnemysCreeps[1]:IsAncientCreep() or attackDamage > 150 )
			and ( not J.IsKeyWordUnit("warlock", nEnemysCreeps[1]) or J.GetHP(bot) > 0.58 )		
			and ( nTeamFightLocation == nil or GetUnitToLocationDistance(bot,nTeamFightLocation) >= 3000 )
			and ( nDefendDesire <= 0.8 )
			and botMode ~= BOT_MODE_FARM
			and botMode ~= BOT_MODE_RUNE
			and botMode ~= BOT_MODE_LANING
			and botMode ~= BOT_MODE_ASSEMBLE
			and botMode ~= BOT_MODE_SECRET_SHOP
			and botMode ~= BOT_MODE_SIDE_SHOP
			and botMode ~= BOT_MODE_WARD
			and GetRoshanDesire() < BOT_MODE_DESIRE_HIGH	
			and not bot:WasRecentlyDamagedByAnyHero(2.0)
			and bot:GetAttackTarget() == nil
			and botLV >= 10
			and #nAttackAlly == 0
			and #nEnemyTowers == 0
		then
		
			if nEnemysCreeps[1]:GetTeam() == TEAM_NEUTRAL 
			   and J.IsInRange(bot, nEnemysCreeps[1], nAttackRange + 100)
			   and ( #nEnemysCreeps <= 2 
			         or attackDamage > 220 
					 or botName == "npc_dota_hero_antimage" )
			then
				J.Role['availableCampTable'] = X.UpdateCommonCamp(nEnemysCreeps[1], J.Role['availableCampTable']);
			end
			
			return nEnemysCreeps[1],BOT_MODE_DESIRE_ABSOLUTE;
		end
		

		if bot:GetHealth() > 160 
		   and J.IsWithoutTarget(bot)
		then
			local nNeutrals = bot:GetNearbyNeutralCreeps(nAttackRange + 150);
			if #nNeutrals > 0
			   and botMode ~= BOT_MODE_FARM 
			then			
				for i = 1,#nNeutrals
				do	
					if X.CanBeAttacked(nNeutrals[i])
						and not X.IsAllysTarget(nNeutrals[i])
						and X.IsLastHitCreep(nNeutrals[i],attackDamage * 2)
					then 
						return nNeutrals[i],BOT_MODE_DESIRE_ABSOLUTE; 
					end	
				end
			end
		end			
	end	 
	 
    return nil,0;  
end	


function X.IsValid(nUnit)
	
	return nUnit ~= nil and not nUnit:IsNull() and nUnit:IsAlive() and nUnit:CanBeSeen()
	
end


X.GetAttackDamageToCreep = J.GetAttackDamageToCreep

function X.CanNotUseAttack(bot)

	return not bot:IsAlive()
		   or J.HasQueuedAction( bot )
		   or bot:IsInvulnerable()
		   or bot:IsCastingAbility() 
		   or bot:IsUsingAbility() 
		   or bot:IsChanneling()  
	       or bot:IsStunned()
		   or bot:IsDisarmed()
		   or bot:IsHexed()
		   or bot:IsRooted()	
		   or X.WillBreakInvisible(bot)
end


function X.WillBreakInvisible(bot)

	local botName = bot:GetUnitName()
	
	local tInvisibleHeroIndex = {
		["npc_dota_hero_riki"] = true,
		["npc_dota_hero_phantom_assassin"] = true,
		["npc_dota_hero_templar_assassin"] = true,		
		["npc_dota_hero_bounty_hunter"] = true,		
	}

	if bot:IsInvisible() 
		and tInvisibleHeroIndex[botName] == nil
	then
		return true
	end

	return false
	
end


local function towerPressuresDeny(tower,unit)
    local target=tower:GetAttackTarget()
    if (target==unit or target==bot) and not tower:IsDisarmed() and not tower:IsStunned() then
        return true
    end
    for _,victim in ipairs({unit,bot}) do
        for _,p in pairs(victim:GetIncomingTrackingProjectiles() or {}) do
            if p.is_attack and p.caster==tower then return true end
        end
    end
    return false
end

-- Test the direct approach to attack range. Another ally holding the
-- tower is still cover if neither the deny nor we have a shot incoming.
local function entersFocusedTowerRange(unit,distance)
    for _,tower in pairs(bot:GetNearbyTowers(1600,true)) do
        if J.IsValidBuilding(tower) and openingEnemyTower(tower) then
            local range=tower:GetAttackRange()
            if GetUnitToUnitDistance(bot,tower)>range and GetUnitToUnitDistance(unit,tower)<=range
                and towerPressuresDeny(tower,unit) then
                local position=J.GetLocationTowardDistanceLocation(bot,unit:GetLocation(),distance-bot:GetAttackRange())
                if GetUnitToLocationDistance(tower,position)<=range then return true end
            end
        end
    end
    return false
end

-- A melee windup has no projectile for the ordinary last-hit forecast.
-- Even a full windup must fit before we could walk into contact. Reject
-- only an unnecessary walk, never cancel an attack or claim a new target.
local function beatenToDeny(unit,distance)
    local at=DotaTime()
    if at<0 or at>=600 or not J.RequiresLaneRetreatRoute(bot) or J.IsAttacking(bot) then return false end
    local reach,known=J.GetAttackContactRange(bot,unit)
    local speed=bot:GetCurrentMovementSpeed()
    if not known or speed<=0 then return false end
    local walk=(distance-math.max(reach,bot:GetAttackRange()+50))/speed
    if walk<=0 then return false end
    for _,enemy in pairs(bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE)) do
        if not enemy:IsNull() and enemy:CanBeSeen() and enemy:IsAlive() and enemy:IsHero()
            and not enemy:IsIllusion() and not enemy:IsDisarmed() and not enemy:IsStunned()
            and enemy:GetAttackRange()<326 and enemy:GetAttackTarget()==unit and J.IsAttacking(enemy) then
            local contact,valid=J.GetAttackContactRange(enemy,unit)
            local point=enemy:GetAttackPoint()/math.max(.01,enemy:GetAttackSpeed())
            if valid and point>0 and point<walk and GetUnitToUnitDistance(enemy,unit)<=contact
                and GameTime()-enemy:GetLastAttackTime()>=enemy:GetSecondsPerAttack()-point
                and unit:GetActualIncomingDamage(enemy:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)
                    >=unit:GetHealth()+math.max(0,unit:GetHealthRegen())*point then
                if bot.xingyiLaneSafetyTrace and at>=(bot.xyDenyRaceAt or -1)+.25 then
                    bot.xyDenyRaceAt=at
                    print(string.format("[XY deny-race] t=%.3f hero=%s creep=%s hp=%d source=%s point=%.3f walk=%.3f",
                        at,botName,unit:GetUnitName(),unit:GetHealth(),enemy:GetUnitName(),point,walk))
                end
                return true
            end
        end
    end
    return false
end

-- A retreating allied creep can take several attack cycles to catch.
-- Cap only the uncommitted chase under current visible hero pressure.
-- The 30-degree cone gives us the most optimistic closing speed.
local function longMovingDeny(unit,distance,risk)
    if not risk or not risk.sideLaneRetreatRouting or (risk.heroDamage or 0)<=0
        or DotaTime()<0 or DotaTime()>=600 or not J.IsRunning(unit) or J.IsAttacking(bot)
        or unit:IsRooted() or unit:IsStunned() or unit:IsFacingLocation(bot:GetLocation(),150) then return false end
    local reach=math.max(bot:GetAttackRange()+50,(J.GetAttackContactRange(bot,unit)))
    local speed,move,cycle=unit:GetCurrentMovementSpeed(),bot:GetCurrentMovementSpeed(),bot:GetSecondsPerAttack()
    if not (speed>0 and speed<math.huge and move>0 and move<math.huge
        and cycle>0 and cycle<math.huge and distance>reach) then return false end
    local closing=math.max(0,move-speed*math.cos(math.rad(30)))
    return distance-reach>closing*cycle
end

-- Selection and the existing writer recheck the same visible facts.
local function exposedDenyApproach(unit)
    if unit:GetTeam() ~= bot:GetTeam() or unit:IsHero() or unit:IsBuilding()
        or not J.IsUnownedLaneCreep(unit) then return false end
    local distance=GetUnitToUnitDistance(bot,unit)
    if distance <= bot:GetAttackRange()+50 then return false end
    local sample = bot.publicLaneThreat
    local risk = sample and sample.at == DotaTime() and sample.risk
    if longMovingDeny(unit,distance,risk) then return true end
    if bot:GetAttackTarget()==unit then return false end
    if beatenToDeny(unit,distance) then return true end
    if not risk or not risk.sideLaneRetreatRouting or (risk.heroDamage or 0)<=0 then return false end
    local tower=entersFocusedTowerRange(unit,distance)
    local exposed = tower or (bot:WasRecentlyDamagedByAnyHero(2.0)
        and (bot:GetActiveMode() == BOT_MODE_RETREAT or risk.linkedHealthLossAge ~= nil
            or (risk.dotDamage or 0) > 0 or (risk.possibleDotDamage or 0) > 0))
    if exposed and bot.xingyiLaneSafetyTrace==true
        and (not bot.publicDenyTraceAt or sample.at-bot.publicDenyTraceAt >= 1) then
        bot.publicDenyTraceAt=sample.at
        print(string.format("[XY deny-yield] t=%.3f hero=%s mode=%d creep=%s hp=%d distance=%.1f range=%d threat=%.1f tower=%s",
            sample.at,bot:GetUnitName(),bot:GetActiveMode(),unit:GetUnitName(),unit:GetHealth(),
            distance,bot:GetAttackRange(),risk.heroDamage,tostring(tower)))
    end
    return exposed
end

function X.CanBeAttacked(unit)
         
	return  unit ~= nil
			and not unit:IsNull()
			and unit:CanBeSeen()
			and unit:IsAlive()
			and not unit:IsAttackImmune()
			and not unit:IsInvulnerable()
			and not unit:HasModifier("modifier_fountain_glyph")
			and (unit:GetTeam() == GetTeam() 
					or not unit:HasModifier("modifier_crystal_maiden_frostbite") )
			and (unit:GetTeam() ~= GetTeam() 
			     or ( unit:GetUnitName() ~= "npc_dota_wraith_king_skeleton_warrior" 
					  and unit:GetHealth()/unit:GetMaxHealth() < 0.5 ) )
			and not exposedDenyApproach(unit)
            and not exposedTowerAttack(unit)
            and towerFarmEdge(unit)~="skip"

end


local courierFindCD = 0.1;
local lastFindTime = -90;
function X.GetEnemyCourier(bot,nRadius)
	
	if GetGameMode() == 23 then return nil end
	
	if J.GetDistanceFromEnemyFountain( bot ) < 1400 then return nil end
	
	if DotaTime() > lastFindTime + courierFindCD
	then
		lastFindTime = DotaTime();
		local units = GetUnitList(UNIT_LIST_ENEMIES)
		for _,u in pairs(units) 
		do
		   if u ~= nil 
			  and u:IsCourier()
		   then
			   if u:IsAlive()
				  and GetUnitToUnitDistance(bot,u) <= nRadius
				  and not u:IsInvulnerable()
				  and not u:IsAttackImmune()
				  and not u:HasModifier( 'modifier_fountain_aura' )
			   then
				   return u;
			   end
		   end
		end	
	end
	
	return nil;
	
end


function X.WeakestUnitCanBeAttacked(bHero, bEnemy, nRadius, bot)
	local units = {};
	local weakest = nil;
	local weakestHP = 6998;
	local realHP = 0;
	if nRadius > 1600 then nRadius = 1600 end;
	if bHero then
		units = bot:GetNearbyHeroes(nRadius, bEnemy, BOT_MODE_NONE);
	else	
		units = bot:GetNearbyLaneCreeps(nRadius, bEnemy);
	end
	
	for _,u in pairs(units) 
	do
		if X.CanBeAttacked(u)
		then

			realHP = u:GetHealth() / 1;
			
			if realHP < weakestHP
			then
				weakest = u;
				weakestHP = realHP;
			end			
		end
	end
	
	return weakest;
end


function X.WeakestUnitExceptRangeCanBeAttacked(bHero, bEnemy, nRange, nRadius, bot)
	local units = {};
	local weakest = nil;
	local weakestHP = 4999;
	local realHP = 0;
	if nRadius > 1600 then nRadius = 1600 end;
	
	if bHero then
		units = bot:GetNearbyHeroes(nRadius, bEnemy, BOT_MODE_NONE);
	else	
		units = bot:GetNearbyLaneCreeps(nRadius, bEnemy);
	end
	
	for _,u in pairs(units) do
		if GetUnitToUnitDistance(bot,u) > nRange 
		   and X.CanBeAttacked(u)
		   and not u:HasModifier("modifier_crystal_maiden_frostbite")
		then
			realHP = u:GetHealth() / 1;
			
			if realHP < weakestHP
			then
				weakest = u;
				weakestHP = realHP;
			end			
		end
	end
	return weakest;
end


function X.GetSpecialDamageBonus(nDamage,nCreep,bot)

		
	return 0
end


function X.GetNearbyLastHitCreep(ignorAlly, bEnemy, nDamage, nRadius, bot, multiHit)

	if nRadius > 1600 then nRadius = 1600 end;
	local nNearbyCreeps = bot:GetNearbyLaneCreeps(nRadius, bEnemy);
	local nDamageType = DAMAGE_TYPE_PHYSICAL;
	local botName = bot:GetUnitName();

	
	if  bEnemy 
		and botName == "npc_dota_hero_templar_assassin" --V bug
		and bot:HasModifier("modifier_templar_assassin_refraction_damage")
	then
		local cAbility = bot:GetAbilityByName( "templar_assassin_refraction" );
		local bonusDamage = cAbility:GetSpecialValueInt( 'bonus_damage' );
		nDamage = nDamage + bonusDamage;
	end
	
	if  bEnemy
		and botName == "npc_dota_hero_kunkka"
	then
		local cAbility = bot:GetAbilityByName( "kunkka_tidebringer" );
		if cAbility:IsFullyCastable() 
		then
			local bonusDamage = cAbility:GetSpecialValueInt( 'damage_bonus' );
			nDamage = nDamage + bonusDamage;
		end
	end
	
	
	for _,nCreep in pairs(nNearbyCreeps)
	do
		if X.CanBeAttacked(nCreep) and nCreep:GetHealth() < ( nDamage + 256 )
		   and ( ignorAlly or not X.IsAllysTarget(nCreep) )
		then
		
			local nAttackProDelayTime = J.GetAttackProDelayTime(bot,nCreep) ;
			
			if bEnemy and botName == "npc_dota_hero_antimage"
				and J.IsKeyWordUnit("ranged",nCreep)
			then
				local cAbility = bot:GetAbilityByName( "antimage_mana_break" );
				if cAbility:IsTrained()
				then
					local bonusDamage = 0.5 * cAbility:GetSpecialValueInt( 'mana_per_hit' );
					nDamage = nDamage + bonusDamage;
				end
			end
		
			
			local nRealDamage = bEnemy and not multiHit and singleLaneDamage(bot,nCreep,nDamage) or nDamage
				
			if canLastHit(bot,nCreep,nRealDamage,nDamageType,nAttackProDelayTime)
			then
				return nCreep;
			end
		
		end
	end
	
	
	return nil;
end


function X.GetExceptRangeLastHitCreep(bEnemy,nDamage,nRange,nRadius,bot)
	
	local nCreep = X.WeakestUnitExceptRangeCanBeAttacked(false, bEnemy, nRange, nRadius, bot);
	local nDamageType = DAMAGE_TYPE_PHYSICAL;

	if nCreep ~= nil and nCreep:IsAlive()
	then
		if not bEnemy and nCreep:GetHealth()/nCreep:GetMaxHealth() >= 0.5
		then return nil end	
	
		nDamage = nDamage * 1 ;

		local nAttackProDelayTime = J.GetAttackProDelayTime(bot,nCreep);
		
		if canLastHit(bot,nCreep,nDamage,nDamageType,nAttackProDelayTime)
		then		
			return nCreep;
		end

	end

	return nil;
end


function X.IsLastHitCreep(nCreep,nDamage)
	
	if nCreep ~= nil and nCreep:IsAlive()
	then
		
		nDamage = nDamage * 1;
		
		if nCreep:GetActualIncomingDamage(nDamage, DAMAGE_TYPE_PHYSICAL) + J.GetCreepAttackProjectileWillRealDamage(nCreep,0.66) > nCreep:GetHealth() +1
		then 
		    return true;
		end
		
	end
	 
	return false;
	
end


function X.GetLastHitHealth(bot,nCreep)
	
	if nCreep ~= nil and nCreep:IsAlive()
	then
	   
       local nDamage = X.GetAttackDamageToCreep(bot) * 1
		
	   return nCreep:GetActualIncomingDamage(nDamage, DAMAGE_TYPE_PHYSICAL);
	end
	 
	return bot:GetAttackDamage();

end


function X.IsAllysTarget(unit)
	local bot = GetBot();
	local allies = bot:GetNearbyHeroes(1000,false,BOT_MODE_NONE);
	if #allies < 2 then return false end;
	
	for _,ally in pairs(allies) 
	do
		if  ally ~= bot
			and not ally:IsIllusion()
			and ( ally:GetTarget() == unit or ally:GetAttackTarget() == unit )
		then
			return true;
		end
	end
	return false;
end


function X.IsEnemysTarget(unit)
	local bot = GetBot();
	local enemys = bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE);
	for _,enemy in pairs(enemys) 
	do
		if  X.IsValid(enemy) and J.GetProperTarget(enemy) == unit 
		then
			return true;
		end
	end
	return false;
end


-- Of the heroes free to share a creep, count only ones who can start
-- their own swing. An empty target during a channel is not an idle ally.
local function openingPair()
    local at=DotaTime()
    if at<0 or at>=600 then return false end
    local lane=bot:GetAssignedLane()
    return lane==LANE_TOP or lane==LANE_BOT
end

function X.CanAttackTogether(actor,committed)
    if not actor or actor:IsNull() or not actor:IsAlive() or actor:IsIllusion() then return false end
    local target=J.GetProperTarget(actor)
    if target and target~=committed then return false end
    if openingPair() then
        if not actor:CanBeSeen() or actor:GetTeam()~=bot:GetTeam() or not actor:IsHero() or not actor:IsBot()
            or X.CanNotUseAttack(actor) or actor:IsNightmared() or actor:GetCurrentActiveAbility()
            or actor:GetActiveMode()==BOT_MODE_RETREAT or actor:HasModifier("modifier_teleporting")
            or (actor:GetAttackTarget() and actor:GetAttackTarget()~=committed) then return false end
        local point=actor:GetAttackPoint()/math.max(.01,actor:GetAttackSpeed())
        if GameTime()-actor:GetLastAttackTime()<actor:GetSecondsPerAttack()-point then return false end
    end
    local allies=actor:GetNearbyHeroes(1200,false,BOT_MODE_NONE)
    local enemies=actor:GetNearbyHeroes(600,true,BOT_MODE_NONE)
    return #allies>=2 and (not enemies[1] or enemies[1]:GetLevel()<10)
end

-- Both roles use the same snapshot. A channeler is neither a source of
-- physical damage nor the hero around which the pair looks for creeps.
local function pairRoster(recheck)
    local actors,seen,center={},{},nil
    local early=openingPair()
    for _,ally in pairs(bot:GetNearbyHeroes(1200,false,BOT_MODE_NONE)) do
        if X.IsValid(ally) then
            local target=J.GetProperTarget(ally)
            local same=early and (ally~=bot or recheck) and target and X.IsValid(target)
                and J.IsUnownedLaneCreep(target) and target or nil
            local key=early and ally:GetPlayerID() or ally
            if not seen[key] and X.CanAttackTogether(ally,same) then
                actors[#actors+1]={hero=ally,claim=same}
                seen[key]=true
                if not center or ally:GetAttackDamage()>center:GetAttackDamage() then center=ally end
            end
        end
    end
    return actors,center
end

-- A second actor may join the first claim only if it is the same creep
-- and the first hit cannot already secure it. Never count a released shot
-- again as a ready hero. Each side still submits only its own attack.
local function jointHit(creep,actors,extra)
    if GetUnitToUnitDistance(bot,creep)>bot:GetAttackRange()+extra then return false end
    local early=openingPair()
    local damage,count,selfReady,latest=0,0,false,0
    for _,entry in ipairs(actors) do
        local ally=entry.hero
        if (not entry.claim or entry.claim==creep)
            and GetUnitToUnitDistance(ally,creep)<=ally:GetAttackRange()+extra then
            local delay=early and J.GetAttackProDelayTime(ally,creep) or 0
            latest=math.max(latest,delay)
            if ally==bot then
                selfReady=true
            elseif entry.claim and J.WillKillTarget(creep,ally:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL,
                delay,true) then
                return false
            end
            damage,count=damage+ally:GetAttackDamage(),count+1
        end
    end
    if count<2 or (early and not selfReady) then return false end
    if early then
        local hit=J.GetLaneTowerLastHit(bot,creep,damage,latest)
        if hit then return hit.canLastHit end
        return J.WillKillTarget(creep,damage,DAMAGE_TYPE_PHYSICAL,latest,true)
    end
    return X.IsLastHitCreep(creep,damage)
end

function X.GetJointCreepTarget(denyDamage)
    local actors,center=pairRoster(false)
    if #actors<2 or not center then return end
    local tower=bot:GetNearbyTowers(1400,false)[1]
    local focus=tower and tower:GetAttackTarget()
    if focus then
        for _,creep in pairs(center:GetNearbyLaneCreeps(1600,true)) do
            if focus==creep and X.CanBeAttacked(creep)
                and creep:GetHealth()<X.GetLastHitHealth(tower,creep)
                and creep:GetHealth()>X.GetLastHitHealth(bot,creep)
                and jointHit(creep,actors,50) then
                return creep,BOT_MODE_DESIRE_ABSOLUTE,true
            end
        end
    end
    local pending=X.GetExceptRangeLastHitCreep(true,center:GetAttackDamage()*1.2,0,800,center)
    if pending and X.IsOthersTarget(pending) then return end
    for _,creep in pairs(center:GetNearbyCreeps(1600,false)) do
        if X.CanBeAttacked(creep) and creep:GetHealth()/creep:GetMaxHealth()<0.5
            and not X.IsLastHitCreep(creep,denyDamage) and jointHit(creep,actors,150) then
            return creep,BOT_MODE_DESIRE_HIGH,true
        end
    end
end

function X.StillHasJointHit(unit)
    if unit~=jointCreep or not openingPair() or J.IsAttacking(bot) then return true end
    if bot:GetTarget()~=unit then return false end
    -- Losing the partner does not invalidate an independent last hit.
    local enemy=unit:GetTeam()~=bot:GetTeam()
    local damage=enemy and singleLaneDamage(bot,unit,X.GetAttackDamageToCreep(bot)) or bot:GetAttackDamage()
    local delay=J.GetAttackProDelayTime(bot,unit)
    local hit=J.GetLaneTowerLastHit(bot,unit,damage,delay)
    if hit and hit.expires then return false end
    if (hit and hit.canLastHit) or (not hit and J.WillKillTarget(unit,damage,DAMAGE_TYPE_PHYSICAL,delay,true)) then
        return true
    end
    return jointHit(unit,pairRoster(true),enemy and 50 or 150)
end

function X.IsModeSuitToHitCreep(bot)
	
	local botMode = bot:GetActiveMode();
	local nEnemyHeroes = J.GetEnemyList(bot,750)
	
	
	if #nEnemyHeroes >= 3 
	   or (nEnemyHeroes[1] ~= nil and nEnemyHeroes[1]:GetLevel() >= 8 )
	then
		return false;
	end
	
	if bot:HasModifier("modifier_axe_battle_hunger")
	then
		local nEnemyLaneCreepList = bot:GetNearbyLaneCreeps( bot:GetAttackRange() + 180, true )
		if #nEnemyLaneCreepList > 0 then return true end
	end
	
	if bot:GetLevel() <= 3
		and botMode ~= BOT_MODE_EVASIVE_MANEUVERS
		and ( botMode ~= BOT_MODE_RETREAT or ( botMode == BOT_MODE_RETREAT and bot:GetActiveModeDesire() < 0.78) )
	then
		return true;
	end

    return  botMode ~= BOT_MODE_ATTACK
			and botMode ~= BOT_MODE_EVASIVE_MANEUVERS
			and ( botMode ~= BOT_MODE_RETREAT or ( botMode == BOT_MODE_RETREAT and bot:GetActiveModeDesire() < 0.68) )
end


function X.IsMostAttackDamage(bot)
	
	local nAllies = bot:GetNearbyHeroes(800,false,BOT_MODE_NONE);
	for _,ally in pairs(nAllies)
	do
		if ally ~= bot
			and not X.CanNotUseAttack(ally)
			and ally:GetAttackDamage() > bot:GetAttackDamage()
		then
			return false;
		end
	end
	
	return true;
end


function X.IsOthersTarget(nUnit)
	local bot = GetBot();

	if X.IsAllysTarget(nUnit)
	then
		return true;
	end
	
	if X.IsEnemysTarget(nUnit)
	then
		return true;
	end
	
	if X.IsCreepTarget(nUnit)
	then
		return true
	end
	
	local nTowers = bot:GetNearbyTowers(1600,true);
	for _,tower in pairs(nTowers)
	do
		if tower ~= nil and tower:IsAlive()
		   and tower:GetAttackTarget() == nUnit
		then
			return true;
		end
	end
	
	local nTowers = bot:GetNearbyTowers(1600,false);
	for _,tower in pairs(nTowers)
	do
		if tower ~= nil and tower:IsAlive()
		   and tower:GetAttackTarget() == nUnit
		then
			return true;
		end
	end
	
	return false;

end


function X.IsCreepTarget(nUnit)
	local bot = GetBot();
	local nCreeps = bot:GetNearbyCreeps(1200,true);
	for _,creep in pairs(nCreeps)
	do
		if creep ~= nil and creep:IsAlive()
		   and creep:GetAttackTarget() == nUnit
		then
			return true;
		end
	end
	
	local nCreeps = bot:GetNearbyCreeps(1200,false);
	for _,creep in pairs(nCreeps)
	do
		if creep ~= nil and creep:IsAlive()
		   and creep:GetAttackTarget() == nUnit
		then
			return true;
		end
	end

	return false;
end


function X.CanBeInVisible(bot)

	local nEnemyTowers = bot:GetNearbyTowers(800,true);
	if #nEnemyTowers > 0 
	   or bot:HasModifier("modifier_item_dustofappearance")
	then 
		return false;
	end

	if bot:IsInvisible()
	then
		return true;
	end

	local glimer = J.IsItemAvailable("item_glimmer_cape");
	if glimer ~= nil and glimer:IsFullyCastable() 
	then
		return true;			
	end
	
	local invissword = J.IsItemAvailable("item_invis_sword");
	if invissword ~= nil and invissword:IsFullyCastable() 
	then
		return true;			
	end
	
	local silveredge = J.IsItemAvailable("item_silver_edge");
	if silveredge ~= nil and silveredge:IsFullyCastable() 
	then
		return true;			
	end

	return false;
end


local lastUpdateTime = 0
function X.UpdateCommonCamp(creep, AvailableCamp)
	if lastUpdateTime < DotaTime() - 3.0
	then
		lastUpdateTime = DotaTime();
		for i = 1, #AvailableCamp
		do
			if GetUnitToLocationDistance(creep,AvailableCamp[i].cattr.location) < 500 then
				table.remove(AvailableCamp, i);
				return AvailableCamp;
			end
		end
	end
	return AvailableCamp;
end


function X.IsSpecialCarry(bot)
    
	local botName = bot:GetUnitName();
	
	local tSpecialCarryList = {
		["npc_dota_hero_antimage"] = true,
		["npc_dota_hero_arc_warden"] = true,
		["npc_dota_hero_axe"] = true,
		["npc_dota_hero_bloodseeker"] = true,
		["npc_dota_hero_bounty_hunter"] = true,
		["npc_dota_hero_bristleback"] = true, 
		["npc_dota_hero_chaos_knight"] = true, 
		["npc_dota_hero_clinkz"] = true, 
		["npc_dota_hero_dragon_knight"] = true,
		["npc_dota_hero_drow_ranger"] = true,
		["npc_dota_hero_huskar"] = true,
		["npc_dota_hero_juggernaut"] = true,
		["npc_dota_hero_kunkka"] = true,
		["npc_dota_hero_legion_commander"] = true,
		["npc_dota_hero_luna"] = true,
		["npc_dota_hero_medusa"] = true,
		["npc_dota_hero_mirana"] = true,
		["npc_dota_hero_naga_siren"] = true,
		["npc_dota_hero_nevermore"] = true,
		["npc_dota_hero_ogre_magi"] = true,
		["npc_dota_hero_omniknight"] = true,
		["npc_dota_hero_phantom_assassin"] = true,
		["npc_dota_hero_phantom_lancer"] = true,
		["npc_dota_hero_razor"] = true,
		["npc_dota_hero_riki"] = true,
		["npc_dota_hero_sand_king"] = true,
		["npc_dota_hero_skeleton_king"] = true,
		["npc_dota_hero_slardar"] = true,
		["npc_dota_hero_slark"] = true,
		["npc_dota_hero_sniper"] = true,
		["npc_dota_hero_sven"] = true,
		["npc_dota_hero_templar_assassin"] = true,
		["npc_dota_hero_tidehunter"] = true,
		["npc_dota_hero_viper"] = true,
	}
	
	return tSpecialCarryList[botName] == true
		 
end


function X.IsSpecialSupport(bot)
    
	local botName = bot:GetUnitName();
	
	local tSpecialSupportList = {
		["npc_dota_hero_bane"] = true, 
		["npc_dota_hero_crystal_maiden"] = true,
		["npc_dota_hero_dazzle"] = true,
		["npc_dota_hero_death_prophet"] = true, 		
		["npc_dota_hero_jakiro"] = true,
		["npc_dota_hero_lich"] = true,
		["npc_dota_hero_lina"] = true,
		["npc_dota_hero_lion"] = true,
		["npc_dota_hero_necrolyte"] = true,
		["npc_dota_hero_oracle"] = true,
		["npc_dota_hero_pugna"] = true,
		["npc_dota_hero_queenofpain"] = true,
		["npc_dota_hero_shadow_shaman"] = true,
		["npc_dota_hero_silencer"] = true,
		["npc_dota_hero_skywrath_mage"] = true,
		["npc_dota_hero_warlock"] = true,		  
		["npc_dota_hero_windrunner"] = true,		  
		["npc_dota_hero_witch_doctor"] = true,		  
		["npc_dota_hero_zuus"] = true, 		
	}
	
	return tSpecialSupportList[botName] == true
			
end 

local fLastReturnTime = 0
function X.ShouldAttackTowerCreep(bot)

	if X.CanNotUseAttack(bot) then return 0 end
	
	if  bot:GetLevel() > 2
		and bot:GetAnimActivity() == 1502
		and bot:GetTarget() == nil 
	    and bot:GetAttackTarget() == nil
		and X.IsModeSuitToHitCreep(bot)
		and J.GetHP(bot) > 0.38
		and not bot:WasRecentlyDamagedByAnyHero(2.0)
	then
		local nRange = bot:GetAttackRange() + 150;
		if nRange > 1250 then nRange = 1250 end; 
		local allyCreeps = bot:GetNearbyLaneCreeps(800,false);
		local enemyCreeps = bot:GetNearbyLaneCreeps(800,true);
		local attackTime = bot:GetSecondsPerAttack() * 0.75;
		local attackTarget = nil;
		local nEnemyHeroes = bot:GetNearbyHeroes(800,true,BOT_MODE_NONE);
		local nEnemyTowers = bot:GetNearbyTowers(nRange,true);
		local botMoveSpeed = bot:GetCurrentMovementSpeed();
		if X.CanBeAttacked(nEnemyTowers[1])
            and (not coveredUntil or DotaTime()>=coveredUntil)
			and ( nEnemyTowers[1]:GetAttackTarget() ~= bot or J.GetHP(bot) > 0.8 )
			and not nEnemyTowers[1]:HasModifier('modifier_backdoor_protection')
			and #allyCreeps > 0
			and fLastReturnTime < DotaTime() - 1.0
		then
			attackTarget = nEnemyTowers[1];
			local nDist = GetUnitToUnitDistance(bot,attackTarget) - bot:GetAttackRange();
			if nDist > 0 then attackTime = attackTime + nDist/botMoveSpeed;end
			fLastReturnTime = DotaTime();
			return attackTime,attackTarget;
		end
		
		local nEnemyBarracks = bot:GetNearbyBarracks(nRange,true);
		if X.CanBeAttacked(nEnemyBarracks[1]) and #allyCreeps > 0
			and not nEnemyBarracks[1]:HasModifier('modifier_backdoor_protection')
		then
			attackTarget = nEnemyBarracks[1];
			local nDist = GetUnitToUnitDistance(bot,attackTarget) - bot:GetAttackRange();
			if nDist > 0 then attackTime = attackTime + nDist/botMoveSpeed;end
			return attackTime,attackTarget;
		end
		
		local nEnemyAncient = GetAncient(GetOpposingTeam())
		if J.IsInRange(bot,nEnemyAncient,nRange + 80)
			and X.CanBeAttacked(nEnemyAncient) and #enemyCreeps == 0
			and not nEnemyAncient:HasModifier('modifier_backdoor_protection')
			and( nEnemyHeroes[1] == nil 
			     or nEnemyHeroes[1]:GetAttackTarget() ~= bot 
				 or J.GetHP(bot) > 0.49 )
		then
			attackTarget = nEnemyAncient;
			local nDist = GetUnitToUnitDistance(bot,attackTarget) - bot:GetAttackRange();
			if nDist > 0 then attackTime = attackTime + nDist/botMoveSpeed;end
			return attackTime,attackTarget;
		end
	end		

	local nTowers = bot:GetNearbyTowers(1600,false);
	if nTowers[1] == nil
		or not X.IsMostAttackDamage(bot)
		or bot:GetLevel() > 12
	then
		return 0,nil;
	end
	
	if nTowers[1] ~= nil
		and nTowers[1]:GetAttackTarget() ~= nil
	then
		local towerTarget = nTowers[1]:GetAttackTarget();		
		local hAllyCreepList = bot:GetNearbyLaneCreeps(500,false);
		if not towerTarget:IsHero()
			and X.CanBeAttacked(towerTarget)
			and #hAllyCreepList == 0
			and not X.IsCreepTarget(towerTarget)
			and GetUnitToUnitDistance(bot,towerTarget) < bot:GetAttackRange() + 100
		then
			local towerRealDamage = X.GetLastHitHealth(nTowers[1],towerTarget);
			local botRealDamage =	X.GetLastHitHealth(bot,towerTarget);
			local attackTime = bot:GetSecondsPerAttack() -0.3;
			local towerTargetHealth = towerTarget:GetHealth();
			
			if  towerRealDamage > botRealDamage
				and towerTargetHealth > towerRealDamage 
				and towerTargetHealth % towerRealDamage > botRealDamage 
			then
				return attackTime,towerTarget;
			end			
		end
	end
	
	
	return 0,nil;
end

function X.ShouldNotRetreat(bot)
	
	if bot:HasModifier("modifier_item_satanic_unholy")
	   or bot:HasModifier("modifier_abaddon_borrowed_time")
	   or ( bot:GetCurrentMovementSpeed() < 240 and not bot:HasModifier("modifier_arc_warden_spark_wraith_purge") )
	then 
		return true; 
	end
	
	local nAttackAlly = bot:GetNearbyHeroes(1000,false,BOT_MODE_ATTACK);
	if  ( bot:HasModifier("modifier_item_mask_of_madness_berserk")
			or bot:HasModifier("modifier_oracle_false_promise_timer") )
		and ( #nAttackAlly >= 1 or J.GetHP(bot) > 0.6 )
	then
		return true;
	end		
	
	local nAllies = J.GetAllyList(bot,800);
    if #nAllies <= 1 
	then 
	    return false;
	end
	
	if ( botName == "npc_dota_hero_medusa" 
	     or bot:FindItemSlot("item_abyssal_blade") >= 0 )
		and #nAllies >= 3 and #nAttackAlly >= 1
	then
		return true;
	end
	
	if botName == "npc_dota_hero_skeleton_king"
		and bot:GetLevel() >= 6 and #nAttackAlly >= 1 
	then
		local abilityR = bot:GetAbilityByName( "skeleton_king_reincarnation" );
		if abilityR:GetCooldownTimeRemaining() <= 1.0 and bot:GetMana() >= 160
		then
			return true;
		end
	end
	
	for _,ally in pairs(nAllies)
	do
		if J.IsValid(ally) 
		then
			if  ( J.GetHP(ally) > 0.88 and ally:GetLevel() >= 12 and ally:GetActiveMode() ~= BOT_MODE_RETREAT)
			    or ( ally:HasModifier("modifier_black_king_bar_immune") or ally:IsMagicImmune() )
				or ( ally:HasModifier("modifier_item_mask_of_madness_berserk") and ally:GetAttackTarget() ~= nil )
				or ally:HasModifier("modifier_abaddon_borrowed_time")
				or ally:HasModifier("modifier_item_satanic_unholy")
				or ally:HasModifier("modifier_oracle_false_promise_timer")
			then
				return true;
			end
		end
	end
	
	return false;
end

local bHumanAlly = nil
function X.HasHumanAlly( bot )

	if bHumanAlly == false then return false end

	if bHumanAlly == nil 
	then
		local teamPlayerIDList = GetTeamPlayers( GetTeam() )
		for i = 1, #teamPlayerIDList
		do 
			if not IsPlayerBot( teamPlayerIDList[i] )
			then
				bHumanAlly = true
				break
			end
		end	
		if bHumanAlly ~= true then bHumanAlly = false end		
	end
	
	local allyHeroList = bot:GetNearbyHeroes( 900, false, BOT_MODE_NONE )
	for _, npcAlly in pairs( allyHeroList )
	do 
		if not npcAlly:IsBot()
		then
			return true
		end	
	end
	
	return false 
		
end

-- dota2jmz@163.com QQ:2462331592..
