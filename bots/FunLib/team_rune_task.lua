-- One team resolver and one selected Rune-mode executor for the unified pilot.
-- Allied decisions use public observations, never another VM's private leases.
-- The legacy opening/bounty path is paired off by Enabled(), for rollback only.
local Pickup=require(GetScriptDirectory()..'/FunLib/bounty_pickup')
local Recovery=require(GetScriptDirectory()..'/FunLib/side_lane_recovery')
local Navigation=require(GetScriptDirectory()..'/FunLib/team_rune_navigation')
local M={Revision='team-rune-task-v5',OrdinaryRunes=true}
local function finite(v)return type(v)=='number' and v==v and math.abs(v)<math.huge end
function M.Enabled(J)return J.Customize and J.Customize.UnifiedSideLaneController==true end
local function data(bot)
    bot.ohaTeamRunes=bot.ohaTeamRunes or {progress={},checked={},pickup={},navigation={},ownBackoff={}}
    bot.ohaTeamRunes.ownBackoff=bot.ohaTeamRunes.ownBackoff or {}
    return bot.ohaTeamRunes
end
local function publicShot(J,member)
    -- An allied Lua shot marker is not shared between bot VMs. Read its actual
    -- target/windup instead; private pending submissions belong to this actor.
    local target=member:GetAttackTarget()
    return J.IsValid(target) and target:IsCreep() and J.IsAttacking(member)
        and J.IsInRange(member,target,J.GetAttackRangeToTarget(member,target)) or false
end
function M.Protected(J,member,E)
    E=E or _G
    return member==E.GetBot() and J.HasPendingLaningLastHit(member) or publicShot(J,member)
end
local function hard(member)
    return member:IsChanneling() or member:IsUsingAbility() or member:IsCastingAbility()
        or member:NumQueuedActions()>0 or member:HasModifier('modifier_teleporting')
        or member:IsStunned()
end
local function effectsSafe(J,E,h)
    if not J.GetLaneOngoingEffectCoverage or not J.AllowsLaneResourceEffectAdmission then return false end
    local observed=J.GetLaneOngoingEffectCoverage(h)
    return observed and observed.kind~='ownership-unknown'
        and J.AllowsLaneResourceEffectAdmission(observed,E.DotaTime()) or false
end
local function covering(J,E,h)
    if not J.IsValidHero(h) or hard(h) then return false end
    -- Allied cover cannot consult this VM's private spell-source history.
    -- An ambiguous ongoing Word/Bonds is not proof of a safe solo core.
    if h:HasModifier('modifier_warlock_shadow_word') or h:HasModifier('modifier_warlock_fatal_bonds')
        or h:HasModifier('modifier_sniper_shrapnel_slow') then return false end
    local point,health=h:GetLocation(),h:GetHealth()
    local enemies=J.GetEnemiesNearLoc(point,1100)
    local damage,control=J.GetVisibleThreatAt(h,enemies,point,1.6,true)
    local nonhero=J.GetSideSupportNonHeroDamage(h,point,1.6)
    local projectile=J.GetCreepAttackProjectileWillRealDamage(h,1.6,true)
    return finite(health) and health>0 and finite(damage) and finite(nonhero) and finite(projectile)
        and control==false and damage+nonhero+projectile<health*.24
end
local function fighting(J,E,h)
    local mode=h:GetActiveMode()
    -- Unified Roam is a dispatch channel. Its self-only private task context
    -- must not turn the same public actor into a different allied candidate.
    if mode==E.BOT_MODE_ATTACK or mode==E.BOT_MODE_TEAM_ROAM or mode==E.BOT_MODE_GANK
        or mode==E.BOT_MODE_DEFEND_ALLY then return true end
    local target=h:GetAttackTarget()
    return J.IsValid(target) and not target:IsCreep() and J.IsValidHero(target) and J.IsAttacking(h) or false
end
local function humanClaim(J,E,members,point)
    for _,h in ipairs(members)do
        if h:IsAlive() and not h:IsBot() then
            local p=h:GetMostRecentPing()
            if E.GetUnitToLocationDistance(h,point)<2000 or p and p.location and finite(p.time)
                and J.GetDistance(p.location,point)<800 and E.GameTime()>=p.time
                and E.GameTime()-p.time<(p.normal_ping and 5 or 30) then return true end
        end
    end
    return false
