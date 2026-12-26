----------------------------------------------------------------------------------------------------
--- The Creation Come From: BOT EXPERIMENT Credit:FURIOUSPUPPY
--- BOT EXPERIMENT Author: Arizona Fauzie 2018.11.21
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=837040016
--- Refactor: 决明子 Email: dota2jmz@163.com 微博@Dota2_决明子
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1573671599
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1627071163
----------------------------------------------------------------------------------------------------

if GetBot():IsInvulnerable() or not GetBot():IsHero() or not string.find(GetBot():GetUnitName(), "hero") or GetBot():IsIllusion() then
	return
end



local X = {}
local J = require( GetScriptDirectory()..'/FunLib/jmz_func')
local Role = require( GetScriptDirectory()..'/FunLib/aba_role')
local Chat = require( GetScriptDirectory()..'/FunLib/aba_chat' )
local bot = GetBot()
local ProxDist = 1600
local teamPlayers = nil
local pingTimeGap = 20
local bottle = nil

local vRadiantDropLocation = Vector(-6843, -6618, 384)
local vDireDropLocation = Vector(7062, 6200, 384)

local bFWQ = false
if string.find(GetScriptDirectory(), "srcds")
	or string.find(GetScriptDirectory(), "/var/")
then
	bFWQ = true
end






local nRuneList = {
	RUNE_BOUNTY_1,  --天辉野区
	RUNE_BOUNTY_2,	--夜魇野区
--	RUNE_BOUNTY_3,
--	RUNE_BOUNTY_4,
	RUNE_POWERUP_1,  --上路
	RUNE_POWERUP_2,  --下路	
}

if bFWQ then
	nRuneList = {
		RUNE_BOUNTY_1, 
		RUNE_BOUNTY_2,		
	}
end



-- One post-horn rune episode: read-only bids, one selected executor, and a
-- fixed completion deadline. Unknown points only get a short spawn check;
-- a submitted acquisition retains its witnessed point while temporarily unseen.
local runeAttempts = {}
local contactRange = 64
local pickup = nil
local itemHandoff = nil
local coverageWork=nil
local coverageWalkBudget=20
local coverageTotalBudget=23
local function closeCoverage(reason)
    if coverageWork then
        coverageWork.attempt.coverageClosed=coverageWork.attempt.coverageClosed or reason or true
        coverageWork=nil
    end
end
local runeTraceTimes = {}
local function traceRune(event,candidate)
    if bot.xingyiLaneSafetyTrace ~= true then return end
    local at=DotaTime()
    if runeTraceTimes[event] ~= nil and at-runeTraceTimes[event]<1 then return end
    runeTraceTimes[event]=at
    local position=bot:GetLocation()
    print(string.format("[XY rune] t=%.3f event=%s hero=%s mode=%s rune=%d status=%d distance=%.1f deadline=%.3f phase=%s action=%s queued=%d pos=%.0f,%.0f",
        at,event,bot:GetUnitName(),tostring(bot:GetActiveMode()),candidate and candidate.id or -1,
        candidate and candidate.status or -1,candidate and candidate.distance or -1,
        candidate and candidate.deadline or -1,candidate and candidate.phase or "none",tostring(bot:GetCurrentActionType()),bot:NumQueuedActions(),position.x,position.y))
end
local function protectingAttack(actor)
    actor=actor or bot
    if actor:GetCurrentActionType() ~= BOT_ACTION_TYPE_ATTACK then return false end
    local target=actor:GetAttackTarget()
    return target ~= nil and not target:IsNull() and target:CanBeSeen() and target:IsAlive()
end

-- A bid never acquires ownership or advances a distance observation.
local function ownsPickup(attempt)
    return pickup and pickup.attempt==attempt and bot:GetCurrentActionType()==BOT_ACTION_TYPE_PICK_UP_RUNE
end

-- Called only from the selected Rune Think, after admission and queue checks.
-- A turn just outside contact is inconclusive. Require a second outward
-- observation, one more contact radius and at least its walking time.
local function monitorPickup(candidate)
    local at,distance=DotaTime(),candidate.distance
    if at<=pickup.at then return end
    if bot:GetActiveMode()~=BOT_MODE_RUNE or J.CanNotUseAction(bot) or bot:IsRooted()
        or J.IsAttacking(bot) then pickup.outside=nil;return end
    local danger,risk=J.ShouldDisengageLane(bot)
    if danger or (risk and risk.laneExit) then pickup.outside=nil;return end
    local prior=pickup.distance
    pickup.at,pickup.distance=at,distance
    pickup.attempt.observed=true
    if candidate.location.x~=pickup.x or candidate.location.y~=pickup.y then pickup=nil;return end
    if distance<=contactRange or distance<=prior then
        pickup.outside=nil
    else
        if not pickup.outside then
            pickup.outside={at=at,distance=distance}
        elseif distance-pickup.outside.distance>=contactRange
            and at-pickup.outside.at>=contactRange/math.max(1,bot:GetCurrentMovementSpeed()) then
            if not ownsPickup(pickup.attempt) then pickup=nil;return end
            traceRune("pickup-diverged",candidate)
            -- Replace only our still-running pickup. Do not clear a queue,
            -- chase the point again, or guess another engine rune index.
            pickup=nil
            bot:Action_MoveToLocation(bot:GetLocation())
            traceRune("pickup-stop-submitted",candidate)
            return
        end
    end
    traceRune("pickup-in-flight",candidate)
end

local function visibleRiverType(id,loc)
    if type(GetRuneType)~="function" or type(IsLocationVisible)~="function" or not IsLocationVisible(loc) then return nil end
    local kind=GetRuneType(id)
    if type(kind)=="number" and (kind==RUNE_WATER or kind==RUNE_DOUBLEDAMAGE or kind==RUNE_HASTE
        or kind==RUNE_ILLUSION or kind==RUNE_INVISIBILITY or kind==RUNE_REGENERATION
        or kind==RUNE_ARCANE or kind==RUNE_SHIELD) then return kind end
