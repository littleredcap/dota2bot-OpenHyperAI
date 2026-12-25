local root=assert(arg[1])
local f=assert(io.open('tests/baseline/test_home_bounty_coverage.lua','rb'))
local s=f:read('*a');f:close()
s=s:sub(1,assert(s:find("test('R407 active tree",1,true))-1)
s=s:gsub("local function test%(n,f%).-\n","local function test(n,f)end\n",1)
local getenv=os.getenv
local function scene(path,trace,kind)
 os.getenv=function(k)if k=='COMPAT_BOTS'then return path end;return getenv(k)end
 local a,bid=assert(loadstring(s..'\nreturn probeWithItem(),bid'))()
 os.getenv=getenv
 a.bot.xingyiLaneSafetyTrace=trace;a.lines={}
 a.env.print=function(line)
  if line:find('[XY rune-probe-item]',1,true)then
   if kind=='broken'then error('observer')end
   a.lines[#a.lines+1]=line
  end
 end
 if kind=='other'then a.active.name='item_tpscroll'
 elseif kind=='missing'then a.active=nil
 elseif kind=='danger'then a.unsafe=true
 elseif kind=='late'then a.now=244
 elseif kind=='shared'then a.active.name='item_tango_single'end
 local r=bid(a);assert(r==bid(a));a.rune.Think()
 assert(#a.actions==1 and a.actions[1][1]=='move')
 return r,a.lines
end
local n=0
for _,trace in ipairs({true,false})do
 for _,kind in ipairs({'tree','shared','other','missing','danger','late','broken'})do
  local old=scene('bots',trace,kind)
  local new,logs=scene(root,trace,kind)
  assert(old==new,kind)
  local expected=trace and (kind=='tree'or kind=='shared'or kind=='other')
  assert(#logs==(expected and 1 or 0),kind)
  if expected then assert(logs[1]:find('deadline=243.000',1,true))end
  n=n+1
 end
end
print('Rune probe read-only observations: '..n..' passed')
