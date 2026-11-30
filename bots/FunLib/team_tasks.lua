-- Stage 1: deterministic coordinator. Pure data in and out; never invokes the engine.
local Task = {}
local rank = {['mid-clear']=1, ['mid-cover']=2, ['watcher-exit']=3, ['side-wave']=4}
local sources = {'mid', 'wave', 'watcher'}

-- A running clear has already been dispatched by the old mode. It is not a
-- new proposal, and a returning or expired farmer no longer owns the lane.
function Task.SideWaveOccupancy(now, task, active)
    if not task then return nil end
    if task.returning then return nil, 'side-wave-returning' end
    if not active or now >= task.clearUntil or now >= task.expires then
        return nil, 'side-wave-inactive'
    end
    return {kind='side-wave-held', key=tostring(task.lane)}, 'side-wave-held'
end

function Task.Solve(now, roster)
    local plan = {jobs={}, missing={}, reserved={}, rejected={}, holders={}}
    local candidates, claims = {}, {}
    for _, hero in ipairs(roster) do
        for _, source in ipairs(sources) do
            local sample = hero.samples and hero.samples[source]
            if not sample or sample.at > now or now - sample.at > 1.5 or sample.detail == 'adapter-error' then
                plan.missing[#plan.missing+1] = tostring(hero.id)..':'..source
            elseif sample.job then
                local job = sample.job
                if source == 'wave' and job.kind == 'side-wave-held' then
                    assert(type(job.key) == 'string')
                    if hero.locked ~= 'teleport' and hero.locked ~= 'retreat' then
                        claims[#claims+1] = {id=hero.id, key=job.key}
                    end
                elseif not hero.locked then
                    assert(rank[job.kind] and type(job.key) == 'string' and type(job.eta) == 'number')
                    candidates[#candidates+1] = {id=hero.id, kind=job.kind, key=job.key, eta=job.eta}
                end
            end
        end
        if hero.locked then plan.reserved[hero.id] = hero.locked end
    end
    table.sort(plan.missing)
    if #roster == 0 or #plan.missing > 0 then return plan end
    table.sort(candidates, function(a,b)
        if rank[a.kind] ~= rank[b.kind] then return rank[a.kind] < rank[b.kind] end
        if a.eta ~= b.eta then return a.eta < b.eta end
        if a.id ~= b.id then return a.id < b.id end
        return a.key < b.key
    end)
    -- Record exactly what arbitration uses, not observer time or unchanged
    -- callback timestamps. This lets the next capture compare equal inputs.
    local inputs = {}
    for _, hero in ipairs(roster) do
        inputs[#inputs+1] = 'r~'..hero.id..'~'..(hero.locked or '-')
    end
    for _, job in ipairs(candidates) do
        inputs[#inputs+1] = 'j~'..job.id..'~'..job.kind..'~'..job.key..'~'..string.format('%.17g', job.eta)
    end
    for _, claim in ipairs(claims) do
        inputs[#inputs+1] = 'h~'..claim.id..'~'..claim.key
    end
    table.sort(inputs)
    plan.inputSignature = table.concat(inputs, ';')

    local occupied = {}
    table.sort(claims, function(a,b) return a.id < b.id end)
    for _, claim in ipairs(claims) do
        local key = 'side-wave:'..claim.key
        if occupied[key] then
            plan.rejected[#plan.rejected+1] = tostring(claim.id)..':side-wave-held:duplicate-holder'
        end
        -- Keep both receipts if the old engine is already double-staffing.
        -- Neither incumbent can be reassigned, and no newcomer is proposed.
        plan.holders[claim.id], occupied[key] = claim.key, true
    end
    for _, job in ipairs(candidates) do
        local key = job.kind..':'..job.key
        local why = plan.holders[job.id] and 'held-side-wave'
            or plan.jobs[job.id] and 'other-task' or occupied[key] and 'already-assigned'
            or job.kind == 'mid-cover' and not occupied['mid-clear:'..job.key] and 'no-clearer'
        if why then
            plan.rejected[#plan.rejected+1] = tostring(job.id)..':'..job.kind..':'..why
        else
            plan.jobs[job.id], occupied[key] = job, true
        end
    end
    return plan
end

function Task.Signature(plan)
    local fields = {}
    for id, job in pairs(plan.jobs) do fields[#fields+1] = tostring(id)..':'..job.kind..':'..job.key end
    for id, reason in pairs(plan.reserved) do fields[#fields+1] = tostring(id)..':locked:'..reason end
    for id, key in pairs(plan.holders) do fields[#fields+1] = tostring(id)..':side-wave-held:'..key end
    table.sort(fields)
    return table.concat(fields, ',')
end

return Task