end

-- R387: direct South Water pickup did not address the requested point;
-- yielding at contact let the original native Item mode take it in place.
-- Think alone creates this handoff. Queries neither renew nor issue orders.
local function yieldsToNativeItem()
    local handoff=itemHandoff
    if not handoff or runeAttempts[handoff.id]~=handoff.attempt
        or DotaTime()>handoff.attempt.deadline then return false end
    local point=GetRuneSpawnLocation(handoff.id)
    if point.x~=handoff.location.x or point.y~=handoff.location.y then return false end
    if type(IsLocationVisible)=="function" and IsLocationVisible(point) then
        if GetRuneStatus(handoff.id)==RUNE_STATUS_MISSING then return false end
        local kind=visibleRiverType(handoff.id,point)
        if kind~=nil and kind~=RUNE_WATER then return false end
    end
    return true
end

-- R388: a visible AVAILABLE South rune can have unknown type (-1).
-- Unknown does not mean Water. At contact, let the original native arbiter
-- acquire it without repeating the known-divergent direct South call.
-- Known other types retain their original path; no unseen point may qualify.
local function visibleSouthNativeContact(candidate)
    if not candidate.available or candidate.id~=RUNE_POWERUP_2
        or type(IsLocationVisible)~="function" or not IsLocationVisible(candidate.location) then return false end
    local kind=visibleRiverType(candidate.id,candidate.location)
    return kind==nil or kind==RUNE_WATER
end

-- Only a visible, identified Water rune can be declined on value. Reuse
-- the local contest radius and the existing near-full health threshold.
-- OnStart has not necessarily run yet, so read the live Bottle slot.
local function lowValueWaterTrip(id,loc,distance)
    return distance>1200 and bot:GetHealth()>bot:GetMaxHealth()*0.96
        and bot:GetMana()>=bot:GetMaxMana()
        and bot:GetItemSlotType(bot:FindItemSlot("item_bottle"))~=ITEM_SLOT_TYPE_MAIN
        and type(RUNE_WATER)=="number" and visibleRiverType(id,loc)==RUNE_WATER
end

-- Bounded opening coverage belongs to the original Rune executor. A
-- support may approach its home bounty before the public spawn, rather
-- than wait for somebody to accidentally enter the local1600 radius.
local function coreNeedsCover(actor)
    for index in pairs(GetTeamPlayers(GetTeam())) do
        local ally=GetTeamMember(index)
        if ally and ally~=actor and not ally:IsNull() and ally:IsAlive() and not ally:IsIllusion()
            and ally:GetAssignedLane()==actor:GetAssignedLane()
            and GetUnitToUnitDistance(actor,ally)<=ProxDist and ally:DistanceFromFountain()>750
            and Role.GetCurrentSuitableRole(ally,ally:GetUnitName())~="support" then
            local mode=ally:GetActiveMode()
            local moving=ally:GetCurrentActionType()==BOT_ACTION_TYPE_MOVE_TO
            -- Current native work, not an injury timestamp, owns this cover.
            -- A safety leg can avoid the first hit; requiring damage first
            -- would let a far Rune trip continue through that withdrawal.
            local retreatLeg=mode==BOT_MODE_TEAM_ROAM and ally:GetTarget()==nil and moving
            if retreatLeg or (moving and (mode==BOT_MODE_RETREAT or mode==BOT_MODE_EVASIVE_MANEUVERS)) then
                return true
            end
            -- Hero combat can also be committed before receiving any hit.
            -- A stale mode, ordinary creep target or unseen enemy is not
            -- enough. These are existing native queries, not shared Lua state.
            if mode==BOT_MODE_ATTACK then
                local targets={ally:GetAttackTarget() or false,ally:GetTarget() or false}
                for index=1,2 do
                    local target=targets[index]
                    if target and not target:IsNull() and target:CanBeSeen() and target:IsAlive()
                        and target:IsHero() and target:GetTeam()~=GetTeam() then return true end
                end
            end
            -- Preserve native pressure/control cases whose action has not
            -- become movement yet. CC without hero pressure is not a veto.
            local controlled=ally:IsStunned() or ally:IsHexed() or ally:IsNightmared() or ally:IsRooted()
            if (mode==BOT_MODE_ATTACK or mode==BOT_MODE_RETREAT
                or mode==BOT_MODE_EVASIVE_MANEUVERS or controlled)
                and ally:WasRecentlyDamagedByAnyHero(3.0) then return true end
        end
    end
    return false
end
local function homeCoverage(actor,id,loc)
    local at=DotaTime()
    if at<=0 or at>=600 or (id~=RUNE_BOUNTY_1 and id~=RUNE_BOUNTY_2)
        or actor:GetAssignedLane()==LANE_MID or type(Role.GetCurrentSuitableRole)~="function"
        or Role.GetCurrentSuitableRole(actor,actor:GetUnitName())~="support" then return nil end
    if GetUnitToLocationDistance(GetAncient(GetTeam()),loc)
        >=GetUnitToLocationDistance(GetAncient(GetOpposingTeam()),loc) or coreNeedsCover(actor) then return nil end
    local speed=actor:GetCurrentMovementSpeed()
    if type(speed)~="number" or speed~=speed or speed<=0 or speed>=math.huge then return nil end
    local distance=GetUnitToLocationDistance(actor,loc)
    local walk=distance/speed
    if walk>coverageWalkBudget then return nil end
    -- A far Rune-mode actor is not a point-specific claim. Keep expanded
    -- eligibility regions disjoint: this point must be uniquely closest.
    -- Then it cannot also qualify for any other local or far rune task.
    for _,other in ipairs(nRuneList) do
        if other~=id and GetUnitToLocationDistance(actor,GetRuneSpawnLocation(other))<=distance then return nil end
    end
    return {walk=walk,maxDistance=speed*coverageWalkBudget}
