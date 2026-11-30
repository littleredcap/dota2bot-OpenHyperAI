-- Stage 1: deterministic coordinator. Pure data in and out; never invokes the engine.
local Task = {}
local rank = {['mid-clear']=1, ['mid-cover']=2, ['watcher-exit']=3, ['side-wave']=4}
local sources = {'mid', 'wave', 'watcher'}

function Task.Solve(now, roster)
    local plan = {jobs={}, missing={}, reserved={}, rejected={}}
    local candidates = {}
    for _, hero in ipairs(roster) do
        for _, source in ipairs(sources) do
            local sample = hero.samples and hero.samples[source]
            if not sample or sample.at > now or now - sample.at > 1.5 or sample.detail == 'adapter-error' then
                plan.missing[#plan.missing+1] = tostring(hero.id)..':'..source
            elseif not hero.locked and sample.job then
                local job = sample.job
                assert(rank[job.kind] and type(job.key) == 'string' and type(job.eta) == 'number')
                candidates[#candidates+1] = {id=hero.id, kind=job.kind, key=job.key, eta=job.eta}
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
    local occupied = {}
    for _, job in ipairs(candidates) do
        local key = job.kind..':'..job.key
        local why = plan.jobs[job.id] and 'other-task' or occupied[key] and 'already-assigned'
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
    table.sort(fields)
    return table.concat(fields, ',')
end

return Task
