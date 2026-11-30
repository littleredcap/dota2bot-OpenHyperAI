-- Reversible production trial: veto a legacy scroll only if a safe, already
-- present wave-clear owner makes the same-tower scroll strictly redundant.
local Gate={}
local Solver=require(GetScriptDirectory()..'/FunLib/outer_defense_plan')

function Gate.ShouldHold(x)
    if not x.enabled or not x.known or x.emergency or x.needsCover
        or x.requester==x.owner or not x.onStation or not x.safeOwner
        or not x.key:match('_tower[12]_%a+$') or x.anchor~=x.key
        or x.now<x.at or x.now-x.at>0.35 or x.impact<0 or x.impact>2
        or x.deadline<x.impact then return false end
    local plan=Solver.Solve(x.now,{
        at=x.at,complete=true,demands={{key=x.key,priority=1,deadline=x.now+x.deadline}},
        candidates={{id=x.owner,key=x.key,role='clear',option='present',
            safe=true,readyIn=x.impact}},
    })
    return plan.state=='ready' and plan.jobs[1]~=nil and plan.jobs[1].id==x.owner
end

return Gate