end
local function coveredWave(J,E,h,creeps)
    if #creeps==0 then return true end
    if J.IsCore(h) then return false end
    local partner=J.GetLanePartner(h)
    if not J.IsValidHero(partner) or not J.IsCore(partner)
        or partner:GetAssignedLane()~=h:GetAssignedLane() or not covering(J,E,partner)
        or not J.IsInRange(h,partner,950) then return false end
    for _,c in ipairs(creeps)do
        if J.IsValid(c) and not J.IsInRange(partner,c,partner:GetAttackRange()+125) then return false end
    end
    return true
end
local function laneCover(J,E,h,members)
    local lane=h:GetAssignedLane()
    local id=lane==E.LANE_TOP and E.TOWER_TOP_1 or lane==E.LANE_MID and E.TOWER_MID_1
        or lane==E.LANE_BOT and E.TOWER_BOT_1
    if id==nil then return false end
    local tower=E.GetTower(h:GetTeam(),id)
    if not tower then return false end
    if #J.GetLastSeenEnemiesNearLoc(tower:GetLocation(),1300)>=2 then return false end
    for _,core in ipairs(members)do
        if core~=h and J.IsValidHero(core) and J.IsCore(core) and core:GetAssignedLane()==lane then
            if not covering(J,E,core) then return false end
            if #J.GetEnemiesNearLoc(core:GetLocation(),1100)>0
                and E.GetUnitToLocationDistance(core,tower:GetLocation())>1050 then return false end
        end
    end
    return true
end
local function route(J,E,h,point,distance,opening,walk)
    if not effectsSafe(J,E,h) then return false,'route-effects-uncovered' end
    local eta=Navigation.ArrivalSeconds(walk,h:GetCurrentMovementSpeed())
    for _,fraction in ipairs({0,.25,.5,.75,1})do
        local p=Navigation.Sample(E,walk,fraction)
        -- The actor's observed physical starting position is real even when
        -- a nav cell at its centre is blocked by the fountain/building hull.
        if fraction>0 and not E.IsLocationPassable(p) then return false,'route-impassable' end
        local enemies=J.GetEnemiesNearLoc(p,1000)
        local recent=J.GetLastSeenEnemiesNearLoc(p,850)
        for _,id in ipairs(recent)do
            if opening or distance>625 or #enemies~=1 or id~=enemies[1]:GetPlayerID() then
                return false,'route-recent-enemy'
            end
        end
        local nonhero=J.GetSideSupportNonHeroDamage(h,p,math.min(eta+.8,2.5))
        local projectile=J.GetCreepAttackProjectileWillRealDamage(h,math.min(eta+.8,2.5),true)
        if not finite(nonhero) or not finite(projectile) or nonhero+projectile>=h:GetHealth()*.18 then
            return false,'route-creep-or-tower-damage'
        end
        local heroDamage=0
        if #enemies>0 then
            -- A short, visible uncontested pickup may finish before a rival.
            -- Longer trips never borrow that exception.
            if opening or distance>625 or #enemies~=1 or not E.IsLocationVisible(p) then
                return false,'route-visible-enemy'
            end
            local rival=enemies[1]
            local rivalETA=math.max(0,E.GetUnitToLocationDistance(rival,point)-125)
                /math.max(1,rival:GetCurrentMovementSpeed())
            if eta+.65>=rivalETA then return false,'rival-arrives-first' end
            local damage,control=J.GetVisibleThreatAt(h,enemies,p,eta+.8,true)
            if not finite(damage) or control~=false then return false,'route-damage-or-control' end
            heroDamage=damage
        end
        if heroDamage+nonhero+projectile>=h:GetHealth()*.18 then return false,'route-combined-damage' end
    end
    return true
