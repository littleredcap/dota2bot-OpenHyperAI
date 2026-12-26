-- R358. 409.733 distance and health are replay observations. Nearby safety
-- samples give the budget; exact-frame readiness and target are assumptions
-- tested both ways. Exercise real SkillsComplement, queue, and visibility.
local fixture=dofile('tests/baseline/patch742_fixture.lua')
local tail='dragon_knight_dragon_tail'
local function no()return false end
local function yes()return true end
local function setup()
    local s=fixture('dragon_knight')
    local b,e,j=s.bot,s.env,s.j
    e.BOT_MODE_LANING=1;e.BOT_ACTION_TYPE_MOVE_TO=2;e.LANE_TOP=1;e.LANE_MID=2;e.LANE_BOT=3
    e.ACTIVITY_RUN=1502;e.ACTIVITY_ATTACK=1503;e.ACTIVITY_ATTACK2=1504
    local requireStub=e.require
    e.require=function()return {}end
    local real=setfenv(assert(loadfile(e.GetScriptDirectory()..'/FunLib/jmz_func.lua')),e)()
    e.require=requireStub
    real.Buff.enemy_is_immune={};real.Buff.enemy_is_undead={}
    real.IsSuspiciousIllusion=j.IsSuspiciousIllusion
    j.IsValidHero=s.actualIsValidHero;j.IsValid=s.actualIsValid
    j.CanNotUseAbility=s.actualCanNotUseAbility;j.SetQueuePtToINT=s.actualSetQueuePtToINT
    j.CanCastOnNonMagicImmune=real.CanCastOnNonMagicImmune
    j.CanCastOnTargetAdvanced=real.CanCastOnTargetAdvanced;j.IsDisabled=real.IsDisabled
    local wk,ss=s.unit(134),s.unit(413)
    wk.name='npc_dota_hero_skeleton_king';wk.hp=706;wk.target=b
    ss.name='npc_dota_hero_shadow_shaman'
    for _,u in ipairs({b,wk,ss})do
        u.IsStunned=no;u.IsHexed=no;u.IsNightmared=no;u.IsMuted=no;u.IsBuilding=no
        function u:GetAnimActivity()return self.activity or 0 end
    end
    s.clock=409.733;s.nearby={wk,ss}
    b.hp=555;b.maxhp=980;b.mana=82;b.level=4;b.recent=true;b.activity=e.ACTIVITY_RUN
    function b:GetCurrentActionType()return self.action or e.BOT_ACTION_TYPE_MOVE_TO end
    function b:GetAssignedLane()return self.lane or e.LANE_TOP end
    function b:GetTarget()return self.intent end
    function b:NumQueuedActions()return self.queued or 0 end
    function b:WasRecentlyDamagedByHero(unit,age)return self.recent and unit==wk and age>=1.266 end
    function b:GetNearbyHeroes(radius,enemy)
        if not enemy then return s.allies end
        local out={}
        for _,u in ipairs(s.nearby)do if u.visible and u.x<=radius then out[#out+1]=u end end
        return out
    end
    local w=s:activate(tail)
    assert(w:GetManaCost()==70 and w:GetCastRange()==150 and w:GetCooldown()==16)
    local risk={damage=371,heroThreatSources={[wk]=true,[ss]=true},disengage=false}
    b.publicLaneThreat={at=s.clock,hp=b.hp,x=0,y=0,teleporting=false,risk=risk}
    return s,b,wk,w,risk,ss
end

local count=0
local function check(name,change,expected)
    local s,b,wk,w,risk,ss=setup()
    function b:Action_MoveToLocation(point) table.insert(s.actions,{'move',point}) end
    if change then change(s,b,wk,w,risk,ss) end
    s.module.SkillsComplement()
    if expected=='step' then
        local a=s.actions[1]
        assert(#s.actions==1 and a[1]=='move' and not s.cleared,name)
        assert(math.abs(s.env.GetUnitToLocationDistance(ss,a[2])-w:GetCastRange())<.001,name)
        b.x=161;s.clock=s.clock+0.55
        s.module.SkillsComplement()
        assert(#s.actions==2 and s.actions[2][1]=='entity' and s.actions[2][2]==tail and s.actions[2][3]==ss,name)
    elseif expected then
        local target=expected=='wk' and wk or ss
        local a=s.actions[1]
        assert(#s.actions==1 and a[1]=='entity' and a[2]==tail and a[3]==target,name)
    else
        assert(#s.actions==0 and not s.cleared,name)
    end
    count=count+1
end
check('R358 close attacker during ordinary lane movement',nil,'wk')
local function uncached(s,b,wk,w,risk,ss)
    b.publicLaneThreat=nil
    wk.FindItemSlot=function()return -1 end;ss.FindItemSlot=wk.FindItemSlot
    wk.damage=56;ss.damage=51;ss.range=400
    for _,u in ipairs({wk,ss})do
        local spell=s.ability(u==wk and 'skeleton_king_hellfire_blast' or 'shadow_shaman_ether_shock')
        spell.GetAbilityDamage=function()return u==wk and 110 or 105 end
        spell.GetCastRange=function()return 600 end
        spell.GetCooldownTimeRemaining=function()error('private enemy cooldown')end
        u.abilities={[0]=spell}
    end
end
check('fresh threat budget with visible attack and spell sources',uncached,'wk')
check('unaffordable threats remove the need to cast',function(s,b,wk,w,risk,ss)
    uncached(s,b,wk,w,risk,ss);wk.mana=0;ss.mana=0
end)
check('same pressure on opposite side lane',function(s,b)b.lane=s.env.LANE_BOT end,'wk')
check('exact cost and exact range',function(s,b,wk)b.mana=70;wk.x=150 end,'wk')
check('visible pursuit between hits',function(s,b,wk)wk.target=nil;wk.activity=s.env.ACTIVITY_RUN;b.IsFacingLocation=no end,'wk')
check('no defensive Soul Ring drain',function(s,b)
    s.items.item_soul_ring={IsFullyCastable=function()error('Soul Ring must not be evaluated')end}
end,'wk')
check('unaffordable even if fixture says castable',function(s,b)b.mana=69 end)
check('cooldown',function(s,b,wk,w)w.castable=false end)
check('no fog polling',function(s,b,wk)
    wk.visible=false;wk.GetAttackTarget=function()error('fog target')end;wk.GetLocation=function()error('fog location')end
end)
check('outside current range',function(s,b,wk)wk.x=151 end)
check('attack range is not cast range',function(s,b,wk)b.range=500;wk.x=190 end)
check('unrelated chip damage',function(s,b)b.WasRecentlyDamagedByHero=no end)
check('stale damage',function(s,b)b.recent=false end)
check('no longer targeted',function(s,b,wk)wk.target=nil end)
check('switched to someone else despite facing us',function(s,b,wk)
    wk.target=s.unit(120);wk.activity=s.env.ACTIVITY_RUN;b.IsFacingLocation=no
end)
check('no budget from this enemy',function(s,b,wk,w,risk)risk.heroThreatSources[wk]=nil end)
check('post-hit reserve intact',function(s,b,wk,w,risk)risk.damage=261 end)
check('target controlled',function(s,b,wk)wk.IsStunned=yes end)
check('target rooted',function(s,b,wk)wk.IsRooted=yes end)
check('target disarmed',function(s,b,wk)wk.IsDisarmed=yes end)
check('target immune',function(s,b,wk)wk.IsMagicImmune=yes end)
check('target illusion',function(s,b,wk)wk.illusion=true end)
check('target reflects',function(s,b,wk)wk.modifiers={modifier_item_lotus_orb_active=true} end)
check('own active cast',function(s,b)b.casting=true end)
check('own active spell',function(s,b)b.activeAbility={} end)
check('own queued action',function(s,b)b.queued=1 end)
check('own channel',function(s,b)b.IsChanneling=yes end)
check('own stun',function(s,b)b.IsStunned=yes end)
check('own silence',function(s,b)b.IsSilenced=yes end)
check('own attack windup',function(s,b)b.activity=s.env.ACTIVITY_ATTACK end)
check('last hit',function(s,b)b.target=s.unit(70);b.target.hero=false end)
check('deliberate target',function(s,b,wk)b.intent=wk end)
check('idle near wave',function(s,b)b.action=0 end)
check('own chase',function(s,b,wk)wk.activity=s.env.ACTIVITY_RUN;wk.IsFacingLocation=no end)
check('mid unchanged',function(s,b)b.lane=s.env.LANE_MID end)
check('after lanes',function(s)s.clock=600 end)
check('another mode',function(s,b)b.GetActiveMode=function()return 99+1 end end)
check('prior interrupt wins',function(s,b,wk,w,risk,ss)ss.IsChanneling=yes end,'ss')
check('prior finish wins',function(s,b,wk,w,risk,ss)ss.x=120;ss.hp=30;w.GetAbilityDamage=function()return 60 end end,'ss')
check('advance then confirm old attack target',function(s,b,wk,w,risk,ss)s.going=true;s.target=ss;ss.x=310 end,'step')
check('retreat still works without a recent hit',function(s,b)b.recent=false;s.retreat=true end,'wk')
local s,b,wk=setup()
s.going=true;s.target=wk;b.mana=220;s:activate('dragon_knight_elder_dragon_form')
s.module.SkillsComplement()
assert(#s.actions==1 and s.actions[1][2]=='dragon_knight_elder_dragon_form','older spell priority')
print(string.format('Dragon Tail lane defense: %d passed, 0 failed',count+1))
