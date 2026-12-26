local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local function setup(hero, useRealProjectiles)
    local s=fixture(hero or 'skeleton_king');s.clock=100;s.bot.level=4;s.bot.maxhp=1000;s.bot.hp=1000;s.bot.mana=1000
    s.env.BOT_MODE_LANING=1;s.env.LANE_MID=2;s.env.ACTIVITY_ATTACK=1503;s.env.ACTIVITY_ATTACK2=1504
    s.env.GameTime=function()return s.clock+1000 end
    s.bot.GetAssignedLane=function()return s.lane or 3 end
    s.bot.NumQueuedActions=function()return s.queued or 0 end
    for _,method in ipairs({'IsCastingAbility','IsUsingAbility','IsStunned','IsHexed','IsNightmared'})do
        s.bot[method]=function()return s.blocked==method end
    end
    s.bot.IsChanneling=function()return s.channel==true end
    s.j.CanNotUseAbility=s.actualCanNotUseAbility
    s.bot.GetTarget=function()return s.target end
    s.bot.GetAnimActivity=function()return s.activity or 0 end
    s.bot.GetAnimCycle=function()return s.cycle or 0 end
    s.creep=s.unit(100);s.creep.hero=false;s.creep.hp=1000;s.creep.team=3
    s.wave={s.creep};s.friendly={}
    s.bot.GetNearbyLaneCreeps=function(_,_,enemy)return enemy and s.wave or s.friendly end
    -- External attacks are replay inputs; the actual shared last-hit predictor
    -- and attack-delay function remain loaded from the runtime module.
    if not useRealProjectiles then
        s.j.GetTotalAttackWillRealDamage=function(c,delay)return (c.incomingDps or 0)*delay end
    end
    s.enemy=s.unit(450);s.enemy.level=4;s.enemy.hp=1000;s.nearby={s.enemy}
    s.ally=s.unit(0);s.ally.team=2;s.ally.range=150;s.allies={s.bot,s.ally}
    s.j.IsLaning=function()return not s.outside end
    s.q=s:activate((hero=='shadow_shaman')and'shadow_shaman_ether_shock'or'skeleton_king_hellfire_blast',2)
    s.j.GetAttackEnemysAllyCreepCount=function()return 0 end
    s.j.IsAllysTarget=function()return false end
    function s:warm()
        local old={};for k,v in pairs(self.module)do if k:match('^Consider')then old[k]=v;self.module[k]=function()return 0 end end end
        self.module.SkillsComplement();for k,v in pairs(old)do self.module[k]=v end
    end
    s:warm()
    return s
end
local function pick(s,spill)return s.j.SelectLanePoke(s.bot,s.q,spill or 0)end
local function denied(s,reason,spill)local t,r=pick(s,spill);assert(t==nil and r==reason,tostring(r))end

