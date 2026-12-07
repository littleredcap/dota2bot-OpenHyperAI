local scene=dofile('tests/baseline/fixture.lua')
local s=scene();s.env.Think=nil;s.env.GetDesire=nil
setfenv(assert(loadfile('bots/mode_laning_generic.lua')),s.env)()
assert(s.env.Think==nil,'native Lane has no Lua movement/last-hit executor')
for _,v in ipairs({{-80,1,.268},{10,7,.268},{11,7,.446},{540,7,.446},{541,7,.369},{600,11,.369},{721,17,.228},{721,18,0}})do
    s.clock,s.bot.v.level=v[1],v[2]
    assert(s.env.GetDesire()==v[3],'unchanged native Lane priority boundary')
end
print('PASS native Lane priority/ownership 9 checks')
