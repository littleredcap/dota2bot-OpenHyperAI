local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Item = J.Item
local Supply = {}
local function trace(bot, ...)
    if J.Customize and J.Customize.TraceEngineDispatch then
        require(GetScriptDirectory() .. '/FunLib/engine_probe').Emit(J.Customize, bot, ...)
    end
end

local healthItems = {item_flask=true, item_tango=true, item_tango_single=true}
local manaItems = {item_clarity=true, item_enchanted_mango=true}
local both = {item_bottle=true, item_famango=true, item_great_famango=true, item_greater_famango=true}

local function findRegen(bot, unit, first, last, health, durableOnly)
    if not unit or unit:IsNull() then return nil end
    for i = first, last do
        local item = unit:GetItemInSlot(i)
        if item and not item:IsNull() then
            local name, charges = item:GetName(), item:GetCurrentCharges()
            if charges > 0 and (not durableOnly or name ~= 'item_tango_single')
                and ((health and healthItems or manaItems)[name] or both[name]
                or ((name == 'item_magic_stick' or name == 'item_magic_wand') and J.CanRecoverWithLaneStick(bot, item, health))) then
                return name, i
            end
        end
    end
end

local function usableSlot(bot, allowUtilitySwap)
    local component, utility
    for i = 0, 5 do
        local item = bot:GetItemInSlot(i)
        if not item then return i end
        local name = item:GetName()
        if name == 'item_branches' or string.find(name, '^item_recipe_') then
            component = i
        elseif allowUtilitySwap and utility == nil
            and (name == 'item_smoke_of_deceit' or name == 'item_ward_observer'
                or name == 'item_ward_sentry' or name == 'item_ward_dispenser') then
            utility = i
        end
    end
    return component or utility
end

local function fountainRestockSlot(bot)
    local shared
    for i = 0, 5 do
        local item = bot:GetItemInSlot(i)
        if not item then return i end
        if item:GetName() == 'item_tango_single' then shared = i end
    end
    if shared then
        for i = 6, 8 do
            if not bot:GetItemInSlot(i) then return shared, i end
        end
    end
end

-- Moving a consumable out of the backpack starts its item cooldown. Do it
-- at a quiet moment and before delivery-route checks; it is already carried.
local function activateCarriedHealth(bot, hp)
    if hp > 0.82 or bot:OriginalGetMaxHealth() - bot:OriginalGetHealth() < 145
        or bot:HasModifier('modifier_tango_heal') or bot:HasModifier('modifier_flask_healing')
        or bot:HasModifier('modifier_bottle_regeneration') or bot:HasModifier('modifier_teleporting')
        or bot:IsChanneling() or bot:IsUsingAbility() or bot:GetActiveMode() == BOT_MODE_WARD
        or bot:WasRecentlyDamagedByAnyHero(2)
        or #bot:GetNearbyHeroes(750, true, BOT_MODE_NONE) > 0 then return end
    if findRegen(bot, bot, 0, 5, true) then return end
    local name, slot = findRegen(bot, bot, 6, 8, true)
    if not name then return end
    local main = usableSlot(bot, true)
    if main ~= nil then
        bot:ActionImmediate_SwapItems(slot, main)
        trace(bot, 'supply-activate-carried', 5, name, slot, main)
    end
end

local function almostOutOfTangos(bot, held)
    if held and held ~= 'item_tango' and held ~= 'item_tango_single' then return false end
    local charges = 0
    for slot = 0, 8 do
        local item = bot:GetItemInSlot(slot)
        if item and not item:IsNull() then
            local name = item:GetName()
            if name == 'item_tango' then charges = charges + item:GetCurrentCharges() end
            if item:GetCurrentCharges() > 0 and (both[name] or name == 'item_flask' or name == 'item_tango_single'
                or (name == 'item_magic_stick' or name == 'item_magic_wand') and J.CanRecoverWithLaneStick(bot, item, true)) then
                return false
            end
        end
    end
    return charges <= 1
end

local function isNearCourierLeg(point, start, finish, length, reach)
    return J.IsPointWithinFiniteSegment(point, start, finish, reach, true, length)
end