test('WK normal lane can poke without creep aggro or native attack mode',function()
    local s=setup();assert(pick(s)==s.enemy);assert(s.module.ConsiderQ()>0)
end)
test('SS actual Q lane branch can poke without three friendly creeps focusing hero',function()
    local s=setup('shadow_shaman');local d,t=s.module.ConsiderQ();assert(d>0 and t==s.enemy)
end)
test('real WK coordinator queues exactly one spell and no movement',function()
    local s=setup();s.module.SkillsComplement();assert(#s.actions==1 and s.actions[1][2]=='skeleton_king_hellfire_blast'and s.actions[1][3]==s.enemy)
end)
test('real SS coordinator queues exactly one spell on the accepted hero',function()
    local s=setup('shadow_shaman');s.module.SkillsComplement();assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_ether_shock'and s.actions[1][3]==s.enemy)
end)
test('planner emits no action or target assignment',function()
    local s=setup();local n=#s.actions;pick(s);assert(#s.actions==n and s.target==nil)
end)
test('the middle lane remains outside this responsibility',function()local s=setup();s.lane=2;denied(s,'outside-lane')end)
test('prehorn and post10minute work stay outside',function()local s=setup();s.clock=-1;denied(s,'outside-lane');s.clock=601;denied(s,'outside-lane')end)
test('selected retreat or another mode cannot acquire a lane poke',function()local s=setup();s.outside=true;denied(s,'outside-lane')end)
test('a target just beyond cast range is never approached',function()local s=setup();s.enemy.x=s.q:GetCastRange()+1;denied(s,'no-in-range-target')end)
test('a target at cast range remains valid',function()local s=setup();s.enemy.x=s.q:GetCastRange();assert(pick(s)==s.enemy)end)
test('an unrelated remote wave cannot justify roaming to a hero',function()local s=setup();s.creep.x=-800;denied(s,'no-in-range-target')end)
test('no living lane wave means no lane poke',function()local s=setup();s.creep.dead=true;denied(s,'no-wave')end)
test('an unseen candidate is discarded before health or location reads',function()
    local s=setup();s.enemy.visible=false;s.enemy.GetLocation=function()error('fog location')end;s.enemy.GetHealth=function()error('fog health')end
    denied(s,'no-in-range-target')
end)
test('a visible illusion cannot become the poke target',function()local s=setup();s.enemy.illusion=true;denied(s,'no-in-range-target')end)
test('outnumbered lane does not start a fresh poke',function()local s=setup();s.allies={s.bot};s.nearby={s.enemy,s.unit(500)};denied(s,'outnumbered')end)
test('a hidden second enemy is not read or counted as current visible force',function()
    local s=setup();s.allies={s.bot};local hidden=s.unit(500);hidden.visible=false;hidden.GetLocation=function()error('fog position')end;s.nearby={s.enemy,hidden};assert(pick(s)==s.enemy)
end)
test('ordinary aggression does not consume the final spell reserve',function()local s=setup();s.bot.mana=s.q:GetManaCost()+10;denied(s,'mana-reserve')end)
test('low health and ongoing flask recovery release normal lane work',function()
    local s=setup();s.bot.hp=640;denied(s,'recovering');s.bot.hp=1000;s.bot.modifiers={modifier_flask_healing=true};denied(s,'recovering')
end)
test('existing Word or Bonds do not become an invented zero-damage poke window',function()
    for _,m in ipairs({'modifier_warlock_shadow_word','modifier_warlock_fatal_bonds'})do local s=setup();s.bot.modifiers={[m]=true};denied(s,'active-dot')end
end)
test('a visible lethal opponent blocks new aggression',function()local s=setup();s.enemy.damage=500;denied(s,'trade-risk')end)
test('a nonlethal trade still preserves a health reserve',function()local s=setup();s.enemy.damage=360;denied(s,'trade-risk')end)
test('current dangerous ground effects block the poke even at full health',function()
    local s=setup();s.bot.modifiers={modifier_sniper_shrapnel_slow=true};denied(s,'trade-risk')
end)
test('an enemy tower precludes a lane poke target under its area',function()
    local s=setup();local tower=s.unit(850);tower.hero=false;s.bot.GetNearbyTowers=function()return{tower}end;denied(s,'enemy-tower')
end)
test('actual attack windup is preserved',function()local s=setup();s.activity=1503;s.cycle=.1;denied(s,'committed-action')end)
test('completed attack backswing does not reserve the whole attack indefinitely',function()local s=setup();s.activity=1503;s.cycle=.8;assert(pick(s)==s.enemy)end)
test('a real queued action and channel both retain ownership',function()
    local s=setup();s.queued=1;denied(s,'committed-action');s.queued=0;s.channel=true;denied(s,'committed-action')
end)
test('an imminent own last hit takes priority over the hero spell',function()local s=setup();s.creep.hp=40;denied(s,'last-hit-window')end)
test('an imminent deny also takes priority',function()
    local s=setup();local c=s.unit(100);c.team=2;c.hero=false;c.hp=40;s.friendly={c};denied(s,'last-hit-window')
end)
test('a nearby ally last-hit window is protected',function()
    local s=setup();s.creep.x=400;s.creep.hp=40;s.ally.x=400;denied(s,'last-hit-window')
end)
test('projected creep damage inside cast delay closes the last-hit window',function()
    local s=setup();s.creep.hp=140;s.creep.incomingDps=100;denied(s,'last-hit-window')
end)
-- At 2,300 units, the released 3,000 speed projectile arrives after the
-- attack point but before the same attack can land following a spell.
local function fallingCreep(s,creep,remainingFlight)
    creep.hp=39
    local ranged=s.unit(creep.x+remainingFlight)
    ranged.hero=false
    ranged.damage=52
    creep.projectiles={{is_attack=true,caster=ranged,location=s.env.Vector(ranged.x,0,0)}}
end

test('WK ordinary stun preserves an immediate last hit that expires during the cast',function()
    local s=setup('skeleton_king',true)
    s.bot.GetAttackPoint=function()return 0.56 end
    fallingCreep(s,s.creep,2300)
    denied(s,'last-hit-before-poke')
    s.module.SkillsComplement()
    assert(#s.actions==0,'hero coordinator still queued the stun over the last hit')
end)
test('an expiring allied deny keeps the ordinary lane spell waiting',function()
    local s=setup('skeleton_king',true)
    local deny=s.unit(100)
    deny.team=2
    deny.hero=false
    s.friendly={deny}
    fallingCreep(s,deny,2300)
    denied(s,'last-hit-before-poke')
end)
test('ranged SS accounts for the flight of its own expiring last hit',function()
    local s=setup('shadow_shaman',true)
    s.bot.range=400
    s.creep.x=250
    fallingCreep(s,s.creep,2300)
    denied(s,'last-hit-before-poke')
    assert(s.module.ConsiderQ()==0)
end)
test('a creep already doomed before the earliest swing leaves the poke available',function()
    local s=setup('skeleton_king',true)
    fallingCreep(s,s.creep,100)
    assert(pick(s)==s.enemy)
end)
test('an attack immune creep does not reserve a future swing',function()
    local s=setup('skeleton_king',true)
    fallingCreep(s,s.creep,2300)
    s.creep.IsAttackImmune=function()return true end
    assert(pick(s)==s.enemy)
    s.creep.IsAttackImmune=function()return false end
    s.creep.modifiers={modifier_fountain_glyph=true}
    assert(pick(s)==s.enemy)
end)
test('the new pre-cast check cannot reserve an attack while disarmed',function()
    local s=setup('skeleton_king',true)
    fallingCreep(s,s.creep,2300)
    s.bot.IsDisarmed=function()return true end
    assert(pick(s)==s.enemy)
end)
test('a nearby ally can still take its own short window during a non-spilling poke',function()
    local s=setup('skeleton_king',true)
    s.creep.x=450
    s.ally.x=450
    fallingCreep(s,s.creep,2300)
    assert(pick(s)==s.enemy)
end)

test('a remote low creep does not block a genuinely local poke',function()
    local s=setup();local c=s.unit(-950);c.hero=false;c.hp=10;s.wave={s.creep,c};assert(pick(s)==s.enemy)
end)
test('SS spill cannot preempt the nearby ally core on a low creep',function()
    local s=setup('shadow_shaman');s.creep.hp=100;denied(s,'ally-spill-last-hit',s.q:GetSpecialValueInt('damage'))
end)
test('single-target WK stun does not invent spell spill onto the wave',function()
    local s=setup();s.creep.hp=100;assert(pick(s,0)==s.enemy)
end)
test('safe spare-mana lane poke remains possible beside full-health creeps',function()local s=setup();s.bot.mana=600;assert(pick(s)==s.enemy)end)
test('a nearby ally focus beats an unrelated lower-health candidate',function()
    local s=setup();local b=s.unit(400);b.hp=500;s.nearby={s.enemy,b};s.ally.focus=s.enemy
    s.j.GetProperTarget=function(u)return u.focus end;assert(pick(s)==s.enemy)
end)

test('a cooldown or unavailable spell cannot acquire the opportunity',function()
    local s=setup();s.q.castable=false;denied(s,'spell-not-ready')
end)
test('a low-health partner is not counted as combat support',function()
    local s=setup();s.ally.hp=100;s.nearby={s.enemy,s.unit(500)};denied(s,'outnumbered')
end)
test('a channeling partner is not counted as combat support',function()
    local s=setup();s.ally.IsChanneling=function()return true end;s.nearby={s.enemy,s.unit(500)};denied(s,'outnumbered')
end)
test('a retreating partner is not counted as combat support',function()
    local s=setup();s.j.IsRetreating=function(u)return u==s.ally end;s.nearby={s.enemy,s.unit(500)};denied(s,'outnumbered')
end)
test('duplicate allied observations cannot manufacture a numerical advantage',function()
    local s=setup();s.allies={s.bot,s.ally,s.ally};s.nearby={s.enemy,s.unit(400),s.unit(500)};denied(s,'outnumbered')
end)

test('observed friendly Word leaves a healthy normal lane poke available',function()
    local s=setup();local a=s.ability('warlock_shadow_word');s.ally.activeAbility=a;s.ally.abilityTarget=s.bot;s.ally.using=true
    s.j.GetVisibleThreatBudget(s.bot,3);s.clock=s.clock+.3;s.bot.modifiers={modifier_warlock_shadow_word=true}
    s.ally.activeAbility=nil;s.ally.using=false;assert(pick(s)==s.enemy)
end)

local function nativeAttackScene()
    local s=setup('shadow_shaman')
    s.clock=205.133
    s.env.LANE_TOP,s.env.LANE_BOT=1,3
    s.env.BOT_MODE_ATTACK=2
    s.bot.GetActiveMode=function()return 2 end
    s.bot.mana=364
    s.j.IsLaning=function()return false end
    s.j.IsGoingOnSomeone=function()return true end
    s.j.IsInTeamFight=function()return false end
    s.j.IsRetreating=function()return false end
    s.j.GetProperTarget=function(unit)if unit==s.bot then return s.enemy end end
    s.j.WillMagicKillTarget=function()return s.kill==true end
    s.module.ConsiderW=function()return 0 end
    s.module.ConsiderE=function()return 0 end
    s.module.ConsiderR=function()return 0 end
    return s
end

test('R331 a native attack target outside both waves cannot open ordinary Ether Shock',function()
    local s=nativeAttackScene()
    s.enemy.x=598
    s.ally.x=-823;s.ally.hp=353;s.ally.maxhp=860
    s.wave={}
    s.module.SkillsComplement()
    assert(#s.actions==0,'the ordinary attack branch cast outside both waves')
end)

test('the native attack branch still fires once for a safe wave and its nominated in-range target',function()
    local s=nativeAttackScene()
    s.module.SkillsComplement()
    assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_ether_shock' and s.actions[1][3]==s.enemy)
end)

test('native attack must preserve a current ally tail-hit opportunity',function()
    local s=nativeAttackScene()
    s.creep.hp=35
    s.module.SkillsComplement()
    assert(#s.actions==0,'ordinary attack replaced a tail-hit opportunity')
end)

test('native attack cannot spend the ordinary lane mana reserve',function()
    local s=nativeAttackScene()
    s.bot.mana=s.q:GetManaCost()+10
    s.module.SkillsComplement()
    assert(#s.actions==0,'ordinary attack bypassed spell reserve')
end)

test('genuine lethal Q and post-laning attacks retain their authorization',function()
    for _,late in ipairs({false,true}) do
        local s=nativeAttackScene()
        s.wave={}
        if late then s.clock=601 else s.kill=true end
        s.module.SkillsComplement()
        assert(#s.actions==1 and s.actions[1][3]==s.enemy)
    end
end)

test('a nominated attack target cannot redirect the spell to another hero',function()
    local s=nativeAttackScene()
    s.j.IsLaning=function()return true end
    s.allies={s.bot,s.ally,s.unit(-20)}
    s.allies[3].team=2
    local other=s.unit(400);other.hp=1000
    s.enemy.x=s.q:GetCastRange()+1
    s.nearby={s.enemy,other}
    local target=s.j.SelectLanePoke(s.bot,s.q,0,s.enemy)
    assert(target==nil,'the admission redirected a failed target')
end)

local function ordinaryTeamFight(hero)
    local s=setup(hero)
    s.clock=352.8
    s.env.LANE_TOP,s.env.LANE_BOT=1,3
    s.env.BOT_MODE_ATTACK,s.env.BOT_MODE_RETREAT=2,4
    s.bot.level=5
    s.bot.GetActiveMode=function()return s.retreatMode and 4 or 2 end
    s.j.IsLaning=function()return false end
    s.j.IsGoingOnSomeone=function()return not s.retreatMode end
    s.j.IsInTeamFight=function()return not s.noFight end
    s.j.IsRetreating=function()return s.retreatMode==true end
    s.j.IsEndingLaneTrade=function()return s.retreatMode==true end
    s.j.GetProperTarget=function(u)if u==s.bot then return s.enemy end end
    s.enemy.GetEstimatedDamageToTarget=function()return 100 end
    s.module.ConsiderW=function()return 0 end
    s.module.ConsiderE=function()return 0 end
    s.module.ConsiderR=function()return 0 end
    s.q=s:activate(hero=='skeleton_king' and 'skeleton_king_hellfire_blast' or 'shadow_shaman_ether_shock',3)
    s.preparations=0
    s.j.SetQueuePtToINT=function()s.preparations=s.preparations+1 end
    return s
end

for _,hero in ipairs({'skeleton_king','shadow_shaman'}) do
    for _,entry in ipairs({
        {'last mana',function(s)s.bot.mana=s.q:GetManaCost()+5 end},
        {'no wave',function(s)s.wave={} end},
        {'recovering',function(s)s.bot.hp=600 end},
        {'tail hit',function(s)s.creep.hp=35 end},
        {'outnumbered',function(s)
            s.allies={s.bot};local other=s.unit(480)
            other.GetEstimatedDamageToTarget=function()return 90 end
            s.nearby={s.enemy,other}
        end},
        {'native windup',function(s)s.activity=1503;s.cycle=.1 end},
        {'Bonds',function(s)s.bot.modifiers={modifier_warlock_fatal_bonds=true} end},
        {'enemy tower',function(s)s.bot.GetNearbyTowers=function()return{s.unit(850)}end end},
    }) do
        test(hero..' teamfight Q cannot bypass '..entry[1],function()
            local s=ordinaryTeamFight(hero);entry[2](s)
            s.module.SkillsComplement()
            assert(#s.actions==0 and s.preparations==0,'ordinary Q bypassed admission and prepared a queue')
        end)
    end
    test(hero..' safe 2v2 teamfight Q retains exactly one existing writer',function()
        local s=ordinaryTeamFight(hero)
        s.nearby={s.enemy,s.unit(490)}
        s.nearby[2].GetEstimatedDamageToTarget=function()return 90 end
        s.module.SkillsComplement()
        assert(#s.actions==1 and s.preparations==1 and s.actions[1][3]==s.enemy)
    end)
    test(hero..' a healthy 2v1 still opens its ordinary Q',function()
        local s=ordinaryTeamFight(hero);s.module.SkillsComplement()
        assert(#s.actions==1 and s.actions[1][3]==s.enemy)
    end)
    test(hero..' a safe solo 1v1 is not rejected for a missing partner',function()
        local s=ordinaryTeamFight(hero);s.allies={s.bot};s.module.SkillsComplement()
        assert(#s.actions==1 and s.actions[1][3]==s.enemy)
    end)
    test(hero..' real lethal Q keeps its last-mana priority without a wave',function()
        local s=ordinaryTeamFight(hero);s.wave={};s.bot.mana=s.q:GetManaCost()
        s.j.WillMagicKillTarget=function()return true end
        s.module.SkillsComplement()
        assert(#s.actions==1 and s.preparations==1)
    end)
    test(hero..' low health withdrawal only spends time on actual control',function()
        local s=ordinaryTeamFight(hero);s.wave={};s.bot.hp=200;s.retreatMode=true
        s.j.WillMagicKillTarget=function()return false end
        s.enemy.recent=true;s.bot.recent=true;s.enemy.x=350
        s.module.SkillsComplement()
        if hero=='shadow_shaman' then
            assert(#s.actions==0 and s.preparations==0)
        else
            assert(#s.actions==1 and s.actions[1][3]==s.enemy)
        end
    end)
    for _,outside in ipairs({'mid','late'}) do
        test(hero..' unchanged '..outside..' teamfight Q is outside early-side admission',function()
            local s=ordinaryTeamFight(hero);s.wave={};s.bot.mana=s.q:GetManaCost()+5
            if outside=='mid' then s.lane=2 else s.clock=601 end
            s.module.SkillsComplement()
            assert(#s.actions==1 and s.preparations==1)
        end)
    end
end

test('WK pursuit cannot reopen the final-mana Q after teamfight is absent',function()
    local s=ordinaryTeamFight('skeleton_king');s.noFight=true;s.bot.mana=s.q:GetManaCost()+5
    s.module.SkillsComplement()
    assert(#s.actions==0 and s.preparations==0)
end)

test('WK early pressure cannot bypass ordinary admission through another mode',function()
    local s=ordinaryTeamFight('skeleton_king');s.noFight=true;s.bot.level=7;s.wave={}
    s.j.IsGoingOnSomeone=function()return false end
    s.module.SkillsComplement()
    assert(#s.actions==0 and s.preparations==0)
end)

test('WK actual channel interrupt retains priority over a normal wave refusal',function()
    local s=ordinaryTeamFight('skeleton_king');s.wave={};s.bot.hp=600
    s.enemy.IsChanneling=function()return true end
    s.module.SkillsComplement()
    assert(#s.actions==1 and s.actions[1][3]==s.enemy)
end)

test('WK reactive self-cover without an active exit remains ordinary harassment',function()
    local s=ordinaryTeamFight('skeleton_king')
    s.noFight=true;s.bot.level=6;s.bot.hp=600;s.bot.recent=true
    s.j.IsGoingOnSomeone=function()return false end
    s.j.IsLaning=function()return true end
    s.module.SkillsComplement()
    assert(#s.actions==0 and s.preparations==0,'a recent light hit laundered ordinary Q into an escape exception')
end)

-- Already witnessed Word on another hero. The existing release observer
-- supplies this state; the real poke planner and coordinator consume it.
local function wordLane(distance)
    local s=setup()
    s.enemy.name,s.enemy.damage='npc_dota_hero_warlock',0
    s.enemy.GetPlayerID=function()return 8 end
    local carrier=s.unit(distance)
    carrier.name,carrier.damage='npc_dota_hero_dragon_knight',0
    carrier.GetPlayerID=function()return 7 end
    local a=s.ability('warlock_shadow_word')
    a.level,a.trained=1,true
    a.GetCooldown=function()return -1 end
    a.GetCooldownTimeRemaining=function()error('private cooldown')end
    a.GetManaCost=function()return 110 end
    a.GetCastPoint=function()return .2 end
    a.special={damage=15,duration=10,spell_aoe=250}
    s.enemy.abilities={[0]=a};carrier.abilities={}
    s.nearby={s.enemy,carrier}
    s.enemy.mana,s.enemy.activeAbility,s.enemy.using,s.enemy.casting=399,a,true,true
    a.phase=true
    s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    s.clock=s.clock+.2
    s.enemy.mana,s.enemy.activeAbility,s.enemy.using,s.enemy.casting=289,nil,false,false
    a.phase=false;carrier.modifiers={modifier_warlock_shadow_word=true}
    carrier.modifierDurations={modifier_warlock_shadow_word=10}
    local r=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    s.carrier,s.wordRisk=carrier,r
    return s
end
test('future Word pursuit is included without claiming a current DOT',function()
    local s=wordLane(1000);local r=s.wordRisk
    assert(r.possibleDotDamage==0 and (r.wordAreaDamage or 0)>0 and r.damage>=r.wordAreaDamage)
    assert(pick(s)==s.enemy,'safe current poke rejected as an already active DOT')
end)
test('real coordinator can cast once while the distant Word carrier cannot currently hurt',function()
    local s=wordLane(1000);s.module.SkillsComplement()
    assert(#s.actions==1 and s.actions[1][3]==s.enemy,'ordinary spell lost after public hazard observation')
end)
test('a currently overlapping Word area keeps the ordinary poke blocked',function()
    local s=wordLane(200);assert(s.wordRisk.possibleDotDamage>0 and (s.wordRisk.wordAreaDamage or 0)==0)
    denied(s,'active-dot')
end)
test('future Word pursuit still respects the existing last-hit window',function()
    local s=wordLane(1000);s.creep.hp=40;denied(s,'last-hit-window')
end)
test('future Word pursuit cannot hide other lethal damage',function()
    local s=wordLane(1000);s.enemy.damage=500;denied(s,'trade-risk')
end)
test('future Word pursuit cannot interrupt an existing attack windup',function()
    local s=wordLane(1000);s.activity,s.cycle=1503,.1;denied(s,'committed-action')
end)


-- Current public native shot plus the same real lane spell coordinator.
local function fireLane(hero,incoming,health)
    local s=setup(hero)
    s.bot.hp=health or 660
    s.enemy.name,s.enemy.damage,s.enemy.mana='npc_dota_hero_dragon_knight',125,incoming and 0 or 200
    s.enemy.GetPlayerID=function()return 7 end
    s.enemy.GetManaRegen=function()return 0 end
    local a=s.ability('dragon_knight_breathe_fire')
    a.level,a.trained=2,true
    a.GetCaster=function()return s.enemy end
    a.GetCooldown=function()return -1 end
    a.GetCooldownTimeRemaining=function()error('private cooldown')end
    a.special={damage=160,range=750,speed=1050,end_radius=250}
    s.enemy.abilities={[0]=a}
    s.linear={{ability=a,location={x=300,y=incoming and 0 or 500},
        velocity={x=-1050,y=0},radius=150}}
    return s
end
for _,hero in ipairs({'skeleton_king','shadow_shaman'})do
 test('real '..hero..' can poke after a visible Fire misses',function()
    local s=fireLane(hero)
    local r=s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
    assert((r.linearSpellDamage or 0)==0 and not r.unknownProjectile)
    assert(pick(s)==s.enemy)
    s.module.SkillsComplement()
    assert(#s.actions==1 and s.actions[1][3]==s.enemy,'a real safe spell was lost after the shot missed')
 end)
end
test('the paid Fire still blocks a new poke when the full trade leaves too little health',function()
    local s=fireLane('skeleton_king',true)
    denied(s,'trade-risk')
end)
test('sufficient health permits a normal counterpoke despite a known nonlethal shot',function()
    local s=fireLane('skeleton_king',true,1000)
    assert(pick(s)==s.enemy,'an already known nonlethal projectile became a hard veto')
end)
test('a missed enemy Fire never takes priority over our imminent last hit',function()
    local s=fireLane('skeleton_king');s.creep.hp=40
    denied(s,'last-hit-window')
end)


-- R408-410. The HP before impact and after Shock are from the
-- combat log. Windups/positions in these isolations vary independently.
local function shockScene()
 local s=setup('shadow_shaman',true)
 s.env.LANE_TOP,s.env.LANE_BOT=1,3;s.j.CanKillTarget=s.actualCanKillTarget
 local anchor=s.unit(0);anchor.hero=false;anchor.team=2;s.friendly={anchor}
 s.bot.range=400;s.bot.damage=62;s.ally.x=-400;s.ally.damage=75
 s.q.level=1;s.creep.x=395;s.creep.hp=140;s.creep.maxhp=550
 s.enemy.x=492;s.enemy.damage=70
 function s.bot:GetLastAttackTime()return s.env.GameTime()-.633 end
 function s.bot:GetSecondsPerAttack()return 1.410 end
 function s.bot:GetAttackProjectileSpeed()return 900 end
 return s
end
local function position(s,u,x,y)
 u.x,u.y=x,y
 function u:GetLocation()return s.env.Vector(self.x,self.y,0)end
end
-- Last complete positions before the Q vote, HP immediately before
-- impact. Cooldowns on other heroes are scenarios, not replay reads.
for _,r in ipairs({
 {408,5326,-5914,5560,-6018,5777,-5371,6137,-5534,5786,-5546,249,190,21},
 {409,6392,-4305,6155,-4168,6479,-3784,6212,-3508,6393,-3840,184,125,0},
 {410,5903,-4312,6440,-4640,6237,-3951,6545,-3950,6234,-4058,140,125,.633},
})do
 test('observed geometry and ready contest R'..r[1],function()
  local s=shockScene();local w=s.unit(0);s.nearby={s.enemy,w}
  position(s,s.bot,r[2],r[3]);position(s,s.ally,r[4],r[5]);position(s,s.enemy,r[6],r[7])
  if r[1]==408 then
   -- The preceding snapshot is outside range. Project its bearing
   -- to the 594.4 cast distance measured at 335.067, not the next frame.
   local dx,dy=r[6]-r[2],r[7]-r[3];local scale=594.4/math.sqrt(dx*dx+dy*dy)
   position(s,s.enemy,r[2]+dx*scale,r[3]+dy*scale)
  end
  position(s,w,r[8],r[9]);position(s,s.creep,r[10],r[11]);s.creep.hp=r[12]
  s.enemy.range=150;s.enemy.damage=73;w.range=600;w.damage=65
  function s.bot:GetLastAttackTime()return s.env.GameTime()-r[14]end
  function s.enemy:GetAttackPoint()return .5 end
  function s.ally:GetAttackPoint()return .56 end
  function w:GetAttackProjectileSpeed()return 1200 end
  s.q.level=r[13]==190 and 2 or 1
  denied(s,'spill-deny-race',r[13])
 end)
end
test('R410 the later 438 second cone preserves the follow-up hits',function()
 local s=shockScene();s.q.level=2;s.creep.hp=283
 position(s,s.bot,6177,-4830);position(s,s.ally,5956,-4704)
 position(s,s.enemy,6022,-4321);position(s,s.creep,5965,-4412)
 local flag=s.unit(0);flag.hero=false;flag.hp=190;flag.maxhp=550
 function flag:GetActualIncomingDamage(raw,kind)return kind==s.env.DAMAGE_TYPE_MAGICAL and 115 or raw end
 position(s,flag,6009,-4469);s.wave={s.creep,flag}
 local result,why=pick(s,190);assert(result==s.enemy,why)
end)
test('R410 nonlethal secondary 140 to 15 should not offer a deny',function()
 local s=shockScene();denied(s,'spill-deny-race',125)
end)
test('R410 ordinary final admission cannot bypass the direction guard',function()
 local s=shockScene()
 local ok,why=s.j.CanCommitOpeningSpell(s.bot,s.q,s.enemy,125)
 assert(not ok and why=='spill-deny-race')
 s.module.SkillsComplement();assert(#s.actions==0)
end)
for _,q in ipairs({{408,249,2,190},{409,184,1,125}})do
 test('R'..q[1]..' second hero can deny the resulting 59 HP',function()
  local s=shockScene();s.creep.hp=q[2];s.q.level=q[3];s.enemy.damage=40
  local other=s.unit(520);other.damage=65;other.range=600;s.nearby={s.enemy,other}
  denied(s,'spill-deny-race',q[4])
 end)
end
test('R410 teammate outside the first possible hit does not block protection',function()
 local s=shockScene();s.ally.x=310
 function s.ally:GetLastAttackTime()return s.env.GameTime()end
 denied(s,'spill-deny-race',125)
end)
test('visible inbound damage can create the deny before cast point',function()
 local s=shockScene();s.creep.hp=207
 local source=s.unit(310);source.damage=50;source.team=2;source.hero=false
 s.creep.projectiles={{is_attack=true,caster=source,location=s.env.Vector(350,0,0)}}
 denied(s,'spill-deny-race',125)
end)
test('prefer the other hero if its cone is safe',function()
 local s=shockScene();local other=s.unit(-420);s.nearby={s.enemy,other};s.enemy.hp=600
 assert(pick(s,125)==other)
end)
for _,case in ipairs({
 {'ready core',function(s)s.ally.x=300 end},
 {'own earlier swing',function(s)s.bot.GetLastAttackTime=function()return 0 end;s.bot.GetAttackProjectileSpeed=function()return 3000 end;s.enemy.GetAttackPoint=function()return .55 end end},
 {'denier on cooldown',function(s)s.enemy.GetLastAttackTime=function()return s.env.GameTime()end end},
 {'out of reach',function(s)s.enemy.x=600;s.creep.x=320 end},
 {'enemy disarmed',function(s)s.enemy.IsDisarmed=function()return true end end},
 {'enemy casting',function(s)s.enemy.casting=true end},
 {'hidden second actor',function(s)local other=s.unit(350);other.visible=false;other.GetAttackDamage=function()error('fog')end;s.enemy.damage=10;s.nearby={s.enemy,other}end},
 {'behind caster',function(s)s.creep.x=-360;s.enemy.range=960 end},
 {'off axis',function(s)s.creep.GetLocation=function()return s.env.Vector(390,300,0)end;s.enemy.range=600 end},
 {'beyond end radius',function(s)s.creep.x=905;s.enemy.range=600 end},
 {'one target',function(s)s.q.special={targets=1}end},
 {'no geometry',function(s)s.q.special={end_distance=0}end},
 {'no spill',function(s)s.raw=0 end},
 {'not in deny band',function(s)s.creep.hp=480 end},
 {'enemy needs another attack',function(s)s.creep.hp=224 end},
 {'direct kill on wave',function(s)s.creep.hp=110 end},
 {'immune creep',function(s)s.creep.IsMagicImmune=function()return true end end},
 {'attack immune creep',function(s)s.creep.IsAttackImmune=function()return true end end},
 {'invisible creep',function(s)s.creep.visible=false;s.creep.GetHealth=function()error('fog')end;local c=s.unit(330);c.hero=false;s.wave={s.creep,c}end},
 {'also secures another creep',function(s)local c=s.unit(440);c.hero=false;c.hp=115;s.wave={s.creep,c}end},
})do
 test('ordinary Shock still available: '..case[1],function()
  local s=shockScene();case[2](s);local result,why=pick(s,s.raw or 125);assert(result==s.enemy,why)
 end)
end
for _,purpose in ipairs({'kill','interrupt','escape'})do
 test('preserve '..purpose..' with a possible deny',function()
  local s=shockScene();assert(s.j.CanCommitOpeningSpell(s.bot,s.q,s.enemy,125,purpose))
 end)
end

-- R411. Hold the ranged creep at its two matching snapshots. The
-- primary aim at the vote is projected onto the observed cast range.
local function endScene(x,y)
 local s=shockScene();s.creep.x=x;s.creep.hp=300;s.creep.maxhp=300
 position(s,s.creep,x,y or 0)
 s.enemy.x=593.6;s.enemy.range=600;s.enemy.damage=70
 s.q.level=3
 return s
end
for _,row in ipairs({{620,0},{744,0},{825,65},{886,10},{900,0},{780,239}})do
 test('terminal disk contest '..row[1],function()
  denied(endScene(row[1],row[2]),'spill-deny-race',255)
 end)
end
for _,row in ipairs({{901,0},{780,241},{882,180}})do
 test('outside terminal disk '..row[1],function()
  local s=endScene(row[1],row[2]);assert(pick(s,255)==s.enemy)
 end)
end
test('R411 448.2 Warlock covers the ranged creep behind the primary',function()
 local s=endScene(6304,-3797)
 position(s,s.bot,6261,-4625);position(s,s.enemy,6261,-4031.4)
 position(s,s.ally,6283,-4214);s.enemy.range=150
 local w=s.unit(0);position(s,w,6447,-3799);w.range=600;w.damage=70;s.nearby={s.enemy,w}
 local ok,why=s.j.CanCommitOpeningSpell(s.bot,s.q,s.enemy,255,nil)
 assert(not ok and why=='spill-deny-race',why)
end)
test('central creep secured even with a risky far creep',function()
 local s=endScene(825);local other=s.unit(340);other.hero=false;other.hp=220
 s.wave={s.creep,other};assert(pick(s,255)==s.enemy)
end)
test('uncertain terminal kill cannot waive the central deny',function()
 local s=endScene(825);s.creep.hp=220;local other=s.unit(400);other.hero=false;other.hp=300
 s.wave={s.creep,other};denied(s,'spill-deny-race',255)
end)
test('two heroes but no deny available still allow pressure',function()
 local s=endScene(825);s.creep.hp=500;s.creep.maxhp=550
 local w=s.unit(530);s.nearby={s.enemy,w}
 assert(pick(s,255)~=nil)
end)
test('no extension of primary cast range',function()
 local s=endScene(825);s.enemy.x=605;assert(pick(s,255)==nil)
end)
test('defensive shock can still cover a retreat',function()
 local s=endScene(825);assert(s.j.CanCommitOpeningSpell(s.bot,s.q,s.enemy,255,'escape'))
end)
for _,err in ipairs(errors)do io.stderr:write(err,'\n')end
assert(#errors==0,tostring(#errors)..' lane-poke failures')
print('PASS R300 lane-poke admission: '..passed..' behavior checks')
