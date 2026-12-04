-- Real production adapter + model, including the original nonhero estimator.
-- Budgets are explicit fixtures, not invented R183 replay observations.
-- No git/history, network, Java, build, or live client is needed.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a');f:close();return s
end
local function section(text,first,last)
    local a=assert(text:find(first,1,true),'missing production start '..first)
    local b=assert(text:find(last,a,true),'missing production end '..last)
    return text:sub(a,b-1)
end
local jsrc=read('bots/FunLib/jmz_func.lua')
local existing=read('tests/test_lane_creep_position_trace.lua')
local stop=assert(existing:find("run('last-seen veto",1,true))
local base=assert(loadstring(existing:sub(1,stop-1)..'\nreturn fixture'))()
local model=assert(loadfile('bots/FunLib/lane_creep_approach.lua'))()
local nonhero=section(jsrc,'local function GetNonHeroDamageAt(', '-- SUPPORT-ADVANCE owns qualification')
local units=section(jsrc,'local function SupportAdvanceUnits(', 'local function SupportUnitSignature(')
local periodic=section(jsrc,'local teleportPeriodicDamage = {', 'function J.CanStartTeleportHere(')
local adapter=section(jsrc,'local laneCreepApproachPurposes=', 'function J.GetLaningCreepPosition(')
local pending=section(jsrc,'function J.HasPendingLaningLastHit(', 'function J.HoldLaningAttack(')
local finishing=section(jsrc,'local function LaneAttackDamage(', 'function J.IssueLaningAttack(')
local projectile=section(jsrc,'function J.GetCreepAttackProjectileWillRealDamage(', 'function J.GetAttackProjectileDamageByRange(')
local vectorTowards=section(jsrc,'function J.VectorTowards(', 'function J.VectorAway(')
local laneSource=read('bots/mode_laning_generic.lua')
local actualMove=section(laneSource,'local function LaneCreepApproachEnabled(', 'local function TryBlockedSideLaneReplan(')
local count,failures=0,{}
local function check(value,why) count=count+1;assert(value,why) end
local function run(name,fn)
    local ok,err=pcall(fn)
    if not ok then failures[#failures+1]=name..': '..tostring(err) end
end
local function has(list,value)
    for _,x in ipairs(list or {}) do if x==value then return true end end
    return false
end
local function fixture()
    local s=base(false)
    local originalUnit=s.unit
    local function unit(id,x,y)
        local u=originalUnit(tostring(id),x,y);u.id=id;u.mods={}
        function u:CanBeSeen() return self.hidden~=true end
        function u:IsAlive() return self.dead~=true end
        function u:IsDisarmed() return self.disarmed==true end
        function u:IsRooted() return self.rooted==true end
        function u:IsChanneling() return self.channeling==true end
        function u:IsUsingAbility() return self.using==true end
        function u:IsCastingAbility() return self.casting==true end
        function u:IsCreep() return self.creep==true end
        function u:HasModifier(name) return self.mods[name]==true end
        function u:GetPlayerID() return self.id end
        function u:GetTeam() return self.team or 3 end
        function u:GetAttackTarget() return self.target end
        function u:GetLastAttackTime() return self.lastAttack or -100 end
        function u:GetSecondsPerAttack() return self.period or 1.5 end
        function u:GetAttackPoint() return self.attackPoint or .3 end
        function u:GetAttackDamage() return self.damage or 50 end
        function u:GetAttackProjectileSpeed() return self.projectileSpeed or 0 end
        function u:GetIncomingTrackingProjectiles() return self.projectiles or {} end
        function u:GetCurrentActionType() return self.action or 1 end
        function u:GetActiveMode() return self.mode or 1 end
        function u:GetExtrapolatedLocation() return self.extrapolated or self.loc end
        function u:GetActualIncomingDamage(value) return value end
        function u:GetNearbyTowers() return s.towers end
        function u:GetNearbyNeutralCreeps() return s.neutrals end
        return u
    end
    s.unit=unit;s.bot=unit(0,0,0);s.bot.team=2
    s.creep=unit('target-A',400,0);s.creep.creep=true;s.creep.name='npc_dota_creep_badguys_melee'
    s.creeps={s.creep};s.allied={unit('ally-A',40,0),unit('ally-B',80,0)}
    s.enemies={unit(7,285,500),unit(8,285,-500)}
    s.towers={};s.neutrals={};s.nonheroes={};s.recentIDs={7};s.projectileDamage=0
    s.harm=20;s.control=false;s.phase=true;s.orders={};s.enumerations=0;s.loads=0
    s.j.Customize.TestSideLaneCreepApproach=true
    s.j.IsInLaningPhase=function() return s.phase end
    s.j.IsDisabled=function(u) return u.disabled==true end
    s.j.IsAttacking=function(u) return u.attacking==true end
    s.j.GetAttackRangeToTarget=dofile('bots/FunLib/attack_timing.lua').Reach
    s.j.GetLaningAttackDamage=function(u) return u:GetAttackDamage() end
    s.j.CanSupportTakeLaneLastHit=function()
        s.ownerQueries=(s.ownerQueries or 0)+1;return s.ownerAllowed~=false
    end
    s.j.IsSiegeSummon=function(name)
        return name=='npc_dota_wraith_king_skeleton_warrior' or name=='npc_dota_shadow_shaman_ward_1'
    end
    s.j.GetLastSeenEnemiesNearLoc=function()
        s.calls.seen=s.calls.seen+1;return s.recentIDs
    end
    s.j.GetCreepAttackProjectileWillRealDamage=function()
        s.projectileQueries=(s.projectileQueries or 0)+1
        return s.projectileDamage
    end
    s.j.GetVisibleThreatAt=function(_,visible,at,seconds,_,_,breakdown)
        s.calls.threat=s.calls.threat+1;s.lastVisible=visible;s.lastThreatPoint=at;s.lastSeconds=seconds
        if s.heroError then error('fixture hero estimator unavailable') end
        for _,u in ipairs(visible) do
            assert(u:CanBeSeen(),'hidden hero must not enter the hero estimator')
            if breakdown then breakdown[u]={damage=s.harm,control=s.control} end
        end
        if s.heroMissing then return nil,nil,nil end
        return s.harmAt and s.harmAt(at) or s.harm,s.control,#visible
    end
    s.env.GameTime=function() return s.now end
    s.env.BOT_MODE_LANING=1;s.env.BOT_ACTION_TYPE_MOVE_TO=2
    s.env.DAMAGE_TYPE_PHYSICAL=1;s.env.UNIT_LIST_ENEMY_CREEPS=99
    s.env.GetUnitList=function()
        s.enumerations=s.enumerations+1;return s.nonheroes
    end
    s.env.GetHeightLevel=function(point) return s.badHeight and point.x>0 and 1 or 0 end
    s.env.VisibleThreat={ControlCue=function(_,enemy)
        s.cueQueries=(s.cueQueries or 0)+1
        assert(enemy:CanBeSeen(),'hidden hero must not enter the control cue reader')
        return s.cue
    end}
    local oldRequire=s.env.require
    s.env.require=function(path)
        if path=='bots/FunLib/lane_creep_approach' then s.loads=s.loads+1;return model end
        return oldRequire(path)
    end
    setfenv(assert(loadstring(nonhero..'\n'..units..'\n'..periodic..'\n'..finishing..'\n'..adapter..'\n'..pending)),s.env)()
    function s:qualify(point,purpose,target)
        return self.j.QualifyLaneCreepApproach(self.bot,self.lane,target or self.creep,
            point,self.tower,self.enemies,purpose or 'lane-last-hit')
    end
    function s:get(purpose)
        return self.j.GetLaningCreepPosition(self.bot,self.lane,self.creeps,self.tower,
            self.enemies,self.approaching,purpose or 'lane-last-hit')
    end
    s.bot.Action_MoveToLocation=function(_,p) s.bot.action=2;s.orders[#s.orders+1]={'move',p} end
    s.bot.Action_AttackUnit=function(_,u) s.orders[#s.orders+1]={'attack',u} end
    return s
end
local function point(s,x,y) return s.env.Vector(x,y,0) end
local function noOrders(s) check(#s.orders==0,'qualification/Get must not create a second Move or Attack executor') end
local function acyclic(value,active)
    if type(value)~='table' or value.GetLocation then return true end
    active=active or {};if active[value] then return false end;active[value]=true
    for _,v in pairs(value) do if not acyclic(v,active) then return false end end
    active[value]=nil;return true
end

run('actual old visible-plus-LastSeen gate compared with real new adapter',function()
    local s=fixture()
    local old=s.j.GetLaningCreepPosition(s.bot,s.lane,s.creeps,nil,s.enemies,true)
    check(old==nil and s.calls.seen==1 and s.calls.threat==0,'the actual retained legacy body must reproduce the old pre-budget veto')
    local p,d=s:get()
    check(p and d.allow and d.kind=='step' and p==d.point and d.target==s.creep,'same visible recent-ID fixture gets a typed exact approved point')
    check(p.x==285 and p.y==0,'the normal original hold remains the selected point')
    check(has(d.evaluated.visibleIDs,7) and has(d.evaluated.visibleIDs,8),'currently visible hero identities are actually recorded')
    for _,sample in ipairs(d.evaluated.path) do
        check(sample.heroEvaluated and sample.heroDamage==20 and sample.nonheroEvaluated and sample.projectileEvaluated,'nonzero hero budget and real nonhero/projectile evaluations must be complete')
        check(has(sample.recentIDs,7) and #sample.unmatchedIDs==0,'a visible ID is matched instead of globally erasing LastSeen')
    end
    noOrders(s)
end)
run('recent unseen ID and hidden hero stay conservative',function()
    local s=fixture();s.recentIDs={7,9}
    local hidden=s.unit(9,300,0);hidden.hidden=true
    hidden.GetLocation=function() error('forbidden hidden position read') end
    hidden.GetPlayerID=function() error('forbidden hidden state read') end
    s.enemies[#s.enemies+1]=hidden
    local d=s:qualify(point(s,285,0))
    check(not d.allow and d.reason=='recent-unseen-enemy','unmatched recent9 cannot be made safe by visible7')
    check(has(d.evaluated.path[1].unmatchedIDs,9) and s.calls.threat==0,'first recent veto remains real evidence before hero budgets')
    noOrders(s)
end)
run('first blocked or unknown sample keeps its real first reason',function()
    for _,why in ipairs({'blocked','unknown','height'}) do
        local s=fixture()
        if why=='blocked' then s.blockedAt=function() return true end end
        if why=='unknown' then s.unknownAt=function() return true end end
        if why=='height' then s.badHeight=true end
        local d=s:qualify(point(s,285,0))
        check(not d.allow and d.reason=='unobserved-or-blocked-path','first '..why..' sample must not be overwritten by generic path-length failure')
        check(#d.evaluated.path==1 and not d.evaluated.path[1].heroEvaluated,'first unavailable path stops before risk budgets')
        if why=='blocked' then check(s.calls.visible==0,'visibility is not queried after an impassable sample') end
        noOrders(s)
    end
end)
run('actual hero damage, paired control and direct cue remain vetoes',function()
    for _,kind in ipairs({'damage','paired','cue'}) do
        local s=fixture()
        if kind=='damage' then s.harm=220 end
        if kind=='paired' then s.harm=140;s.control=true end
        if kind=='cue' then s.cue='windup';s.harm=20 end
        local d=s:qualify(point(s,285,0))
        check(not d.allow,kind..' cannot be silently filtered together with the visible LastSeen ID')
        check(d.reason==({damage='damage-budget',paired='paired-control-budget',cue='visible-control-cue'})[kind],kind..' retains its actual risk reason')
        check(d.evaluated.path[1].heroDamage>0,'these are nonzero risk oracles, not a zero-harm stub')
        noOrders(s)
    end
end)
run('real focused creep and visible summon damage remain in budgets',function()
    for _,name in ipairs({'npc_dota_creep_badguys_ranged','npc_dota_wraith_king_skeleton_warrior','npc_dota_shadow_shaman_ward_1'}) do
        local s=fixture();local u=s.unit('damage-source',285,0)
        u.name=name;u.range=500;u.damage=120;u.period=.5;u.attackPoint=.1
        u.target=s.bot;s.nonheroes={u}
        local d=s:qualify(point(s,285,0))
        check(not d.allow and d.reason=='damage-budget','real nonhero estimator must veto '..name)
        check(d.evaluated.path[1].nonheroEvaluated and d.evaluated.path[1].nonheroDamage>=360,'actual attack period/windup yield nonzero accumulated damage')
        noOrders(s)
    end
end)
run('hidden summon is never inspected as a visible threat',function()
    local s=fixture();local u=s.unit('hidden-summon',285,0);u.hidden=true
    u.GetLocation=function() error('forbidden hidden summon position read') end
    u.GetAttackRange=function() error('forbidden hidden summon combat read') end
    s.nonheroes={u}
    local d=s:qualify(point(s,285,0))
    check(d.allow and d.evaluated.path[1].nonheroDamage==0,'a hidden handle cannot leak damage or position into the budget')
    noOrders(s)
end)
run('in-flight damage aggregates and same-clock changes re-evaluate',function()
    local s=fixture();s.projectileDamage=20
    local d=s:qualify(point(s,285,0));check(d.allow,'known small projectile plus nonzero hero damage remains safe')
    s.projectileDamage=210
    local second=s:qualify(point(s,285,0))
    check(not second.allow and second.reason=='damage-budget','same-clock new projectile evidence must not inherit old approval')
    check(second.evaluated.path[1].projectileDamage==210,'projectile source is actually queried again')
    s.projectileDamage=0;s.harm=250
    check(not s:qualify(point(s,285,0)).allow,'same-clock hero budget change cannot reuse a pose-only permit')
    noOrders(s)
end)
run('missing or failing budget is unknown rather than zero',function()
    for _,kind in ipairs({'hero-missing','hero-error','projectile-missing'}) do
        local s=fixture()
        if kind=='hero-missing' then s.heroMissing=true end
        if kind=='hero-error' then s.heroError=true end
        if kind=='projectile-missing' then s.projectileDamage=nil end
        local d=s:qualify(point(s,285,0))
        check(not d.allow and d.reason=='damage-budget-unknown',kind..' must not become independent-safe')
        noOrders(s)
    end
end)
run('recognized ongoing effects cannot use an incomplete future budget',function()
    for _,name in ipairs({'modifier_warlock_fatal_bonds','modifier_warlock_golem_permanent_immolation_debuff',
        'modifier_sniper_shrapnel_slow','modifier_item_urn_damage','modifier_dragon_knight_corrosive_breath_dot'}) do
        local s=fixture();s.bot.mods[name]=true
        local d=s:qualify(point(s,285,0))
        check(not d.allow and d.reason=='ongoing-damage-unknown',name..' is observable incomplete coverage, not zero danger')
        check(s.calls.threat==0,'known incomplete ongoing coverage is not masked by an API zero')
        noOrders(s)
    end
    local s=fixture();s.bot.mods.modifier_warlock_shadow_word=true
    check(s:qualify(point(s,285,0)).allow,'allied Shadow Word name alone must not prohibit safe work')
    s.recentHero=true
    check(s:qualify(point(s,285,0)).reason=='ongoing-damage-unknown','Shadow Word plus recent enemy damage stays conservative')
end)
run('necessary actions and actual pending attack are protected',function()
    for _,state in ipairs({'channeling','using','casting'}) do
        local s=fixture();s.bot[state]=true
        local p,d=s:get()
        check(not p and d.kind=='protected' and not d.allow,'necessary '..state..' must not be replaced by creep approach')
        check(s.enumerations==0 and s.calls.threat==0,'protected action does not create fresh approach planning')
        noOrders(s)
    end
    local s=fixture();s.creep.loc=point(s,100,0);s.bot.target=s.creep
    s.bot.ohaLaningAttackTarget=s.creep;s.bot.ohaLaningAttackPreviousShot=s.bot:GetLastAttackTime()
    s.bot.ohaLaningAttackOrderedAt=s.now-.05;s.bot.ohaLaningAttackUntil=s.now+.2
    dofile('tests/helpers/action_owner.lua')(s.env,s.j)
    s.bot.ohaLaningAttackOrder=s.j.IssueOwnedAction(s.bot,'fixture-last-hit','Action_AttackUnit',s.creep,true)
    check(#s.orders==1 and s.orders[1][1]=='attack','protection fixture contains a real submitted attack')
    s.orders={} -- The following qualification queries must issue no actions.
    check(s.j.HasPendingLaningLastHit(s.bot),'real production pending predicate is actually satisfied')
    local p,d=s:get();check(not p and d.kind=='protected','actual pending attack keeps its original ownership')
    s.bot.ohaLaningAttackUntil=s.now-.1;s.bot.attacking=true
    p,d=s:get();check(not p and d.reason=='unreleased-lane-attack','an actual selected unreleased in-range attack remains protected after receipt timeout')
    s.bot.lastAttack=s.bot:GetLastAttackTime()+.01
    p,d=s:get();check(p and d.allow,'a released attack is not blocked for the whole remaining attack cooldown')
    noOrders(s)
end)
run('setup does not reserve the core last hit or dispatch an attack',function()
    local s=fixture();s.core=false;s.bot.range=580;s.creep.loc=point(s,650,0)
    s.partner=s.unit('core-partner',100,0);s.ownerAllowed=false
    local p,d=s:get('lane-setup')
    check(p and d.allow,'core ownership of the next last hit must not prohibit safe auxiliary positioning')
    check((s.ownerQueries or 0)==0,'setup is not a last-hit ownership request')
    p,d=s:get('lane-last-hit')
    check(not p and not d.allow and d.reason=='core-resource-owned','actual last-hit purpose retains core resource ownership')
    check(s.ownerQueries==1,'actual last-hit request consults its existing ownership rule')
    noOrders(s)
end)
run('scope and default-off retain the actual legacy branch',function()
    for _,kind in ipairs({'off','mid','pre-horn','phase-ended','other-purpose'}) do
        local s=fixture();local purpose='lane-last-hit'
        if kind=='off' then s.j.Customize.TestSideLaneCreepApproach=false end
        if kind=='mid' then s.lane=2 end
        if kind=='pre-horn' then s.now=-.1 end
        if kind=='phase-ended' then s.phase=false end
        if kind=='other-purpose' then purpose='farm' end
        check(not s.j.UsesSideLaneCreepApproach(s.bot,s.lane,purpose),kind..' does not opt into the new purpose owner')
        local p=s:get(purpose)
        check(not p and s.loads==0 and s.enumerations==0 and s.calls.threat==0,kind..' retains the real old LastSeen nil without new risk/model reads')
        noOrders(s)
    end
end)
run('all creep purposes require an actual visible target',function()
    for _,purpose in ipairs({'lane-last-hit','lane-setup','lane-fallback','lane-lateral','lane-reposition','lane-replan'}) do
        local s=fixture()
        local d=s.j.QualifyLaneCreepApproach(s.bot,s.lane,nil,point(s,140,0),nil,s.enemies,purpose)
        check(not d.allow and d.reason=='target-invalid','requested point alone is not a real wave for '..purpose)
        s.creep.hidden=true
        d=s:qualify(point(s,140,0),purpose)
        check(not d.allow and d.reason=='target-invalid','hidden creep cannot authorize '..purpose)
        noOrders(s)
    end
end)
run('decision attempts remain finite data without self cycles',function()
    local s=fixture();s.recentIDs={7,9}
    local p,d=s:get()
    check(not p and d.attempts and #d.attempts>0,'declined candidates expose finite original attempted points')
    check(acyclic(d),'attempts must not contain their own final decision through a recursive back-reference')
    noOrders(s)
end)
run('a safe partial approach is stage rather than invented resource arrival',function()
    local s=fixture()
    local d=s:qualify(point(s,140,0),'lane-fallback')
    check(d.allow and d.kind=='stage','a bounded improving point still outside attack range is only staging')
    check(d.evaluated.remaining>s.bot:GetAttackRange(),'typed stage records that the resource remains out of range')
    local origin=s:qualify(s.bot:GetLocation(),'lane-fallback')
    check(not origin.allow and origin.reason=='no-resource-progress','origin with an out-of-range target must not masquerade as in-range')
    noOrders(s)
end)
run('crossing and arrival each retain their own nonzero budget',function()
    for _,bad in ipairs({'crossing','arrival'}) do
        local s=fixture();s.harmAt=function(p)
            return (bad=='crossing' and p.x<200 or bad=='arrival' and p.x>200) and 250 or 20
        end
        local d=s:qualify(point(s,285,0))
        check(not d.allow and d.reason=='damage-budget','unsafe '..bad..' is not hidden by a safe other endpoint')
        check(d.evaluated.path[bad=='crossing' and 1 or 2].heroDamage==250,'actual '..bad..' budget reaches the model')
        noOrders(s)
    end
end)
run('same-clock actor and nonhero state cannot borrow old approval',function()
    local s=fixture();s.harm=70
    check(s:qualify(point(s,285,0)).allow,'initial healthy nonzero-risk sample is allowed')
    s.bot.hp=200
    local d=s:qualify(point(s,285,0))
    check(not d.allow,'same-clock health loss forces a fresh decline')
    local b=fixture();local u=b.unit('ranged-creep',285,0)
    u.name='npc_dota_creep_badguys_ranged';u.range=500;u.damage=120;u.period=.5
    b.nonheroes={u}
    check(b:qualify(point(b,285,0)).allow,'a visible lane creep not focused on the actor is not treated as an already focused attack')
    u.target=b.bot
    d=b:qualify(point(b,285,0))
    check(not d.allow and d.evaluated.path[1].nonheroDamage>0,'same handle acquiring focus is re-evaluated, even with the frame handle cache')
    noOrders(s);noOrders(b)
end)
run('full action horizon is not shortened to certify a distant resource',function()
    local s=fixture();s.creep.loc=point(s,800,0)
    s.allied[1].loc=point(s,700,0);s.allied[2].loc=point(s,720,0)
    local d=s:qualify(point(s,511,0))
    check(not d.allow and d.reason=='full-action-horizon','511 at300 speed plus.8 exceeds the original2.5 complete-action budget')
    check(s.calls.threat==0,'unsupported horizon is not certified by a truncated positive risk sample')
    noOrders(s)
end)
run('lateral staging keeps the original screen and no-control restriction',function()
    local s=fixture();local p=point(s,205,145)
    local d=s:qualify(p,'lane-lateral')
    check(d.allow and d.kind=='stage','original short screened lateral geometry can stage with nonzero low damage')
    s.control=true
    d=s:qualify(p,'lane-lateral')
    check(not d.allow and d.reason=='lateral-control','low budget cannot erase the old lateral no-control gate')
    s.control=false;s.allied={}
    d=s:qualify(p,'lane-lateral')
    check(not d.allow,'missing the actual creep screen cannot authorize a lateral step')
    noOrders(s)
end)
run('pressure-rear requires real pressure and is stage rather than a last hit',function()
    local s=fixture();local rear=point(s,-250,0)
    local d=s:qualify(rear,'lane-setup')
    check(not d.allow and d.reason=='no-resource-progress','an arbitrary retreat point cannot be called resource progress without actual pressure')
    s.enemies[1].loc=point(s,285,400);s.enemies[2].loc=point(s,285,-400)
    s.harmAt=function(p) return p.x>0 and 250 or 20 end
    s.approaching=false
    local p,decision=s:get('lane-setup')
    check(p and decision.allow and decision.kind=='stage' and decision.candidateSource=='pressure-rear','real forward danger and original pressure geometry can choose the actual safer rear')
    check(p.x==-250 and acyclic(decision),'the chosen original rear and attempts remain finite, with no fake resource arrival')
    noOrders(s)
end)
run('reposition retains its old eight-percent and no-control final budget',function()
    local s=fixture();local p=point(s,205,145)
    check(s:qualify(p,'lane-reposition').allow,'initial original reposition is qualified with a nonzero small budget')
    s.harm=100
    local d=s:qualify(p,'lane-reposition')
    check(not d.allow,'same-clock risk100 exceeds the original8percent reposition ceiling despite being below general24percent')
    s.harm=20;s.control=true
    d=s:qualify(p,'lane-reposition')
    check(not d.allow,'any observed control retains the original reposition rejection')
    noOrders(s)
end)
run('real in-flight attack estimator cannot be bypassed by visible matching',function()
    local s=fixture()
    -- Same existing estimator and physical damage helper as production.
    setfenv(assert(loadstring(finishing..'\n'..projectile)),s.env)()
    local caster=s.enemies[1];caster.damage=220;caster.projectileSpeed=1000
    s.bot.projectiles={{caster=caster,is_attack=true,location=point(s,100,0)}}
    local d=s:qualify(point(s,285,0))
    check(not d.allow and d.reason=='damage-budget','real visible attack projectile plus nonzero hero damage exceeds budget')
    check(d.evaluated.path[1].projectileEvaluated and d.evaluated.path[1].projectileDamage==220,'real original projectile estimator actually supplies220')
    noOrders(s)
end)
run('unknown hostile projectiles cannot become trusted zero damage',function()
    for _,kind in ipairs({'missing-caster','hidden-caster','hostile-spell','friendly-spell'}) do
        local s=fixture();local caster=s.unit(9,100,0)
        local shot={caster=caster,is_attack=false,location=point(s,100,0)}
        if kind=='missing-caster' then shot.caster=nil end
        if kind=='hidden-caster' then
            caster.hidden=true;shot.is_attack=true
            caster.GetTeam=function() error('forbidden hidden caster team read') end
            caster.GetLocation=function() error('forbidden hidden caster position read') end
        end
        if kind=='friendly-spell' then caster.team=2 end
        s.bot.projectiles={shot}
        local d=s:qualify(point(s,285,0))
        if kind=='friendly-spell' then
            check(d.allow,'a publicly seen friendly spell is not hostile damage coverage unknown')
        else
            check(not d.allow and d.reason=='projectile-coverage-unknown',kind..' cannot be hidden by the attack-only projectile estimator')
        end
        noOrders(s)
    end
end)
run('untracked actual lethal creep windup keeps the old finishing protection',function()
    local s=fixture();s.creep.loc=point(s,100,0);s.creep.hp=40
    s.bot.target=s.creep;s.bot.attacking=true
    check(not s.j.HasPendingLaningLastHit(s.bot),'this is not a synthetic pending receipt')
    check(s.j.IsFinishingLaningAttack(s.bot,s.creep),'real production finishing predicate sees the actual lethal creep attack')
    local p,d=s:get()
    check(not p and d.kind=='protected' and d.reason=='necessary-creep-windup','untracked necessary creep attack must not be replaced with new staging')
    noOrders(s)
end)
run('replan keeps its own original geometry rather than reposition distance',function()
    local s=fixture();s.creep.loc=point(s,1300,0);s.allied={}
    local p=point(s,340,145)
    local d=s:qualify(p,'lane-replan')
    check(d.allow and d.kind=='stage','original340/145 replan remains valid at1300 without inventing ordinary GetPoint screen requirements')
    check(not s:qualify(p,'lane-reposition').allow,'reposition cannot borrow replan1400 target range')
    check(not s:qualify(p,'lane-last-hit').allow,'ordinary last-hit approach keeps its original1200 distance boundary')
    check(not s:qualify(point(s,340,200),'lane-replan').allow,'a random lateral angle is not one of the original replan candidates')
    s.creep.loc=point(s,1401,0)
    check(not s:qualify(p,'lane-replan').allow,'replan does not extend beyond its old1400 target boundary')
    s.creep.loc=point(s,1300,0);s.harm=100
    check(not s:qualify(p,'lane-replan').allow,'replan preserves its old8percent ceiling after initial qualification')
    s.harm=20;s.control=true
    check(not s:qualify(p,'lane-replan').allow,'replan retains its original no-control budget')
    noOrders(s)
end)
run('fallback preserves the original legal clipped point outside tower buffer',function()
    local s=fixture();s.tower=s.unit('side-T1',943,0);s.tower.building=true;s.tower.range=700
    local p=point(s,110,0)
    local d=s:qualify(p,'lane-fallback')
    check(d.allow and d.kind=='stage' and d.point==p,'the original tower-distance833 clip remains the exact approved point')
    check(d.evaluated.towerBoundary==800 and d.evaluated.towerSegmentClear==true,'fallback uses original attack700+buffer100 rather than blanket850')
    check(not s:qualify(p,'lane-last-hit').allow,'a fallback clip cannot silently weaken the ordinary resource approach850 boundary')
    d=s:qualify(point(s,144,0),'lane-fallback')
    check(not d.allow and d.reason=='tower-segment-crossing','point799 from the tower crosses its actual800 buffer')
    s.tower.range=0
    check(s:qualify(p,'lane-fallback').reason=='tower-range-unknown','unobserved tower range cannot be certified by the fallback exception')
    noOrders(s)
end)
run('whole tower chord catches an entry missed by half and end samples',function()
    local s=fixture();s.creep.loc=point(s,650,0)
    s.tower=s.unit('side-T1',125,795);s.tower.building=true;s.tower.range=700
    local p=point(s,500,0)
    local function dist(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
    check(dist(s.bot:GetLocation(),s.tower.loc)>800 and dist(point(s,250,0),s.tower.loc)>800 and dist(p,s.tower.loc)>800,
        'origin, midpoint and endpoint are all outside the original800 radius')
    check(dist(point(s,125,0),s.tower.loc)<800,'a real early segment point enters the circle before the midpoint')
    local d=s:qualify(p,'lane-fallback')
    check(not d.allow and d.reason=='tower-segment-crossing' and d.evaluated.towerSegmentClear==false,
        'whole straight segment rejects the quarter-path entry rather than relying on two samples')
    check(s.calls.threat==0,'known tower intersection is rejected before fabricating a harmless sample budget')
    noOrders(s)
end)
run('missing public recent observation is not the same as an empty list',function()
    for _,kind in ipairs({'missing','error'}) do
        local s=fixture();s.j.GetLastSeenEnemiesNearLoc=function()
            if kind=='error' then error('fixture public recent observation unavailable') end
        end
        local d=s:qualify(point(s,285,0))
        check(not d.allow and d.reason=='recent-observation-unknown',kind..' recent data cannot be converted into clear unmatchedIDs')
        check(d.evaluated.path[1].recentEvaluated==false and s.calls.threat==0,'unknown first observation stops before the damage oracle')
        noOrders(s)
    end
end)
local function actualReplan()
    local s=fixture();s.creep.loc=point(s,1300,0);s.allied={}
    local env=s.env;env.bot=s.bot;env.botAssignedLane=s.lane;env.nInRangeEnemy=s.enemies
    s.issue=setfenv(assert(loadstring(actualMove..'\nreturn IssueQualifiedLaneCreepMove')),env)()
    s.native=point(s,340,145)
    assert(s.issue(s.native,s.creep,nil,s.enemies,'lane-replan'),'initial actual original replan must issue')
    local order=assert(s.bot.ohaLaneCreepApproachLastOrder,'actual Move must mint its own order')
    assert(order.nativePoint==s.native and order.target==s.creep and #s.orders==1,'fixture must use the real post-Move original references')
    s.now=s.now+.5;s.bot.loc=point(s,170,72.5)
    return s,order
end
local function continue(s,order,target,p,purpose)
    return s.j.QualifyLaneCreepApproach(s.bot,s.lane,target or s.creep,p or s.native,
        nil,s.enemies,purpose or 'lane-replan',order)
end
run('actual half-step can continue without reissuing or extending its lease',function()
    local s,order=actualReplan();local expires,issued=order.expires,order.issuedAt
    local d=continue(s,order)
    check(d.allow and d.kind=='stage','actual safe half-move keeps its original replan geometry')
    check(d.evaluated.continuation and d.evaluated.continuation.geometryOrigin==order.origin,'only the actual original geometry is inherited')
    check(d.origin.x==170 and d.origin.y==72.5 and d.evaluated.path[1].point.x>170,'risk path starts at the fresh current half-step pose')
    check(order.expires==expires and order.issuedAt==issued and s.bot.ohaLaneCreepApproachLastOrder==order,'continuation query cannot renew or replace the real lease')
    check(#s.orders==1,'continuation qualification does not issue another Move')
    local issuedAgain=s.issue(s.native,s.creep,nil,s.enemies,'lane-replan')
    check(not issuedAgain and #s.orders==1 and order.expires==expires,'new Issue never borrows the old geometry continuation exception')
end)
run('continuation inherits geometry while danger and target progress stay fresh',function()
    local s,order=actualReplan();local expires=order.expires
    check(continue(s,order).allow,'actual initially safe continuation exists')
    s.harm=100
    local d=continue(s,order)
    check(not d.allow and d.reason=='reposition-budget','same-clock new damage exceeds old8percent and revokes continuation')
    s.harm=20;s.control=true
    check(not continue(s,order).allow,'same-clock new control cannot inherit old no-control approval')
    s.control=false;s.unknownAt=function() return true end
    check(not continue(s,order).allow,'current unknown path cannot borrow its original visibility')
    s.unknownAt=nil;s.creep.loc=point(s,0,0)
    d=continue(s,order)
    check(not d.allow and d.reason=='no-resource-progress','actual target movement is checked fresh rather than using the old wave as current progress')
    check(order.waveSnapshot.x==1300 and order.expires==expires and #s.orders==1,'snapshot remains immutable and no rejection mints a new deadline or Move')
end)
run('expired or forged continuation cannot acquire the original exception',function()
    for _,kind in ipairs({'copied-order','copied-point','new-target','other-purpose','expired','not-moving','other-mode'}) do
        local s,order=actualReplan();local supplied,target,p,purpose=order,s.creep,s.native,'lane-replan'
        if kind=='copied-order' then supplied={};for key,value in pairs(order) do supplied[key]=value end end
        if kind=='copied-point' then p=point(s,s.native.x,s.native.y) end
        if kind=='new-target' then target=s.unit('new-target',1300,0);target.creep=true end
        if kind=='other-purpose' then purpose='lane-reposition' end
        if kind=='expired' then s.now=order.expires end
        if kind=='not-moving' then s.bot.action=1 end
        if kind=='other-mode' then s.bot.mode=4 end
        local d=continue(s,supplied,target,p,purpose)
        check(not d.allow and d.reason=='continuation-invalid',kind..' is not the actual live original Move')
        check(#s.orders==1 and s.bot.ohaLaneCreepApproachLastOrder==order,kind..' query cannot manufacture an action or replace owner evidence')
    end
end)

-- Synthetic Z metadata, not a reconstruction of R184's unrecorded point Z.
-- Install the actual 3D production helper so an XY-only fixture stub cannot
-- conceal its difference from the planar movement route under test.
local function nativeVector3D(x,y,z)
    local result=newproxy(true);local mt=getmetatable(result)
    mt.__index={x=x,y=y,z=z}
    mt.__index.Normalized=function(u)
        local uz=u.z or 0;local norm=math.sqrt(u.x*u.x+u.y*u.y+uz*uz)
        return norm==0 and nativeVector3D(0,0,0) or nativeVector3D(u.x/norm,u.y/norm,uz/norm)
    end
    mt.__add=function(a,b) return nativeVector3D(a.x+b.x,a.y+b.y,(a.z or 0)+(b.z or 0)) end
    mt.__sub=function(a,b) return nativeVector3D(a.x-b.x,a.y-b.y,(a.z or 0)-(b.z or 0)) end
    mt.__mul=function(a,b)
        if type(a)=='number' then return nativeVector3D(a*b.x,a*b.y,a*(b.z or 0)) end
        return nativeVector3D(a.x*b,a.y*b,(a.z or 0)*b)
    end
    mt.__div=function(a,b) return nativeVector3D(a.x/b,a.y/b,(a.z or 0)/b) end
    return result
end
local function planarScene(z,endpointZ)
    local s=fixture();s.env.Vector=nativeVector3D
    s.bot.loc=nativeVector3D(0,0,z);s.creep.loc=nativeVector3D(650,0,z)
    s.endpoint=nativeVector3D(500,0,endpointZ)
    setfenv(assert(loadstring(vectorTowards)),s.env)()
    local actualHeight=s.env.GetHeightLevel
    s.env.GetHeightLevel=function(p)
        s.heightQueries=(s.heightQueries or 0)+1;return actualHeight(p)
    end
    local hidden=s.unit(9,250,0);hidden.hidden=true
    local function private() s.hiddenReads=(s.hiddenReads or 0)+1;error('forbidden hidden state read') end
    hidden.GetLocation,hidden.GetPlayerID,hidden.GetHealth=private,private,private
    s.enemies[#s.enemies+1]=hidden
    return s
end
local function realSceneIssue(s)
    s.env.bot=s.bot;s.env.botAssignedLane=s.lane;s.env.nInRangeEnemy=s.enemies
    return setfenv(assert(loadstring(actualMove..'\nreturn IssueQualifiedLaneCreepMove')),s.env)()
end
run('mixed native Z checks the actual XY half-route and keeps its endpoint reference',function()
    local s=planarScene(384,0)
    local old=s.j.VectorTowards(s.bot:GetLocation(),s.endpoint,250)
    check(type(old)=='userdata' and math.abs(old.x-198.2738703814)<0.000001,
        'actual unchanged 3D production helper reproduces the synthetic old displaced sample')
    local d=s:qualify(s.endpoint)
    check(d.allow and d.kind=='step','different native Z alone does not invalidate an otherwise covered planar route')
    local mid,last=d.evaluated.path[1],d.evaluated.path[2]
    check(type(mid.point)=='userdata' and mid.point.x==250 and mid.point.y==0 and mid.point.z==192,
        'actual intermediate point is the exact XY fraction with interpolated Z, not 3D normalized distance')
    check(d.point==s.endpoint and last.point==s.endpoint,'final sample and decision preserve the exact supplied native endpoint')
    check(math.abs(mid.seconds-(250/300+.8))<0.000001 and math.abs(last.seconds-(500/300+.8))<0.000001,
        'risk horizons still use the same actual planar movement distance')
    check(s.calls.passable==2 and s.calls.visible==2 and s.heightQueries==4 and s.calls.seen==2
        and s.calls.threat==2 and s.projectileQueries==2 and s.enumerations==1,
        'two original path queries and one visible nonhero enumeration remain unchanged')
    check(not s.hiddenReads and mid.heroDamage==20 and last.heroDamage==20,
        'nonzero hero budget and hidden-state guard are retained')
    noOrders(s)
    local issue=realSceneIssue(s)
    check(issue(s.endpoint,s.creep,nil,s.enemies,'lane-last-hit') and #s.orders==1 and s.orders[1][2]==s.endpoint,
        'the original single dispatcher executes the exact approved native endpoint')
end)
run('unknown or blocked true XY middle prevents the actual dispatcher from moving',function()
    for _,kind in ipairs({'unknown','blocked','height'}) do
        local s=planarScene(384,0)
        local function middle(p) return p.x>=240 and p.x<=260 end
        if kind=='unknown' then s.unknownAt=middle end
        if kind=='blocked' then s.blockedAt=middle end
        if kind=='height' then s.env.GetHeightLevel=function(p) return middle(p) and 1 or 0 end end
        local d=s:qualify(s.endpoint)
        check(not d.allow and d.reason=='unobserved-or-blocked-path',kind..' at the true XY middle cannot be skipped by native Z')
        check(#d.evaluated.path==1 and d.evaluated.path[1].point.x==250 and s.calls.threat==0,
            kind..' stops on the first real path sample before querying risk or the endpoint')
        local issue=realSceneIssue(s)
        check(not issue(s.endpoint,s.creep,nil,s.enemies,'lane-last-hit') and #s.orders==0,
            kind..' is rejected by the real executor rather than only an isolated model assertion')
        check(not s.hiddenReads,kind..' adds no private-state query')
    end
end)
run('damage at the true XY middle retains the original24 15 and8 percent gates',function()
    for _,kind in ipairs({'damage','paired','reposition'}) do
        local s=planarScene(384,0)
        s.control=kind=='paired'
        local high=({damage=220,paired=140,reposition=80})[kind]
        s.harmAt=function(p) return p.x>=240 and p.x<=260 and high or 20 end
        local purpose=kind=='reposition' and 'lane-reposition' or 'lane-last-hit'
        local d=s:qualify(s.endpoint,purpose)
        check(not d.allow and d.reason==({damage='damage-budget',paired='paired-control-budget',reposition='reposition-budget'})[kind],
            kind..' rejects real-middle damage with its original risk threshold')
        check(d.evaluated.path[1].point.x==250 and d.evaluated.path[1].heroDamage==high
            and d.evaluated.path[2].heroDamage==20,'risk is evaluated at both actual path positions, including the safe endpoint')
        local issue=realSceneIssue(s)
        check(not issue(s.endpoint,s.creep,nil,s.enemies,purpose) and #s.orders==0,
            kind..' middle risk cannot produce an actual Move')
    end
end)
run('flat and absent optional Z retain fresh budgets and native endpoint identity',function()
    for _,z in ipairs({0,false}) do
        local s=planarScene(z~=false and z or nil,z~=false and z or nil)
        local u=s.unit('visible-ranged',250,0);u.name='npc_dota_creep_badguys_ranged'
        u.target=s.bot;u.range=500;u.damage=10;u.period=1.5;s.nonheroes={u}
        local d=s:qualify(s.endpoint)
        check(d.allow and d.evaluated.path[1].point.x==250 and d.evaluated.path[1].point.z==0,
            'flat or legacy XY-only native proxy follows the same legal planar route')
        check(d.point==s.endpoint and d.evaluated.path[2].point==s.endpoint,
            'optional missing Z never replaces the native endpoint or changes its type')
        check(d.evaluated.path[1].nonheroDamage>0 and d.evaluated.path[2].nonheroDamage>0,
            'real visible focused creep damage remains covered on the corrected route')
        check(s.calls.threat==2 and s.calls.seen==2 and s.projectileQueries==2 and s.enumerations==1,
            'flat and XY-only cases retain original query counts')
        s.harm=250
        check(not s:qualify(s.endpoint).allow,'same-clock new damage cannot reuse a corrected midpoint approval')
        noOrders(s)
    end
end)

run('native resource fallback consumes the actual ordinary setup qualification',function()
    local planner=dofile('bots/FunLib/native_side_resource.lua')
    local function scene()
        local s=fixture();s.now=143.43;s.bot.ohaNativeSideLaneHandoff=true
        s.j.GetLaningLastHitTarget=function()end
        s.j.GetLaningDenyTarget=function()end
        s.j.GetScreenedSideWaveSetup=function()end
        s.j.GetAttackRangeToTarget=dofile('bots/FunLib/attack_timing.lua').Reach
        s.bot.GetNearbyLaneCreeps=function(_,_,enemy)return enemy and s.creeps or s.allied end
        s.bot.GetNearbyTowers=function()return {}end
        return s
    end
    local s=scene()
    local offer=planner.Plan(s.j,{BOT_ACTION_TYPE_IDLE=1},s.bot,s.lane,s.enemies,nil)
    check(offer and offer.purpose=='ordinary-setup' and offer.target==s.creep and offer.point.x==285,
        'a real qualified main-Lane hold must reach native resource planning without an immediate last hit')
    check(s.calls.threat==2 and #s.orders==0,'the real complete budget runs before a read-only offer')
    s.harm=250
    local declined=planner.Plan(s.j,{BOT_ACTION_TYPE_IDLE=1},s.bot,s.lane,s.enemies,nil,offer)
    check(declined and declined.finish=='resource-route-unavailable:damage-budget',
        'real same-clock danger blocks continuation at its literal held endpoint')
    for _,reason in ipairs({'unseen','blocked','unknown-budget','switch-off'}) do
        s=scene()
        if reason=='unseen' then s.creep.hidden=true end
        if reason=='blocked' then s.blockedAt=function()return true end end
        if reason=='unknown-budget' then s.heroMissing=true end
        if reason=='switch-off' then s.j.Customize.TestSideLaneCreepApproach=false end
        check(not planner.Plan(s.j,{BOT_ACTION_TYPE_IDLE=1},s.bot,s.lane,s.enemies,nil),
            'actual setup refuses native fallback for '..reason)
        noOrders(s)
    end
    s=scene()
    s.enemies[1].loc=point(s,285,400);s.enemies[2].loc=point(s,285,-400)
    s.harmAt=function(p) return p.x>0 and 250 or 20 end
    local rear=planner.Plan(s.j,{BOT_ACTION_TYPE_IDLE=1},s.bot,s.lane,s.enemies,nil)
    check(rear and rear.purpose=='pressure-rear' and rear.point.x==-250,
        'a qualified pressure rear is safety work, not ordinary resource progress')
    local held=planner.Plan(s.j,{BOT_ACTION_TYPE_IDLE=1},s.bot,s.lane,s.enemies,nil,rear)
    check(held and held.point==rear.point and held.purpose=='pressure-rear',
        'the real qualifier keeps the original rear point and purpose during continuation')
    s.bot.loc=rear.point
    check(not planner.Plan(s.j,{BOT_ACTION_TYPE_IDLE=1},s.bot,s.lane,s.enemies,nil),
        'already at the qualified rear cannot offer another same-point resource move')
    s.bot.loc=point(s,rear.point.x+planner.StageArrival,0)
    check(not planner.Plan(s.j,{BOT_ACTION_TYPE_IDLE=1},s.bot,s.lane,s.enemies,nil),
        'fresh rear acquisition uses the exact same arrival boundary as its existing executor')
    s.bot.loc=point(s,rear.point.x+planner.StageArrival+1,0)
    check(planner.Plan(s.j,{BOT_ACTION_TYPE_IDLE=1},s.bot,s.lane,s.enemies,nil).purpose=='pressure-rear',
        'an actually unfinished qualified rear retains its original movement outside that boundary')
    s.bot.loc=point(s,0,0);s.harmAt=nil;s.harm=250
    local blocked=planner.Plan(s.j,{BOT_ACTION_TYPE_IDLE=1},s.bot,s.lane,s.enemies,nil,rear)
    check(blocked and blocked.finish=='resource-route-unavailable:damage-budget',
        'a separately named rear keeps the original actual-point risk gate')
    noOrders(s)

    s=scene()
    local forward=planner.Plan(s.j,{BOT_ACTION_TYPE_IDLE=1},s.bot,s.lane,s.enemies,nil)
    s.bot.loc=point(s,400,0);s.creep.loc=point(s,935,0)
    s.enemies[1].loc=point(s,820,400);s.enemies[2].loc=point(s,820,-400)
    s.harmAt=function(p) return p.x>400 and 250 or 20 end
    local changed=planner.Plan(s.j,{BOT_ACTION_TYPE_IDLE=1},s.bot,s.lane,s.enemies,nil,forward)
    check(changed and changed.point==forward.point and changed.purpose=='ordinary-setup'
        and changed.resourceWork==false,
        'fresh qualification can recognize a held original point as safety rear without changing its original intent')
    noOrders(s)
end)

if #failures>0 then
    for _,message in ipairs(failures) do io.stderr:write('FAIL '..message..'\n') end
    error(tostring(#failures)..' lane creep approach scenario(s) failed')
end
print('PASS lane creep approach '..count..' checks')
