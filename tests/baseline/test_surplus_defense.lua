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
for _,msg in ipairs(errors)do print(msg)end
print(string.format('Surplus defense: %d passed, %d failed',passed,#errors))
if #errors>0 then os.exit(1)end
