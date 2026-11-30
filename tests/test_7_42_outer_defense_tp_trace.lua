local trace=dofile('bots/FunLib/outer_defense_tp_trace.lua')
local z={}
local function emit(...) z[#z+1]={...} end
local ch=false
local pos={x=0,y=0}
local bot={GetPlayerID=function() return 4 end,GetLocation=function() return pos end,
    HasModifier=function(_,name) assert(name=='modifier_teleporting');return ch end}
local key={GetUnitName=function() return 'npc_dota_goodguys_tower1_mid' end}
local rear={GetUnitName=function() return 'npc_dota_goodguys_tower2_mid' end}
local inner={GetUnitName=function() return 'npc_dota_goodguys_tower3_mid' end}
local cfg={TraceEngineDispatch=true,TraceTeamTaskShadow=true}
trace.Submitted(nil,bot,1250,'routine',key,rear,{x=5000,y=0},emit)
trace.Submitted(cfg,bot,1250,'routine',inner,rear,{x=5000,y=0},emit)
assert(#z==0)
trace.Submitted(cfg,bot,1250,'planned',key,rear,{x=5000,y=0},emit)
assert(z[1][1]=='submitted' and z[1][4]~=z[1][5])
ch=true
trace.Observe(cfg,bot,1250.2,emit)
trace.Observe(cfg,bot,1251,emit)
assert(#z==2 and z[2][1]=='channel' and z[1][2]==z[2][2])
ch=false
pos={x=5050,y=250}
trace.Observe(cfg,bot,1255,emit)
assert(z[3][1]=='landed-near-request' and z[3][2]==z[1][2] and not bot.ohaOuterTPReceipt)
assert(bot.ohaOuterTPLanded and bot.ohaOuterTPLanded.at==1255 and bot.ohaOuterTPLanded.anchor==rear:GetUnitName())
trace.Submitted(cfg,bot,1410,'routine',key,key,{x=0,y=0},emit)
trace.Observe(cfg,bot,1411.1,emit)
assert(z[5][1]=='no-channel-sampled')
trace.Submitted(cfg,bot,1490,'post-fight',key,key,{x=0,y=0},emit)
ch=true
trace.Observe(cfg,bot,1490.2,emit)
ch=false
trace.Observe(cfg,bot,1491,emit)
assert(z[8][1]=='ended-without-confirmed-landing')
print('PASS: outer defense trace separates order submission, observed channel and confirmed proximity')
