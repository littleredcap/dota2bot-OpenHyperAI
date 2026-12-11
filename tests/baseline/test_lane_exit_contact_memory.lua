local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,why=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why)end end
local function started()
    local s=opening()
    s.clock=232.7;s.bot.v.hp=448;s.bot.v.maxhp=930;s.bot.v.move=310
    s.enemies[1].v.damage=100;s.enemies[1].v.interval=1.1
    s.enemies[1].v.pid=5
    assert(s.roam.GetDesire()==1.10);assert(not s.bot.publicLaneRetreat)
    s.roam.Think();assert(#s.movements()==1)
    return s
end
local function arriveHidden(s,at)
    local point=s.bot.publicLaneRetreat.destination
    s.clock,s.bot.v.x,s.bot.v.y,s.bot.v.hp=at or 234.367,point.x+87,point.y,407
    s.enemies[1].v.hidden=true
    return s.j.ShouldDisengageLane(s.bot)
end

test('R333 an arrived leg does not equate a brief visibility gap with clearance',function()
    local s=started();local leg=s.bot.publicLaneRetreat
    local emergency,risk=arriveHidden(s)
    assert(s.clock<leg.deadline and not emergency)
    assert(risk.laneExit and risk.laneUnresolvedDamage>0,'arrived quiet frame erased unresolved public pressure')
    assert(s.bot.publicLaneRetreat==leg and s.roam.GetDesire()==1.10)
end)
test('hidden source health mana position range and speed are never queried',function()
    local s=started();local enemy=s.enemies[1]
    enemy.GetHealth=function()error('fog health')end;enemy.GetMana=function()error('fog mana')end
    enemy.GetLocation=function()error('fog location')end;enemy.GetAttackRange=function()error('fog range')end
    enemy.GetCurrentMovementSpeed=function()error('fog speed')end
    local _,r=arriveHidden(s);assert(r.laneExit and r.laneUnresolvedDamage>0)
end)
test('fresh visible clearance releases the completed withdrawal immediately',function()
    local s=started();local point=s.bot.publicLaneRetreat.destination
    s.clock,s.bot.v.x,s.bot.v.y=234.367,point.x+87,point.y;s.enemies[1].v.x=4000
    assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
end)
test('fresh disarm clears a purely physical contact without waiting for a timer',function()
    local s=started();local point=s.bot.publicLaneRetreat.destination
    s.clock,s.bot.v.x,s.bot.v.y=234.367,point.x+87,point.y;s.enemies[1].v.disarmed=true
    assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
end)
test('recovery sufficient for the remembered budget can resume normal lane work',function()
    local s=started();arriveHidden(s);s.clock=s.clock+.1;s.bot.v.hp=900
    assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
end)
test('moving beyond the last observed physical reach releases before expiry',function()
    local s=started();arriveHidden(s);s.clock=s.clock+.1;s.bot.v.x=-4000
    assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
end)
test('unknown contacts expire after the original forecast window',function()
    local s=started();local first=s.bot.publicLaneRetreat
    arriveHidden(s,first.started+3.01)
    assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat)
end)
test('issuing another leg cannot renew an unseen contact',function()
    local s=started();local first=s.bot.publicLaneRetreat;arriveHidden(s)
    assert(s.roam.GetDesire()==1.10);s.roam.Think()
    local nextLeg=s.bot.publicLaneRetreat
    assert(nextLeg~=first and nextLeg.contacts[s.enemies[1]].at==first.started)
    s.clock,s.bot.v.x,s.bot.v.y=first.started+3.01,nextLeg.destination.x+20,nextLeg.destination.y
    assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat,'new command renewed hidden history')
