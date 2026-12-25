-- Reuse the actual regression fixture without changing its behavior checks.
local root=assert(arg[1])
local f=assert(io.open('tests/baseline/test_r315_tango_trees.lua','rb'))
local source=f:read('*a');f:close()
source=source:sub(1,assert(source:find("test('safe low-health approach",1,true))-1)
-- Existing tests are registered in the prefix. Skip only their execution.
source=source:gsub("local function test%(name,fn%).-\n","local function test(name,fn)end\n",1)
local getenv=os.getenv
local function scene(path,trace)
 os.getenv=function(key)if key=='COMPAT_BOTS' then return path end;return getenv(key)end
 local s=assert(loadstring(source..'\nreturn recoveryWindow()'))()
 os.getenv=getenv
 s.bot.xingyiTangoInputs=trace;s.bot.xingyiLaneSafetyTrace=true;s.logs={}
 s.env.print=function(line)if line:find('[XY tango-input]',1,true)then s.logs[#s.logs+1]=line end end
 return s
end
local count=0
for _,trace in ipairs({true,false})do
 for _,c in ipairs({
  {'yield',function()end,0,'kind=yield'},
  {'cast',function(s)s:shots(.6)end,1,'kind=submit item=item_tango'},
  {'outlier',function(s)s.trees[1].x=1065;s.bot.GetNearbyTrees=function()return {1}end end,0,'kind=outlier'},
  {'unavailable',function(s)s.trees[1].hidden=true end,0},
  {'near',function(s)s.trees[1].x=100 end,1,'kind=chosen'},
  {'danger',function(s)s.risk.damage=45 end,1,'kind=submit'},
  {'late',function(s)s.clock=616;s:sample()end,1},
  {'bounded',function(s)s.bot.xyTangoObservations={count=1400}end,0},
  {'broken logger',function(s)s:shots(.6);s.env.print=function(l)if l:find('[XY tango-input]',1,true)then error('sink')end end end,1}
 })do
  local a,b=scene('bots',trace),scene(root,trace)
  for _,s in ipairs({a,b})do c[2](s);s:tick()end
  assert(#a.actions==c[3] and #b.actions==#a.actions,c[1]..' count')
  for i,q in ipairs(a.actions)do assert(q[1]==b.actions[i][1] and q[2]==b.actions[i][2],c[1]..' action')end
  local logs=table.concat(b.logs,'\n')
  if trace and c[4] then assert(logs:find(c[4],1,true),c[1]..' '..logs)else assert(logs=='',c[1]..' unexpected '..logs)end
  count=count+1
 end
end
print('Tango read-only observations: '..count..' passed')