local function safeCourierLeg(start, finish, observable)
    local length = J.GetLocationToLocationDistance(start, finish)
    local enemies
    if observable then enemies = GetUnitList(UNIT_LIST_ENEMY_HEROES)
    else enemies = J.GetEnemiesNearLoc(start, length + 2050) end
    for _, enemy in ipairs(enemies) do
        -- The legacy dispatch path keeps its original query order. An inflight
        -- observation must establish visibility before reading enemy state.
        if not observable or enemy:CanBeSeen() and J.IsValidHero(enemy)
            and GetUnitToLocationDistance(enemy, start) <= length + 2050
            and not J.IsSuspiciousIllusion(enemy) and not J.IsMeepoClone(enemy)
            and not enemy:HasModifier('modifier_arc_warden_tempest_double') then
            local reach = math.max(850, enemy:GetAttackRange() + enemy:GetCurrentMovementSpeed() * 1.5 + 115)
            local at = enemy:GetLocation()
            if isNearCourierLeg(at, start, finish, length, reach) then return false, 'visible', enemy, at, reach end
        end
    end
    for _, player in ipairs(GetTeamPlayers(GetOpposingTeam())) do
        if IsHeroAlive(player) then
            local info = GetHeroLastSeenInfo(player)
            local seen = info and info[1]
            if seen and seen.time_since_seen < 5
                and isNearCourierLeg(seen.location, start, finish, length, 850) then
                return false, 'last-seen', player, seen.location, 850
            end
        end
    end
    return true
end

-- The position of our own courier is observable even if the killer was not.
-- Keep a small, short-lived team memory so a respawn does not repeat the route.
function Supply.ObserveCourier(bot, courier, state, now)
    local last = bot.ohaCourierLastOutside
    if state == COURIER_STATE_DEAD or not courier:IsAlive() then
        bot.ohaCourierLastOutside = nil
        if last and now >= last.time and now - last.time <= 1.5 then
            bot.ohaCourierLoss = {location=last.location,time=now}
            if J.Customize and J.Customize.TraceEngineDispatch then
                trace(bot, 'courier-loss', 0, math.floor(last.location.x), math.floor(last.location.y))
            end
        end
        return
    end
    bot.ohaCourierLastOutside = courier:DistanceFromFountain() > 900
        and {location=courier:GetLocation(),time=now} or nil
end

local function safeCargoLeg(bot, start, finish, evidence)
    local safe, source, actor, contact, reach = safeCourierLeg(start, finish, evidence ~= nil)
    if not safe then
        if evidence then
            evidence.source, evidence.actor, evidence.contact, evidence.reach = source, actor, contact, reach
            evidence.contactUnsafe = true
        end
        return false
    end
    local now = evidence and evidence.observedAt or DotaTime()
    local length = J.GetLocationToLocationDistance(start, finish)
    local function blocked(member)
        local loss = member and member.ohaCourierLoss
        if not loss or now < loss.time or now - loss.time >= 105
            or not isNearCourierLeg(loss.location, start, finish, length, 650) then return false end
        if evidence then
            evidence.source, evidence.actor, evidence.contact, evidence.reach = 'courier-loss', member, loss.location, 650
        elseif J.Customize and J.Customize.TraceEngineDispatch then
            trace(bot, 'courier-loss-route', 4, member:GetPlayerID(), math.floor(now - loss.time))
        end
        return true
    end
    if blocked(bot) then return false end
    for slot = 1, #GetTeamPlayers(bot:GetTeam()) do
        local ally = GetTeamMember(slot)
        if ally ~= bot and blocked(ally) then return false end
    end
    return true
end

-- An observation of the command already in flight, never a new transfer or a
-- certificate for the whole recipient leg. All consumers reuse this same object.
function Supply.ReviewCourierInflight(bot, courier, state, observedAt)
    if not (J.Customize and J.Customize.TestCourierInflightSafety)
        or state ~= COURIER_STATE_DELIVERING_ITEMS then return nil end
    local review = {bot=bot,courier=courier,state=state,observedAt=observedAt or DotaTime(),
        horizon=0.9,allow=false,reason='short-unknown',contactUnsafe=false}
    bot.ohaCourierInflightReview = review
    local ok, safe = pcall(function()
        local function pointKnown(point)
            return point ~= nil and type(point.x)=='number' and type(point.y)=='number'
                and point.x==point.x and point.y==point.y
                and math.abs(point.x)<math.huge and math.abs(point.y)<math.huge
        end
        review.origin, review.projected = courier:GetLocation(), courier:GetExtrapolatedLocation(0.9)
        if not pointKnown(review.origin) or not pointKnown(review.projected) then return nil end
        return safeCargoLeg(bot,review.origin,review.projected,review)
    end)
    if ok and safe ~= nil then
        review.allow = safe == true
        review.reason = review.allow and 'short-clear' or review.source or 'short-unknown'
    elseif not ok then
        review.error = tostring(safe):sub(1,160)
    end
    return review
end

local function currentInflightReview(bot, courier, state, review)
    return type(review) == 'table' and review == bot.ohaCourierInflightReview
        and review.bot == bot and review.courier == courier and review.state == state
        and review.observedAt == DotaTime()
end