end)
test('polling while hidden does not renew the observation lease',function()
    local s=started();local start=s.bot.publicLaneRetreat.started;arriveHidden(s)
    for i=1,3 do s.clock=s.clock+.1;s.roam.GetDesire() end
    assert(s.bot.publicLaneRetreat.contacts[s.enemies[1]].at==start)
end)
test('a newly visible hostile approach supersedes the old quiet sample',function()
    local s=started();arriveHidden(s)
    s.clock=s.clock+.1;s.enemies[1].v.hidden=false;s.enemies[1].v.x=s.bot.v.x+120
    local _,r=s.j.ShouldDisengageLane(s.bot)
    assert(r.laneExit and r.laneUnresolvedDamage==0)
    assert(s.bot.publicLaneRetreat.contacts[s.enemies[1]].at==s.clock)
end)
test('a visible source is not double counted as remembered damage',function()
    local s=started();s.clock=s.clock+.1
    local _,r=s.j.ShouldDisengageLane(s.bot)
    assert(r.heroDamage>0 and r.laneUnresolvedDamage==0)
end)
test('new hidden pressure is never manufactured without a public observation',function()
    local s=opening();s.enemies[1].v.hidden=true;s.bot.v.recentDamage=false
    assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat and #s.movements()==0)
end)
test('R334 healthy solo-lane pattern is not forced out by partner absence',function()
    local s=opening();s.clock=376.4;s.bot.v.name='npc_dota_hero_shadow_shaman'
    s.bot.v.hp,s.bot.v.maxhp,s.bot.v.recentDamage=779,860,false;s.allies={}
    assert(s.roam.GetDesire()==0 and #s.movements()==0 and not s.bot.publicLaneRetreat)
end)
test('R335 source absence before an active withdrawal does not ban resource collection',function()
    local s=opening();s.clock=409;s.bot.v.name='npc_dota_hero_shadow_shaman'
    s.bot.v.hp,s.bot.v.maxhp,s.bot.v.recentDamage=379,800,false;s.enemies[1].v.hidden=true
    assert(s.roam.GetDesire()==0 and #s.movements()==0)
end)
test('remembered pressure cannot clear an existing spell queue',function()
    local s=started();arriveHidden(s);s.bot.v.queued=1
    local count=#s.actions;s.roam.GetDesire();s.roam.Think();assert(#s.actions==count)
end)
test('an earned last-hit windup keeps ownership during contact uncertainty',function()
    local s=started();arriveHidden(s);s.bot.v.activity=s.env.ACTIVITY_ATTACK
    local count=#s.actions;s.roam.GetDesire();s.roam.Think();assert(#s.actions==count)
end)
test('death removes contact history with the movement task',function()
    local s=started();s.bot.v.dead=true;s.roam.GetDesire();assert(s.bot.publicLaneRetreat==nil)
end)
test('clock rollback invalidates the old movement and contact lifecycle',function()
    local s=started();s.clock=200
    assert(s.roam.GetDesire()==0 and s.bot.publicLaneRetreat==nil)
end)
test('forecast calls outside the movement owner cannot renew an unseen lease',function()
    local s=started();local at=s.clock;arriveHidden(s)
    s.clock=s.clock+.1;s.j.GetVisibleThreatBudget(s.bot,10)
    assert(s.bot.publicLaneRetreat.contacts[s.enemies[1]].at==at)
end)
test('a shorter TP forecast cannot overwrite the remembered lane forecast',function()
    local s=started();local leg=s.bot.publicLaneRetreat;local enemy=s.enemies[1]
    local saved=leg.contacts and leg.contacts[enemy]
    s.clock=s.clock+.1;local short=s.j.GetVisibleThreatBudget(s.bot,.1)
    s.j.NoteLaneRetreatSubmission(s.bot,{x=-900,y=0},short)
    assert(saved and s.bot.publicLaneRetreat.contacts[enemy]==saved,'short horizon replaced lane contact')
end)
test('missing source data cannot clear an unresolved contact merely because visibility exists',function()
    local s=started();local actual=s.j.GetVisibleThreatBudget;local point=s.bot.publicLaneRetreat.destination
    s.clock,s.bot.v.x,s.bot.v.y=234.367,point.x+87,point.y;s.enemies[1].v.x=4000
    s.j.GetVisibleThreatBudget=function(bot,seconds)
        local r=actual(bot,seconds);r.heroObservations=nil;r.heroObservationHorizon=nil;return r
    end
    local _,r=s.j.ShouldDisengageLane(s.bot)
    assert(r.laneExit and r.laneUnresolvedDamage>0,'missing source payload certified clearance')
end)
test('a public hero death clears the source without querying its hidden unit',function()
    local s=started();s.env.IsHeroAlive=function(pid)assert(pid==5);return false end
    s.enemies[1].GetPlayerID=function()error('hidden player lookup')end
    arriveHidden(s)
    assert(s.roam.GetDesire()==0 and not s.bot.publicLaneRetreat,'public death unnecessarily held lane ownership')
end)
for _,why in ipairs(errors)do io.stderr:write(why,'\n')end
print('Lane exit public contact memory: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'contact-memory regression')
