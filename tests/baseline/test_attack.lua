local scene=dofile('tests/baseline/fixture.lua')
local n=0
local function check(v,why)n=n+1;assert(v,why)end
local function setup()
    local s=scene();local creep=s.unit{hp=40,team=3}
    -- This test isolates arbitration/execution; the actual candidate picker
    -- and its numerical inputs are exercised in the prediction/claim tests.
    s.x.CarryFindTarget=function()return creep,1 end
    return s,creep
end
do
    local s,c=setup()
    check(s.roam.GetDesire()==1,'resource bid is not reduced by an OHA soft cap')
    check(s.bot:GetTarget()==c,'the selected resource target is retained for Think')
    s.roam.Think()
    check(#s.actions==2 and s.actions[2][1]=='attack'and s.actions[2][2]==c and s.actions[2][3]==true,'one selected Think submits the original once-only attack')
    s.roam.OnEnd()
    check(s.actions[#s.actions][1]=='target'and s.bot:GetTarget()==nil,'OnEnd clears selection without clearing a started engine action')
    for _,a in ipairs(s.actions)do check(a[1]~='clear','no task cancellation clears the actual swing')end
end
for _,state in ipairs({'using','casting','channel','stunned'})do
    local s,c=setup();s.roam.GetDesire();local before=#s.actions;s.bot.v[state]=true
    s.roam.Think();check(#s.actions==before,'actual action prohibition protects '..state)
end
do
    local s,c=setup();s.roam.GetDesire();c.v.dead=true;local before=#s.actions
    s.roam.Think()
    local issued=false
    for i=before+1,#s.actions do
        if s.actions[i][1]=='attack' or s.actions[i][1]=='clear' then issued=true end
    end
    check(not issued and s.bot:GetTarget()==nil,'a dead selection is released without attack or engine cancellation')
end
print('PASS reference lane attack lifecycle '..n..' checks')
