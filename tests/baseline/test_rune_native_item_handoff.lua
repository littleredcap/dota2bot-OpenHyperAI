local fixture=dofile('tests/baseline/rune_fixture.lua')
local passed=0
local function test(name,fn)local ok,e=pcall(fn);assert(ok,name..': '..tostring(e));passed=passed+1 end
local function scene()
 local s=fixture();s.now=125;s.locations[0]=s.env.Vector(-1640,1112,41.302);s.locations[1]=s.env.Vector(1180,-1216,57.302)
 s.bot.x,s.bot.y=1180,-1216;s.statuses[0],s.statuses[1],s.statuses[2],s.statuses[3]=1,1,2,2
 s.env.RUNE_WATER=7;s.env.RUNE_DOUBLEDAMAGE=0
 s.env.IsLocationVisible=function()return true end;s.env.GetRuneType=function()return 7 end
 return s
end
test('R388 available visible South contact must yield when type API is unknown',function()
 for _,at in ipairs({163.833,246.400})do
  local s=scene();s.now=at;s.bot.x,s.bot.y=1136,-1182
  s.env.GetRuneType=function()return -1 end
  s.rune.Think();assert(#s.actions==0 and s.rune.GetDesire()==0,'unknown type repeated the known bad direct South pickup')
 end
end)

test('R383 South contact with both waters yields without a wrong-point native call',function()
 local s=scene();assert(s.rune.GetDesire()>0);s.rune.Think();assert(#s.actions==0 and s.rune.GetDesire()==0)
end)
test('R385 single South water also hands off without an idle native call',function()
 local s=scene();s.statuses[0]=2;s.rune.Think();assert(#s.actions==0 and s.rune.GetDesire()==0)
end)
test('many bids at contact cannot create handoff or emit commands',function()
 local s=scene();for i=1,50 do assert(s.rune.GetDesire()>0)end;assert(#s.actions==0)
end)
test('approach is retained while outside contact',function()
 local s=scene();s.bot.x=1000;s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='move'and s.actions[1][2].x==1180)
end)
test('one selected contact hands off and repeated Think cannot reissue',function()
 local s=scene();s.rune.Think();for i=1,50 do s.now=125+i*.03;assert(s.rune.GetDesire()==0);s.rune.Think()end;assert(#s.actions==0)
end)
test('mode OnEnd preserves pending handoff without clearing native action',function()
 local s=scene();s.rune.Think();s.bot.action=3;s.rune.OnEnd();assert(s.rune.GetDesire()==0);s.rune.Think();assert(#s.actions==0 and s.bot.action==3)
end)
test('native mode may move away without a Lua stop or renewed episode',function()
 local s=scene();s.rune.Think();s.now=126;s.bot.x=500;s.bot.action=2;s.rune.Think();assert(#s.actions==0 and s.rune.GetDesire()==0)
end)
test('same fixed deadline expires even with a still available South',function()
 local s=scene();s.rune.Think();s.now=127.99;assert(s.rune.GetDesire()==0);s.now=128.01
 s.statuses[2]=1;s.locations[2]=s.env.Vector(1280,-1216);assert(s.rune.GetDesire()>0)
end)
test('visible external completion releases handoff without claiming credit or a second order',function()
 local s=scene();s.rune.Think();s.statuses[1]=2;s.statuses[2]=1;s.locations[2]=s.env.Vector(1280,-1216)
 assert(s.rune.GetDesire()>0 and #s.actions==0)
end)
test('temporarily unseen MISSING does not clear the bounded handoff',function()
 local s=scene();s.rune.Think();s.now=126;s.statuses[1]=2;s.env.IsLocationVisible=function()return false end;assert(s.rune.GetDesire()==0)
end)
test('known non-Water South type retains original acquisition',function()
 local s=scene();s.env.GetRuneType=function()return 0 end;s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='pickup'and s.actions[1][2]==1)
end)
test('absent type API or Water constant does not block visible contact handoff',function()
 local s=scene();s.env.GetRuneType=nil;s.rune.Think();assert(#s.actions==0 and s.rune.GetDesire()==0)
 s=scene();s.env.RUNE_WATER=nil;s.env.GetRuneType=function()return 7 end;s.rune.Think();assert(#s.actions==0 and s.rune.GetDesire()==0)
end)
test('no private type query from an unseen point',function()
 local s=scene();s.env.IsLocationVisible=function()return false end;s.env.GetRuneType=function()error('unseen type read')end;s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='pickup')
end)
test('North water keeps original native pickup',function()
 local s=scene();s.bot.x,s.bot.y=-1640,1112;s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='pickup'and s.actions[1][2]==0)
end)
test('jungle bounty keeps original native pickup',function()
 local s=scene();s.statuses[1]=2;s.statuses[2]=1;s.locations[2]=s.env.Vector(1180,-1216);s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='pickup'and s.actions[1][2]==2)
end)
test('live last hit is protected before creating a handoff',function()
 local s=scene();s.bot.action=1;s.bot.target=s.unit(1200,-1200);assert(s.rune.GetDesire()==0);s.rune.Think();assert(#s.actions==0)
end)
test('casting, channeling and queued commands are never cleared',function()
 for _,field in ipairs({'cast','channel','using','queued'})do local s=scene();s.bot[field]=field=='queued'and 1 or true;s.rune.Think();assert(#s.actions==0)end
end)
test('an existing unowned native Rune action is not replaced with a new lease',function()
 local s=scene();s.bot.action=3;s.rune.Think();assert(#s.actions==0 and s.rune.GetDesire()>0)
end)
test('unsafe or dead hero does not establish a new handoff',function()
 local s=scene();s.unsafe=true;s.rune.Think();assert(#s.actions==0);assert(s.rune.GetDesire()==0)
 s=scene();s.bot.dead=true;assert(s.rune.GetDesire()==0)
end)
test('future cycle can acquire again without reviving the expired old episode',function()
 local s=scene();s.rune.Think();s.now=245;assert(s.rune.GetDesire()>0);s.rune.Think();assert(#s.actions==0 and s.rune.GetDesire()==0)
end)
test('new visible rune at a spawn boundary releases the old Water handoff',function()
 local s=scene();s.now=119;s.statuses[1]=0;s.bot.x=1400;s.rune.Think()
 s.now=119.5;s.statuses[1]=1;s.rune.Think();s.bot.x=1180;s.now=119.9;s.rune.Think();assert(s.rune.GetDesire()==0)
 local n=#s.actions;s.now=120.1;s.env.GetRuneType=function()return 0 end
 assert(s.rune.GetDesire()>0);s.rune.Think();assert(#s.actions==n+1 and s.actions[#s.actions][1]=='pickup')
end)
test('a moved spawn point cannot keep the old contact handoff',function()
 local s=scene();s.rune.Think();s.locations[1]=s.env.Vector(1280,-1216)
 assert(s.rune.GetDesire()>0);s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='move')
end)
test('a selected native Rune action cannot resurrect the prior Item handoff',function()
 local s=scene();s.rune.Think();s.now=126;s.env.GetRuneType=function()return 0 end
 assert(s.rune.GetDesire()>0);s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='pickup')
 s.bot.action=s.env.BOT_ACTION_TYPE_IDLE;s.env.GetRuneType=function()return 7 end
 assert(s.rune.GetDesire()>0,'old Item handoff was revived across another committed native action')
end)
test('missing visibility API cannot create an unknown-type contact handoff',function()
 local s=scene();s.env.IsLocationVisible=nil;s.env.GetRuneType=function()error('must not query an unobserved point')end
 s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='pickup')
end)

test('unknown type handoff keeps the original deadline without a renewed trip',function()
 local s=scene();s.env.GetRuneType=function()return -1 end;s.rune.Think()
 s.now=127.99;assert(s.rune.GetDesire()==0);s.now=128.01
 s.statuses[2]=1;s.locations[2]=s.env.Vector(1280,-1216);assert(s.rune.GetDesire()>0)
end)

test('unknown to known-other type releases native handoff at the same point',function()
 local s=scene();s.env.GetRuneType=function()return -1 end;s.rune.Think()
 s.env.GetRuneType=function()return 0 end;assert(s.rune.GetDesire()>0);s.rune.Think()
 assert(#s.actions==1 and s.actions[1][1]=='pickup')
end)

test('unknown North type retains the original native Rune action',function()
 local s=scene();s.bot.x,s.bot.y=-1640,1112;s.env.GetRuneType=function()return -1 end
 s.rune.Think();assert(#s.actions==1 and s.actions[1][1]=='pickup'and s.actions[1][2]==0)
end)

test('unknown South contact still protects an already started last hit',function()
 local s=scene();s.env.GetRuneType=function()return -1 end;s.bot.action=1;s.bot.target=s.unit(1200,-1200)
 assert(s.rune.GetDesire()==0);s.rune.Think();assert(#s.actions==0)
end)

test('unknown type handoff does not query private type when the point becomes unseen',function()
 local s=scene();s.env.GetRuneType=function()return -1 end;s.rune.Think()
 s.env.IsLocationVisible=function()return false end;s.env.GetRuneType=function()error('private type query')end
 s.now=126;s.statuses[1]=2;assert(s.rune.GetDesire()==0);s.rune.Think();assert(#s.actions==0)
end)

print('Rune native Item handoff: '..passed..' passed, 0 failed')

