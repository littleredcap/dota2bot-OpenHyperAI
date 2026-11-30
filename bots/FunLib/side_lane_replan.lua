-- Side-lane resupply of position after repeated route vetoes. This cannot
-- authorize a dangerous approach or reserve a teammate's last hit.
local Replan={}
function Replan.MayTry(state,now)
    if not state or now<state.last or now-state.last>1 then
        state={since=now,last=now,attempt=-math.huge}
    end
    state.last=now
    if now-state.since<4 or now-state.attempt<3 then return state,false end
    state.attempt=now
    return state,true
end

function Replan.Choose(rows,hp,gap)
    local best,score
    for _,c in ipairs(rows) do
        if c.visible and c.passable and c.outsideTower and not c.control
            and c.damage<=hp*0.08 and gap-c.remaining>=100
            and c.travel>=100 and c.travel<=470
        then
            local s=c.remaining+c.travel*0.2+c.damage*2
            if not score or s<score then best,score=c,s end
        end
    end
    return best
end
return Replan