end
local function eligibility(J,E,h,t,now,members,state)
    if not h:IsBot() or not J.IsValidHero(h) then return nil,'not-live-bot' end
    if not finite(h:GetHealth()) or h:GetHealth()<=0 then return nil,'current-health-unknown' end
    if Recovery.HasTemporaryBody(h) then return nil,'temporary-body-expert' end
    if hard(h) then return nil,'actual-cast-queue-or-disabled' end
    if publicShot(J,h) then return nil,'unreleased-creep-shot' end
    if fighting(J,E,h) then return nil,'current-fight' end
    -- Public current risk below decides whether a low body can walk. HP,
    -- past damage and a generic Retreat bid are not danger by themselves.
    if h:HasModifier('modifier_fountain_aura_buff') and (J.GetHP(h)<.90 or J.GetMP(h)<.80) then
        return nil,'fountain-recovery-incomplete'
    end
    if J.IsDoingRoshan(h) or J.IsDoingTormentor(h)
        or J.IsDefending(h) and h:GetActiveModeDesire()>=.75 then return nil,'public-macro-duty' end
    if E.BOT_MODE_WARD~=nil and h:GetActiveMode()==E.BOT_MODE_WARD
        and h:GetActiveModeDesire()>=(t.opening and .93 or .86) then
        return nil,'selected-ward-duty'
    end
    local d=E.GetUnitToLocationDistance(h,t.point)
    local bottle=type(h.FindItemSlot)=='function' and h:FindItemSlot('item_bottle') or -1
    if d>150 and (h:HasModifier('modifier_warlock_shadow_word')
        or h:HasModifier('modifier_warlock_fatal_bonds') or h:HasModifier('modifier_sniper_shrapnel_slow')) then
        return nil,'ongoing-effect-travel'
    end
    if h:HasModifier('modifier_bloodseeker_rupture') and d>150 then return nil,'movement-damage-modifier' end
    if h:IsRooted() and d>150 then return nil,'rooted-travel' end
    if not finite(d) or d>5200 and not t.opening then return nil,'trip-too-long' end
    local observed=state.progress[h:GetPlayerID()..'/'..t.key]
    if t.opening and now>=0 and d>625 and not (observed and observed.openingDeparted) then
        return nil,'opening-not-departed-before-horn'
    end
    if not t.opening then
        if not t.available and not t.prepare and d>math.min(2300,h:GetCurrentMovementSpeed()*8) then
            return nil,'scout-too-far'
        end
        if J.IsInLaningPhase(h) then
            local mid=J.IsCore(h) and h:GetAssignedLane()==E.LANE_MID and t.kind~='bounty'
            if J.IsCore(h) and not mid and (not t.available or d>625) then return nil,'core-lane-economy' end
            if mid and d>2300 then return nil,'mid-river-too-far' end
            if mid and t.kind=='water' and d>650 and not (bottle>=0 and bottle<=5)
                and J.GetHP(h)>=.75 and J.GetMP(h)>=.6 and #h:GetNearbyLaneCreeps(850,true)>0 then
                return nil,'mid-water-no-current-benefit'
            end
            local optional=t.runeType~=nil and (E.RUNE_INVISIBILITY~=nil and t.runeType==E.RUNE_INVISIBILITY
                or E.RUNE_ILLUSION~=nil and t.runeType==E.RUNE_ILLUSION)
            if mid and d>150 and t.kind=='power' and (optional or t.prepare or t.runeType==nil)
                and #h:GetNearbyLaneCreeps(850,true)>0 then return nil,'mid-no-spare-window' end
            if J.IsCore(h) and not mid and d>375 and #J.GetEnemiesNearLoc(t.point,1650)~=1 then return nil,'core-remote-trip' end
            if d>150 then
                if not J.IsCore(h) and not laneCover(J,E,h,members) then return nil,'lane-needs-support' end
                if not mid and not coveredWave(J,E,h,h:GetNearbyLaneCreeps(850,true)) then return nil,'wave-uncovered' end
            end
        end
        if J.Utils.IsTeamPushingSecondTierOrHighGround(h) then return nil,'team-macro' end
    end
    -- Public nomination uses a geometric lower bound, never a cached path,
    -- callback readiness, own pickup timer or another VM's private action.
    local speed=h:GetCurrentMovementSpeed()
    if not finite(speed) or speed<=0 then return nil,'movement-speed-unknown' end
    local eta=math.max(0,d-125)/speed
    local lane=h:GetAssignedLane()
    local towerId=lane==E.LANE_TOP and E.TOWER_TOP_1 or lane==E.LANE_MID and E.TOWER_MID_1
        or lane==E.LANE_BOT and E.TOWER_BOT_1
    local anchor=towerId~=nil and E.GetTower(h:GetTeam(),towerId)
    local affinity=anchor and E.GetUnitToLocationDistance(anchor,t.point)or 20000
    local recipient=t.kind~='bounty' and
        ((h:GetAssignedLane()==E.LANE_MID and d<=2300 and 2 or 0)+(bottle>=0 and bottle<=5 and d<=1800 and 1 or 0)) or 0
    return {member=h,id=h:GetPlayerID(),task=t,distance=d,pathDistance=d,eta=eta,
        colocated=t.available and d<=150 and 1 or 0,support=not J.IsCore(h)and 1 or 0,
        recipient=recipient,
        affinity=t.opening and affinity or 0,
        cost=eta+(J.IsCore(h) and d>150 and 6 or 0)},'eligible'
