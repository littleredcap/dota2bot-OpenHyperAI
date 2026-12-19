-- R375. Positions, HP, arrival distance and interval come from the demo.
-- Activity 1500 on 532.033 is logged. Repeated idle observations, attack
-- strengths and passability are controlled inputs, not a navigation claim.
local opening=dofile('tests/baseline/opening_trade_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)
    local ok,why=pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(why) end
end
local function distance(a,b)
    return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
end
local function scene()
    local s=opening()
    local e,v=s.env,s.bot.v
    e.ACTIVITY_IDLE=1500
    e.TOWER_TOP_1,e.TOWER_TOP_2,e.TOWER_TOP_3=0,1,2
    e.TOWER_MID_1,e.TOWER_MID_2,e.TOWER_MID_3=3,4,5
    e.TOWER_BOT_1,e.TOWER_BOT_2,e.TOWER_BOT_3=6,7,8
    s.j.GetTeamFountain=function()return {x=-7175,y=-6670}end
    s.j.GetLocationTowardDistanceLocation=function(u,b,d)
        local a=u:GetLocation()
        local scale=d/distance(a,b)
        return e.Vector(a.x+(b.x-a.x)*scale,a.y+(b.y-a.y)*scale,0)
    end
    s.home=s.unit{team=2,building=true,tower=true,x=4860,y=-6379,hp=1777,range=700}
    e.GetTower=function(team,id)if team==2 and id==6 then return s.home end end
    s.clock=531.267
    v.name,v.x,v.y,v.hp,v.maxhp='npc_dota_hero_shadow_shaman',5025.1,-4999.9,241,860
    v.range,v.mode,v.action,v.move,v.activity=400,16,2,330,1502
    s.dk=s.unit{hero=true,pid=6,team=3,name='npc_dota_hero_dragon_knight',x=5204,y=-4848,range=150,damage=72,interval=1.1}
    s.wl=s.unit{hero=true,pid=9,team=3,name='npc_dota_hero_warlock',x=5384,y=-4422,range=600,damage=53,interval=1.3}
    s.enemies={s.dk,s.wl}
    s.nearby={}
    e.IsLocationPassable=function(p)
        -- Force the measured half-step as the initial submitted destination.
        if s.clock==531.267 then return p.y>-5400 end
        if s.pass then return s.pass(p) end
        return true
    end
    function s:poll(t)
        self.clock=t
        self.roam.GetDesire()
        self.roam.Think()
    end
    s:poll(s.clock)
    s.leg=assert(s.bot.publicLaneRetreat)
    s.first=assert(s.movements()[1])
    s.untilAt=s.leg.deadline
    assert(distance(s.first,{x=4930,y=-5284})<2 and math.abs(s.untilAt-533.176)<.01)
    function s:stationary()
        v.x,v.y,v.hp,v.activity=5024,-5216,170,1500
        self.dk.v.x,self.dk.v.y=5172,-4885
        self.wl.v.x,self.wl.v.y=5349,-4482
        assert(distance(self.first,v)>96)
    end
    function s:advance()
        self:stationary()
        for _,t in ipairs({531.933,532.033,532.133,532.233,532.333})do self:poll(t) end
        assert(#self.movements()==1)
    end
    function s:one()
        assert(#self.movements()==1 and self.bot.publicLaneRetreat==self.leg)
        for _,a in ipairs(self.actions)do assert(a[1]~='clear') end
    end
    return s,v
end
test('R375 visible pursuit and an idle move after real progress select a different checked segment once',function()
    local s,v=scene()
    s:advance()
    s.clock=532.5
    s.dk.v.x,s.dk.v.y=5132,-4974
    local log={}
    s.bot.xingyiLaneSafetyTrace=true
    s.env.print=function(r)log[#log+1]=r end
    for _=1,5 do assert(s.roam.GetDesire()>1) end
    s:one()
    s.roam.Think()
    local p=assert(s.movements()[2],'motion label suppressed a stalled retreat')
    assert(distance(p,s.first)>96 and distance(p,v)<=600.01 and s.env.IsLocationPassable(p))
    assert(distance(p,{x=4803,y=-5774})<2,'did not reuse the cover route')
    assert(s.bot.publicLaneRetreat.destination==p)
    assert(s.bot.publicLaneRetreat.started==531.267 and s.bot.publicLaneRetreat.deadline==s.untilAt)
    assert(table.concat(log,'\n'):find('redirectAt=532.500',1,true))
    s.roam.Think()
    for _,t in ipairs({532.51,532.6,532.7,532.8,532.9,533,533.1})do
        v.hp=t<532.667 and 170 or 118
        s:poll(t)
    end
    assert(#s.movements()==2 and s.bot.publicLaneRetreat.deadline==s.untilAt)
    for _,a in ipairs(s.actions)do assert(a[1]~='clear') end
end)
test('R375 one activity poll cannot prove continuous lack of progress',function()
    local s=scene()
    s:stationary();s:poll(532.033);s:poll(532.9);s:one()
end)
test('initial turn without a demonstrated departure cannot be redirected',function()
    local s,v=scene()
    v.activity=1500
    for i=1,12 do s:poll(531.267+i*.1)end
    s:one()
end)
test('ordinary detour progress even away from cover resets the sample',function()
    local s,v=scene()
    s:stationary()
    for i=1,10 do v.x=v.x+4;s:poll(531.9+i*.1) end
    s:one()
end)
test('desire and duplicate ticks alone never bank a correction',function()
    local s=scene()
    s:stationary()
    for i=1,10 do s.clock=531.9+i*.1;s.roam.GetDesire() end
    for _=1,10 do s.roam.Think() end
    s:one()
end)
test('late safety veto keeps the current movement and its deadline',function()
    local s=scene()
    s:advance()
    s.clock=532.5;s.roam.GetDesire()
    s.pass=function(p)return p==s.first end
    s.roam.Think();s:one()
    assert(s.bot.publicLaneRetreat.deadline==s.untilAt)
end)
test('a longer order through the same blocked point is not a correction',function()
    local s,v=scene()
    s:advance()
    local dx,dy=s.first.x-v.x,s.first.y-v.y
    local len=math.sqrt(dx*dx+dy*dy)
    s.j.GetLocationTowardDistanceLocation=function(u,b,d)
        local p=u:GetLocation()
        return s.env.Vector(p.x+dx*d/len,p.y+dy*d/len,0)
    end
    s.pass=function(p)return p==s.first or math.abs((p.x-v.x)*dy-(p.y-v.y)*dx)<.1 end
    s:poll(532.5);s:one()
end)
test('a fresh visible tower vetoes the otherwise preferred segment',function()
    local s=scene()
    s:advance()
    s.clock=532.5;s.roam.GetDesire()
    s.towers={s.unit{team=3,tower=true,building=true,x=4803,y=-5774,range=180,hp=1600}}
    s.roam.Think()
    local p=assert(s.movements()[2])
    assert(distance(p,s.towers[1].v)>212 and distance(p,s.first)>96)
end)
test('a threat lost after the bid cannot be read or used to redirect',function()
    local s=scene()
    s:advance()
    s.clock=532.5;s.roam.GetDesire()
    for _,u in ipairs(s.enemies)do
        u.v.hidden=true
        u.GetLocation=function()error('hidden unit')end
    end
    s.roam.Think();s:one()
end)
test('a visible interceptor at execution eliminates a newly blocked path',function()
    local s=scene()
    s:advance()
    s.clock=532.5;s.roam.GetDesire()
    local hazard=s.unit{hero=true,pid=5,team=3,name='npc_dota_hero_sniper',x=4804,y=-5774,range=800,damage=60}
    s.enemies[#s.enemies+1]=hazard
    s.roam.Think()
    local p=assert(s.movements()[2])
    assert(distance(p,hazard.v)>distance(s.bot.v,hazard.v)-32)
end)
test('a still valid nearby path does not justify another move through a blocked destination',function()
    local s=scene()
    s:advance()
    s.clock=532.5;s.roam.GetDesire()
    s.pass=function(p)return distance(s.first,p)<96 end
    s.roam.Think();s:one()
end)
test('a fresh injury is not a reason to interrupt the fixed opening turn',function()
    local s,v=scene()
    s:stationary()
    for i=1,5 do
        v.hp=v.hp-5
        s:poll(531.9+i*.1)
    end
    s:one()
end)
test('a current ability blocks rerouting even before its cast phase',function()
    local s=scene()
    s:advance()
    s.clock=532.5;s.roam.GetDesire()
    s.bot.GetCurrentActiveAbility=function()return {IsInAbilityPhase=function()return true end}end
    s.roam.Think();s:one()
end)
test('a newly observed attack after bidding gets no replacement command',function()
    local s,v=scene()
    s:advance()
    s.clock=532.5;s.roam.GetDesire()
    v.activity=1503
    s.roam.Think();s:one()
end)
test('arrival after bidding does not trigger an alternate route',function()
    local s,v=scene()
    s:advance()
    s.clock=532.5;s.roam.GetDesire()
    v.x,v.y,v.hp=s.first.x,s.first.y,860
    s.enemies={}
    s.roam.Think()
    assert(#s.movements()==1)
end)
test('a single mode owner does not renew a failed reroute on the same tick',function()
    local s=scene()
    s:advance()
    s.clock=532.5;s.roam.GetDesire()
    s.pass=function(p)return p==s.first end
    s.roam.Think()
    s.pass=nil
    for _=1,8 do s.roam.Think()end
    s:one()
end)
test('handoff breaks the observation',function()
    local s=scene()
    s:advance()
    s.roam.OnEnd();s.roam.OnStart();s:poll(532.5);s:one()
end)
test('nonlethal pressure does not own a new movement',function()
    local s,v=scene()
    s:advance()
    v.hp=820
    s:poll(532.5)
    assert(#s.movements()==1 and not s.bot.publicLaneRetreat,'restored reserve retained a movement owner')
end)
for _,c in ipairs({
    {'stun','stunned',true},{'root','rooted',true},
    {'nightmare','nightmared',true},{'channel','channel',true},
    {'ability in progress','using',true},{'cast','casting',true},
    {'queue','queued',1},{'attack target','attackTarget',{}},{'other target','target',{}},
    {'native turn or run','activity',1502},{'attack windup','activity',1503},
    {'another mode','mode',1},{'no recent damage','recentDamage',false},
    {'low movement speed','move',90},{'unknown speed','move',0},
    {'engine stun modifier','modifiers',{modifier_stunned=true}},
    {'forced movement','modifiers',{modifier_item_forcestaff_active=true}}
})do
    test('one interrupted observation invalidates progress evidence: '..c[1],function()
        local s,v=scene()
        s:advance()
        local original=v[c[2]]
        v[c[2]]=c[3]
        s:poll(532.5);s:one()
        v[c[2]]=original
        s:poll(532.6);s:one()
    end)
end
test('Hex can move and may use the same one-time confirmed idle correction',function()
    local s,v=scene();s:advance();v.hexed=true;s:poll(532.5)
    assert(#s.movements()==2 and s.bot.publicLaneRetreat==s.leg and s.leg.deadline==s.untilAt)
    s:poll(532.6);assert(#s.movements()==2)
end)
test('same-frame drift to idle action with a pending move cannot duplicate or clear the redirect',function()
    local s,v=scene()
    s:advance()
    s:poll(532.5)
    assert(#s.movements()==2)
    v.action,v.queued=1,1
    for _=1,4 do s:poll(532.5) end
    assert(#s.movements()==2,'duplicate redirect after action label changed')
    for _,a in ipairs(s.actions)do assert(a[1]~='clear','must not clear the new order')end
end)
test('changed HP after redirect cannot use the new risk sample to issue it twice in the same frame',function()
    local s,v=scene()
    s:advance()
    s:poll(532.5)
    assert(#s.movements()==2)
    v.hp,v.action,v.queued=117,0,1
    s:poll(532.5)
    assert(#s.movements()==2,'health change replayed just-submitted move')
    for _,a in ipairs(s.actions)do assert(a[1]~='clear')end
end)
test('an expired leg cannot issue a last-moment correction immediately before its own normal recheck',function()
    local s,v=scene()
    s:stationary()
    for _,t in ipairs({532.6,532.7,532.8,532.9,533.0,533.1,533.167})do s:poll(t) end
    s:one()
    s:poll(533.2)
    assert(#s.movements()==2,'normal post-deadline escape must remain available')
end)
test('R374 464.8-466.6 stationary movement during Dragon Tail cannot authorize a redirect',function()
    local s,v=scene()
    s:advance()
    v.stunned=true
    for i=1,6 do s:poll(532.33+i*.1)end
    v.stunned=false
    s:poll(533.033);s:one()
end)
test('R375 WK 244 near-stationary position under nonlethal pressure does not redirect',function()
    local s,v=scene()
    s:stationary()
    v.hp=602
    s.enemies={s.wl}
    for i=1,10 do s:poll(531.9+i*.1)end
    s:one()
end)
test('same-frame sampled move jitter cannot be interpreted as another owner after one correction',function()
    local s,v=scene()
    s:advance()
    s:poll(532.5)
    assert(#s.movements()==2)
    for i=1,6 do v.x=v.x+.1;s:poll(532.5+i*.1) end
    assert(#s.movements()==2 and s.bot.publicLaneRetreat==s.leg and s.leg.deadline==s.untilAt)
end)
test('a screened half-step already inside arrival tolerance is not a valid escape correction',function()
    local s,v=scene()
    s:advance()
    s.home.v.x,s.home.v.y=5322,-5349
    s.pass=function(p)return p==s.first or distance(v,p)<=96 end
    s:poll(532.5)
    s:one()
end)
test('an intervening Think with no eligible exit cancels prior stationary evidence',function()
    local s,v=scene()
    s:advance()
    s.pass=function()return false end
    s.enemies={}
    s:poll(532.4)
    s:one()
    s.pass=nil
    s.enemies={s.dk,s.wl}
    s:poll(532.5)
    s:one()
end)
for _,msg in ipairs(errors)do print(msg) end
print(string.format('Lane retreat progress: %d passed, %d failed',passed,#errors))
if #errors>0 then os.exit(1)end
