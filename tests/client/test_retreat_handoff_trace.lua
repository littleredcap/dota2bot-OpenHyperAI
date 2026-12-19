local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local passed=0
local function test(n,f)local ok,e=pcall(f);assert(ok,n..': '..tostring(e));passed=passed+1 end
local function scene(trace)
 local s=opening();s.bot.xingyiLaneSafetyTrace=trace;s.logs={};s.env.print=function(v)if tostring(v):find('[XY retreat-handoff]',1,true)then s.logs[#s.logs+1]=v end end;return s
end
local function contains(s,phase)for _,v in ipairs(s.logs)do if v:find('phase='..phase,1,true)then return true end end end
test('opt-out never emits callback receipts',function()local s=scene(false);assert(s.roam.GetDesire()==1.1);assert(#s.actions==0 and #s.logs==0)end)
test('opt-in bid stays read-only and reports selection',function()local s=scene(true);assert(s.roam.GetDesire()==1.1);assert(#s.actions==0 and contains(s,'bid-selected'))end)
test('mode start and Think are observable without another writer',function()local s=scene(true);assert(s.roam.GetDesire()==1.1);s.bot.v.mode=16;s.roam.OnStart();assert(contains(s,'mode-start')and #s.actions==0);s.roam.Think();assert(contains(s,'think-enter')and contains(s,'think-recheck')and contains(s,'move-issued'));assert(#s.movements()==1)end)
test('original mode end clears selection without clearing engine actions',function()local s=scene(true);assert(s.roam.GetDesire()==1.1);s.roam.OnEnd();assert(contains(s,'mode-end'));for _,v in ipairs(s.actions)do assert(v[1]~='clear'and v[1]~='move')end end)
test('unseen raw target is never queried for private name',function()local s=scene(true);assert(s.roam.GetDesire()==1.1);local hidden=s.unit{hero=true,team=3,hidden=true};hidden.GetUnitName=function()error('hidden name read')end;s.bot.v.target=hidden;s.roam.OnStart();assert(contains(s,'mode-start') and #s.actions==0)end)
print('Retreat callback receipts: '..passed..' passed, 0 failed')
