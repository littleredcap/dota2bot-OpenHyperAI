-- Frozen diagnostic only; all controllable heroes, actual classifier inputs.
local function XYNoteCourier(courier,state,phase,danger)
    if bot.xingyiLaneSafetyTrace~=true then return end
    local t=DotaTime()
    local hero=bot:GetUnitName()
    if t<0 or t>615 then return end
    if courier==nil or courier:IsNull() or courier:GetPlayerID()~=bot:GetPlayerID() then return end
    local reason=tostring(bot.xyCourierReason or "unobserved")
    local inputs,critical={},false
    for _,row in ipairs(bot.xyCourierInputs or {}) do
        inputs[#inputs+1]=string.format("%s:%s@%.1f/c%s/t%s/r%s/n%s",row.pool,tostring(row.player),row.distance,tostring(row.cover),tostring(row.target),tostring(row.range),tostring(row.name))
        critical=critical or row.distance<=700
    end
    local signature=tostring(state)..":"..tostring(danger)..":"..reason..":"..tostring(critical)
    if phase=="snapshot" and bot.xyCourierSignature==signature and t<(bot.xyCourierNextTrace or -90) then return end
    bot.xyCourierSignature=signature
    bot.xyCourierNextTrace=t+(critical and 0.25 or 2)
    local cargo,stash={},{}
    for slot=0,8 do local item=courier:GetItemInSlot(slot);if item~=nil and not item:IsNull() then cargo[#cargo+1]=item:GetName() end end
    for slot=9,14 do local item=bot:GetItemInSlot(slot);if item~=nil and not item:IsNull() then stash[#stash+1]=item:GetName() end end
    local loc=courier:GetLocation()
    local stateName=state==COURIER_STATE_IDLE and "IDLE" or state==COURIER_STATE_AT_BASE and "AT_BASE"
        or state==COURIER_STATE_RETURNING_TO_BASE and "RETURNING" or tostring(state)
    print(string.format("[XY courier-state] t=%.3f hero=%s phase=%s state=%s danger=%s reason=%s pos=%d,%d hp=%d/%d stash=%s cargo=%s component=%s inputs=%s",
        t,hero,phase,stateName,tostring(danger),reason,loc.x,loc.y,courier:GetHealth(),courier:GetMaxHealth(),
        #stash>0 and table.concat(stash,",") or "none",#cargo>0 and table.concat(cargo,",") or "none",tostring(bot.currentComponentToBuy),#inputs>0 and table.concat(inputs,";") or "none"))
end
