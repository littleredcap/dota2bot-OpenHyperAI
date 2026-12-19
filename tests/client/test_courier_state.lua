local f=assert(io.open('scripts/diagnostics/courier_state.snippet.lua','r'));local source=f:read('*a');f:close()
local function scene(hero)
 local s={now=100,logs={},queries=0};local bot={xingyiLaneSafetyTrace=true}
 function bot:GetUnitName()s.queries=s.queries+1;return hero end
 function bot:GetPlayerID()return 2 end
 function bot:GetItemInSlot()return nil end
 local courier={}
 function courier:IsNull()return false end
 function courier:GetPlayerID()return s.foreign and 4 or 2 end
 function courier:GetItemInSlot()assert(not s.foreign,'foreign inventory read');return nil end
 function courier:GetLocation()return{x=-1000,y=1000}end
 function courier:GetHealth()return 8 end;function courier:GetMaxHealth()return 8 end
 local env=setmetatable({bot=bot,DotaTime=function()s.queries=s.queries+1;return s.now end,
  print=function(v)s.logs[#s.logs+1]=v end,COURIER_STATE_IDLE=1,COURIER_STATE_AT_BASE=2,COURIER_STATE_RETURNING_TO_BASE=3,
  X={IsCourierTargetedByUnit=function()error('duplicate classifier query')end}}, {__index=_G})
 s.note=setfenv(assert(loadstring(source..'\nreturn XYNoteCourier')),env)();s.bot,s.courier=bot,courier
 function s:emit(phase)self.note(self.courier,5,phase or'snapshot',false)end
 return s
end
local passed=0
local function test(n,fn)local ok,e=pcall(fn);assert(ok,n..': '..tostring(e));passed=passed+1 end
for _,hero in ipairs({'sniper','dragon_knight','skeleton_king','shadow_shaman','warlock'})do
 test('all fixed heroes observable: '..hero,function()
  local s=scene('npc_dota_hero_'..hero);s:emit();assert(#s.logs==1 and s.logs[1]:find('hero=npc_dota_hero_'..hero,1,true))
 end)
end
test('opt out reads no engine interface',function()
 local s=scene('npc_dota_hero_dragon_knight');s.bot.xingyiLaneSafetyTrace=false;s:emit();assert(s.queries==0 and #s.logs==0)
end)
test('bounded opening observation only',function()
 local s=scene('npc_dota_hero_dragon_knight');s.now=616;s:emit();assert(#s.logs==0);s.now=-1;s:emit();assert(#s.logs==0)
end)
test('foreign courier never exposes cargo',function()
 local s=scene('npc_dota_hero_dragon_knight');s.foreign=true;s:emit();assert(#s.logs==0)
end)
test('quiet snapshot cadence remains two seconds; actual order still prints',function()
 local s=scene('npc_dota_hero_dragon_knight');s:emit();s.now=100.1;s:emit();assert(#s.logs==1)
 s:emit('order');assert(#s.logs==2);s.now=102.1;s:emit();assert(#s.logs==3)
end)
test('close actual input uses bounded quarter-second snapshots and preserves unknown target',function()
 local s=scene('npc_dota_hero_dragon_knight');s.bot.xyCourierInputs={{pool='visible',player=7,distance=454,cover=1,range=150}}
 s:emit();assert(s.logs[1]:find('visible:7@454.0/c1/tnil/r150',1,true))
 s.now=100.1;s:emit();assert(#s.logs==1);s.now=100.25;s:emit();assert(#s.logs==2)
end)
test('first close-source transition cannot hide behind a previous quiet cadence',function()
 local s=scene('npc_dota_hero_dragon_knight');s:emit();s.now=100.1
 s.bot.xyCourierInputs={{pool="visible",player=7,distance=600,cover=1}}
 s:emit();assert(#s.logs==2);s.now=100.2;s:emit();assert(#s.logs==2)
end)
print('Courier observer coverage: '..passed..' passed, 0 failed')