end

-- Only the selected executor can create this memory. Missing/unknown without
-- current vision is not removal evidence (R377); never acquire from a bid,
-- borrow another point/cycle, or extend the already fixed completion time.
local function remembersRune(attempt,cycle,loc,at)
    return attempt~=nil and attempt.phase=="acquire" and attempt.cycle==cycle
        and at<=attempt.deadline and attempt.x==loc.x and attempt.y==loc.y
        and type(IsLocationVisible)=="function" and not IsLocationVisible(loc)
end

-- Probing an unknown point and acquiring a confirmed rune are distinct
-- bounded phases. Selection proposes; only the existing executor commits.
local function selectRuneEpisode(attempt,cycle,confirmed,at,distance,spawn)
    local phase=confirmed and "acquire" or "probe"
    if attempt and attempt.cycle==cycle then
        if attempt.coverageClosed then return nil end
        if attempt.phase=="acquire" then
            if not confirmed or at>attempt.deadline then return nil end
            -- One retry if no handoff was ever seen. Once observed, release
            -- or divergence ends this slot for this cycle, even on re-entry.
            if not ownsPickup(attempt) and (attempt.observed or (attempt.issued or 0)>=2) then return nil end
            return phase,attempt.deadline
        end
        if not confirmed then
            if at>attempt.deadline then return nil end
            return phase,attempt.deadline
        end
        -- First actual availability may be proposed after an old probe
        -- expired. It cannot renew an already committed acquisition.
    end
    return phase,confirmed and at+distance/math.max(1,bot:GetCurrentMovementSpeed())+3 or spawn+3
end

function X.SelectPostHornRune()
    if bFWQ and DotaTime()>10 then return nil end
    if not bot:IsAlive() or J.ShouldDisengageLane(bot) or protectingAttack()
        or not X.IsSuitableToPickRune() then return nil end
    if teamPlayers==nil then teamPlayers=GetTeamPlayers(GetTeam()) end
    local at=DotaTime()
    local maxDistance=ProxDist
    if at>26*60 and X.IsUnitAroundLocation(GetAncient(GetTeam()):GetLocation(),2800) then maxDistance=900 end
    local best=nil
    for _,id in ipairs(nRuneList) do
        local loc=GetRuneSpawnLocation(id)
        local distance=GetUnitToLocationDistance(bot,loc)
        local cover=homeCoverage(bot,id,loc)
        local limit=cover and math.max(maxDistance,cover.maxDistance) or maxDistance
        if distance<=limit and (distance<=contactRange or not bot:IsRooted())
            and not X.IsHumanPlayerNearby(loc)
            and not X.IsPingedByHumanPlayer(loc) and X.IsTheClosestOne(loc,id) then
            local status=GetRuneStatus(id)
            local bounty=id==RUNE_BOUNTY_1 or id==RUNE_BOUNTY_2
            -- Build 7029: both jungle bounty points refresh every four
            -- minutes. River checks retain their two-minute cadence.
            local period=bounty and 240 or 120
            local cycle=math.floor(at/period)
            local spawn=cycle*period
            local available=status==RUNE_STATUS_AVAILABLE
            local nextSpawn=spawn+period
            local attempt=runeAttempts[id]
            local remembered=not available and remembersRune(attempt,cycle,loc,at)
            -- Only an executed check owns the upcoming cycle. Carry that
            -- ownership through early confirmation and subsequent bids.
            local lead=cover and distance>maxDistance and math.max(7,cover.walk) or 7
            local committedUpcoming=attempt and attempt.coverageStarted and attempt.cycle==cycle+1
                and not attempt.coverageClosed and at<=attempt.deadline
            if committedUpcoming or (nextSpawn-at<=lead and ((not available and not remembered) or (attempt and attempt.cycle==cycle+1))) then
                spawn=nextSpawn
                cycle=cycle+1
                remembered=not available and remembersRune(attempt,cycle,loc,at)
            end
            -- A physical trip can straddle a public refresh. An unchanged
            -- AVAILABLE value is not evidence of a different bounty. Keep
            -- this lease until the next cycle beyond its fixed hard stop.
            if attempt and attempt.coverageStarted and cycle<=attempt.coverageThroughCycle then
                cycle=attempt.cycle
                spawn=cycle*period
            end
            local incoming=attempt and attempt.cycle==cycle and attempt.coverageStarted
            local coverage=incoming~=nil and incoming~=false or (cover~=nil and distance>maxDistance)
            local coverageAllowed=not coverage or (cover~=nil
                and (not incoming or (at>=incoming and at<=attempt.deadline and at<=attempt.coverageHardStop and not attempt.coverageClosed)))
            local timely=not coverage or available or remembered or (cover and cover.walk<=spawn+3-at)
            local eligible=(available or remembered or (spawn>0 and at-spawn<=3)) and coverageAllowed and timely
            -- A probe can confirm the previous rune just before the boundary.
            -- Only a different visible type at this point proves a new rune.
            local before=available and attempt and attempt.cycle==cycle and attempt.beforeSpawn
            local replacement=false
            if before and at>=spawn and loc.x==before.x and loc.y==before.y and not ownsPickup(attempt) then
                local kind=visibleRiverType(id,loc)
                if kind and kind~=before.kind then attempt=nil; replacement=true end
            end
            local phase,deadline
            if eligible then
                local confirmed=(available or remembered) and not (coverage and at<spawn)
                phase,deadline=selectRuneEpisode(attempt,cycle,confirmed,at,distance,spawn)
                if deadline and incoming then deadline=math.min(deadline,attempt.deadline,attempt.coverageHardStop) end
            end
            if phase~=nil and not (available and not bounty and lowValueWaterTrip(id,loc,distance)) then
                local candidate={id=id,status=status,distance=distance,location=loc,spawn=spawn,replacement=replacement,
                    cycle=cycle,phase=phase,deadline=deadline,available=available,remembered=remembered,bounty=bounty,maxDistance=limit,coverage=coverage}
                local priority=available and 2 or remembered and 1 or 0
                candidate.priority=priority
                if (available or remembered) and attempt and attempt.cycle==cycle and ownsPickup(attempt) then
                    candidate.inFlight=true
                    return candidate
                end
                -- An available bounty must not be hidden by a closer unknown
                -- river slot or remembered acquisition. Distance only breaks equal confidence.
                if best==nil or priority>best.priority
                    or (priority==best.priority and distance<best.distance) then best=candidate end
            end
        end
    end
    return best
