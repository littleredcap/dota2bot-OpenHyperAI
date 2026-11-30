-- Outer-tower defense arbitration. Pure inputs; does not issue or replace
-- engine orders. The adapter must normalize landing points by TP anchor (not
-- by map coordinates) and supply only currently observable opportunities.
local Defense = {}

local function finite(v)
    return type(v) == 'number' and v == v and math.abs(v) < math.huge
end

function Defense.Solve(now, frame)
    local result = {state='incomplete', jobs={}, rejected={}, unfilled={}}
    if not finite(now) or not frame or frame.complete ~= true
        or not finite(frame.at) or frame.at > now or now-frame.at > 1.5
    then return result end

    local demands, ordered, seats, claims = {}, {}, {}, {}
    local used, anchors, ids = {}, {}, {}
    for _, d in ipairs(frame.demands or {}) do
        assert(type(d.key)=='string' and finite(d.priority) and finite(d.deadline) and not demands[d.key])
        demands[d.key], seats[d.key] = d, {}
        ordered[#ordered+1] = d
    end
    table.sort(ordered, function(a,b)
        if a.priority ~= b.priority then return a.priority > b.priority end
        if a.deadline ~= b.deadline then return a.deadline < b.deadline end
        return a.key < b.key
    end)
    for _, booking in ipairs(frame.bookings or {}) do
        assert(finite(booking.id) and finite(booking.untilTime) and type(booking.anchor)=='string')
        if booking.untilTime > now then
            if not booking.recent then used[booking.id] = true end
            anchors[booking.anchor] = (anchors[booking.anchor] or 0) + 1
        end
    end
    for _, c in ipairs(frame.incumbents or {}) do
        assert(finite(c.id) and finite(c.untilTime) and (c.role=='clear' or c.role=='cover'))
        if c.untilTime > now and demands[c.key] and c.valid == true then
            -- An adapter disagreement must not be turned into spare capacity.
            if claims[c.id] or seats[c.key][c.role] then return result end
            claims[c.id], used[c.id], seats[c.key][c.role] = true, true, c
        end
    end

    local options = {}
    for _, c in ipairs(frame.candidates or {}) do
        assert(type(c.option)=='string' and not ids[c.option] and finite(c.id)
            and (c.role=='clear' or c.role=='cover'))
        ids[c.option] = true
        options[#options+1] = c
    end
    table.sort(options,function(a,b) return a.option < b.option end)
    local function evaluate(c,d)
        if frame.locked and frame.locked[c.id] then return nil,'protected-action' end
        if used[c.id] then return nil,'committed' end
        if c.safe ~= true then return nil,'unsafe-or-unverified' end
        if not finite(c.readyIn) or c.readyIn < 0 then return nil,'unknown-ready-time' end
        local eta = c.readyIn -- includes base TP time, travel and time until effect
        if c.anchor then
            if type(c.anchor)~='string' then return nil,'unknown-anchor' end
            local overlap = anchors[c.anchor] or 0
            -- One overlapping channel cost two seconds in R101/R102.
            -- Do not extrapolate a third channel from those observations.
            if overlap > 1 then return nil,'anchor-saturated' end
            eta = eta + overlap*2
        end
        if now + eta > d.deadline then return nil,'misses-deadline' end
        return eta
    end
    -- Compare complete clear assignments first. Choosing the closest hero
    -- greedily can leave a second tower empty even when another hero could
    -- have covered the first. Prefer filling more higher-priority seats before
    -- using ETA and stable tie breakers. Only up to three outer-tower demands
    -- enter this coordinator. Cover is considered after the clear choices.
    assert(#ordered <= 3)
    local best, current = nil, {}
    local function better()
        if not best then return true end
        for i=1,#ordered do
            if (current[i]~=nil) ~= (best[i]~=nil) then return current[i]~=nil end
        end
        for i=1,#ordered do
            local a,b=current[i],best[i]
            if a then
                if a.eta~=b.eta then return a.eta<b.eta end
                if a.c.id~=b.c.id then return a.c.id<b.c.id end
                if a.c.option~=b.c.option then return a.c.option<b.c.option end
            end
        end
        return false
    end
    local function book(c,delta)
        if c.anchor then anchors[c.anchor] = (anchors[c.anchor] or 0) + delta end
    end
    local function visit(i)
        local d=ordered[i]
        if not d then
            if better() then
                best={}
                for j=1,#ordered do best[j]=current[j] end
            end
            return
        end
        if not seats[d.key].clear then
            for _, c in ipairs(options) do
                if c.key==d.key and c.role=='clear' then
                    local eta=evaluate(c,d)
                    if eta then
                        current[i],used[c.id]={c=c,eta=eta},true
                        book(c,1)
                        visit(i+1)
                        book(c,-1)
                        current[i],used[c.id]=nil,nil
                    end
                end
            end
        end
        visit(i+1)
    end
    local function install(c,eta)
        local job={id=c.id, key=c.key, role=c.role, anchor=c.anchor, readyAt=now+eta, option=c.option}
        used[c.id],seats[c.key][c.role]=true,job
        book(c,1)
        result.jobs[#result.jobs+1]=job
    end
    visit(1)
    for i,d in ipairs(ordered) do
        local winner=best[i]
        if winner then
            install(winner.c,winner.eta)
        elseif not seats[d.key].clear then
            result.unfilled[#result.unfilled+1]=d.key..':clear'
            for _,c in ipairs(options) do
                if c.key==d.key and c.role=='clear' then
                    local _,failure=evaluate(c,d)
                    result.rejected[c.option]=failure or 'needed-for-other-clear'
                end
            end
        end
    end
    for _,d in ipairs(ordered) do
        if d.coverUseful==true and seats[d.key].clear and not seats[d.key].cover then
            local winner,time
            for _,c in ipairs(options) do
                if c.key==d.key and c.role=='cover' then
                    local eta,failure=evaluate(c,d)
                    if failure then result.rejected[c.option]=failure
                    elseif not winner or eta<time or (eta==time and c.id<winner.id) then
                        winner,time=c,eta
                    end
                end
            end
            if winner then install(winner,time)
            else result.unfilled[#result.unfilled+1]=d.key..':cover' end
        end
    end
    for _,c in ipairs(options) do
        local selected=seats[c.key] and seats[c.key][c.role]
        if selected and selected.option~=c.option and not result.rejected[c.option] then
            result.rejected[c.option]='seat-held'
        end
    end
    result.state='ready'
    return result
end

return Defense
