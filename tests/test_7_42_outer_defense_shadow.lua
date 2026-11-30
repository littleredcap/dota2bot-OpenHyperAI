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
print('PASS: outer defense shadow normalizes qualified rows without inventing unknown anchors')