end
local function commitRuneAttempt(candidate)
    local attempt=runeAttempts[candidate.id]
    local priorCoverage=attempt and attempt.cycle==candidate.cycle and attempt.coverageStarted and attempt
    if coverageWork and (coverageWork.id~=candidate.id or coverageWork.attempt.cycle~=candidate.cycle) then
        closeCoverage("different-selected-rune")
    end
    if candidate.replacement or not attempt or attempt.cycle~=candidate.cycle or attempt.phase~=candidate.phase then
        local confirmed=attempt and attempt.cycle==candidate.cycle
            and attempt.phase=="probe" and candidate.phase=="acquire"
        attempt={cycle=candidate.cycle,phase=candidate.phase,deadline=candidate.deadline,
            x=candidate.location.x,y=candidate.location.y}
        runeAttempts[candidate.id]=attempt
        if confirmed then traceRune("probe-confirmed",candidate) end
        if candidate.replacement then traceRune("rune-replaced",candidate) end
    end
    if candidate.coverage then
        if not priorCoverage then
            -- Only a trip first committed to a confirmed bounty may use
            -- measured travel time. A probe retains its spawn cutoff,
            -- including when it changes into an acquisition.
            attempt.directAcquisition=attempt.phase=="acquire" and not attempt.navigation
        end
        attempt.coverageStarted=priorCoverage and priorCoverage.coverageStarted or DotaTime()
        attempt.coverageHardStop=priorCoverage and priorCoverage.coverageHardStop or DotaTime()+coverageTotalBudget
        attempt.coverageThroughCycle=priorCoverage and priorCoverage.coverageThroughCycle
            or math.max(attempt.cycle,math.floor(attempt.coverageHardStop/240))
        attempt.deadline=math.min(attempt.deadline,attempt.coverageHardStop,
            priorCoverage and priorCoverage.deadline or math.huge)
        candidate.deadline=attempt.deadline
        coverageWork={id=candidate.id,attempt=attempt}
    end
    if candidate.available and not candidate.bounty and DotaTime()<candidate.spawn then
        local loc=candidate.location
        local kind=visibleRiverType(candidate.id,loc)
        if kind then attempt.beforeSpawn={kind=kind,x=loc.x,y=loc.y} end
    end
end


-- One path estimate belongs to one selected acquisition. The callback only
-- records geometry; only this Rune Think may finalize its fixed deadline.
-- Never query teammates' private paths or renew a deadline from polling.
local function runeRouteLength(origin,goal,reported,points)
    local function finite(n)return type(n)=="number" and n==n and math.abs(n)<math.huge end
    local function position(p)
        return (type(p)=="table" or type(p)=="userdata") and finite(p.x) and finite(p.y)
            and (p.z==nil or finite(p.z))
    end
    if not finite(reported) or reported<0 or type(points)~="table" or #points==0
        or not position(origin) or not position(goal) then return end
    local count=0
    for key in pairs(points)do
        if type(key)~="number" or key%1~=0 or key<1 or key>#points then return end
        count=count+1
    end
    if count~=#points then return end
    local function distance(a,b,height)
        local x,y,z=a.x-b.x,a.y-b.y,height and ((a.z or 0)-(b.z or 0)) or 0
        return math.sqrt(x*x+y*y+z*z)
    end
    local planar,spatial,previous=0,0,nil
    for _,point in ipairs(points)do
        if not position(point)then return end
        if previous then
            planar=planar+distance(previous,point,false)
            spatial=spatial+distance(previous,point,true)
        end
        previous=point
    end
    if not finite(planar) or not finite(spatial)then return end
    -- R379: the native scalar is the node-to-node cost. Validate that
    -- receipt against its own geometry, not against the requested endpoints.
    local precision=math.max(1,reported,spatial)*0.00001
    if reported+precision<planar or reported>spatial+precision then return end
    local first,last=points[1],points[#points]
    local direct=distance(origin,goal,false)
    local startGap,endGap=distance(origin,first,false),distance(last,goal,false)
    -- Do not lend a coherent but unrelated or reversed route this episode.
    -- Very short projected paths may conservatively keep the old fallback.
    if not finite(direct) or startGap>direct+precision or endGap>direct+precision
        or (#points>1 and (startGap>distance(origin,last,false)+precision
            or endGap>distance(first,goal,false)+precision)) then return end
    local length=distance(origin,first,true)+math.max(reported,spatial)+distance(last,goal,true)
    if finite(length)then return math.max(distance(origin,goal,true),length)end
end