function Supply.TraceCourierInflight(bot, review, event, accepted)
    if not (review and J.Customize and J.Customize.TraceCourierRoute and J.Customize.TraceEngineDispatch) then return end
    local last = bot.ohaCourierInflightTrace
    if event == 'review' and last and last.reason == review.reason
        and review.observedAt >= last.at and review.observedAt < last.at + 1.5 then return end
    if event == 'review' then bot.ohaCourierInflightTrace={reason=review.reason,at=review.observedAt} end
    local function coord(point,key) return point and point[key] or '-' end
    trace(bot,'courier-inflight-review',0,'TestCourierInflightSafety=true',event,
        review.observedAt,review.state,tostring(review.allow),review.reason,
        review.source or '-',tostring(review.actor or '-'),
        coord(review.origin,'x'),coord(review.origin,'y'),coord(review.projected,'x'),coord(review.projected,'y'),
        coord(review.contact,'x'),coord(review.contact,'y'),review.reach or '-',review.horizon,
        accepted == nil and '-' or tostring(accepted),review.error or '-')
end

-- Opt-in ordinary delivery audit. Keep decisions and ActionImmediate calls in
-- the existing owner; a cleared route and a successful transfer are different events.
function Supply.TraceCourierRoute(bot, courier, event, state, accepted)
    if not (J.Customize and J.Customize.TraceCourierRoute and J.Customize.TraceEngineDispatch) then return end
    local now = DotaTime()
    if now < 60 or now >= 1500 or courier == nil or courier:IsNull() then return end
    local sample = bot.ohaCourierRouteTrace
    if not sample or now < sample.started then
        sample={id=0,started=now,active=false}
        bot.ohaCourierRouteTrace=sample
    end
    local delivery = state == COURIER_STATE_DELIVERING_ITEMS
    if event == 'stash-send' or event == 'carry-send' then
        sample.id = sample.id + 1
        sample.started, sample.active = now, accepted == true
    elseif event == 'motion' then
        if not (sample.active or delivery or state == COURIER_STATE_RETURNING_TO_BASE) then return end
        if sample.lastState == state and now < (sample.nextMotion or 0) then return end
        sample.nextMotion = now + 3
    end
    local recipient, at = bot:GetLocation(), courier:GetLocation()
    local foes,routeFoes,routeSeen={},{},{}
    local length=J.GetLocationToLocationDistance(at,recipient)
    for _, foe in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)) do
        if J.IsValidHero(foe) and foe:CanBeSeen() and not J.IsSuspiciousIllusion(foe) then
            local gap=GetUnitToLocationDistance(foe,at)
            local id=foe:GetPlayerID()
            if gap <= 1500 then foes[#foes+1]=id..':'..math.floor(gap) end
            local reach=math.max(850,foe:GetAttackRange()+foe:GetCurrentMovementSpeed()*1.5+115)
            if isNearCourierLeg(foe:GetLocation(),at,recipient,length,reach) then routeFoes[#routeFoes+1]=id end
        end
    end
    for _, id in ipairs(GetTeamPlayers(GetOpposingTeam())) do
        if IsHeroAlive(id) then
            local last=GetHeroLastSeenInfo(id)
            last=last and last[1]
            if last and last.time_since_seen < 5 and isNearCourierLeg(last.location,at,recipient,length,850) then
                routeSeen[#routeSeen+1]=id..':'..math.floor(last.time_since_seen*10)
            end
        end
    end
    table.sort(foes)
    table.sort(routeFoes)
    table.sort(routeSeen)
    local lastSeen=J.GetLastSeenEnemiesNearLoc(at,1500)
    table.sort(lastSeen)
    trace(bot,'courier-route-audit', 0,
        sample.id,event,state,accepted == nil and '-' or tostring(accepted),
        math.floor(at.x), math.floor(at.y),math.floor(recipient.x),math.floor(recipient.y),
        courier:GetHealth(),bot:GetCourierValue(),bot:GetStashValue(),
        #foes > 0 and table.concat(foes,',') or '-',
        #lastSeen > 0 and table.concat(lastSeen,',') or '-',
        #routeFoes > 0 and table.concat(routeFoes,',') or '-',
        #routeSeen > 0 and table.concat(routeSeen,',') or '-')
    sample.lastState=state
    if event == 'motion' and not delivery and (state == COURIER_STATE_AT_BASE or state == COURIER_STATE_DEAD) then
        sample.active = false
    end
end

function Supply.IsCourierExposed(courier, bot)
    local origin, projected = courier:GetLocation(), courier:GetExtrapolatedLocation(0.9)
    local safe, source, actor, contact, reach = safeCourierLeg(origin, projected)
    if not safe and bot and J.Customize and J.Customize.TraceCourierRoute and DotaTime() < 600 then
        local id = source == 'visible' and actor:GetPlayerID() or actor
        trace(bot, 'courier-short-contact', 1.5, source, id,
            math.floor(origin.x), math.floor(origin.y), math.floor(projected.x), math.floor(projected.y),
            math.floor(contact.x), math.floor(contact.y), math.floor(reach),
            math.floor(J.GetLocationToLocationDistance(origin, projected)), math.floor(courier:GetCurrentMovementSpeed()))
    end
    return not safe
end

function Supply.CanDeliverCourier(bot, courier, collectStash)
    local start, destination = courier:GetLocation(), bot:GetLocation()
    if collectStash then
        local fountain = J.GetTeamFountain()
        if courier:DistanceFromFountain() > 800 and not safeCargoLeg(bot, start, fountain) then return false end
        start = fountain
    end
    return safeCargoLeg(bot, start, destination)
end

-- Stash and carry share this ordinary dispatch gate. Urgent supply has
-- its own deadline and is not held by failed ordinary trips.
function Supply.GetCourierRecipientVeto(bot)
    if not bot:IsAlive() then return 'recipient-dead' end
    if bot:HasModifier('modifier_teleporting') then return 'recipient-teleport' end
end

function Supply.GetOrdinaryCourierDispatch(bot, courier, collectStash)
    local recipientVeto = Supply.GetCourierRecipientVeto(bot)
    if recipientVeto then
        if J.Customize and J.Customize.TraceCourierRoute then
            trace(bot, 'courier-dispatch-hold', 1.0, recipientVeto, collectStash and 'stash' or 'carry')
        end
        return false
    end
    if not Supply.CanDeliverCourier(bot, courier, collectStash) then return false end
    if not (J.Customize and J.Customize.TestSideCourierRetryWindow) then return true end
    local now, lane = DotaTime(), bot:GetAssignedLane()
    if now < 60 or now >= 600 or (lane ~= LANE_TOP and lane ~= LANE_BOT) then return true end
    local trip = {at=now, from=courier:GetLocation(), to=bot:GetLocation(),
        value=bot:GetCourierValue()+bot:GetStashValue()}
    local retry = require(GetScriptDirectory() .. '/FunLib/side_courier_retry')
    local untilTime = retry.GetHoldUntil(bot.ohaOrdinaryCourierRoute, trip, J.GetLocationToLocationDistance)
    if untilTime then
        trace(bot, 'courier-retry-hold', 2.0, trip.value, string.format('%.2f', untilTime),
            math.floor(trip.from.x), math.floor(trip.from.y), math.floor(trip.to.x), math.floor(trip.to.y))
        return false
    end
    return true, trip
end

function Supply.NoteOrdinaryCourierDispatch(bot, trip, accepted)
    if not trip or accepted ~= true then return end
    local retry = require(GetScriptDirectory() .. '/FunLib/side_courier_retry')
    bot.ohaOrdinaryCourierRoute = retry.NoteDispatch(bot.ohaOrdinaryCourierRoute, trip, accepted)
end

function Supply.NoteOrdinaryCourierRecall(bot, seconds, reason, accepted)
    if not bot.ohaOrdinaryCourierRoute then return end
    require(GetScriptDirectory() .. '/FunLib/side_courier_retry').NoteRecall(
        bot.ohaOrdinaryCourierRoute, seconds, reason, accepted)
end

-- Never changes a delivery route or a time-critical LaneSupply dispatch.
-- The straight flight is a lower bound: even without turns, a long flight
-- will remain exposed after the first sprint ends.
function Supply.ShouldReserveOrdinaryCourierBurst(bot, courier)
    if not J.Customize or not J.Customize.TestReserveCourierBurst
        or courier:DistanceFromFountain() > 800
        or (type(IsFlyingCourier) == 'function' and not IsFlyingCourier(courier)) then return false end
    -- The caller already requires a castable burst when this API is absent.
    local speed = courier:GetCurrentMovementSpeed()
    if speed <= 0 then return false end
    local travel = GetUnitToUnitDistance(bot, courier) / speed
    return travel >= 16, travel
end

local function deliveryTime(bot, courier, aboard, tower, inflight)
    if not courier or courier:IsNull() or not courier:IsAlive() or J.GetHP(courier) < 0.9
        or (bot.ohaCourierUnsafeUntil or 0) > DotaTime() or bot.SShopUser then return nil, "courier-unavailable" end
    local state = GetCourierState(courier)
    if state == COURIER_STATE_DEAD or state == COURIER_STATE_MOVING
        or (not aboard and (state == COURIER_STATE_DELIVERING_ITEMS or bot.SecretShop or Item.GetEmptyNonBackpackInventoryAmount(courier) == 0)) then return nil, "courier-busy" end
    local destination = bot:GetLocation()
    local distance = GetUnitToUnitDistance(courier, bot)
    local start = courier:GetLocation()
    if not aboard then
        distance = courier:DistanceFromFountain() + bot:DistanceFromFountain()
        local fountain = J.GetTeamFountain()
        if courier:DistanceFromFountain() > 800 and not safeCargoLeg(bot, start, fountain) then return nil, "pickup-route" end
        start = fountain
    end
    if inflight ~= nil and aboard and state == COURIER_STATE_DELIVERING_ITEMS
        and J.Customize and J.Customize.TestCourierInflightSafety then
        if not currentInflightReview(bot,courier,state,inflight) or not inflight.allow then return nil, "delivery-route" end
    elseif not safeCargoLeg(bot, start, destination) then return nil, "delivery-route" end
    local enemies = J.GetEnemiesNearLoc(destination, 900)
    if #enemies > 0 and (not J.IsInRange(bot, tower, 1050) or #J.GetHeroesTargetingUnit(enemies, bot) > 0) then return nil, "recipient-exposed" end
    return 2 + 1.15 * distance / math.max(1, courier:GetCurrentMovementSpeed())
end

local function fountainTime(bot)
    local walk = 1.15 * bot:DistanceFromFountain() / math.max(1, bot:GetCurrentMovementSpeed())
    local scroll = bot:GetItemInSlot(15)
    local back = scroll and scroll:IsFullyCastable() and math.min(walk, 4) or walk
    -- Discount the replacement cost of spending the last ready scroll; walking is always an alternative.
    local scrollValue = 0
    if back < walk and scroll:GetCurrentCharges() == 1 and not Item.HasItem(bot, 'item_travel_boots')
        and not Item.HasItem(bot, 'item_travel_boots_2') then scrollValue = GetItemCost('item_tpscroll') * 0.5 end
    return walk + back + 8, 2 * walk + 8, scrollValue
end

local function needsHealth(bot)
    return J.GetHP(bot) < 0.68 and bot:OriginalGetMaxHealth() - bot:OriginalGetHealth() >= 160
        and not (bot:HasModifier('modifier_tango_heal') or bot:HasModifier('modifier_flask_healing')
        or bot:HasModifier('modifier_bottle_regeneration')
        or bot:HasModifier('modifier_juggernaut_healing_ward_heal') or bot:HasModifier('modifier_fountain_aura_buff')
        or bot:HasModifier('modifier_filler_heal') or bot:HasModifier('modifier_elixer_healing'))
end

local function laneIncome(bot, tower, reset, walking, scrollValue, waiting)
    local wave = bot:GetNearbyLaneCreeps(1500, true)
    local waveSource = 'enemy'
    if #wave == 0 then
        if GetUnitToLocationDistance(bot, GetLaneFrontLocation(bot:GetTeam(), bot:GetAssignedLane(), 0)) > 1500 then return 0, 0, 0, 'front-out-of-reach' end
        wave = bot:GetNearbyLaneCreeps(1500, false)
        waveSource = 'allied'
    end
    local bounty = 0
    local safeWave = J.GetTowerCoveredLaneCreeps(bot, tower, wave, bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE))
    for _, creep in ipairs(safeWave) do
        bounty = bounty + creep:GetBountyGoldMin()
    end
    local partner = J.GetLanePartner(bot)
    local share = 0.60
    if partner and J.IsInRange(bot, partner, 1200) and J.IsCore(partner) and not J.IsRetreating(partner) then
        -- A support saves part of the core's wave only when the core needs cover.
        share = (partner:WasRecentlyDamagedByAnyHero(5) or #partner:GetNearbyHeroes(1000, true, BOT_MODE_NONE) > 0) and 0.55 or 0.15
    elseif J.IsCore(bot) then
        -- Smooth the first waves with five last hits from two hypothetical four-creep waves.
        -- Once the lane has a history, a struggling core should not budget for most of a wave.
        local waves = math.max(0, (DotaTime() - 25) / 30)
        share = math.min(0.9, (bot:GetLastHits() + 5) / (waves * 4 + 8))
    end
    local waveGold = bounty * share
    local function lostIncome(seconds)
        return waveGold * math.min(1.5, math.max(0, seconds - waiting) / 30)
    end
    return math.min(lostIncome(reset) + scrollValue, lostIncome(walking)), #wave, #safeWave, waveSource
end

local function lanePartnerCanShare(bot, health)
    local ally = J.GetLanePartner(bot)
    if not ally or not ally:IsBot() or not J.IsInRange(bot, ally, 300) or J.IsRetreating(ally)
        or J.GetHP(ally) < 0.65 then return false end
    for slot = 0, 5 do
        local item = ally:GetItemInSlot(slot)
        if item and item:IsFullyCastable() then
            local name = item:GetName()
            if health and name == 'item_tango' and DotaTime() > J.Role.fLastGiveTangoTime + 40 then return true end
            if health and name == 'item_flask' and not bot:WasRecentlyDamagedByAnyHero(3)
                and #bot:GetNearbyHeroes(900, true, BOT_MODE_NONE) == 0 then return true end
            if not health and name == 'item_clarity' and not bot:WasRecentlyDamagedByAnyHero(4)
                and #bot:GetNearbyHeroes(800, true, BOT_MODE_NONE) == 0 then return true end
        end
    end
    return false
end


-- After a real reset, the hero is already at the shop. An exposed delivery
-- route should not leave the next trip to lane without regeneration as well.
local function sideRecoveryRestock(bot, now, distance)
    -- Update already owns the opening/alive/lane-phase gates. A pressured
    -- trip in that phase can reach the shop before 3:00 as well; its actual
    -- lane observation and fountain arrival, not the minute, qualify restock.
    if now >= 570 then
        bot.ohaLaneRestock = nil
        return
    end
    local reset = bot.ohaLaneRestock
    local observe = distance >= 2300 and now >= (bot.ohaLaneRestockCooldown or 0)
        and J.GetHP(bot) < 0.72 and bot:WasRecentlyDamagedByAnyHero(5)
    if not observe and not reset then return end
    local lane = bot:GetAssignedLane()
    if lane ~= LANE_TOP and lane ~= LANE_BOT then
        bot.ohaLaneRestock = nil
        return
    end
    local tower = GetTower(bot:GetTeam(), lane == LANE_TOP and TOWER_TOP_1 or TOWER_BOT_1)
    if not J.IsValidBuilding(tower) then
        bot.ohaLaneRestock = nil
        return
    end
    if distance >= 2300 then
        if observe and J.IsInRange(bot, tower, 2600) then
            bot.ohaLaneRestock = {lane=lane, expires=now + 65}
            trace(bot, 'supply-fountain-reset-observed', 3, lane, now + 65)
        end
        return
    end
    if not reset or reset.lane ~= lane or now >= reset.expires then
        bot.ohaLaneRestock = nil
        return
    end
    if distance > 750 or not bot:HasModifier('modifier_fountain_aura_buff')
        or bot:HasModifier('modifier_teleporting') or now < (bot.ohaLaneRestockCooldown or 0) then return end
    if findRegen(bot, bot, 0, 14, true, true) or findRegen(bot, bot.theCourier, 0, 5, true, true) then
        trace(bot, 'supply-fountain-blocked', 3, lane, 'already-supplied')
        bot.ohaLaneRestock = nil
        return
    end
    -- The temporary shared charge is not enough to skip restocking. If
    -- necessary, move just that charge out of the way to buy into main.
    local slot, backpack = fountainRestockSlot(bot)
    if slot == nil then
        trace(bot, 'supply-fountain-blocked', 3, lane, 'no-active-slot')
        return
    end
    local nextItem, remaining = Item.GetPendingPurchase(bot)
    local scroll = bot:GetItemInSlot(15)
    local name = 'item_tango'
    if now >= 240 and (not scroll or scroll:GetCurrentCharges() <= 0)
        and bot:GetGold() < GetItemCost(name) + GetItemCost('item_tpscroll') then
        trace(bot, 'supply-fountain-blocked', 3, lane, 'reserve-scroll')
        return
    end
    if GetItemStockCount(name) == 0 or not Item.CanBuyOptionalConsumable(bot, name, nextItem, remaining) then
        trace(bot, 'supply-fountain-blocked', 3, lane, 'stock-or-build-budget', name, bot:GetGold(), nextItem or '-', remaining)
        return
    end
    if backpack then bot:ActionImmediate_SwapItems(slot, backpack) end
    local receipt = bot:ActionImmediate_PurchaseItem(name)
    local purchased = receipt == PURCHASE_ITEM_SUCCESS
    if purchased then
        bot.ohaLaneRestock = nil
    elseif backpack and not bot:GetItemInSlot(slot)
        and bot:GetItemInSlot(backpack) and bot:GetItemInSlot(backpack):GetName() == 'item_tango_single' then
        bot:ActionImmediate_SwapItems(backpack, slot)
    end
    bot.ohaLaneRestockCooldown = now + (purchased and 75 or 4)
    trace(bot, 'supply-fountain-restock', 0, lane, name, receipt, slot, nextItem or '-', remaining)
    return purchased
end

-- Called once per purchase tick. A purchase receipt alone never makes a hero wait.
function Supply.Update(bot)
    local now, order = DotaTime(), bot.ohaLaneSupply
    local tracing = J.Customize and J.Customize.TraceEngineDispatch and now >= 40 and now < 620
    local function blocked(reason, ...)
        if tracing then trace(bot, 'supply-gate-' .. reason, 8, ...) end
    end
    if order then order.waitUntil = 0 end
    if now < 40 or not bot:IsAlive() or not J.IsInLaningPhase(bot) then
        bot.ohaLaneSupply, bot.ohaLaneRestock = nil, nil
        return
    end
    local distance = bot:DistanceFromFountain()
    local restocked = sideRecoveryRestock(bot, now, distance)
    if distance < 2300 then
        bot.ohaLaneSupply = nil
        return restocked
    end
    local hp = J.GetHP(bot)
    activateCarriedHealth(bot, hp)
    local health = needsHealth(bot)
    local held, slot = findRegen(bot, bot, 0, 8, true)
    local pendingRefill = order and order.proactive and now <= order.deadline
    -- Replenish the last or exhausted stack before a repeat trade forces a
    -- reset. Keep a paid refill in flight through ordinary HP fluctuation,
    -- but never relax the threat checks or turn it into a hold assignment.
    local proactive = hp <= 0.82 and (pendingRefill and hp >= 0.48
        or hp >= 0.60 and bot:WasRecentlyDamagedByAnyHero(8))
        and almostOutOfTangos(bot, held)
        and not bot:HasModifier('modifier_flask_healing') and not bot:HasModifier('modifier_bottle_regeneration')
    local lowMana = bot:GetMaxMana() > 0 and J.GetMP(bot) < 0.40 and not bot:HasModifier('modifier_clarity_potion')
    if proactive and not health and lowMana and J.GetLaningManaShortfall(bot, 5) then proactive = false end
    health = health or proactive
    local stableHealth = health and J.GetHP(bot) > 0.48 and not bot:WasRecentlyDamagedByAnyHero(10)
        and #bot:GetNearbyHeroes(1400, true, BOT_MODE_NONE) == 0 and not J.IsRetreating(bot)
    if stableHealth and lowMana and J.GetLaningManaShortfall(bot, 5) then health = false end
    if not health and not lowMana then
        if tracing then blocked("no-need", math.floor(hp * 100), held or "-", bot:HasModifier("modifier_tango_heal")) end
        bot.ohaLaneSupply, bot.ohaLaneShareSince = nil, nil
        return
    end
    local tower = J.GetSafeLaneSupplyTower(bot)
    if not tower then blocked("no-safe-tower", math.floor(hp * 100), held or "-", proactive == true); return end
    if not health then held, slot = findRegen(bot, bot, 0, 8, false) end
    -- Health cargo can occupy a free backpack slot until it is safe to
    -- activate it. Use the same utility slot selection as activation.
    local main = usableSlot(bot, health and bot:GetActiveMode() ~= BOT_MODE_WARD)
    if order and held == order.item then trace(bot, 'supply-held', 5, held, slot) end
    if held and not proactive then
        blocked("regen-held", held, slot)
        bot.ohaLaneShareSince = nil
        if not health and slot >= 6 and main ~= nil then bot:ActionImmediate_SwapItems(slot, main) end
        if order and not order.proactive and held == order.item and now <= order.deadline and slot <= 5
            and bot:GetItemInSlot(slot):IsFullyCastable() then
            order.waitUntil = math.min(order.deadline, now + 2.5)
        else
            bot.ohaLaneSupply = nil
        end
        return
    end
    if main == nil or Item.GetEmptyInventoryAmount(bot) == 0 then blocked("no-slot"); return end
    local courier = bot.theCourier
    local aboard = findRegen(bot, courier, 0, 5, health)
    local cargo = aboard or findRegen(bot, bot, 9, 14, health)
    local eta, reason = deliveryTime(bot, courier, aboard, tower)
    if not eta then blocked(reason, math.floor(hp * 100), held or "-", proactive == true); return end
    local reset, walking, scrollValue = fountainTime(bot)
    if eta + 4 >= reset then blocked("arrival-too-late", math.floor(eta), math.floor(reset)); return end
    local projectedHP = (bot:OriginalGetHealth() + bot:GetHealthRegen() * eta) / math.max(1, bot:OriginalGetMaxHealth())
    local projectedLimit = proactive and 0.80 or 0.72
    if (health and projectedHP >= projectedLimit) or (not health and not J.GetLaningManaShortfall(bot, eta)) then
        blocked("projected-needs-met", math.floor(projectedHP * 100), math.floor(eta)); return
    end

    if health and projectedHP < 0.5 and J.GetMP(bot) < 0.2 and J.GetLaningManaShortfall(bot, eta)
        and not findRegen(bot, bot, 0, 14, false) and not findRegen(bot, courier, 0, 5, false) then return end
    if cargo then
        if not order or order.item ~= cargo then trace(bot, 'supply-cargo', 1, cargo, aboard and 'courier' or 'stash') end
        bot.ohaLaneShareSince = nil
        if not order or order.item ~= cargo then
            order = {item=cargo, deadline=now + eta + 10, proactive=proactive}
            bot.ohaLaneSupply = order
        end
        order.proactive = proactive
        order.waitUntil = math.min(order.deadline, now + 2.5)
        return
    end
    bot.ohaLaneSupply = nil
    if now < (bot.ohaNextLaneSupplyBuy or 0) then blocked("purchase-cooldown"); return end
    if health and (1 - projectedHP) * bot:OriginalGetMaxHealth() < (proactive and 155 or 200) then
        blocked("not-enough-hp-missing", math.floor(projectedHP * 100)); return
    end
    if health and stableHealth then blocked("safe-natural-recovery"); return end
    if not health and (bot:WasRecentlyDamagedByAnyHero(4) or #bot:GetNearbyHeroes(800, true, BOT_MODE_NONE) > 0) then return end
    if lanePartnerCanShare(bot, health) then
        bot.ohaLaneShareSince = bot.ohaLaneShareSince or now
        if now - bot.ohaLaneShareSince < 5 then blocked("wait-for-share"); return end
    else
        bot.ohaLaneShareSince = nil
    end
    local waiting = eta * (J.GetHP(bot) < 0.45 and 0.65 or 0.35) + 4
    local income, nearbyCount, coveredCount, waveSource = laneIncome(bot, tower, reset, walking, scrollValue, waiting)
    local nextItem, remaining = Item.GetPendingPurchase(bot)
    if nextItem and ((health and healthItems or manaItems)[nextItem] or both[nextItem])
        and GetItemStockCount(nextItem) ~= 0 and bot:GetGold() + 60 >= GetItemCost(nextItem) then return end
    if tracing then
        trace(bot, "supply-value", 8, math.floor(income), bot:GetGold(), nextItem or "-", math.floor(eta), math.floor(reset),
            nearbyCount, coveredCount, waveSource, remaining, health, proactive == true)
    end
    local candidates
    if health then
        local quiet = not bot:WasRecentlyDamagedByAnyHero(3) and #bot:GetNearbyHeroes(900, true, BOT_MODE_NONE) == 0
        candidates = not proactive and projectedHP < 0.53 and quiet and {'item_flask', 'item_tango'} or {'item_tango'}
    else
        candidates = {'item_clarity'}
    end
    for _, name in ipairs(candidates) do
        if (name ~= 'item_tango' or #bot:GetNearbyTrees(800) > 0) and income >= GetItemCost(name)
            and GetItemStockCount(name) ~= 0 and Item.CanBuyOptionalConsumable(bot, name, nextItem, remaining) then
            bot.ohaNextLaneSupplyBuy = now + 4
            local receipt = bot:ActionImmediate_PurchaseItem(name)
            trace(bot, 'supply-buy', 0, name, receipt, proactive, math.floor(eta))
            if receipt == PURCHASE_ITEM_SUCCESS then
                bot.ohaLaneSupply = {item=name, deadline=now + eta + 10, waitUntil=0, proactive=proactive}
                bot.ohaNextLaneSupplyBuy = now + (proactive and 75 or 45)
                return true
            end
            return
        end
    end
    blocked("no-valid-purchase", math.floor(income), nextItem or "-")
end

-- The hero has its own courier. Confirm the cargo at each transition and never
-- redirect an existing delivery for an item still sitting in the stash.
function Supply.CourierAction(bot, courier, state, inflight)
    local order, now = bot.ohaLaneSupply, DotaTime()
    if not order or now > order.deadline or not bot:IsAlive() or bot.SShopUser then return nil end
    local aboard = courier:FindItemSlot(order.item) >= 0
    if not aboard then
        if bot.SecretShop or state == COURIER_STATE_DELIVERING_ITEMS then return nil end
        local inStash = false
        for slot = 9, 14 do
            local item = bot:GetItemInSlot(slot)
            if item and not item:IsNull() and item:GetName() == order.item then inStash = true; break end
        end
        if not inStash then return nil end
    end
    if state == COURIER_STATE_MOVING or state == COURIER_STATE_DEAD then return nil end
    -- Planning calls without a review retain the full-route estimate. Only the
    -- actual aboard-delivering consumer requires this frame's shared observation.
    if inflight == nil and aboard and state == COURIER_STATE_DELIVERING_ITEMS
        and J.Customize and J.Customize.TestCourierInflightSafety then inflight = false end
    local tower = J.GetSafeLaneSupplyTower(bot)
    if not tower or Item.GetEmptyInventoryAmount(bot) == 0 or not deliveryTime(bot, courier, aboard, tower, inflight) then
        order.waitUntil = 0
        if aboard and state == COURIER_STATE_DELIVERING_ITEMS then return COURIER_ACTION_RETURN_STASH_ITEMS, true end
        return nil, true
    end
    if order.waitUntil <= now then return nil end
    if aboard then
        if state == COURIER_STATE_DELIVERING_ITEMS then return nil, true end
        return COURIER_ACTION_TRANSFER_ITEMS, true
    end
    if state == COURIER_STATE_AT_BASE or (state == COURIER_STATE_IDLE and courier:DistanceFromFountain() < 800) then
        return COURIER_ACTION_TAKE_STASH_ITEMS, true
    end
    if state == COURIER_STATE_IDLE then return COURIER_ACTION_RETURN_STASH_ITEMS, true end
    return nil, true
end

return Supply
