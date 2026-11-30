local env=setmetatable({GetScriptDirectory=function() return 'bots' end,
    require=function(p) if p=='bots/FunLib/outer_defense_plan' then return dofile(p..'.lua') end
        return {Emit=function() end} end},{__index=_G})
local o=setfenv(assert(loadfile('bots/FunLib/outer_defense_shadow.lua')),env)()
local a='npc_dota_goodguys_tower1_mid'
local b='npc_dota_goodguys_tower2_bot'
local x=o.MakeFrame(1290,{
    {key=a,priority=17,deadline=7,needsBackup=true,rows={
        {id=1,canClear=true,arrival=5,coverArrival=4,teleport={},anchor=b},
        {id=2,canClear=true,arrival=1,coverArrival=1},
        {id=3,canClear=true,arrival=5,coverArrival=4,teleport={}},
    }},
    {key='npc_dota_goodguys_tower3_top',priority=50,deadline=3,rows={}}
},{},{})
assert(#x.demands==1 and #x.candidates==6 and x.demands[1].deadline==1297)
assert(x.candidates[1].readyIn==4 and x.candidates[1].anchor==b)
assert(x.candidates[3].readyIn==1 and x.candidates[3].safe)
assert(not x.candidates[5].safe)
-- R103: first hero landed at 23:10.07, second started at 23:10.97.
local now=1390.97
local recent=o.RecentLanding(0,{anchor=b,at=1390.07},now)
assert(recent and not o.RecentLanding(0,{anchor=b,at=1390.07},1392.08))
assert(not o.RecentLanding(0,{anchor=b,at=1391},now))
local solver=dofile('bots/FunLib/outer_defense_plan.lua')
local d={{key=b,priority=10,deadline=4,rows={
    {id=1,canClear=true,arrival=4,teleport={},anchor=b},
    {id=0,canClear=true,arrival=3.5}
}}}
local with=solver.Solve(now,o.MakeFrame(now,d,{}, {recent}))
assert(#with.jobs==1 and with.jobs[1].id==0, 'landed hero is free to walk, congestion makes TP miss')
local without=solver.Solve(now,o.MakeFrame(now,d,{}, {}))
assert(without.jobs[1].id==1, 'without measured congestion the slow approach would be selected')
d[1].deadline=6
local good=solver.Solve(now,o.MakeFrame(now,d,{}, {recent}))
assert(good.jobs[1].id==0)
d[1].rows[2]=nil
assert(solver.Solve(now,o.MakeFrame(now,d,{}, {recent})).jobs[1].readyAt==now+5,
    'still permit a second TP when it remains the safe actionable choice')
print('PASS: outer defense shadow normalizes qualified rows without inventing unknown anchors')
