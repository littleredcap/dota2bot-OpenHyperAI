-- Counterfactual comparison only: use the pre-selection coverage rows, not
-- the legacy primary or backup. Do not send its output to a mode or item order.
local O={}
local Solver=require(GetScriptDirectory()..'/FunLib/outer_defense_plan')
local Probe=require(GetScriptDirectory()..'/FunLib/engine_probe')

function O.Enabled(c,now)
    return c and c.TraceEngineDispatch and c.TraceTeamTaskShadow and now>=600 and now<=1500
end

local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end
function O.MakeFrame(now, lanes, locked, bookings)
    local frame={at=now,complete=true,locked=locked,bookings=bookings,demands={},candidates={}}
    for _,lane in ipairs(lanes) do
        local key=lane.key
        if key:match('_tower[12]_%a+$') then
            frame.demands[#frame.demands+1]={key=key,priority=lane.priority,
                deadline=now+lane.deadline,coverUseful=lane.needsBackup}
            for _,r in ipairs(lane.rows or {}) do
                -- Legacy arrival estimates have 4 seconds in their base TP
                -- budget. Remove only that padding; model a second channel
                -- separately in the pure arbiter.
                local padding=r.teleport and 1 or 0
                local known=not r.teleport or r.anchor~=nil
                local function add(role,eta)
                    if finite(eta) then
                        frame.candidates[#frame.candidates+1]={id=r.id,key=key,role=role,
                            option=key..':'..r.id..':'..role,safe=known,anchor=r.anchor,
                            readyIn=math.max(0,eta-padding)}
                    end
                end
                if r.canClear then add('clear',r.arrival) end
                if lane.needsBackup then add('cover',r.coverArrival) end
            end
        end
    end
    return frame
end

function O.RecentLanding(id, receipt, now)
    -- An extra two seconds was measured 0.90 s after a previous arrival.
    -- Retain that evidence for one sample interval, not a claimed game cooldown.
    if receipt and type(receipt.anchor)=='string' and finite(receipt.at)
        and now >= receipt.at and now < receipt.at+2 then
        return {id=id,anchor=receipt.anchor,untilTime=receipt.at+2,recent=true}
    end
end

function O.Record(config, bot, now, base)
    if not base then
        Probe.Emit(config,bot,'outer-plan',2,'no-demand')
        return
    end
    local lanes, legacy, locked, bookings = {}, {}, {}, {}
    for _,p in ipairs(base.lanes or {base}) do
        if p.shadowRows then
            local key=p.building:GetUnitName()
            lanes[#lanes+1]={key=key,priority=p.shadowPriority,deadline=p.deadline,
                needsBackup=p.needsBackup,rows=p.shadowRows}
            legacy[#legacy+1]=key..':'..(p.primary and p.primary.id or '-')..':'..(p.backup and p.backup.id or '-')
        end
    end
    if #lanes==0 then return end
    local players=GetTeamPlayers(bot:GetTeam())
    if not players or #players==0 then return end
    for slot=1,#players do
        local h=GetTeamMember(slot)
        if not h or h:IsNull() then
            Probe.Emit(config,bot,'outer-plan',2,'missing-ally',slot)
            return
        end
        if h:IsBot() and not h:IsIllusion() and not h:HasModifier('modifier_teleporting') then
            local recent=O.RecentLanding(h:GetPlayerID(),h.ohaOuterTPLanded,now)
            if recent then bookings[#bookings+1]=recent end
        end
        if h:IsAlive() and h:IsBot() and not h:IsIllusion() then
            local id=h:GetPlayerID()
            if h:HasModifier('modifier_teleporting') then
                locked[id]='tp'
                local receipt=h.ohaOuterTPReceipt
                if receipt and receipt.anchor and now>=receipt.at and now-receipt.at<=9 then
                    bookings[#bookings+1]={id=id,anchor=receipt.anchor,untilTime=now+0.01}
                else
                    Probe.Emit(config,bot,'outer-plan',2,'unresolved-active-anchor',id)
                    return
                end
            elseif h:IsChanneling() or h:IsCastingAbility() or h:GetActiveMode()==BOT_MODE_RETREAT then
                locked[id]='action'
            end
        end
    end
    local frame=O.MakeFrame(now,lanes,locked,bookings)
    local plan=Solver.Solve(now,frame)
    local jobs={}
    for _,j in ipairs(plan.jobs) do
        jobs[#jobs+1]=j.option..'@'..(j.anchor or 'walk')..'+'..('%.2f'):format(j.readyAt-now)
    end
    local inputs={}
    for _,d in ipairs(frame.demands) do
        inputs[#inputs+1]=('d:%s:%.17g:%.17g:%s'):format(d.key,d.priority,d.deadline-now,tostring(d.coverUseful))
    end
    for _,c in ipairs(frame.candidates) do
        inputs[#inputs+1]=('%s:%s:%.17g:%s'):format(c.option,c.anchor or '-',c.readyIn,tostring(c.safe))
    end
    for id,why in pairs(locked) do inputs[#inputs+1]='lock:'..id..':'..why end
    for _,b in ipairs(bookings) do inputs[#inputs+1]=(b.recent and 'recent:' or 'book:')..b.id..':'..b.anchor end
    table.sort(inputs)
    Probe.Emit(config,bot,'outer-plan',2,plan.state,'old='..table.concat(legacy,','),
        'new='..table.concat(jobs,','),'inputs='..table.concat(inputs,',')..'!')
end

return O
