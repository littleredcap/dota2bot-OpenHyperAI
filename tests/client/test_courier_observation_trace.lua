local f=assert(io.open('scripts/diagnostics/courier_observation_trace.snippet.lua','r'))
local source=f:read('*a');f:close()
local passed=0
local function test(n,fn)local ok,e=pcall(fn);assert(ok,n..': '..tostring(e));passed=passed+1 end
local function run(danger,reason)
 local calls=0;local courier={};local saved={};local bot=setmetatable({},{__newindex=function(_,k,v)assert(k=='xyCourierReason','unexpected write '..k);saved[k]=v end})
 local env={X={IsCourierTargetedByUnit=function(c)assert(c==courier);calls=calls+1;return danger,reason end},npcCourier=courier,bot=bot}
 local a,b=setfenv(assert(loadstring(source..'\nreturn xyCourierDanger,xyCourierReason')),env)()
 return a,b,calls,saved.xyCourierReason
end
test('safe result and live reason copied from exactly one existing query',function()local a,b,n,v=run(false,'none');assert(a==false and b=='none'and n==1 and v=='none')end)
test('danger result and actual current source reason retained',function()local a,b,n,v=run(true,'visible-range');assert(a==true and b=='visible-range'and n==1 and v==b)end)
test('unseen public history remains identifiable',function()local a,b,n,v=run(true,'recent-enemy');assert(a and b=='recent-enemy'and v==b and n==1)end)
test('old one-value query remains safe without inventing a reason',function()local a,b,n,v=run(false,nil);assert(a==false and b==nil and v==nil and n==1)end)
print('Courier observation trace: '..passed..' passed, 0 failed')