end

local function admit(J,E,bot,c,now,state)
    local t=c.task
    if state.ownBackoff[t.key] and now<state.ownBackoff[t.key] then return nil,'own-attempt-backoff' end
    local walk,why
    if c.distance<=150 then walk={path={bot:GetLocation(),t.point},length=c.distance,inRange=true}
    else walk,why=Navigation.Query(E,bot,t.point,t.key,now,state.navigation)end
    if not walk then return nil,why end
    if not t.opening and walk.length>5200 then return nil,'navigation-trip-too-long'end
    if not t.opening and J.IsInLaningPhase(bot) and J.IsCore(bot)
        and bot:GetAssignedLane()~=E.LANE_MID and walk.length>625 then return nil,'core-path-too-long'end
    local eta=Navigation.ArrivalSeconds(walk,bot:GetCurrentMovementSpeed())
    if t.prepare and (eta>t.spawn-now+1.25 or eta+4.5<t.spawn-now) then return nil,'departure-not-due' end
    local safe,reason=route(J,E,bot,t.point,c.distance,t.opening,walk)
    if not safe then return nil,reason end
    -- Actual mid last-hit forecasts stay self-only and can defer the trip.
    if c.distance>150 and bot:GetAssignedLane()==E.LANE_MID and J.IsInLaningPhase(bot)
        and type(J.GetLaningLastHitTarget)=='function' then
        local enemies=J.GetNearbyHeroes(bot,1600,true,E.BOT_MODE_NONE)
        local creeps=bot:GetNearbyLaneCreeps(math.min(1600,bot:GetAttackRange()+300),true)
        local hit,approach,reserve=J.GetLaningLastHitTarget(bot,creeps,bot:GetNearbyTowers(1200,true)[1],
            J.GetLaningAttackDamage(bot),enemies)
        if reserve or hit and not approach then return nil,'own-mid-last-hit' end
    end
    local own={};for k,v in pairs(c)do own[k]=v end
    own.pathDistance,own.eta=walk.length,eta
    return own,'admitted'
end

