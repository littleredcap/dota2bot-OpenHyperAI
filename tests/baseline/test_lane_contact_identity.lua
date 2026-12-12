local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,why=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why)end end
local function scene(extra)
    local s=opening();s.clock=232.7;s.bot.v.hp=448;s.bot.v.maxhp=930;s.bot.v.move=310
    local e=s.enemies[1];e.v.pid=6;e.v.name='npc_dota_hero_dragon_knight';e.v.damage=100;e.v.interval=1.1
    if extra then extra(s,e)end
    assert(s.roam.GetDesire()>0);s.roam.Think();assert(s.bot.publicLaneRetreat)
    return s,e
end
local function count(s)local n=0;for _ in pairs(s.bot.publicLaneRetreat and s.bot.publicLaneRetreat.contacts or {})do n=n+1 end;return n end
local function refresh(s,e,at)
    local nextHandle=s.unit(e.v);assert(nextHandle~=e and not rawequal(nextHandle,e))
    s.enemies[1]=nextHandle;s.clock=at or s.clock+.1
    local _,risk=s.j.ShouldDisengageLane(s.bot)
    return nextHandle,risk
end
local function arrive(s,at)
    local goal=s.bot.publicLaneRetreat.destination;s.bot.v.x=goal.x+87;s.bot.v.y=goal.y;s.clock=at or s.clock+.1
    return s.j.ShouldDisengageLane(s.bot)
end