local function traceRuneRouteInput(id,...)
    if bot.xingyiLaneSafetyTrace~=true then return end
    local count=select("#",...)
    local values={...}
    pcall(function()
        local fields={}
        for i=1,math.min(count,4)do
            local value=values[i]
            local shape=type(value)
            if shape=="number" or shape=="boolean" or shape=="string" then
                shape=shape..":"..tostring(value):sub(1,80)
            elseif shape=="table" then
                local keys={}
                for key,v in pairs(value)do
                    keys[#keys+1]=tostring(key):sub(1,30)..":"..type(v)
                    if #keys>=6 then break end
                end
                shape=shape.."["..#value.."]{"..table.concat(keys,",").."}"
                for _,index in ipairs({1,#value})do
                    local v=value[index]
                    if type(v)=="table" or type(v)=="userdata" then
                        shape=shape..";p"..index.."="..tostring(v.x)..","..tostring(v.y)..","..tostring(v.z)
                    end
                end
            end
            fields[#fields+1]="a"..i.."="..shape
        end
        print(string.format("[XY rune-route-input] t=%.3f hero=%s rune=%d argc=%d %s",
            DotaTime(),bot:GetUnitName(),id,count,table.concat(fields," ")))
    end)
end

local function estimateRuneRoute(candidate)
    local attempt=runeAttempts[candidate.id]
    if not attempt or (not (attempt.phase=="acquire" and candidate.available)
        and not (candidate.coverage and attempt.phase=="probe")) then return end
    local at=DotaTime()
    local nav=attempt.navigation
    if not nav then
        local speed=bot:GetCurrentMovementSpeed()
        if type(speed)~="number" or speed~=speed or speed<=0 or speed>=math.huge then return end
        local loc=bot:GetLocation()
        nav={at=at,speed=speed,origin=Vector(loc.x,loc.y,loc.z or 0),
            goal=Vector(candidate.location.x,candidate.location.y,candidate.location.z or 0),untilAt=math.min(at+3,attempt.deadline)}
        attempt.navigation=nav
        if type(GeneratePath)=="function" then
            local ok=pcall(GeneratePath,nav.origin,nav.goal,{},function(...)
                local now=DotaTime()
                if runeAttempts[candidate.id]~=attempt or attempt.navigation~=nav or nav.received or attempt.coverageClosed
                    or now<nav.at or now>nav.untilAt then return end
                nav.received=true
                local length,danger,path=...
                traceRuneRouteInput(candidate.id,...)
                local valid,value=pcall(runeRouteLength,nav.origin,nav.goal,length,path)
                nav.length=valid and value or nil
                nav.reason=nav.length and "route-ready" or "route-invalid"
            end)
            if not ok then nav.received=true;nav.reason="route-error" end
        else nav.received=true;nav.reason="route-unavailable" end
    end
    if nav.finalized then return end
    if at<nav.at or at>nav.untilAt then nav.received=true;nav.reason="route-timeout";nav.length=nil end
    if not nav.received then return end
    nav.finalized=true
    -- A teleport or a different task must not turn a stale origin into a
    -- larger deadline. Normal movement along the initial path is allowed.
    local moved=GetUnitToLocationDistance(bot,nav.origin)
    local currentSpeed=bot:GetCurrentMovementSpeed()
    local usableSpeed=type(currentSpeed)=="number" and currentSpeed==currentSpeed and currentSpeed>0 and currentSpeed<math.huge
    local possible=usableSpeed and math.max(nav.speed,currentSpeed)*math.max(0,at-nav.at)+contactRange or -1
    if nav.length and moved<=possible
        and candidate.location.x==nav.goal.x and candidate.location.y==nav.goal.y then
        local travel=nav.length/nav.speed
        -- A probe has a public spawn cutoff, even after confirmation.
        -- The 20s travel cap belongs only to direct acquisitions, which
        -- also reserve three seconds for pickup inside the 23s hard stop.
        local arrival=nav.at+travel
        local deadline=attempt.deadline
        local reject=false
        if not candidate.coverage then
            deadline=math.max(deadline,arrival+3)
        elseif attempt.directAcquisition then
            deadline=math.min(math.max(deadline,attempt.coverageStarted+travel+3),attempt.coverageHardStop)
            reject=travel>coverageWalkBudget or arrival>deadline
        else
            reject=arrival>deadline
        end
        if reject then
            attempt.coverageClosed="route-arrival-too-late"
            candidate.coverageRejected=true
            traceRune("coverage-route-too-late",candidate)
            return
        end
        if deadline==deadline and deadline<math.huge then
            attempt.deadline=deadline
            candidate.deadline=deadline
            traceRune("route-estimate-applied",candidate)
            if bot.xingyiLaneSafetyTrace==true then
                print(string.format("[XY rune-route] t=%.3f hero=%s rune=%d requestAt=%.3f length=%.1f speed=%.1f deadline=%.3f",
                    at,bot:GetUnitName(),candidate.id,nav.at,nav.length,nav.speed,deadline))
            end
            return
        end
    end
    -- Missing/late/invalid API evidence preserves the existing bounded
    -- direct estimate; it never manufactures an unreachable path or waits.
    traceRune(nav.length and "route-stale" or nav.reason or "route-invalid",candidate)
end

function GetDesire()
    if not bot:IsAlive() or GetGameMode()==GAMEMODE_1V1MID
        or (GetGameMode()==GAMEMODE_MO and DotaTime()<=0)
        or bot:HasModifier("modifier_arc_warden_tempest_double") then return BOT_MODE_DESIRE_NONE end
    if bot:IsInvulnerable() and bot:GetHealth()/bot:GetMaxHealth()>0.96
        and bot:DistanceFromFountain()<100 then return 1.0 end
    if DotaTime()<0 then
        if not bot:WasRecentlyDamagedByAnyHero(12.0) and #bot:GetNearbyHeroes(1400,true,BOT_MODE_NONE)<=1 then
            return BOT_MODE_DESIRE_MODERATE
        end
        return BOT_MODE_DESIRE_NONE
    end
    if yieldsToNativeItem() then return BOT_MODE_DESIRE_NONE end
    local candidate=X.SelectPostHornRune()
    traceRune(candidate~=nil and "bid" or "no-task",candidate)
    if candidate==nil then return BOT_MODE_DESIRE_NONE end
    return X.CountDesire(candidate.phase=="acquire" and (candidate.bounty and BOT_MODE_DESIRE_HIGH or BOT_MODE_DESIRE_MODERATE)
        or BOT_MODE_DESIRE_MODERATE,candidate.distance,candidate.maxDistance)
end

function OnStart()
	local bottle_slot = bot:FindItemSlot('item_bottle')
	if bot:GetItemSlotType(bottle_slot) == ITEM_SLOT_TYPE_MAIN then
		bottle = bot:GetItemInSlot(bottle_slot)
	end	
end

function OnEnd()
    closeCoverage("mode-ended")
    pickup=nil
	bottle = nil
end

function Think()

	if bot:IsInvulnerable() 
		and bot:GetHealth() / bot:GetMaxHealth() > 0.96
		and bot:DistanceFromFountain() < 100
	then
		bot:Action_MoveToLocation(bot:GetLocation()+ RandomVector(500) )
		return
	end
	
	if bot:IsChanneling() 
		or bot:NumQueuedActions() > 0
		or bot:IsCastingAbility()
		or bot:IsUsingAbility()
		or ( GetGameState() ~= GAME_STATE_PRE_GAME and GetGameState() ~= GAME_STATE_GAME_IN_PROGRESS ) 
	then 
        if pickup then pickup.outside=nil end
		return
	end
	
	
	if DotaTime() < 0 
	then 

		if DotaTime() < - 25 
		then 
			local vGoOutLocation = X.GetGoOutLocation()
			
			if GetUnitToLocationDistance(bot, vGoOutLocation) > 500
			then
				bot:Action_MoveToLocation(vGoOutLocation)
				return
			end		
		
			bot:Action_ClearActions(false)
			return 
		end
		
		if GetTeam() == TEAM_RADIANT 
		then
			if bot:GetAssignedLane() == LANE_BOT 
			then 
				-- bot:Action_MoveToLocation( GetTower( TEAM_RADIANT, TOWER_BOT_2 ):GetLocation() + RandomVector( 20 ) )
				bot:Action_MoveToLocation( GetRuneSpawnLocation(RUNE_BOUNTY_2) + RandomVector( 50 ) )  --B2
				return
			else
				if not bFWQ then bot:Action_MoveToLocation( GetRuneSpawnLocation(RUNE_POWERUP_1) + RandomVector( 50 ) ) end  --P1
				return
			end
		else
			if bot:GetAssignedLane() == LANE_TOP 
			then 
				-- bot:Action_MoveToLocation( GetTower( TEAM_DIRE, TOWER_TOP_2 ):GetLocation() + RandomVector( 20 ))
				bot:Action_MoveToLocation( GetRuneSpawnLocation(RUNE_BOUNTY_1) + RandomVector( 50 ) )   --B1
				return
			else
				if not bFWQ then bot:Action_MoveToLocation( GetRuneSpawnLocation(RUNE_POWERUP_2) + RandomVector( 50 ) ) end  --P2
				return
			end
		end
	end	
	
	
	
    -- Recompute the actual opportunity after selection; cached proposals never
    -- make a missing rune or an expired wait into an active command.
    if yieldsToNativeItem() then return end
    itemHandoff=nil
    local candidate=X.SelectPostHornRune()
    if candidate and candidate.inFlight then monitorPickup(candidate);return end
    pickup=nil
    if candidate==nil then closeCoverage("live-recheck-released");traceRune("released",nil); return end
    if (candidate.available or candidate.remembered) and not (candidate.coverage and DotaTime()<candidate.spawn) then
        if candidate.available and bottle~=nil and candidate.distance<1200 and bottle:IsFullyCastable()
            and bottle:GetCurrentCharges()>0
            and (bot:GetHealth()<bot:GetMaxHealth() or bot:GetMana()<bot:GetMaxMana()) then
            commitRuneAttempt(candidate)
            bot:Action_UseAbility(bottle)
            traceRune("bottle-submitted",candidate)
            return
        end
        if candidate.available and X.CouldBlink(bot,candidate.location) then
            commitRuneAttempt(candidate);traceRune("blink-submitted",candidate);return
        end
        -- R302: far PickUpRune submissions did not produce approach movement.
        -- Approach belongs to this existing executor, at the exact stable
        -- spawn point. Only close contact delegates the actual pickup.
        if candidate.distance>contactRange then
            commitRuneAttempt(candidate)
            estimateRuneRoute(candidate)
            if candidate.coverageRejected then return end
            bot:Action_MoveToLocation(candidate.location)
            traceRune("pickup-approach-submitted",candidate)
        elseif bot:GetCurrentActionType()~=BOT_ACTION_TYPE_PICK_UP_RUNE
            and visibleSouthNativeContact(candidate) then
            commitRuneAttempt(candidate)
            itemHandoff={id=candidate.id,attempt=runeAttempts[candidate.id],
                location=Vector(candidate.location.x,candidate.location.y,candidate.location.z or 0)}
            traceRune("item-handoff-selected",candidate)
            -- No Lua pickup, move, stop or queue clear. The next bid yields
            -- to the original engine arbiter, including its native Item mode.
        elseif candidate.available and bot:GetCurrentActionType()~=BOT_ACTION_TYPE_PICK_UP_RUNE then
            commitRuneAttempt(candidate)
            bot:Action_PickUpRune(candidate.id)
            local attempt=runeAttempts[candidate.id]
            attempt.issued=(attempt.issued or 0)+1
            pickup={attempt=attempt,at=DotaTime(),distance=candidate.distance,
                x=candidate.location.x,y=candidate.location.y}
            traceRune("pickup-submitted",candidate)
        end
    else
        commitRuneAttempt(candidate)
        if candidate.coverage then
            estimateRuneRoute(candidate)
            if candidate.coverageRejected then return end
        end
        bot:Action_MoveToLocation(candidate.location)
        traceRune("spawn-check-move-submitted",candidate)
    end
end

function X.GetDistance(s, t)
    return math.sqrt((s[1]-t[1])*(s[1]-t[1]) + (s[2]-t[2])*(s[2]-t[2]))
end

function X.GetXUnitsTowardsLocation( hUnit, vLocation, nDistance)
    local direction = (vLocation - hUnit:GetLocation()):Normalized()
    return hUnit:GetLocation() + direction * nDistance
end

function X.CountDesire(base_desire, dist, maxDist)
	 return base_desire + math.floor((RemapValClamped( dist, maxDist, 0, 0, 1 - base_desire))*40)/40
end	

function X.IsHumanPlayerNearby(runeLoc)
	
	
	for k,v in pairs(teamPlayers)
	do
		local member = GetTeamMember(k)
		if member ~= nil and not IsPlayerBot(v) and member:IsAlive() 
		then
			local humanDist = GetUnitToLocationDistance(member, runeLoc)
			local selfDist = GetUnitToLocationDistance(bot, runeLoc)
			if ( selfDist > 800 and humanDist < 2800 )
				or humanDist < 2000
			then
				return true
			end
		end
	end
	
	return false
end

function X.IsPingedByHumanPlayer(runeLoc)


	local listPings = {}
	local dist2 = GetUnitToLocationDistance(bot, runeLoc)
	for k,v in pairs(teamPlayers)
	do
		local member = GetTeamMember(k)
		if member ~= nil and not member:IsIllusion() and not IsPlayerBot(v) and member:IsAlive() then
			local ping = member:GetMostRecentPing()
			table.insert(listPings, ping)
		end
	end
	for _,p in pairs(listPings)
	do
		if p ~= nil and not p.normal_ping and X.GetDistance(p.location, runeLoc) < 1200 and dist2 < 1200 and GameTime() - p.time < pingTimeGap then
			return true
		end
	end
	return false
end

-- A brief self-heal blocks the Rune writer, not ownership of a home trip
-- already under way. Only this VM knows the exact point and lease.
-- Think still yields to any cast. Real mode exits always close the trip.
local function healingOnHomeTrip(actor,id,loc,distance)
    if actor~=bot or not coverageWork or coverageWork.id~=id
        or actor:GetActiveMode()~=BOT_MODE_RUNE or actor:NumQueuedActions()>0 then return false end
    local attempt=coverageWork.attempt
    local at=DotaTime()
    if attempt~=runeAttempts[id] or attempt.coverageClosed
        or loc.x~=attempt.x or loc.y~=attempt.y or at<attempt.coverageStarted
        or at>attempt.deadline or at>attempt.coverageHardStop then return false end
    if attempt.phase=="probe" then
        if at>=attempt.cycle*240 then return false end
    elseif attempt.phase=="acquire" then
        -- Only resume a committed approach. No admission from an item,
        -- contact/pickup retry, or new clock. Selection still checks
        -- availability or unexpired unseen memory and live cover needs.
        if not attempt.navigation or attempt.issued or distance<=contactRange
            or at<attempt.cycle*240 then return false end
    else return false end
    local speed=actor:GetCurrentMovementSpeed()
    if type(speed)~="number" or not (speed>0 and speed<math.huge)
        or distance>speed*(attempt.deadline-at) or type(actor.GetCurrentActiveAbility)~="function" then return false end
    local item=actor:GetCurrentActiveAbility()
    if not item or item:IsNull() then return false end
    local name=item:GetName()
    return name=="item_tango" or name=="item_tango_single"
end

-- Rank one publicly available actor, rather than independently vetoing
-- a mid for a carry and the carry for the mid. The selected Rune Think
-- still revalidates its own threat, episode, target and action locks.
-- No teammate path query, foreign safety-controller call or claim write.
function X.IsRuneActorAvailable(actor,runeLoc,id)
    if actor==nil or actor:IsNull() or not actor:IsAlive() or actor:IsIllusion() or not actor:IsBot()
        or actor:HasModifier("modifier_arc_warden_tempest_double") then return false end
    local distance=GetUnitToLocationDistance(actor,runeLoc)
    local cover=distance>ProxDist and homeCoverage(actor,id,runeLoc)
    if (distance>ProxDist and not cover) or (distance>contactRange and actor:IsRooted())
        or not X.IsSuitableToPickRune(actor) or protectingAttack(actor)
        or actor:IsChanneling()
        or ((actor:IsCastingAbility() or actor:IsUsingAbility()) and not healingOnHomeTrip(actor,id,runeLoc,distance))
        or (type(actor.IsStunned)=="function" and actor:IsStunned())
        or (type(actor.IsNightmared)=="function" and actor:IsNightmared()) then return false end
    -- A pending move/pickup from the already selected Rune mode is still
    -- that actor's task. Think waits for its queue; another bidder must not
    -- take it merely because the engine has not published the move yet.
    local action=actor:GetCurrentActionType()
    local nativePickup=action==BOT_ACTION_TYPE_PICK_UP_RUNE and distance<=contactRange
    local admittedRune=actor:GetActiveMode()==BOT_MODE_RUNE
    local pendingRune=admittedRune
        and (action==BOT_ACTION_TYPE_MOVE_TO or action==BOT_ACTION_TYPE_PICK_UP_RUNE)
    if actor:NumQueuedActions()>0 and not (pendingRune or nativePickup) then return false end
    return true,distance,nativePickup,admittedRune
end

function X.IsTheClosestOne(r,id)
    local power=not X.IsNotPowerRune(r)
    local chosen,bestRank,bestDistance,bestPlayer
    for k,player in pairs(teamPlayers) do
        local actor=GetTeamMember(k)
        -- An unselected teammate has no claim: its private episode or
        -- safety admission may decline. Actual Rune mode admission alone
        -- can arbitrate against our bid; Think reranks before its writer.
        local ready,distance,nativePickup,admittedRune=X.IsRuneActorAvailable(actor,r,id)
        if ready and (actor==bot or admittedRune or nativePickup) then
            local rank=2
            if nativePickup then rank=-1
            elseif power and distance<1200 then
                if actor:GetAssignedLane()==LANE_MID then rank=0
                elseif Role.CanBeSafeLaneCarry(actor:GetUnitName())
                    and ((GetTeam()==TEAM_DIRE and actor:GetAssignedLane()==LANE_TOP)
                        or (GetTeam()==TEAM_RADIANT and actor:GetAssignedLane()==LANE_BOT)) then rank=1 end
            end
            if chosen==nil or rank<bestRank or (rank==bestRank and (distance<bestDistance or (distance==bestDistance and player<bestPlayer))) then
                chosen,bestRank,bestDistance,bestPlayer=actor,rank,distance,player
            end
        end
    end
    return chosen==bot
end

function X.IsSuitableToPickRune(actor)
	actor=actor or bot
	local mode = actor:GetActiveMode()
	local nEnemies = actor:GetNearbyHeroes(1300, true, BOT_MODE_NONE)
	
	if ( mode == BOT_MODE_RETREAT and actor:GetActiveModeDesire() > BOT_MODE_DESIRE_HIGH )
		or ( #nEnemies >= 1 and X.IsIBecameTheTarget(nEnemies,actor) )
		or ( actor:WasRecentlyDamagedByAnyHero(5.0) and mode == BOT_MODE_RETREAT )
		or ( GetUnitToUnitDistance(actor, GetAncient(GetTeam())) < 2500 and DotaTime() > 0 )
		or GetUnitToUnitDistance(actor, GetAncient(GetOpposingTeam())) < 4000
		or actor:HasModifier('modifier_item_shadow_amulet_fade')
	then
		return false
	end
	
	return true
	
end


function X.IsIBecameTheTarget(units,actor)
    actor=actor or bot
	for _,u in pairs(units) 
	do
		if u:CanBeSeen()
			and u:GetAttackTarget() == actor
		then
			return true
		end
	end
	return false
end

function X.IsNotPowerRune(runeLoc)
	
	local rLocOne = GetRuneSpawnLocation(RUNE_POWERUP_1)
	local rLocTwo = GetRuneSpawnLocation(RUNE_POWERUP_2)
	
	if X.GetDistance(rLocOne, runeLoc) >= 600 and X.GetDistance(rLocTwo, runeLoc) >= 600
	then
		return true
	end
	
	return false
end

function X.CouldBlink(bot,nLocation)
	
	local blinkSlot = bot:FindItemSlot("item_blink")
	
	if bot:GetItemSlotType(blinkSlot) == ITEM_SLOT_TYPE_MAIN 
	   or bot:GetUnitName() == "npc_dota_hero_antimage"
	then
		local blink = bot:GetItemInSlot(blinkSlot)	
		if bot:GetUnitName() == "npc_dota_hero_antimage"
		then
			blink = bot:GetAbilityByName( "antimage_blink" )
		end
	
		if blink ~= nil 
		   and blink:IsFullyCastable() 
		then
			local bDist = GetUnitToLocationDistance(bot,nLocation)
			local maxBlinkLoc = X.GetXUnitsTowardsLocation(bot, nLocation, 1199 )
			if bDist <= 500
			then
				return false
			elseif bDist < 1200
				then
					bot:Action_UseAbilityOnLocation(blink, nLocation)
					return true
			elseif IsLocationPassable(maxBlinkLoc)
				then
					bot:Action_UseAbilityOnLocation(blink, maxBlinkLoc)
					return true
			end
		end
	end
	
	return false
end

function X.IsUnitAroundLocation(vLoc, nRadius)
	for i,id in pairs(GetTeamPlayers(GetOpposingTeam())) do
		if IsHeroAlive(id) then
			local info = GetHeroLastSeenInfo(id)
			if info ~= nil then
				local dInfo = info[1]
				if dInfo ~= nil and X.GetDistance(vLoc, dInfo.location) <= nRadius and dInfo.time_since_seen < 1.0 then
					return true
				end
			end
		end
	end
	return false
end

function X.GetGoOutLocation()

	local nLane = bot:GetAssignedLane()	
	local vLocation = X.GetXUnitsTowardsLocation(GetTower(GetTeam(),TOWER_MID_2),GetTower(GetTeam(),TOWER_MID_1):GetLocation(),300)
	
	if nLane == LANE_BOT
	then
		vLocation = X.GetXUnitsTowardsLocation(GetTower(GetTeam(),TOWER_BOT_2),GetTower(GetTeam(),TOWER_BOT_1):GetLocation(),300)
	elseif nLane == LANE_TOP
	then
		vLocation = X.GetXUnitsTowardsLocation(GetTower(GetTeam(),TOWER_TOP_2),GetTower(GetTeam(),TOWER_TOP_1):GetLocation(),300)
	end
	
	return vLocation

end
-- dota2jmz@163.com QQ:2462331592..