local function definitions(J,E,bot,now,members,state)
    local a=E.GetAncient(bot:GetTeam());if not a then return {} end
    local spots={E.RUNE_BOUNTY_1,E.RUNE_BOUNTY_2}
    local own=E.GetUnitToLocationDistance(a,E.GetRuneSpawnLocation(spots[1]))
        <=E.GetUnitToLocationDistance(a,E.GetRuneSpawnLocation(spots[2])) and spots[1] or spots[2]
    local opening=now<0
        -- The offlane river spot plus the home jungle rune are the two normal
        -- opening jobs. The other heroes retain lane responsibility, no escort
        -- task fabricated by the ability callback.
        local lane=bot:GetTeam()==E.TEAM_RADIANT and E.LANE_TOP or E.LANE_BOT
        local tower=E.GetTower(bot:GetTeam(),lane==E.LANE_TOP and E.TOWER_TOP_1 or E.TOWER_BOT_1)
        local anchor=tower or a
        local river=E.GetUnitToLocationDistance(anchor,E.GetRuneSpawnLocation(E.RUNE_POWERUP_1))
            <=E.GetUnitToLocationDistance(anchor,E.GetRuneSpawnLocation(E.RUNE_POWERUP_2))
            and E.RUNE_POWERUP_1 or E.RUNE_POWERUP_2
        -- Recompute the same public map anchors even in a late-starting VM.
        state.openingSpots={own,river}
    if opening then spots={own,river}
    else spots={E.RUNE_BOUNTY_1,E.RUNE_BOUNTY_2,E.RUNE_POWERUP_1,E.RUNE_POWERUP_2} end
    local interval=E.GetGameMode()==E.GAMEMODE_TURBO and 180 or 240
    local tasks={}
    for _,spot in ipairs(spots)do
        local p=E.GetRuneSpawnLocation(spot)
        local status=E.GetRuneStatus(spot)
        local riverSpot=spot==E.RUNE_POWERUP_1 or spot==E.RUNE_POWERUP_2
        local openingJob=opening or now<=45 and state.openingSpots
            and (spot==state.openingSpots[1] or spot==state.openingSpots[2])
        local nextSpawn=now<0 and 0 or riverSpot and math.max(120,(math.floor(now/120)+1)*120)
            or (math.floor(now/interval)+1)*interval
        local preparing=not openingJob and status~=E.RUNE_STATUS_AVAILABLE
            and (spot==own or riverSpot) and nextSpawn-now<=25
        local spawn=openingJob and 0 or preparing and nextSpawn
            or math.floor(now/(riverSpot and 120 or interval))*(riverSpot and 120 or interval)
        local available=status==E.RUNE_STATUS_AVAILABLE
        local kind
        if openingJob or not riverSpot or spawn<120 then kind='bounty'
        elseif spawn<360 then kind='water' else kind='power' end
        local runeType=available and E.IsLocationVisible(p) and type(E.GetRuneType)=='function' and E.GetRuneType(spot) or nil
        if E.RUNE_BOUNTY~=nil and runeType==E.RUNE_BOUNTY then kind='bounty';spawn=0 end
        local scout=(spot==own or riverSpot) and status==E.RUNE_STATUS_UNKNOWN and not E.IsLocationVisible(p)
            and now>=spawn and now-spawn<=12
        local key=tostring(spot)..':'..tostring(spawn)
        if status==E.RUNE_STATUS_MISSING then state.pickup[key]=nil end
        if not available and now>=spawn and status==E.RUNE_STATUS_UNKNOWN and E.IsLocationVisible(p) then
            for _,h in ipairs(members)do
                if h:IsAlive() and h:GetActiveMode()==E.BOT_MODE_RUNE
                    and E.GetUnitToLocationDistance(h,p)<=150 then state.checked[key]=now end
            end
        end
        if opening or openingJob and status~=E.RUNE_STATUS_MISSING or available or preparing or scout then
            if not humanClaim(J,E,members,p) and not (state.checked[key] and not available) then
                tasks[#tasks+1]={spot=spot,point=p,key=key,spawn=spawn,opening=openingJob,
                    available=available,prepare=preparing,status=status,kind=kind,runeType=runeType,
                    value=kind=='power' and 3 or kind=='water' and 2 or 1}
            end
        end
    end
    return tasks
end
local function stalled(state,E,c,now,selectedAssignment)
    local k=c.id..'/'..c.task.key
    local p=state.progress[k]
    local assigned=selectedAssignment
    for _,old in pairs(state.assignments or {})do
        if old and old.id==c.id and old.task.key==c.task.key then assigned=true end
    end
    -- Track the public nomination even when the actor never obtains Rune
    -- selection. A rejected private path cannot reserve the job forever.
    local selected=assigned
    if p and p.backoff and now<p.backoff then return true end
    if p and p.backoff then
        state.progress[k]=nil;p=nil
        if c.member==E.GetBot() then state.pickup[c.task.key]=nil end
    end
    if p and now>p.deadline then p.backoff=now+12;return true end
    if not selected then return false end
    local physical=c.member:GetActiveMode()==E.BOT_MODE_RUNE
    local moved=p and E.GetUnitToLocationDistance(c.member,p.origin) or 0
    local progressed=physical and p and moved>=100
    if not p or now<p.last or now-p.last>2 or progressed then
        state.progress[k]={since=now,last=now,distance=c.distance,origin=c.member:GetLocation(),
            confirmed=p and p.confirmed or progressed or false,
            openingDeparted=p and p.openingDeparted or c.task.opening and now<0 and progressed or false,
            started=p and p.started or now,
            deadline=p and p.deadline or math.max(c.task.spawn+(c.task.opening and 45 or 6),
                now+math.max(c.distance,5200)/c.member:GetCurrentMovementSpeed()*1.35+6)}
        return false
    end
    p.last=now
    local limit=c.distance<=150 and 6 or 4.5
    -- Waiting for an actual future spawn is valid, not a failed pickup.
    if c.task.prepare and now<c.task.spawn then p.since=now;return false end
    if c.task.opening and now<0 and c.distance<=110 then p.since=now;return false end
    if now-p.since>=limit then p.backoff=now+12;return true end
    return false