test('R349 same visible main hero in a new ordinary table is not remembered twice',function()
    local s,e=scene();local _,r=refresh(s,e)
    assert(r.laneUnresolvedDamage==0,'fresh current hero also remained unresolved')
    assert(count(s)==1,'multiple wrappers became multiple contacts')
end)
test('fresh visible clearance through a replacement table releases the arrived leg',function()
    local s,e=scene();e.v.x=4000;refresh(s,e);local _,r=arrive(s)
    assert(not r.laneExit and not s.bot.publicLaneRetreat,'zero current budget failed to clear same hero')
end)
test('fresh disarm through a replacement clears prior physical pressure',function()
    local s,e=scene();e.v.disarmed=true;refresh(s,e);local _,r=arrive(s)
    assert(not r.laneExit and not s.bot.publicLaneRetreat)
end)
test('three wrapper refreshes leave one latest public source',function()
    local s,e=scene()
    for i=1,3 do e=refresh(s,e);assert(count(s)==1)end
end)
test('real fog retains exactly the latest observation after wrapper refreshes',function()
    local s,e=scene();e=refresh(s,e);e=refresh(s,e);e.v.hidden=true
    local _,r=arrive(s)
    assert(r.laneExit and r.laneUnresolvedSources==1,'real fog missing or duplicate source')
end)
test('polling hidden source and submitting another leg cannot renew its age',function()
    local s,e=scene();e=refresh(s,e);local last=s.clock;e.v.hidden=true;arrive(s,last+.5)
    assert(s.roam.GetDesire()>0);s.roam.Think()
    local point=s.bot.publicLaneRetreat.destination;s.bot.v.x=point.x+20;s.bot.v.y=point.y;s.clock=last+3.01
    local _,r=s.j.ShouldDisengageLane(s.bot);assert(not r.laneExit and not s.bot.publicLaneRetreat)
end)
test('hidden source private methods are not queried to recover identity',function()
    local s,e=scene();e=refresh(s,e);e.v.hidden=true
    for _,k in ipairs({'GetPlayerID','GetUnitName','GetHealth','GetMana','GetLocation','IsIllusion','HasModifier'})do e[k]=function()error('fog read '..k)end end
    local _,r=arrive(s);assert(r.laneExit and r.laneUnresolvedSources==1)
end)
test('same hero type controlled by two players remains two sources',function()
    local s=scene(function(s,e)local v={};for k,x in pairs(e.v)do v[k]=x end;v.pid=9;v.damage=10;s.enemies[2]=s.unit(v)end)
    assert(count(s)==2)
end)
test('different hero bodies with the same player are not identified by player alone',function()
    local s=scene(function(s,e)local v={};for k,x in pairs(e.v)do v[k]=x end;v.name='npc_dota_hero_warlock';v.damage=10;s.enemies[2]=s.unit(v)end)
    assert(count(s)==2)
end)
test('two visible same-name same-player ordinary bodies remain ambiguous and distinct',function()
    local s=scene(function(s,e)local v={};for k,x in pairs(e.v)do v[k]=x end;v.damage=10;s.enemies[2]=s.unit(v)end)
    assert(count(s)==2,'ambiguous bodies merged')
end)
test('Meepo simultaneous bodies are not merged by owner',function()
    local s=scene(function(s,e)e.v.name='npc_dota_hero_meepo';local v={};for k,x in pairs(e.v)do v[k]=x end;v.damage=10;s.enemies[2]=s.unit(v)end)
    assert(count(s)==2)
end)
test('Monkey King bodies keep instance identity',function()
    local s=scene(function(s,e)e.v.name='npc_dota_hero_monkey_king';local v={};for k,x in pairs(e.v)do v[k]=x end;v.damage=10;s.enemies[2]=s.unit(v)end)
    assert(count(s)==2)
end)
test('Tempest Double never shares the primary body identity',function()
    local s=scene(function(s,e)e.v.name='npc_dota_hero_arc_warden';local v={};for k,x in pairs(e.v)do v[k]=x end;v.damage=10;v.modifiers={modifier_arc_warden_tempest_double=true};s.enemies[2]=s.unit(v)end)
    assert(count(s)==2)
end)
test('missing player identity falls back to instance and does not claim a merge',function()
    local s,e=scene(function(_,e)e.GetPlayerID=function()return -1 end end)
    local nextHandle=s.unit(e.v);nextHandle.GetPlayerID=function()return -1 end;s.enemies[1]=nextHandle;s.clock=s.clock+.1
    s.j.ShouldDisengageLane(s.bot);assert(count(s)==2)
end)
test('non-hero unit names are never minted a main-hero identity',function()
    local s,e=scene(function(_,e)e.v.name='npc_dota_creep_badguys_melee'end)
    refresh(s,e);assert(count(s)==2)
end)
test('a healthy solo actor resumes normal lane work despite partner absence',function()
    local s,e=scene();e=refresh(s,e);e.v.hidden=true;s.bot.v.hp=920
    local _,r=arrive(s);assert(not r.laneExit and not s.bot.publicLaneRetreat)
end)
test('observations for a different horizon cannot refresh lane contact age',function()
    local s,e=scene();local first=s.clock;e=refresh(s,e);local latest=s.clock
    s.clock=latest+.5;s.j.GetVisibleThreatBudget(s.bot,.4);e.v.hidden=true;arrive(s,latest+3.01)
    assert(not s.bot.publicLaneRetreat,'short forecast extended original lane memory')
end)
test('public death clears remembered identity without reading hidden body',function()
    local s,e=scene();e=refresh(s,e);e.v.hidden=true;s.env.IsHeroAlive=function()return false end
    local _,r=arrive(s);assert(not r.laneExit and not s.bot.publicLaneRetreat)
end)
test('queries never manufacture a movement submission',function()
    local s,e=scene();local n=#s.movements();e=refresh(s,e);s.roam.GetDesire();assert(#s.movements()==n)
end)
test('ambiguous visible bodies resolving to one does not retain that same raw body twice',function()
    local s,e=scene(function(s,e)local v={};for k,x in pairs(e.v)do v[k]=x end;v.damage=10;s.enemies[2]=s.unit(v)end)
    s.enemies[2].v.hidden=true;s.clock=s.clock+.1;s.j.ShouldDisengageLane(s.bot)
    assert(count(s)==2,'visible body kept raw and primary keys simultaneously')
end)
test('non-numeric public owner cannot reach the public-death query',function()
    local s,e=scene(function(s,e)e.GetPlayerID=function()return 'unknown'end;s.j.IsSuspiciousIllusion=function()return false end;s.env.IsHeroAlive=function(pid)assert(type(pid)=='number');return true end end)
    s.clock=s.clock+.1;s.j.ShouldDisengageLane(s.bot);assert(count(s)==1)
end)
test('a visible suspected illusion cannot certify clearance of the unseen primary',function()
    local s,e=scene();e.v.hidden=true
    local v={};for k,x in pairs(e.v)do v[k]=x end;v.hidden=false;v.suspected=true
    s.enemies[1]=s.unit(v);s.j.IsSuspiciousIllusion=function(u)return u.v.suspected==true end
    local _,r=arrive(s);assert(r.laneExit and r.laneUnresolvedSources==1)
end)

for _,e in ipairs(errors)do io.stderr:write(e..'\n')end
print(string.format('%d passed, %d failed',passed,#errors));if #errors>0 then os.exit(1)end
