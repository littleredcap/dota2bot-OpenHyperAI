-- Opt-in evidence for the legacy dispatcher; never issues an action.
local Trace={}
local function enabled(config, now)
    return config and config.TraceEngineDispatch and config.TraceTeamTaskShadow
        and now >= 600 and now <= 1500
end

function Trace.Submitted(config, bot, now, source, tower, anchor, loc, emit)
    if not enabled(config,now) or not tower or not loc then return end
    local key=tower:GetUnitName()
    if not key:match('_tower[12]_%a+$') then return end
    local candidateAnchor=anchor and anchor:GetUnitName() or '-'
    local id=('%d:%.3f'):format(bot:GetPlayerID(),now)
    local origin=bot:GetLocation()
    bot.ohaOuterTPReceipt={id=id, at=now, anchor=anchor and candidateAnchor or nil, x=loc.x, y=loc.y, ox=origin.x, oy=origin.y}
    emit('submitted',id,source,key,candidateAnchor,math.floor(loc.x),math.floor(loc.y))
end

function Trace.Observe(config, bot, now, emit)
    local order=bot.ohaOuterTPReceipt
    if not order or not enabled(config,now) then return end
    -- Do not mistake the order API call for a confirmed channel or arrival.
    if bot:HasModifier('modifier_teleporting') then
        if not order.channel then
            order.channel=now
            emit('channel',order.id)
        end
        return
    end
    if order.channel then
        local pos=bot:GetLocation()
        local function squared(x,y) return x*x+y*y end
        local moved=squared(pos.x-order.ox,pos.y-order.oy) >= 900^2
        local near=squared(pos.x-order.x,pos.y-order.y) <= 725^2
        if moved and near and order.anchor then
            bot.ohaOuterTPLanded={anchor=order.anchor,at=now}
        end
        emit(moved and near and 'landed-near-request' or 'ended-without-confirmed-landing',
            order.id, math.floor(pos.x), math.floor(pos.y), ('%.2f'):format(now-order.channel))
        bot.ohaOuterTPReceipt=nil
    elseif now-order.at>1.0 then
        emit('no-channel-sampled',order.id)
        bot.ohaOuterTPReceipt=nil
    end
end

return Trace