end

function M.Resolve(J,bot,E,reuse)
    E=E or _G
    if not M.Enabled(J) or type(E.GetRuneSpawnLocation)~='function' or E.BOT_MODE_RUNE==nil then return nil end
    local now=E.DotaTime()
    if E.GetGameMode()==E.GAMEMODE_MO or E.GetGameMode()==E.GAMEMODE_1V1MID then return nil end
    local state=data(bot)
    if state.clock and now<state.clock then bot.ohaTeamRunes=nil;state=data(bot) end
    state.clock=now
    -- Re-observe public matching for every bid; another actor can change
    -- mode inside the same clock. Only the nominated own actor queries paths.
    local ancient=E.GetAncient(bot:GetTeam())
    if now>=0 and ancient and #J.GetEnemiesNearLoc(ancient:GetLocation(),3200)>0 then return nil end
    local members={}
    local expected=#E.GetTeamPlayers(bot:GetTeam())
    for slot=1,expected do
        local h=E.GetTeamMember(slot);if h then members[#members+1]=h end
    end
    if expected==0 or #members~=expected then
        state.waiting='allied-roster-incomplete'
        if J.Customize.TraceLaneDecisions and (not state.waitTrace or now-state.waitTrace>=2)then
            print('[OHA lane team rune wait]',now,'self='..bot:GetPlayerID(),state.waiting,#members,expected)
            state.waitTrace=now
        end
        return nil
    end
    state.waiting=nil
    state.navigation=state.navigation or {}
    if J.Customize.TraceLaneDecisions then
        state.navigation.trace=function(status,length,count,key,abi,metric,measured)
            print('[OHA lane team rune navigation]',E.DotaTime(),'self='..bot:GetPlayerID(),status,
                'length='..tostring(length),'points='..tostring(count),'key='..tostring(key),'abi='..tostring(abi),
                'engineMetric='..tostring(metric),'measured='..tostring(measured))
        end
    end
    table.sort(members,function(a,b)return a:GetPlayerID()<b:GetPlayerID()end)
    local tasks=definitions(J,E,bot,now,members,state)
    local choices,diagnostics={},{}
    for i,t in ipairs(tasks)do
        choices[i]={false}
        for _,h in ipairs(members)do
            local c,reason=eligibility(J,E,h,t,now,members,state)
            if c and stalled(state,E,c,now) then c,reason=nil,'public-progress-stalled' end
            if c then
                local observed=state.progress[c.id..'/'..t.key]
                c.carry=observed and observed.confirmed and h:GetActiveMode()==E.BOT_MODE_RUNE and 1 or 0
            end
            diagnostics[#diagnostics+1]={spot=t.spot,id=h:GetPlayerID(),reason=reason,
                mode=h:GetActiveMode(),desire=h:GetActiveModeDesire(),distance=E.GetUnitToLocationDistance(h,t.point)}
            if c then choices[i][#choices[i]+1]=c end
        end
    end
    -- Small exact bipartite assignment. One hero cannot reserve two runes,
    -- and a flexible collector cannot consume another hero's only choice.
    local best,used,work={count=-1,confirmed=-1,colocated=-1,value=-1,carry=-1,recipient=-1,support=-1,affinity=math.huge,cost=math.huge},{},{}
    local function better(v)
        for _,key in ipairs({'colocated','confirmed','count','value','carry','recipient','support'})do
            if v[key]~=best[key]then return v[key]>best[key]end
        end
        if v.affinity~=best.affinity then return v.affinity<best.affinity end
        return v.cost<best.cost
    end
    local function choose(i,count,confirmed,colocated,value,carry,recipient,support,affinity,cost)
        if i>#tasks then
            local candidate={count=count,confirmed=confirmed,colocated=colocated,value=value,carry=carry,
                recipient=recipient,support=support,affinity=affinity,cost=cost}
            if better(candidate)then
                best=candidate;best.assignments={}
                for k,v in pairs(work)do best.assignments[k]=v end
            end
            return
        end
        for _,c in ipairs(choices[i])do
            if not c or not used[c.id] then
                work[i]=c
                if c then used[c.id]=true end
                choose(i+1,count+(c and 1 or 0),confirmed+(c and c.task.available and 1 or 0),
                    colocated+(c and c.colocated or 0),value+(c and c.task.available and c.task.value or 0),
                    carry+(c and c.carry or 0),recipient+(c and c.recipient or 0),
                    support+(c and c.support or 0),affinity+(c and c.affinity or 0),cost+(c and c.cost or 0))
                if c then used[c.id]=nil end
                work[i]=nil
            end
        end
    end
    choose(1,0,0,0,0,0,0,0,0,0)
    state.diagnostics,state.assignments=diagnostics,best.assignments
    for _,c in pairs(best.assignments or {})do if c then stalled(state,E,c,now,true)end end
    local mine,ownKeys=nil,{}
    for _,c in pairs(best.assignments or {})do if c and c.member==bot then ownKeys[c.task.key]=true end end
    Navigation.SetTasks(state.navigation,ownKeys)
    for _,c in pairs(best.assignments or {})do
        if c and c.member==bot and not M.Protected(J,bot,E) then
            -- There is no post-fight/tower-trip responsibility before play.
            -- Public real casts, survival, human claims and route safety above
            -- still apply. Do not import an unselected macro proposal at -0:60.
            local ownDuty=now>=0 and J.GetDefenseTeleportDuty and J.GetDefenseTeleportDuty(bot)
            local admission={}
            local ownTrip=now<0 or not J.CanTakePostFightTrip
                or J.CanTakePostFightTrip(bot,c.task.point,false,true,admission)
            if not ownDuty and ownTrip then
                local admitted,why=admit(J,E,bot,c,now,state)
                if admitted then admitted.clock=now;mine=admitted
                else diagnostics[#diagnostics+1]={spot=c.task.spot,id=c.id,reason=why} end
            else diagnostics[#diagnostics+1]={spot=c.task.spot,id=c.id,
                reason=ownDuty and 'own-defense-duty' or 'own-trip-'..tostring(admission.reason or 'denied')} end
        end
    end
    if J.Customize.TraceLaneDecisions and #tasks>0 and (not state.planTrace or now-state.planTrace>=5) then
        local why,observedTasks,assigned={},{},{}
        for _,r in ipairs(diagnostics)do why[#why+1]=r.spot..':'..r.id..':'..r.reason
            ..':mode='..tostring(r.mode)..':desire='..tostring(r.desire)..':d='..tostring(r.distance) end
        for _,t in ipairs(tasks)do observedTasks[#observedTasks+1]=t.spot..':'..t.spawn..':'..t.status
            ..':opening='..tostring(t.opening==true)..':prepare='..tostring(t.prepare==true) end
        for i,c in pairs(best.assignments or {})do if c then assigned[#assigned+1]=tasks[i].spot..':'..c.id end end
        table.sort(assigned)
        print('[OHA lane team rune plan]',now,'self='..bot:GetPlayerID(),'tasks='..#tasks,
            'observed='..table.concat(observedTasks,','),'assigned='..table.concat(assigned,','),'proposed='..best.count,
            'selfAdmitted='..tostring(mine~=nil),table.concat(why,','))
        state.planTrace=now
    end
    return mine
end
function M.Bid(task)return task and (task.task.opening and .93 or .86) or 0 end
function M.Dispatching(bot)return bot.ohaTeamRuneDispatch==true end
local function issue(J,bot,method,...)
    bot.ohaTeamRuneDispatch=true
    local ok,receipt=pcall(J.IssueOwnedAction,bot,'team-rune-task',method,...)
    bot.ohaTeamRuneDispatch=nil
    if not ok then error(receipt,0) end
    return receipt
end
local function cancel(J,bot,receipt)
    bot.ohaTeamRuneDispatch=true
    local ok,result=pcall(J.CancelOwnedAction,bot,receipt)
    bot.ohaTeamRuneDispatch=nil
    if not ok then error(result,0)end
    return result
end
local function exitRisk(J,E,bot)
    local origin=bot:GetLocation()
    if #J.GetEnemiesNearLoc(origin,1000)>0 then return 'visible-rune-threat' end
    if #J.GetLastSeenEnemiesNearLoc(origin,850)>0 then return 'recent-rune-threat' end
    if not effectsSafe(J,E,bot) then return 'rune-exit-effects-uncovered' end
    local nonhero=J.GetSideSupportNonHeroDamage(bot,origin,1.6)
    local projectile=J.GetCreepAttackProjectileWillRealDamage(bot,1.6,true)
    if not finite(nonhero) or not finite(projectile) or nonhero+projectile>0 then return 'rune-exit-incoming-damage' end
end
function M.EscapeReason(J,bot,E)
    E=E or _G
    local s=bot.ohaTeamRunes
    if not M.Enabled(J) or not s or not (s.active or s.exiting) then return end
    if hard(bot) or M.Protected(J,bot,E) then return end
    local reason=exitRisk(J,E,bot)
    if not reason then s.exiting=nil;return end
    -- Preserve an explicitly qualified short pickup; otherwise the existing
    -- selected Retreat expert owns escape. This function never issues moves.
    if s.active and M.Resolve(J,bot,E) then return end
    return reason
end
function M.Release(J,bot,reason)
    local s=bot.ohaTeamRunes
    if s and s.active then
        s.exiting=exitRisk(J,_G,bot)~=nil or nil
        if s.active.receipt then cancel(J,bot,s.active.receipt) end
        if J.Customize.TraceLaneDecisions then
            print('[OHA lane team rune release]',DotaTime(),bot:GetPlayerID(),s.active.key,reason or 'mode-end')
        end
        s.active=nil
    end
end
function M.Think(J,bot,E)
    E=E or _G
    if not M.Enabled(J) then return false end
    if bot:GetActiveMode()~=E.BOT_MODE_RUNE then return true end
    local c=M.Resolve(J,bot,E)
    if J.CanNotUseAction(bot,E.DotaTime()<0) or M.Protected(J,bot,E) then return true end
    if not c then
        local active=bot.ohaTeamRunes and bot.ohaTeamRunes.active~=nil
        M.Release(J,bot,'not-assigned-or-admitted');return active or E.DotaTime()<=45
    end
    local state,now=data(bot),E.DotaTime()
    local t=c.task
    if state.active and state.active.key~=t.key then M.Release(J,bot,'target-changed') end
    local a=state.active
    if not a then
        local p=state.progress[bot:GetPlayerID()..'/'..t.key]
        a={key=t.key,started=p and p.started or now,
            deadline=p and p.deadline or math.max(t.spawn+(t.opening and 45 or 6),now+c.eta*1.35+6)}
        state.active=a
    end
    if now>a.deadline then
        state.ownBackoff[t.key]=now+12
        M.Release(J,bot,'attempt-expired');return true
    end
    if J.Customize.TraceLaneDecisions and (not state.traced or now-state.traced>=2)then
        print('[OHA lane team rune]',now,bot:GetPlayerID(),t.spot,t.spawn,t.status,math.floor(c.distance),a.deadline)
        state.traced=now
    end
    if c.distance>150 then
        if not a.receipt or J.CurrentActionSubmission(bot)~=a.receipt
            or bot:GetCurrentActionType()==E.BOT_ACTION_TYPE_IDLE then
            a.receipt=issue(J,bot,'Action_MoveToLocation',t.point)
        end
    elseif now<0 or t.prepare then
        if a.receipt then cancel(J,bot,a.receipt);a.receipt=nil end
    elseif t.available then
        local result
        state.pickup[t.key],result=Pickup.Step(state.pickup[t.key],now,true,
            bot:GetCurrentActionType()==E.BOT_ACTION_TYPE_PICK_UP_RUNE,true)
        if result=='submit' or result=='retry' then a.receipt=issue(J,bot,'Action_PickUpRune',t.spot) end
        if result=='unconfirmed' then
            state.ownBackoff[t.key]=now+12
            M.Release(J,bot,'pickup-unconfirmed')
        end
    else
        M.Release(J,bot)
    end
    return true
end
return M
