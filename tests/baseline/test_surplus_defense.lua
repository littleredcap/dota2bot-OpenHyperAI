-- R371. Reconstruct public positions around the late support request.
-- Hero coordinates are approximated from adjacent replay samples. Attack
-- targets, front marker and visibility are synthetic boundaries, not claims
-- about the exact inputs of the live bot VM. The item planner and writer run.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err) end
end
local function up(fn,key)
    for i=1,80 do local k,v=debug.getupvalue(fn,i);if not k then break end;if k==key then return v end end
    error('missing real upvalue '..key)
end
local function setup(hero)
    local s=fixture(hero or 'skeleton_king')
    local b,e=s.bot,s.env
    s.defend=true -- patch742_fixture supplies the native defense mode adapter.
    s.clock,s.mode,s.assigned=556.367,11,3
    e.LANE_TOP,e.LANE_MID,e.LANE_BOT=1,2,3
    e.BOT_MODE_DEFEND_TOWER_TOP,e.BOT_MODE_DEFEND_TOWER_MID,e.BOT_MODE_DEFEND_TOWER_BOT=11,12,13
    e.BOT_MODE_DESIRE_MODERATE,e.BOT_MODE_LANING,e.BOT_MODE_RETREAT=.5,1,4
    e.TOWER_TOP_1,e.TOWER_BOT_1,e.UNIT_LIST_ENEMY_CREEPS=0,6,7
    local function located(u,x,y)
        u.x,u.y=x,y
        function u:GetLocation()return {x=self.x,y=self.y,z=0}end
        return u
    end
    b.GetTarget=function()return nil end
    b.NumQueuedActions=function()return 0 end
    b.GetActiveMode=function()return s.mode end
    b.GetAssignedLane=function()return s.assigned end
    b.GetActiveModeDesire=function()return .8 end
    b.Action_UseAbilityOnLocation=function(_,item,p)s.actions[#s.actions+1]={item,p}end
    b.Action_MoveToLocation=function()error('planner must not move')end
    located(b,4828,-5525);b.hp,b.maxhp=792,1070
    local function unit(id,x,y,hp,maxhp)
        local u=located(s.unit(0),x,y)
        u.hp,u.maxhp,u.team=hp,maxhp,id<5 and 2 or 3
        u.GetPlayerID=function()return id end
        u.IsStunned=function()return u.stun==true end
        u.IsHexed=function()return u.hex==true end
        u.IsChanneling=function()return u.channel==true end
        u.IsDisarmed=function()return u.disarmed==true end
        return u
    end
    s.makeUnit=unit
    s.home=unit(-1,4860,-6379,1800,1800);s.home.hero=false
    s.top=unit(-1,-6336,1856,1416,1800);s.top.hero=false
    s.towers={[0]=s.top,[6]=s.home}
    s.front={x=-6336,y=906}
    s.sniper=unit(0,-6037,2441,774,960)
    s.dk=unit(1,-6388,1559,303,1160)
    s.arrived=unit(3,-6364,1243,860,860)
    s.allies={b,s.sniper,s.dk,s.arrived}
    s.enemy=unit(6,-5574,2686,306,1160)
    s.support=unit(8,-6493,3161,362,860)
    s.visible={s.enemy,s.support}
    s.creeps={}
    for i=1,7 do
        local u=unit(9,-6336,2000+30*i,200,550)
        u.hero=false
        u.name=i<5 and 'npc_dota_creep_badguys_melee' or 'npc_dota_wraith_king_skeleton_warrior'
        s.creeps[i]=u
    end
    s.lastSeen={}
    e.GetHeroLastSeenInfo=function(id)return s.lastSeen[id]end
    e.GetTeamPlayers=function(team)return team==3 and {5,6,7,8,9} or {0,1,2,3,4} end
    e.GetTower=function(team,index)assert(team==2);return s.towers[index]end
    e.GetUnitList=function(kind)
        if kind==1 then return s.allies elseif kind==2 then return s.visible elseif kind==7 then return s.creeps end
        return {}
    end
    e.GetLaneFrontLocation=function(team,lane,offset)assert(team==2 and offset==-950);return s.front end
    e.GetLaneFrontAmount=function()return .5 end
    e.GetAmountAlongLane=function()return {distance=12000,amount=.1}end
    s.j.IsRetreating=function(u)return u.retreat==true end
    s:loadGeneric()
    s.x=up(up(s.env.BuybackUsageThink,'ItemUsageComplement'),'X')
    s.tp=s.ability('item_tpscroll');s.tp.castable=true;s.tp.special={AbilityChannelTime=3}
    function s:select()return self.x.ConsiderItemDesire.item_tpscroll(self.tp)end
    function s:allow()
        local d,p,k,m=self:select()
        assert(d>0 and p==self.front and k=='ground' and m:find('tower_',1,true),'original defense should win')
        assert(#self.actions==0 and self.x.SetUseItem(self.tp,p,k,m)~=false)
        assert(#self.actions==1 and self.actions[1][1]==self.tp and self.actions[1][2]==p)
    end
    function s:yieldDefense()
        assert(self:select()==0,'surplus defense selected')
        assert(#self.actions==0 and not self.cleared)
    end
    return s
end

test('R371 543.000 first reinforcement can help an isolated defender',function()
    local s=setup('sniper');s.clock=543;s.assigned=2;s.allies={s.bot,s.dk}
    s.enemy.x,s.enemy.y=-6200,2200;s:allow()
end)
test('R371 550.700 the first side-lane reinforcement can respond',function()
    local s=setup('shadow_shaman');s.clock=550.7;s.allies={s.bot,s.sniper,s.dk}
    s.enemy.x,s.enemy.y=-6087,1924;s.support.y=2752;s:allow()
end)
test('R371 556.367 two ready defenders and one wounded ally already present',function()
    local s=setup();s:yieldDefense();s:yieldDefense()
end)
test('the last defender arrives between the original bid and item submission',function()
    local s=setup();s.arrived.channel=true
    local d,p,k,m=s:select();assert(d>0 and p==s.front)
    s.arrived.channel=false
    assert(s.x.SetUseItem(s.tp,p,k,m)==false and #s.actions==0)
end)
test('the original bid returns on the first fresh observation of renewed pressure',function()
    local s=setup();s:yieldDefense();s.top.recent=true;s:allow()
end)
test('both directions use the actual allied outer tower',function()
    local s=setup();s.mode,s.assigned=13,1;s.towers[0],s.towers[6]=s.home,s.top;s:yieldDefense()
end)
test('a healthy early side support can also be surplus',function()
    local s=setup('shadow_shaman');s:yieldDefense()
end)
for _,case in ipairs({
    {'before horn',function(s)s.clock=-1 end},
    {'after opening',function(s)s.clock=600 end},
    {'mid hero',function(s)s.assigned=2 end},
    {'mid destination',function(s)s.mode=12 end},
    {'assigned lane',function(s)s.assigned=1 end},
    {'already left the original lane',function(s)s.home.x=0 end},
    {'missing original tower',function(s)s.towers[6]=nil end},
    {'outer tower gone',function(s)s.towers[0]=nil end},
    {'other defensive building',function(s)s.front.y=-1000 end},
    {'low tower',function(s)s.top.hp=700 end},
    {'fresh hero damage',function(s)s.top.recent=true end},
    {'two local heroes',function(s)s.allies[4]=nil end},
    {'injured ally recently hit',function(s)s.dk.recent=true end},
    {'same hero counted twice',function(s)s.arrived.GetPlayerID=function()return 1 end end},
    {'illusory helper',function(s)s.arrived.illusion=true end},
    {'tempest double',function(s)s.arrived.modifiers={modifier_arc_warden_tempest_double=true} end},
    {'already dying',function(s)s.arrived.modifiers={modifier_skeleton_king_reincarnation_scepter_active=true} end},
    {'not yet present',function(s)s.arrived.y=0 end},
    {'leaving',function(s)s.arrived.modifiers={modifier_teleporting=true} end},
    {'channeling',function(s)s.arrived.channel=true end},
    {'retreating',function(s)s.arrived.retreat=true end},
    {'stunned',function(s)s.arrived.stun=true end},
    {'hexed',function(s)s.arrived.hex=true end},
    {'disarmed',function(s)s.arrived.disarmed=true end},
    {'only one healthy defender',function(s)s.arrived.hp=288 end},
    {'incoming third enemy',function(s)s.visible[3]=s.unit(-6200);s.visible[3].GetLocation=function()return {x=-6100,y=2950}end end},
    {'enemy under tower',function(s)s.enemy.x,s.enemy.y=-6250,1770 end},
    {'enemy targeting allied hero',function(s)s.enemy.target=s.dk end},
    {'enemy targeting tower',function(s)s.enemy.target=s.top end},
    {'a visible channel without an attack target',function(s)s.enemy.channel=true end},
    {'a spell windup without an attack target',function(s)s.enemy.casting=true end},
    {'an active spell without an attack target',function(s)s.enemy.using=true end},
    {'long reach',function(s)s.enemy.range=950 end},
    {'missing current hero observations',function(s)s.visible={} end},
    {'another nearby contact lost',function(s)s.lastSeen[7]={{location=s.top:GetLocation(),time_since_seen=.4}}end},
    {'siege creep',function(s)s.creeps[1].name='npc_dota_badguys_siege' end},
    {'other siege creep',function(s)s.creeps[1].name='npc_dota_goodguys_siege' end},
    {'mass push',function(s)s.creeps[8]=s.unit(-6250);s.creeps[8].GetLocation=function()return {x=-6250,y=1856}end end},
}) do
    test('preserve defense for '..case[1],function()local s=setup();case[2](s);s:allow()end)
end
test('only a fresh lost contact can veto the existing visible evidence',function()
    local s=setup();s.lastSeen[7]={{location=s.top:GetLocation(),time_since_seen=5}};s:yieldDefense()
end)
test('no private reads from a lost enemy hero',function()
    local s=setup();s.support.visible=false
    s.support.GetLocation=function()error('hidden position')end
    s.support.GetAttackTarget=function()error('hidden target')end
    s.lastSeen[8]={{location=s.top:GetLocation(),time_since_seen=1}};s:allow()
end)
test('no private reads from a hidden creep',function()
    local s=setup();s.creeps[1].visible=false
    s.creeps[1].GetLocation=function()error('hidden creep')end
    s:yieldDefense()
end)
test('no veto on a separately selected lane return',function()
    local s=setup();s.j.GetLaneReturnTeleport=function()return s.front end
    local d,p,k,m=s:select();assert(d>0 and m=='LANE-RETURN')
    assert(s.x.SetUseItem(s.tp,p,k,m)~=false and #s.actions==1)
end)
test('another TP motive is not a tower defense submission',function()
    local s=setup()
    assert(s.x.SetUseItem(s.tp,s.front,'ground','other')~=false and #s.actions==1)
end)
test('channel admission still rejects actual local danger',function()
    local s=setup();s.top.hp=500;s.bot.modifiers={modifier_skeleton_king_reincarnation_scepter_active=true}
    assert(s:select()==0 and #s.actions==0)
end)
-- Midgame defense. Use the recorded positions at submit, with the observed
-- landing as a proxy for the missing GetLaneFrontLocation return value.
-- The production item planner, origin checks, and item writer all run.
local beforeArrival=passed
local function arrival(round)
    local s=setup((round==528 or round==527) and 'sniper' or 'skeleton_king')
    local b,e=s.bot,s.env
    s.mode,s.assigned,s.clock=12,2,1586.233
    e.TOWER_MID_1,e.TOWER_MID_2,e.TOWER_MID_3=3,4,5
    e.TOWER_TOP_2,e.TOWER_TOP_3,e.TOWER_BOT_2,e.TOWER_BOT_3=1,2,7,8
    e.IsLocationPassable=function()return not s.blocked end
    local function add(id,x,y)
        local u=s.makeUnit(id,x,y,1400,1500)
        if id<0 then u.hero=false
        else
            local list=id<5 and s.allies or s.visible
            list[#list+1]=u
        end
        return u
    end
    b.GetPlayerID=function()return round==528 and 0 or 2 end
    s.allies,s.visible={b},{}
    s.outer=add(-1,-1234,-1232);s.rear=add(-1,-3008,-2744)
    s.towers={[3]=s.outer,[4]=s.rear}
    s.outer.hp,s.outer.maxhp=297,1800
    if round==528 then
        b.x,b.y=-7108,-6180
        s.front={x=-861,y=-718,z=0}
        add(2,-2618,-2510);add(3,-4050,-3921);add(4,-3535,-3457)
        add(9,-585,-150);add(8,-340,-84);add(6,-210,-247);add(5,-240,-66)
    elseif round==526 then
        s.clock=1854.6
        b.x,b.y=-6776,-6272
        s.front={x=-1411,y=-1145,z=0}
        s.outer.hp=268
        add(4,-2286,4180);add(3,-2098,-1966);add(1,-3129,-2561)
        add(9,-523,-622);add(5,-427,-230);add(6,-916,-708);add(8,-832,-835)
    elseif round==527 then
        s.clock,s.mode=1678.967,11
        b.x,b.y=1799,-1517
        s.front={x=-6359,y=1643,z=0};s.outer.x,s.outer.y=-6336,1856
        s.rear.x,s.rear.y=-6501,-872;s.towers={[0]=s.outer,[1]=s.rear}
        b.GetPlayerID=function()return 0 end
        add(2,-6183,1973);add(4,-6216,1711);add(1,-6145,2396);add(3,-6199,2192)
        add(6,-6086,2354);add(5,-5938,2964);add(9,-6085,2486);add(7,-6032,2278)
    else
        s.clock=1384;b.x,b.y=-6302,-6067
        s.front={x=-755,y=-620,z=0}
        add(3,-525,-1685);add(1,-2478,-2825);add(0,5932,-581)
        add(9,6094,1664);add(5,-989,-777);add(6,-732,-1191);add(8,-550,-1195)
    end
    function s:redirect()
        local d,p,k,m=self:select()
        assert(d>0 and p~=self.front and k=='ground','exposed front selected')
        assert(e.GetUnitToLocationDistance(self.rear,p)<=251,'wrong rear anchor')
        assert(#self.actions==0 and self.x.SetUseItem(self.tp,p,k,m)~=false)
        assert(#self.actions==1 and self.actions[1][1]==self.tp and self.actions[1][2]==p)
    end
    return s
end
test('R526 30:54 stage with the distant defenders',function()arrival(526):redirect()end)
test('R528 26:26 avoid landing ahead of the front line',function()arrival(528):redirect()end)
test('R526 23:04 preserve first responder with a nearby ally against three',function()arrival(1384):allow()end)
test('R527 27:58 preserve covered counterattack',function()arrival(527):allow()end)
for _,case in ipairs({
    {'before ten minutes',function(s)s.clock=599 end},
    {'no known tower near request',function(s)s.towers[3]=nil end},
    {'target beyond tower area',function(s)s.front.x=900 end},
    {'rear tower missing',function(s)s.towers[4]=nil end},
    {'rear tower gone',function(s)s.rear.dead=true end},
    {'rear tower under attack',function(s)s.rear.recent=true end},
    {'no rear teammates',function(s)s.allies={s.bot} end},
    {'ally illusion only',function(s)s.allies={s.bot,s.allies[2]};s.allies[2].illusion=true end},
    {'an enemy is also at the rear',function(s)s.visible[5]=s.makeUnit(7,-2500,-2300,800,800)end},
    {'duplicated enemy',function(s)s.visible={s.visible[1],s.visible[2],s.visible[2],s.visible[2]}end},
    {'two illusions',function(s)s.visible[1].illusion=true;s.visible[2].illusion=true end},
    {'hidden enemies',function(s)for i=1,2 do local u=s.visible[i];u.visible=false;u.GetLocation=function()error('fog')end end end},
    {'support present',function(s)for i=2,3 do s.allies[i].x,s.allies[i].y=-1400,-1100 end end},
    {'no walking time saved',function(s)s.tp.GetChannelTime=function()return 30 end end},
    {'blocked approach',function(s)s.blocked=true end},
})do test('preserve original ground target: '..case[1],function()local s=arrival(528);case[2](s);s:allow()end)end
for _,case in ipairs({
    {'rear gone',function(s)s.rear.dead=true end},
    {'threat gone',function(s)s.visible={} end},
    {'reinforcements arrived',function(s)for i=2,3 do s.allies[i].x,s.allies[i].y=-1200,-900 end end},
    {'defense mode released',function(s)s.mode=4 end},
    {'origin becomes unsafe',function(s)s.bot.modifiers={modifier_skeleton_king_reincarnation_scepter_active=true}end},
})do test('no stale submission: '..case[1],function()
    local s=arrival(528);local d,p,k,m=s:select();assert(d>0);case[2](s)
    assert(s.x.SetUseItem(s.tp,p,k,m)==false and #s.actions==0)
end)end
test('front chosen then enemies arrive before submission',function()
    local s=arrival(528);local enemies=s.visible;s.visible={}
    local d,p,k,m=s:select();assert(d>0 and p==s.front);s.visible=enemies
    assert(s.x.SetUseItem(s.tp,p,k,m)==false and #s.actions==0)
end)
test('tier two to tier three on a different lane',function()
    local s=arrival(528);s.towers={[7]=s.outer,[8]=s.rear};s.mode=13;s:redirect()
end)
test('other item motive preserves target',function()
    local s=arrival(528)
    assert(s.x.SetUseItem(s.tp,s.front,'ground','other')~=false and #s.actions==1)
end)
print('Midgame defensive arrivals: '..(passed-beforeArrival)..' passed')
for _,msg in ipairs(errors)do print(msg)end
print(string.format('Surplus defense: %d passed, %d failed',passed,#errors))
if #errors>0 then os.exit(1)end
