-- Frozen read-only observer. It neither chooses nor submits an action.
-- Only our submitted ability's channel/cast values and controlled actors are read.
if bot.xingyiActionReceiptTrace==true then
    local history,ends,sequence={},-1000,0
    local function emit(row,capture)
        sequence=sequence+1
        print(string.format("[XY action-call] t=%.6f seq=%d capture=%s phase=%s site=%s method=%s actor=%s argc=%d argtypes=%s argvalues=%s action=%s using=%s casting=%s channel=%s queued=%s",
            row.at,sequence,capture,row.phase,row.site,row.method,row.actor,row.argc,row.argtypes,row.argvalues,
            tostring(row.action),tostring(row.using),tostring(row.casting),tostring(row.channel),tostring(row.queued)))
    end
    _G.__XYFrozenActionReceipt_20261220=function(phase,actor,site,method,...)
        local at=DotaTime()
        if at<0 or at>615 then return end
        local kinds,values={},{}
        for index=1,select("#",...) do
            local value=select(index,...)
            local kind=type(value)
            kinds[#kinds+1]=kind
            values[#values+1]=kind=="string" and "<string>" or tostring(value):gsub("%s","")
        end
        local row={at=at,phase=phase,site=site,method=method,actor=tostring(actor):gsub("%s",""),argc=select("#",...),argtypes=#kinds>0 and table.concat(kinds,",") or "none",argvalues=#values>0 and table.concat(values,",") or "none"}
        local starts=false
        if phase=="before" and method:find("UseAbility",1,true) then
            local ability=select(1,...)
            local observedDuration
            if ability~=nil and (type(ability)=="table"or type(ability)=="userdata")
                and type(ability.GetChannelTime)=="function" then
                local duration=ability:GetChannelTime()
                observedDuration=duration
                local resolution="native"
                if not (type(duration)=="number"and duration==duration and duration>0 and duration<math.huge)
                    and J and type(J.GetOwnChannelDuration)=="function" then
                    duration,resolution=J.GetOwnChannelDuration(ability)
                end
                if type(duration)=="number"and duration==duration and duration>0 and duration<math.huge then
                    local point=ability:GetCastPoint()
                    if type(point)~="number"or point~=point or point<0 then point=0 end
                    ends=at+math.min(12,duration+point+1)
                    starts=true
                    local name=type(ability.GetName)=="function" and ability:GetName() or "unavailable"
                    print(string.format("[XY action-window] t=%.6f event=original-channel-call site=%s actor=%s ability=%s nativeChannelTime=%s resolution=%s duration=%.3f point=%.3f until=%.6f",at,site,row.actor,name,tostring(observedDuration),tostring(resolution),duration,point,ends))
                end
            end
            if not starts then
                local name=ability~=nil and (type(ability)=="table"or type(ability)=="userdata")
                    and type(ability.GetName)=="function" and ability:GetName() or "unavailable"
                print(string.format("[XY action-window-filter] t=%.6f site=%s actor=%s ability=%s channelTime=%s reason=no-positive-channel-time",at,site,row.actor,name,tostring(observedDuration)))
            end
        end
        if starts then
            for _,old in ipairs(history) do if old.at>=at-0.5 then emit(old,"receipt-only") end end
            history={}
        end
        if at<=ends then
            row.actor=actor:GetUnitName().."@"..row.actor
            row.action=actor:GetCurrentActionType()
            row.using=actor:IsUsingAbility()
            row.casting=actor:IsCastingAbility()
            row.channel=actor:IsChanneling()
            row.queued=actor:NumQueuedActions()
            emit(row,"live")
        else
            local kept={}
            for _,old in ipairs(history) do if old.at>=at-0.5 then kept[#kept+1]=old end end
            kept[#kept+1]=row;history=kept
        end
    end
end
